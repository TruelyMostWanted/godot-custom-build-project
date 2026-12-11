using Godot;

namespace TruelyInteractive.IniModule;

/// <summary>Minimal example of INI: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/INI</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // A list of records
        var first = new Godot.Collections.Dictionary { ["id"] = "first_blood", ["tags"] = new Godot.Collections.Array { "melee", "metal" }, ["reward"] = new Godot.Collections.Dictionary { ["gold"] = 50 } };
        var quests = new Godot.Collections.Array { first, new Godot.Collections.Dictionary { ["id"] = "survivor" } };
        var text = IniSerializer.Serialize(quests);
        GD.Print(text);
        // One record alone, a value with parts
        GD.Print(IniSerializer.Serialize(new Godot.Collections.Dictionary { ["name"] = "Ada", ["position"] = new Godot.Collections.Dictionary { ["x"] = 4, ["y"] = 2 } }));
        // Read back: without a type every value is text
        var records = IniDeserializer.Deserialize(text, default).AsGodotArray();
        GD.Print(records[0].AsGodotDictionary()["reward"]);
        // A name, and a file
        var options = new IniOptions();
        options.Name = "quests";
        IniSerializer.SerializeToFile("user://quests.ini", quests, options);
        var result = IniDeserializer.TryDeserialize(FileAccess.GetFileAsString("user://quests.ini"), default, options);
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage(), " at line ", result.GetErrorLine());
        }
        GetTree().Quit();
    }
}
