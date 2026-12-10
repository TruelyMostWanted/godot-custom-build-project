using Godot;

namespace TruelyInteractive.NodeRecords;

/// <summary>Minimal example of Node Records: the snippets of the wiki guide, in order.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Node-Records</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Collect: the chosen classes and variables of the nodes below Level
        var selection = new PropertySelection();
        selection.Classes = ["Marker2D", "Area2D"];
        selection.Properties = ["enemy_id", "count", "spawner"];
        var records = Godot.NodeRecords.Collect(GetNode("Level"), selection, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        GD.Print(records);
        // Apply: write the records back, a missing node is a warning
        var result = Godot.NodeRecords.Apply(GetNode("Level"), (Godot.Collections.Array)records, null);
        GD.Print(result.GetValue(), " ", result.GetWarnings());
        // Path calls: the path of a node from the root and back
        var rat = GetNode("Level/Spawners/RatSpawner");
        GD.Print(rat.GetPathFromRoot());
        GD.Print(rat.GetPathToRoot());
        GetTree().Quit();
    }
}
