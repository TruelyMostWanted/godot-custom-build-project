using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.BinaryLayoutModule;

/// <summary>Full API test of Binary Layout: BinaryLayout, BinaryRecordReader, BinaryRecordWriter, BinaryRecordSerializer, BinaryRecordDeserializer, BinaryRecordOptions. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Path = "user://binary_layout_test.bin";
    private GDScript _itemScript;

    protected override Task RunTests()
    {
        _itemScript = GD.Load<GDScript>("res://scripts/gd/BlmItem.gd");
        TestLayout();
        TestNames();
        TestWriterReader();
        TestSeek();
        TestBadData();
        TestNotFitting();
        TestWriterOverFile();
        TestTypedObjects();
        TestFiles();
        TestDictionaryKey();
        TestErrors();
        TestOptions();
        Cleanup();
        return Task.CompletedTask;
    }

    private static BinaryLayout KindsLayout()
    {
        var layout = new BinaryLayout();
        layout.AddField("a", BinaryLayout.FieldKind.Int8);
        layout.AddField("b", BinaryLayout.FieldKind.Uint16);
        layout.AddField("c", BinaryLayout.FieldKind.Int32);
        layout.AddField("d", BinaryLayout.FieldKind.Uint64);
        layout.AddField("e", BinaryLayout.FieldKind.Float32);
        layout.AddField("f", BinaryLayout.FieldKind.Float64);
        layout.AddField("g", BinaryLayout.FieldKind.Bool);
        layout.AddField("h", BinaryLayout.FieldKind.Text, 8);
        layout.AddField("i", BinaryLayout.FieldKind.Vector2);
        layout.AddField("j", BinaryLayout.FieldKind.Vector3);
        layout.AddField("k", BinaryLayout.FieldKind.Color);
        return layout;
    }

    private static BinaryLayout IntLayout()
    {
        var layout = new BinaryLayout();
        layout.AddField("n", BinaryLayout.FieldKind.Int32);
        return layout;
    }

    private static Godot.Collections.Dictionary Record(string name, Variant content)
    {
        return new Godot.Collections.Dictionary { [name] = content };
    }

    private GodotObject MakeItem(string label, long score)
    {
        var item = (GodotObject)_itemScript.New();
        item.Set("label", label);
        item.Set("score", score);
        item.Set("position", new Vector2(1.5f, -2));
        item.Set("tint", new Color(0.25f, 0.5f, 0.75f, 1));
        return item;
    }

    private BinaryLayout ItemLayout()
    {
        var layout = BinaryLayout.CreateFromClass(_itemScript);
        layout.SetTextSize("label", 16);
        return layout;
    }

    private static void WriteBytes(byte[] bytes)
    {
        using var file = FileAccess.Open(Path, FileAccess.ModeFlags.Write);
        file.StoreBuffer(bytes);
    }

    private static byte[] ReadBytes()
    {
        return FileAccess.GetFileAsBytes(Path);
    }

    private void ExpectBytes(byte[] actual, byte[] expected, string message)
    {
        Expect(actual.SequenceEqual(expected), message);
    }

    private void TestLayout()
    {
        var layout = KindsLayout();
        ExpectEqual(layout.GetFieldCount(), 11, "eleven fields");
        ExpectEqual(layout.GetFieldOffset(0), 0, "the first offset is 0");
        ExpectEqual(layout.GetFieldOffset(1), 1, "an int8 takes one byte");
        ExpectEqual(layout.GetFieldOffset(2), 3, "a uint16 takes two bytes");
        ExpectEqual(layout.GetFieldOffset(3), 7, "an int32 takes four bytes");
        ExpectEqual(layout.GetFieldName(7).ToString(), "h", "GetFieldName");
        ExpectEqual(layout.GetFieldKind(7), BinaryLayout.FieldKind.Text, "GetFieldKind");
        ExpectEqual(layout.GetFieldSize(7), 8, "a text has its own size");
        ExpectEqual(layout.GetRecordSize(), 72L, "1 + 2 + 4 + 8 + 4 + 8 + 1 + 8 + 8 + 12 + 16 bytes");
        ExpectEqual(layout.FindField("H"), 7, "FindField ignores the case");
        ExpectEqual(layout.FindField("missing"), -1, "FindField returns -1 for a missing name");
        layout.RemoveField(0);
        ExpectEqual(layout.GetFieldOffset(0), 0, "the offsets are new after RemoveField");
        ExpectEqual(layout.GetRecordSize(), 71L, "the record is one byte smaller");
        layout.Clear();
        ExpectEqual(layout.GetFieldCount(), 0, "Clear removes the fields");
        ExpectEqual((long)BinaryLayout.DefaultTextSize, 32L, "the default text size");
    }

    private void TestNames()
    {
        var layout = new BinaryLayout();
        ExpectEqual(layout.AddField("max_hp", BinaryLayout.FieldKind.Int32), Error.Ok, "AddField returns OK");
        ExpectEqual(layout.AddField("text", BinaryLayout.FieldKind.Text), Error.Ok, "a text without a size");
        ExpectEqual((long)layout.GetFieldSize(1), (long)BinaryLayout.DefaultTextSize, "a text gets the default size");
        ExpectEqual(layout.SetTextSize("text", 16), Error.Ok, "SetTextSize returns OK");
        ExpectEqual(layout.GetRecordSize(), 20L, "4 + 16 bytes");
        ExpectEqual(layout.SetFieldKind(0, BinaryLayout.FieldKind.Int8), Error.Ok, "SetFieldKind returns OK");
        ExpectEqual(layout.GetRecordSize(), 17L, "1 + 16 bytes");
        ExpectEqual(layout.SetFieldSize(0, 99), Error.Ok, "SetFieldSize on a number returns OK");
        ExpectEqual(layout.GetFieldSize(0), 1, "only a text has a size of its own");
        layout.Truncate = true;
        Expect(layout.Truncate, "truncate is set");
        Expect(layout.InnerLayouts.Count == 0, "no inner layouts by default");
    }

    private void TestWriterReader()
    {
        var layout = KindsLayout();
        var record = new Godot.Collections.Dictionary
        {
            ["a"] = -5,
            ["b"] = 65535,
            ["c"] = -2000000000,
            ["d"] = 1L << 62,
            ["e"] = 0.5,
            ["f"] = 0.1,
            ["g"] = true,
            ["h"] = "ab\u00e4",
            ["i"] = new Vector2(1, 2),
            ["j"] = new Vector3(1, 2, 3),
            ["k"] = new Color(0.25f, 0.5f, 0.75f, 1),
        };
        var writer = BinaryRecordWriter.Open(Path, layout);
        Expect(writer.IsOpen(), "the writer is open");
        ExpectEqual(writer.WriteRecord(record), Error.Ok, "WriteRecord returns OK");
        ExpectEqual(writer.WriteRecords(new Godot.Collections.Array { record }), Error.Ok, "WriteRecords returns OK");
        ExpectEqual(writer.Close(), Error.Ok, "Close returns OK");
        Expect(writer.GetResult().IsOk(), "the writer result is ok");
        var bytes = ReadBytes();
        ExpectEqual(bytes.Length, 144, "two records of 72 bytes, no header");
        ExpectEqual((int)bytes[0], 0xFB, "a little-endian int8 -5");
        ExpectEqual((int)bytes[1], 0xFF, "the uint16 starts with its low byte");
        var reader = BinaryRecordReader.Open(Path, layout);
        Expect(reader.IsOpen(), "the reader is open");
        ExpectEqual(reader.GetRecordCount(), 2L, "two records");
        var back = reader.ReadRecord().AsGodotDictionary();
        ExpectEqual((long)back["a"], -5L, "int8 round trips");
        ExpectEqual((long)back["b"], 65535L, "uint16 round trips");
        ExpectEqual((long)back["c"], -2000000000L, "int32 round trips");
        ExpectEqual((long)back["d"], 1L << 62, "uint64 round trips");
        ExpectEqual((double)back["e"], 0.5, "float32 round trips");
        ExpectEqual((double)back["f"], 0.1, "float64 round trips");
        Expect((bool)back["g"], "bool round trips");
        ExpectEqual((string)back["h"], "ab\u00e4", "text round trips as UTF-8");
        ExpectEqual((Vector2)back["i"], new Vector2(1, 2), "Vector2 round trips");
        ExpectEqual((Vector3)back["j"], new Vector3(1, 2, 3), "Vector3 round trips");
        ExpectEqual((Color)back["k"], new Color(0.25f, 0.5f, 0.75f, 1), "Color round trips");
        Expect(!reader.IsEof(), "one record is left");
        reader.ReadRecord();
        Expect(reader.IsEof(), "the end is reached");
        Expect(reader.ReadRecord().VariantType == Variant.Type.Nil, "no record after the last one");
        Expect(reader.GetResult().IsOk(), "the reader result is ok");
        reader.Close();
    }

    private void TestSeek()
    {
        var layout = IntLayout();
        var records = new Godot.Collections.Array();
        for (var i = 0; i < 1000; i++)
        {
            records.Add(Record("n", i));
        }
        var writer = BinaryRecordWriter.Open(Path, layout);
        writer.WriteRecords(records);
        writer.Close();
        ExpectEqual(ReadBytes().Length, 4000, "1000 records of 4 bytes");
        var reader = BinaryRecordReader.Open(Path, layout);
        ExpectEqual(reader.GetRecordCount(), 1000L, "the count comes from the file size");
        ExpectEqual(reader.SeekRecord(999), Error.Ok, "seek to the last record");
        ExpectEqual(reader.GetRecordIndex(), 999L, "GetRecordIndex");
        var last = reader.ReadRecord().AsGodotDictionary();
        ExpectEqual((long)last["n"], 999L, "the last record");
        ExpectEqual(reader.SeekRecord(1000), Error.Ok, "seek behind the last record");
        Expect(reader.IsEof(), "that is the end");
        ExpectEqual(reader.SeekRecord(1001), Error.ParameterRangeError, "seek out of range");
        ExpectEqual(reader.SeekRecord(0), Error.Ok, "seek back to the start");
        ExpectEqual(reader.ReadRecords(3).Count, 3, "ReadRecords reads three records");
        reader.Close();
        var odd = ReadBytes().Append((byte)1).ToArray();
        WriteBytes(odd);
        var broken = BinaryRecordReader.Open(Path, layout);
        Expect(!broken.IsOpen(), "a file of the wrong size is not open");
        ExpectEqual(broken.GetResult().GetError(), Error.FileCorrupt, "the error is FileCorrupt");
        WriteBytes(new byte[0]);
        var empty = BinaryRecordReader.Open(Path, layout);
        Expect(empty.IsOpen(), "an empty file is open");
        ExpectEqual(empty.GetRecordCount(), 0L, "it holds no record");
        empty.Close();
        var nothing = BinaryRecordReader.Open(Path, new BinaryLayout());
        ExpectEqual(nothing.GetResult().GetError(), Error.Unconfigured, "a layout without fields is unconfigured");
    }

    private void TestBadData()
    {
        var layout = new BinaryLayout();
        layout.AddField("flag", BinaryLayout.FieldKind.Bool);
        WriteBytes(new byte[] { 7 });
        var reader = BinaryRecordReader.Open(Path, layout);
        Expect(reader.ReadRecord().VariantType == Variant.Type.Nil, "a bad bool byte gives no record");
        ExpectEqual(reader.GetResult().GetError(), Error.InvalidData, "the error is InvalidData");
        reader.Close();
        layout.Clear();
        layout.AddField("text", BinaryLayout.FieldKind.Text, 4);
        WriteBytes(new byte[] { 0xC3, 0x28, 0, 0 });
        reader = BinaryRecordReader.Open(Path, layout);
        reader.ReadRecord();
        ExpectEqual(reader.GetResult().GetError(), Error.InvalidData, "a text that is no UTF-8 fails");
        reader.Close();
        layout.Clear();
        layout.AddField("big", BinaryLayout.FieldKind.Uint64);
        WriteBytes(new byte[] { 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF });
        reader = BinaryRecordReader.Open(Path, layout);
        reader.ReadRecord();
        ExpectEqual(reader.GetResult().GetError(), Error.InvalidData, "a uint64 above int64 fails");
        reader.Close();
    }

    private void TestNotFitting()
    {
        var layout = new BinaryLayout();
        layout.AddField("small", BinaryLayout.FieldKind.Int8);
        layout.AddField("text", BinaryLayout.FieldKind.Text, 4);
        var writer = BinaryRecordWriter.Open(Path, layout);
        var tooBig = new Godot.Collections.Dictionary { ["small"] = 128, ["text"] = "ok" };
        ExpectEqual(writer.WriteRecord(tooBig), Error.InvalidData, "128 does not fit an int8");
        var fine = new Godot.Collections.Dictionary { ["small"] = 127, ["text"] = "ok" };
        ExpectEqual(writer.WriteRecord(fine), Error.InvalidData, "the writer stays stopped");
        writer.Close();
        writer = BinaryRecordWriter.Open(Path, layout);
        var tooLong = new Godot.Collections.Dictionary { ["small"] = 127, ["text"] = "toolong" };
        ExpectEqual(writer.WriteRecord(tooLong), Error.InvalidData, "a text of 7 bytes does not fit 4");
        writer.Close();
        layout.Truncate = true;
        writer = BinaryRecordWriter.Open(Path, layout);
        var cut = new Godot.Collections.Dictionary { ["small"] = 127, ["text"] = "abc\u00e4" };
        ExpectEqual(writer.WriteRecord(cut), Error.Ok, "truncate cuts the text");
        writer.Close();
        var reader = BinaryRecordReader.Open(Path, layout);
        var back = reader.ReadRecord().AsGodotDictionary();
        ExpectEqual((string)back["text"], "abc", "the cut is at a character border");
        reader.Close();
        layout.Truncate = false;
        var small = new BinaryLayout();
        small.AddField("a", BinaryLayout.FieldKind.Int16);
        small.AddField("b", BinaryLayout.FieldKind.Int16);
        writer = BinaryRecordWriter.Open(Path, small);
        var partial = new Godot.Collections.Dictionary { ["a"] = 1, ["zzz"] = 5 };
        ExpectEqual(writer.WriteRecord(partial), Error.Ok, "a missing field and an unknown key are no error");
        writer.Close();
        ExpectBytes(ReadBytes(), new byte[] { 1, 0, 0, 0 }, "the missing field is zero bytes");
        ExpectEqual(writer.GetResult().GetWarnings().Length, 2, "two warnings");
    }

    private void TestWriterOverFile()
    {
        var layout = IntLayout();
        var writer = BinaryRecordWriter.Open(Path, layout);
        writer.WriteRecord(Record("n", 7));
        Expect(FileAccess.FileExists(Path + ".tmp"), "the writer writes a temp file");
        ExpectEqual(writer.Close(), Error.Ok, "Close returns OK");
        ExpectBytes(ReadBytes(), new byte[] { 7, 0, 0, 0 }, "the file holds the record");
        Expect(!FileAccess.FileExists(Path + ".tmp"), "the temp file is renamed");
        writer = BinaryRecordWriter.Open(Path, layout);
        writer.WriteRecord(Record("n", 9));
        writer.WriteRecord(Record("n", 9));
        ExpectEqual(writer.Close(), Error.Ok, "a write over an existing file");
        ExpectBytes(ReadBytes(), new byte[] { 9, 0, 0, 0, 9, 0, 0, 0 }, "Close writes all records");
        writer = BinaryRecordWriter.Open(Path, layout);
        ExpectEqual(writer.WriteRecord(Record("n", "text")), Error.InvalidData, "a text in an int32 field");
        ExpectEqual(writer.Close(), Error.InvalidData, "Close returns the error");
        ExpectBytes(ReadBytes(), new byte[] { 9, 0, 0, 0, 9, 0, 0, 0 }, "the old file stays after an error");
        Expect(!FileAccess.FileExists(Path + ".tmp"), "no temp file is left");
    }

    private void TestTypedObjects()
    {
        var layout = ItemLayout();
        var items = new Godot.Collections.Array { MakeItem("first_blood", 3), MakeItem("survivor", -1) };
        var bytes = BinaryRecordSerializer.Serialize(items, layout);
        ExpectEqual((long)bytes.Length, 2 * layout.GetRecordSize(), "no header, no type marker");
        ExpectEqual((int)bytes[0], (int)'f', "the first bytes are the text of the first label");
        var typed = _itemScript.Call("make_typed_array").AsGodotArray();
        ExpectEqual(BinaryRecordDeserializer.DeserializeInto(bytes, typed, layout), Error.Ok, "DeserializeInto returns OK");
        ExpectEqual(typed.Count, 2, "two objects are back");
        var first = typed[0].AsGodotObject();
        ExpectEqual((string)first.Get("label"), "first_blood", "label round trips");
        ExpectEqual((long)first.Get("score"), 3L, "score round trips");
        ExpectEqual((Vector2)first.Get("position"), new Vector2(1.5f, -2), "the Vector2 is built from its parts");
        ExpectEqual((Color)first.Get("tint"), new Color(0.25f, 0.5f, 0.75f, 1), "the Color is built from its parts");
        ExpectEqual((long)typed[1].AsGodotObject().Get("score"), -1L, "a negative number round trips");
        var built = BinaryRecordDeserializer.Deserialize(bytes, typed, layout).AsGodotArray();
        ExpectEqual(built.Count, 2, "Deserialize builds the objects");
        var flat = BinaryRecordDeserializer.Deserialize(bytes, default(Variant), layout).AsGodotArray();
        ExpectEqual(flat.Count, 2, "type = null gives the flat records");
        ExpectEqual((string)flat[0].AsGodotDictionary()["label"], "first_blood", "the flat record holds the label");
        var result = BinaryRecordSerializer.TrySerialize(items, layout);
        Expect(result.IsOk(), "TrySerialize is ok");
        ExpectEqual(result.GetValue().AsByteArray().Length, bytes.Length, "TrySerialize returns the bytes");
    }

    private void TestFiles()
    {
        var layout = ItemLayout();
        var items = new Godot.Collections.Array { MakeItem("first_blood", 3) };
        ExpectEqual(BinaryRecordSerializer.SerializeToFile(Path, items, layout), Error.Ok, "SerializeToFile returns OK");
        ExpectEqual((long)ReadBytes().Length, layout.GetRecordSize(), "one record in the file");
        var typed = _itemScript.Call("make_typed_array").AsGodotArray();
        ExpectEqual(BinaryRecordDeserializer.DeserializeFromFileInto(Path, typed, layout), Error.Ok, "DeserializeFromFileInto returns OK");
        ExpectEqual((string)typed[0].AsGodotObject().Get("label"), "first_blood", "the record is read back");
        var flat = BinaryRecordDeserializer.DeserializeFromFile(Path, default(Variant), layout).AsGodotArray();
        ExpectEqual((long)flat[0].AsGodotDictionary()["score"], 3L, "DeserializeFromFile reads flat records");
        var reader = BinaryRecordReader.Open(Path, layout);
        ExpectEqual(reader.GetRecordCount(), 1L, "the reader sees one record");
        ExpectEqual((string)reader.ReadRecord().AsGodotDictionary()["label"], "first_blood", "the reader reads the label");
        reader.Close();
        var empty = new Godot.Collections.Array();
        ExpectEqual(BinaryRecordSerializer.SerializeToFile(Path, empty, layout), Error.Ok, "an empty list is written");
        ExpectEqual(ReadBytes().Length, 0, "an empty list is an empty file");
    }

    private void TestDictionaryKey()
    {
        var layout = new BinaryLayout();
        layout.AddField("key", BinaryLayout.FieldKind.Text, 8);
        layout.AddField("score", BinaryLayout.FieldKind.Int32);
        var records = new Godot.Collections.Dictionary
        {
            ["alpha"] = Record("score", 4),
            ["beta"] = Record("score", 9),
        };
        var bytes = BinaryRecordSerializer.Serialize(records, layout);
        ExpectEqual(bytes.Length, 24, "two records of 12 bytes");
        var back = BinaryRecordDeserializer.Deserialize(bytes, (long)Variant.Type.Dictionary, layout).AsGodotDictionary();
        ExpectEqual(back.Count, 2, "two entries");
        ExpectEqual((long)back["beta"].AsGodotDictionary()["score"], 9L, "the key field names the entry");
        var plain = new BinaryLayout();
        plain.AddField("score", BinaryLayout.FieldKind.Int32);
        var result = BinaryRecordSerializer.TrySerialize(records, plain);
        ExpectEqual(result.GetError(), Error.InvalidParameter, "a Dictionary needs the key field");
    }

    private void TestErrors()
    {
        var layout = ItemLayout();
        var items = new Godot.Collections.Array { MakeItem("a", 1) };
        var noLayout = BinaryRecordSerializer.TrySerialize(items, null);
        ExpectEqual(noLayout.GetError(), Error.InvalidParameter, "no layout is an error");
        var options = new BinaryRecordOptions { Key = "nothing" };
        var noKey = BinaryRecordSerializer.TrySerialize(items, layout, options);
        ExpectEqual(noKey.GetError(), Error.InvalidParameter, "a key that is no field");
        var wrong = BinaryRecordDeserializer.TryDeserialize(new byte[] { 1, 2, 3 }, default(Variant), layout);
        ExpectEqual(wrong.GetError(), Error.FileCorrupt, "bytes of another layout");
        var typed = _itemScript.Call("make_typed_array").AsGodotArray();
        var missing = BinaryRecordDeserializer.TryDeserializeFromFileInto("user://binary_layout_missing.bin", typed, layout);
        ExpectEqual(missing.GetError(), Error.FileNotFound, "a missing file");
        Expect(missing.GetValue().VariantType == Variant.Type.Nil, "an error carries no value");
        var plain = new BinaryLayout();
        plain.AddField("id", BinaryLayout.FieldKind.Text);
        plain.AddField("value", BinaryLayout.FieldKind.Int32);
        var record = new Godot.Collections.Dictionary { ["id"] = "a", ["value"] = 1 };
        var clash = BinaryRecordSerializer.TrySerialize(new Godot.Collections.Array { record }, plain);
        ExpectEqual(clash.GetError(), Error.DuplicateSymbol, "a variable named like a generated field");
        ExpectEqual(clash.GetErrorVariable(), "value", "the error names the variable");
    }

    private void TestOptions()
    {
        var options = new BinaryRecordOptions();
        ExpectEqual(options.Key, "", "no key by default");
        Expect(!options.BuildOnWorker, "BuildOnWorker is off by default");
        Expect(options.Mapping != null, "the mapping is never null");
        options.Mapping = null;
        Expect(options.Mapping != null, "a null mapping is replaced");
        Expect(BinaryRecordOptions.CreateFromProjectSettings() != null, "CreateFromProjectSettings returns options");
    }

    private void Cleanup()
    {
        DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath(Path));
    }
}
