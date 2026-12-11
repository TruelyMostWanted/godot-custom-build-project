using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.JsonModule;

/// <summary>Full API test of Json: JSONOptions, JSONReader, JSONWriter, JSONSerializer, JSONDeserializer, JSONFormatter, JSONEdit. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Dir = "user://json_checks";
    private const int MaxFrames = 600;

    private GDScript _itemScript;
    private int _checkedCount;

    protected override async Task RunTests()
    {
        _itemScript = GD.Load<GDScript>("res://scripts/gd/Item.gd");
        DirAccess.MakeDirRecursiveAbsolute(Dir);
        TestNumbers();
        TestReader();
        TestRefused();
        TestRoundTrip();
        TestOneObjectAndValues();
        TestNamedEntry();
        TestWriter();
        TestOptions();
        TestFormatter();
        TestLayoutFiles();
        await TestRequest();
        TestEdit();
        Cleanup();
    }

    private static void Write(string path, string text)
    {
        using var file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreString(text);
    }

    private static string Read(string path) => FileAccess.GetFileAsString(path);

    private GodotObject Factory() => (GodotObject)_itemScript.New();

    private Godot.Collections.Array Items() => Factory().Call("make_items").AsGodotArray();

    private Variant TypedArray() => Factory().Call("make_typed_array");

    private void TestNumbers()
    {
        var records = JsonDeserializer.Deserialize("[{\"a\": 3, \"b\": 3.0, \"c\": 1e2, \"d\": -7}]").AsGodotArray();
        var record = (Godot.Collections.Dictionary)records[0];
        ExpectEqual(record["a"].VariantType, Variant.Type.Int, "a number without point or exponent reads as int");
        ExpectEqual((long)record["a"], 3L, "the int keeps its value");
        ExpectEqual(record["b"].VariantType, Variant.Type.Float, "a number with a point reads as float");
        ExpectEqual(record["c"].VariantType, Variant.Type.Float, "a number with an exponent reads as float");
        ExpectEqual((long)record["d"], -7L, "a negative int");
    }

    private void TestReader()
    {
        string path = Dir + "/stream.json";
        Write(path, "[{\"id\": 1},\r\n{\"id\": 2},\n{\"id\": 3}]");
        var reader = JsonReader.Open(path);
        Expect(reader.IsOpen(), "JSONReader.Open opens the file");
        long sum = 0;
        int count = 0;
        while (!reader.IsEof())
        {
            var record = reader.ReadRecord().AsGodotDictionary();
            sum += (long)record["id"];
            count++;
        }
        ExpectEqual(count, 3, "the reader streams every record");
        ExpectEqual(sum, 6L, "the records come in order");
        Expect(reader.GetResult().IsOk(), "no error after the last record");
        ExpectEqual(reader.ReadRecord().VariantType, Variant.Type.Nil, "ReadRecord returns null at the end");
        Expect(reader.GetLine() >= 1, "GetLine is 1-based");
        reader.Close();
        Expect(!reader.IsOpen(), "Close ends the reader");

        var again = JsonReader.Open(path);
        ExpectEqual(again.ReadRecords(2).Count, 2, "ReadRecords reads up to count records");
        again.Close();

        var missing = JsonReader.Open(Dir + "/missing.json");
        Expect(!missing.IsOpen(), "a failed open leaves the reader closed");
        ExpectEqual(missing.GetResult().GetError(), Error.FileNotFound, "the result holds the open error");
        Expect(missing.IsEof(), "a failed reader is at its end");

        string emptyPath = Dir + "/empty_list.json";
        Write(emptyPath, "[ ]");
        var empty = JsonReader.Open(emptyPath);
        Expect(empty.IsEof(), "an empty list has no record");
        empty.Close();
    }

    private void TestRefused()
    {
        var comment = JsonDeserializer.TryDeserialize("[1, // note\n2]");
        Expect(!comment.IsOk(), "a // comment is refused");
        ExpectEqual(comment.GetError(), Error.ParseError, "a comment is a parse error");
        ExpectEqual(comment.GetErrorLine(), 1, "the error names the line");
        Expect(comment.GetErrorColumn() > 0, "the error names the column");
        ExpectEqual(comment.GetValue().VariantType, Variant.Type.Nil, "an error result has no value");
        ExpectEqual(JsonDeserializer.TryDeserialize("/* x */ [1]").GetError(), Error.ParseError, "a /* */ comment is refused");
        ExpectEqual(JsonDeserializer.TryDeserialize("{\"a\": 1,}").GetError(), Error.ParseError, "a trailing comma is refused");
    }

    private void TestRoundTrip()
    {
        string path = Dir + "/items.json";
        var items = Items();
        ExpectEqual(JsonSerializer.SerializeToFile(path, items), Error.Ok, "SerializeToFile writes the array");
        string text = Read(path);
        Expect(!text.Contains("$type"), "no type marker is written");
        Expect(text.Contains("\"rarity\": \"rare\""), "the enum is written by name");
        var back = TypedArray();
        ExpectEqual(JsonDeserializer.DeserializeFromFileInto(path, back), Error.Ok, "DeserializeFromFileInto reads the typed array");
        var list = back.AsGodotArray();
        ExpectEqual(list.Count, 2, "both records come back");
        var first = (GodotObject)list[0];
        ExpectEqual((long)first.Get("id"), 1L, "the id");
        ExpectEqual((long)first.Get("rarity"), 1L, "the enum");
        Expect(((Color)first.Get("tint")).IsEqualApprox(new Color(1, 128f / 255f, 0)), "the color, stored as 8-bit hex");
        ExpectEqual(((string[])first.Get("tags")).Length, 2, "the packed array");
        ExpectEqual((long)((GodotObject)first.Get("child")).Get("id"), 10L, "the nested object");
        var second = (GodotObject)list[1];
        ExpectEqual((string)second.Get("label"), "bow", "the second record");
        Expect(second.Get("child").Obj == null, "a null object stays null");

        var tryText = JsonSerializer.TrySerialize(items);
        Expect(tryText.IsOk(), "TrySerialize is ok");
        ExpectEqual(tryText.GetValue().VariantType, Variant.Type.String, "TrySerialize returns the text");
        Expect(JsonSerializer.TrySerializeToFile(path, items).IsOk(), "TrySerializeToFile is ok");
        Expect(JsonDeserializer.TryDeserializeFromFileInto(path, TypedArray()).IsOk(), "TryDeserializeFromFileInto is ok");
        var backThree = TypedArray();
        Expect(JsonDeserializer.TryDeserializeInto(JsonSerializer.Serialize(items), backThree).IsOk(), "TryDeserializeInto is ok");
        ExpectEqual(backThree.AsGodotArray().Count, 2, "the text form reads the typed array too");
        ExpectEqual(JsonDeserializer.DeserializeFromFile(path).AsGodotArray().Count, 2, "without a type the plain values come back");
        ExpectEqual(JsonDeserializer.TryDeserializeFromFile(path).GetValue().AsGodotArray().Count, 2, "TryDeserializeFromFile returns the plain values");
        ExpectEqual(JsonSerializer.Serialize(new Godot.Collections.Array()), "[]\n", "an empty list is []");
    }

    private void TestOneObjectAndValues()
    {
        var item = Items()[0];
        string text = JsonSerializer.Serialize(item);
        Expect(text.StartsWith("{"), "one object is one JSON object");
        var back = (GodotObject)JsonDeserializer.Deserialize(text, _itemScript);
        ExpectEqual((long)back.Get("id"), 1L, "Deserialize builds the object from a script");
        var into = Factory();
        ExpectEqual(JsonDeserializer.DeserializeInto(text, into), Error.Ok, "DeserializeInto fills an object");
        ExpectEqual((long)((GodotObject)into.Get("child")).Get("id"), 10L, "DeserializeInto reads the nested object");
        var document = new Godot.Collections.Dictionary
        {
            ["list"] = new Godot.Collections.Array { new Godot.Collections.Array { 1, 2 }, new Godot.Collections.Array(), new Godot.Collections.Dictionary() },
            ["none"] = default(Variant),
            ["text"] = "",
            ["flag"] = true,
        };
        var backDocument = JsonDeserializer.Deserialize(JsonSerializer.Serialize(document)).AsGodotDictionary();
        ExpectEqual(backDocument.Count, 4, "every key round-trips");
        ExpectEqual(((Godot.Collections.Array)backDocument["list"]).Count, 3, "the nested lists round-trip");
        ExpectEqual(backDocument["none"].VariantType, Variant.Type.Nil, "null round-trips");
        ExpectEqual((long)((Godot.Collections.Array)((Godot.Collections.Array)backDocument["list"])[0])[1], 2L, "an int stays an int");
    }

    private void TestNamedEntry()
    {
        string path = Dir + "/named.json";
        Write(path, "{ \"version\": 2, \"items\": [\"old\"], \"after\": { \"k\": \"v\" } }");
        var options = new JsonOptions { Name = "items" };
        ExpectEqual(JsonSerializer.SerializeToFile(path, Items(), options), Error.Ok, "a named write succeeds");
        string text = Read(path);
        Expect(text.Contains("\"version\": 2"), "the entry before is kept");
        Expect(text.Contains("\"after\": { \"k\": \"v\" }"), "the entry after is kept");
        Expect(!text.Contains("old"), "the named entry is replaced");
        var back = TypedArray();
        ExpectEqual(JsonDeserializer.DeserializeFromFileInto(path, back, options), Error.Ok, "a named read takes that entry");
        ExpectEqual(back.AsGodotArray().Count, 2, "both records of the entry");
        var wrong = new JsonOptions { Name = "nothing" };
        ExpectEqual(JsonDeserializer.TryDeserializeFromFile(path, default(Variant), wrong).GetError(), Error.DoesNotExist, "a missing entry is ERR_DOES_NOT_EXIST");
        var reader = JsonReader.Open(path, options);
        ExpectEqual(reader.ReadRecords(10).Count, 2, "JSONReader takes the named entry");
        reader.Close();
        string fresh = Dir + "/named_new.json";
        JsonSerializer.SerializeToFile(fresh, Items(), options);
        Expect(Read(fresh).StartsWith("{\n\t\"items\": ["), "a new file wraps the list in the entry");
    }

    private void TestWriter()
    {
        string path = Dir + "/writer.json";
        var writer = JsonWriter.Open(path);
        ExpectEqual(writer.WriteRecord(new Godot.Collections.Dictionary { ["id"] = "kills", ["value"] = 3 }), Error.Ok, "WriteRecord");
        var more = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["id"] = "deaths", ["value"] = 1 } };
        ExpectEqual(writer.WriteRecords(more), Error.Ok, "WriteRecords");
        ExpectEqual(writer.Close(), Error.Ok, "Close finishes the file");
        ExpectEqual(Read(path), "[\n\t{ \"id\": \"kills\", \"value\": 3 },\n\t{ \"id\": \"deaths\", \"value\": 1 }\n]\n", "records of simple values are one line each");
        Expect(!FileAccess.FileExists(path + ".tmp"), "the temp file is gone after Close");
        var reader = JsonReader.Open(path);
        var record = reader.ReadRecord().AsGodotDictionary();
        ExpectEqual(record["value"].VariantType, Variant.Type.Int, "value reads back as int");
        reader.Close();
    }

    private void TestOptions()
    {
        var options = new JsonOptions();
        ExpectEqual(options.Indent, "\t", "the default indent is a tab");
        ExpectEqual(options.Name, "", "the default name is empty");
        Expect(options.Layout == null, "the default layout is null");
        Expect(!options.BuildOnWorker, "BuildOnWorker is off");
        Expect(options.Mapping != null, "Mapping is never null");
        options.Mapping = null;
        Expect(options.Mapping != null, "setting Mapping to null gives a fresh one");
        ExpectEqual(JsonOptions.CreateFromProjectSettings().Indent, "\t", "CreateFromProjectSettings uses the project setting");
        var nested = new Godot.Collections.Dictionary { ["a"] = new Godot.Collections.Dictionary { ["b"] = new Godot.Collections.Dictionary { ["c"] = 1 } } };
        options.Indent = "  ";
        ExpectEqual(JsonSerializer.Serialize(nested, options), "{\n  \"a\": {\n    \"b\": { \"c\": 1 }\n  }\n}\n", "the indent is applied");
        options.Indent = "";
        ExpectEqual(JsonSerializer.Serialize(nested, options), "{\"a\":{\"b\":{\"c\":1}}}\n", "an empty indent writes one line");

        options.Indent = "    ";
        options.Name = "items";
        options.BuildOnWorker = true;
        options.Mapping.Set("name_case", 2);
        string path = Dir + "/options.tres";
        ExpectEqual(ResourceSaver.Save(options, path), Error.Ok, "JSONOptions saves as .tres");
        var loaded = GD.Load<JsonOptions>(path);
        ExpectEqual(loaded.Indent, "    ", "indent is saved");
        ExpectEqual(loaded.Name, "items", "name is saved");
        Expect(loaded.BuildOnWorker, "BuildOnWorker is saved");
        ExpectEqual((long)loaded.Mapping.Get("name_case"), 2L, "the mapping sub-resource is saved");
    }

    private void TestFormatter()
    {
        const string source = "{\"b\":1.50,\"a\":[1e3,2],\"c\":{\"d\":[{\"e\":null}]}}";
        string pretty = JsonFormatter.PrettyPrint(source);
        ExpectEqual(pretty, "{\n\t\"b\": 1.50,\n\t\"a\": [1e3, 2],\n\t\"c\": {\n\t\t\"d\": [\n\t\t\t{ \"e\": null }\n\t\t]\n\t}\n}\n", "PrettyPrint keeps number texts and key order");
        ExpectEqual(JsonFormatter.Minify(pretty), source, "Minify removes the white space");
        var options = new JsonOptions { Indent = "" };
        ExpectEqual(JsonFormatter.PrettyPrint("[1, 2]", options), "[1,2]", "PrettyPrint with an empty indent is one line");
    }

    private void TestLayoutFiles()
    {
        var id = new DataLayoutColumn { Name = "id", ValueType = Variant.Type.String };
        var grid = new DataLayoutColumn { Name = "grid_size", ValueType = Variant.Type.Vector2I };
        var layout = new DataLayout { Columns = new Godot.Collections.Array<DataLayoutColumn> { id, grid } };
        string path = Dir + "/stats.json";
        ExpectEqual(JsonSerializer.GetLayoutPath(path), Dir + "/stats_data_layout.json", "the layout file sits next to the data");
        ExpectEqual(JsonSerializer.GetLayoutPath(path, "objectives"), Dir + "/stats.objectives_data_layout.json", "one layout file per table");
        ExpectEqual(JsonSerializer.SaveLayout(path, layout), Error.Ok, "SaveLayout writes the layout file");
        string text = Read(JsonSerializer.GetLayoutPath(path));
        Expect(text.Contains("\"type\": \"vector2i\""), "the column key stays type");
        Expect(!text.Contains("value_type"), "value_type is not written");
        var loaded = JsonDeserializer.LoadLayout(path);
        ExpectEqual(loaded.Columns.Count, 2, "LoadLayout reads both columns");
        ExpectEqual(loaded.Columns[1].ValueType, Variant.Type.Vector2I, "type: vector2i loads into ValueType");
        ExpectEqual((string)loaded.Columns[1].Name, "grid_size", "the name");
        Expect(JsonSerializer.TrySaveLayout(path, layout, "objectives").IsOk(), "TrySaveLayout is ok");
        Expect(JsonDeserializer.TryLoadLayout(path, "objectives").IsOk(), "TryLoadLayout is ok");
        ExpectEqual(JsonDeserializer.TryLoadLayout(Dir + "/none.json").GetError(), Error.FileNotFound, "a missing layout file is ERR_FILE_NOT_FOUND");
    }

    private async Task Wait(LoadRequest request)
    {
        int frames = 0;
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        while (request.GetState() == LoadRequest.State.Running && frames < MaxFrames)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            frames++;
        }
    }

    private async Task TestRequest()
    {
        string path = Dir + "/request.json";
        var writeRequest = JsonSerializer.RequestSerializeToFile(path, Items());
        await Wait(writeRequest);
        ExpectEqual(writeRequest.GetState(), LoadRequest.State.Finished, "RequestSerializeToFile finishes");
        Expect(writeRequest.GetResult().IsOk(), "the write result is ok");
        var back = TypedArray();
        var request = JsonDeserializer.RequestDeserializeFromFileInto(path, back);
        await Wait(request);
        ExpectEqual(request.GetState(), LoadRequest.State.Finished, "RequestDeserializeFromFileInto finishes");
        Expect(request.GetResult().IsOk(), "the read result is ok");
        ExpectEqual(back.AsGodotArray().Count, 2, "the request filled the typed array");
        var failed = JsonDeserializer.RequestDeserializeFromFileInto(Dir + "/gone.json", TypedArray());
        await Wait(failed);
        ExpectEqual(failed.GetState(), LoadRequest.State.Failed, "a missing file fails the request");
        ExpectEqual(failed.GetResult().GetError(), Error.FileNotFound, "the result holds the error");
    }

    private void OnChecked(DataResult result)
    {
        _checkedCount++;
    }

    private void TestEdit()
    {
        var edit = new JsonEdit();
        AddChild(edit);
        ExpectEqual(edit.CheckDelay, 0.5f, "the default CheckDelay");
        ExpectEqual(edit.MaxCheckSize, -1, "the default MaxCheckSize");
        edit.Checked += OnChecked;
        edit.Text = "[1,\n}";
        edit.Check();
        ExpectEqual(edit.GetResult().GetError(), Error.ParseError, "the check finds the error");
        ExpectEqual(edit.GetResult().GetErrorLine(), 2, "the check names the line");
        edit.Text = "[1]";
        edit.Check();
        Expect(edit.GetResult().IsOk(), "a valid text passes");
        ExpectEqual(_checkedCount, 2, "Checked is emitted after each check");
        edit.Options = new JsonOptions();
        Expect(edit.Options != null, "Options can be set");
        edit.QueueFree();
    }

    private static void Cleanup()
    {
        using var dir = DirAccess.Open(Dir);
        foreach (string file in dir.GetFiles())
        {
            dir.Remove(file);
        }
        DirAccess.RemoveAbsolute(Dir);
    }
}
