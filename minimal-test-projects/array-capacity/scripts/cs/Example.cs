using Godot;
using Godot.Collections;

namespace TruelyInteractive.ArrayCapacity;

/// <summary>Minimal example of Array Capacity: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Create an untyped array with 1000 items of capacity reserved.
        var items = Array.WithCapacity(1000);
        GD.Print($"Untyped capacity: {items.Capacity}");
        // Create a typed Array of int with capacity reserved.
        var numbers = Array.WithCapacity<int>(1000);
        // Reserve before a fill loop, so the appends do not grow the array.
        var filled = new Array();
        filled.Reserve(1000);
        for (int i = 0; i < 1000; i++)
        {
            filled.Add(i);
        }
        GD.Print($"Capacity after fill: {filled.Capacity}");
        // Release the unused capacity after the fill.
        filled.TrimExcess();
        GD.Print($"Capacity after TrimExcess: {filled.Capacity}");
        // Copy an array with room to grow: the capacity is the next power of two of the count.
        var copy = new Array(filled);
        GD.Print($"Capacity of the copy: {copy.Capacity}");
        GetTree().Quit();
    }
}
