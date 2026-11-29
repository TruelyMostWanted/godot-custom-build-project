using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DataTables;

/// <summary>Full API test of Data Tables (DataTable): every method, property, signal and enum. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<string> _signals = [];

    protected override Task RunTests()
    {
        TestColumns();
        TestRowsAndCells();
        TestAbsentCells();
        TestColumnArrays();
        TestSignals();
        TestColumnType();
        TestSchema();
        TestFindAndSort();
        TestValidate();
        TestRecords();
        TestCsv();
        TestSaveAndLoad();
        TestStorageVirtuals();
        TestRenameAndRetypeVirtuals();
        return Task.CompletedTask;
    }

    private static DataTable MakeUnits()
    {
        var table = new DataTable();
        table.AddColumn("id", Variant.Type.Int);
        table.AddColumn("name", Variant.Type.String);
        table.AddColumn("hp", Variant.Type.Int);
        table.AddRow(new Dictionary { { "id", 1 }, { "name", "Archer" }, { "hp", 40 } });
        table.AddRow(new Dictionary { { "id", 2 }, { "name", "Knight" } });
        table.AddRow(new Dictionary { { "id", 3 }, { "name", "Mage" }, { "hp", 30 } });
        return table;
    }

    private void TestColumns()
    {
        var table = new DataTable();
        Expect(table.Schema == null, "a new table has no schema");
        table.AddColumn("id", Variant.Type.Int);
        Expect(table.Schema != null, "the first column creates the schema");
        table.AddColumn("any");
        table.AddColumn("name", Variant.Type.String, 1);
        ExpectEqual(table.GetColumnCount(), 3, "AddColumn adds columns");
        ExpectEqual(table.GetColumnName(1).ToString(), "name", "AddColumn inserts at the position");
        ExpectEqual(table.GetColumnType(0), Variant.Type.Int, "GetColumnType returns the type");
        ExpectEqual(table.GetColumnType(2), Variant.Type.Nil, "a column without a type is Nil");
        ExpectEqual(table.FindColumn("any"), 2, "FindColumn finds a column");
        ExpectEqual(table.FindColumn("missing"), -1, "FindColumn returns -1");
        ExpectEqual(table.Schema.Fields.Count, 3, "columns are fields of the schema");
        table.RenameColumn(2, "value");
        ExpectEqual(table.Schema.FindField("value"), 2, "RenameColumn renames the field");
        table.RemoveColumn(1);
        ExpectEqual(table.GetColumnCount(), 2, "RemoveColumn removes the column");
        ExpectEqual(table.Schema.Fields.Count, 2, "RemoveColumn removes the field");
    }

    private void TestRowsAndCells()
    {
        DataTable table = MakeUnits();
        ExpectEqual(table.GetRowCount(), 3, "AddRow adds rows");
        ExpectEqual(table.GetCell(0, 1).AsString(), "Archer", "GetCell reads a cell");
        table.SetCell(0, 2, "45");
        ExpectEqual(table.GetCell(0, 2).AsInt32(), 45, "SetCell converts text to the column type");
        table.SetCell(0, 2, 46.0);
        ExpectEqual(table.GetCell(0, 2).VariantType, Variant.Type.Int, "SetCell converts a whole float to int");
        table.InsertRow(0, new Dictionary { { "name", "Scout" } });
        ExpectEqual(table.GetRowCount(), 4, "InsertRow inserts a row");
        ExpectEqual(table.GetCell(1, 1).AsString(), "Archer", "InsertRow moves the rows down");
        table.RemoveRows(0);
        ExpectEqual(table.GetCell(0, 1).AsString(), "Archer", "RemoveRows removes one row by default");
        table.RemoveRows(1, 2);
        ExpectEqual(table.GetRowCount(), 1, "RemoveRows removes several rows");
        table.SetRow(0, new Dictionary { { "id", 9 }, { "hp", 31 } });
        Dictionary row = table.GetRow(0);
        ExpectEqual(row.Count, 2, "SetRow replaces the row");
        ExpectEqual(row["hp"].AsInt32(), 31, "SetRow sets the cells");
    }

    private void TestAbsentCells()
    {
        DataTable table = MakeUnits();
        Expect(!table.HasCell(1, 2), "a key the row does not have is an absent cell");
        ExpectEqual(table.GetCell(1, 2).VariantType, Variant.Type.Nil, "GetCell of an absent cell is null");
        Expect(!table.GetRow(1).ContainsKey("hp"), "GetRow leaves absent cells out");
        table.EraseCell(0, 2);
        Expect(!table.HasCell(0, 2), "EraseCell makes a cell absent");
        table.AddColumn("note");
        table.SetCell(0, 3, default);
        Expect(table.HasCell(0, 3), "null is a value in a column without a type");
    }

    private void TestColumnArrays()
    {
        DataTable table = MakeUnits();
        table.AddColumn("alive", Variant.Type.Bool);
        table.AddColumn("speed", Variant.Type.Float);
        table.AddColumn("tint", Variant.Type.Color);
        table.SetCell(0, 3, true);
        table.SetCell(0, 4, 1.5);
        table.SetCell(0, 5, Colors.Red);
        Expect(table.GetColumn(2).AsInt64Array().SequenceEqual([40L, 0L, 30L]), "an int column is a PackedInt64Array");
        ExpectEqual(table.GetColumn(1).VariantType, Variant.Type.PackedStringArray, "a String column is a PackedStringArray");
        Expect(table.GetColumn(3).AsByteArray().SequenceEqual(new byte[] { 1, 0, 0 }), "a bool column is a PackedByteArray");
        Expect(table.GetColumn(4).AsFloat64Array().SequenceEqual([1.5, 0.0, 0.0]), "a float column is a PackedFloat64Array");
        Array tints = table.GetColumn(5).AsGodotArray();
        ExpectEqual(tints[0].AsColor(), Colors.Red, "other columns are an Array");
    }

    private void TestSignals()
    {
        DataTable table = MakeUnits();
        table.CellsChanged += (row, column, rowCount, columnCount) => _signals.Add($"cells_changed {row} {column} {rowCount} {columnCount}");
        table.RowsInserted += (row, count) => _signals.Add($"rows_inserted {row} {count}");
        table.RowsRemoved += (row, count) => _signals.Add($"rows_removed {row} {count}");
        table.ColumnsChanged += () => _signals.Add("columns_changed");
        table.Changed += () => _signals.Add("changed");
        _signals.Clear();
        table.SetCell(1, 2, 50);
        Expect(_signals.SequenceEqual(["cells_changed 1 2 1 1", "changed"]), "SetCell emits CellsChanged and Changed");
        _signals.Clear();
        table.AddRow();
        ExpectEqual(_signals[0], "rows_inserted 3 1", "AddRow emits RowsInserted");
        _signals.Clear();
        table.RemoveRows(0, 2);
        ExpectEqual(_signals[0], "rows_removed 0 2", "RemoveRows emits RowsRemoved");
        _signals.Clear();
        table.AddColumn("level", Variant.Type.Int);
        ExpectEqual(_signals[0], "columns_changed", "AddColumn emits ColumnsChanged");
        _signals.Clear();
        table.SortRows(0);
        ExpectEqual(_signals[0], "cells_changed 0 0 2 4", "SortRows emits CellsChanged for all cells");
    }

    private void TestColumnType()
    {
        DataTable table = MakeUnits();
        DataValidation toText = table.SetColumnType(2, Variant.Type.String);
        Expect(toText.IsValid(), "every int converts to String");
        ExpectEqual(table.GetCell(0, 2).AsString(), "40", "SetColumnType converts the cells");
        DataValidation toInt = table.SetColumnType(1, Variant.Type.Int);
        ExpectEqual(toInt.GetIssueCount(), 3, "names do not convert to int");
        ExpectEqual(toInt.GetIssueKind(0), DataValidation.IssueKind.TypeMismatch, "the issue is a type mismatch");
        Expect(!table.HasCell(0, 1), "a cell that does not convert becomes absent");
    }

    private void TestSchema()
    {
        DataTable table = MakeUnits();
        var level = new DataField();
        level.Name = "level";
        level.Type = Variant.Type.Int;
        table.Schema.AddField(level);
        ExpectEqual(table.GetColumnCount(), 4, "a field added to the schema adds a column");
        table.Schema.RemoveField(1);
        ExpectEqual(table.GetColumnName(1).ToString(), "hp", "a field removed from the schema removes its column");
        DataSchema shared = DataSchema.CreateFromDictionary(new Dictionary { { "hp", (int)Variant.Type.Int }, { "id", (int)Variant.Type.Int } });
        table.Schema = shared;
        ExpectEqual(table.GetCell(0, 0).AsInt32(), 40, "a new schema keeps cells of fields with the same name");
        var other = new DataTable();
        other.Schema = shared;
        table.AddColumn("name", Variant.Type.String);
        ExpectEqual(other.GetColumnCount(), 3, "tables with one schema share their columns");
        table.Schema = null;
        ExpectEqual(table.GetColumnCount(), 0, "a null schema removes all columns");
    }

    private void TestFindAndSort()
    {
        DataTable table = MakeUnits();
        table.AddRow(new Dictionary { { "id", 4 }, { "name", "Rogue" }, { "hp", 30 } });
        Expect(table.FindRows(2, 30).SequenceEqual([2, 3]), "FindRows finds equal cells");
        Expect(table.FindRows(2, "40").SequenceEqual([0]), "FindRows converts the value");
        table.SortRows(2);
        Expect(table.GetColumn(0).AsInt64Array().SequenceEqual([3L, 4L, 1L, 2L]), "SortRows is stable, absent cells last");
        table.SortRows(2, DataTable.SortOrder.Descending);
        Expect(table.GetColumn(0).AsInt64Array().SequenceEqual([1L, 3L, 4L, 2L]), "Descending sorts largest first");
        table.SortRows(1, DataTable.SortOrder.Ascending);
        ExpectEqual(table.GetCell(3, 1).AsString(), "Rogue", "Ascending sorts smallest first");
    }

    private void TestValidate()
    {
        DataTable table = MakeUnits();
        Expect(table.Validate().IsValid(), "a table without rules is valid");
        table.Schema.GetField("hp").Required = true;
        var options = new DataValidationOptions();
        options.MaxIssues = 10;
        DataValidation validation = table.Validate(options);
        ExpectEqual(validation.GetIssueCount(), 1, "Validate reports the missing hp");
        ExpectEqual(validation.GetIssueKind(0), DataValidation.IssueKind.MissingField, "the issue is a missing field");
    }

    private void TestRecords()
    {
        var records = new Array
        {
            new Dictionary { { "id", 1 }, { "speed", 1.5 } },
            new Dictionary { { "id", 2 }, { "speed", 2 }, { "tag", "x" } },
            new Dictionary { { "id", 3 }, { "tag", 7 } },
        };
        DataTable table = DataTable.CreateFromRecords(records);
        ExpectEqual(table.GetColumnCount(), 3, "the columns are the union of the keys");
        ExpectEqual(table.GetColumnType(1), Variant.Type.Nil, "int and float give a Variant column");
        ExpectEqual(table.GetCell(1, 1).VariantType, Variant.Type.Int, "an int value keeps its type");
        ExpectEqual(table.GetColumnType(2), Variant.Type.Nil, "mixed types give a Variant column");
        Expect(!table.HasCell(0, 2), "a missing key is an absent cell");
        Dictionary third = table.ToRecords()[2].AsGodotDictionary();
        ExpectEqual(third.Count, 2, "ToRecords leaves absent cells out");
        ExpectEqual(third["tag"].AsInt32(), 7, "ToRecords keeps the values");
    }

    private void TestCsv()
    {
        var csv = new Csv();
        csv.Data = new Array { new string[] { "1", "Archer", "40" }, new string[] { "2", "Knight", "" } };
        csv.Header = ["id", "name", "hp"];
        DataSchema schema = DataSchema.CreateFromDictionary(new Dictionary { { "id", (int)Variant.Type.Int }, { "hp", (int)Variant.Type.Int } });
        DataTable table = DataTable.CreateFromCsv(csv, schema);
        ExpectEqual(table.GetColumnType(2), Variant.Type.Int, "CreateFromCsv takes types from the schema");
        ExpectEqual(table.GetColumnType(1), Variant.Type.String, "other CSV columns are String");
        Expect(!table.HasCell(1, 2), "an empty typed CSV cell is absent");
        Csv written = table.ToCsv();
        Expect(written.Header.SequenceEqual(["id", "name", "hp"]), "ToCsv writes the header");
        Expect(written.GetRow(1).SequenceEqual(["2", "Knight", ""]), "ToCsv writes absent cells empty");
    }

    private void TestSaveAndLoad()
    {
        DataTable table = MakeUnits();
        const string path = "user://data_tables_test_cs.tres";
        ExpectEqual(ResourceSaver.Save(table, path), Error.Ok, "a table saves as .tres");
        var loaded = ResourceLoader.Load<DataTable>(path, null, ResourceLoader.CacheMode.Ignore);
        ExpectEqual(Json.Stringify(loaded.ToRecords()), Json.Stringify(table.ToRecords()), "a loaded table has the same rows");
        Expect(!loaded.HasCell(1, 2), "absent cells stay absent");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestStorageVirtuals()
    {
        var table = new RowsTable();
        table.AddColumn("id", Variant.Type.Int);
        table.AddRow(new Dictionary { { "id", 2 } });
        table.AddRow();
        table.AddRow(new Dictionary { { "id", 1 } });
        ExpectEqual(table.Cells.Count, 3, "rows go through _InsertRows");
        ExpectEqual(table.GetCell(2, 0).AsInt32(), 1, "cells go through _SetCell and _GetCell");
        Expect(!table.HasCell(1, 0), "_HasCell tells absent cells");
        table.SortRows(0);
        Expect(table.GetColumn(0).AsInt64Array().SequenceEqual([1L, 2L, 0L]), "GetColumn and SortRows work over the virtuals");
        table.RemoveRows(0);
        ExpectEqual(table.GetRowCount(), 2, "rows are removed through _RemoveRows");
    }

    private void TestRenameAndRetypeVirtuals()
    {
        var table = new RowsTable();
        table.AddColumn("hp", Variant.Type.Int);
        table.AddRow(new Dictionary { { "hp", 40 } });
        table.RenameColumn(0, "health");
        ExpectEqual(string.Join(",", table.Renames), "hp>health", "RenameColumn calls _RenameColumn while the old name is still set");
        ExpectEqual(table.GetColumnName(0).ToString(), "health", "the column is renamed after _RenameColumn");
        table.SetColumnType(0, Variant.Type.String);
        ExpectEqual(table.GetColumnType(0), Variant.Type.String, "SetColumnType changes the type when _RetypeColumn returns true");
        ExpectEqual(table.GetCell(0, 0).AsString(), "40", "_RetypeColumn converted the cells in place");
    }
}
