using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DataTableGridGuide;

/// <summary>Full API test of DataTableGrid (DataTableGrid, plus DataTable.GetSortedRows). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private static DataTable MakeTable(int rows)
    {
        var table = new DataTable();
        table.AddColumn("id", Variant.Type.Int);
        table.AddColumn("name", Variant.Type.String);
        table.AddColumn("tint", Variant.Type.Color);
        for (int row = 0; row < rows; row++)
        {
            table.AddRow(new Dictionary { { "id", rows - row }, { "name", $"Unit {row}" }, { "tint", Colors.Red } });
        }
        return table;
    }

    protected override async Task RunTests()
    {
        var table = MakeTable(1000);
        var grid = new DataTableGrid();
        grid.Size = new Vector2(400, 300);
        grid.Table = table;
        AddChild(grid);

        // Defaults.
        Expect(grid.Editable, "editable by default");
        Expect(grid.CommitEdits, "CommitEdits by default");
        Expect(grid.Sortable, "sortable by default");
        ExpectEqual(grid.RowHeader, DataTableGrid.RowHeaderMode.Auto, "row header is automatic by default");
        Expect(grid.ColumnTitlesVisible, "column titles visible by default");
        Expect(grid.ColumnTypesVisible, "column types visible by default");
        Expect(grid.SelectMode == DataTableGrid.SelectionKind.Rows, "Rows by default");
        Expect(grid.SortColumn == DataTableGrid.SortColumnNone, "unsorted by default");
        Expect(grid.SortOrder == DataTable.SortOrder.Ascending, "ascending by default");

        // View mapping.
        Expect(grid.GetTableRow(10) == 10, "identity without sorting");
        grid.SortColumn = 0;
        Expect(grid.GetTableRow(0) == 999, "id 1 is the last table row");
        Expect(grid.GetViewRow(999) == 0, "and the first view row");
        Expect(table.GetSortedRows(0)[0] == 999, "DataTable.GetSortedRows gives the same order");
        grid.SortOrder = DataTable.SortOrder.Descending;
        Expect(grid.GetTableRow(0) == 0, "descending puts id 1000 first");
        grid.SortColumn = (int)DataTableGrid.SortColumnNone;
        grid.SortOrder = DataTable.SortOrder.Ascending;

        // Columns.
        grid.SetColumnWidth(1, 150);
        Expect(grid.GetColumnWidth(1) == 150, "column width set");
        grid.SetColumnWidth(1, 0);
        Expect(grid.GetColumnWidth(1) > 0, "automatic width measured");
        grid.SetColumnExpand(1, true);
        Expect(grid.IsColumnExpand(1), "column expands");
        grid.SetColumnEditable(0, false);
        Expect(!grid.IsColumnEditable(0), "column read-only");
        Expect(!grid.EditCell(0, 0), "read-only column does not edit");

        // Selection.
        int changes = 0;
        grid.SelectionChanged += () => changes++;
        grid.SelectCell(5, 1);
        Expect(grid.GetSelectedCell() == new Vector2I(1, 5), "selected cell is (column, row)");
        Expect(grid.IsRowSelected(5), "its row is selected");
        grid.SelectRow(7, false);
        int[] rows = grid.GetSelectedRows();
        Expect(rows.Length == 2 && rows[0] == 5 && rows[1] == 7, "rows added to the selection");
        grid.SelectMode = DataTableGrid.SelectionKind.Cells;
        grid.SelectRow(3);
        Expect(grid.GetSelectedRows().Length == 1, "cells mode selects the cells of row 3");
        grid.DeselectAll();
        Expect(grid.GetSelectedRows().Length == 0, "nothing selected");
        Expect(changes >= 4, "SelectionChanged emitted");
        grid.SelectMode = DataTableGrid.SelectionKind.Rows;

        // Selection follows inserted and removed rows.
        grid.SelectRow(10);
        table.InsertRow(0, new Dictionary { { "id", 0 } });
        Expect(grid.IsRowSelected(11), "selection moved down with the inserted row");
        table.RemoveRows(0, 1);
        Expect(grid.IsRowSelected(10), "and back up with the removed row");

        // Editing.
        int edited = 0;
        grid.CellEdited += (row, column, value) => edited++;
        Expect(grid.EditCell(2, 1), "String cell edits");
        Expect(grid.IsEditing(), "editor open");
        grid.CancelCellEdit();
        Expect(!grid.IsEditing(), "editor closed");
        Expect(edited == 0, "cancel does not report");
        grid.EditCell(2, 2);
        grid.SubmitCellEdit(Colors.Blue);
        Expect((Color)table.GetCell(2, 2) == Colors.Blue, "Color cell written");
        Expect(edited == 1, "CellEdited once");
        grid.Editable = false;
        Expect(!grid.EditCell(2, 1), "not editable grid");
        grid.Editable = true;

        // Editor value (SetCellEditValue / GetCellEditValue).
        grid.EditCell(2, 1);
        Expect((string)grid.GetCellEditValue() == "Unit 2", "the edit value starts as the cell value");
        grid.SetCellEditValue("Renamed");
        Expect((string)grid.GetCellEditValue() == "Renamed", "the editor reports its value");
        grid.CancelCellEdit();
        Expect((string)table.GetCell(2, 1) == "Unit 2", "cancel leaves the cell unchanged");

        // New signals.
        int pastedCells = 0;
        grid.CellsPasted += (pastedRows, pastedColumns, values) => pastedCells += pastedRows.Length + pastedColumns.Length + values.Count;
        grid.EmitSignal(DataTableGrid.SignalName.CellsPasted, new int[] { 1 }, new int[] { 1 }, new Array { "Pasted" });
        Expect(pastedCells == 3, "CellsPasted carries rows, columns and values");
        int emptyClicks = 0;
        grid.EmptyClicked += (atPosition, mouseButtonIndex) => emptyClicks++;
        grid.EmitSignal(DataTableGrid.SignalName.EmptyClicked, new Vector2(10, 10), (long)MouseButton.Right);
        Expect(emptyClicks == 1, "EmptyClicked emitted");
        int droppedRow = -1;
        grid.RowDropRequested += (row, column, value) => droppedRow = (int)row;
        grid.EmitSignal(DataTableGrid.SignalName.RowDropRequested, 2, 0, "Dropped");
        Expect(droppedRow == 2, "RowDropRequested carries row, column and value");

        // Sorted order of the rows as a view of the table.
        var sortedTable = new DataTable();
        sortedTable.AddColumn("id", Variant.Type.Int);
        sortedTable.AddRow(new Dictionary { { "id", 3 } });
        sortedTable.AddRow(new Dictionary { { "id", 1 } });
        sortedTable.AddRow(new Dictionary { { "id", 2 } });
        int[] sorted = sortedTable.GetSortedRows(0);
        Expect(sorted.Length == 3 && sorted[0] == 1 && sorted[1] == 2 && sorted[2] == 0, "GetSortedRows gives the ascending order");

        // Scrolling.
        grid.EnsureCellVisible(990, 1);
        Rect2 rect = grid.GetCellRect(990, 1);
        Expect(rect.Position.Y >= 0 && rect.End.Y <= grid.Size.Y, "row 990 scrolled into view");

        // Paging: row_offset and row_limit show a page of the sorted, filtered view.
        grid.DeselectAll();
        int pageChanges = 0;
        grid.RowRangeChanged += () => pageChanges++;
        Expect(grid.RowOffset == 0 && grid.RowLimit == 0, "no paging by default");
        grid.RowLimit = 100;
        grid.RowOffset = 200;
        Expect(pageChanges == 2, "row_range_changed per change");
        Expect(grid.GetShownRowCount() == 1000, "paging keeps every row in the view");
        var pageTop = grid.GetCellRect(200, 1);
        Expect(pageTop.Position.Y < grid.GetCellRect(201, 1).Position.Y && pageTop.Position.Y < 100f, "the first row of the page is at the top");
        grid.EnsureCellVisible(5, 1);
        Expect(grid.RowOffset == 0, "EnsureCellVisible shows the page of the row");
        grid.SortColumn = 0;
        grid.RowOffset = 300;
        Expect(grid.GetTableRow(300) == 699, "a page is a window of the sorted order");
        grid.SortColumn = (int)DataTableGrid.SortColumnNone;
        grid.RowOffset = 0;
        grid.SelectRow(3);
        grid.SelectRow(950, false);
        grid.RowOffset = 100;
        Expect(grid.GetSelectedRowCount() == 2, "the selection stays in table rows across pages");
        int[] pageRows = grid.GetSelectedRows();
        Expect(pageRows.Length == 2 && pageRows[0] == 3 && pageRows[1] == 950, "and lists them");
        grid.RowLimit = 0;
        grid.RowOffset = 0;
        grid.DeselectAll();

        // Select all and paging at 100,000 rows: the count and a page step do not depend on the row count.
        var big = new DataTable();
        big.AddColumn("id", Variant.Type.Int);
        var bigRows = new Godot.Collections.Array<Dictionary>();
        for (int i = 0; i < 100000; i++)
        {
            bigRows.Add(new Dictionary { { "id", i } });
        }
        big.AddRows(bigRows);
        var bigGrid = new DataTableGrid { Size = new Vector2(400, 300), Table = big };
        AddChild(bigGrid);
        bigGrid.GrabFocus();
        Input.ParseInputEvent(new InputEventKey { Keycode = Key.A, CtrlPressed = true, Pressed = true });
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        ulong started = Time.GetTicksUsec();
        int selectedCount = bigGrid.GetSelectedRowCount();
        ulong countUsec = Time.GetTicksUsec() - started;
        Expect(selectedCount == 100000, "Ctrl+A selects all 100,000 rows");
        Expect(countUsec < 1000, $"GetSelectedRowCount takes under 1 ms ({countUsec} us)");
        bigGrid.RowLimit = 1000;
        started = Time.GetTicksUsec();
        bigGrid.RowOffset = 50000;
        ulong stepUsec = Time.GetTicksUsec() - started;
        Expect(stepUsec < 16000, $"a page step takes under 16 ms ({stepUsec} us)");
        Expect(bigGrid.GetSelectedRowCount() == 100000, "the selection is kept over a page step");
        bigGrid.RowOffset = 98000;
        for (int i = 0; i < 3; i++)
        {
            Input.ParseInputEvent(new InputEventKey { Keycode = Key.Pagedown, CtrlPressed = true, Pressed = true });
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        Expect(bigGrid.RowOffset == 99000, "Ctrl+PageDown stops on the last page");
        bigGrid.QueueFree();

        // Display options.
        grid.RowHeader = DataTableGrid.RowHeaderMode.None;
        ExpectEqual(grid.RowHeader, DataTableGrid.RowHeaderMode.None, "RowHeader is set and read back");
        grid.ColumnTitlesVisible = false;
        grid.ColumnTypesVisible = false;
        Expect(grid.RowHeader == DataTableGrid.RowHeaderMode.None && !grid.ColumnTitlesVisible && !grid.ColumnTypesVisible, "display options off");

        // Theme items of the default theme.
        Expect(grid.HasThemeStylebox("selected_focus"), "theme stylebox selected_focus");
        Expect(grid.HasThemeIcon("sort_ascending"), "theme icon sort_ascending");
        Expect(grid.HasThemeColor("guide_color"), "theme color guide_color");

        // Own text format (DataTableGrid._GetCellText, _ParseCellText).
        var seconds = new DataTable();
        seconds.AddColumn("time", Variant.Type.Float);
        seconds.AddRow(new Dictionary { { "time", 1.5 } });
        var msGrid = new MillisecondGrid { Size = new Vector2(300, 100), Table = seconds };
        AddChild(msGrid);
        Expect(msGrid.GetTooltip(msGrid.GetCellRect(0, 0).GetCenter()) == "1500ms", "_GetCellText is shown");
        msGrid.EditCell(0, 0);
        var editor = (LineEdit)msGrid.FindChildren("*", "LineEdit", true, false)[0];
        Expect(editor.Text == "1500ms", "the editor starts with the text of _GetCellText");
        editor.Text = "2500ms";
        editor.EmitSignal(LineEdit.SignalName.TextChanged, "2500ms");
        msGrid.EditCell(0, 0); // Opening an editor applies the open one.
        msGrid.CancelCellEdit();
        Expect(Mathf.IsEqualApprox((float)seconds.GetCell(0, 0).AsDouble(), 2.5f), "_ParseCellText reads the typed text");
        msGrid.QueueFree();

        grid.QueueFree();
    }
}

public partial class MillisecondGrid : DataTableGrid
{
    public override string _GetCellText(int row, int column)
    {
        return column == 0 ? $"{Mathf.RoundToInt(Table.GetCell(row, column).AsDouble() * 1000.0)}ms" : Table.GetCell(row, column).ToString();
    }

    public override Variant _ParseCellText(int row, int column, string text)
    {
        return column == 0 && text.EndsWith("ms") ? double.Parse(text[..^2], System.Globalization.CultureInfo.InvariantCulture) / 1000.0 : default;
    }
}
