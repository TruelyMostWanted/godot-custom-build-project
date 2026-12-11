using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.NodeRecords;

/// <summary>Full API test of Node Records and the path calls of Node. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private GDScript _spawnerScript;
    private GDScript _chestScript;

    protected override async Task RunTests()
    {
        _spawnerScript = GD.Load<GDScript>("res://scripts/gd/Spawner.gd");
        _chestScript = GD.Load<GDScript>("res://scripts/gd/Chest.gd");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        TestCollectKeys();
        TestCollectSelection();
        TestCollectScope();
        TestApply();
        TestNodeVariables();
        TestPathCalls();
    }

    /// <summary>Builds Level (at /root/Level) with Spawners/RatSpawner, Spawners/BatSpawner, Chests/Chest and Player.</summary>
    private Node2D MakeLevel()
    {
        var level = new Node2D();
        level.Name = "Level";
        GetTree().Root.AddChild(level);
        var spawners = new Node2D();
        spawners.Name = "Spawners";
        level.AddChild(spawners);
        var rat = new Marker2D();
        rat.SetScript(_spawnerScript);
        rat.Name = "RatSpawner";
        rat.Set("enemy_id", "rat");
        rat.Set("count", 5);
        spawners.AddChild(rat);
        var bat = new Marker2D();
        bat.SetScript(_spawnerScript);
        bat.Name = "BatSpawner";
        bat.Set("enemy_id", "bat");
        bat.Set("count", 2);
        spawners.AddChild(bat);
        var chests = new Node2D();
        chests.Name = "Chests";
        level.AddChild(chests);
        var chest = new Area2D();
        chest.SetScript(_chestScript);
        chest.Name = "Chest";
        chest.Set("spawner", rat);
        chests.AddChild(chest);
        var player = new Node2D();
        player.Name = "Player";
        level.AddChild(player);
        return level;
    }

    private void FreeLevel(Node level)
    {
        GetTree().Root.RemoveChild(level);
        level.Free();
    }

    private void TestCollectKeys()
    {
        var level = MakeLevel();
        var records = Godot.NodeRecords.Collect(level, null, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        ExpectEqual(records.Count, 3, "Collect gives one record per node with a chosen variable");
        var keys = new Godot.Collections.Array(records[0].Keys);
        ExpectEqual(keys[0].ToString(), "node_path", "a record starts with node_path");
        ExpectEqual(keys[1].ToString(), "type", "type is the second key");
        ExpectEqual(keys[2].ToString(), "script", "script is the third key");
        ExpectEqual(keys[3].ToString(), "enemy_id", "enemy_id follows the fixed keys");
        ExpectEqual(keys[4].ToString(), "count", "count is the last key");
        ExpectEqual(records[0]["node_path"].ToString(), "Spawners/RatSpawner", "node_path is relative to the node passed");
        ExpectEqual(records[0]["type"].ToString(), "Marker2D", "type is the engine class");
        Expect(records[0]["script"].ToString().EndsWith("Spawner.gd"), "script is the script path");
        ExpectEqual(records[0]["enemy_id"].ToString(), "rat", "enemy_id is written as text");
        ExpectEqual((long)records[0]["count"], 5L, "count is written as an int");
        ExpectEqual(records[1]["node_path"].ToString(), "Spawners/BatSpawner", "records follow the tree order");
        ExpectEqual(records[2]["node_path"].ToString(), "Chests/Chest", "the chest comes after the spawners");
        ExpectEqual(records[2].Keys.Count, 4, "the chest record holds its node variable");
        var own = Godot.NodeRecords.Collect(level.GetNode("Spawners/RatSpawner"), null, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        ExpectEqual(own[0]["node_path"].ToString(), ".", "the node passed is \".\" in its own record");
        FreeLevel(level);
    }

    private void TestCollectSelection()
    {
        var level = MakeLevel();
        var selection = new PropertySelection();
        selection.Classes = ["RecordSpawner"];
        selection.Properties = ["enemy_id"];
        var records = Godot.NodeRecords.Collect(level, selection, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        ExpectEqual(records.Count, 2, "a script class counts as a node class");
        var markers = new PropertySelection();
        markers.Classes = ["Marker2D"];
        markers.Properties = ["position"];
        var positions = Godot.NodeRecords.Collect(level, markers, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        ExpectEqual(positions.Count, 2, "a built-in class chooses the nodes of that class");
        Expect(positions[0].ContainsKey("position"), "a built-in variable like position is chosen");
        FreeLevel(level);
    }

    private void TestCollectScope()
    {
        var level = MakeLevel();
        ExpectEqual((int)Godot.NodeRecords.Scope.Children, 0, "Children value");
        ExpectEqual((int)Godot.NodeRecords.Scope.Descendants, 1, "Descendants value");
        ExpectEqual((int)Godot.NodeRecords.Scope.SelfAndChildren, 2, "SelfAndChildren value");
        ExpectEqual((int)Godot.NodeRecords.Scope.SelfAndDescendants, 3, "SelfAndDescendants value");
        ExpectEqual(Godot.NodeRecords.Collect(level.GetNode("Spawners"), null, Godot.NodeRecords.Scope.Children, null).Count, 2, "Children takes the direct children");
        ExpectEqual(Godot.NodeRecords.Collect(level, null, Godot.NodeRecords.Scope.Descendants, null).Count, 3, "Descendants skips the node itself");
        ExpectEqual(Godot.NodeRecords.Collect(level.GetNode("Chests"), null, Godot.NodeRecords.Scope.SelfAndChildren, null).Count, 1, "SelfAndChildren takes the node and its children");
        FreeLevel(level);
    }

    private void TestApply()
    {
        var level = MakeLevel();
        var records = Godot.NodeRecords.Collect(level, null, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        records[1]["count"] = 9;
        var result = Godot.NodeRecords.Apply(level, (Godot.Collections.Array)records, null);
        ExpectEqual((long)result.GetValue(), 3L, "Apply gives the number of applied records");
        ExpectEqual(result.GetWarnings().Length, 0, "a clean round trip has no warnings");
        ExpectEqual((long)level.GetNode("Spawners/BatSpawner").Get("count"), 9L, "Apply writes count");
        var bad = new Godot.Collections.Array<Godot.Collections.Dictionary>();
        bad.Add(new Godot.Collections.Dictionary { { "node_path", "Missing" }, { "type", "Marker2D" } });
        bad.Add(new Godot.Collections.Dictionary { { "node_path", "Spawners/RatSpawner" }, { "type", "Area2D" }, { "count", 4 } });
        var missing = Godot.NodeRecords.Apply(level, (Godot.Collections.Array)bad, null);
        ExpectEqual((long)missing.GetValue(), 0L, "records without a node or of another type are not counted");
        ExpectEqual(missing.GetWarnings().Length, 2, "each of them is one warning");
        ExpectEqual((long)level.GetNode("Spawners/RatSpawner").Get("count"), 5L, "a record of another type writes nothing");
        FreeLevel(level);
    }

    private void TestNodeVariables()
    {
        var level = MakeLevel();
        var rat = level.GetNode("Spawners/RatSpawner");
        var chest = level.GetNode("Chests/Chest");
        var records = Godot.NodeRecords.Collect(level, null, Godot.NodeRecords.Scope.SelfAndDescendants, null);
        Expect(records[2]["spawner"].ToString().EndsWith("RatSpawner"), "a node variable is written as a path");
        chest.Set("spawner", new Variant());
        Godot.NodeRecords.Apply(level, (Godot.Collections.Array)records, null);
        Expect(chest.Get("spawner").AsGodotObject() == rat, "the path is read back to the same node");
        FreeLevel(level);
    }

    private void TestPathCalls()
    {
        var level = MakeLevel();
        var player = level.GetNode("Player");
        ExpectEqual(player.GetPathFromNode(level).ToString(), "Player", "GetPathFromNode gives the path from the node");
        ExpectEqual(player.GetPathFromRoot().ToString(), "Level/Player", "GetPathFromRoot gives the path from the root");
        ExpectEqual(player.GetPathFromWindow().ToString(), "Level/Player", "GetPathFromWindow gives the path from the window");
        ExpectEqual(player.GetPathFromViewport().ToString(), "Level/Player", "GetPathFromViewport gives the path from the viewport");
        ExpectEqual(player.GetPathToRoot().ToString(), "../..", "GetPathToRoot gives the path to the root");
        ExpectEqual(player.GetPathToWindow().ToString(), "../..", "GetPathToWindow gives the path to the window");
        ExpectEqual(player.GetPathToViewport().ToString(), "../..", "GetPathToViewport gives the path to the viewport");
        FreeLevel(level);
    }
}
