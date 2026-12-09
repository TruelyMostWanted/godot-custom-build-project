using System;
using System.Linq;
using Godot;
using Godot.Collections;

namespace TruelyInteractive.PhysicsIntersectRays;

/// <summary>
/// Benchmark for #685, same cases as scripts/gd/Benchmark.gd. Not a check; quits itself.
/// Prints: BENCH cs.backend.row median_usec usec, and BENCH cs.backend.row.bytes median managed bytes per frame.
/// </summary>
public partial class Benchmark : Node
{
    private const int Rays = 1000;
    private const int Warmup = 60;
    private const int Frames = 600;

    private int _hits;
    private double _sum;

    public override async void _Ready()
    {
        string label = ((string)ProjectSettings.GetSetting("physics/3d/physics_engine", "DEFAULT")).Replace(" Physics", "").Replace("GodotPhysics3D", "godot").ToLowerInvariant();
        await Bench3D(label + "3d");
        if (OS.GetCmdlineUserArgs().Contains("with2d"))
        {
            await Bench2D("godot2d");
        }
        GetTree().Quit();
    }

    private void Measure(string backend, string row, Action body, (int, double)? expected = null)
    {
        var times = new long[Frames];
        var bytes = new long[Frames];
        for (int frame = 0; frame < Warmup + Frames; frame++)
        {
            _hits = 0;
            _sum = 0.0;
            long allocated = GC.GetAllocatedBytesForCurrentThread();
            ulong start = Godot.Time.GetTicksUsec();
            body();
            ulong elapsed = Godot.Time.GetTicksUsec() - start;
            long allocatedDelta = GC.GetAllocatedBytesForCurrentThread() - allocated;
            if (frame >= Warmup)
            {
                times[frame - Warmup] = (long)elapsed;
                bytes[frame - Warmup] = allocatedDelta;
            }
        }
        System.Array.Sort(times);
        System.Array.Sort(bytes);
        GD.Print($"BENCH cs.{backend}.{row} {times[Frames / 2]} usec");
        GD.Print($"BENCH cs.{backend}.{row}.bytes {bytes[Frames / 2]} bytes");
        GD.Print($"INFO cs.{backend}.{row} hits={_hits} sum={_sum:F3}");
        if (expected is { } e && (_hits != e.Item1 || Math.Abs(_sum - e.Item2) > 0.01))
        {
            GD.PushError($"{backend} {row} differs: hits {_hits} sum {_sum}, expected {e.Item1}, {e.Item2}");
        }
    }

    private async System.Threading.Tasks.Task Bench3D(string backend)
    {
        for (int col = 0; col < 10; col++)
        {
            for (int row = 0; row < 10; row++)
            {
                var body = new StaticBody3D { Position = new Vector3(col * 2.0f, 0.0f, row * 2.0f) };
                body.AddChild(new CollisionShape3D { Shape = new BoxShape3D() });
                AddChild(body);
            }
        }
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        var from = new Vector3[Rays];
        var to = new Vector3[Rays];
        for (int i = 0; i < Rays; i++)
        {
            float x = (i % 10) * 2.0f + (i % 2 == 1 ? 1.0f : 0.0f);
            float z = (i / 10 % 10) * 2.0f;
            from[i] = new Vector3(x, 10.0f, z);
            to[i] = new Vector3(x, -10.0f, z);
        }
        PhysicsDirectSpaceState3D space = GetViewport().World3D.DirectSpaceState;
        var query = new PhysicsRayQueryParameters3D();
        var single = new PhysicsIntersectRayResult3D();
        var batch = new PhysicsIntersectRaysResult3D();
        var none = new Array<Rid>();
        Measure(backend, "row1", () =>
        {
            for (int i = 0; i < Rays; i++)
            {
                query.From = from[i];
                query.To = to[i];
                Dictionary d = space.IntersectRay(query);
                if (d.Count > 0)
                {
                    Vector3 p = d["position"].AsVector3();
                    _hits++;
                    _sum += p.X + p.Y + p.Z;
                }
            }
        });
        (int, double) expected = (_hits, _sum);
        Measure(backend, "row2", () =>
        {
            for (int i = 0; i < Rays; i++)
            {
                query.From = from[i];
                query.To = to[i];
                if (space.IntersectRayInto(query, single))
                {
                    Vector3 p = single.Position;
                    _hits++;
                    _sum += p.X + p.Y + p.Z;
                }
            }
        }, expected: expected);
        Measure(backend, "row3", () =>
        {
            space.IntersectRaysInto(query, from, to, batch, none);
            byte[] h = batch.Hits;
            Vector3[] positions = batch.Positions;
            for (int i = 0; i < Rays; i++)
            {
                if (h[i] != 0)
                {
                    Vector3 p = positions[i];
                    _hits++;
                    _sum += p.X + p.Y + p.Z;
                }
            }
        }, expected: expected);
        Measure(backend, "row3call", () => _hits = space.IntersectRaysInto(query, from, to, batch, none));
        Measure(backend, "row4", () =>
        {
            space.IntersectRaysInto(query, from, to, batch, none);
            for (int i = 0; i < Rays; i++)
            {
                if (batch.IsHit(i))
                {
                    Vector3 p = batch.GetPosition(i);
                    _hits++;
                    _sum += p.X + p.Y + p.Z;
                }
            }
        }, expected: expected);
    }

