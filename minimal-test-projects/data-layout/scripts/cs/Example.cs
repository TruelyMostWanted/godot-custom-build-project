using Godot;

namespace TruelyInteractive.DataLayout;

/// <summary>Minimal example of Data Layout: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // DataLayout from a class
        var layout = Godot.DataLayout.CreateFromClass(GD.Load<GDScript>("res://data-layout/scripts/gd/Item.gd"));
        GD.Print(layout.Columns.Count);
        // Typed text values
        var result = layout.ConvertValues(new Godot.Collections.Dictionary { ["id"] = "5" });
        GD.Print(result.GetValue());
        GetTree().Quit();
    }
}
