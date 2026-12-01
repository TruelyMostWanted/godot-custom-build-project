using Godot;

namespace TruelyInteractive.BinaryTableFormat;

/// <summary>Target of DataTableReader.ReadObject(): one exported property per column, named like the columns. Same as scripts/gd/binary_table_item.gd.</summary>
public partial class BinaryTableItem : RefCounted
{
    [Export] public long id { get; set; }
    [Export] public string name { get; set; } = "";
    [Export] public long hp { get; set; }
}
