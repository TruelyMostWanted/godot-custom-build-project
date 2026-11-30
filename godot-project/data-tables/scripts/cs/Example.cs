using Godot;
using Godot.Collections;

namespace TruelyInteractive.DataTables;

/// <summary>Minimal example of Data Tables: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Create a table.
        var units = new DataTable();
        units.AddColumn("id", Variant.Type.Int);
        units.AddColumn("name", Variant.Type.String);
        units.AddColumn("hp", Variant.Type.Int);
        units.AddRow(new Dictionary { { "id", 1 }, { "name", "Archer" }, { "hp", 40 } });
        units.AddRow(new Dictionary { { "id", 2 }, { "name", "Knight" } });
        units.AddRow(new Dictionary { { "id", 3 }, { "name", "Mage" }, { "hp", 30 } });
        GD.Print("Rows: ", units.GetRowCount());

        // Read and write cells.
        int hpColumn = units.FindColumn("hp");
        units.SetCell(1, hpColumn, "55");
        int knightHp = units.GetCell(1, hpColumn).AsInt32();
        GD.Print("Knight hp: ", knightHp);

        // Absent cells.
        units.EraseCell(1, hpColumn);
        bool hasHp = units.HasCell(1, hpColumn);
        Dictionary knight = units.GetRow(1);
        GD.Print("Knight has hp: ", hasHp);
        GD.Print("Knight row: ", knight);

        // Read a whole column.
        long[] hpValues = units.GetColumnValues(hpColumn).AsInt64Array();
        GD.Print("All hp: ", string.Join(", ", hpValues));

        // React to changes.
        units.CellsChanged += OnCellsChanged;
        units.RowsInserted += OnRowsInserted;
        units.SetCell(0, hpColumn, 45);
        units.AddRow(new Dictionary { { "id", 4 }, { "name", "Rogue" }, { "hp", 35 } });

        // Find and sort rows.
        int[] strong = units.FindRows(hpColumn, 45);
        GD.Print("Rows with 45 hp: ", string.Join(", ", strong));
        units.SortRows(hpColumn, DataTable.SortOrder.Descending);
        GD.Print("Names by hp: ", string.Join(", ", units.GetColumnValues(units.FindColumn("name")).AsStringArray()));

        // Validate with the rules of the columns.
        DataTableColumn hpField = units.Schema.GetColumn("hp");
        hpField.Required = true;
        DataTableValidation validation = units.Validate();
        GD.Print("Issues: ", validation.GetIssueCount());

        // Records (JSON, YAML, TOML).
        Array records = Json.ParseString("[{\"id\": 1, \"tags\": [\"fast\"]}, {\"id\": 2}]").AsGodotArray();
        DataTable fromJson = DataTable.CreateFromRecords(records);
        GD.Print("JSON columns: ", fromJson.GetColumnCount());
        GD.Print("Back to JSON: ", Json.Stringify(fromJson.Rows));

        // CSV.
        Csv csv = units.ToCsv();
        GD.Print("CSV header: ", string.Join(", ", csv.Header));
        DataTable fromCsv = DataTable.CreateFromCsv(csv, units.Schema);
        GD.Print("CSV hp type: ", fromCsv.GetColumnType(fromCsv.FindColumn("hp")));

        // Share the columns between tables.
        DataTableSchema shared = DataTableSchema.CreateFromDictionary(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        var heroes = new DataTable();
        heroes.Schema = shared;
        var villains = new DataTable();
        villains.Schema = shared;
        heroes.AddColumn("level", Variant.Type.Int);
        GD.Print("Villain columns: ", villains.GetColumnCount());

        // Names, bulk rows and find_row() by the key column.
        units.TableName = "units";
        units.RowName = "unit";
        units.AddRows(new Array<Dictionary> { new Dictionary { { "id", 5 }, { "name", "Druid" } } });
        units.Schema.KeyColumn = "id";
        GD.Print("Row of id 2: ", units.FindRow(2));

        // A schema from a class, also from an empty typed array.
        DataTableSchema fromClass = DataTableSchema.CreateFromClass(new Array<UnitRecord>());
        GD.Print("Class columns: ", fromClass.Columns.Count);

        GetTree().Quit();
    }

    private static void OnCellsChanged(long row, long column, long rowCount, long columnCount)
    {
        GD.Print($"Cells changed at {row}, {column} ({rowCount} x {columnCount})");
    }

    private static void OnRowsInserted(long row, long count)
    {
        GD.Print($"{count} row inserted at {row}");
    }
}
