using Godot;
using Godot.Collections;

namespace TruelyInteractive.DataTableGridGuide;

/// <summary>Minimal example of DataTableGrid: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Show a table.
        var table = new DataTable();
        table.AddColumn("name", Variant.Type.String);
        table.AddColumn("hp", Variant.Type.Int);
        table.AddColumn("alive", Variant.Type.Bool);
        table.AddRow(new Dictionary { { "name", "Archer" }, { "hp", 40 }, { "alive", true } });
        table.AddRow(new Dictionary { { "name", "Knight" }, { "hp", 55 }, { "alive", true } });
        table.AddRow(new Dictionary { { "name", "Mage" }, { "hp", 30 }, { "alive", false } });
        var grid = new DataTableGrid();
        grid.Table = table;
        grid.CustomMinimumSize = new Vector2(400, 200);
        AddChild(grid);
        GD.Print("The grid shows the table: ", grid.Table == table);

        // Sort the view, not the data.
        grid.SortColumn = table.FindColumn("hp");
        grid.SortOrder = DataTable.SortOrder.Descending;
        int topRow = grid.GetTableRow(0);
        GD.Print("First shown row: ", table.GetCell(topRow, 0));
        GD.Print("First table row: ", table.GetCell(0, 0));

        // React to edits.
        grid.CellEdited += OnCellEdited;
        grid.EditCell(0, 1);
        grid.SubmitCellEdit(45);
        GD.Print("Archer hp: ", table.GetCell(0, 1));

        // Let the owner write (undo history): CommitEdits off.
        grid.CommitEdits = false;
        grid.EditCell(1, 1);
        grid.SubmitCellEdit(60);
        GD.Print("Knight hp stays: ", table.GetCell(1, 1));

        // Selection in table rows.
        grid.SelectMode = DataTableGrid.SelectModeEnum.Rows;
        grid.SelectRow(0);
        grid.SelectRow(2, false);
        GD.Print("Selected rows: ", string.Join(", ", grid.GetSelectedRows()));

        // Page the view: two rows per page, the second page. The selection stays in table rows.
        grid.RowLimit = 2;
        grid.RowOffset = 2;
        GD.Print("Rows in the view: ", grid.GetShownRowCount(), ", selected: ", grid.GetSelectedRowCount());
        grid.RowLimit = 0;
        grid.RowOffset = 0;

        // Requests: the grid asks, the owner removes.
        grid.RowsRemovalRequested += rows => table.RemoveRows(rows[0], rows.Length);
        grid.EmitSignal(DataTableGrid.SignalName.RowsRemovalRequested, new int[] { 2 });
        GD.Print("Rows left: ", table.GetRowCount());

        grid.QueueFree();
        GetTree().Quit();
    }

    private static void OnCellEdited(long row, long column, Variant value)
    {
        GD.Print($"Edited {row}, {column}: {value}");
    }
}
