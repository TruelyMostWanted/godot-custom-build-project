using Godot;

namespace TruelyInteractive.UserClassRowsCsharp;

public enum ItemType
{
    Weapon,
    Armor,
    Potion,
}

public enum Rarity
{
    Common,
    Uncommon,
    Rare,
    Epic,
}

/// <summary>A user class that is not part of the engine: the #471 item. The generator adds the column code.</summary>
[DataTableRow(KeyColumn = nameof(Id))]
public partial class Item
{
    public long Id;
    [DataTableRowColumn("item_name")]
    public string Name = "";
    public string Description = "";
    public int ItemLevel { get; set; }
    public int BuyPrice;
    public int SellPrice;
    public int RequiredLevel;
    public ItemType ItemType;
    public Rarity Rarity;
    public int MaxStackSize = 1;
    public double Weight;
    public bool Tradable;
}

/// <summary>The same columns on a Resource: rows can be Godot objects too.</summary>
[GlobalClass]
[DataTableRow(KeyColumn = nameof(Id))]
public partial class ItemResource : Resource
{
    [Export]
    public long Id;
    [Export]
    public string Name = "";
    [Export]
    public Rarity Rarity;
}

/// <summary>A plain base class: its members are columns of the derived row class, before the members of that class.</summary>
public class ItemBase
{
    public long Id;
    public string Name = "";
}

[DataTableRow(KeyColumn = nameof(Id))]
public partial class Weapon : ItemBase
{
    public int Damage;
    public double Speed = 1.0;
}

/// <summary>A row class without a key column.</summary>
[DataTableRow]
public partial class NoKeyRow
{
    public long Id;
}
