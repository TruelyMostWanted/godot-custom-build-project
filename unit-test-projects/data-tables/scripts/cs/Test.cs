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

    protected override async Task RunTests()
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
        TestFormats();
        TestSaveAndLoad();
        TestNamesAndColumns();
        TestBulkRows();
        TestFindRow();
        TestRowHeaderAndMatrix();
        TestCreateFromClass();
        TestArrays();
        TestFilterAndNested();
        TestNestedDeep();
        TestNestedMixed();
        TestPlainClasses();
        TestPlainClassEdgeCases();
        TestTableGrid();
        TestTableContainer();
        TestOperations();
        await TestLoadTable();
    }

    private void TestArrays()
    {
        var units = new Array<UnitRecord>();
        string[] names = ["Archer", "Knight", "Mage"];
        for (int index = 0; index < 3; index++)
        {
            units.Add(new UnitRecord { Id = index + 1, Name = names[index], Hp = 40 + index });
        }
        DataTable table = DataTable.CreateFromArray((Godot.Collections.Array)units);
        ExpectEqual(table.GetRowCount(), 3, "one row per element");
        ExpectEqual(table.GetColumnCount(), 3, "one column per exported property");
        ExpectEqual(table.GetCell(1, table.FindColumn("Name")).AsString(), "Knight", "a cell is the property of the element");
        var back = new Array<UnitRecord>();
        ExpectEqual(table.FillArray((Godot.Collections.Array)back), Error.Ok, "FillArray fills a typed array");
        ExpectEqual(back.Count, 3, "one element per row");
        ExpectEqual(back[2].Hp, 42L, "the element has the cells as properties");

        var empty = new Array<UnitRecord>();
        DataTable emptyTable = DataTable.CreateFromArray((Godot.Collections.Array)empty);
        ExpectEqual(emptyTable.GetRowCount(), 0, "an empty typed array has no rows");
        Expect(emptyTable.FindColumn("Hp") != -1, "an empty typed array still has the columns of its class");

        var partial = new DataTable();
        partial.AddColumn("Id", Variant.Type.Int);
        partial.AddColumn("Hp", Variant.Type.String);
        partial.AddRow(new Dictionary { { "Id", 7 } });
        partial.AddRow(new Dictionary { { "Id", 8 }, { "Hp", "55" } });
        var partialUnits = new Array<UnitRecord>();
        partial.FillArray((Godot.Collections.Array)partialUnits);
        ExpectEqual(partialUnits[0].Hp, 0L, "an absent cell keeps the default");
        ExpectEqual(partialUnits[1].Hp, 55L, "a text cell is converted to the property type");

        foreach (string extension in new[] { "csv", "json", "ini", "xml", "yaml", "toml" })
        {
            string path = "user://data_tables_units_cs." + extension;
            ExpectEqual(DataTable.SaveArray((Godot.Collections.Array)units, path), Error.Ok, "SaveArray writes " + extension);
            var loaded = new Array<UnitRecord>();
            ExpectEqual(DataTable.LoadArray(path, (Godot.Collections.Array)loaded), Error.Ok, "LoadArray reads " + extension);
            ExpectEqual(loaded.Count, 3, "all rows of " + extension);
            ExpectEqual(loaded[1].Name, "Knight", "the text of " + extension);
            ExpectEqual(loaded[2].Hp, 42L, "the numbers of " + extension);
        }
    }

    private static Array<ItemEntry> MakeEntries()
    {
        var entries = new Array<ItemEntry>();
        entries.Add(new ItemEntry { Name = "Sword", Tint = Colors.Red, Count = 2, Data = new PriceData { Price = 15, Currency = "gold" } });
        entries.Add(new ItemEntry { Name = "Shield", Tint = Colors.Blue, Count = 1, Data = new PriceData { Price = 30, Currency = "silver" } });
        return entries;
    }

    private static string ColumnNames(DataTable table)
    {
        var names = new List<string>();
        for (int column = 0; column < table.GetColumnCount(); column++)
        {
            names.Add(table.GetColumnName(column).ToString());
        }
        return string.Join(",", names);
    }

    private void TestFilterAndNested()
    {
        var entries = (Godot.Collections.Array)MakeEntries();
        var byName = new SerializerOptions { PropertyFilter = ["p:Name"] };
        DataTable named = DataTable.CreateFromArray(entries, null, byName);
        ExpectEqual(ColumnNames(named), "Name", "filter p:name keeps one column");
        ExpectEqual(named.GetCell(1, 0).AsString(), "Shield", "filter p:name keeps the cells");

        var byClass = new SerializerOptions { PropertyFilter = ["c:StyleBoxFlat"] };
        var boxes = (Godot.Collections.Array)new Godot.Collections.Array<StyleBoxFlat> { new StyleBoxFlat { BgColor = Colors.Green } };
        DataTable boxTable = DataTable.CreateFromArray(boxes, null, byClass);
        Expect(boxTable.FindColumn("bg_color") != -1, "filter c:Class keeps a property of the class");
        Expect(boxTable.FindColumn("content_margin_left") == -1, "filter c:Class drops a property of the base class");

        var byType = new SerializerOptions { PropertyFilter = ["t:Color"] };
        DataTable colors = DataTable.CreateFromArray(entries, null, byType);
        ExpectEqual(ColumnNames(colors), "Tint", "filter t:Color keeps the Color columns");
        DataTable boxColors = DataTable.CreateFromArray(boxes, null, byType);
        Expect(boxColors.FindColumn("bg_color") != -1 && boxColors.FindColumn("border_color") != -1, "filter t:Color keeps every Color property");
        Expect(boxColors.FindColumn("corner_detail") == -1, "filter t:Color drops other types");

        var mixed = new SerializerOptions { PropertyFilter = ["t:Color", "p:Name"] };
        DataTable mixedTable = DataTable.CreateFromArray(entries, null, mixed);
        ExpectEqual(ColumnNames(mixedTable), "Tint,Name", "include mode: the columns follow the order of the filter");
        ExpectEqual(mixedTable.GetCell(0, 1).AsString(), "Sword", "include mode: the cells follow the columns");

        var exclude = new SerializerOptions { PropertyFilter = ["p:Count"], FilterMode = SerializerOptions.FilterRule.Exclude };
        DataTable excluded = DataTable.CreateFromArray(entries, null, exclude);
        Expect(excluded.FindColumn("Count") == -1, "Exclude leaves the listed property out");
        Expect(excluded.FindColumn("Name") != -1 && excluded.FindColumn("Tint") != -1, "Exclude keeps the other properties");

        var objectMode = new SerializerOptions { NestedMode = SerializerOptions.NestedLayout.Object };
        DataTable objects = DataTable.CreateFromArray(entries, null, objectMode);
        Expect(objects.FindColumn("Data") != -1 && objects.FindColumn("Data.Price") == -1, "NestedMode Object keeps one column for the nested resource");
        var defaults = new SerializerOptions { NestedMode = SerializerOptions.NestedLayout.Default };
        DataTable byDefault = DataTable.CreateFromArray(entries, null, defaults);
        Expect(byDefault.FindColumn("Data") != -1, "NestedMode Default keeps the nested resource in a column");

        var flatten = new SerializerOptions { NestedMode = SerializerOptions.NestedLayout.Flatten };
        DataTable flat = DataTable.CreateFromArray(entries, null, flatten);
        Expect(flat.FindColumn("Data.Price") != -1 && flat.FindColumn("Data.Currency") != -1, "NestedMode Flatten writes one column per field (Data.Price)");
        Expect(flat.FindColumn("Data") == -1, "NestedMode Flatten has no column for the nested resource itself");
        ExpectEqual(flat.GetCell(1, flat.FindColumn("Data.Price")).AsInt64(), 30L, "a flattened cell is the nested field");

        var priceOnly = new SerializerOptions { PropertyFilter = ["p:Name", "p:Data.Price"], NestedMode = SerializerOptions.NestedLayout.Flatten };
        ExpectEqual(ColumnNames(DataTable.CreateFromArray(entries, null, priceOnly)), "Name,Data.Price", "filter p:data.price picks one nested field");

        var saved = (ItemEntry)entries[0];
        const string pricePath = "user://data_tables_price_cs.tres";
        ExpectEqual(ResourceSaver.Save(saved.Data, pricePath), Error.Ok, "a nested resource saves as a file");
        saved.Data.TakeOverPath(pricePath);
        var pathMode = new SerializerOptions { NestedMode = SerializerOptions.NestedLayout.Path };
        DataTable paths = DataTable.CreateFromArray(entries, null, pathMode);
        ExpectEqual(paths.GetCell(0, paths.FindColumn("Data")).AsString(), pricePath, "NestedMode Path writes the resource path");
        DirAccess.RemoveAbsolute(pricePath);
        // The file is gone: the entry holds a sub-resource again, as the GDScript checks do (a resource in a file is never flattened).
        saved.Data.ResourcePath = "";

        const string csvPath = "user://data_tables_flat_cs.csv";
        ExpectEqual(DataTable.SaveArray(entries, csvPath, flatten), Error.Ok, "SaveArray writes the flattened columns");
        string header = FileAccess.GetFileAsString(csvPath).Split('\n')[0];
        Expect(header.Contains("Data.Price"), "the file has the dotted column");
        var loaded = new Array<ItemEntry>();
        ExpectEqual(DataTable.LoadArray(csvPath, (Godot.Collections.Array)loaded, flatten), Error.Ok, "LoadArray reads the dotted columns");
        ExpectEqual(loaded.Count, 2, "one element per row");
        ExpectEqual(loaded[1].Data.Price, 30L, "a dotted column is set on the nested resource");
        ExpectEqual(loaded[1].Data.Currency, "silver", "every dotted column is read back");
        ExpectEqual(loaded[0].Name, "Sword", "the plain columns are read back");
        DirAccess.RemoveAbsolute(csvPath);
    }

    private void TestNestedDeep()
    {
        var slots = new Array<ItemSlot>();
        foreach (ItemEntry entry in (Godot.Collections.Array)MakeEntries())
        {
            slots.Add(new ItemSlot { Slot = "S" + entry.Name, Item = entry });
        }
        var options = new SerializerOptions { PropertyFilter = ["Slot", "Item.Name", "Item.Data.Price"] };
        const string path = "user://data_tables_slot_deep_cs.csv";
        ExpectEqual(DataTable.SaveArray((Godot.Collections.Array)slots, path, options), Error.Ok, "SaveArray writes two nested levels");
        var loaded = new Array<ItemSlot>();
        ExpectEqual(DataTable.LoadArray(path, (Godot.Collections.Array)loaded, options), Error.Ok, "LoadArray reads two nested levels");
        ExpectEqual(loaded.Count, 2, "one slot per row");
        ExpectEqual(loaded[1].Item.Name, "Shield", "level one is created from the declared class");
        ExpectEqual(loaded[1].Item.Data.Price, 30L, "level two is created from the declared class of level one");
        DirAccess.RemoveAbsolute(path);
    }

    // Resources in files and sub-resources in one column: each row comes back in its own form (engine #497).
    private void TestNestedMixed()
    {
        const string dataPath = "user://data_tables_price_mixed_cs.tres";
        var inFile = new PriceData { Price = 99, Currency = "file" };
        ExpectEqual(ResourceSaver.Save(inFile, dataPath), Error.Ok, "mixed: the resource in a file is saved");
        inFile.TakeOverPath(dataPath);
        foreach (bool fileFirst in new[] { true, false })
        {
            var entries = new Array<ItemEntry>();
            for (int index = 0; index < 2; index++)
            {
                bool isFile = (index == 0) == fileFirst;
                PriceData data = isFile ? inFile : new PriceData { Price = 10 * (index + 1), Currency = "C" + index };
                entries.Add(new ItemEntry { Name = "Item " + index, Data = data });
            }
            string first = fileFirst ? "file" : "embedded";
            foreach (string extension in new[] { "json", "csv", "ini", "cfg", "xml" })
            {
                string path = "user://data_tables_price_mixed_cs." + extension;
                string context = $"mixed, {first} first, {extension}";
                ExpectEqual(DataTable.SaveArray((Godot.Collections.Array)entries, path), Error.Ok, context + ": SaveArray");
                Expect(!FileAccess.GetFileAsString(path).Contains("res://{"), context + ": no record is written as a path");
                var loaded = new Array<ItemEntry>();
                ExpectEqual(DataTable.LoadArray(path, (Godot.Collections.Array)loaded), Error.Ok, context + ": LoadArray");
                ExpectPriceMixed(loaded, fileFirst, dataPath, context);
                DirAccess.RemoveAbsolute(path);
            }
            DataTable table = DataTable.CreateFromArray((Godot.Collections.Array)entries);
            var filled = new Array<ItemEntry>();
            ExpectEqual(table.FillArray((Godot.Collections.Array)filled), Error.Ok, $"mixed, {first} first, DataTable: FillArray");
            ExpectPriceMixed(filled, fileFirst, dataPath, $"mixed, {first} first, DataTable");
        }
        DirAccess.RemoveAbsolute(dataPath);
    }

    private void ExpectPriceMixed(Array<ItemEntry> loaded, bool fileFirst, string dataPath, string context)
    {
        if (!ExpectEqual(loaded.Count, 2, context + ": one element per row"))
        {
            return;
        }
        for (int index = 0; index < 2; index++)
        {
            PriceData data = loaded[index].Data;
            string row = $"{context}: row {index}";
            if ((index == 0) == fileFirst)
            {
                Expect(data != null && data.ResourcePath == dataPath, row + " keeps the resource in a file");
                continue;
            }
            Expect(data != null && data.ResourcePath == "", row + " is a sub-resource again");
            ExpectEqual(data?.Price ?? -1L, 10L * (index + 1), row + " keeps the price");
            ExpectEqual(data?.Currency ?? "", "C" + index, row + " keeps the currency");
        }
    }

    private void TestPlainClasses()
    {
        var items = new List<UnitPoco>
        {
            new() { Id = 1, Name = "Archer", Hp = 40 },
            new() { Id = 2, Name = "Knight", Hp = 55 },
        };
        DataTable table = items.FromEnumerable();
        ExpectEqual(table.GetRowCount(), 2, "one row per item");
        ExpectEqual(table.GetColumnCount(), 3, "one column per public property");
        ExpectEqual(table.GetColumnName(1).ToString(), "Name", "the columns are in declaration order");
        ExpectEqual(table.RowName.ToString(), "UnitPoco", "the row name is the class name");
        List<UnitPoco> back = table.ToList<UnitPoco>();
        ExpectEqual(back.Count, 2, "ToList gives one item per row");
        ExpectEqual(back[1].Name, "Knight", "a property is the cell");
        ExpectEqual(back[1].Hp, 55, "an int property is the cell");

        string path = "user://data_tables_poco.csv";
        ExpectEqual(items.SaveList(path), Error.Ok, "SaveList writes the file");
        List<UnitPoco>? loaded = DataTableExtensions.LoadList<UnitPoco>(path);
        Expect(loaded is not null, "LoadList reads the file");
        ExpectEqual(loaded!.Count, 2, "LoadList gives one item per row");
        ExpectEqual(loaded[0].Name, "Archer", "LoadList sets the properties");
        ExpectEqual(loaded[0].Hp, 40, "LoadList converts the cells");
    }
    private void TestPlainClassEdgeCases()
    {
        // Nullable<T> is a column; null is an absent cell. A property that is no Variant type is not a column.
        var extras = new List<UnitExtra> { new() { Id = 1, Level = 3 }, new() { Id = 2 } };
        DataTable table = extras.FromEnumerable();
        ExpectEqual(table.GetColumnCount(), 2, "the DateTime property is no column");
        Expect(table.HasCell(0, table.FindColumn("Level")), "a value of a nullable property is a cell");
        Expect(!table.HasCell(1, table.FindColumn("Level")), "null is an absent cell");
        List<UnitExtra> back = table.ToList<UnitExtra>();
        ExpectEqual(back[0].Level, 3, "a nullable property is read back");
        Expect(back[1].Level is null, "an absent cell keeps null");

        // A cell that does not convert keeps the value of the constructor.
        var texts = new DataTable();
        texts.AddColumn("Id", Variant.Type.String);
        texts.AddRow(new Dictionary { { "Id", "12" } });
        texts.AddRow(new Dictionary { { "Id", "abc" } });
        List<UnitExtra> converted = texts.ToList<UnitExtra>();
        ExpectEqual(converted[0].Id, 12L, "a text cell is converted");
        ExpectEqual(converted[1].Id, 99L, "a cell that does not convert keeps the default");
        Expect(texts.GetColumnType(0) == Variant.Type.String, "ToList leaves the table as it is");

        // No usable property: an error instead of an empty table.
        bool thrown = false;
        try
        {
            _ = new List<UnitNothing>().FromEnumerable();
        }
        catch (System.InvalidOperationException)
        {
            thrown = true;
        }
        Expect(thrown, "a class without a Variant property throws");
    }
    private void TestTableGrid()
    {
        var table = MakeUnits();
        var grid = new DataTableGrid();
        grid.Size = new Vector2(400, 300);
        grid.Table = table;
        AddChild(grid);

        ExpectEqual(grid.ColumnEdit, DataTableGrid.ColumnPermission.Resize, "only resizing by default");
        Expect(!grid.ApplyColumnEdit(1, DataTableGrid.ColumnAction.Rename, "title"), "rename refused without ColumnPermission.Rename");
        grid.ColumnEdit = DataTableGrid.ColumnPermission.Rename | DataTableGrid.ColumnPermission.Retype;
        Expect(grid.ApplyColumnEdit(1, DataTableGrid.ColumnAction.Rename, "title"), "rename applies");
        ExpectEqual(table.GetColumnName(1).ToString(), "title", "rename changes the table");
        Expect(!grid.ApplyColumnEdit(1, DataTableGrid.ColumnAction.Rename, "id"), "a name the table has is refused");
        Expect(!grid.ApplyColumnEdit(1, DataTableGrid.ColumnAction.Rename, ""), "an empty name is refused");
        Expect(!grid.ApplyColumnEdit(2, DataTableGrid.ColumnAction.Insert), "insert needs ColumnPermission.Structure");
        Expect(grid.ApplyColumnEdit(2, DataTableGrid.ColumnAction.Retype, (long)Variant.Type.String), "retype applies");
        ExpectEqual(table.GetColumnType(2), Variant.Type.String, "retype changes the table");
        Expect(!grid.ApplyColumnEdit(2, DataTableGrid.ColumnAction.Retype, (long)Variant.Type.String), "the same type is refused");

        ExpectEqual(grid.GetShownRowCount(), 3, "every row shown without a filter");
        grid.SetFilter("ight", table.FindColumn("title"));
        ExpectEqual(grid.GetShownRowCount(), 1, "the filter shows the matching rows");
        ExpectEqual(grid.GetViewRow(1), 0, "the matching row gets the first view row");
        ExpectEqual(grid.GetViewRow(0), -1, "a row hidden by the filter has no view row");
        grid.FilterText = "";
        ExpectEqual(grid.GetShownRowCount(), 3, "an empty filter shows every row again");

        grid.SelectMode = DataTableGrid.SelectionKind.None;
        ExpectEqual(grid.SelectMode, DataTableGrid.SelectionKind.None, "SelectionKind.None set");
        grid.SelectMode = DataTableGrid.SelectionKind.Rows;

        table.AddColumn("rank", Variant.Type.String);
        table.Schema.GetColumn("rank").SetEnumValues(new[] { "bronze", "silver", "gold" });
        int rankColumn = table.FindColumn("rank");
        Expect(grid.EditCell(0, rankColumn), "an enum column opens an editor");
        grid.SubmitCellEdit("gold");
        Expect(table.GetCell(0, rankColumn).AsString() == "gold", "the enum value is written");
        Expect(!grid.IsEditing(), "submit closes the editor");

        grid.QueueFree();
    }

    private void TestTableContainer()
    {
        var table = MakeUnits();
        var box = new DataTableContainer();
        box.Table = table;
        AddChild(box);

        Expect(box.GetGrid().Table == table, "the grid shows the table");
        Expect(box.GetToolbar() != null, "GetToolbar returns the toolbar");
        Expect(box.GetStatusBar() != null, "GetStatusBar returns the status bar");
        Expect(box.ToolbarVisible, "the toolbar is shown by default");
        Expect(box.SearchVisible, "the search field is shown by default");
        Expect(box.StatusBarVisible, "the status bar is shown by default");
        Expect(box.PageSize == 100, "pages of 100 rows by default");
        Expect(box.GetGrid().RowLimit == 100, "the grid shows pages of 100 rows");
        box.PageSize = 0;
        Expect(box.GetGrid().RowLimit == 0, "PageSize 0 shows all rows");
        box.PageSize = 100;
        box.ToolbarVisible = false;
        Expect(!box.IsToolbarVisible(), "ToolbarVisible hides the toolbar");
        box.ToolbarVisible = true;
        box.SearchVisible = false;
        Expect(!box.IsSearchVisible(), "SearchVisible hides the search field");
        box.SearchVisible = true;
        box.StatusBarVisible = false;
        Expect(!box.IsStatusBarVisible(), "StatusBarVisible hides the status bar");
        box.StatusBarVisible = true;
        box.Editable = false;
        Expect(!box.GetGrid().Editable, "Editable is forwarded to the grid");
        box.Editable = true;

        ExpectEqual(box.ToolbarButtons, DataTableContainer.ToolbarButton.AddRow | DataTableContainer.ToolbarButton.RemoveRows, "add and remove rows by default");
        box.ToolbarButtons = DataTableContainer.ToolbarButton.AddRow | DataTableContainer.ToolbarButton.RemoveRows | DataTableContainer.ToolbarButton.Undo | DataTableContainer.ToolbarButton.Redo;
        ExpectEqual(box.ToolbarButtons, DataTableContainer.ToolbarButton.AddRow | DataTableContainer.ToolbarButton.RemoveRows | DataTableContainer.ToolbarButton.Undo | DataTableContainer.ToolbarButton.Redo, "ToolbarButtons sets the built-in buttons");
        var custom = new Button();
        box.GetToolbar().AddChild(custom);
        Expect(box.GetToolbar().GetChild(-2) == custom, "a custom button comes after the built-in ones, right before the search field");

        var empty = new DataTable();
        empty.AddColumn("id", Variant.Type.Int);
        box.Table = empty;
        box.SetEmptyText("Nothing here");
        Expect(HasLabel(box, "Nothing here"), "SetEmptyText sets the empty text");
        box.SetEmptyText("");
        Expect(HasLabel(box, "No rows"), "an empty text restores the default");
        box.SetStatusMessage("Saved");
        Expect(HasLabel(box, "Saved"), "SetStatusMessage shows the message");
        box.SetStatusMessage("");
        Expect(!HasLabel(box, "Saved"), "an empty message clears it");
        box.Table = table;

        var history = new UndoRedo();
        box.UndoRedo = history;
        Expect(box.UndoRedo == history, "UndoRedo returns the history");
        Expect(!box.GetGrid().CommitEdits, "the container applies the edits itself");
        int hpColumn = table.FindColumn("hp");
        box.GetGrid().EditCell(0, hpColumn);
        box.GetGrid().SubmitCellEdit("70");
        ExpectEqual(table.GetCell(0, hpColumn).AsInt32(), 70, "the cell edit is written");
        history.Undo();
        ExpectEqual(table.GetCell(0, hpColumn).AsInt32(), 40, "undo restores the cell");
        history.Redo();
        ExpectEqual(table.GetCell(0, hpColumn).AsInt32(), 70, "redo writes the cell again");
        box.UndoRedo = null;
        Expect(box.GetGrid().CommitEdits, "null gives CommitEdits back");
        history.Free();

        var requests = new List<string>();
        box.UndoRequested += () => requests.Add("undo");
        box.RedoRequested += () => requests.Add("redo");
        box.EmitSignal(DataTableContainer.SignalName.UndoRequested);
        box.EmitSignal(DataTableContainer.SignalName.RedoRequested);
        ExpectEqual(string.Join(",", requests), "undo,redo", "the requests reach the owner");
        box.SetUndoEnabled(false);
        box.SetRedoEnabled(false);

        box.QueueFree();
    }

    private static DataTable MakeOperationTable()
    {
        var table = new DataTable();
        table.AddColumn("Id", Variant.Type.Int);
        table.AddColumn("Name", Variant.Type.String);
        table.AddRow(new Dictionary { { "Id", 1 }, { "Name", "Archer" } });
        table.AddRow(new Dictionary { { "Id", 2 }, { "Name", "Knight" } });
        return table;
    }

    private void TestOperations()
    {
        // Apply, revert (undo) and apply again (redo) one cell edit.
        DataTable table = MakeOperationTable();
        int nameColumn = table.FindColumn("Name");
        DataOperation edit = DataOperation.SetCells(new int[] { 0 }, new int[] { nameColumn }, new Array { "Scout" });
        ExpectEqual(table.ApplyOperation(edit), Error.Ok, "ApplyOperation applies a cell edit");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Scout", "the applied edit writes the cell");
        ExpectEqual(table.RevertOperation(edit), Error.Ok, "RevertOperation undoes the edit");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Archer", "revert restores the old value");
        ExpectEqual(table.ApplyOperation(edit), Error.Ok, "ApplyOperation redoes the edit");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Scout", "redo writes the value again");
        ExpectEqual(table.ApplyOperation(edit), Error.AlreadyInUse, "an applied operation is not applied twice");

        // RemoveRows and its revert keep the cells.
        table = MakeOperationTable();
        DataOperation remove = DataOperation.RemoveRows(new int[] { 0 });
        ExpectEqual(table.ApplyOperation(remove), Error.Ok, "ApplyOperation removes rows");
        ExpectEqual(table.GetRowCount(), 1, "RemoveRows removes the row");
        ExpectEqual(table.RevertOperation(remove), Error.Ok, "RevertOperation restores the rows");
        ExpectEqual(table.GetRowCount(), 2, "revert brings the row count back");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Archer", "revert keeps the cells of the first row");
        ExpectEqual(table.GetCell(1, nameColumn).AsString(), "Knight", "revert keeps the cells of the second row");

        // A group is one undo step: InsertRows and SetCells revert together.
        table = MakeOperationTable();
        DataOperation addMage = DataOperation.InsertRows(2, new Array<Dictionary> { new Dictionary { { "Id", 3 }, { "Name", "Mage" } } });
        DataOperation fillGuard = DataOperation.SetCells(new int[] { 0 }, new int[] { nameColumn }, new Array { "Guard" });
        DataOperation group = DataOperation.Group(new Array<DataOperation> { addMage, fillGuard });
        ExpectEqual(table.ApplyOperation(group), Error.Ok, "ApplyOperation applies a group");
        ExpectEqual(table.GetRowCount(), 3, "the group inserts the row");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Guard", "the group sets the cell");
        ExpectEqual(table.RevertOperation(group), Error.Ok, "RevertOperation undoes the group");
        ExpectEqual(table.GetRowCount(), 2, "one revert removes the inserted row");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Archer", "one revert restores the cell");

        // Merge joins two edits of the same cell: the first old value, the last new value.
        table = MakeOperationTable();
        DataOperation first = DataOperation.SetCells(new int[] { 0 }, new int[] { 0 }, new Array { 5 });
        DataOperation next = DataOperation.SetCells(new int[] { 0 }, new int[] { 0 }, new Array { 7 });
        ExpectEqual(table.ApplyOperation(first), Error.Ok, "ApplyOperation applies the first edit");
        ExpectEqual(first.Merge(next), true, "Merge joins two edits of the same cell");
        ExpectEqual(table.RevertOperation(first), Error.Ok, "RevertOperation undoes the merged edit");
        ExpectEqual(table.GetCell(0, 0).AsInt32(), 1, "revert restores the first old value");
        ExpectEqual(table.ApplyOperation(first), Error.Ok, "ApplyOperation redoes the merged edit");
        ExpectEqual(table.GetCell(0, 0).AsInt32(), 7, "redo writes the last new value");

        // LIFO: an older operation cannot be reverted after the row count changed.
        table = MakeOperationTable();
        DataOperation older = DataOperation.SetCells(new int[] { 0 }, new int[] { nameColumn }, new Array { "Scout" });
        DataOperation newer = DataOperation.RemoveRows(new int[] { 1 });
        ExpectEqual(table.ApplyOperation(older), Error.Ok, "ApplyOperation applies the older edit");
        ExpectEqual(table.ApplyOperation(newer), Error.Ok, "ApplyOperation applies the newer removal");
        ExpectEqual(table.RevertOperation(older), Error.InvalidData, "revert of an older operation after a row removal is refused");
        ExpectEqual(table.RevertOperation(newer), Error.Ok, "the newest operation reverts first");
        ExpectEqual(table.RevertOperation(older), Error.Ok, "the older operation reverts after the newer one");
        ExpectEqual(table.GetCell(0, nameColumn).AsString(), "Archer", "the LIFO undo restores the cell");
    }

    private async Task TestLoadTable()
    {
        const string path = "user://load_table_200.csv";
        var text = new System.Text.StringBuilder("id,name\n");
        for (int i = 1; i <= 200; i++)
        {
            text.Append($"{i},Unit {i}\n");
        }
        var file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreString(text.ToString());
        file.Close();

        var box = new DataTableContainer();
        AddChild(box);
        var results = new List<int>();
        box.LoadFinished += (error) => results.Add((int)error);
        ExpectEqual(box.LoadTable(path), Error.Ok, "LoadTable opens the file");
        Expect(box.IsLoading(), "IsLoading is true while the load runs");
        while (box.IsLoading())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        ExpectEqual(results[^1], (int)Error.Ok, "LoadFinished reports Ok");
        ExpectEqual(box.Table.GetRowCount(), 200, "LoadTable loads 200 rows");
        Expect(!box.IsLoading(), "IsLoading is false after the load");
        ExpectEqual(box.GetLoadProgress(), 1.0f, "GetLoadProgress is 1.0 after the load");

        results.Clear();
        ExpectEqual(box.LoadTable(path), Error.Ok, "a second LoadTable opens the file");
        box.CancelLoad();
        while (box.IsLoading())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        ExpectEqual(results[^1], (int)Error.Skip, "CancelLoad finishes with Error.Skip");
        Expect(!box.IsLoading(), "IsLoading is false after CancelLoad");

        box.QueueFree();
        DirAccess.RemoveAbsolute(path);
    }

    private static bool HasLabel(Node node, string text)
    {
        foreach (Node child in node.GetChildren(true))
        {
            if (child is Label label && label.Text == text)
            {
                return true;
            }
            if (HasLabel(child, text))
            {
                return true;
            }
        }
        return false;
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
        ExpectEqual(table.Schema.Columns.Count, 3, "columns are fields of the schema");
        table.RenameColumn(2, "value");
        ExpectEqual(table.Schema.FindColumn("value"), 2, "RenameColumn renames the field");
        table.RemoveColumn(1);
        ExpectEqual(table.GetColumnCount(), 2, "RemoveColumn removes the column");
        ExpectEqual(table.Schema.Columns.Count, 2, "RemoveColumn removes the field");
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
        Expect(table.GetColumnValues(2).AsInt64Array().SequenceEqual([40L, 0L, 30L]), "an int column is a PackedInt64Array");
        ExpectEqual(table.GetColumnValues(1).VariantType, Variant.Type.PackedStringArray, "a String column is a PackedStringArray");
        Expect(table.GetColumnValues(3).AsByteArray().SequenceEqual(new byte[] { 1, 0, 0 }), "a bool column is a PackedByteArray");
        Expect(table.GetColumnValues(4).AsFloat64Array().SequenceEqual([1.5, 0.0, 0.0]), "a float column is a PackedFloat64Array");
        Array tints = table.GetColumnValues(5).AsGodotArray();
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
        DataTableValidation toText = table.SetColumnType(2, Variant.Type.String);
        Expect(toText.IsValid(), "every int converts to String");
        ExpectEqual(table.GetCell(0, 2).AsString(), "40", "SetColumnType converts the cells");
        DataTableValidation toInt = table.SetColumnType(1, Variant.Type.Int);
        ExpectEqual(toInt.GetIssueCount(), 3, "names do not convert to int");
        ExpectEqual(toInt.GetIssueKind(0), DataTableValidation.IssueKind.TypeMismatch, "the issue is a type mismatch");
        Expect(!table.HasCell(0, 1), "a cell that does not convert becomes absent");
    }

    private void TestSchema()
    {
        DataTable table = MakeUnits();
        var level = new DataTableColumn();
        level.Name = "level";
        level.Type = Variant.Type.Int;
        table.Schema.AddColumn(level);
        ExpectEqual(table.GetColumnCount(), 4, "a field added to the schema adds a column");
        table.Schema.RemoveColumn(1);
        ExpectEqual(table.GetColumnName(1).ToString(), "hp", "a field removed from the schema removes its column");
        DataTableSchema shared = DataTableSchema.CreateFromData(new Dictionary { { "hp", (int)Variant.Type.Int }, { "id", (int)Variant.Type.Int } });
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
        Expect(table.GetColumnValues(0).AsInt64Array().SequenceEqual([3L, 4L, 1L, 2L]), "SortRows is stable, absent cells last");
        table.SortRows(2, DataTable.SortOrder.Descending);
        Expect(table.GetColumnValues(0).AsInt64Array().SequenceEqual([1L, 3L, 4L, 2L]), "Descending sorts largest first");
        table.SortRows(1, DataTable.SortOrder.Ascending);
        ExpectEqual(table.GetCell(3, 1).AsString(), "Rogue", "Ascending sorts smallest first");
    }

    private void TestValidate()
    {
        DataTable table = MakeUnits();
        Expect(table.Validate().IsValid(), "a table without rules is valid");
        table.Schema.GetColumn("hp").Required = true;
        var options = new DataTableValidationOptions();
        options.MaxIssues = 10;
        DataTableValidation validation = table.Validate(options);
        ExpectEqual(validation.GetIssueCount(), 1, "Validate reports the missing hp");
        ExpectEqual(validation.GetIssueKind(0), DataTableValidation.IssueKind.MissingColumn, "the issue is a missing field");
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
        Dictionary third = table.Rows[2];
        ExpectEqual(third.Count, 2, "Rows leaves absent cells out");
        ExpectEqual(third["tag"].AsInt32(), 7, "Rows keeps the values");
    }

    private static DataTable MakeItems()
    {
        var table = new DataTable();
        table.TableName = "Items";
        table.RowName = "Item";
        table.AddColumn("Id", Variant.Type.Int);
        table.AddColumn("Name", Variant.Type.String);
        table.AddRow(new Dictionary { { "Id", 1 }, { "Name", "Sword" } });
        table.AddRow(new Dictionary { { "Id", 2 }, { "Name", "Shield" } });
        return table;
    }

    private void TestFormats()
    {
        DataTable items = MakeItems();
        foreach (DataTable.Format format in new[] { DataTable.Format.Json, DataTable.Format.Csv, DataTable.Format.Ini, DataTable.Format.Xml, DataTable.Format.Yaml, DataTable.Format.Toml })
        {
            DataTable fromText = DataTable.CreateFromText(items.ToText(format), format, items.Schema);
            ExpectEqual(Json.Stringify(fromText.Rows), Json.Stringify(items.Rows), $"text round trip, format {format}");
        }
        foreach (DataTable.Format format in new[] { DataTable.Format.Json, DataTable.Format.Csv, DataTable.Format.Ini, DataTable.Format.Xml, DataTable.Format.Yaml, DataTable.Format.Toml, DataTable.Format.Sqlite })
        {
            DataTable fromBytes = DataTable.CreateFromBytes(items.ToBytes(format), format, items.Schema);
            ExpectEqual(Json.Stringify(fromBytes.Rows), Json.Stringify(items.Rows), $"bytes round trip, format {format}");
        }
        string[] paths = ["user://data_tables_formats.json", "user://data_tables_formats.csv", "user://data_tables_formats.ini", "user://data_tables_formats.xml", "user://data_tables_formats.yaml", "user://data_tables_formats.toml", "user://data_tables_formats.db"];
        foreach (string path in paths)
        {
            ExpectEqual(items.Save(path), Error.Ok, $"save writes {path}");
            DataTable loaded = DataTable.LoadTable(path, items.Schema);
            ExpectEqual(Json.Stringify(loaded.Rows), Json.Stringify(items.Rows), $"LoadTable reads {path}");
            DirAccess.RemoveAbsolute(path);
        }
        items.Save("user://data_tables_formats.csv");
        DataTable hinted = DataTable.LoadTable("user://data_tables_formats.csv");
        ExpectEqual(hinted.GetRowCount(), 2, "LoadTable reads a CSV without a schema");
        DirAccess.RemoveAbsolute("user://data_tables_formats.csv");
        DataTableSchema schema = DataTableSchema.CreateFromData(new Dictionary { { "id", (int)Variant.Type.Int }, { "hp", (int)Variant.Type.Int } });
        DataTable table = DataTable.CreateFromText("id,name,hp\n1,Archer,40\n2,Knight,\n", DataTable.Format.Csv, schema);
        ExpectEqual(table.GetColumnType(2), Variant.Type.Int, "CreateFromText takes types from the schema");
        ExpectEqual(table.GetColumnType(1), Variant.Type.String, "other CSV columns are String");
        Expect(!table.HasCell(1, 2), "an empty typed CSV cell is absent");
        Expect(table.ToText(DataTable.Format.Csv).ToString().StartsWith("id,name,hp", System.StringComparison.Ordinal), "ToText writes the CSV header");
        var stats = new DataTable();
        stats.AddColumn("Id", Variant.Type.Int);
        stats.AddColumn("Tags", Variant.Type.Array);
        stats.AddRow(new Dictionary { { "Id", 1 }, { "Tags", new Array { "fast" } } });
        Expect(stats.GetFormatIssue(DataTable.Format.Csv) != "", "GetFormatIssue names a nested column in CSV");
        ExpectEqual(stats.GetFormatIssue(DataTable.Format.Json), "", "GetFormatIssue is empty for JSON");
        var weapons = new DataTable();
        weapons.AddColumn("Key", Variant.Type.String);
        weapons.AddColumn("Damage", Variant.Type.Int);
        weapons.Schema.KeyColumn = "Key";
        weapons.AddRow(new Dictionary { { "Key", "sword" }, { "Damage", 5 } });
        Expect(Json.ParseString(weapons.ToText(DataTable.Format.Json)).AsGodotDictionary().ContainsKey("sword"), "a Key column writes a dictionary of records");
        DataTable readBack = DataTable.CreateFromText(weapons.ToText(DataTable.Format.Json), DataTable.Format.Json);
        ExpectEqual(readBack.Schema.KeyColumn.ToString(), "Key", "the dictionary keys read back as the Key column");
    }

    private void TestSaveAndLoad()
    {
        DataTable table = MakeUnits();
        const string path = "user://data_tables_test_cs.tres";
        ExpectEqual(ResourceSaver.Save(table, path), Error.Ok, "a table saves as .tres");
        var loaded = ResourceLoader.Load<DataTable>(path, null, ResourceLoader.CacheMode.Ignore);
        ExpectEqual(Json.Stringify(loaded.Rows), Json.Stringify(table.Rows), "a loaded table has the same rows");
        Expect(!loaded.HasCell(1, 2), "absent cells stay absent");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestNamesAndColumns()
    {
        var table = new DataTable();
        ExpectEqual(table.TableName.ToString(), "", "TableName defaults to empty");
        ExpectEqual(table.RowName.ToString(), "", "RowName defaults to empty");
        table.TableName = "units";
        table.RowName = "unit";
        ExpectEqual(table.TableName.ToString(), "units", "TableName is stored");
        ExpectEqual(table.RowName.ToString(), "unit", "RowName is stored");
        table.AddColumns(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        ExpectEqual(table.GetColumnCount(), 2, "AddColumns adds every column");
        ExpectEqual(table.GetColumnTypes().Count, 2, "GetColumnTypes lists the types by name");
        ExpectEqual(table.Columns.Count, 2, "Columns lists a DataTableColumn per column");
        ExpectEqual(table.Columns[1].Name.ToString(), "name", "a column has the name of its column");
    }

    private void TestBulkRows()
    {
        var table = new DataTable();
        table.AddColumns(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        int inserted = 0;
        table.RowsInserted += (row, count) => inserted++;
        table.AddRows(new Array<Dictionary> { new Dictionary { { "id", 1 }, { "name", "Archer" } }, new Dictionary { { "id", 2 }, { "name", "Knight" } } });
        ExpectEqual(table.GetRowCount(), 2, "AddRows adds every row");
        table.InsertRows(1, new Array<Dictionary> { new Dictionary { { "id", 8 }, { "name", "Mage" } }, new Dictionary { { "id", 9 }, { "name", "Rogue" } } });
        ExpectEqual(table.GetRowCount(), 4, "InsertRows adds the rows at the position");
        ExpectEqual(table.GetCell(1, 0).AsInt32(), 8, "the first inserted row is at the position");
        ExpectEqual(inserted, 2, "AddRows and InsertRows emit RowsInserted once each");
        table.ClearRows();
        ExpectEqual(table.GetRowCount(), 0, "ClearRows removes all rows");
        ExpectEqual(table.GetColumnCount(), 2, "ClearRows keeps the columns");
    }

    private void TestFindRow()
    {
        var table = new DataTable();
        table.AddColumns(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        table.AddRows(new Array<Dictionary> { new Dictionary { { "id", 1 }, { "name", "Archer" } }, new Dictionary { { "id", 2 }, { "name", "Knight" } } });
        table.Schema.KeyColumn = "id";
        ExpectEqual(table.Schema.KeyColumn.ToString(), "id", "KeyColumn is stored");
        ExpectEqual(table.FindRow(2), 1, "FindRow returns the row of the key");
        ExpectEqual(table.FindRow(9), -1, "FindRow returns -1 for a missing key");
        table.InsertRows(0, new Array<Dictionary> { new Dictionary { { "id", 5 }, { "name", "Mage" } } });
        ExpectEqual(table.FindRow(2), 2, "FindRow follows inserted rows");
    }

    private void TestRowHeaderAndMatrix()
    {
        DataTable levels = DataTable.CreateMatrix(new Array { 1, 2, 3 }, new[] { "hp", "attack" }, Variant.Type.Int, 0, "Level", Variant.Type.Int);
        ExpectEqual(levels.GetRowCount(), 3, "CreateMatrix adds a row per row key");
        ExpectEqual(levels.GetColumnName(0).ToString(), "Level", "CreateMatrix names the key column");
        ExpectEqual(levels.GetColumnType(0), Variant.Type.Int, "the key column has the key type");
        ExpectEqual(levels.GetColumnType(2), Variant.Type.Int, "the matrix columns have the value type");
        ExpectEqual(levels.GetValue(2, "hp").AsInt32(), 0, "CreateMatrix fills the cells with the default");
        Expect(levels.HasValue(2, "attack"), "HasValue is true for a filled cell");
        levels.SetValue(3, "hp", 30);
        ExpectEqual(levels.GetValue(3, "hp").AsInt32(), 30, "SetValue writes the matrix cell");
        ExpectEqual(levels.GetValue("3", "hp").AsInt32(), 30, "a text key finds the int key");
        ExpectEqual(levels.GetValue(9, "hp", -1).AsInt32(), -1, "GetValue returns the default for a missing row");
        Expect(!levels.HasValue(9, "hp"), "HasValue is false for a missing row");
        levels.SetValue(4, "hp", 50);
        ExpectEqual(levels.GetRowCount(), 4, "SetValue with a new key adds a row");
        levels.SetValue(1, "speed", 7);
        ExpectEqual(levels.FindColumn("speed"), 3, "SetValue adds an unknown matrix column");
        ExpectEqual(levels.GetValue(1, "speed").AsInt32(), 7, "the new matrix column keeps the value");
        DataTable texts = DataTable.CreateMatrix(new Array { "sword", "shield" }, new[] { "en", "de" }, Variant.Type.String, "", "", Variant.Type.String);
        ExpectEqual(texts.GetColumnName(0).ToString(), "Key", "the default key column is named Key");
        ExpectEqual(texts.GetColumnType(0), Variant.Type.String, "a String key is the default key type");
        texts.SetValue("shield", "de", "Schild");
        ExpectEqual(texts.GetValue("shield", "de").AsString(), "Schild", "SetValue writes a String key");
        ExpectEqual(texts.GetValue("sword", "de").AsString(), "", "a default String cell is empty");
        string jsonText = levels.ToText(DataTable.Format.Json);
        DataTable fromJson = DataTable.CreateFromText(jsonText, DataTable.Format.Json, levels.Schema);
        ExpectEqual(fromJson.Schema.KeyColumn.ToString(), "Level", "JSON keeps the key column of the schema");
        ExpectEqual(fromJson.GetValue(3, "hp").AsInt32(), 30, "JSON keeps the int keys");
        DataTable bare = DataTable.CreateFromText(jsonText, DataTable.Format.Json);
        ExpectEqual(bare.Schema.KeyColumn.ToString(), "Key", "without a schema the JSON key column is named Key");
        ExpectEqual(bare.GetValue(3, "hp").AsInt32(), 30, "without a schema the text keys become int");
        DataTable csv = DataTable.CreateFromText(",en,de\nsword,Schwert,Sword\n", DataTable.Format.Csv);
        ExpectEqual(csv.Schema.KeyColumn.ToString(), "Key", "an empty first CSV header cell marks the key column");
        ExpectEqual(csv.GetValue("sword", "de").AsString(), "Sword", "CSV rows are found by the key column");
        // The key column marker: an empty CSV corner cell, the key attribute of the XML root; the .gdtable keeps the name.
        string matrixCsv = levels.ToText(DataTable.Format.Csv);
        Expect(matrixCsv.StartsWith(",hp"), "a matrix writes an empty CSV corner cell");
        string matrixXml = levels.ToText(DataTable.Format.Xml);
        Expect(matrixXml.Contains("key=" + (char)34 + "Level" + (char)34), "a matrix writes the key attribute in XML");
        DataTable xmlBack = DataTable.CreateFromText(matrixXml, DataTable.Format.Xml);
        ExpectEqual(xmlBack.Schema.KeyColumn.ToString(), "Level", "XML reads the key attribute back");
        ExpectEqual(xmlBack.GetValue(3, "hp").AsInt32(), 30, "the XML matrix keeps its cells");
        DataTable csvBack = DataTable.CreateFromText(matrixCsv, DataTable.Format.Csv);
        ExpectEqual(csvBack.Schema.KeyColumn.ToString(), "Key", "the empty CSV corner reads back as the Key column");
        ExpectEqual(csvBack.GetValue(3, "hp").AsInt32(), 30, "the CSV matrix keeps its cells and int keys");
        const string matrixPath = "user://data_tables_matrix.gdtable";
        ExpectEqual(levels.Save(matrixPath), Error.Ok, "a matrix saves as .gdtable");
        DataTable matrixBack = DataTable.LoadTable(matrixPath);
        ExpectEqual(matrixBack.Schema.KeyColumn.ToString(), "Level", "the .gdtable keeps the key column");
        var matrixReader = new DataTableReader();
        ExpectEqual(matrixReader.Open(matrixPath), Error.Ok, "the reader opens the matrix");
        ExpectEqual(matrixReader.GetKeyColumn().ToString(), "Level", "DataTableReader.GetKeyColumn() names the key column");
        matrixReader.Close();
        DirAccess.RemoveAbsolute(matrixPath);
        var items = new DataTable();
        items.AddColumns(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        items.AddRows(new Array<Dictionary> { new Dictionary { { "id", 1 }, { "name", "Archer" } }, new Dictionary { { "id", 2 }, { "name", "Knight" } } });
        items.KeyColumn = "id";
        ExpectEqual(items.KeyColumn.ToString(), "id", "KeyColumn is stored on the table");
        items.RenameColumn(0, "code");
        ExpectEqual(items.KeyColumn.ToString(), "code", "RenameColumn follows the key column");
        ExpectEqual(items.FindRow(2), 1, "FindRow uses the renamed key");
        ExpectEqual(items.GetValue(2, "name").AsString(), "Knight", "GetValue reads the row of the key");

        // A shared saved schema is copied before the key column is set: the other table keeps the schema as it was.
        var first = new DataTable();
        first.AddColumns(new Dictionary { { "id", (int)Variant.Type.Int }, { "name", (int)Variant.Type.String } });
        DataTableSchema shared = first.Schema;
        shared.TakeOverPath("res://shared_schema_check.tres");
        var second = new DataTable { Schema = shared };
        first.KeyColumn = "id";
        ExpectEqual(first.KeyColumn.ToString(), "id", "the first table has the key column");
        Expect(first.Schema != shared, "the first table got its own copy of the shared schema");
        ExpectEqual(shared.KeyColumn.ToString(), "", "the shared schema has no key column");
        Expect(second.Schema == shared && second.KeyColumn.ToString() == "", "the second table keeps the shared schema");
    }

    private void TestCreateFromClass()
    {
        DataTableSchema fromScript = DataTableSchema.CreateFromClass(GD.Load<Script>("res://scripts/cs/UnitRecord.cs"));
        ExpectEqual(fromScript.Columns.Count, 3, "a script class gives one column per exported property");
        ExpectEqual(fromScript.GetColumn("Hp").Type, Variant.Type.Int, "an int property is an int column");
        var typed = new Array<UnitRecord>();
        DataTableSchema fromArray = DataTableSchema.CreateFromClass(typed);
        ExpectEqual(fromArray.Columns.Count, 3, "an empty typed array gives the columns of its class");
        ExpectEqual(fromArray.GetColumn("Name").Type, Variant.Type.String, "the typed array keeps the column types");
        var table = new DataTable { Schema = fromArray };
        table.AddRow(new Dictionary { { "Id", 1 }, { "Name", "Archer" }, { "Hp", 40 } });
        ExpectEqual(table.GetCell(0, 2).AsInt32(), 40, "a table of the class keeps its cells");
    }
}
