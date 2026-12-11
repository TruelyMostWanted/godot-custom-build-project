using Godot;

namespace TruelyInteractive.YamlModule;

/// <summary>Minimal example of YAML: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/YAML</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // A list of records, block style, no type marker
        var kills = new Godot.Collections.Dictionary { ["id"] = "kills", ["value"] = 3 };
        var other = new Godot.Collections.Dictionary { ["id"] = "no", ["tags"] = new Godot.Collections.Array { "melee", "metal" }, ["note"] = default(Variant) };
        var statistics = new Godot.Collections.Array { kills, other };
        var text = YamlSerializer.Serialize(statistics);
        GD.Print(text);
        // Read back: a quoted "no" is text, 3 is an int
        var records = YamlDeserializer.Deserialize(text, default).AsGodotArray();
        GD.Print(records[0].AsGodotDictionary()["value"], " ", records[1].AsGodotDictionary()["id"]);
        // A name puts the list under items:, a file call writes and reads a file
        var options = new YamlOptions();
        options.Name = "items";
        YamlSerializer.SerializeToFile("user://statistics.yaml", statistics, options);
        var result = YamlDeserializer.TryDeserializeFromFile("user://statistics.yaml", default, options);
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage(), " at line ", result.GetErrorLine());
        }
        // Anchors and aliases are read, the value is copied; the first document is used
        var reader = YamlReader.Open("user://statistics.yaml", options);
        GD.Print(reader.ReadRecords(10).Count);
        reader.Close();
        GetTree().Quit();
    }
}
