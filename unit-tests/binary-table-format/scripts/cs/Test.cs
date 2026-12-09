using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.BinaryTableFormat;

/// <summary>Full API test of the binary table format (.gdtable). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override Task RunTests()
    {
        TestRoundTrip();
        TestHeader();
        TestVersion();
        TestStreamedRows();
        TestRaw();
        TestOptions();
        TestReader();
        TestReaderErrors();
        TestReaderCsv();
        TestReaderFree();
        TestResourceLoader();
        return Task.CompletedTask;
    }

    private static DataTable MakeItems()
    {
        var table = new DataTable();
        table.TableName = "Items";
        table.AddColumn("id", Variant.Type.Int);
        table.AddColumn("name", Variant.Type.String);
        table.AddColumn("hp", Variant.Type.Int);
        table.AddRow(new Dictionary { { "id", 1 }, { "name", "Archer" }, { "hp", 40 } });
        table.AddRow(new Dictionary { { "id", 2 }, { "name", "Knight" } });
        table.AddRow(new Dictionary { { "id", 3 }, { "name", "Mage" }, { "hp", 30 } });
        return table;
    }

    private void TestRoundTrip()
    {
        foreach (var layout in new[] { SerializerOptions.TableLayout.Rows, SerializerOptions.TableLayout.Columns })
        {
            var options = new SerializerOptions { BinaryLayout = layout };
            var table = DataTable.CreateFromBytes(MakeItems().ToBytes(DataTable.Format.Binary, options), DataTable.Format.Binary, null, options);
            ExpectEqual(table.GetRowCount(), 3L, $"binary round trip, {layout}: row count");
            ExpectEqual(table.GetCell(0, table.FindColumn("name")).AsString(), "Archer", $"binary round trip, {layout}: string cell");
            ExpectEqual(table.GetCell(0, table.FindColumn("hp")).AsInt32(), 40, $"binary round trip, {layout}: int cell");
            ExpectEqual(table.HasCell(1, table.FindColumn("hp")), false, $"binary round trip, {layout}: absent cell");
            ExpectEqual(table.TableName.ToString(), "Items", $"binary round trip, {layout}: table name");
        }
        const string path = "user://binary_round_trip.gdtable";
        MakeItems().Save(path);
        ExpectEqual(DataTable.LoadTable(path).GetCell(2, 2).AsInt32(), 30, "file round trip");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestHeader()
    {
        byte[] bytes = MakeItems().ToBytes(DataTable.Format.Binary, null);
        ExpectEqual(System.Text.Encoding.ASCII.GetString(bytes, 0, 4), "GDTB", "header magic");
        ExpectEqual(System.BitConverter.ToUInt16(bytes, 4), (ushort)1, "header major version is 1");
        ExpectEqual(System.BitConverter.ToUInt16(bytes, 6), (ushort)1, "header minor version is 1 (row headers, #552)");
    }

    private void TestVersion()
    {
        byte[] newerMajor = MakeItems().ToBytes(DataTable.Format.Binary, null);
        newerMajor[4] = 2;
        // Expected error: a higher major version is refused.
        Expect(DataTable.CreateFromBytes(newerMajor, DataTable.Format.Binary, null, null) == null, "higher major version gives null");
        byte[] newerMinor = MakeItems().ToBytes(DataTable.Format.Binary, null);
        newerMinor[6] = 5;
        ExpectEqual(DataTable.CreateFromBytes(newerMinor, DataTable.Format.Binary, null, null).GetRowCount(), 3L, "higher minor version is read");
    }

    private void TestStreamedRows()
    {
        byte[] bytes = MakeItems().ToBytes(DataTable.Format.Binary, null);
        System.Array.Fill(bytes, (byte)0xFF, 16, 4);
        ExpectEqual(DataTable.CreateFromBytes(bytes, DataTable.Format.Binary, null, null).GetRowCount(), 3L, "streamed row count (0xFFFFFFFF) reads to the end");
        const string path = "user://binary_streamed.gdtable";
        FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreBuffer(bytes);
        file.Close();
        var reader = new DataTableReader();
        reader.Open(path);
        ExpectEqual(reader.GetRowCount(), -1L, "streamed file: row count is unknown");
        reader.Close();
        DirAccess.RemoveAbsolute(path);
    }

    private void TestRaw()
    {
        var table = new DataTable();
        table.AddColumn("Id", Variant.Type.Int);
        table.AddColumn("Name", Variant.Type.String);
        table.AddRow(new Dictionary { { "Id", 7 }, { "Name", "ab" } });
        var options = new SerializerOptions { BinaryLayout = SerializerOptions.TableLayout.Raw };
        byte[] bytes = table.ToBytes(DataTable.Format.Binary, options);
        Expect(System.Linq.Enumerable.SequenceEqual(bytes, new byte[] { 1, 0, 0, 0, 7, 0, 0, 0, 2, 0, 0, 0, 97, 98 }), "raw bytes of Id=7, Name=ab");
        DataTable fromRaw = DataTable.CreateFromBytes(bytes, DataTable.Format.Binary, table.Schema, options);
        ExpectEqual(fromRaw.GetCell(0, 0).AsInt32(), 7, "raw read with schema: Id");
        ExpectEqual(fromRaw.GetCell(0, 1).AsString(), "ab", "raw read with schema: Name");
        // Expected error: a raw file needs a schema.
        Expect(DataTable.CreateFromBytes(bytes, DataTable.Format.Binary, null, options) == null, "raw read without schema gives null");
    }

    private void TestOptions()
    {
        var options = new SerializerOptions();
        ExpectEqual(options.BinaryLayout, SerializerOptions.TableLayout.Rows, "default binary layout is rows");
        options.BinaryLayout = SerializerOptions.TableLayout.Columns;
        ExpectEqual(options.BinaryLayout, SerializerOptions.TableLayout.Columns, "binary layout is set to columns");
        ExpectEqual((int)SerializerOptions.TableLayout.Rows, 0, "enum: rows is 0");
        ExpectEqual((int)SerializerOptions.TableLayout.Columns, 1, "enum: columns is 1");
        ExpectEqual((int)SerializerOptions.TableLayout.Raw, 2, "enum: raw is 2");
        Expect((int)SerializerOptions.TableLayout.Max > (int)SerializerOptions.TableLayout.Raw, "enum: max is above raw");
        ExpectEqual((int)DataTable.Format.Binary, 6, "format binary value is 6");
    }

    private void TestReader()
    {
        const string path = "user://binary_reader.gdtable";
        MakeItems().Save(path);
        var reader = new DataTableReader();
        ExpectEqual(reader.IsOpen(), false, "reader starts closed");
        ExpectEqual(reader.Open(path), Error.Ok, "open a binary file");
        ExpectEqual(reader.IsOpen(), true, "reader is open");
        Array<DataTableColumn> columns = reader.GetColumns();
        ExpectEqual(columns.Count, 3, "column count");
        ExpectEqual(columns[0].Name.ToString(), "id", "column 1 name");
        ExpectEqual((int)columns[1].Type, (int)Variant.Type.String, "column 2 type");
        ExpectEqual(reader.GetRowCount(), 3L, "row count of a rows file");
        ExpectEqual(reader.GetRowIndex(), 0L, "row index at the start");
        Dictionary first = reader.ReadRow();
        ExpectEqual(first["id"].AsInt32(), 1, "first row id");
        ExpectEqual(reader.GetRowIndex(), 1L, "row index after one row");
        Dictionary second = reader.ReadRow();
        ExpectEqual(second.ContainsKey("hp"), false, "absent cell is not in the row");
        var rest = new DataTable();
        ExpectEqual(reader.ReadRows(rest, 5), Error.FileEof, "read_rows at the end of the file");
        ExpectEqual(rest.GetRowCount(), 1L, "read_rows stops at the end");
        ExpectEqual(reader.IsEof(), true, "eof after the last row");
        ExpectEqual(reader.ReadRow().Count, 0, "read_row at the end is empty");
        ExpectEqual(reader.ReadObject(new BinaryTableItem()), Error.FileEof, "read_object at the end");
        ExpectEqual(reader.SeekRow(0), Error.Ok, "seek back to row 0");
        var item = new BinaryTableItem();
        ExpectEqual(reader.ReadObject(item), Error.Ok, "read_object sets the properties");
        ExpectEqual(item.id, 1L, "read_object: id");
        ExpectEqual(item.name, "Archer", "read_object: name");
        ExpectEqual(item.hp, 40L, "read_object: hp");
        ExpectEqual(reader.SeekRow(2), Error.Ok, "seek forward to row 2");
        ExpectEqual(reader.ReadRow()["id"].AsInt32(), 3, "row 2 after seek forward");
        // Expected error: seeking after the end fails.
        Expect(reader.SeekRow(10) != Error.Ok, "seek after the end fails");
        reader.Close();
        ExpectEqual(reader.IsOpen(), false, "reader is closed");
        ExpectEqual(reader.GetRowCount(), 0L, "row count is 0 when closed");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestReaderErrors()
    {
        const string path = "user://binary_bad.gdtable";
        FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreString("not a table");
        file.Close();
        var reader = new DataTableReader();
        // Expected error: the file is not a table.
        ExpectEqual(reader.Open(path), Error.CantOpen, "bad file opens with ERR_CANT_OPEN");
        ExpectEqual(reader.IsOpen(), false, "bad file leaves the reader closed");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestReaderCsv()
    {
        const string path = "user://binary_items.csv";
        MakeItems().Save(path);
        var options = new SerializerOptions { InferTypes = true };
        var reader = new DataTableReader();
        reader.Open(path, options);
        ExpectEqual(reader.GetRowCount(), -1L, "csv row count is unknown");
        Dictionary row = reader.ReadRow();
        ExpectEqual(row["id"].AsInt32(), 1, "csv int cell value");
        Expect(row["id"].VariantType == Variant.Type.Int, "csv int cell is typed by infer_types");
        reader.Close();
        DirAccess.RemoveAbsolute(path);
    }

    private void TestReaderFree()
    {
        const string path = "user://binary_free.gdtable";
        MakeItems().Save(path);
        var reader = new DataTableReader();
        reader.Open(path);
        reader.ReadRow();
        reader.Dispose();
        ExpectEqual(DirAccess.RemoveAbsolute(path), Error.Ok, "file deleted after the reader is freed mid-file");
    }

    private void TestResourceLoader()
    {
        const string path = "user://binary_resource.gdtable";
        ExpectEqual(ResourceSaver.Save(MakeItems(), path), Error.Ok, "ResourceSaver writes a .gdtable file");
        ExpectEqual(ResourceLoader.GetResourceType(path), "DataTable", "the loader types a .gdtable file as DataTable");
        var loaded = GD.Load<DataTable>(path);
        Expect(loaded != null, "GD.Load of a .gdtable file gives a DataTable");
        ExpectEqual(loaded.GetRowCount(), 3L, "loaded table: row count");
        ExpectEqual(loaded.GetCell(0, loaded.FindColumn("name")).AsString(), "Archer", "loaded table: string cell");
        ExpectEqual(loaded.HasCell(1, loaded.FindColumn("hp")), false, "loaded table: absent cell");
        ExpectEqual(loaded.TableName.ToString(), "Items", "loaded table: table name");
        DirAccess.RemoveAbsolute(path);
        if (FileAccess.FileExists(path + ".uid"))
        {
            DirAccess.RemoveAbsolute(path + ".uid");
        }
    }
}
