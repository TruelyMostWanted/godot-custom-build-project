using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.StatisticsGuide;

/// <summary>
/// Full API test of Statistics (Statistic, StatisticsServer, StatisticLabel, StatisticsView). Same tests as scripts/gd/Test.gd.
/// Engine errors printed on purpose, once each: unknown id, duplicate Statistics id, null Statistics, unknown unload, increment_only. Data table: a doubled id.
/// </summary>
public partial class Test : FeatureTest
{
    private const string SavePathTest = "user://statistics_test.cfg";
    private const string MissingPath = "user://statistics_missing.cfg";
    private const string JsonPath = "user://statistics_test.json";
    private const string AutoSaveSetting = "analytics/statistics/auto_save";

    private readonly List<string> _changes = new();
    private readonly List<string> _loadedIds = new();
    private readonly List<string> _unloadedIds = new();
    private readonly Godot.Statistics _game = new();
    private int _savedCount;
    private int _loadedCount;

    protected override Task RunTests()
    {
        TestProperties();
        TestAddStatistics();
        TestQueries();
        TestSetAddResetSync();
        TestClampAndTruncation();
        TestIncrementOnly();
        TestStepAndState();
        TestSignals();
        TestUnloadKeepsValue();
        TestPrefix();
        TestPriority();
        TestJson();
        TestSaveLoad();
        TestLoadMissing();
        TestLabel();
        TestView();
        TestDataTable();
        TestProjectSettings();
        Cleanup();
        return Task.CompletedTask;
    }

    private void OnStatisticChanged(StringName id, Variant oldValue, Variant newValue, bool fromSync)
    {
        string mode = fromSync ? "sync" : "set";
        _changes.Add($"{id} {oldValue} {newValue} {mode}");
    }

    private void OnStatisticsLoaded(StringName id)
    {
        _loadedIds.Add(id);
    }

    private void OnStatisticsUnloaded(StringName id)
    {
        _unloadedIds.Add(id);
    }

    // Adds a statistic to the shared game Statistics (empty id) and loads it again.
    private Error Register(Statistic stat)
    {
        _game.Entries.Add(stat);
        if (StatisticsServer.HasStatistics(""))
        {
            StatisticsServer.UnloadStatistics("");
        }
        return StatisticsServer.AddStatistics(_game);
    }

    private void OnSaved()
    {
        _savedCount++;
    }

    private void OnLoaded()
    {
        _loadedCount++;
    }

    private void TestProperties()
    {
        var stat = new Statistic();
        ExpectEqual((int)stat.ValueType, (int)Statistic.Type.Int, "value_type defaults to INT");
        Expect(double.IsPositiveInfinity(stat.MaxValue), "max_value defaults to INF");
        Expect(double.IsNegativeInfinity(stat.MinValue), "min_value defaults to -INF");
        Expect(!stat.IncrementOnly, "increment_only defaults to false");
        stat.Id = "cs_props";
        ExpectEqual((string)stat.Id, "cs_props", "id round trip");
        stat.DisplayName = "Props";
        ExpectEqual(stat.DisplayName, "Props", "display_name round trip");
        stat.Description = "Test";
        ExpectEqual(stat.Description, "Test", "description round trip");
        stat.ValueType = Statistic.Type.Float;
        ExpectEqual((int)stat.ValueType, (int)Statistic.Type.Float, "value_type round trip");
        stat.DefaultValue = 2.5f;
        ExpectEqual(stat.DefaultValue, 2.5f, "default_value round trip");
        stat.MinValue = 0.0f;
        ExpectEqual(stat.MinValue, 0.0f, "min_value round trip");
        stat.MaxValue = 10.0f;
        ExpectEqual(stat.MaxValue, 10.0f, "max_value round trip");
        stat.IncrementOnly = true;
        Expect(stat.IncrementOnly, "increment_only round trip");
        ExpectEqual((double)stat.GetTypedDefault(), 2.5, "get_typed_default keeps FLOAT");
        stat.ValueType = Statistic.Type.Int;
        ExpectEqual((long)stat.GetTypedDefault(), 2L, "get_typed_default truncates to INT");
    }

