using Godot;
using Godot.Collections;

namespace TruelyInteractive.Achievements;

/// <summary>Minimal example of Achievements: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string SavePath = "user://achievements_example_cs.cfg";
    private const string JsonPath = "user://achievements_example_cs.json";

    public override void _Ready()
    {
        StatisticsServer.SavePath = SavePath;
        var kills = new Statistic();
        kills.Id = "kills";
        kills.DisplayName = "Enemies killed";
        var condition = new AchievementCondition();
        condition.Statistic = "kills";
        condition.Compare = AchievementCondition.Comparison.GreaterEqual;
        condition.Value = 10;
        var slayer = new Achievement();
        slayer.Id = "slayer";
        slayer.DisplayName = "Slayer";
        slayer.Description = "Defeat 10 enemies.";
        slayer.Conditions = new Array<AchievementCondition> { condition };
        var catalog = new AchievementCatalog();
        catalog.Id = "cs_example";
        catalog.Statistics = new Array<Statistic> { kills };
        catalog.Achievements = new Array<Achievement> { slayer };
        AchievementsServer.AchievementUnlocked += OnAchievementUnlocked;
        Error error = AchievementsServer.AddCatalog(catalog);
        GD.Print("add_catalog: ", error);
        StatisticsServer.AddValue("cs_example/kills", 4);
        double[] progress = AchievementsServer.GetConditionProgress("cs_example/slayer", 0);
        GD.Print("progress: ", progress[0], " / ", progress[1]);
        StatisticsServer.AddValue("cs_example/kills", 6);
        AchievementState state = AchievementsServer.GetState("cs_example/slayer");
        GD.Print("unlocked: ", state.Unlocked, " at ", state.UnlockTime);
        AchievementsServer.UnloadCatalog("cs_example");
        using (var file = FileAccess.Open(JsonPath, FileAccess.ModeFlags.Write))
        {
            file.StoreString(catalog.ToJson());
        }
        error = AchievementsServer.LoadCatalog(JsonPath);
        GD.Print("load_catalog: ", error);
        GD.Print("ids: ", AchievementsServer.GetAchievementIds());
        AchievementsServer.UnloadCatalog("cs_example");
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
        // Loads the player file again, so quitting saves nothing of the example.
        StatisticsServer.Load();
        AchievementsServer.Load();
        DirAccess.RemoveAbsolute(SavePath);
        DirAccess.RemoveAbsolute(JsonPath);
    }
}
