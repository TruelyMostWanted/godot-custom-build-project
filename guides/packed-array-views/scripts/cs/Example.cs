using System;
using Godot;
using Godot.Collections;

namespace TruelyInteractive.PackedArrayViews;

/// <summary>Minimal example of Packed Array Views: the snippets of the wiki guide, in order. GDScript has no views: scripts/gd/Example.gd reads the same data.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Create a table with an int and a float column.
        var units = new DataTable();
        units.AddColumn("hp", Variant.Type.Int);
        units.AddColumn("speed", Variant.Type.Float);
        units.AddRow(new Dictionary { { "hp", 40 }, { "speed", 1.5 } });
        units.AddRow(new Dictionary { { "hp", 55 }, { "speed", 2.0 } });
        units.AddRow(new Dictionary { { "hp", 30 }, { "speed", 0.25 } });

        // Read a column without a copy.
        using Variant column = units.GetColumnValues(0);
        using PackedArray<long> hp = column.AsPackedArray<long>();
        long total = 0;
        foreach (long value in hp.AsReadOnlySpan())
        {
            total += value;
        }
        GD.Print("Rows: ", hp.Count, ", total hp: ", total);

        // A view is a snapshot: the engine copies the buffer before it writes.
        units.SetCell(0, 0, 100);
        GD.Print("View still reads: ", hp.AsReadOnlySpan()[0], ", table now has: ", units.GetCell(0, 0));

        // The element type must match exactly.
        try
        {
            using PackedArray<int> wrong = column.AsPackedArray<int>();
        }
        catch (InvalidCastException exception)
        {
            GD.Print(exception.Message);
        }

        // A packed array from Get or Call works the same way.
        SetMeta("path", new Vector2[] { new(0, 0), new(4, 3) });
        using Variant stored = GetMeta("path");
        using PackedArray<Vector2> path = stored.AsPackedArray<Vector2>();
        ReadOnlySpan<Vector2> points = path.AsReadOnlySpan();
        GD.Print("Path length: ", points[0].DistanceTo(points[1]));

        // Some engine getters have a sibling that returns a view.
        Image image = Image.CreateEmpty(64, 64, false, Image.Format.Rgba8);
        using PackedArray<byte> pixels = image.GetDataPacked();
        GD.Print("Image bytes: ", pixels.Count);
        GetTree().Quit();
    }
}
