using Godot;
using Godot.Collections;

namespace TruelyInteractive.UserClassRows;

/// <summary>Example of typed rows: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        using (var file = FileAccess.Open("user://items_cs.csv", FileAccess.ModeFlags.Write))
        {
            file.StoreString("Id,ItemName,ItemType,Rarity,Weight\n1,Sword,WEAPON,common,2.5\n2,Plate,Armor,Rare,9.0\n");
        }
        var items = new Array<ShopItemCs>();
        Error error = DataTable.LoadArray("user://items_cs.csv", (Godot.Collections.Array)items);
        GD.Print("Loaded ", items.Count, " items, error ", error);
        foreach (ShopItemCs item in items)
        {
            GD.Print(item.Id, " ", item.ItemName, " ", item.ItemType);
        }
        var validation = new DataTableValidation();
        DataTable.LoadArray("user://items_cs.csv", (Godot.Collections.Array)items, null, validation);
        GD.Print("Issues: ", validation.GetIssueCount());
        var index = DataTableArrayIndex.Create((Godot.Collections.Array)items, "Id");
        var plate = (ShopItemCs)index.GetByKey(2);
        GD.Print("Item 2: ", plate.ItemName);
        DataTable.SaveArray((Godot.Collections.Array)items, "user://items_cs_saved.json");
        DirAccess.RemoveAbsolute("user://items_cs.csv");
        DirAccess.RemoveAbsolute("user://items_cs_saved.json");
        GetTree().Quit();
    }
}
