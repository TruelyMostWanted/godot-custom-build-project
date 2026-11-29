using Godot;
using Godot.Collections;

namespace TruelyInteractive.DataTables;

/// <summary>A table whose cells live in C#: one Dictionary per row, column index to value. Used by Test.cs.</summary>
public partial class RowsTable : DataTable
{
    public Array<Dictionary> Cells { get; } = [];

    public override int _GetRowCount()
    {
        return Cells.Count;
    }

    public override Variant _GetCell(int row, int column)
    {
        return Cells[row][column];
    }

    public override bool _HasCell(int row, int column)
    {
        return Cells[row].ContainsKey(column);
    }

    public override void _SetCell(int row, int column, Variant value)
    {
        Cells[row][column] = value;
    }

    public override void _EraseCell(int row, int column)
    {
        Cells[row].Remove(column);
    }

    public override void _InsertRows(int row, int count)
    {
        for (int index = 0; index < count; index++)
        {
            Cells.Insert(row, new Dictionary());
        }
    }

    public override void _RemoveRows(int row, int count)
    {
        for (int index = 0; index < count; index++)
        {
            Cells.RemoveAt(row);
        }
    }

    public override void _InsertColumn(int column)
    {
    }

    public override void _RemoveColumn(int column)
    {
    }

    public System.Collections.Generic.List<string> Renames { get; } = [];

    public override void _RenameColumn(int column, StringName name)
    {
        Renames.Add($"{GetColumnName(column)}>{name}");
    }

    // In place: the cells are converted here and the column keeps its place.
    public override bool _RetypeColumn(int column, int type)
    {
        foreach (Dictionary row in Cells)
        {
            if (row.ContainsKey(column))
            {
                // GD.Convert() builds the target type with a constructor, and String has none that takes an int.
                row[column] = (Variant.Type)type == Variant.Type.String ? row[column].AsString() : GD.Convert(row[column], (Variant.Type)type);
            }
        }
        return true;
    }
}
