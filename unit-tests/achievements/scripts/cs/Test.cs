using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.Achievements;

/// <summary>
/// Full API test of Achievements (AchievementCondition, Achievement, Achievements, Statistics, AchievementState,
/// AchievementsServer, AchievementItem, AchievementProgressBar, AchievementView, AchievementPopup).
/// Same tests as scripts/gd/Test.gd. Engine errors printed on purpose, once each: unknown achievement, duplicate achievements id.
/// </summary>
public partial class Test : FeatureTest
{
    private const string StatisticsSavePath = "user://achievements_test_statistics_cs.cfg";
    private const string SavePath = "user://achievements_test_cs.cfg";
    private const string JsonAchievementsPath = "user://achievements_test_roundtrip_cs.json";
    private const string TresPath = "user://achievements_test_cs.tres";
    private const string JsonPath = "user://achievements_test_cs.json";

    private readonly List<string> _unlocks = new();
    private readonly List<string> _resetIds = new();
    private readonly List<string> _loadedIds = new();
    private readonly List<string> _unloadedIds = new();
    private int _progressCount;
    private int _savedCount;
    private int _loadedCount;

    protected override async Task RunTests()
    {
        StatisticsServer.SavePath = StatisticsSavePath;
        AchievementsServer.SavePath = SavePath;
        ConnectSignals();
        TestCondition();
        TestAchievementProperties();
        TestAchievementsResource();
        TestAddAndQueries();
        TestUnlockAndProgress();
        TestSyncAndReset();
        TestState();
        TestErrors();
        TestSaveLoad();
        TestLoadFiles();
        TestProgressBar();
        TestItem();
        TestView();
        TestPopup();
        await TestPopupFit();
        TestDataTable();
        TestProjectSettings();
        TestSavePathsAndSignals();
        Cleanup();
    }

    private void ConnectSignals()
    {
        AchievementsServer.AchievementUnlocked += OnAchievementUnlocked;
        AchievementsServer.AchievementProgressChanged += OnProgressChanged;
        AchievementsServer.AchievementReset += OnReset;
        AchievementsServer.AchievementsLoaded += OnAchievementsLoaded;
        AchievementsServer.AchievementsUnloaded += OnAchievementsUnloaded;
        AchievementsServer.Saved += OnSaved;
        AchievementsServer.Loaded += OnLoaded;
    }

    private void OnAchievementUnlocked(StringName id, bool fromSync)
    {
        _unlocks.Add($"{id} {fromSync}");
    }

    private void OnProgressChanged(StringName id)
    {
        _progressCount++;
    }

    private void OnReset(StringName id)
    {
        _resetIds.Add(id);
    }

    private void OnAchievementsLoaded(StringName id)
    {
        _loadedIds.Add(id);
    }

    private void OnAchievementsUnloaded(StringName id)
    {
        _unloadedIds.Add(id);
    }

    private void OnSaved()
    {
        _savedCount++;
    }

    private void OnLoaded()
    {
        _loadedCount++;
    }

    private static AchievementCondition MakeCondition(string statistic, AchievementCondition.Comparison compare, double value)
    {
        var condition = new AchievementCondition();
        condition.Statistic = statistic;
        condition.Compare = compare;
        condition.Value = value;
        return condition;
    }

    /// <summary>Statistics "&lt;id&gt;": statistic "kills" (full id "&lt;id&gt;/kills").</summary>
    private static Statistics MakeStatistics(string id)
    {
        var kills = new Statistic();
        kills.Id = "kills";
        var statistics = new Statistics();
        statistics.Id = id;
        statistics.Entries = new Array<Statistic> { kills };
        return statistics;
    }

    /// <summary>Achievements "&lt;id&gt;": "first" (kills >= 1) and "hundred" (kills >= 100, hidden, category Combat), both on "&lt;id&gt;/kills".</summary>
    private static Godot.Achievements MakeAchievements(string id)
    {
        var first = new Achievement();
        first.Id = "first";
        first.DisplayName = "First";
        first.Conditions = new Array<AchievementCondition> { MakeCondition(id + "/kills", AchievementCondition.Comparison.GreaterEqual, 1) };
        var hundred = new Achievement();
        hundred.Id = "hundred";
        hundred.DisplayName = "Hundred";
        hundred.Hidden = true;
        hundred.Category = "Combat";
        hundred.Order = 7;
        hundred.MatchMode = Achievement.Match.Any;
        hundred.Conditions = new Array<AchievementCondition> { MakeCondition(id + "/kills", AchievementCondition.Comparison.GreaterEqual, 100) };
        var achievements = new Godot.Achievements();
        achievements.Id = id;
        achievements.Entries = new Array<Achievement> { first, hundred };
        return achievements;
    }

