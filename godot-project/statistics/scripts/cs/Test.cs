using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.StatisticsGuide;

/// <summary>
/// Full API test of Statistics (Statistic, StatisticsServer, StatisticLabel, StatisticsView). Same tests as scripts/gd/Test.gd.
/// Engine errors printed on purpose, once each: unknown id, duplicate id, increment_only.
/// </summary>
public partial class Test : FeatureTest
{
    private const string SavePathTest = "user://statistics_test.cfg";
    private const string MissingPath = "user://statistics_missing.cfg";
    private const string AutoSaveSetting = "application/achievements/auto_save";

    private readonly List<string> _changes = new();
    private int _statisticsChangedCount;
    private int _savedCount;
    private int _loadedCount;

    protected override Task RunTests()
    {
        TestProperties();
        TestRegister();
        TestQueries();
        TestSetAddResetSync();
        TestClampAndTruncation();
        TestIncrementOnly();
        TestSignals();
        TestUnregisterKeepsValue();
        TestSaveLoad();
        TestLoadMissing();
        TestLabel();
        TestView();
        TestProjectSettings();
        Cleanup();
        return Task.CompletedTask;
    }

    private void OnStatChanged(StringName id, Variant oldValue, Variant newValue, bool fromSync)
    {
        string mode = fromSync ? "sync" : "set";
        _changes.Add($"{id} {oldValue} {newValue} {mode}");
    }

