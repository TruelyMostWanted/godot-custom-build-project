using System.Threading.Tasks;
using Godot;

namespace TruelyInteractive.PhysicsIntersectRays;

/// <summary>Minimal example of Physics Intersect Rays: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        // One box on the floor, five rays straight down: three hit it, two miss.
        var body = new StaticBody3D();
        body.AddChild(new CollisionShape3D { Shape = new BoxShape3D() });
        AddChild(body);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);

        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters3D.Create(Vector3.Zero, Vector3.Up);
        var from = new Vector3[] { new(0, 5, 0), new(0.4f, 5, 0), new(3, 5, 0), new(-0.4f, 5, 0), new(9, 5, 0) };
        var to = new Vector3[] { new(0, -5, 0), new(0.4f, -5, 0), new(3, -5, 0), new(-0.4f, -5, 0), new(9, -5, 0) };
        var result = new PhysicsIntersectRaysResult3D();
        int hitCount = space.IntersectRaysInto(parameters, from, to, result, new Godot.Collections.Array<Rid>());
        GD.Print("Hits: ", hitCount);

        for (int i = 0; i < from.Length; i++)
        {
            if (result.IsHit(i))
            {
                GD.Print($"Ray {i} hit at {result.GetPosition(i)}");
            }
            else
            {
                GD.Print($"Ray {i} missed");
            }
        }
        GetTree().Quit();
    }
}
