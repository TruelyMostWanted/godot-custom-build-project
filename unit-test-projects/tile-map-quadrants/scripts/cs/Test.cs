using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.TileMapQuadrants;

/// <summary>Full API test of Tile Map Quadrants (TileMapLayer rendering and physics quadrants on and off). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override async Task RunTests()
    {
        TestMath();
        TestState();
        TestRect();
        TestProperties();
        TestSizeChange();
        await TestPhysics();
        await TestYSort();
    }

    private static TileSet MakeTileSet()
    {
        var image = Image.CreateEmpty(16, 16, false, Image.Format.Rgba8);
        image.Fill(Colors.White);
        var source = new TileSetAtlasSource { Texture = ImageTexture.CreateFromImage(image), TextureRegionSize = new Vector2I(16, 16) };
        source.CreateTile(new Vector2I(0, 0));
        var tileSet = new TileSet { TileSize = new Vector2I(16, 16) };
        tileSet.AddPhysicsLayer();
        tileSet.AddSource(source, 0);
        TileData data = source.GetTileData(new Vector2I(0, 0), 0);
        data.AddCollisionPolygon(0);
        data.SetCollisionPolygonPoints(0, 0, new[] { new Vector2(-8, -8), new Vector2(8, -8), new Vector2(8, 8), new Vector2(-8, 8) });
        return tileSet;
    }

    private static TileMapLayer MakeLayer(TileSet tileSet)
    {
        var layer = new TileMapLayer { TileSet = tileSet, RenderingQuadrantSize = 4, PhysicsQuadrantSize = 4 };
        for (int y = 0; y < 12; y++)
        {
            for (int x = 0; x < 12; x++)
            {
                layer.SetCell(new Vector2I(x, y), 0, new Vector2I(0, 0));
            }
        }
        return layer;
    }

    private void TestMath()
    {
        var layer = new TileMapLayer { RenderingQuadrantSize = 16, PhysicsQuadrantSize = 8 };
        ExpectEqual(layer.GetRenderingQuadrantAt(new Vector2I(15, 16)), new Vector2I(0, 1), "GetRenderingQuadrantAt");
        ExpectEqual(layer.GetRenderingQuadrantAt(new Vector2I(-1, -16)), new Vector2I(-1, -1), "GetRenderingQuadrantAt negative");
        ExpectEqual(layer.GetPhysicsQuadrantAt(new Vector2I(15, 16)), new Vector2I(1, 2), "GetPhysicsQuadrantAt");
        ExpectEqual(layer.GetRenderingQuadrantRect(new Vector2I(2, -1)), new Rect2I(32, -16, 16, 16), "GetRenderingQuadrantRect");
        ExpectEqual(layer.GetPhysicsQuadrantRect(new Vector2I(2, -1)), new Rect2I(16, -8, 8, 8), "GetPhysicsQuadrantRect");
        layer.Free();
    }

    private void TestState()
    {
        var layer = new TileMapLayer();
        Expect(layer.IsRenderingQuadrantEnabled(new Vector2I(3, 2)), "rendering quadrant is on by default");
        Expect(layer.IsPhysicsQuadrantEnabled(new Vector2I(3, 2)), "physics quadrant is on by default");
        layer.SetRenderingQuadrantEnabled(new Vector2I(3, 2), false);
        Expect(!layer.IsRenderingQuadrantEnabled(new Vector2I(3, 2)), "rendering quadrant turned off");
        Expect(layer.IsPhysicsQuadrantEnabled(new Vector2I(3, 2)), "physics quadrant not affected");
        layer.SetPhysicsQuadrantEnabled(new Vector2I(-1, 0), false);
        Expect(!layer.IsPhysicsQuadrantEnabled(new Vector2I(-1, 0)), "physics quadrant turned off");
        layer.SetRenderingQuadrantEnabled(new Vector2I(3, 2), true);
        Expect(layer.IsRenderingQuadrantEnabled(new Vector2I(3, 2)), "rendering quadrant turned on again");
        layer.Free();
    }

    private void TestRect()
    {
        var layer = new TileMapLayer();
        layer.SetRenderingQuadrantsEnabled(new Rect2I(0, 0, 4, 4), false);
        ExpectEqual(layer.DisabledRenderingQuadrants.Count, 16, "4x4 quadrants turned off");
        layer.SetRenderingQuadrantsEnabled(new Rect2I(1, 1, 2, 2), true);
        ExpectEqual(layer.DisabledRenderingQuadrants.Count, 12, "2x2 quadrants turned on again");
        layer.SetPhysicsQuadrantsEnabled(new Rect2I(0, 0, 3, 1), false);
        ExpectEqual(layer.DisabledPhysicsQuadrants.Count, 3, "3 physics quadrants turned off");
        layer.Free();
    }

    private void TestProperties()
    {
        var layer = new TileMapLayer { DisabledRenderingQuadrants = new Godot.Collections.Array<Vector2I> { new Vector2I(2, 1), new Vector2I(-1, 5) } };
        Expect(!layer.IsRenderingQuadrantEnabled(new Vector2I(-1, 5)), "property turns the quadrant off");
        ExpectEqual(layer.DisabledRenderingQuadrants[0], new Vector2I(-1, 5), "property is sorted");
        layer.DisabledPhysicsQuadrants = new Godot.Collections.Array<Vector2I> { new Vector2I(7, 7) };
        Expect(!layer.IsPhysicsQuadrantEnabled(new Vector2I(7, 7)), "physics property turns the quadrant off");
        layer.DisabledRenderingQuadrants = new Godot.Collections.Array<Vector2I>();
        Expect(layer.IsRenderingQuadrantEnabled(new Vector2I(-1, 5)), "empty property turns everything on");
        layer.Free();
    }

    private void TestSizeChange()
    {
        var layer = new TileMapLayer();
        layer.SetRenderingQuadrantEnabled(new Vector2I(1, 1), false);
        layer.SetPhysicsQuadrantEnabled(new Vector2I(2, 2), false);
        layer.RenderingQuadrantSize = 32;
        Expect(layer.DisabledRenderingQuadrants.Count == 0, "rendering size change clears the rendering list");
        Expect(!layer.IsPhysicsQuadrantEnabled(new Vector2I(2, 2)), "rendering size change keeps the physics list");
        layer.PhysicsQuadrantSize = 32;
        Expect(layer.DisabledPhysicsQuadrants.Count == 0, "physics size change clears the physics list");
        layer.Free();
    }

    private static bool Hit(TileMapLayer layer, Vector2I cell)
    {
        var query = new PhysicsPointQueryParameters2D { Position = layer.ToGlobal(layer.MapToLocal(cell)) };
        return layer.GetWorld2D().DirectSpaceState.IntersectPoint(query, 1).Count > 0;
    }

    private async Task TestPhysics()
    {
        TileMapLayer layer = MakeLayer(MakeTileSet());
        AddChild(layer);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        var cell = new Vector2I(5, 5);
        Vector2I quadrant = layer.GetPhysicsQuadrantAt(cell);
        Expect(Hit(layer, cell), "cell collides while the quadrant is on");
        layer.SetPhysicsQuadrantEnabled(quadrant, false);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Expect(!Hit(layer, cell), "cell does not collide while the quadrant is off");
        Expect(Hit(layer, new Vector2I(0, 0)), "other quadrants still collide");
        Expect(layer.GetCellSourceId(cell) == 0, "cell is kept while the quadrant is off");
        layer.SetCell(new Vector2I(6, 6), 0, new Vector2I(0, 0));
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Expect(!Hit(layer, new Vector2I(6, 6)), "a cell painted into the quadrant takes its state");
        layer.SetPhysicsQuadrantEnabled(quadrant, true);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Expect(Hit(layer, cell), "cell collides again when the quadrant is back on");
        layer.SetRenderingQuadrantEnabled(layer.GetRenderingQuadrantAt(cell), false);
        layer.SetCell(new Vector2I(7, 7), 0, new Vector2I(0, 0));
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(!layer.IsRenderingQuadrantEnabled(layer.GetRenderingQuadrantAt(cell)), "rendering quadrant off with a repainted cell");
        layer.QueueFree();
    }

    private async Task TestYSort()
    {
        TileMapLayer layer = MakeLayer(MakeTileSet());
        layer.YSortEnabled = true;
        AddChild(layer);
        layer.SetRenderingQuadrantEnabled(new Vector2I(1, 1), false);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        layer.SetRenderingQuadrantEnabled(new Vector2I(1, 1), true);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(layer.DisabledRenderingQuadrants.Count == 0, "Y-sorted layer: last quadrant turned on again");
        layer.SetRenderingQuadrantEnabled(new Vector2I(1, 1), false);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        layer.XDrawOrderReversed = true;
        layer.RenderingQuadrantSize = 6;
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(layer.DisabledRenderingQuadrants.Count == 0, "Y-sorted layer: size change clears the list");
        ExpectEqual(layer.GetRenderingQuadrantRect(new Vector2I(1, 0)), new Rect2I(6, 0, 6, 6), "Y-sorted layer: quadrants are squares");
        layer.QueueFree();
    }
}