    private void OnStatisticsChanged()
    {
        _statisticsChangedCount++;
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

    private void TestRegister()
    {
        var stat = new Statistic();
        stat.Id = "cs_register";
        ExpectEqual(StatisticsServer.RegisterStatistic(stat), Error.Ok, "register returns OK");
        ExpectEqual(StatisticsServer.RegisterStatistic(stat), Error.Ok, "the same object again is OK");
        var other = new Statistic();
        other.Id = "cs_register";
        ExpectEqual(StatisticsServer.RegisterStatistic(other), Error.AlreadyExists, "another object with the same id fails");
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
        ExpectEqual(StatisticsServer.SetStat("cs_register", 3), Error.Ok, "set_stat returns OK");
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 3L, "get_stat returns the value");
        ExpectEqual(StatisticsServer.AddStat("cs_register"), Error.Ok, "add_stat returns OK");
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 4L, "add_stat default amount is 1");
        StatisticsServer.AddStat("cs_register", 2);
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 6L, "add_stat with amount 2");
        ExpectEqual(StatisticsServer.ResetStat("cs_register"), Error.Ok, "reset_stat returns OK");
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 0L, "reset_stat goes back to the default");
        StatisticsServer.SetStat("cs_register", 5);
        ExpectEqual(StatisticsServer.SyncStat("cs_register", 7), Error.Ok, "sync_stat returns OK");
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 7L, "sync_stat sets the value");
        ExpectEqual(StatisticsServer.SetStat("cs_unknown", 1), Error.DoesNotExist, "an unknown id fails");
    }

    private void TestClampAndTruncation()
    {
        var clamped = new Statistic();
        clamped.Id = "cs_clamped";
        clamped.MinValue = 0.0f;
        clamped.MaxValue = 10.0f;
        StatisticsServer.RegisterStatistic(clamped);
        StatisticsServer.SetStat("cs_clamped", 50);
        ExpectEqual((long)StatisticsServer.GetStat("cs_clamped"), 10L, "set_stat clamps to max_value");
        StatisticsServer.SetStat("cs_clamped", -5);
        ExpectEqual((long)StatisticsServer.GetStat("cs_clamped"), 0L, "set_stat clamps to min_value");
        var counter = new Statistic();
        counter.Id = "cs_truncated";
        StatisticsServer.RegisterStatistic(counter);
        StatisticsServer.AddStat("cs_truncated", 2.7);
        ExpectEqual((long)StatisticsServer.GetStat("cs_truncated"), 2L, "a FLOAT amount truncates on an INT statistic");
        var floatStat = new Statistic();
        floatStat.Id = "cs_float";
        floatStat.ValueType = Statistic.Type.Float;
        StatisticsServer.RegisterStatistic(floatStat);
        StatisticsServer.SetStat("cs_float", 2.5);
        ExpectEqual((double)StatisticsServer.GetStat("cs_float"), 2.5, "a FLOAT statistic keeps the fraction");
    }

    private void TestIncrementOnly()
    {
        var xp = new Statistic();
        xp.Id = "cs_xp";
        xp.IncrementOnly = true;
        StatisticsServer.RegisterStatistic(xp);
        StatisticsServer.SetStat("cs_xp", 5);
        ExpectEqual(StatisticsServer.SetStat("cs_xp", 3), Error.InvalidParameter, "increment_only refuses a lower value");
        ExpectEqual((long)StatisticsServer.GetStat("cs_xp"), 5L, "the value stays after a refused value");
        ExpectEqual(StatisticsServer.SetStat("cs_xp", 8), Error.Ok, "increment_only accepts a higher value");
        ExpectEqual(StatisticsServer.SyncStat("cs_xp", 1), Error.Ok, "sync_stat ignores increment_only");
        ExpectEqual((long)StatisticsServer.GetStat("cs_xp"), 1L, "sync_stat sets a lower value");
        ExpectEqual(StatisticsServer.ResetStat("cs_xp"), Error.Ok, "reset_stat ignores increment_only");
        ExpectEqual((long)StatisticsServer.GetStat("cs_xp"), 0L, "reset_stat sets the default");
    }

    private void TestSignals()
    {
        StatisticsServer.SetStat("cs_register", 0);
        StatisticsServer.StatChanged += OnStatChanged;
        _changes.Clear();
        StatisticsServer.SetStat("cs_register", 4);
        StatisticsServer.SyncStat("cs_register", 9);
        StatisticsServer.SetStat("cs_register", 9);
        ExpectEqual(_changes.Count, 2, "no signal for an unchanged value");
        ExpectEqual(_changes[0], "cs_register 0 4 set", "stat_changed of set_stat");
        ExpectEqual(_changes[1], "cs_register 4 9 sync", "stat_changed of sync_stat has from_sync true");
        StatisticsServer.StatChanged -= OnStatChanged;
        StatisticsServer.StatisticsChanged += OnStatisticsChanged;
        _statisticsChangedCount = 0;
        var temp = new Statistic();
        temp.Id = "cs_temp";
        StatisticsServer.RegisterStatistic(temp);
        ExpectEqual(_statisticsChangedCount, 1, "statistics_changed on register");
        StatisticsServer.UnregisterStatistic("cs_temp");
        ExpectEqual(_statisticsChangedCount, 2, "statistics_changed on unregister");
    }

    private void TestUnregisterKeepsValue()
    {
        var keep = new Statistic();
        keep.Id = "cs_keep";
        StatisticsServer.RegisterStatistic(keep);
        StatisticsServer.SetStat("cs_keep", 42);
        ExpectEqual(StatisticsServer.UnregisterStatistic("cs_keep"), Error.Ok, "unregister_statistic returns OK");
        Expect(!StatisticsServer.HasStatistic("cs_keep"), "the id is gone after unregister");
        var again = new Statistic();
        again.Id = "cs_keep";
        StatisticsServer.RegisterStatistic(again);
        ExpectEqual((long)StatisticsServer.GetStat("cs_keep"), 42L, "the value is applied again on registration");
    }

    private void TestSaveLoad()
    {
        StatisticsServer.SavePath = SavePathTest;
        StatisticsServer.Saved += OnSaved;
        StatisticsServer.Loaded += OnLoaded;
        StatisticsServer.SetStat("cs_register", 12);
        StatisticsServer.SetStat("cs_float", 3.25);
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
        ExpectEqual((string)check.GetValue("other", "kept"), "yes", "the other section is kept");
        StatisticsServer.SetStat("cs_register", 0);
        ExpectEqual(StatisticsServer.Load(), Error.Ok, "load returns OK");
        ExpectEqual(_loadedCount, 1, "loaded is emitted");
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 12L, "load restores the int value");
        ExpectEqual((double)StatisticsServer.GetStat("cs_float"), 3.25, "load restores the float value");
    }

    private void TestLoadMissing()
    {
        StatisticsServer.SavePath = MissingPath;
        StatisticsServer.SetStat("cs_register", 5);
        ExpectEqual(StatisticsServer.Load(), Error.FileNotFound, "load of a missing file returns ERR_FILE_NOT_FOUND");
        ExpectEqual((long)StatisticsServer.GetStat("cs_register"), 0L, "load of a missing file resets to the defaults");
        ExpectEqual(_loadedCount, 2, "loaded is emitted for a missing file");
        StatisticsServer.SavePath = SavePathTest;
    }

    private void TestLabel()
    {
        var stat = new Statistic();
        stat.Id = "cs_label";
        stat.DisplayName = "Name";
        StatisticsServer.RegisterStatistic(stat);
        StatisticsServer.SetStat("cs_label", 3);
        var label = new StatisticLabel();
        AddChild(label);
        label.Statistic = "cs_label";
        ExpectEqual(label.Text, "Name: 3", "label text with the default format");
        label.Format = "{value}";
        ExpectEqual(label.Text, "3", "label format {value}");
        StatisticsServer.SetStat("cs_label", 4);
        ExpectEqual(label.Text, "4", "label updates on stat_changed");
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

    private void TestProjectSettings()
    {
        ExpectEqual((string)ProjectSettings.GetSetting("application/achievements/save_path"), "user://achievements.cfg", "save_path defaults to user://achievements.cfg");
        ExpectEqual((long)ProjectSettings.GetSetting(AutoSaveSetting), 0L, "auto_save defaults to On Unlock");
        ExpectEqual((double)ProjectSettings.GetSetting("application/achievements/auto_save_interval"), 60.0, "auto_save_interval defaults to 60");
        ProjectSettings.SetSetting(AutoSaveSetting, (int)StatisticsServer.AutoSave.Interval);
        ExpectEqual((long)ProjectSettings.GetSetting(AutoSaveSetting), 1L, "auto_save can be set to Interval");
        ProjectSettings.SetSetting(AutoSaveSetting, (int)StatisticsServer.AutoSave.OnUnlock);
    }

    private void Cleanup()
    {
        StatisticsServer.Saved -= OnSaved;
        StatisticsServer.Loaded -= OnLoaded;
        StatisticsServer.StatisticsChanged -= OnStatisticsChanged;
        var ids = StatisticsServer.GetStatisticIds();
        foreach (StringName id in ids.ToList())
        {
            if (((string)id).StartsWith("cs_"))
            {
                StatisticsServer.UnregisterStatistic(id);
            }
        }
        StatisticsServer.SavePath = "";
        // Loads the player file again: the kept values of the unregistered ids are dropped, so quitting saves nothing of the test.
        StatisticsServer.Load();
        if (FileAccess.FileExists(SavePathTest))
        {
            DirAccess.RemoveAbsolute(SavePathTest);
        }
    }
}