    private void TestCondition()
    {
        var condition = new AchievementCondition();
        ExpectEqual((int)condition.Compare, (int)AchievementCondition.Comparison.GreaterEqual, "compare defaults to GREATER_EQUAL");
        ExpectEqual(condition.Value, 0.0, "value defaults to 0");
        condition.Statistic = "kills";
        ExpectEqual((string)condition.Statistic, "kills", "statistic round trip");
        condition.Value = 5;
        Expect(condition.IsMet(5), "GREATER_EQUAL 5 is met by 5");
        Expect(!condition.IsMet(4), "GREATER_EQUAL 5 is not met by 4");
        condition.Compare = AchievementCondition.Comparison.Equal;
        Expect(condition.IsMet(5), "EQUAL is met");
        condition.Compare = AchievementCondition.Comparison.NotEqual;
        Expect(condition.IsMet(4), "NOT_EQUAL is met");
        condition.Compare = AchievementCondition.Comparison.LessThan;
        Expect(condition.IsMet(4), "LESS_THAN is met");
        condition.Compare = AchievementCondition.Comparison.LessEqual;
        Expect(condition.IsMet(5), "LESS_EQUAL is met");
        condition.Compare = AchievementCondition.Comparison.GreaterThan;
        Expect(!condition.IsMet(5), "GREATER_THAN is not met by the same value");
    }

    private void TestAchievementProperties()
    {
        var achievement = new Achievement();
        ExpectEqual(achievement.HiddenText, "???", "hidden_text defaults to ???");
        ExpectEqual((int)achievement.MatchMode, (int)Achievement.Match.All, "match_mode defaults to ALL");
        Expect(!achievement.Hidden, "hidden defaults to false");
        achievement.Id = "props";
        ExpectEqual((string)achievement.Id, "props", "id round trip");
        achievement.DisplayName = "Props";
        ExpectEqual(achievement.DisplayName, "Props", "display_name round trip");
        achievement.Description = "Text";
        ExpectEqual(achievement.Description, "Text", "description round trip");
        achievement.Category = "Misc";
        ExpectEqual(achievement.Category, "Misc", "category round trip");
        achievement.Order = 3;
        ExpectEqual(achievement.Order, 3, "order round trip");
        achievement.MatchMode = Achievement.Match.Any;
        ExpectEqual((int)achievement.MatchMode, (int)Achievement.Match.Any, "match_mode round trip");
        var icon = new PlaceholderTexture2D();
        achievement.Icon = icon;
        Expect(achievement.Icon == icon, "icon round trip");
        achievement.IconLocked = icon;
        Expect(achievement.IconLocked == icon, "icon_locked round trip");
    }

    private void TestAchievementsResource()
    {
        Godot.Achievements achievements = MakeAchievements("cs");
        ExpectEqual(achievements.Priority, 0, "priority defaults to 0");
        achievements.Priority = 2;
        ExpectEqual((string)achievements.GetPrefixedId("first"), "cs/first", "get_prefixed_id adds the resource id");
        var copy = new Godot.Achievements();
        ExpectEqual(copy.ParseJson(achievements.ToJson()), Error.Ok, "parse_json reads to_json");
        ExpectEqual((string)copy.Id, "cs", "json keeps the id");
        ExpectEqual(copy.Priority, 2, "json keeps the priority");
        ExpectEqual(copy.Entries.Count, 2, "json keeps the entries");
        Achievement hundred = copy.Entries[1];
        ExpectEqual((string)hundred.Id, "hundred", "json keeps the entry id");
        Expect(hundred.Hidden, "json keeps hidden");
        ExpectEqual(hundred.Category, "Combat", "json keeps category");
        ExpectEqual(hundred.Order, 7, "json keeps order");
        ExpectEqual((int)hundred.MatchMode, (int)Achievement.Match.Any, "json keeps match_mode");
        ExpectEqual(hundred.Conditions.Count, 1, "json keeps the conditions");
        AchievementCondition condition = hundred.Conditions[0];
        ExpectEqual((string)condition.Statistic, "cs/kills", "json keeps the condition statistic");
        ExpectEqual(condition.Value, 100.0, "json keeps the condition value");
    }

