using Godot;

[GlobalClass]
public partial class Item : Resource
{
    public enum ItemKind { Weapon, Armor, Potion }
    public enum RarityKind { Common, Uncommon, Rare, Epic, Legendary }

    [Export] public int Id { get; set; } = 0;
    [Export] public string Name { get; set; } = "";
    [Export] public string Description { get; set; } = "";
    [Export] public int ItemLevel { get; set; } = 0;
    [Export] public int BuyPrice { get; set; } = 0;
    [Export] public int SellPrice { get; set; } = 0;
    [Export] public int RequiredLevel { get; set; } = 0;
    [Export] public ItemKind ItemType { get; set; }
    [Export] public RarityKind Rarity { get; set; }
    [Export] public int MaxStackSize { get; set; } = 0;

    // Columns of the table as managed arrays, one engine call per column (variant D).
    public static long FetchColumns(DataTable table)
    {
        long check = 0;
        var c0 = table.GetColumnValues(table.FindColumn("Id")).AsInt64Array(); check += c0.Length;
        var c1 = table.GetColumnValues(table.FindColumn("Name")).AsStringArray(); check += c1.Length;
        var c2 = table.GetColumnValues(table.FindColumn("Description")).AsStringArray(); check += c2.Length;
        var c3 = table.GetColumnValues(table.FindColumn("ItemLevel")).AsInt64Array(); check += c3.Length;
        var c4 = table.GetColumnValues(table.FindColumn("BuyPrice")).AsInt64Array(); check += c4.Length;
        var c5 = table.GetColumnValues(table.FindColumn("SellPrice")).AsInt64Array(); check += c5.Length;
        var c6 = table.GetColumnValues(table.FindColumn("RequiredLevel")).AsInt64Array(); check += c6.Length;
        var c7 = table.GetColumnValues(table.FindColumn("ItemType")).AsInt64Array(); check += c7.Length;
        var c8 = table.GetColumnValues(table.FindColumn("Rarity")).AsInt64Array(); check += c8.Length;
        var c9 = table.GetColumnValues(table.FindColumn("MaxStackSize")).AsInt64Array(); check += c9.Length;
        return check;
    }

    // Objects built in C# from the typed column arrays (variant F).
    public static Item[] FromColumns(DataTable table)
    {
        int rows = table.GetRowCount();
        var c0 = table.GetColumnValues(table.FindColumn("Id")).AsInt64Array();
        var c1 = table.GetColumnValues(table.FindColumn("Name")).AsStringArray();
        var c2 = table.GetColumnValues(table.FindColumn("Description")).AsStringArray();
        var c3 = table.GetColumnValues(table.FindColumn("ItemLevel")).AsInt64Array();
        var c4 = table.GetColumnValues(table.FindColumn("BuyPrice")).AsInt64Array();
        var c5 = table.GetColumnValues(table.FindColumn("SellPrice")).AsInt64Array();
        var c6 = table.GetColumnValues(table.FindColumn("RequiredLevel")).AsInt64Array();
        var c7 = table.GetColumnValues(table.FindColumn("ItemType")).AsInt64Array();
        var c8 = table.GetColumnValues(table.FindColumn("Rarity")).AsInt64Array();
        var c9 = table.GetColumnValues(table.FindColumn("MaxStackSize")).AsInt64Array();
        var result = new Item[rows];
        for (int i = 0; i < rows; i++)
        {
            var o = new Item();
            o.Id = (int)c0[i];
            o.Name = c1[i];
            o.Description = c2[i];
            o.ItemLevel = (int)c3[i];
            o.BuyPrice = (int)c4[i];
            o.SellPrice = (int)c5[i];
            o.RequiredLevel = (int)c6[i];
            o.ItemType = (ItemKind)c7[i];
            o.Rarity = (RarityKind)c8[i];
            o.MaxStackSize = (int)c9[i];
            result[i] = o;
        }
        return result;
    }
}
