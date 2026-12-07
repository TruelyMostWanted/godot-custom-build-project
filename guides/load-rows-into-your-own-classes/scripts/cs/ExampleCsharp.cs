using System.Collections.Generic;
using Godot;

namespace TruelyInteractive.UserClassRowsCsharp;

/// <summary>Minimal example of C# DataTableRows&lt;T&gt;: the snippets of the wiki guide, in order. No GDScript twin: DataTableRows is C# only.</summary>
public partial class ExampleCsharp : Node
{
    public override void _Ready()
    {
        // Save a list of your own class to any format
        var items = new List<Item>();
        items.Add(new Item { Id = 1, Name = "Iron Sword", ItemType = ItemType.Weapon, Rarity = Rarity.Common, BuyPrice = 50 });
        items.Add(new Item { Id = 2, Name = "Elixir", ItemType = ItemType.Potion, Rarity = Rarity.Rare, BuyPrice = 400 });
        DataTableRows<Item>.SaveAll(items, "user://example_items.csv");
        // Load all rows
        List<Item> loaded = DataTableRows<Item>.LoadAll("user://example_items.csv");
        GD.Print(loaded.Count, " ", loaded[1].Name, " ", loaded[1].ItemType);
        // Load as an array
        Item[] array = DataTableRows<Item>.LoadArray("user://example_items.csv");
        GD.Print(array.Length);
        // Read pages
        using DataTableRows<Item> rows = DataTableRows<Item>.Open("user://example_items.csv");
        List<Item> page = rows.ReadPage(1);
        GD.Print(page.Count, " ", rows.Position, " ", rows.IsEof);
        // Find a row by key
        Item elixir = rows.GetByKey(2);
        GD.Print(elixir.Name);
        DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath("user://example_items.csv"));
        GetTree().Quit();
    }
}
