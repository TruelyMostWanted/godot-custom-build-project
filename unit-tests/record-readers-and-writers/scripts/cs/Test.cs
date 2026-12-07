using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.RecordReadersAndWriters;

/// <summary>Full API test of the record readers and writers: RecordReader, RecordWriter, the six readers and writers, max_record_size. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private static readonly string[] Extensions = { "csv", "ini", "json", "xml", "yaml", "toml" };
    private static ShutdownSignal _shutdownSignal;

    protected override Task RunTests()
    {
        foreach (string extension in Extensions)
        {
            TestRoundTrip(extension);
            TestBuffer(extension);
            TestFastScan(extension);
        }
        TestEarlyStop();
        TestAtomicSave();
        TestWriterOptions();
        TestCsvRules();
        TestCsvReaderRows();
        TestErrors();
        TestParseDocument();
        TestDataTableReader();
        TestLoadWithoutSchema();
        TestXmlElements();
        TestCleanup();
        LeavePendingVariantsAtQuit();
        return Task.CompletedTask;
    }

    private static RecordWriter OpenWriter(string extension, string path)
    {
        return extension switch
        {
            "csv" => CsvWriter.Open(path),
            "ini" => IniWriter.Open(path),
            "json" => JsonWriter.Open(path),
            "xml" => XmlWriter.Open(path),
            "yaml" => YamlWriter.Open(path),
            _ => TomlWriter.Open(path),
        };
    }

    private static RecordWriter OpenBufferWriter(string extension)
    {
        return extension switch
        {
            "csv" => CsvWriter.OpenBuffer(),
            "ini" => IniWriter.OpenBuffer(),
            "json" => JsonWriter.OpenBuffer(),
            "xml" => XmlWriter.OpenBuffer(),
            "yaml" => YamlWriter.OpenBuffer(),
            _ => TomlWriter.OpenBuffer(),
        };
    }

    private static RecordReader OpenReader(string extension, string path)
    {
        return extension switch
        {
            "csv" => CsvReader.Open(path),
            "ini" => IniReader.Open(path),
            "json" => JsonReader.Open(path),
            "xml" => XmlReader.Open(path),
            "yaml" => YamlReader.Open(path),
            _ => TomlReader.Open(path),
        };
    }

    private static RecordReader OpenBufferReader(string extension, byte[] bytes)
    {
        return extension switch
        {
            "csv" => CsvReader.OpenBuffer(bytes),
            "ini" => IniReader.OpenBuffer(bytes),
            "json" => JsonReader.OpenBuffer(bytes),
            "xml" => XmlReader.OpenBuffer(bytes),
            "yaml" => YamlReader.OpenBuffer(bytes),
            _ => TomlReader.OpenBuffer(bytes),
        };
    }

    private static Dictionary MakeRecord(int index)
    {
        return new Dictionary { { "Id", index }, { "Name", $"Item {index}" }, { "Level", index % 3 } };
    }

    private void TestRoundTrip(string extension)
    {
        string label = "round trip " + extension;
        string path = $"user://record_readers_{extension}.{extension}";
        RecordWriter writer = OpenWriter(extension, path);
        Expect(writer != null, label + ": writer opens");
        ExpectEqual(writer.IsOpen(), true, label + ": writer is open");
        ExpectEqual(writer.GetPath(), path, label + ": writer path");
        for (int index = 0; index < 5; index++)
        {
            ExpectEqual(writer.WriteRecord(MakeRecord(index)), Error.Ok, label + $": write record {index}");
        }
        ExpectEqual(writer.GetRecordCount(), 5L, label + ": record count");
        ExpectEqual(string.Join(",", writer.GetColumns()), "Id,Name,Level", label + ": columns");
        ExpectEqual(Godot.FileAccess.FileExists(path + ".tmp"), true, label + ": the temporary file exists while writing");
        ExpectEqual(writer.Close(), Error.Ok, label + ": close");
        ExpectEqual(writer.IsOpen(), false, label + ": writer closed");
        ExpectEqual(Godot.FileAccess.FileExists(path), true, label + ": file exists");
        ExpectEqual(Godot.FileAccess.FileExists(path + ".tmp"), false, label + ": temporary file is gone");
        RecordReader reader = OpenReader(extension, path);
        Expect(reader != null, label + ": reader opens");
        ExpectEqual(reader.GetPath(), path, label + ": reader path");
        ExpectEqual(reader.IsOpen(), true, label + ": reader is open");
        ExpectEqual(reader.IsStreamed(), true, label + ": streamed");
        ExpectEqual(reader.GetRecordIndex(), 0, label + ": index before the first record");
        Dictionary first = reader.ReadRecord();
        ExpectEqual(first["Name"].AsString(), "Item 0", label + ": first name");
        ExpectEqual(first["Level"].AsInt32(), 0, label + ": first level");
        ExpectEqual(reader.GetRecordIndex(), 1, label + ": index after one record");
        ExpectEqual(reader.IsEof(), false, label + ": not at the end");
        ExpectEqual(reader.SkipRecords(2), Error.Ok, label + ": skip");
        ExpectEqual(reader.ReadRecord()["Name"].AsString(), "Item 3", label + ": record after a skip");
        Godot.Collections.Array rest = reader.ReadRecords(10);
        ExpectEqual(rest.Count, 1, label + ": rest");
        ExpectEqual(rest[0].AsGodotDictionary()["Name"].AsString(), "Item 4", label + ": last name");
        ExpectEqual(reader.IsEof(), true, label + ": eof right after the last record");
        ExpectEqual(reader.CountRecords(), 5, label + ": count");
        ExpectEqual(reader.SeekRecord(1), Error.Ok, label + ": seek back after the end");
        ExpectEqual(reader.IsEof(), false, label + ": not at the end after a seek");
        ExpectEqual(reader.ReadRecord()["Name"].AsString(), "Item 1", label + ": record after a seek");
        ExpectEqual(reader.SeekRecord(5), Error.Ok, label + ": seek to the end");
        ExpectEqual(reader.IsEof(), true, label + ": at the end after a seek");
        ExpectEqual(reader.SeekRecord(6), Error.FileEof, label + ": seek behind the end");
        ExpectEqual(reader.GetError(), Error.Ok, label + ": no error");
        ExpectEqual(reader.GetErrorMessage(), "", label + ": no error message");
        ExpectEqual(reader.GetErrorLine(), 0, label + ": no error line");
        reader.Close();
        ExpectEqual(reader.IsOpen(), false, label + ": reader closed");
        ExpectEqual(DirAccess.RemoveAbsolute(path), Error.Ok, label + ": remove the file");
    }

    private void TestBuffer(string extension)
    {
        string label = "buffer " + extension;
        RecordWriter writer = OpenBufferWriter(extension);
        ExpectEqual(writer.GetPath(), "", label + ": no path");
        writer.WriteRecords(new Godot.Collections.Array { MakeRecord(0), MakeRecord(1) });
        ExpectEqual(writer.Close(), Error.Ok, label + ": close");
        byte[] bytes = writer.GetBuffer();
        Expect(bytes.Length > 0, label + ": bytes");
        Expect(writer.GetText().ToUtf8Buffer().SequenceEqual(bytes), label + ": text is the bytes");
        Expect(writer.GetText().Contains("Item 1"), label + ": text has a record");
        RecordReader reader = OpenBufferReader(extension, bytes);
        ExpectEqual(reader.GetPath(), "", label + ": reader has no path");
        ExpectEqual(reader.CountRecords(), 2, label + ": count");
        ExpectEqual(reader.ReadRecord()["Name"].AsString(), "Item 0", label + ": first record");
        ExpectEqual(reader.ReadRecord()["Name"].AsString(), "Item 1", label + ": second record");
        ExpectEqual(reader.IsEof(), true, label + ": eof");
    }

    private void TestFastScan(string extension)
    {
        // 700 records are more than one read-ahead of the fast scanners: the same values come back as from the generic readers.
        string label = "fast scan " + extension;
        string path = $"user://record_readers_fast_{extension}.{extension}";
        string odd = "He said \"hi\", \\ Zürich 日本";
        RecordWriter writer = OpenWriter(extension, path);
        for (int index = 0; index < 700; index++)
        {
            string text = index == 3 ? odd : $"Item {index}";
            writer.WriteRecord(new Dictionary { { "Id", index }, { "Name", text }, { "Price", index * 0.25 + 1.5 }, { "Flag", index % 3 == 0 }, { "Rarity", index % 2 == 0 ? "common" : "rare" } });
        }
        ExpectEqual(writer.Close(), Error.Ok, label + ": close");
        RecordReader reader = OpenReader(extension, path);
        ExpectEqual(reader.IsStreamed(), true, label + ": streamed");
        Godot.Collections.Array records = reader.ReadRecords(1000);
        ExpectEqual(records.Count, 700, label + ": all records");
        ExpectEqual(reader.IsEof(), true, label + ": at the end");
        ExpectEqual(records[3].AsGodotDictionary()["Name"].AsString(), odd, label + ": quotes, comma, backslash and unicode are kept");
        ExpectEqual(records[4].AsGodotDictionary()["Name"].AsString(), "Item 4", label + ": plain text");
        ExpectEqual(records[650].AsGodotDictionary()["Id"].AsInt32(), 650, label + ": number");
        ExpectEqual(Mathf.IsEqualApprox(records[650].AsGodotDictionary()["Price"].AsDouble(), 650 * 0.25 + 1.5), true, label + ": float");
        ExpectEqual(records[650].AsGodotDictionary()["Flag"].AsString().ToLower(), "false", label + ": bool false");
        ExpectEqual(records[651].AsGodotDictionary()["Flag"].AsString().ToLower(), "true", label + ": bool true");
        ExpectEqual(records[651].AsGodotDictionary()["Rarity"].AsString(), "rare", label + ": plain word");
        ExpectEqual(reader.SeekRecord(5), Error.Ok, label + ": seek");
        ExpectEqual(reader.ReadRecord()["Id"].AsInt32(), 5, label + ": record after a seek");
        reader.Close();
        ExpectEqual(DirAccess.RemoveAbsolute(path), Error.Ok, label + ": remove the file");
    }

    private void TestEarlyStop()
    {
        string path = "user://record_readers_early.json";
        JsonWriter writer = JsonWriter.Open(path);
        for (int index = 0; index < 1000; index++)
        {
            writer.WriteRecord(MakeRecord(index));
        }
        writer.Close();
        JsonReader reader = JsonReader.Open(path);
        int read = 0;
        while (!reader.IsEof())
        {
            Dictionary record = reader.ReadRecord();
            read++;
            if (record["Name"].AsString() == "Item 9")
            {
                break;
            }
        }
        ExpectEqual(read, 10, "early stop: records read");
        ExpectEqual(reader.GetRecordIndex(), 10, "early stop: index");
        ExpectEqual(reader.IsEof(), false, "early stop: not at the end");
        ExpectEqual(reader.GetTableName(), "", "early stop: a list at the root has no table name");
        reader.SeekRecord(500);
        ExpectEqual(reader.ReadRecord()["Name"].AsString(), "Item 500", "early stop: seek ahead");
        reader.Close();
        DirAccess.RemoveAbsolute(path);
    }

    private void TestAtomicSave()
    {
        string path = "user://record_readers_atomic.json";
        JsonWriter first = JsonWriter.Open(path);
        first.WriteRecord(new Dictionary { { "Name", "Old" } });
        first.Close();
        JsonWriter writer = JsonWriter.Open(path);
        writer.SetKeyColumn("Id");
        ExpectEqual(writer.GetKeyColumn(), "Id", "atomic save: key column");
        ExpectEqual(writer.WriteRecord(new Dictionary { { "Id", "a" }, { "Name", "New" } }), Error.Ok, "atomic save: first record");
        ExpectEqual(JsonReader.Open(path).ReadRecord()["Name"].AsString(), "Old", "atomic save: the file is the old one while writing");
        ExpectEqual(writer.WriteRecord(new Dictionary { { "Id", "a" }, { "Name", "Again" } }), Error.InvalidData, "atomic save: a repeated key fails");
        ExpectEqual(writer.IsOpen(), false, "atomic save: the writer is closed by the error");
        ExpectEqual(writer.GetError(), Error.InvalidData, "atomic save: error");
        Expect(writer.GetErrorMessage().Contains("repeated"), "atomic save: error message");
        ExpectEqual(Godot.FileAccess.FileExists(path + ".tmp"), false, "atomic save: the temporary file is removed");
        ExpectEqual(JsonReader.Open(path).ReadRecord()["Name"].AsString(), "Old", "atomic save: the old file is untouched");
        JsonWriter done = JsonWriter.Open(path);
        done.WriteRecord(new Dictionary { { "Name", "New" } });
        ExpectEqual(done.Close(), Error.Ok, "atomic save: close");
        ExpectEqual(JsonReader.Open(path).ReadRecord()["Name"].AsString(), "New", "atomic save: the file is replaced on close");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestWriterOptions()
    {
        CsvWriter csv = CsvWriter.OpenBuffer();
        csv.SetColumns(new[] { "a", "b" });
        ExpectEqual(csv.WriteRow(new Godot.Collections.Array { 1, 2 }), Error.Ok, "writer: write_row");
        ExpectEqual(csv.WriteRow(new Godot.Collections.Array { 3 }), Error.Ok, "writer: a short row");
        ExpectEqual(csv.WriteComment("no comments in CSV"), Error.Unavailable, "writer: CSV has no comments");
        csv.Close();
        ExpectEqual(csv.GetText().Replace("\r\n", "\n"), "a,b\n1,2\n3,\n", "writer: CSV text");
        IniWriter ini = IniWriter.OpenBuffer();
        ini.SetTableName("Things");
        ExpectEqual(ini.GetTableName(), "Things", "writer: table name");
        ExpectEqual(ini.WriteComment("generated"), Error.Ok, "writer: INI comment");
        ini.WriteRecord(new Dictionary { { "Name", "Sword" } });
        ini.Close();
        Expect(ini.GetText().Contains("; generated"), "writer: comment text");
        Expect(ini.GetText().Contains("[Things.0]"), "writer: section name");
        XmlWriter xml = XmlWriter.OpenBuffer();
        xml.SetTableName("Things");
        xml.SetRowName("Thing");
        ExpectEqual(xml.GetRowName(), "Thing", "writer: row name");
        xml.WriteRecord(new Dictionary { { "Name", "Sword" } });
        xml.Close();
        Expect(xml.GetText().Contains("<Things>"), "writer: root element");
        Expect(xml.GetText().Contains("<Thing"), "writer: record element");
        JsonWriter keyed = JsonWriter.OpenBuffer();
        keyed.SetKeyColumn("Id");
        keyed.WriteRecord(new Dictionary { { "Id", "sword" }, { "Name", "Sword" } });
        keyed.Close();
        JsonReader reader = JsonReader.OpenBuffer(keyed.GetBuffer());
        Dictionary record = reader.ReadRecord();
        ExpectEqual(record["Key"].AsString(), "sword", "writer: the key column becomes the key");
        ExpectEqual(record["Name"].AsString(), "Sword", "writer: keyed record");
    }

    private void TestCsvRules()
    {
        CsvReader reader = CsvReader.OpenBuffer("a,b\n1,\n2,\"\"\n3,4,5\n".ToUtf8Buffer());
        ExpectEqual(string.Join(",", reader.GetHeader()), "a,b", "csv rules: header");
        Dictionary emptyCell = reader.ReadRecord();
        ExpectEqual(emptyCell.ContainsKey("b"), false, "csv rules: an empty unquoted cell is absent");
        Dictionary quoted = reader.ReadRecord();
        ExpectEqual(quoted["b"].AsString(), "", "csv rules: a quoted empty cell is an empty text");
        Dictionary extra = reader.ReadRecord();
        ExpectEqual(extra["column_3"].AsString(), "5", "csv rules: an extra cell adds a column");
        ExpectEqual(reader.IsEof(), true, "csv rules: eof");
    }

    private void TestCsvReaderRows()
    {
        CsvReader reader = CsvReader.OpenBuffer("a,b\n1,2\n3,4\n5,6\n".ToUtf8Buffer());
        ExpectEqual(string.Join(",", reader.ReadRow()), "1,2", "csv rows: read_row");
        Godot.Collections.Array rows = reader.ReadRows(5);
        ExpectEqual(rows.Count, 2, "csv rows: read_rows stops at the end");
        ExpectEqual(string.Join(",", rows[1].AsStringArray()), "5,6", "csv rows: last row");
        ExpectEqual(reader.ReadRow().Length, 0, "csv rows: an empty row at the end");
        Csv semicolonFormat = new Csv { Delimiter = ";" };
        CsvReader semicolon = CsvReader.OpenBuffer("a;b\n1;2\n".ToUtf8Buffer(), null, semicolonFormat);
        ExpectEqual(string.Join(",", semicolon.GetHeader()), "a,b", "csv rows: delimiter option");
    }

    private void TestErrors()
    {
        CsvReader broken = CsvReader.OpenBuffer("a,b\n1,2\n\"3,4\n".ToUtf8Buffer());
        ExpectEqual(broken.ReadRecord()["a"].AsString(), "1", "errors: the record before the error");
        ExpectEqual(broken.ReadRecord().Count, 0, "errors: a broken record reads as empty");
        ExpectEqual(broken.GetError(), Error.ParseError, "errors: parse error");
        Expect(broken.GetErrorMessage().Length > 0, "errors: message");
        Expect(broken.GetErrorLine() >= 3, "errors: line");
        ExpectEqual(broken.IsEof(), true, "errors: the reader stops");
        SerializerOptions options = new SerializerOptions();
        ExpectEqual(options.MaxRecordSize, 16777216L, "errors: max_record_size default");
        options.MaxRecordSize = 16;
        ExpectEqual(options.MaxRecordSize, 16L, "errors: max_record_size set");
        CsvReader large = CsvReader.OpenBuffer("a\nthis record is much larger than sixteen bytes\n".ToUtf8Buffer(), options, new Csv { Delimiter = ";" });
        large.ReadRecord();
        ExpectEqual(large.GetError(), Error.OutOfMemory, "errors: a record above max_record_size");
    }

    private void TestParseDocument()
    {
        JsonReader json = JsonReader.OpenBuffer("{\"a\": [1, 2]}".ToUtf8Buffer());
        Dictionary jsonDocument = (Dictionary)json.ParseDocument();
        ExpectEqual(((Godot.Collections.Array)jsonDocument["a"]).Count, 2, "parse_document: json document");
        ExpectEqual(json.GetError(), Error.Ok, "parse_document: json no error");
        IniReader ini = IniReader.OpenBuffer("[Items.0]\nId=1\n".ToUtf8Buffer());
        ExpectEqual(ini.ParseDocument().VariantType, Variant.Type.Dictionary, "parse_document: ini sections");
        TomlReader toml = TomlReader.OpenBuffer("[[Items]]\nId = 1\n".ToUtf8Buffer());
        ExpectEqual(((Godot.Collections.Array)((Dictionary)toml.ParseDocument())["Items"]).Count, 1, "parse_document: toml document");
        YamlReader yaml = YamlReader.OpenBuffer("- Id: 1\n".ToUtf8Buffer());
        ExpectEqual(((Godot.Collections.Array)yaml.ParseDocument()).Count, 1, "parse_document: yaml document");
        JsonReader broken = JsonReader.OpenBuffer("[{\"Id\": 1},\n{\"Id\": 2,]".ToUtf8Buffer());
        ExpectEqual(broken.ParseDocument().VariantType, Variant.Type.Nil, "parse_document: a broken document gives null");
        Expect(broken.GetError() != Error.Ok, "parse_document: error set");
        Expect(broken.GetErrorMessage().StartsWith("Line 2"), "parse_document: error line is 1-based");
        ExpectEqual(broken.GetErrorLine(), 2, "parse_document: get_error_line is 1-based");
    }

    private void TestDataTableReader()
    {
        DataTable table = new DataTable();
        table.AddColumn("Id", Variant.Type.Int);
        table.AddColumn("Name", Variant.Type.String);
        for (int index = 0; index < 4; index++)
        {
            table.AddRow(new Dictionary { { "Id", index }, { "Name", $"Item {index}" } });
        }
        foreach (string extension in Extensions)
        {
            string path = $"user://record_readers_table.{extension}";
            ExpectEqual(table.Save(path), Error.Ok, $"table {extension}: save");
            DataTableReader reader = new DataTableReader();
            ExpectEqual(reader.Open(path), Error.Ok, $"table {extension}: open");
            int rows = 0;
            while (!reader.IsEof())
            {
                Dictionary row = reader.ReadRow();
                ExpectEqual(row["Name"].AsString(), $"Item {rows}", $"table {extension}: row {rows}");
                rows++;
            }
            ExpectEqual(rows, 4, $"table {extension}: rows");
            reader.Close();
            DataTable loaded = DataTable.LoadTable(path);
            ExpectEqual(loaded.GetRowCount(), 4, $"table {extension}: load");
            DirAccess.RemoveAbsolute(path);
        }
    }

    private void TestLoadWithoutSchema()
    {
        string path = "user://record_readers_untyped.csv";
        FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreString("a,b,c,d\n1,1.50,true,1\n2,2,false,2.5\n3,x,true,3\n");
        file.Close();
        DataTable table = DataTable.LoadTable(path);
        ExpectEqual(table.GetRowCount(), 3, "untyped load: rows");
        ExpectEqual(table.GetColumnType(table.FindColumn("a")), Variant.Type.Int, "untyped load: whole numbers are int");
        ExpectEqual(table.GetColumnType(table.FindColumn("b")), Variant.Type.String, "untyped load: numbers and a text make a text column");
        ExpectEqual(table.GetCell(0, table.FindColumn("b")).AsString(), "1.50", "untyped load: the text of an earlier cell is kept");
        ExpectEqual(table.GetCell(1, table.FindColumn("b")).AsString(), "2", "untyped load: a whole number keeps its text");
        ExpectEqual(table.GetColumnType(table.FindColumn("c")), Variant.Type.Bool, "untyped load: true and false are bool");
        ExpectEqual(table.GetColumnType(table.FindColumn("d")), Variant.Type.Float, "untyped load: int and float make float");
        ExpectEqual(table.GetCell(0, table.FindColumn("d")).AsDouble(), 1.0, "untyped load: the int is a float");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestXmlElements()
    {
        XmlWriter writer = new XmlWriter();
        writer.BeginElement("root");
        writer.WriteElement("child", "text");
        writer.EndElement();
        Expect(writer.GetOutput().Contains("<child>text</child>"), "xml elements: element mode still works");
    }

    private void TestCleanup()
    {
        string path = "user://record_readers_cleanup.csv";
        CsvWriter writer = CsvWriter.Open(path);
        writer.WriteRecord(new Dictionary { { "a", 1 } });
        writer.Close();
        CsvReader reader = CsvReader.Open(path);
        reader.ReadRecord();
        ExpectEqual(reader.IsEof(), true, "cleanup: at the end");
        ExpectEqual(DirAccess.RemoveAbsolute(path), Error.Ok, "cleanup: the file is released at the end, before close()");
        reader.Close();
        CsvWriter dropped = CsvWriter.Open(path);
        dropped.WriteRecord(new Dictionary { { "a", 1 } });
        dropped.Dispose();
        ExpectEqual(Godot.FileAccess.FileExists(path), true, "cleanup: freeing a writer closes it");
        ExpectEqual(Godot.FileAccess.FileExists(path + ".tmp"), false, "cleanup: no temporary file after freeing");
        DirAccess.RemoveAbsolute(path);
    }

    // Regression check for engine #711: Variants that still wait for their finalizer when Godot quits must not crash
    // the process (0xC0000005 in Variant.Disposer.Finalize). The gate holds the finalizer thread until Godot starts to
    // shut down, so the Variants behind it are finalized during the native teardown unless the engine runs them first.
    private static void LeavePendingVariantsAtQuit()
    {
        _shutdownSignal = new ShutdownSignal();
        MakePendingVariants();
        System.GC.Collect();
    }

    [System.Runtime.CompilerServices.MethodImpl(System.Runtime.CompilerServices.MethodImplOptions.NoInlining)]
    private static void MakePendingVariants()
    {
        _ = new FinalizerGate();
        for (int i = 0; i < 2000; i++)
        {
            JsonReader json = JsonReader.OpenBuffer("{\"a\": [1, \"b\"]}".ToUtf8Buffer());
            Variant document = json.ParseDocument();
            Variant text = Variant.From($"text {i}");
            Variant item = Variant.From(new RefCounted());
        }
    }

    private sealed partial class ShutdownSignal : RefCounted
    {
        public static readonly System.Threading.ManualResetEventSlim Started = new();

        protected override void Dispose(bool disposing)
        {
            Started.Set();
            base.Dispose(disposing);
        }
    }

    private sealed class FinalizerGate
    {
        ~FinalizerGate()
        {
            ShutdownSignal.Started.Wait(1000);
        }
    }
}
