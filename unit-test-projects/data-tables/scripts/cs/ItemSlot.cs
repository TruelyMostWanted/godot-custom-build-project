using Godot;

namespace TruelyInteractive.DataTables;

/// <summary>Holds an ItemEntry: the nested resources two levels deep (Item.Data.Price) of the LoadArray check.</summary>
[GlobalClass]
public partial class ItemSlot : Resource
{
    [Export] public string Slot { get; set; } = "";
    [Export] public ItemEntry Item { get; set; } = new ItemEntry();
}
