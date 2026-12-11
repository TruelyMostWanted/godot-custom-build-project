using Godot;

namespace TruelyInteractive.CsvModule;

/// <summary>Minimal example of Csv Module: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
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
        var text = CSVSerializer.Serialize(records);
        GD.Print(text);
        GD.Print(CSVDeserializer.Deserialize(text));
        // Options: separator and line ending
        var options = new CSVOptions { Separator = ";" };
        GD.Print(CSVSerializer.Serialize(records, options));
        // A result without printing an error
        var result = CSVDeserializer.TryDeserialize("id,power\n\"open\n");
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage(), " at line ", result.GetErrorLine());
        }
        GetTree().Quit();
    }
}
