using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.PhysicsIntersectRays;

/// <summary>Full API test of Physics Intersect Rays: intersect_rays_into() in 3D and 2D and both result classes. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<Node> _bodies = new();

    protected override async Task RunTests()
    {
        await TestBatch3DMatchesSingleRays();
        await TestMisses3DEmptyAndReusedResult();
        await TestSizeMismatch3DReturnsZero();
        await TestExcludePerRayOwnBody3D();
        await TestSharedExcludeSurvivesPerRay3D();
        await TestBatch2D();
    }

    private StaticBody3D MakeBox3D(Vector3 pos)
    {
        var body = new StaticBody3D();
        var shape = new CollisionShape3D { Shape = new BoxShape3D() };
        body.AddChild(shape);
        body.Position = pos;
        AddChild(body);
        _bodies.Add(body);
        return body;
    }

    private StaticBody2D MakeBox2D(Vector2 pos)
    {
        var body = new StaticBody2D();
        var shape = new CollisionShape2D { Shape = new RectangleShape2D { Size = new Vector2(20.0f, 20.0f) } };
        body.AddChild(shape);
        body.Position = pos;
        AddChild(body);
        _bodies.Add(body);
        return body;
    }

    private async Task ClearBodies()
    {
        foreach (Node body in _bodies)
        {
            body.QueueFree();
        }
        _bodies.Clear();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private async Task Settle()
    {
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
    }

    private async Task TestBatch3DMatchesSingleRays()
    {
        for (int col = 0; col < 10; col++)
        {
            for (int row = 0; row < 10; row++)
            {
                MakeBox3D(new Vector3(col * 2.0f, 0.0f, row * 2.0f));
            }
        }
        await Settle();
        var from = new List<Vector3>();
        var to = new List<Vector3>();
        for (int i = 0; i < 1000; i++)
        {
            float x = (i % 10) * 2.0f + (i % 7 == 0 ? 1.0f : 0.0f);
            float z = ((i / 10) % 10) * 2.0f;
            from.Add(new Vector3(x, 10.0f, z));
            to.Add(new Vector3(x, -10.0f, z));
        }
        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters3D.Create(Vector3.Zero, Vector3.Up);
        var batch = new PhysicsIntersectRaysResult3D();
        int hitCount = space.IntersectRaysInto(parameters, from.ToArray(), to.ToArray(), batch, new Godot.Collections.Array<Rid>());
        int singleHits = 0;
        int mismatches = 0;
        for (int i = 0; i < 1000; i++)
        {
            var single = new PhysicsIntersectRayResult3D();
            bool hit = space.IntersectRayInto(PhysicsRayQueryParameters3D.Create(from[i], to[i]), single);
            if (hit)
            {
                singleHits++;
            }
            if (hit != batch.IsHit(i))
            {
                mismatches++;
            }
            else if (hit && (!batch.GetPosition(i).IsEqualApprox(single.Position) || !batch.GetNormal(i).IsEqualApprox(single.Normal)))
            {
                mismatches++;
            }
            else if (hit && (batch.GetColliderRid(i) != single.ColliderRid || batch.GetColliderId(i) != single.ColliderId))
            {
                mismatches++;
            }
            else if (hit && (batch.GetColliderShape(i) != single.ColliderShape || batch.GetColliderFaceIndex(i) != single.ColliderFaceIndex))
            {
                mismatches++;
            }
        }
        ExpectEqual(mismatches, 0, "1,000 batch rays equal 1,000 IntersectRayInto calls");
        ExpectEqual(singleHits, 857, "single calls: 857 of 1,000 rays hit");
        ExpectEqual(hitCount, 857, "IntersectRaysInto returns the hit count");
        ExpectEqual(batch.HitCount, 857, "result HitCount");
        ExpectEqual(batch.Hits.Length, 1000, "result Hits has one entry per ray");
        ExpectEqual(batch.Positions.Length, 1000, "result Positions has one entry per ray");
        ExpectEqual(batch.Normals.Length, 1000, "result Normals has one entry per ray");
        ExpectEqual(batch.ColliderIds.Length, 1000, "result ColliderIds has one entry per ray");
        ExpectEqual(batch.ColliderShapes.Length, 1000, "result ColliderShapes has one entry per ray");
        ExpectEqual(batch.ColliderFaceIndices.Length, 1000, "result ColliderFaceIndices has one entry per ray");
        ExpectEqual(batch.GetHits().Length, 1000, "GetHits()");
        ExpectEqual(batch.GetPositions().Length, 1000, "GetPositions()");
        ExpectEqual(batch.GetNormals().Length, 1000, "GetNormals()");
        ExpectEqual(batch.GetColliderIds().Length, 1000, "GetColliderIds()");
        ExpectEqual(batch.GetColliderShapes().Length, 1000, "GetColliderShapes()");
        ExpectEqual(batch.GetColliderFaceIndices().Length, 1000, "GetColliderFaceIndices()");
        ExpectEqual(batch.GetHitCount(), 857, "GetHitCount()");
        ExpectEqual(batch.IsHit(0), false, "IsHit(0): ray 0 misses (x offset 1.0)");
        ExpectEqual(batch.IsHit(2), true, "IsHit(2): ray 2 hits");
        ExpectEqual(batch.GetColliderRid(2) != new Rid(), true, "GetColliderRid(2) is a body RID");
        ExpectEqual(batch.GetColliderId(2) != 0, true, "GetColliderId(2) is set");
        ExpectEqual(batch.GetColliderShape(2), 0, "GetColliderShape(2) is 0");
        ExpectEqual(batch.GetPosition(2).IsEqualApprox(new Vector3(4.0f, 0.5f, 0.0f)), true, "GetPosition(2) is the box top");
        ExpectEqual(batch.GetNormal(2).IsEqualApprox(Vector3.Up), true, "GetNormal(2) is Up");
        await ClearBodies();
    }

    private async Task TestMisses3DEmptyAndReusedResult()
    {
        for (int col = 0; col < 3; col++)
        {
            MakeBox3D(new Vector3(col * 2.0f, 0.0f, 0.0f));
        }
        await Settle();
        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters3D.Create(Vector3.Zero, Vector3.Up);
        var batch = new PhysicsIntersectRaysResult3D();
        var empty = new Vector3[] { };
        int none = space.IntersectRaysInto(parameters, empty, empty, batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(none, 0, "N = 0 returns 0");
        ExpectEqual(batch.Hits.Length + batch.Positions.Length + batch.Normals.Length, 0, "N = 0 empties the arrays");
        ExpectEqual(batch.HitCount, 0, "N = 0 HitCount is 0");
        var fromTen = new List<Vector3>();
        var toTen = new List<Vector3>();
        for (int i = 0; i < 10; i++)
        {
            fromTen.Add(new Vector3(i * 0.5f, 10.0f, 0.0f));
            toTen.Add(new Vector3(i * 0.5f, -10.0f, 0.0f));
        }
        space.IntersectRaysInto(parameters, fromTen.ToArray(), toTen.ToArray(), batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(batch.Hits.Length, 10, "reused result: 10 rays");
        var fromThree = new Vector3[] { new Vector3(0.0f, 10.0f, 0.0f), new Vector3(2.0f, 10.0f, 0.0f), new Vector3(50.0f, 10.0f, 0.0f) };
        var toThree = new Vector3[] { new Vector3(0.0f, -10.0f, 0.0f), new Vector3(2.0f, -10.0f, 0.0f), new Vector3(50.0f, -10.0f, 0.0f) };
        int countThree = space.IntersectRaysInto(parameters, fromThree, toThree, batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(countThree, 2, "reused result: 3 rays, 2 hits");
        ExpectEqual(batch.Hits.Length, 3, "reused result shrinks to 3 entries");
        ExpectEqual(batch.Positions.Length, 3, "reused result Positions shrink to 3");
        ExpectEqual(batch.HitCount, 2, "reused result HitCount is 2");
        ExpectEqual(batch.IsHit(2), false, "ray 2 misses far away");
        await ClearBodies();
    }

    private async Task TestSizeMismatch3DReturnsZero()
    {
        MakeBox3D(Vector3.Zero);
        await Settle();
        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters3D.Create(Vector3.Zero, Vector3.Up);
        var batch = new PhysicsIntersectRaysResult3D();
        var from = new Vector3[] { new Vector3(0.0f, 5.0f, 0.0f), new Vector3(0.0f, 5.0f, 0.0f) };
        var toOne = new Vector3[] { new Vector3(0.0f, -5.0f, 0.0f) };
        int mismatch = space.IntersectRaysInto(parameters, from, toOne, batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(mismatch, 0, "from and to of different size return 0");
        ExpectEqual(batch.Hits.Length + batch.Positions.Length + batch.Normals.Length + batch.ColliderIds.Length, 0, "size mismatch empties the arrays");
        ExpectEqual(batch.HitCount, 0, "size mismatch HitCount is 0");
        var perRay = new Godot.Collections.Array<Rid> { new Rid() };
        var toTwo = new Vector3[] { new Vector3(0.0f, -5.0f, 0.0f), new Vector3(0.0f, -5.0f, 0.0f) };
        int perRayMismatch = space.IntersectRaysInto(parameters, from, toTwo, batch, perRay);
        ExpectEqual(perRayMismatch, 0, "exclude_per_ray of another size returns 0");
        ExpectEqual(batch.Hits.Length, 0, "exclude_per_ray mismatch empties the arrays");
        await ClearBodies();
    }

    private async Task TestExcludePerRayOwnBody3D()
    {
        var own = new Godot.Collections.Array<Rid>();
        for (int i = 0; i < 100; i++)
        {
            StaticBody3D body = MakeBox3D(new Vector3(i * 2.0f, 0.0f, 0.0f));
            own.Add(body.GetRid());
        }
        await Settle();
        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters3D.Create(Vector3.Zero, Vector3.Zero);
        parameters.HitFromInside = true;
        var from = new List<Vector3>();
        var to = new List<Vector3>();
        for (int i = 0; i < 100; i++)
        {
            from.Add(new Vector3(i * 2.0f, 0.0f, 0.0f));
            to.Add(new Vector3(i * 2.0f, 0.0f, -5.0f));
        }
        var batch = new PhysicsIntersectRaysResult3D();
        space.IntersectRaysInto(parameters, from.ToArray(), to.ToArray(), batch, new Godot.Collections.Array<Rid>());
        int ownHitsWithout = 0;
        for (int i = 0; i < 100; i++)
        {
            if (batch.IsHit(i) && batch.GetColliderRid(i) == own[i])
            {
                ownHitsWithout++;
            }
        }
        ExpectEqual(ownHitsWithout, 100, "without exclude_per_ray every ray reports its own body");
        space.IntersectRaysInto(parameters, from.ToArray(), to.ToArray(), batch, own);
        int ownHitsWith = 0;
        for (int i = 0; i < 100; i++)
        {
            if (batch.IsHit(i) && batch.GetColliderRid(i) == own[i])
            {
                ownHitsWith++;
            }
        }
        ExpectEqual(ownHitsWith, 0, "with exclude_per_ray no ray reports its own body");
        await ClearBodies();
    }

    private async Task TestSharedExcludeSurvivesPerRay3D()
    {
        StaticBody3D top = MakeBox3D(Vector3.Zero);
        StaticBody3D below = MakeBox3D(new Vector3(0.0f, -3.0f, 0.0f));
        await Settle();
        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters3D.Create(Vector3.Zero, Vector3.Zero);
        var shared = new Godot.Collections.Array<Rid> { top.GetRid() };
        parameters.Exclude = shared;
        var from = new Vector3[] { new Vector3(0.0f, 5.0f, 0.0f), new Vector3(0.0f, 5.0f, 0.0f) };
        var to = new Vector3[] { new Vector3(0.0f, -10.0f, 0.0f), new Vector3(0.0f, -10.0f, 0.0f) };
        var perRay = new Godot.Collections.Array<Rid> { top.GetRid(), new Rid() };
        var batch = new PhysicsIntersectRaysResult3D();
        space.IntersectRaysInto(parameters, from, to, batch, perRay);
        ExpectEqual(batch.GetColliderRid(0), below.GetRid(), "ray 0 skips the shared and per-ray body and hits the one below");
        ExpectEqual(batch.GetColliderRid(1), below.GetRid(), "ray 1 still skips the shared body (not erased by ray 0)");
        ExpectEqual(parameters.Exclude.Count, 1, "the shared exclude set keeps its size");
        ExpectEqual(parameters.Exclude[0] == top.GetRid(), true, "the shared exclude set still holds the body");
        await ClearBodies();
    }

    private async Task TestBatch2D()
    {
        for (int i = 0; i < 10; i++)
        {
            MakeBox2D(new Vector2(i * 40.0f, 0.0f));
        }
        await Settle();
        PhysicsDirectSpaceState2D space = GetViewport().World2D.DirectSpaceState;
        var parameters = PhysicsRayQueryParameters2D.Create(Vector2.Zero, Vector2.Zero);
        var from = new List<Vector2>();
        var to = new List<Vector2>();
        for (int i = 0; i < 10; i++)
        {
            from.Add(new Vector2(i * 40.0f, -100.0f));
            to.Add(new Vector2(i * 40.0f, 100.0f));
            from.Add(new Vector2(i * 40.0f + 20.0f, -100.0f));
            to.Add(new Vector2(i * 40.0f + 20.0f, 100.0f));
        }
        var batch = new PhysicsIntersectRaysResult2D();
        int hitCount = space.IntersectRaysInto(parameters, from.ToArray(), to.ToArray(), batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(hitCount, 10, "2D: 10 of 20 rays hit");
        ExpectEqual(batch.GetHitCount(), 10, "2D: GetHitCount()");
        int mismatches = 0;
        for (int i = 0; i < 20; i++)
        {
            var single = new PhysicsIntersectRayResult2D();
            bool hit = space.IntersectRayInto(PhysicsRayQueryParameters2D.Create(from[i], to[i]), single);
            if (hit != batch.IsHit(i))
            {
                mismatches++;
            }
            else if (hit && (!batch.GetPosition(i).IsEqualApprox(single.Position) || !batch.GetNormal(i).IsEqualApprox(single.Normal)))
            {
                mismatches++;
            }
            else if (hit && (batch.GetColliderRid(i) != single.ColliderRid || batch.GetColliderId(i) != single.ColliderId || batch.GetColliderShape(i) != single.ColliderShape))
            {
                mismatches++;
            }
        }
        ExpectEqual(mismatches, 0, "2D: 20 batch rays equal 20 IntersectRayInto calls");
        ExpectEqual(batch.Hits.Length, 20, "2D: Hits has one entry per ray");
        ExpectEqual(batch.Positions.Length, 20, "2D: Positions has one entry per ray");
        ExpectEqual(batch.Normals.Length, 20, "2D: Normals has one entry per ray");
        ExpectEqual(batch.ColliderIds.Length, 20, "2D: ColliderIds has one entry per ray");
        ExpectEqual(batch.ColliderShapes.Length, 20, "2D: ColliderShapes has one entry per ray");
        ExpectEqual(batch.GetHits().Length, 20, "2D: GetHits()");
        ExpectEqual(batch.GetPositions().Length, 20, "2D: GetPositions()");
        ExpectEqual(batch.GetNormals().Length, 20, "2D: GetNormals()");
        ExpectEqual(batch.GetColliderIds().Length, 20, "2D: GetColliderIds()");
        ExpectEqual(batch.GetColliderShapes().Length, 20, "2D: GetColliderShapes()");
        ExpectEqual(batch.IsHit(1), false, "2D: ray 1 misses beside the box");
        ExpectEqual(batch.IsHit(0), true, "2D: ray 0 hits");
        ExpectEqual(batch.GetPosition(0).IsEqualApprox(new Vector2(0.0f, -10.0f)), true, "2D: GetPosition(0) is the box top edge");
        int emptyCount = space.IntersectRaysInto(parameters, new Vector2[] { }, new Vector2[] { }, batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(emptyCount, 0, "2D: N = 0 returns 0");
        ExpectEqual(batch.GetHits().Length, 0, "2D: N = 0 empties the arrays");
        int mismatch = space.IntersectRaysInto(parameters, from.ToArray(), new Vector2[] { Vector2.Zero }, batch, new Godot.Collections.Array<Rid>());
        ExpectEqual(mismatch, 0, "2D: size mismatch returns 0");
        ExpectEqual(batch.GetHits().Length, 0, "2D: size mismatch empties the arrays");
        await ClearBodies();
    }
}