    private async System.Threading.Tasks.Task Bench2D(string backend)
    {
        for (int col = 0; col < 10; col++)
        {
            for (int row = 0; row < 10; row++)
            {
                var body = new StaticBody2D { Position = new Vector2(col * 40.0f, row * 40.0f) };
                body.AddChild(new CollisionShape2D { Shape = new RectangleShape2D { Size = new Vector2(20.0f, 20.0f) } });
                AddChild(body);
            }
        }
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        var from = new Vector2[Rays];
        var to = new Vector2[Rays];
        for (int i = 0; i < Rays; i++)
        {
            float x = (i % 10) * 40.0f + (i % 2 == 1 ? 20.0f : 0.0f);
            float y = (i / 10 % 10) * 40.0f;
            from[i] = new Vector2(x, y - 100.0f);
            to[i] = new Vector2(x, y + 100.0f);
        }
        PhysicsDirectSpaceState2D space = GetViewport().World2D.DirectSpaceState;
        var query = new PhysicsRayQueryParameters2D();
        var single = new PhysicsIntersectRayResult2D();
        var batch = new PhysicsIntersectRaysResult2D();
        var none = new Array<Rid>();
        Measure(backend, "row1", () =>
        {
            for (int i = 0; i < Rays; i++)
            {
                query.From = from[i];
                query.To = to[i];
                Dictionary d = space.IntersectRay(query);
                if (d.Count > 0)
                {
                    Vector2 p = d["position"].AsVector2();
                    _hits++;
                    _sum += p.X + p.Y;
                }
            }
        });
        (int, double) expected = (_hits, _sum);
        Measure(backend, "row2", () =>
        {
            for (int i = 0; i < Rays; i++)
            {
                query.From = from[i];
                query.To = to[i];
                if (space.IntersectRayInto(query, single))
                {
                    Vector2 p = single.Position;
                    _hits++;
                    _sum += p.X + p.Y;
                }
            }
        }, expected: expected);
        Measure(backend, "row3", () =>
        {
            space.IntersectRaysInto(query, from, to, batch, none);
            byte[] h = batch.Hits;
            Vector2[] positions = batch.Positions;
            for (int i = 0; i < Rays; i++)
            {
                if (h[i] != 0)
                {
                    Vector2 p = positions[i];
                    _hits++;
                    _sum += p.X + p.Y;
                }
            }
        }, expected: expected);
        Measure(backend, "row3call", () => _hits = space.IntersectRaysInto(query, from, to, batch, none));
        Measure(backend, "row4", () =>
        {
            space.IntersectRaysInto(query, from, to, batch, none);
            for (int i = 0; i < Rays; i++)
            {
                if (batch.IsHit(i))
                {
                    Vector2 p = batch.GetPosition(i);
                    _hits++;
                    _sum += p.X + p.Y;
                }
            }
        }, expected: expected);
    }
}
