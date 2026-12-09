using Godot;
using Godot.Collections;

namespace TruelyInteractive.DatabaseDock;

/// <summary>Minimal example of the Database dock and the Dataset dock: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string Shop = "res://data-docks/resources/shop.db";
    private const string Save = "user://shop_save_cs.db";

    public override void _Ready()
    {
        DatabaseDock();
        DatasetDock();
        GetTree().Quit();
    }

    private void DatabaseDock()
    {
        // Read the rows you edited in the dock.
        var shop = new SQLiteDatabase();
        shop.Open(Shop, SQLiteDatabase.OpenMode.ReadOnly);
        GD.Print(shop.Query("SELECT name, price FROM items ORDER BY id;"));

        // Read a view.
        GD.Print(shop.Query("SELECT name FROM cheap_items ORDER BY name;"));
        shop.Close();

        // Write like Save: all edits in one transaction.
        DirAccess.CopyAbsolute(Shop, Save);
        var save = new SQLiteDatabase();
        save.Open(Save);
        save.BeginTransaction();
        save.Execute("UPDATE items SET price = ? WHERE id = ?;", new Godot.Collections.Array { 0.75, 1 });
        save.Execute("INSERT INTO items (name) VALUES (?);", new Godot.Collections.Array { "Bread" });
        if (save.Commit() != Error.Ok)
        {
            save.Rollback();
        }
        GD.Print(save.Query("SELECT name, price FROM items ORDER BY id;"));
        save.Close();
        DirAccess.RemoveAbsolute(Save);

    }

    private void DatasetDock()
    {
        // Insert a column and write a block of cells.
        var csv = new Csv();
        csv.Parse("name,hp\nknight,100\narcher,80\n");
        csv.InsertColumn(1, "speed", "1.0");
        csv.SetCells(0, 2, new Array { new string[] { "120" } });
        GD.Print(string.Join(",", csv.GetHeader()));
        GD.Print(csv.GetCell(0, 2));

        // A JSON array of dictionaries is one row per dictionary.
        var json = new Json();
        json.Parse("[{\"name\": \"knight\", \"hp\": 100}]", true);
        Array rows = json.Data.AsGodotArray();
        GD.Print(rows.Count);
        GD.Print(json.GetParsedText());
    }
}
