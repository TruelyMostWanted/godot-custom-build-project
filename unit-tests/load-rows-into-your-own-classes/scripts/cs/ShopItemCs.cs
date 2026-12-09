using Godot;

namespace TruelyInteractive.UserClassRows;

/// <summary>A user class for DataTable.LoadArray(): the #471 item fields. Same as scripts/gd/shop_item.gd.</summary>
[GlobalClass]
public partial class ShopItemCs : Resource
{
    public enum ItemTypeKind { Weapon, Armor, Potion }

    public enum RarityKind { Common, Uncommon, Rare, Epic }

    [Export] public int Id { get; set; }
    [Export] public string ItemName { get; set; } = "";
    [Export] public string Description { get; set; } = "";
    [Export] public int ItemLevel { get; set; } = 1;
    [Export] public int BuyPrice { get; set; }
    [Export] public int SellPrice { get; set; }
    [Export] public int RequiredLevel { get; set; }
    [Export] public ItemTypeKind ItemType { get; set; }
    [Export] public RarityKind Rarity { get; set; }
    [Export] public int MaxStackSize { get; set; } = 1;
    [Export] public bool Tradable { get; set; }
    [Export] public double Weight { get; set; } = 0.5;
}
