using Godot;
using Godot.Collections;

namespace TruelyInteractive.Achievements;

/// <summary>Minimal example of Achievements: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string StatisticsSavePath = "user://achievements_example_statistics_cs.cfg";
    private const string SavePath = "user://achievements_example_cs.cfg";
    private const string JsonPath = "user://achievements_example_cs.json";

    public override void _Ready()
    {
        StatisticsServer.SavePath = StatisticsSavePath;
        AchievementsServer.SavePath = SavePath;
        var kills = new Statistic();
        kills.Id = "kills";
        kills.DisplayName = "Enemies killed";
        var condition = new AchievementCondition();
        condition.Statistic = "cs_example/kills";
        condition.Compare = AchievementCondition.Comparison.GreaterEqual;
        condition.Value = 10;
        var slayer = new Achievement();
        slayer.Id = "slayer";
        slayer.DisplayName = "Slayer";
        slayer.Description = "Defeat 10 enemies.";
        slayer.Conditions = new Array<AchievementCondition> { condition };
        var statistics = new Statistics();
        statistics.Id = "cs_example";
        statistics.Entries = new Array<Statistic> { kills };
        var achievements = new Godot.Achievements();
        achievements.Id = "cs_example";
        achievements.Entries = new Array<Achievement> { slayer };
        AchievementsServer.AchievementUnlocked += OnAchievementUnlocked;
        Error error = StatisticsServer.AddStatistics(statistics);
        GD.Print("add_statistics: ", error);
        error = AchievementsServer.AddAchievements(achievements);
        GD.Print("add_achievements: ", error);
        StatisticsServer.AddValue("cs_example/kills", 4);
        double[] progress = AchievementsServer.GetConditionProgress("cs_example/slayer", 0);
        GD.Print("progress: ", progress[0], " / ", progress[1]);
        StatisticsServer.AddValue("cs_example/kills", 6);
        AchievementState state = AchievementsServer.GetState("cs_example/slayer");
        GD.Print("unlocked: ", state.Unlocked, " at ", state.UnlockTime);
        AchievementsServer.UnloadAchievements("cs_example");
        using (var file = FileAccess.Open(JsonPath, FileAccess.ModeFlags.Write))
        {
            file.StoreString(achievements.ToJson());
        }
        error = AchievementsServer.LoadAchievements(JsonPath);
        GD.Print("load_achievements: ", error);
        GD.Print("ids: ", AchievementsServer.GetAchievementIds());
        // Edit in the Data Table dock
        DataTable table = achievements.ToDataTable();
        table.SetCell(0, table.FindColumn("conditions"), "kills >= 10; distance > 5000");
        error = achievements.SetFromDataTable(table);
        GD.Print("set_from_data_table: ", error);
        AchievementsServer.UnloadAchievements("cs_example");
        StatisticsServer.UnloadStatistics("cs_example");
        AchievementsServer.AchievementUnlocked -= OnAchievementUnlocked;
        Cleanup();
        GetTree().Quit();
    }

    private void OnAchievementUnlocked(StringName id, bool fromSync)
    {
        GD.Print("unlocked: ", id, " from_sync: ", fromSync);
    }

    private static void Cleanup()
    {
        StatisticsServer.SavePath = "";
        AchievementsServer.SavePath = "";
        // Loads the player file again, so quitting saves nothing of the example.
        StatisticsServer.Load();
        AchievementsServer.Load();
        DirAccess.RemoveAbsolute(StatisticsSavePath);
        DirAccess.RemoveAbsolute(SavePath);
        DirAccess.RemoveAbsolute(JsonPath);
    }
}