    private void TestAddAndQueries()
    {
        ExpectEqual(StatisticsServer.AddStatistics(MakeStatistics("cs")), Error.Ok, "add_statistics returns OK");
        Expect(StatisticsServer.HasStatistic("cs/kills"), "the statistic is registered with the prefix");
        ExpectEqual(AchievementsServer.AddAchievements(MakeAchievements("cs")), Error.Ok, "add_achievements returns OK");
        Expect(_loadedIds.Contains("cs"), "achievements_loaded is emitted");
        Expect(AchievementsServer.HasAchievements("cs"), "has_achievements is true");
        Expect(AchievementsServer.GetAchievements("cs") != null, "get_achievements returns the resource");
        Expect(AchievementsServer.GetLoadedIds().Contains(new StringName("cs")), "get_loaded_ids lists it");
        Expect(AchievementsServer.HasAchievement("cs/first"), "achievement ids get the resource prefix");
        ExpectEqual(AchievementsServer.GetAchievement("cs/first").DisplayName, "First", "get_achievement returns the definition");
        Expect(AchievementsServer.GetAchievementIds().Contains(new StringName("cs/hundred")), "get_achievement_ids lists it");
    }

    private void TestUnlockAndProgress()
    {
        Expect(!AchievementsServer.IsUnlocked("cs/first"), "locked at the start");
        StatisticsServer.AddValue("cs/kills", 1);
        Expect(AchievementsServer.IsUnlocked("cs/first"), "a statistic change unlocks");
        Expect(_unlocks.Contains("cs/first False"), "achievement_unlocked is emitted with from_sync false");
        Expect(AchievementsServer.GetUnlockTime("cs/first") > 0, "get_unlock_time is a Unix time");
        Expect(_progressCount > 0, "achievement_progress_changed is emitted for the locked one");
        StatisticsServer.AddValue("cs/kills", 49);
        double[] progress = AchievementsServer.GetConditionProgress("cs/hundred", 0);
        ExpectEqual(progress[0], 50.0, "condition progress current");
        ExpectEqual(progress[1], 100.0, "condition progress goal");
        ExpectEqual(AchievementsServer.GetProgress("cs/hundred"), 0.0, "no condition met yet");
        ExpectEqual(AchievementsServer.GetProgress("cs/first"), 1.0, "unlocked is 1");
        int count = _unlocks.Count;
        ExpectEqual(AchievementsServer.Unlock("cs/first"), Error.Ok, "unlock of an unlocked one is OK");
        ExpectEqual(_unlocks.Count, count, "no second signal");
    }

    private void TestSyncAndReset()
    {
        ExpectEqual(AchievementsServer.SyncUnlock("cs/hundred", 1700000000), Error.Ok, "sync_unlock returns OK");
        Expect(_unlocks.Contains("cs/hundred True"), "sync_unlock signals from_sync true");
        ExpectEqual(AchievementsServer.GetUnlockTime("cs/hundred"), 1700000000L, "sync_unlock keeps the store time");
        ExpectEqual(AchievementsServer.Reset("cs/hundred"), Error.Ok, "reset returns OK");
        Expect(_resetIds.Contains("cs/hundred"), "achievement_reset is emitted");
        Expect(!AchievementsServer.IsUnlocked("cs/hundred"), "reset locks again");
    }

    private void TestState()
    {
        AchievementState state = AchievementsServer.GetState("cs/hundred");
        ExpectEqual((string)state.Id, "cs/hundred", "state id");
        Expect(!state.Unlocked, "state unlocked");
        ExpectEqual(state.UnlockTime, 0L, "state unlock_time of a locked one");
        ExpectEqual(state.Progress, 0.0, "state progress");
        Expect(!state.FromSync, "state from_sync");
        ExpectEqual(state.GetConditionCount(), 1, "state condition count");
        ExpectEqual(state.GetConditionProgress(0)[0], 50.0, "state condition progress");
        Array<AchievementState> states = AchievementsServer.GetStates();
        ExpectEqual(states.Count, AchievementsServer.GetAchievementIds().Count, "get_states returns one per achievement");
    }