    private void TestAddStatistics()
    {
        var entry = new Statistic();
        entry.Id = "kills";
        var pack = new Godot.Statistics();
        pack.Id = "cs_pack";
        pack.Entries.Add(entry);
        ExpectEqual(StatisticsServer.AddStatistics(pack), Error.Ok, "add_statistics returns OK");
        ExpectEqual(StatisticsServer.AddStatistics(pack), Error.AlreadyExists, "the same Statistics id again fails");
        var twin = new Godot.Statistics();
        twin.Id = "cs_pack";
        ExpectEqual(StatisticsServer.AddStatistics(twin), Error.AlreadyExists, "another Statistics with the same id fails");
        ExpectEqual(StatisticsServer.AddStatistics(null), Error.InvalidParameter, "null is an invalid parameter");
        Expect(StatisticsServer.HasStatistics("cs_pack"), "has_statistics is true");
        Expect(!StatisticsServer.HasStatistics("cs_nothing"), "has_statistics is false for an unknown id");
        Expect(StatisticsServer.GetStatistics("cs_pack") == pack, "get_statistics returns the added resource");
        Expect(StatisticsServer.GetLoadedIds().Contains(new StringName("cs_pack")), "get_loaded_ids lists the id");
        ExpectEqual(StatisticsServer.UnloadStatistics("cs_pack"), Error.Ok, "unload_statistics returns OK");
        Expect(!StatisticsServer.HasStatistics("cs_pack"), "the Statistics id is gone after unload");
        ExpectEqual(StatisticsServer.UnloadStatistics("cs_pack"), Error.DoesNotExist, "unload of an unknown id fails");
        var stat = new Statistic();
        stat.Id = "cs_register";
        ExpectEqual(Register(stat), Error.Ok, "add_statistics of the shared game Statistics returns OK");
    }

    private void TestQueries()
    {
        Expect(StatisticsServer.HasStatistic("cs_register"), "has_statistic is true");
        Expect(!StatisticsServer.HasStatistic("cs_missing"), "has_statistic is false for an unknown id");
        Expect(StatisticsServer.GetStatistic("cs_register").Id == "cs_register", "get_statistic returns the registered statistic");
        var ids = StatisticsServer.GetStatisticIds();
        Expect(ids.Contains(new StringName("cs_register")), "get_statistic_ids lists the id");
    }

