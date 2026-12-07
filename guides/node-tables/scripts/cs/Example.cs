using Godot;

namespace TruelyInteractive.NodeTables;

/// <summary>Minimal example of Node Tables: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        var level = new Node();
        level.Name = "Level";
        AddChild(level);
        var player = new Node2D();
        player.Name = "Player";
        level.AddChild(player);
        var hud = new Control();
        hud.Name = "Hud";
        level.AddChild(hud);

        // A table of the descendants: node_path, visible, then every property Control declares.
        var table = level.CreateNodeTable(Node.NodeTableMode.Descendants, new string[] { "p:visible", "c:Control" });
        GD.Print("Columns: ", table.GetColumnCount());
        GD.Print("Hud visible: ", table.GetValue("Hud", "visible"));

        // Change cells and write them back.
        table.SetValue("Hud", "visible", false);
        table.SetValue("Player", "visible", false);
        level.ApplyNodeTable(table);
        GD.Print("Hud visible after apply: ", hud.Visible);

        // The same with SerializerOptions: every Color property, saved as CSV.
        var options = new SerializerOptions { PropertyFilter = ["t:Color"] };
        var colors = DataTable.CreateFromNodes(level, Node.NodeTableMode.Descendants, options);
        colors.Save("user://node_tables_example_cs.csv");
        GD.Print("Color columns: ", colors.GetColumnCount() - 1);
        DirAccess.RemoveAbsolute("user://node_tables_example_cs.csv");
        GetTree().Quit();
    }
}
