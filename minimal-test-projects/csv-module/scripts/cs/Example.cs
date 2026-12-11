using Godot;

namespace TruelyInteractive.CsvModule;

/// <summary>Minimal example of CSV: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/CSV</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Write a list of records, read it back
        var records = new Godot.Collections.Array
        {
            new Godot.Collections.Dictionary { ["id"] = "sword", ["power"] = 3 },
            new Godot.Collections.Dictionary { ["id"] = "shield", ["power"] = 5 },
        };
        var text = CsvSerializer.Serialize(records);
        GD.Print(text);
        GD.Print(CsvDeserializer.Deserialize(text));
        // Options: separator and line ending
        var options = new CsvOptions { Separator = ";" };
        GD.Print(CsvSerializer.Serialize(records, options));
        // A result without printing an error
        var result = CsvDeserializer.TryDeserialize("id,power\n\"open\n");
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage(), " at line ", result.GetErrorLine());
        }
        GetTree().Quit();
    }
}
