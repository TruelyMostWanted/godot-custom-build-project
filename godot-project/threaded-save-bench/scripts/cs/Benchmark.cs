using System;
using Array = Godot.Collections.Array;
using System.Collections.Generic;
using System.Diagnostics;
using Godot;
using Godot.Collections;

namespace TruelyInteractive.ThreadedSaveBench;

/// <summary>
/// Benchmark for #689, same cases as scripts/gd/Benchmark.gd. Not a check; quits itself.
/// Prints: BENCH cs size case median_usec=n worst_usec=n
/// </summary>
public partial class Benchmark : Node
{
    private const int Subs = 10000;
    private const int Warmup = 2;
    private const int Runs = 9;
    private const string Path = "user://bench_cs.res";
    private const string PathZ = "user://bench_cs_z.res";
    private const string PathRaw = "user://bench_cs_raw.bin";

    public override void _Ready()
    {
        var gdScript = GD.Load<GDScript>("res://threaded-save-bench/scripts/gd/SubGd.gd");
        foreach (int mib in new[] { 1, 8, 64 })
        {
            Resource root = Build(mib, gdScript);
            Bench(mib, "duplicate_deep", () => root.DuplicateDeep().Dispose());
            Bench(mib, "save_uncompressed", () => ResourceSaver.Save(root, Path));
            Bench(mib, "save_compress", () => ResourceSaver.Save(root, PathZ, ResourceSaver.SaverFlags.Compress));
            ResourceSaver.Save(root, Path);
            byte[] bytes = FileAccess.GetFileAsBytes(Path);
            GD.Print($"INFO cs {mib}MiB saved_bytes={bytes.Length}");
            Bench(mib, "disk_store_buffer", () => Store(bytes));
            root.Dispose();
        }
        DirAccess.RemoveAbsolute(Path);
        DirAccess.RemoveAbsolute(PathZ);
        DirAccess.RemoveAbsolute(PathRaw);
        GC.Collect();
        GC.WaitForPendingFinalizers();
        GetTree().Quit();
    }

    private static void Store(byte[] bytes)
    {
        using var file = FileAccess.Open(PathRaw, FileAccess.ModeFlags.Write);
        file.StoreBuffer(bytes);
        file.Close();
    }

    private static Resource Build(int mib, GDScript gdScript)
    {
        var root = new Resource();
        root.SetMeta("data", new Crypto().GenerateRandomBytes(mib * 1024 * 1024));
        var subs = new Array();
        for (int i = 0; i < Subs; i++)
        {
            Resource sub = (i % 3) switch
            {
                0 => new Resource(),
                1 => (Resource)gdScript.New().AsGodotObject(),
                _ => new SubCs(),
            };
            sub.SetMeta("id", i);
            subs.Add(sub);
            sub.Dispose();
        }
        root.SetMeta("subs", subs);
        return root;
    }

    private static void Bench(int mib, string caseName, Action body)
    {
        var times = new List<long>();
        for (int run = 0; run < Warmup + Runs; run++)
        {
            long start = Stopwatch.GetTimestamp();
            body();
            long elapsed = (Stopwatch.GetTimestamp() - start) * 1000000 / Stopwatch.Frequency;
            if (run >= Warmup)
            {
                times.Add(elapsed);
            }
        }
        times.Sort();
        GD.Print($"BENCH cs {mib}MiB {caseName} median_usec={times[Runs / 2]} worst_usec={times[Runs - 1]}");
    }
}