    private void TestErrors()
    {
        ExpectEqual(AchievementsServer.Unlock("cs/missing"), Error.DoesNotExist, "unlock of an unknown id fails");
        ExpectEqual(AchievementsServer.AddAchievements(MakeAchievements("cs")), Error.AlreadyExists, "a second achievements resource with the same id fails");
        Expect(!AchievementsServer.IsUnlocked("cs/missing"), "is_unlocked of an unknown id is false");
    }

    private void TestSaveLoad()
    {
        int savedBefore = _savedCount;
        int loadedBefore = _loadedCount;
        ExpectEqual(AchievementsServer.Save(), Error.Ok, "save returns OK");
        ExpectEqual(_savedCount, savedBefore + 1, "saved is emitted");
        Expect(!AchievementsServer.IsDirty(), "not dirty after save");
        var file = new ConfigFile();
        ExpectEqual(file.Load(SavePath), Error.Ok, "the achievements file exists");
        Expect(file.HasSectionKey("achievements", "cs/first"), "the unlock is saved");
        Expect(!file.HasSection("statistics"), "the achievements file has no statistics section");
        ExpectEqual(StatisticsServer.Save(), Error.Ok, "the statistics save returns OK");
        Expect(FileAccess.FileExists(StatisticsSavePath), "the statistics go to their own file");
        AchievementsServer.Reset("cs/first");
        ExpectEqual(AchievementsServer.Load(), Error.Ok, "load returns OK");
        ExpectEqual(_loadedCount, loadedBefore + 1, "loaded is emitted");
        Expect(AchievementsServer.IsUnlocked("cs/first"), "load restores the unlock");
    }

    private void TestLoadFiles()
    {
        ExpectEqual(ResourceSaver.Save(MakeAchievements("cs_tres"), TresPath), Error.Ok, "the resource saves as .tres");
        ExpectEqual(AchievementsServer.LoadAchievements(TresPath), Error.Ok, "load_achievements reads a .tres");
        Expect(AchievementsServer.HasAchievement("cs_tres/first"), "the .tres achievements are loaded");
        using (var file = FileAccess.Open(JsonPath, FileAccess.ModeFlags.Write))
        {
            file.StoreString(MakeAchievements("cs_json").ToJson());
        }
        ExpectEqual(AchievementsServer.LoadAchievements(JsonPath), Error.Ok, "load_achievements reads achievements.json");
        Expect(AchievementsServer.HasAchievement("cs_json/hundred"), "the JSON achievements are loaded");
        ExpectEqual(AchievementsServer.UnloadAchievements("cs_json"), Error.Ok, "unload_achievements returns OK");
        Expect(_unloadedIds.Contains("cs_json"), "achievements_unloaded is emitted");
        Expect(!AchievementsServer.HasAchievements("cs_json"), "has_achievements is false after unload");
        AchievementsServer.UnloadAchievements("cs_tres");
    }

    private void TestProgressBar()
    {
        var bar = new AchievementProgressBar();
        bar.Achievement = "cs/hundred";
        ExpectEqual(bar.ConditionIndex, -1, "condition_index defaults to -1");
        bar.ConditionIndex = 0;
        AddChild(bar);
        ExpectEqual(bar.MaxValue, 100.0, "the bar max is the goal");
        ExpectEqual(bar.Value, 50.0, "the bar value is the statistic");
        StatisticsServer.AddValue("cs/kills", 10);
        ExpectEqual(bar.Value, 60.0, "the bar follows the statistic");
        bar.ConditionIndex = -1;
        ExpectEqual(bar.MaxValue, 1.0, "overall: max is the condition count");
        RemoveChild(bar);
        bar.Free();
    }

    private void TestItem()
    {
        var item = new AchievementItem();
        item.Achievement = "cs/hundred";
        ExpectEqual((string)item.Achievement, "cs/hundred", "achievement round trip");
        AddChild(item);
        Expect(item.GetThemeConstant("icon_size") > 0, "the theme has icon_size");
        RemoveChild(item);
        item.Free();
    }

    private void TestView()
    {
        var view = new AchievementView();
        ExpectEqual((int)view.Filter, (int)AchievementView.FilterMode.All, "filter defaults to ALL");
        view.Filter = AchievementView.FilterMode.Locked;
        ExpectEqual((int)view.Filter, (int)AchievementView.FilterMode.Locked, "filter round trip");
        AddChild(view);
        RemoveChild(view);
        view.Free();
    }

