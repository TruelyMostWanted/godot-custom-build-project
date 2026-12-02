using Godot;

namespace TruelyInteractive.TileMapQuadrants;

/// <summary>Minimal example of Tile Map Quadrants: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        var ground = new TileMapLayer();
        AddChild(ground);

        // Turn one rendering quadrant off: its tiles are not drawn, the cells stay.
        ground.SetRenderingQuadrantEnabled(new Vector2I(3, 2), false);
        GD.Print(ground.IsRenderingQuadrantEnabled(new Vector2I(3, 2)));

        // Turn the collision of the quadrant around a cell off.
        Vector2I quadrant = ground.GetPhysicsQuadrantAt(new Vector2I(40, 5));
        ground.SetPhysicsQuadrantEnabled(quadrant, false);
        GD.Print(ground.GetPhysicsQuadrantRect(quadrant));

        // Turn a block of quadrants off at once.
        ground.SetRenderingQuadrantsEnabled(new Rect2I(0, 0, 4, 4), false);
        GD.Print(ground.DisabledRenderingQuadrants.Length);

        GetTree().Quit();
    }
}
