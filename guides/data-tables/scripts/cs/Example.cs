using System.Collections.Generic;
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

        // Formats: save the same table in every format, then load it back.
        var items = new DataTable();
        items.TableName = "Items";
        items.RowName = "Item";
        items.AddColumn("Id", Variant.Type.Int);
        items.AddColumn("Name", Variant.Type.String);
        items.AddRow(new Dictionary { { "Id", 1 }, { "Name", "Sword" } });
        items.AddRow(new Dictionary { { "Id", 2 }, { "Name", "Shield" } });
        items.Save("user://items.json");
        items.Save("user://items.csv");
        items.Save("user://items.ini");
        items.Save("user://items.xml");
        items.Save("user://items.yaml");
        items.Save("user://items.toml");
        items.Save("user://items.db");
        DataTable loaded = DataTable.LoadTable("user://items.yaml", items.Schema);
        GD.Print("Loaded rows: ", loaded.GetRowCount());
        DataTable csvTable = DataTable.LoadTable("user://items.csv");
        GD.Print("CSV columns: ", csvTable.GetColumnCount());

        // The same table as text, in each format.
        GD.Print(items.ToText(DataTable.Format.Json));
        GD.Print(items.ToText(DataTable.Format.Csv));
        GD.Print(items.ToText(DataTable.Format.Ini));
        GD.Print(items.ToText(DataTable.Format.Xml));
        GD.Print(items.ToText(DataTable.Format.Yaml));
        GD.Print(items.ToText(DataTable.Format.Toml));
        GD.Print(items.ToText(DataTable.Format.Sqlite));

        // A nested column does not fit CSV.
        var stats = new DataTable();
        stats.AddColumn("Id", Variant.Type.Int);
        stats.AddColumn("Tags", Variant.Type.Array);
        stats.AddRow(new Dictionary { { "Id", 1 }, { "Tags", new Array { "fast" } } });
        GD.Print("Issue: ", stats.GetFormatIssue(DataTable.Format.Csv));

        // A Key column writes a dictionary of records.
        var weapons = new DataTable();
        weapons.AddColumn("Key", Variant.Type.String);
        weapons.AddColumn("Damage", Variant.Type.Int);
        weapons.Schema.KeyColumn = "Key";
        weapons.AddRow(new Dictionary { { "Key", "sword" }, { "Damage", 5 } });
        GD.Print(weapons.ToText(DataTable.Format.Json));

        // Share the columns between tables.
        DataTableSchema shared = DataTableSchema.CreateFromData(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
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

        // Show the table in a grid, and let the user rename and retype columns.
        var grid = new DataTableGrid();
        grid.Table = units;
        grid.CustomMinimumSize = new Vector2(400, 200);
        AddChild(grid);
        grid.ColumnEdit = DataTableGrid.ColumnPermission.Rename | DataTableGrid.ColumnPermission.Retype;
        grid.ApplyColumnEdit(1, DataTableGrid.ColumnAction.Rename, "title");
        GD.Print("Column 1 is now: ", units.GetColumnName(1));

        // Filter the view: the table keeps all rows.
        grid.SetFilter("ight", units.FindColumn("title"));
        GD.Print("Rows shown: ", grid.GetShownRowCount(), " of ", units.GetRowCount());
        grid.FilterText = "";

        // An enum column: the editor is an OptionButton.
        units.AddColumn("rank", Variant.Type.String);
        units.Schema.GetColumn("rank").SetEnumValues(new[] { "bronze", "silver", "gold" });
        grid.EditCell(0, units.FindColumn("rank"));
        grid.SubmitCellEdit("gold");
        GD.Print("Archer rank: ", units.GetCell(0, units.FindColumn("rank")));

        // A read-only list: clicks are reported, nothing gets selected.
        grid.SelectMode = DataTableGrid.SelectionKind.None;

        // A container: the grid with a toolbar, a search field and a status bar.
        var box = new DataTableContainer();
        box.Table = units;
        var history = new UndoRedo();
        box.UndoRedo = history;
        box.ToolbarButtons = DataTableContainer.ToolbarButton.AddRow | DataTableContainer.ToolbarButton.RemoveRows | DataTableContainer.ToolbarButton.Undo | DataTableContainer.ToolbarButton.Redo;
        box.SetEmptyText("No units");
        box.SetStatusMessage("Loaded");
        box.GetToolbar().AddChild(new Button());
        AddChild(box);

        // An edit in the container is one undo step.
        box.GetGrid().EditCell(0, hpColumn);
        box.GetGrid().SubmitCellEdit("70");
        GD.Print("Archer hp after edit: ", units.GetCell(0, hpColumn));
        history.Undo();
        GD.Print("Archer hp after undo: ", units.GetCell(0, hpColumn));

        // The container does not own the history: remove it, then free it (an UndoRedo is no RefCounted).
        box.UndoRedo = null;
        history.Free();

        // Arrays: a typed array of resources is a table, and the other way round.
        var squad = new Array<UnitRecord>();
        for (int index = 0; index < 2; index++)
        {
            squad.Add(new UnitRecord { Id = index + 1, Name = $"Unit {index + 1}" });
        }
        DataTable squadTable = DataTable.CreateFromArray((Godot.Collections.Array)squad);
        GD.Print("Squad rows: ", squadTable.GetRowCount());

        // Plain C# classes: DataTableExtensions.
        var plainSquad = new List<UnitPoco> { new() { Id = 1, Name = "Unit 1", Hp = 40 } };
        plainSquad.SaveList("user://squad.csv");
        List<UnitPoco>? loadedSquad = DataTableExtensions.LoadList<UnitPoco>("user://squad.csv");
        GD.Print("Loaded units: ", loadedSquad?.Count);

        // Row header and matrix: a levels x stats matrix with int keys.
        DataTable levels = DataTable.CreateMatrix(new Array { 1, 2, 3 }, new[] { "hp", "attack" }, Variant.Type.Int, 0, "Level", Variant.Type.Int);
        levels.SetValue(2, "attack", 12);
        int attack = levels.GetValue(2, "attack").AsInt32();
        GD.Print("Level 2 attack: ", attack);

        // The key column is marked in the file: CSV leaves the corner cell empty, XML writes key="Level".
        const string matrixPath = "user://levels_example.gdtable";
        levels.Save(matrixPath);
        var reader = new DataTableReader();
        reader.Open(matrixPath);
        GD.Print("Key column of the file: ", reader.GetKeyColumn());
        reader.Close();
        DirAccess.RemoveAbsolute(matrixPath);

        // Item ids x locales: String keys.
        DataTable texts = DataTable.CreateMatrix(new Array { "sword", "shield" }, new[] { "en", "de" }, Variant.Type.String, "", "", Variant.Type.String);
        texts.SetValue("shield", "de", "Schild");
        string shieldDe = texts.GetValue("shield", "de").AsString();
        GD.Print("Shield (de): ", shieldDe);

        // A key column on a normal table: GetValue reads the row of the key.
        var monsters = new DataTable();
        monsters.AddColumns(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        monsters.AddRow(new Dictionary { { "id", 1 }, { "name", "Slime" } });
        monsters.AddRow(new Dictionary { { "id", 2 }, { "name", "Orc" } });
        monsters.KeyColumn = "id";
        string orcName = monsters.GetValue(2, "name").AsString();
        GD.Print("Monster 2: ", orcName);

        // Choose the columns of an array of resources and flatten nested resources (SerializerOptions).
        var entries = new Array<ItemEntry> { new ItemEntry { Name = "Sword", Tint = Colors.Red, Data = new PriceData { Price = 15 } } };
        var tableOptions = new SerializerOptions { PropertyFilter = ["p:Name", "t:Color", "p:Data.Price"], NestedMode = SerializerOptions.NestedLayout.Flatten };
        DataTable itemTable = DataTable.CreateFromArray((Godot.Collections.Array)entries, null, tableOptions);
        GD.Print("Item columns: ", itemTable.GetColumnCount());
        DataTable.SaveArray((Godot.Collections.Array)entries, "user://items.csv", tableOptions);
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