    private void TestPopup()
    {
        var popup = new AchievementPopup();
        ExpectEqual((int)popup.Corner, (int)Corner.BottomRight, "corner defaults to bottom right");
        ExpectEqual(popup.Duration, 4.0, "duration defaults to 4");
        Expect(!popup.ShowSynced, "show_synced defaults to false");
        popup.Corner = Corner.TopLeft;
        ExpectEqual((int)popup.Corner, (int)Corner.TopLeft, "corner round trip");
        AddChild(popup);
        Expect(!popup.Visible, "hidden while idle");
        popup.ShowAchievement("cs/first");
        Expect(popup.Visible, "show_achievement shows it");
        ExpectEqual((string)popup.GetCurrentAchievement(), "cs/first", "get_current_achievement");
        popup.ShowAchievement("cs/hundred");
        ExpectEqual(popup.GetQueuedCount(), 1, "the second one waits");
        RemoveChild(popup);
        popup.Free();
    }

    private async Task TestPopupFit()
    {
        AchievementsServer.GetAchievement("cs/first").Description = "A very long description that wraps over many lines when the popup is still at width zero on its first layout pass, so the minimum height is huge at first.";
        var parent = new Control();
        parent.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        AddChild(parent);
        var popup = new AchievementPopup();
        parent.AddChild(popup);
        popup.ShowAchievement("cs/first");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(popup.Visible, "the popup is visible for the fit check");
        Expect(Mathf.Abs(popup.Size.Y - popup.GetCombinedMinimumSize().Y) <= 1.0f, "the popup height follows its minimum size on the first show");
        RemoveChild(parent);
        parent.Free();
    }

    private void TestDataTable()
    {
        var achievements = new Godot.Achievements();
        var first = new Achievement { Id = "slayer", MatchMode = Achievement.Match.Any };
        var one = new AchievementCondition { Statistic = "games_played", Value = 1 };
        var two = new AchievementCondition { Statistic = "meatpack/kills", Compare = AchievementCondition.Comparison.GreaterThan, Value = 10 };
        first.Conditions = new Array<AchievementCondition> { one, two };
        achievements.Entries = new Array<Achievement> { first };
        DataTable table = achievements.ToDataTable();
        int conditions = table.FindColumn("conditions");
        ExpectEqual((string)table.GetCell(0, conditions), "games_played >= 1; meatpack/kills > 10", "conditions are one text");
        ExpectEqual((string)table.GetCell(0, table.FindColumn("match_mode")), "any", "match_mode is shown by name");
        ExpectEqual(achievements.SetFromDataTable(table), Error.Ok, "set_from_data_table accepts its own table");
        Expect(achievements.Entries[0] == first, "a row with an existing id updates that achievement");
        ExpectEqual(first.Conditions.Count, 2, "the conditions are parsed back");
        table.SetCell(0, conditions, "kills != 3; distance <= 2.5");
        ExpectEqual(achievements.SetFromDataTable(table), Error.Ok, "an edited condition text is accepted");
        ExpectEqual(first.Conditions[0].Compare, AchievementCondition.Comparison.NotEqual, "!= is NOT_EQUAL");
        ExpectEqual(first.Conditions[1].Value, 2.5, "the value is read back");
        table.SetCell(0, conditions, "kills >>> 3");
        table.SetCell(0, table.FindColumn("display_name"), "Slayer");
        ExpectEqual(achievements.SetFromDataTable(table), Error.ParseError, "a bad condition text is reported");
        ExpectEqual(first.DisplayName, "Slayer", "the other cells are applied");
        ExpectEqual(first.Conditions.Count, 2, "the old conditions stay");
        ExpectEqual((string)first.Conditions[0].Statistic, "kills", "the old condition is unchanged");
        table.SetCell(0, conditions, "kills > 3");
        int count = achievements.Entries.Count;
        table.AddRow();
        table.AddRow();
        ExpectEqual(achievements.SetFromDataTable(table), Error.Ok, "empty new rows are accepted");
        ExpectEqual(achievements.Entries.Count, count, "empty new rows are skipped");
        table.AddRow(new Godot.Collections.Dictionary { { "id", "fresh" }, { "conditions", "kills >>> 1" } });
        ExpectEqual(achievements.SetFromDataTable(table), Error.ParseError, "a new achievement with a bad condition is reported");
        ExpectEqual(achievements.Entries.Count, count, "a new achievement with a bad condition is not added");
        table.SetCell(table.GetRowCount() - 1, conditions, "");
        ExpectEqual(achievements.SetFromDataTable(table), Error.Ok, "a row with only an id is accepted");
        Achievement fresh = achievements.Entries[count];
        ExpectEqual(fresh.DisplayName, "", "an empty cell is an empty text");
        ExpectEqual(fresh.Category, "", "an empty category is an empty text");
    }

