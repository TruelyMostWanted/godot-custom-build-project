using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.CsvModule;

/// <summary>Full API test of Csv Module: CSVReader, CSVWriter, CSVSerializer, CSVDeserializer, CSVOptions. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Path = "user://csv_module_test.csv";
    private GDScript _itemScript;

    protected override Task RunTests()
    {
        _itemScript = GD.Load<GDScript>("res://scripts/gd/Item.gd");
        TestSerialize();
        TestRoundTripTyped();
        TestOneObject();
        TestReader();
        TestWriter();
        TestOptions();
        TestFiles();
        TestErrors();
        Cleanup();
        return Task.CompletedTask;
    }

    private GodotObject MakeItem(string label, long power, long rarity)
    {
        var item = (GodotObject)_itemScript.New();
        item.Set("label", label);
        item.Set("power", power);
        item.Set("rarity", rarity);
        return item;
    }

    private static Godot.Collections.Dictionary Record(string id, long power)
    {
        return new Godot.Collections.Dictionary { ["id"] = id, ["power"] = power };
    }

    private void TestSerialize()
    {
        var records = new Godot.Collections.Array { Record("sword", 3), Record("shield", 5) };
        var text = CSVSerializer.Serialize(records);
        ExpectEqual(text, "id,power\nsword,3\nshield,5\n", "Serialize writes the column names, then the rows");
        Expect(!text.Contains("$type"), "no type marker in the text");
        var back = CSVDeserializer.Deserialize(text).AsGodotArray();
        ExpectEqual(back.Count, 2, "Deserialize reads two records");
        ExpectEqual((string)((Godot.Collections.Dictionary)back[1])["power"], "5", "Deserialize without a type reads text");
    }

    private void TestRoundTripTyped()
    {
        var items = new Godot.Collections.Array { MakeItem("sword", 3, 1), MakeItem("", 5, 0) };
        var text = CSVSerializer.Serialize(items);
        Expect(text.StartsWith("label,power,rarity\n"), "the header holds the variable names");
        var back = new Godot.Collections.Array();
        var typed = new Godot.Collections.Array(back, Variant.Type.Object, "Resource", _itemScript);
        var err = CSVDeserializer.DeserializeInto(text, typed);
        ExpectEqual(err, Error.Ok, "DeserializeInto returns OK");
        ExpectEqual(typed.Count, 2, "two objects are back");
        var first = typed[0].AsGodotObject();
        ExpectEqual((string)first.Get("label"), "sword", "label round trips");
        ExpectEqual((long)first.Get("rarity"), 1L, "the enum round trips");
        ExpectEqual((string)typed[1].AsGodotObject().Get("label"), "", "an empty value stays empty");
    }

    private void TestOneObject()
    {
        var result = CSVSerializer.TrySerialize(MakeItem("bow", 7, 1));
        Expect(result.IsOk(), "TrySerialize of one object is ok");
        var item = CSVDeserializer.Deserialize(result.GetValue().AsString(), _itemScript).AsGodotObject();
        ExpectEqual((string)item.Get("label"), "bow", "one object round trips");
        ExpectEqual((long)item.Get("power"), 7L, "its number round trips");
    }

    private void TestReader()
    {
        using (var file = FileAccess.Open(Path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("id;note\n1;\"a;b\"\n2;\"two\nlines\"\n");
        }
        var reader = CSVReader.Open(Path);
        Expect(reader.IsOpen(), "Open opens the file");
        ExpectEqual(reader.GetSeparator(), ";", "the separator is detected");
        ExpectEqual(reader.GetColumnNames().Length, 2, "two column names");
        var first = reader.ReadRecord().AsGodotDictionary();
        ExpectEqual((string)first["note"], "a;b", "a quoted cell keeps the separator");
        var second = reader.ReadRecord().AsGodotDictionary();
        ExpectEqual((string)second["note"], "two\nlines", "a quoted cell keeps the line break");
        Expect(reader.ReadRecord().VariantType == Variant.Type.Nil, "no record after the last one");
        Expect(reader.IsEof(), "the end is reached");
        reader.Close();
    }

    private void TestWriter()
    {
        var writer = CSVWriter.Open(Path);
        ExpectEqual(writer.WriteRecord(Record("a,b", 1)), Error.Ok, "WriteRecord returns OK");
        ExpectEqual(writer.Close(), Error.Ok, "Close returns OK");
        using var file = FileAccess.Open(Path, FileAccess.ModeFlags.Read);
        ExpectEqual(file.GetAsText(), "id,power\n\"a,b\",1\n", "a cell with the separator is quoted");
    }

    private void TestOptions()
    {
        var options = new CSVOptions { Separator = ";", LineEnding = (CSVOptions.LineEndingStyle)1 };
        var records = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["a"] = 1, ["b"] = 2 } };
        ExpectEqual(CSVSerializer.Serialize(records, options), "a;b\r\n1;2\r\n", "separator and line ending are used");
        var plain = new CSVOptions();
        Expect(plain.Header, "header is on by default");
        ExpectEqual(plain.Separator, "", "the separator is empty (detected) by default");
        Expect(CSVOptions.CreateFromProjectSettings() != null, "CreateFromProjectSettings returns options");
    }

    private void TestFiles()
    {
        var records = new Godot.Collections.Array { Record("x", 1) };
        ExpectEqual(CSVSerializer.SerializeToFile(Path, records), Error.Ok, "SerializeToFile returns OK");
        Expect(FileAccess.FileExists(Path), "the file exists");
        var back = CSVDeserializer.DeserializeFromFile(Path).AsGodotArray();
        ExpectEqual((string)((Godot.Collections.Dictionary)back[0])["id"], "x", "DeserializeFromFile reads the record");
    }

    private void TestErrors()
    {
        var target = new Godot.Collections.Array();
        var typed = new Godot.Collections.Array(target, Variant.Type.Object, "Resource", _itemScript);
        var result = CSVDeserializer.TryDeserializeFromFileInto("user://csv_module_missing.csv", typed);
        Expect(!result.IsOk(), "a missing file is an error result");
        ExpectEqual(result.GetError(), Error.FileNotFound, "the error is FileNotFound");
        Expect(result.GetValue().VariantType == Variant.Type.Nil, "an error carries no value");
        var clash = CSVSerializer.TrySerialize(new Godot.Collections.Array { new Godot.Collections.Dictionary { ["index"] = 1 } });
        Expect(!clash.IsOk(), "a variable named like a generated column is refused");
        ExpectEqual(clash.GetErrorVariable(), "index", "the error names the variable");
    }

    private void Cleanup()
    {
        DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath(Path));
    }
}
