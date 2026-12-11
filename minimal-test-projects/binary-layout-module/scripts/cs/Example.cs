using Godot;

namespace TruelyInteractive.BinaryLayoutModule;

/// <summary>Minimal example of Binary Layout: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Binary-Layout</summary>
public partial class Example : Node
{
    private const string Path = "user://items.bin";

    public override void _Ready()
    {
        // Describe one record: fixed fields in a fixed order
        var layout = new BinaryLayout();
        layout.AddField("id", BinaryLayout.FieldKind.Text, 16);
        layout.AddField("score", BinaryLayout.FieldKind.Int32);
        layout.AddField("position", BinaryLayout.FieldKind.Vector2);
        GD.Print("Record size: ", layout.GetRecordSize(), " bytes");
        // Write records, read them back
        var records = new Godot.Collections.Array
        {
            new Godot.Collections.Dictionary { ["id"] = "sword", ["score"] = 3, ["position"] = new Vector2(1, 2) },
            new Godot.Collections.Dictionary { ["id"] = "shield", ["score"] = 5, ["position"] = new Vector2(3, 4) },
        };
        var writer = BinaryRecordWriter.Open(Path, layout);
        writer.WriteRecords(records);
        writer.Close();
        var reader = BinaryRecordReader.Open(Path, layout);
        GD.Print(reader.ReadRecords(2));
        // Read one record of a big file without loading the file
        reader.SeekRecord(1);
        GD.Print(reader.ReadRecord());
        reader.Close();
        // A result without printing an error
        var result = BinaryRecordDeserializer.TryDeserialize(new byte[] { 1, 2, 3 }, default(Variant), layout);
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage());
        }
        DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath(Path));
        GetTree().Quit();
    }
}
