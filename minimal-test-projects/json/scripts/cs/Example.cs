using Godot;

namespace TruelyInteractive.JsonModule;

/// <summary>Minimal example of JSON: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/JSON</summary>
public partial class Example : Node
{
    private const string Path = "user://statistics.json";

    public override void _Ready()
    {
        // A list of records, written without a type marker.
        string text = "[\n\t{ \"id\": \"kills\", \"value\": 3 },\n\t{ \"id\": \"deaths\", \"value\": 1 }\n]\n";
        using (var file = FileAccess.Open(Path, FileAccess.ModeFlags.Write))
        {
            file.StoreString(text);
        }

        // Read the records one by one.
        var reader = JsonReader.Open(Path);
        while (!reader.IsEof())
        {
            var record = reader.ReadRecord().AsGodotDictionary();
            GD.Print(record["id"], ": ", record["value"], " (", record["value"].VariantType, ")");
        }
        reader.Close();

        // Check without printing an error.
        var result = JsonDeserializer.TryDeserialize("[1, // comment\n2]");
        GD.Print("Comment refused: ", result.GetError() == Error.ParseError, " at line ", result.GetErrorLine());

        DirAccess.RemoveAbsolute(Path);
        GetTree().Quit();
    }
}
