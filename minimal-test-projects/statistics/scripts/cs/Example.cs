using Godot;

namespace TruelyInteractive.StatisticsGuide;

/// <summary>Minimal example of Statistics: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string SavePath = "user://statistics_example.cfg";

    public override void _Ready()
    {
        var kills = new Statistic();
        kills.Id = "cs_example_kills";
        kills.DisplayName = "Enemies killed";
        var statistics = new Godot.Statistics();
        statistics.Entries.Add(kills);
        StatisticsServer.AddStatistics(statistics);
        StatisticsServer.StatisticChanged += OnStatisticChanged;
        StatisticsServer.AddValue("cs_example_kills");
        StatisticsServer.AddValue("cs_example_kills", 2);
        Variant value = StatisticsServer.GetValue("cs_example_kills");
        GD.Print("kills: ", value);
        StatisticsServer.SubtractValue("cs_example_kills");
        StatisticsServer.RaiseValue("cs_example_kills", 10);
        StatisticsServer.LowerValue("cs_example_kills", 5);
        StatisticState state = StatisticsServer.GetState("cs_example_kills");
        GD.Print("state: ", state.Value, " changed at ", state.ChangedTime);
        StatisticsServer.SetValue("cs_example_kills", 3);
        StatisticsServer.SavePath = SavePath;
        Error error = StatisticsServer.Save();
        GD.Print("save: ", error);
        StatisticsServer.SetValue("cs_example_kills", 0);
        error = StatisticsServer.Load();
        GD.Print("load: ", error);
        value = StatisticsServer.GetValue("cs_example_kills");
        GD.Print("kills after load: ", value);
        // Edit in the Data Table dock
        DataTable table = statistics.ToDataTable();
        table.SetCell(0, table.FindColumn("max_value"), 100.0);
        error = statistics.SetFromDataTable(table);
        GD.Print("set_from_data_table: ", error);
        StatisticsServer.UnloadStatistics("");
        StatisticsServer.StatisticChanged -= OnStatisticChanged;
        StatisticsServer.SavePath = "";
        // Loads the player file again: the kept values of the unloaded ids are dropped, so quitting saves nothing of the test.
        StatisticsServer.Load();
        DirAccess.RemoveAbsolute(SavePath);
        GetTree().Quit();
    }

    private void OnStatisticChanged(StringName id, Variant oldValue, Variant newValue, bool fromSync)
    {
        GD.Print("  stat ", id, ": ", oldValue, " -> ", newValue, " (sync: ", fromSync, ")");
    }
}
