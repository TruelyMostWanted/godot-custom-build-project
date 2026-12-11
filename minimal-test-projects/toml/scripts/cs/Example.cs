using Godot;

namespace TruelyInteractive.TomlModule;

/// <summary>Minimal example of TOML: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/TOML</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // A list of records
        var first = new Godot.Collections.Dictionary { ["id"] = "first_blood", ["tags"] = new Godot.Collections.Array { "melee", "metal" }, ["reward"] = new Godot.Collections.Dictionary { ["gold"] = 50 } };
        var quests = new Godot.Collections.Array { first, new Godot.Collections.Dictionary { ["id"] = "survivor" } };
        var text = TomlSerializer.Serialize(quests);
        GD.Print(text);
        // One record alone, a value with parts
        GD.Print(TomlSerializer.Serialize(new Godot.Collections.Dictionary { ["name"] = "Ada", ["position"] = new Godot.Collections.Dictionary { ["x"] = 4, ["y"] = 2 } }));
        // Read back
        var records = TomlDeserializer.Deserialize(text, default).AsGodotArray();
        GD.Print(records[0].AsGodotDictionary()["reward"]);
        // A name, and a file
        var options = new TomlOptions();
        options.Name = "quests";
        TomlSerializer.SerializeToFile("user://quests.toml", quests, options);
        var result = TomlDeserializer.TryDeserialize(FileAccess.GetFileAsString("user://quests.toml"), default, options);
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage(), " at line ", result.GetErrorLine());
        }
        GetTree().Quit();
    }
}
