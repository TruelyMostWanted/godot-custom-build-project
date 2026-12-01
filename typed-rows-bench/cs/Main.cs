using System;
using System.Collections.Generic;
using System.Diagnostics;
using Godot;

// #588 bench (C# user classes). One process per variant/class/format/size:
//   godot --headless --path . -- v=<variant> cls=<item|wide|text> fmt=<csv|json|...> n=<rows> dir=<data dir> [runs=5]
// Variants: noop, P parse only, D columns (typed arrays in C#), A Dictionary loop, L LoadArray, B object sink (one managed
// callback per cell), C flyweight, F objects built in C# from the typed columns; correct (setter/_set/hot reload checks).
public partial class Main : Node
{
    sealed record ClassInfo(string Script, Func<GodotObject> Create, Func<DataTable, long> Fetch, Func<DataTable, int> Build, Func<string, long> LoadArray);

    static readonly Dictionary<string, ClassInfo> Classes = new()
    {
        ["item"] = new("res://Item.cs", () => new Item(), Item.FetchColumns, t => Item.FromColumns(t).Length, LoadArrayOf<Item>),
        ["wide"] = new("res://ItemWide.cs", () => new ItemWide(), ItemWide.FetchColumns, t => ItemWide.FromColumns(t).Length, LoadArrayOf<ItemWide>),
        ["text"] = new("res://ItemText.cs", () => new ItemText(), ItemText.FetchColumns, t => ItemText.FromColumns(t).Length, LoadArrayOf<ItemText>),
    };

    static long LoadArrayOf<[MustBeVariant] T>(string path) where T : GodotObject
    {
        var array = new Godot.Collections.Array<T>();
        DataTable.LoadArray(path, (Godot.Collections.Array)array);
        return array.Count;
    }

    readonly Dictionary<string, string> _args = new();

    public override async void _Ready()
    {
        foreach (string a in OS.GetCmdlineUserArgs())
        {
            int eq = a.IndexOf('=');
            _args[a.Substring(0, eq)] = a.Substring(eq + 1);
        }
        string v = _args.GetValueOrDefault("v", "noop");
        if (v == "correct")
        {
            Correct();
        }
        else
        {
            Bench(v);
        }
        GD.Print("BENCH_DONE");
        await ToSignal(GetTree().CreateTimer(0.4), SceneTreeTimer.SignalName.Timeout);
        GetTree().Quit();
    }

    static long Run(string v, string path, ClassInfo info, Script script)
    {
        switch (v)
        {
            case "noop":
                return 0;
            case "P":
                return DataRowsBench.ParseOnly(path, script);
            case "D":
            {
                var table = DataTable.LoadTable(path, DataTableSchema.CreateFromClass(script));
                long check = info.Fetch(table);
                return table.GetRowCount() + (check > 0 ? 0 : 1);
            }
            case "F":
            {
                var table = DataTable.LoadTable(path, DataTableSchema.CreateFromClass(script));
                return info.Build(table);
            }
            case "A":
            {
                var reader = new DataTableReader();
                reader.Open(path, null, DataTableSchema.CreateFromClass(script));
                var list = new List<GodotObject>();
                while (!reader.IsEof())
                {
                    var d = reader.ReadRow();
                    if (d.Count == 0)
                    {
                        break;
                    }
                    GodotObject item = info.Create();
                    foreach (var pair in d)
                    {
                        item.Set(pair.Key.AsStringName(), pair.Value);
                    }
                    list.Add(item);
                }
                return list.Count;
            }
            case "L":
            {
                return info.LoadArray(path);
            }
            case "B":
            {
                var array = DataRowsBench.LoadObjects(path, script);
                return array.Count;
            }
            case "C":
                return DataRowsBench.Iterate(path, script);
        }
        GD.PushError("unknown variant " + v);
        return -1;
    }

    void Bench(string v)
    {
        string cls = _args.GetValueOrDefault("cls", "item");
        string fmt = _args.GetValueOrDefault("fmt", "csv");
        int n = int.Parse(_args.GetValueOrDefault("n", "1000"));
        int runs = int.Parse(_args.GetValueOrDefault("runs", "5"));
        string path = $"{_args.GetValueOrDefault("dir", ".")}/{cls}_{n}.{fmt}";
        ClassInfo info = Classes[cls];
        var script = GD.Load<Script>(info.Script);
        int reps = Math.Min(1000, Math.Max(1, (int)(20000.0 / n)));
        var times = new List<double>();
        long size = 0;
        for (int run = 0; run <= runs; run++)
        {
            double total = 0;
            for (int r = 0; r < reps; r++)
            {
                long t0 = Stopwatch.GetTimestamp();
                size = Run(v, path, info, script);
                total += Stopwatch.GetElapsedTime(t0).TotalMilliseconds;
                GC.Collect();
                GC.WaitForPendingFinalizers();
            }
            if (run > 0)
            {
                times.Add(total / reps);
            }
        }
        times.Sort();
        GD.Print($"BENCH v={v} lang=cs cls={cls} fmt={fmt} n={n} reps={reps} median_ms={times[times.Count / 2]:F3} min_ms={times[0]:F3} max_ms={times[^1]:F3} result={size}");
    }

    static void Check(string name, bool ok) => GD.Print($"CHECK {name} {(ok ? "PASS" : "FAIL")}");

    void Correct()
    {
        string path = "user://typed_rows_correct.csv";
        using (var f = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            f.StoreString("Id,ItemLevel,Dyn,Name\n0,1,5,a\n1,2,6,b\n2,3,7,c\n");
        }
        var script = GD.Load<Script>("res://ItemHooks.cs");
        var objects = DataRowsBench.LoadObjects(path, script);
        var o2 = objects.Count == 3 ? objects[2].As<ItemHooks>() : null;
        Check("sink_rows", objects.Count == 3);
        Check("sink_setter_runs", o2 != null && o2.ItemLevel == 6 && o2.SetCalls == 1);
        Check("sink_set_override_runs", o2 != null && o2.DynStored == 70);
        var array = new Godot.Collections.Array<ItemHooks>();
        DataTable.LoadArray(path, (Godot.Collections.Array)array);
        Check("load_array_setter_runs", array.Count == 3 && array[1].ItemLevel == 4);
        Check("load_array_set_override_runs", array.Count == 3 && array[1].DynStored == 60);
        DirAccess.RemoveAbsolute(path);
    }
}