    private void TestSetAddResetSync()
    {
        ExpectEqual(StatisticsServer.SetValue("cs_register", 3), Error.Ok, "set_value returns OK");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 3L, "get_value returns the value");
        ExpectEqual(StatisticsServer.AddValue("cs_register"), Error.Ok, "add_value returns OK");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 4L, "add_value default amount is 1");
        StatisticsServer.AddValue("cs_register", 2);
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 6L, "add_value with amount 2");
        ExpectEqual(StatisticsServer.ResetValue("cs_register"), Error.Ok, "reset_value returns OK");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 0L, "reset_value goes back to the default");
        StatisticsServer.SetValue("cs_register", 5);
        ExpectEqual(StatisticsServer.SyncValue("cs_register", 7), Error.Ok, "sync_value returns OK");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 7L, "sync_value sets the value");
        ExpectEqual(StatisticsServer.SubtractValue("cs_register", 2), Error.Ok, "subtract_value returns OK");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 5L, "subtract_value with amount 2");
        StatisticsServer.SubtractValue("cs_register");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 4L, "subtract_value default amount is 1");
        StatisticsServer.RaiseValue("cs_register", 3);
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 4L, "raise_value keeps a higher value");
        StatisticsServer.RaiseValue("cs_register", 9);
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 9L, "raise_value sets a higher value");
        StatisticsServer.LowerValue("cs_register", 12);
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 9L, "lower_value keeps a lower value");
        StatisticsServer.LowerValue("cs_register", 2);
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 2L, "lower_value sets a lower value");
        ExpectEqual(StatisticsServer.SetValue("cs_unknown", 1), Error.DoesNotExist, "an unknown id fails");
    }

    private void TestClampAndTruncation()
    {
        var clamped = new Statistic();
        clamped.Id = "cs_clamped";
        clamped.MinValue = 0.0f;
        clamped.MaxValue = 10.0f;
        Register(clamped);
        StatisticsServer.SetValue("cs_clamped", 50);
        ExpectEqual((long)StatisticsServer.GetValue("cs_clamped"), 10L, "set_value clamps to max_value");
        StatisticsServer.SetValue("cs_clamped", -5);
        ExpectEqual((long)StatisticsServer.GetValue("cs_clamped"), 0L, "set_value clamps to min_value");
        var counter = new Statistic();
        counter.Id = "cs_truncated";
        Register(counter);
        StatisticsServer.AddValue("cs_truncated", 2.7);
        ExpectEqual((long)StatisticsServer.GetValue("cs_truncated"), 2L, "a FLOAT amount truncates on an INT statistic");
        var floatStat = new Statistic();
        floatStat.Id = "cs_float";
        floatStat.ValueType = Statistic.Type.Float;
        Register(floatStat);
        StatisticsServer.SetValue("cs_float", 2.5);
        ExpectEqual((double)StatisticsServer.GetValue("cs_float"), 2.5, "a FLOAT statistic keeps the fraction");
    }

    private void TestIncrementOnly()
    {
        var xp = new Statistic();
        xp.Id = "cs_xp";
        xp.IncrementOnly = true;
        Register(xp);
        StatisticsServer.SetValue("cs_xp", 5);
        ExpectEqual(StatisticsServer.SetValue("cs_xp", 3), Error.InvalidParameter, "increment_only refuses a lower value");
        ExpectEqual((long)StatisticsServer.GetValue("cs_xp"), 5L, "the value stays after a refused value");
        ExpectEqual(StatisticsServer.SetValue("cs_xp", 8), Error.Ok, "increment_only accepts a higher value");
        ExpectEqual(StatisticsServer.SyncValue("cs_xp", 1), Error.Ok, "sync_value ignores increment_only");
        ExpectEqual((long)StatisticsServer.GetValue("cs_xp"), 1L, "sync_value sets a lower value");
        ExpectEqual(StatisticsServer.ResetValue("cs_xp"), Error.Ok, "reset_value ignores increment_only");
        ExpectEqual((long)StatisticsServer.GetValue("cs_xp"), 0L, "reset_value sets the default");
    }

    private void TestStepAndState()
    {
        var stack = new Statistic();
        stack.Id = "cs_stack";
        stack.Step = 5.0;
        Register(stack);
        StatisticsServer.SetValue("cs_stack", 12);
        ExpectEqual((long)StatisticsServer.GetValue("cs_stack"), 10L, "step rounds down to a multiple");
        StatisticsServer.SetValue("cs_stack", 13);
        ExpectEqual((long)StatisticsServer.GetValue("cs_stack"), 15L, "step rounds up to a multiple");
        var price = new Statistic();
        price.Id = "cs_price";
        price.ValueType = Statistic.Type.Float;
        price.Step = 0.25;
        Register(price);
        StatisticsServer.SetValue("cs_price", 1.1);
        ExpectEqual((double)StatisticsServer.GetValue("cs_price"), 1.0, "a FLOAT step rounds the value");
        StatisticState state = StatisticsServer.GetState("cs_stack");
        ExpectEqual((string)state.Id, "cs_stack", "state id");
        ExpectEqual((long)state.Value, 15L, "state value");
        Expect(state.ChangedTime > 0, "state changed_time is set after a change");
        Expect(!state.FromSync, "state from_sync is false after set_value");
        StatisticsServer.SyncValue("cs_stack", 20);
        ExpectEqual((long)state.Value, 15L, "a state is a copy");
        Expect(StatisticsServer.GetState("cs_stack").FromSync, "state from_sync is true after sync_value");
        Expect(StatisticsServer.GetStates().Count >= 2, "get_states lists the registered statistics");
    }

    private void TestSignals()
    {
        StatisticsServer.SetValue("cs_register", 0);
        StatisticsServer.StatisticChanged += OnStatisticChanged;
        _changes.Clear();
        StatisticsServer.SetValue("cs_register", 4);
        StatisticsServer.SyncValue("cs_register", 9);
        StatisticsServer.SetValue("cs_register", 9);
        ExpectEqual(_changes.Count, 2, "no signal for an unchanged value");
        ExpectEqual(_changes[0], "cs_register 0 4 set", "statistic_changed of set_value");
        ExpectEqual(_changes[1], "cs_register 4 9 sync", "statistic_changed of sync_value has from_sync true");
        StatisticsServer.StatisticChanged -= OnStatisticChanged;
        StatisticsServer.StatisticsLoaded += OnStatisticsLoaded;
        StatisticsServer.StatisticsUnloaded += OnStatisticsUnloaded;
        _loadedIds.Clear();
        _unloadedIds.Clear();
        var temp = new Statistic();
        temp.Id = "cs_temp";
        var tempSet = new Godot.Statistics();
        tempSet.Id = "cs_temp_set";
        tempSet.Entries.Add(temp);
        StatisticsServer.AddStatistics(tempSet);
        ExpectEqual(string.Join(",", _loadedIds), "cs_temp_set", "statistics_loaded on add_statistics");
        StatisticsServer.UnloadStatistics("cs_temp_set");
        ExpectEqual(string.Join(",", _unloadedIds), "cs_temp_set", "statistics_unloaded on unload_statistics");
        StatisticsServer.StatisticsLoaded -= OnStatisticsLoaded;
        StatisticsServer.StatisticsUnloaded -= OnStatisticsUnloaded;
    }

    private void TestUnloadKeepsValue()
    {
        var keep = new Statistic();
        keep.Id = "keep";
        var keepSet = new Godot.Statistics();
        keepSet.Id = "cs_keep";
        keepSet.Entries.Add(keep);
        StatisticsServer.AddStatistics(keepSet);
        StatisticsServer.SetValue("cs_keep/keep", 42);
        ExpectEqual(StatisticsServer.UnloadStatistics("cs_keep"), Error.Ok, "unload_statistics returns OK");
        Expect(!StatisticsServer.HasStatistic("cs_keep/keep"), "the statistic id is gone after unload");
        StatisticsServer.AddStatistics(keepSet);
        ExpectEqual((long)StatisticsServer.GetValue("cs_keep/keep"), 42L, "the value is applied again on add_statistics");
    }

    private void TestPrefix()
    {
        var kills = new Statistic();
        kills.Id = "kills";
        var pack = new Godot.Statistics();
        pack.Id = "cs_prefix";
        pack.Entries.Add(kills);
        ExpectEqual((string)pack.GetPrefixedId("kills"), "cs_prefix/kills", "get_prefixed_id adds the Statistics id");
        StatisticsServer.AddStatistics(pack);
        Expect(StatisticsServer.HasStatistic("cs_prefix/kills"), "the entry id is prefixed with the Statistics id");
        Expect(!StatisticsServer.HasStatistic("kills"), "the unprefixed id is not registered");
        ExpectEqual(StatisticsServer.AddValue("cs_prefix/kills"), Error.Ok, "a prefixed statistic can be changed");
        var plain = new Godot.Statistics();
        ExpectEqual((string)plain.GetPrefixedId("kills"), "kills", "an empty Statistics id adds no prefix");
    }

    private void TestPriority()
    {
        var low = new Statistic();
        low.Id = "x";
        low.DisplayName = "low";
        var lowSet = new Godot.Statistics();
        lowSet.Id = "cs_a";
        lowSet.Entries.Add(low);
        StatisticsServer.AddStatistics(lowSet);
        // The shared game Statistics owns the empty id: swap it for the high priority one.
        StatisticsServer.UnloadStatistics("");
        var high = new Statistic();
        high.Id = "cs_a/x";
        high.DisplayName = "high";
        var highSet = new Godot.Statistics();
        highSet.Priority = 3;
        highSet.Entries.Add(high);
        StatisticsServer.AddStatistics(highSet);
        ExpectEqual(StatisticsServer.GetStatistic("cs_a/x").DisplayName, "high", "the higher priority wins on equal ids");
        StatisticsServer.UnloadStatistics("");
        ExpectEqual(StatisticsServer.GetStatistic("cs_a/x").DisplayName, "low", "the lower priority is back after unloading the higher");
        StatisticsServer.AddStatistics(_game);
    }

    private void TestJson()
    {
        var level = new Statistic();
        level.Id = "level";
        level.MaxValue = 9.0f;
        level.IncrementOnly = true;
        var source = new Godot.Statistics();
        source.Id = "cs_json";
        source.Priority = 2;
        source.Entries.Add(level);
        string text = source.ToJson();
        var copy = new Godot.Statistics();
        ExpectEqual(copy.ParseJson(text), Error.Ok, "parse_json returns OK");
        ExpectEqual((string)copy.Id, "cs_json", "json round trip keeps the id");
        ExpectEqual(copy.Priority, 2, "json round trip keeps the priority");
        ExpectEqual(copy.Entries.Count, 1, "json round trip keeps the entries");
        ExpectEqual((string)copy.Entries[0].Id, "level", "json round trip keeps the entry id");
        ExpectEqual(copy.Entries[0].MaxValue, 9.0f, "json round trip keeps max_value");
        Expect(copy.Entries[0].IncrementOnly, "json round trip keeps increment_only");
        var file = FileAccess.Open(JsonPath, FileAccess.ModeFlags.Write);
        file.StoreString(text);
        file.Close();
        ExpectEqual(StatisticsServer.LoadStatistics(JsonPath), Error.Ok, "load_statistics loads a .json file");
        Expect(StatisticsServer.HasStatistic("cs_json/level"), "the json entry is registered with the prefix");
        ExpectEqual(StatisticsServer.LoadStatistics(JsonPath), Error.AlreadyExists, "the same Statistics id cannot be loaded twice");
        DirAccess.RemoveAbsolute(JsonPath);
    }

    private void TestSaveLoad()
    {
        StatisticsServer.SavePath = SavePathTest;
        StatisticsServer.Saved += OnSaved;
        StatisticsServer.Loaded += OnLoaded;
        StatisticsServer.SetValue("cs_register", 12);
        StatisticsServer.SetValue("cs_float", 3.25);
        Expect(StatisticsServer.IsDirty(), "is_dirty is true after a change");
        var file = new ConfigFile();
        file.SetValue("other", "kept", "yes");
        file.Save(SavePathTest);
        ExpectEqual(StatisticsServer.Save(), Error.Ok, "save returns OK");
        Expect(!StatisticsServer.IsDirty(), "save clears is_dirty");
        ExpectEqual(_savedCount, 1, "saved is emitted");
        var check = new ConfigFile();
        ExpectEqual(check.Load(SavePathTest), Error.Ok, "the save file is a ConfigFile");
        Expect(check.HasSectionKey("statistics", "cs_register"), "cs_register is a key of section statistics");
        ExpectEqual((long)check.GetValue("statistics", "cs_register"), 12L, "saved int value");
        ExpectEqual((double)check.GetValue("statistics", "cs_float"), 3.25, "saved float value");
        Expect(!check.HasSection("other"), "the file is written whole: no other section");
        StatisticsServer.SetValue("cs_register", 0);
        ExpectEqual(StatisticsServer.Load(), Error.Ok, "load returns OK");
        ExpectEqual(_loadedCount, 1, "loaded is emitted");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 12L, "load restores the int value");
        ExpectEqual((double)StatisticsServer.GetValue("cs_float"), 3.25, "load restores the float value");
    }

    private void TestLoadMissing()
    {
        StatisticsServer.SavePath = MissingPath;
        StatisticsServer.SetValue("cs_register", 5);
        ExpectEqual(StatisticsServer.Load(), Error.FileNotFound, "load of a missing file returns ERR_FILE_NOT_FOUND");
        ExpectEqual((long)StatisticsServer.GetValue("cs_register"), 0L, "load of a missing file resets to the defaults");
        ExpectEqual(_loadedCount, 2, "loaded is emitted for a missing file");
        StatisticsServer.SavePath = SavePathTest;
    }

    private void TestLabel()
    {
        var stat = new Statistic();
        stat.Id = "cs_label";
        stat.DisplayName = "Name";
        Register(stat);
        StatisticsServer.SetValue("cs_label", 3);
        var label = new StatisticLabel();
        AddChild(label);
        label.Statistic = "cs_label";
        ExpectEqual(label.Text, "Name: 3", "label text with the default format");
        label.Format = "{value}";
        ExpectEqual(label.Text, "3", "label format {value}");
        StatisticsServer.SetValue("cs_label", 4);
        ExpectEqual(label.Text, "4", "label updates on statistic_changed");
        RemoveChild(label);
        label.Free();
    }

    private void TestView()
    {
        var view = new StatisticsView();
        AddChild(view);
        var table = view.GetTable();
        var ids = StatisticsServer.GetStatisticIds();
        ExpectEqual(table.GetRowCount(), ids.Count, "one row per registered statistic");
        int row = ids.IndexOf(new StringName("cs_label"));
        ExpectEqual(table.GetCell(row, 1).ToString(), "4", "the value cell shows the value");
        RemoveChild(view);
        view.Free();
    }

    private void TestDataTable()
    {
        var source = new Godot.Statistics();
        var kills = new Statistic { Id = "kills", DisplayName = "Kills", MinValue = 0.0, IncrementOnly = true };
        var distance = new Statistic { Id = "distance", ValueType = Statistic.Type.Float, MaxValue = 100.5 };
        source.Entries = new Godot.Collections.Array<Statistic> { kills, distance };
        DataTable table = source.ToDataTable();
        ExpectEqual(table.GetRowCount(), 2, "to_data_table has one row per statistic");
        ExpectEqual((string)table.GetCell(1, table.FindColumn("value_type")), "float", "value_type is shown by name");
        Expect(!table.HasCell(0, table.FindColumn("max_value")), "an open limit has no cell");
        var target = new Godot.Statistics();
        ExpectEqual(target.SetFromDataTable(table), Error.Ok, "set_from_data_table accepts its own table");
        ExpectEqual(target.ToJson(), source.ToJson(), "the round trip loses nothing");
        table.SetCell(0, table.FindColumn("display_name"), "Enemies");
        ExpectEqual(target.SetFromDataTable(table), Error.Ok, "an edited table is accepted");
        ExpectEqual(target.Entries[0].DisplayName, "Enemies", "the edit arrives in the entry");
        table.AddRow();
        table.SetCell(2, table.FindColumn("id"), "kills");
        ExpectEqual(target.SetFromDataTable(table), Error.InvalidData, "a doubled id is refused");
        ExpectEqual(target.Entries.Count, 2, "a refused table changes nothing");
    }

    private void TestProjectSettings()
    {
        ExpectEqual((bool)ProjectSettings.GetSetting("analytics/statistics/enabled"), false, "enabled defaults to false");
        ExpectEqual((string)ProjectSettings.GetSetting("analytics/statistics/definitions"), "", "definitions defaults to empty");
        ExpectEqual((string)ProjectSettings.GetSetting("analytics/statistics/values"), "user://statistics.cfg", "values defaults to user://statistics.cfg");
        ExpectEqual((long)ProjectSettings.GetSetting(AutoSaveSetting), 0L, "auto_save defaults to On Unlock");
        ExpectEqual((double)ProjectSettings.GetSetting("analytics/statistics/auto_save_interval"), 60.0, "auto_save_interval defaults to 60");
        ExpectEqual((bool)ProjectSettings.GetSetting("analytics/statistics/auto_load_packs"), false, "auto_load_packs defaults to false");
        ProjectSettings.SetSetting(AutoSaveSetting, (int)StatisticsServer.AutoSave.Interval);
        ExpectEqual((long)ProjectSettings.GetSetting(AutoSaveSetting), 1L, "auto_save can be set to Interval");
        ProjectSettings.SetSetting(AutoSaveSetting, (int)StatisticsServer.AutoSave.OnUnlock);
    }

    private void Cleanup()
    {
        StatisticsServer.Saved -= OnSaved;
        StatisticsServer.Loaded -= OnLoaded;
        foreach (StringName id in StatisticsServer.GetLoadedIds().ToList())
        {
            StatisticsServer.UnloadStatistics(id);
        }
        StatisticsServer.SavePath = "";
        // Loads the player file again: the kept values of the unloaded ids are dropped, so quitting saves nothing of the test.
        StatisticsServer.Load();
        if (FileAccess.FileExists(SavePathTest))
        {
            DirAccess.RemoveAbsolute(SavePathTest);
        }
    }
}