    private void TestProjectSettings()
    {
        Expect(!(bool)ProjectSettings.GetSetting("analytics/achievements/enabled"), "enabled defaults to false");
        ExpectEqual((string)ProjectSettings.GetSetting("analytics/achievements/definitions"), "", "definitions defaults to empty");
        ExpectEqual((string)ProjectSettings.GetSetting("analytics/achievements/states"), "user://achievements.cfg", "states defaults to user://achievements.cfg");
        ExpectEqual((int)ProjectSettings.GetSetting("analytics/achievements/auto_save"), (int)AchievementsServer.AutoSave.OnUnlock, "auto_save defaults to On Unlock");
        ExpectEqual((double)ProjectSettings.GetSetting("analytics/achievements/auto_save_interval"), 60.0, "auto_save_interval defaults to 60");
        Expect(!(bool)ProjectSettings.GetSetting("analytics/achievements/auto_load_packs"), "auto_load_packs defaults to false");
    }

    private void TestSavePathsAndSignals()
    {
        ExpectEqual(AchievementsServer.SavePath, SavePath, "save_path round trip");
        AchievementsServer.SavePath = "";
        ExpectEqual(AchievementsServer.SavePath, "user://achievements.cfg", "an empty save_path means the setting");
        AchievementsServer.SavePath = SavePath;
        ExpectEqual((int)AchievementsServer.AutoSave.Interval, 1, "AutoSave INTERVAL is 1");
        ExpectEqual((int)AchievementsServer.AutoSave.Never, 2, "AutoSave NEVER is 2");
        int before = _loadedIds.Count;
        using (var file = FileAccess.Open(JsonAchievementsPath, FileAccess.ModeFlags.Write))
        {
            file.StoreString(MakeAchievements("cs_file").ToJson());
        }
        ExpectEqual(AchievementsServer.LoadAchievements(JsonAchievementsPath), Error.Ok, "load_achievements reads a temp achievements.json");
        ExpectEqual(_loadedIds.Count, before + 1, "achievements_loaded is emitted once");
        ExpectEqual(_loadedIds[_loadedIds.Count - 1], "cs_file", "achievements_loaded carries the id");
        Expect(AchievementsServer.GetLoadedIds().Contains(new StringName("cs_file")), "get_loaded_ids lists the loaded file");
        AchievementsServer.UnloadAchievements("cs_file");
        ExpectEqual(_unloadedIds[_unloadedIds.Count - 1], "cs_file", "achievements_unloaded carries the id");
    }

    private void Cleanup()
    {
        AchievementsServer.AchievementUnlocked -= OnAchievementUnlocked;
        AchievementsServer.AchievementProgressChanged -= OnProgressChanged;
        AchievementsServer.AchievementReset -= OnReset;
        AchievementsServer.AchievementsLoaded -= OnAchievementsLoaded;
        AchievementsServer.AchievementsUnloaded -= OnAchievementsUnloaded;
        AchievementsServer.Saved -= OnSaved;
        AchievementsServer.Loaded -= OnLoaded;
        foreach (StringName id in AchievementsServer.GetLoadedIds())
        {
            AchievementsServer.UnloadAchievements(id);
        }
        foreach (StringName id in StatisticsServer.GetLoadedIds())
        {
            StatisticsServer.UnloadStatistics(id);
        }
        StatisticsServer.SavePath = "";
        AchievementsServer.SavePath = "";
        // Loads the player files again, so quitting saves nothing of the test.
        StatisticsServer.Load();
        AchievementsServer.Load();
        DirAccess.RemoveAbsolute(StatisticsSavePath);
        DirAccess.RemoveAbsolute(SavePath);
        DirAccess.RemoveAbsolute(TresPath);
        DirAccess.RemoveAbsolute(JsonPath);
        DirAccess.RemoveAbsolute(JsonAchievementsPath);
    }
}
