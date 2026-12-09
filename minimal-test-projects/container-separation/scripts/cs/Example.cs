using Godot;

namespace TruelyInteractive.ContainerSeparation;

/// <summary>Minimal example of Container Separation: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Set the space between children.
        var box = new VBoxContainer();
        AddChild(box);
        box.Separation = 12;
        GD.Print("Separation: ", box.Separation);

        // Grid and flow containers have a horizontal and a vertical value.
        var grid = new GridContainer();
        AddChild(grid);
        grid.HSeparation = 8;
        grid.VSeparation = 16;
        GD.Print("Grid: ", grid.HSeparation, " x ", grid.VSeparation);

        // Margins of a MarginContainer.
        var margin = new MarginContainer();
        AddChild(margin);
        margin.MarginLeft = 24;
        margin.MarginTop = 24;
        GD.Print("Margin: ", margin.MarginLeft, ", ", margin.MarginTop);

        // Go back to the theme value.
        box.RemoveThemeConstantOverride("separation");
        GD.Print("Back to the theme: ", box.Separation);
        GetTree().Quit();
    }
}
