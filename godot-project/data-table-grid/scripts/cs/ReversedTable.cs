using Godot;

namespace TruelyInteractive.DataTableGridGuide;

/// <summary>A table that sorts itself: returns the rows in reverse order. Used by Test.cs.</summary>
public partial class ReversedTable : DataTable
{
    public override int[] _GetSortedRows(int column, int order)
    {
        int count = GetRowCount();
        var rows = new int[count];
        for (int row = 0; row < count; row++)
        {
            rows[row] = count - 1 - row;
        }
        return rows;
    }
}
