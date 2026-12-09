using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.Clocks;

/// <summary>
/// Full API test of Clocks (TimeServer clocks, Clock, ClockCalendar, ClockSet, ClockLabel, TimerLabel, ClockAlarm,
/// ClockSchedule, ClockCycle). Same tests as scripts/gd/Test.gd.
/// Clocks run in real frames, so the tests use fast clocks (time_scale 60 to 3600) or paused clocks that are set by hand.
/// </summary>
public partial class Test : FeatureTest
{
    private const double Tolerance = 0.15;
    private const double Minute = 60.0;
    private const double Hour = 3600.0;
    private const double Day = 86400.0;
    /// <summary>1970-01-05 is a Monday.</summary>
    private const double Monday = 4.0 * Day;
    private const string FixturePath = "user://clocks_790_set.tres";

    private static readonly string[] BuiltIn =
    {
        "game", "physics", "always", "physics_always", "game_unscaled", "physics_unscaled", "always_unscaled", "physics_always_unscaled", "real",
    };

    protected override async Task RunTests()
    {
        TestRegistration();
        TestClockResource();
        TestCalendarResource();
        TestClockSetResource();
        await TestBuiltInClocks();
        await TestSessionClock();
        await TestPlayClockAndState();
        await TestSimulationClockAndSignals();
        TestDatesAndFormat();
        await TestTimersOnClocks();
        await TestTimerNodeOnUserClock();
        await TestClockLabel();
        await TestTimerLabel();
        await TestClockAlarm();
        await TestClockSchedule();
        await TestClockCycle();
    }

    private async Task Wait(double seconds)
    {
        ulong end = Time.GetTicksMsec() + (ulong)(seconds * 1000.0);
        while (Time.GetTicksMsec() < end)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private async Task<bool> WaitUntil(Func<bool> condition, double timeout)
    {
        ulong end = Time.GetTicksMsec() + (ulong)(timeout * 1000.0);
        while (Time.GetTicksMsec() < end)
        {
            if (condition())
            {
                return true;
            }
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        return condition();
    }

    private async Task Frames(int count)
    {
        for (int i = 0; i < count; i++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private static Clock AddClock(string name, Clock.ClockKind kind, double start = 0.0, double timeScale = 1.0)
    {
        var clock = new Clock();
        clock.Name = name;
        clock.Kind = kind;
        clock.StartTime = start;
        clock.TimeScale = timeScale;
        TimeServer.AddClock(clock);
        return clock;
    }

    private static int Get(Dictionary<string, int> counts, string key)
    {
        return counts.TryGetValue(key, out int value) ? value : 0;
    }

    private static void Bump(Dictionary<string, int> counts, string key)
    {
        counts[key] = Get(counts, key) + 1;
    }

    private static bool Near(double actual, double expected, double tolerance)
    {
        return Math.Abs(actual - expected) < tolerance;
    }

    private void TestRegistration()
    {
        Expect(Engine.HasSingleton("TimeServer"), "TimeServer is a registered singleton");
        Expect(!Engine.HasSingleton("TimerServer"), "TimerServer is gone (renamed to TimeServer)");
        foreach (string className in new[] { "Clock", "ClockCalendar", "ClockSet", "ClockLabel", "TimerLabel", "ClockAlarm", "ClockSchedule", "ClockCycle" })
        {
            Expect(ClassDB.ClassExists(className), $"{className} is registered");
        }
        Expect(ClassDB.IsParentClass("ClockLabel", "Label"), "ClockLabel is a Label");
        Expect(ClassDB.IsParentClass("TimerLabel", "Label"), "TimerLabel is a Label");
        Expect(ClassDB.IsParentClass("ClockAlarm", "Node"), "ClockAlarm is a Node");
        Expect(ClassDB.IsParentClass("ClockSchedule", "Node"), "ClockSchedule is a Node");
        Expect(ClassDB.IsParentClass("ClockCycle", "Node"), "ClockCycle is a Node");
        Expect(ClassDB.IsParentClass("ClockSet", "Resource"), "ClockSet is a Resource");
        Expect(ProjectSettings.HasSetting("time/clocks"), "project setting time/clocks exists");
        Expect(ProjectSettings.HasSetting("application/run/timer_nodes_use_time_server"), "project setting timer_nodes_use_time_server exists");
        ExpectEqual((int)Clock.ClockKind.Real, 0, "enum CLOCK_KIND_REAL");
        ExpectEqual((int)Clock.ClockKind.Session, 1, "enum CLOCK_KIND_SESSION");
        ExpectEqual((int)Clock.ClockKind.Play, 2, "enum CLOCK_KIND_PLAY");
        ExpectEqual((int)Clock.ClockKind.Simulation, 3, "enum CLOCK_KIND_SIMULATION");
        ExpectEqual((int)Clock.ClockProcessMode.Pausable, 0, "enum PROCESS_MODE_PAUSABLE");
        ExpectEqual((int)Clock.ClockProcessMode.Always, 1, "enum PROCESS_MODE_ALWAYS");
        ExpectEqual((int)Clock.ClockProcessCallback.Idle, 0, "enum PROCESS_CALLBACK_IDLE");
        ExpectEqual((int)Clock.ClockProcessCallback.Physics, 1, "enum PROCESS_CALLBACK_PHYSICS");
        ExpectEqual((int)Clock.ClockUnit.Second, 0, "enum CLOCK_UNIT_SECOND");
        ExpectEqual((int)Clock.ClockUnit.Minute, 1, "enum CLOCK_UNIT_MINUTE");
        ExpectEqual((int)Clock.ClockUnit.Hour, 2, "enum CLOCK_UNIT_HOUR");
        ExpectEqual((int)Clock.ClockUnit.Day, 3, "enum CLOCK_UNIT_DAY");
        ExpectEqual((int)Clock.ClockUnit.Month, 4, "enum CLOCK_UNIT_MONTH");
        ExpectEqual((int)Clock.ClockUnit.Year, 5, "enum CLOCK_UNIT_YEAR");
        ExpectEqual((int)ClockAlarm.RepeatMode.Once, 0, "enum REPEAT_ONCE");
        ExpectEqual((int)ClockAlarm.RepeatMode.EveryHour, 1, "enum REPEAT_EVERY_HOUR");
        ExpectEqual((int)ClockAlarm.RepeatMode.EveryDay, 2, "enum REPEAT_EVERY_DAY");
        ExpectEqual((int)ClockAlarm.RepeatMode.EveryWeek, 3, "enum REPEAT_EVERY_WEEK");
        ExpectEqual((int)ClockAlarm.RepeatMode.EveryMonth, 4, "enum REPEAT_EVERY_MONTH");
        ExpectEqual((int)ClockSchedule.EffectMode.None, 0, "enum EFFECT_NONE");
        ExpectEqual((int)ClockSchedule.EffectMode.Visible, 1, "enum EFFECT_VISIBLE");
        ExpectEqual((int)ClockSchedule.EffectMode.Process, 2, "enum EFFECT_PROCESS");
    }

    private void TestClockResource()
    {
        var clock = new Clock();
        ExpectEqual(clock.Name, (StringName)"", "Clock.name default is empty");
        ExpectEqual(clock.Kind, Clock.ClockKind.Session, "Clock.kind default is SESSION");
        ExpectEqual(clock.StartTime, 0.0, "Clock.start_time default");
        ExpectEqual(clock.TimeScale, 1.0, "Clock.time_scale default");
        ExpectEqual(clock.ProcessMode, Clock.ClockProcessMode.Pausable, "Clock.process_mode default");
        ExpectEqual(clock.ProcessCallback, Clock.ClockProcessCallback.Idle, "Clock.process_callback default");
        Expect(!clock.IgnoreTimeScale, "Clock.ignore_time_scale default is false");
        ExpectEqual(clock.NotifyUnits, 63, "Clock.notify_units default is every unit");
        Expect(clock.PauseUnfocused, "Clock.pause_unfocused default is true");
        Expect(clock.Calendar == null, "Clock.calendar default is null");
        clock.Name = "c790";
        clock.Kind = Clock.ClockKind.Simulation;
        clock.StartTime = 123.5;
        clock.TimeScale = 60.0;
        clock.ProcessMode = Clock.ClockProcessMode.Always;
        clock.ProcessCallback = Clock.ClockProcessCallback.Physics;
        clock.IgnoreTimeScale = true;
        clock.NotifyUnits = 1 << (int)Clock.ClockUnit.Hour;
        clock.PauseUnfocused = false;
        var calendar = new ClockCalendar();
        clock.Calendar = calendar;
        ExpectEqual(clock.Name, (StringName)"c790", "Clock.name roundtrip");
        ExpectEqual(clock.Kind, Clock.ClockKind.Simulation, "Clock.kind roundtrip");
        ExpectEqual(clock.StartTime, 123.5, "Clock.start_time roundtrip");
        ExpectEqual(clock.TimeScale, 60.0, "Clock.time_scale roundtrip");
        ExpectEqual(clock.ProcessMode, Clock.ClockProcessMode.Always, "Clock.process_mode roundtrip");
        ExpectEqual(clock.ProcessCallback, Clock.ClockProcessCallback.Physics, "Clock.process_callback roundtrip");
        Expect(clock.IgnoreTimeScale, "Clock.ignore_time_scale roundtrip");
        ExpectEqual(clock.NotifyUnits, 1 << (int)Clock.ClockUnit.Hour, "Clock.notify_units roundtrip");
        Expect(!clock.PauseUnfocused, "Clock.pause_unfocused roundtrip");
        Expect(clock.Calendar == calendar, "Clock.calendar roundtrip");
    }

    private void TestCalendarResource()
    {
        var calendar = new ClockCalendar();
        ExpectEqual(calendar.HoursPerDay, 24, "ClockCalendar.hours_per_day default");
        ExpectEqual(calendar.MinutesPerHour, 60, "ClockCalendar.minutes_per_hour default");
        Expect(calendar.DaysPerMonth.AsSpan().SequenceEqual(new[] { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }), "ClockCalendar.days_per_month default");
        ExpectEqual(calendar.MonthNames.Length, 0, "ClockCalendar.month_names default is empty");
        ExpectEqual(calendar.WeekdayNames.Length, 0, "ClockCalendar.weekday_names default is empty");
        calendar.HoursPerDay = 20;
        calendar.MinutesPerHour = 50;
        calendar.DaysPerMonth = new[] { 30, 30 };
        calendar.MonthNames = new[] { "Frostfall", "Seedmoon" };
        calendar.WeekdayNames = new[] { "Sun", "Moon", "Star" };
        ExpectEqual(calendar.HoursPerDay, 20, "ClockCalendar.hours_per_day roundtrip");
        ExpectEqual(calendar.MinutesPerHour, 50, "ClockCalendar.minutes_per_hour roundtrip");
        Expect(calendar.DaysPerMonth.AsSpan().SequenceEqual(new[] { 30, 30 }), "ClockCalendar.days_per_month roundtrip");
        Expect(calendar.MonthNames.AsSpan().SequenceEqual(new[] { "Frostfall", "Seedmoon" }), "ClockCalendar.month_names roundtrip");
        Expect(calendar.WeekdayNames.AsSpan().SequenceEqual(new[] { "Sun", "Moon", "Star" }), "ClockCalendar.weekday_names roundtrip");
    }

    private void TestClockSetResource()
    {
        var clockSet = new ClockSet();
        ExpectEqual(clockSet.Clocks.Count, 0, "ClockSet.clocks default is empty");
        var first = new Clock();
        first.Name = "set_a";
        var second = new Clock();
        second.Name = "set_b";
        second.Kind = Clock.ClockKind.Play;
        clockSet.Clocks = new Godot.Collections.Array<Clock> { first, second };
        ExpectEqual(clockSet.Clocks.Count, 2, "ClockSet.clocks roundtrip");
        ExpectEqual(ResourceSaver.Save(clockSet, FixturePath), Error.Ok, "ClockSet saves to user://");
        var loaded = ResourceLoader.Load<ClockSet>(FixturePath, "", ResourceLoader.CacheMode.Ignore);
        Expect(loaded != null, "ClockSet loads again");
        if (loaded != null)
        {
            ExpectEqual(loaded.Clocks.Count, 2, "ClockSet keeps both clocks");
            ExpectEqual(loaded.Clocks[1].Name, (StringName)"set_b", "ClockSet keeps the clock name");
            ExpectEqual(loaded.Clocks[1].Kind, Clock.ClockKind.Play, "ClockSet keeps the clock kind");
        }
        DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath(FixturePath));
        Expect(!FileAccess.FileExists(FixturePath), "fixture is deleted");
    }

    private async Task TestBuiltInClocks()
    {
        var clocks = TimeServer.GetClocks();
        for (int i = 0; i < BuiltIn.Length; i++)
        {
            Expect(clocks.Count > i && clocks[i] == BuiltIn[i], $"get_clocks lists built-in clock {BuiltIn[i]} at {i}");
            Expect(TimeServer.HasClock(BuiltIn[i]), $"has_clock({BuiltIn[i]})");
        }
        Expect(!TimeServer.HasClock("no_such_clock_790"), "has_clock is false for an unknown clock");
        ExpectEqual(TimeServer.ClockGetKind("real"), Clock.ClockKind.Real, "real clock has kind REAL");
        Expect(!TimeServer.ClockIsPaused("game"), "built-in clock is not paused");
        ExpectEqual(TimeServer.ClockGetTimeScale("game_unscaled"), 1.0, "built-in clock time scale is 1.0");
        await Wait(0.2);
        double before = TimeServer.ClockGetTime("game");
        double beforeUnscaled = TimeServer.ClockGetTime("game_unscaled");
        await Wait(0.3);
        Expect(Near(TimeServer.ClockGetTime("game") - before, 0.3, Tolerance), $"game clock advances with frames ({TimeServer.ClockGetTime("game") - before:F3})");
        Expect(Near(TimeServer.ClockGetTime("game_unscaled") - beforeUnscaled, 0.3, Tolerance), $"game_unscaled clock advances with frames ({TimeServer.ClockGetTime("game_unscaled") - beforeUnscaled:F3})");
        Expect(TimeServer.ClockGetTime("physics") > 0.0, "physics clock advances");
        double systemTime = Time.GetUnixTimeFromSystem();
        Expect(Near(TimeServer.ClockGetTime("real"), systemTime, 86400.0), "real clock shows the system time (within the time zone offset)");
        ExpectEqual(TimeServer.ClockFormat("real", "{year}").Length, 4, "real clock formats a year");
        var realDate = TimeServer.ClockGetDatetime("real");
        Expect(realDate["year"].AsInt32() >= 2026, "real clock datetime has the current year");
        double progress = TimeServer.ClockGetProgress("real", Clock.ClockUnit.Day);
        Expect(progress >= 0.0 && progress <= 1.0, "real clock day progress is between 0 and 1");
    }

    private async Task TestSessionClock()
    {
        AddClock("t790_session", Clock.ClockKind.Session, 90061.0);
        Expect(TimeServer.HasClock("t790_session"), "add_clock adds the clock");
        Expect(TimeServer.GetClocks().Contains("t790_session"), "get_clocks lists the new clock");
        ExpectEqual(TimeServer.ClockGetKind("t790_session"), Clock.ClockKind.Session, "clock_get_kind");
        Expect(Near(TimeServer.ClockGetTime("t790_session"), 90061.0, Tolerance), "clock starts at start_time");
        ExpectEqual(TimeServer.ClockFormat("t790_session"), "01:01:01:01", "session clock formats as a duration");
        ExpectEqual(TimeServer.ClockGetDatetime("t790_session")["day"].AsInt32(), 1, "session clock datetime has the days passed");
        var counts = new Dictionary<string, int>();
        TimeServer.ClockPausedChangedEventHandler onPaused = (clock, paused) =>
        {
            if (clock == "t790_session")
            {
                Bump(counts, paused ? "paused_true" : "paused_false");
            }
        };
        TimeServer.ClockTimeSetEventHandler onTimeSet = clock =>
        {
            if (clock == "t790_session")
            {
                Bump(counts, "time_set");
            }
        };
        TimeServer.ClockPausedChanged += onPaused;
        TimeServer.ClockTimeSet += onTimeSet;
        TimeServer.ClockSetPaused("t790_session", true);
        Expect(TimeServer.ClockIsPaused("t790_session"), "clock_set_paused pauses the clock");
        ExpectEqual(Get(counts, "paused_true"), 1, "clock_paused_changed(true) is emitted");
        double frozen = TimeServer.ClockGetTime("t790_session");
        await Wait(0.2);
        ExpectEqual(TimeServer.ClockGetTime("t790_session"), frozen, "a paused clock does not advance");
        TimeServer.ClockSetTime("t790_session", 500.0);
        ExpectEqual(TimeServer.ClockGetTime("t790_session"), 500.0, "clock_set_time sets the time");
        ExpectEqual(Get(counts, "time_set"), 1, "clock_time_set is emitted");
        TimeServer.ClockSetPaused("t790_session", false);
        Expect(!TimeServer.ClockIsPaused("t790_session"), "clock_set_paused resumes the clock");
        ExpectEqual(Get(counts, "paused_false"), 1, "clock_paused_changed(false) is emitted");
        TimeServer.ClockSetTimeScale("t790_session", 10.0);
        ExpectEqual(TimeServer.ClockGetTimeScale("t790_session"), 10.0, "clock_set_time_scale sets the speed");
        double start = TimeServer.ClockGetTime("t790_session");
        await Wait(0.4);
        double gained = TimeServer.ClockGetTime("t790_session") - start;
        Expect(gained > 2.5 && gained < 5.5, $"the clock runs ten times faster (gained {gained:F2})");
        TimeServer.ClockPausedChanged -= onPaused;
        TimeServer.ClockTimeSet -= onTimeSet;
        TimeServer.RemoveClock("t790_session");
        Expect(!TimeServer.HasClock("t790_session"), "remove_clock removes the clock");
        var state = TimeServer.GetState();
        Expect(!HasKey(state["clocks"].AsGodotDictionary(), "t790_session"), "session clocks are never saved");
    }

    private static bool HasKey(Godot.Collections.Dictionary dictionary, string name)
    {
        foreach (Variant key in dictionary.Keys)
        {
            if (key.ToString() == name)
            {
                return true;
            }
        }
        return false;
    }

    private static Godot.Collections.Dictionary Entry(Godot.Collections.Dictionary clocks, string name)
    {
        foreach (Variant key in clocks.Keys)
        {
            if (key.ToString() == name)
            {
                return clocks[key].AsGodotDictionary();
            }
        }
        return new Godot.Collections.Dictionary();
    }

    private async Task TestPlayClockAndState()
    {
        Clock play = AddClock("t790_play", Clock.ClockKind.Play);
        Expect(play.PauseUnfocused, "play clock pauses while unfocused by default");
        AddClock("t790_sim_state", Clock.ClockKind.Simulation, 1000.0, 2.0);
        await Wait(0.3);
        double played = TimeServer.ClockGetTime("t790_play");
        Expect(played > 0.1 && played < 1.0, $"play clock counts play time ({played:F2})");
        ExpectEqual(TimeServer.ClockGetKind("t790_play"), Clock.ClockKind.Play, "play clock kind");
        TimeServer.ClockSetTime("t790_play", 1234.0);
        TimeServer.ClockSetPaused("t790_sim_state", true);
        TimeServer.ClockSetTime("t790_sim_state", 5000.0);
        var state = TimeServer.GetState();
        ExpectEqual(state["version"].AsInt32(), 1, "get_state has version 1");
        var clocks = state["clocks"].AsGodotDictionary();
        var playEntry = Entry(clocks, "t790_play");
        var simEntry = Entry(clocks, "t790_sim_state");
        Expect(Near(playEntry["time"].AsDouble(), 1234.0, 1.0), "get_state saves the play time");
        Expect(!playEntry["paused"].AsBool(), "get_state saves the play pause state");
        Expect(!playEntry.ContainsKey("time_scale"), "get_state saves time_scale only for simulation clocks");
        ExpectEqual(simEntry["time"].AsDouble(), 5000.0, "get_state saves the simulation time");
        Expect(simEntry["paused"].AsBool(), "get_state saves the simulation pause state");
        ExpectEqual(simEntry["time_scale"].AsDouble(), 2.0, "get_state saves the simulation speed");
        var counts = new Dictionary<string, int>();
        TimeServer.ClockTimeSetEventHandler onTimeSet = clock => Bump(counts, clock.ToString());
        TimeServer.ClockTimeSet += onTimeSet;
        var restore = new Godot.Collections.Dictionary
        {
            ["version"] = 1,
            ["clocks"] = new Godot.Collections.Dictionary
            {
                ["t790_play"] = new Godot.Collections.Dictionary { ["time"] = 777.0, ["paused"] = true },
                ["t790_sim_state"] = new Godot.Collections.Dictionary { ["time"] = 42.0, ["paused"] = false, ["time_scale"] = 4.0 },
            },
        };
        TimeServer.SetState(restore);
        ExpectEqual(TimeServer.ClockGetTime("t790_play"), 777.0, "set_state restores the play time");
        Expect(TimeServer.ClockIsPaused("t790_play"), "set_state restores the pause state");
        ExpectEqual(TimeServer.ClockGetTime("t790_sim_state"), 42.0, "set_state restores the simulation time");
        Expect(!TimeServer.ClockIsPaused("t790_sim_state"), "set_state resumes the simulation clock");
        ExpectEqual(TimeServer.ClockGetTimeScale("t790_sim_state"), 4.0, "set_state restores the simulation speed");
        ExpectEqual(Get(counts, "t790_play"), 1, "set_state emits clock_time_set for the play clock");
        ExpectEqual(Get(counts, "t790_sim_state"), 1, "set_state emits clock_time_set for the simulation clock");
        TimeServer.ClockTimeSet -= onTimeSet;
        TimeServer.RemoveClock("t790_play");
        TimeServer.RemoveClock("t790_sim_state");
    }

    private async Task TestSimulationClockAndSignals()
    {
        var world = new Clock();
        world.Name = "t790_world";
        world.Kind = Clock.ClockKind.Simulation;
        world.StartTime = Monday + 8.0 * Hour + 59.0 * Minute;
        world.TimeScale = 3600.0;
        world.NotifyUnits = (1 << (int)Clock.ClockUnit.Minute) | (1 << (int)Clock.ClockUnit.Hour);
        TimeServer.AddClock(world);
        int hours = 0;
        int minutes = 0;
        int seconds = 0;
        TimeServer.ClockUnitChangedEventHandler onUnit = (clock, unit, value) =>
        {
            if (clock != "t790_world")
            {
                return;
            }
            if (unit == Clock.ClockUnit.Hour)
            {
                hours++;
            }
            if (unit == Clock.ClockUnit.Minute)
            {
                minutes++;
            }
            if (unit == Clock.ClockUnit.Second)
            {
                seconds++;
            }
        };
        TimeServer.ClockUnitChanged += onUnit;
        await Wait(1.3);
        Expect(hours >= 1, $"clock_unit_changed is emitted for hours ({hours})");
        Expect(minutes >= 1, $"clock_unit_changed is emitted for minutes ({minutes})");
        ExpectEqual(seconds, 0, "units outside notify_units are not emitted");
        TimeServer.ClockUnitChanged -= onUnit;
        double elapsed = TimeServer.ClockGetTime("t790_world") - (Monday + 8.0 * Hour + 59.0 * Minute);
        Expect(elapsed > 3600.0 * 0.8 && elapsed < 3600.0 * 2.0, $"simulation clock runs at time_scale ({elapsed:F0} s)");
        TimeServer.RemoveClock("t790_world");
    }

    private void TestDatesAndFormat()
    {
        ExpectEqual(TimeServer.FormatTime(90061.0, "{d}:{hh}:{mm}:{ss}"), "1:01:01:01", "format_time with {d}");
        ExpectEqual(TimeServer.FormatTime(75.0), "01:15", "format_time default format");
        ExpectEqual(TimeServer.FormatTime(0.2, "{mm}:{ss}", true), "00:01", "format_time round_up");
        AddClock("t790_greg", Clock.ClockKind.Simulation, Day + 14.0 * Hour + 5.0 * Minute);
        TimeServer.ClockSetPaused("t790_greg", true);
        var date = TimeServer.ClockGetDatetime("t790_greg");
        ExpectEqual(date["year"].AsInt32(), 1970, "datetime year");
        ExpectEqual(date["month"].AsInt32(), 1, "datetime month");
        ExpectEqual(date["day"].AsInt32(), 2, "datetime day");
        ExpectEqual(date["hour"].AsInt32(), 14, "datetime hour");
        ExpectEqual(date["minute"].AsInt32(), 5, "datetime minute");
        ExpectEqual(date["second"].AsInt32(), 0, "datetime second");
        ExpectEqual(date["weekday"].AsInt32(), 5, "datetime weekday (Friday is 5)");
        ExpectEqual(date["month_name"].AsString(), "January", "datetime month_name");
        ExpectEqual(date["weekday_name"].AsString(), "Friday", "datetime weekday_name");
        ExpectEqual(date["weekday_count"].AsInt32(), 7, "datetime weekday_count");
        ExpectEqual(TimeServer.ClockFormat("t790_greg", "{d}. {month_name} {year}, {hh}:{mm}"), "2. January 1970, 14:05", "clock_format of a date");
        var later = TimeServer.ClockGetDatetimeAt("t790_greg", 31.0 * Day);
        ExpectEqual(later["month"].AsInt32(), 2, "clock_get_datetime_at looks at another time");
        ExpectEqual(TimeServer.ClockGetDatetime("t790_greg")["month"].AsInt32(), 1, "clock_get_datetime_at does not move the clock");
        TimeServer.ClockSetTime("t790_greg", 12.0 * Hour);
        Expect(Near(TimeServer.ClockGetProgress("t790_greg", Clock.ClockUnit.Day), 0.5, 0.01), "progress of the day at noon is 0.5");
        TimeServer.ClockSetTime("t790_greg", 12.0 * Hour + 30.0 * Minute);
        Expect(Near(TimeServer.ClockGetProgress("t790_greg", Clock.ClockUnit.Hour), 0.5, 0.01), "progress of the hour at half past is 0.5");
        TimeServer.ClockSetTime("t790_greg", 12.0 * Hour + 30.0);
        Expect(Near(TimeServer.ClockGetProgress("t790_greg", Clock.ClockUnit.Minute), 0.5, 0.01), "progress of the minute at 30 s is 0.5");
        TimeServer.RemoveClock("t790_greg");
        var calendar = new ClockCalendar();
        calendar.HoursPerDay = 20;
        calendar.DaysPerMonth = new[] { 30, 30 };
        calendar.MonthNames = new[] { "Frostfall", "Seedmoon" };
        var elder = new Clock();
        elder.Name = "t790_elder";
        elder.Kind = Clock.ClockKind.Simulation;
        elder.StartTime = 61.0 * 20.0 * Hour + 3.0 * Hour;
        elder.Calendar = calendar;
        TimeServer.AddClock(elder);
        TimeServer.ClockSetPaused("t790_elder", true);
        var elderDate = TimeServer.ClockGetDatetime("t790_elder");
        ExpectEqual(elderDate["year"].AsInt32(), 2, "calendar year");
        ExpectEqual(elderDate["month"].AsInt32(), 1, "calendar month");
        ExpectEqual(elderDate["day"].AsInt32(), 2, "calendar day");
        ExpectEqual(elderDate["hour"].AsInt32(), 3, "calendar hour");
        ExpectEqual(elderDate["month_name"].AsString(), "Frostfall", "calendar month name");
        TimeServer.RemoveClock("t790_elder");
    }

    private async Task TestTimersOnClocks()
    {
        AddClock("t790_fast", Clock.ClockKind.Session, 0.0, 600.0);
        var info = new TimerInfo();
        info.TotalTime = 300.0;
        info.Clock = "t790_fast";
        ExpectEqual(info.Clock, (StringName)"t790_fast", "TimerInfo.clock roundtrip");
        TimerInstance instance = TimeServer.CreateTimer(info);
        Rid rid = instance.GetRid();
        ExpectEqual(TimeServer.TimerGetClock(rid), (StringName)"t790_fast", "create_timer uses TimerInfo.clock");
        var counts = new Dictionary<string, int>();
        instance.Timeout += () => Bump(counts, "timeout");
        instance.Start();
        await Wait(0.1);
        Expect(instance.IsRunning(), "a timer on a fast clock runs");
        TimeServer.ClockSetPaused("t790_fast", true);
        double left = instance.GetTimeLeft();
        await Wait(0.2);
        Expect(Near(instance.GetTimeLeft(), left, 0.01), "a paused clock stops its timers");
        Expect(instance.IsRunning(), "the timer stays running while its clock is paused");
        TimeServer.ClockSetPaused("t790_fast", false);
        bool ended = await WaitUntil(() => Get(counts, "timeout") > 0, 2.0);
        Expect(ended, "the timer ends after 300 clock seconds (about 0.5 s of play)");
        TimeServer.FreeRid(rid);
        Rid raw = TimeServer.TimerCreate();
        TimeServer.TimerSetTotalTime(raw, 100.0);
        TimeServer.TimerSetClock(raw, "t790_fast");
        ExpectEqual(TimeServer.TimerGetClock(raw), (StringName)"t790_fast", "timer_set_clock");
        TimeServer.TimerSetInfo(raw, info, true);
        ExpectEqual(TimeServer.TimerGetClock(raw), (StringName)"t790_fast", "timer_set_info with include_clock keeps the clock of the info");
        TimeServer.TimerSetClock(raw, "game");
        TimeServer.TimerSetInfo(raw, info, false);
        ExpectEqual(TimeServer.TimerGetClock(raw), (StringName)"game", "timer_set_info without include_clock keeps the timer clock");
        TimeServer.FreeRid(raw);
        TimeServer.RemoveClock("t790_fast");
    }

    private async Task TestTimerNodeOnUserClock()
    {
        AddClock("t790_node", Clock.ClockKind.Session, 0.0, 600.0);
        var info = new TimerInfo();
        info.TotalTime = 300.0;
        info.Clock = "t790_node";
        var timer = new Timer();
        timer.Name = "NodeTimer";
        timer.TimerInfo = info;
        AddChild(timer);
        var counts = new Dictionary<string, int>();
        timer.Timeout += () => Bump(counts, "timeout");
        timer.Start();
        Expect(timer.GetTimerRid().IsValid, "a Timer with a user clock runs on TimeServer without the project setting");
        ExpectEqual(TimeServer.TimerGetClock(timer.GetTimerRid()), (StringName)"t790_node", "the Timer node uses the user clock");
        bool ended = await WaitUntil(() => Get(counts, "timeout") > 0, 2.0);
        Expect(ended, "the Timer node times out on the fast user clock");
        timer.QueueFree();
        await Frames(2);
        TimeServer.RemoveClock("t790_node");
    }

    private async Task TestClockLabel()
    {
        AddClock("t790_label", Clock.ClockKind.Session, 90061.0);
        TimeServer.ClockSetPaused("t790_label", true);
        var label = new ClockLabel();
        ExpectEqual(label.Format, "{dd}:{hh}:{mm}:{ss}", "ClockLabel.format default");
        ExpectEqual(label.Refresh, Clock.ClockUnit.Second, "ClockLabel.refresh default");
        ExpectEqual(label.Clock, (StringName)"", "ClockLabel.clock default");
        label.Clock = "t790_label";
        AddChild(label);
        await Frames(2);
        ExpectEqual(label.Text, "01:01:01:01", "ClockLabel shows the clock");
        label.Format = "{dd}:{hh}:{mm}";
        label.Refresh = Clock.ClockUnit.Minute;
        ExpectEqual(label.Format, "{dd}:{hh}:{mm}", "ClockLabel.format roundtrip");
        ExpectEqual(label.Refresh, Clock.ClockUnit.Minute, "ClockLabel.refresh roundtrip");
        await Frames(2);
        ExpectEqual(label.Text, "01:01:01", "ClockLabel shows the new format");
        TimeServer.ClockSetTime("t790_label", 2.0 * Hour);
        await Frames(2);
        ExpectEqual(label.Text, "00:02:00", "ClockLabel follows clock_set_time");
        label.Clock = "t790_label_missing";
        await Frames(2);
        ExpectEqual(label.Text, "", "ClockLabel of a missing clock is empty");
        label.QueueFree();
        await Frames(2);
        TimeServer.RemoveClock("t790_label");
    }

    private async Task TestTimerLabel()
    {
        var holder = new Node();
        holder.Name = "TimerLabelHolder";
        AddChild(holder);
        var info = new TimerInfo();
        info.TotalTime = 60.0;
        var timer = new Timer();
        timer.Name = "RoundTimer";
        timer.TimerInfo = info;
        holder.AddChild(timer);
        var label = new TimerLabel();
        label.Name = "Label";
        ExpectEqual(label.Format, "{mm}:{ss}", "TimerLabel.format default");
        Expect(!label.RoundUp, "TimerLabel.round_up default is false");
        ExpectEqual(label.Timer, new NodePath(""), "TimerLabel.timer default is empty");
        label.Timer = new NodePath("../RoundTimer");
        label.RoundUp = true;
        holder.AddChild(label);
        ExpectEqual(label.Timer, new NodePath("../RoundTimer"), "TimerLabel.timer roundtrip");
        Expect(label.RoundUp, "TimerLabel.round_up roundtrip");
        timer.Start();
        await Frames(3);
        ExpectEqual(label.Text, "01:00", "TimerLabel with round_up shows 01:00 right after the start");
        label.RoundUp = false;
        await Frames(3);
        ExpectEqual(label.Text, "00:59", "TimerLabel without round_up shows 00:59");
        label.Format = "{m}m";
        ExpectEqual(label.Format, "{m}m", "TimerLabel.format roundtrip");
        await Frames(3);
        ExpectEqual(label.Text, "0m", "TimerLabel shows the new format");
        label.Timer = new NodePath("../Missing");
        await Frames(2);
        ExpectEqual(label.Text, "", "TimerLabel without a Timer is empty");
        timer.Stop();
        holder.QueueFree();
        await Frames(2);
    }

    private async Task TestClockAlarm()
    {
        AddClock("t790_alarm", Clock.ClockKind.Simulation, Monday + 8.0 * Hour + 58.0 * Minute, 60.0);
        var daily = new ClockAlarm();
        ExpectEqual(daily.Repeat, ClockAlarm.RepeatMode.EveryDay, "ClockAlarm.repeat default");
        ExpectEqual(daily.Day, -1, "ClockAlarm.day default");
        ExpectEqual(daily.Hour, -1, "ClockAlarm.hour default");
        ExpectEqual(daily.Minute, 0, "ClockAlarm.minute default");
        ExpectEqual(daily.Clock, (StringName)"", "ClockAlarm.clock default");
        daily.Name = "Daily";
        daily.Clock = "t790_alarm";
        daily.Repeat = ClockAlarm.RepeatMode.EveryDay;
        daily.Hour = 9;
        daily.Minute = 0;
        var once = new ClockAlarm();
        once.Name = "Once";
        once.Clock = "t790_alarm";
        once.Repeat = ClockAlarm.RepeatMode.Once;
        once.Day = 5;
        once.Hour = 9;
        once.Minute = 0;
        var weekly = new ClockAlarm();
        weekly.Repeat = ClockAlarm.RepeatMode.EveryWeek;
        weekly.Day = 1;
        weekly.Hour = 6;
        weekly.Minute = 30;
        var monthly = new ClockAlarm();
        monthly.Repeat = ClockAlarm.RepeatMode.EveryMonth;
        monthly.Day = 15;
        ExpectEqual(weekly.Repeat, ClockAlarm.RepeatMode.EveryWeek, "ClockAlarm.repeat EVERY_WEEK roundtrip");
        ExpectEqual(weekly.Day, 1, "ClockAlarm.day roundtrip");
        ExpectEqual(weekly.Hour, 6, "ClockAlarm.hour roundtrip");
        ExpectEqual(weekly.Minute, 30, "ClockAlarm.minute roundtrip");
        ExpectEqual(monthly.Repeat, ClockAlarm.RepeatMode.EveryMonth, "ClockAlarm.repeat EVERY_MONTH roundtrip");
        monthly.Free();
        weekly.Free();
        var counts = new Dictionary<string, int>();
        daily.Triggered += () => Bump(counts, "daily");
        once.Triggered += () => Bump(counts, "once");
        AddChild(daily);
        AddChild(once);
        await Wait(0.5);
        ExpectEqual(Get(counts, "daily"), 0, "the alarm does not trigger before its time");
        bool fired = await WaitUntil(() => Get(counts, "daily") > 0 && Get(counts, "once") > 0, 3.0);
        Expect(fired, "the alarms trigger when the clock shows 09:00");
        ExpectEqual(Get(counts, "daily"), 1, "the daily alarm triggers once");
        ExpectEqual(Get(counts, "once"), 1, "the once alarm triggers once");
        await Wait(1.0);
        ExpectEqual(Get(counts, "once"), 1, "the once alarm does not trigger again");
        TimeServer.ClockSetTime("t790_alarm", Monday + 3.0 * Day + 8.0 * Hour);
        TimeServer.ClockSetTime("t790_alarm", Monday + 3.0 * Day + 9.0 * Hour + 10.0 * Minute);
        await Frames(3);
        ExpectEqual(Get(counts, "daily"), 1, "a clock jump triggers nothing");
        daily.QueueFree();
        once.QueueFree();
        await Frames(2);
        TimeServer.RemoveClock("t790_alarm");
        AddClock("t790_alarm_fast", Clock.ClockKind.Simulation, 0.0, 3600.0);
        var hourly = new ClockAlarm();
        hourly.Name = "Hourly";
        hourly.Clock = "t790_alarm_fast";
        hourly.Repeat = ClockAlarm.RepeatMode.EveryHour;
        hourly.Minute = 0;
        hourly.Triggered += () => Bump(counts, "hourly");
        AddChild(hourly);
        await Wait(2.3);
        Expect(Get(counts, "hourly") >= 2, $"the hourly alarm triggers every clock hour ({Get(counts, "hourly")})");
        hourly.QueueFree();
        await Frames(2);
        TimeServer.RemoveClock("t790_alarm_fast");
    }

    private async Task TestClockSchedule()
    {
        var defaults = new ClockSchedule();
        ExpectEqual(defaults.FromHour, 9, "ClockSchedule.from_hour default");
        ExpectEqual(defaults.FromMinute, 0, "ClockSchedule.from_minute default");
        ExpectEqual(defaults.ToHour, 18, "ClockSchedule.to_hour default");
        ExpectEqual(defaults.ToMinute, 0, "ClockSchedule.to_minute default");
        ExpectEqual(defaults.Weekdays, 2147483647, "ClockSchedule.weekdays default is every day");
        ExpectEqual(defaults.Effect, ClockSchedule.EffectMode.None, "ClockSchedule.effect default");
        ExpectEqual(defaults.Clock, (StringName)"", "ClockSchedule.clock default");
        defaults.Free();
        AddClock("t790_sched", Clock.ClockKind.Simulation, Monday + 8.0 * Hour);
        TimeServer.ClockSetPaused("t790_sched", true);
        var shop = new Node2D();
        shop.Name = "Shop";
        var schedule = new ClockSchedule();
        schedule.Name = "Schedule";
        schedule.Clock = "t790_sched";
        schedule.Effect = ClockSchedule.EffectMode.Visible;
        schedule.FromHour = 9;
        schedule.FromMinute = 30;
        schedule.ToHour = 18;
        schedule.ToMinute = 0;
        var counts = new Dictionary<string, int>();
        schedule.Activated += () => Bump(counts, "activated");
        schedule.Deactivated += () => Bump(counts, "deactivated");
        shop.AddChild(schedule);
        AddChild(shop);
        await Frames(2);
        ExpectEqual(schedule.FromMinute, 30, "ClockSchedule.from_minute roundtrip");
        ExpectEqual(schedule.Effect, ClockSchedule.EffectMode.Visible, "ClockSchedule.effect roundtrip");
        Expect(!schedule.IsActive(), "the schedule is inactive at 08:00");
        Expect(!shop.Visible, "EFFECT_VISIBLE hides the parent while inactive");
        TimeServer.ClockSetTime("t790_sched", Monday + 9.0 * Hour + 15.0 * Minute);
        await Frames(2);
        Expect(!schedule.IsActive(), "the schedule is inactive at 09:15 (starts 09:30)");
        TimeServer.ClockSetTime("t790_sched", Monday + 10.0 * Hour);
        await Frames(2);
        Expect(schedule.IsActive(), "the schedule is active at 10:00");
        Expect(shop.Visible, "EFFECT_VISIBLE shows the parent while active");
        ExpectEqual(Get(counts, "activated"), 1, "activated is emitted once");
        TimeServer.ClockSetTime("t790_sched", Monday + 18.0 * Hour);
        await Frames(2);
        Expect(!schedule.IsActive(), "the end time is not included");
        ExpectEqual(Get(counts, "deactivated"), 1, "deactivated is emitted once");
        Expect(!shop.Visible, "the parent is hidden again");
        // Weekdays: bit 0 is Sunday, so Tuesday is bit 2.
        schedule.Weekdays = 1 << 2;
        ExpectEqual(schedule.Weekdays, 4, "ClockSchedule.weekdays roundtrip");
        TimeServer.ClockSetTime("t790_sched", Monday + 10.0 * Hour);
        await Frames(2);
        Expect(!schedule.IsActive(), "Monday is not in the weekdays");
        TimeServer.ClockSetTime("t790_sched", Monday + Day + 10.0 * Hour);
        await Frames(2);
        Expect(schedule.IsActive(), "Tuesday is in the weekdays");
        // A window over midnight.
        schedule.Weekdays = 2147483647;
        schedule.FromHour = 22;
        schedule.FromMinute = 0;
        schedule.ToHour = 6;
        schedule.ToMinute = 0;
        ExpectEqual(schedule.ToHour, 6, "ClockSchedule.to_hour roundtrip");
        TimeServer.ClockSetTime("t790_sched", Monday + 23.0 * Hour);
        await Frames(2);
        Expect(schedule.IsActive(), "the window over midnight is active at 23:00");
        TimeServer.ClockSetTime("t790_sched", Monday + Day + 5.0 * Hour);
        await Frames(2);
        Expect(schedule.IsActive(), "the window over midnight is active at 05:00");
        TimeServer.ClockSetTime("t790_sched", Monday + Day + 12.0 * Hour);
        await Frames(2);
        Expect(!schedule.IsActive(), "the window over midnight is inactive at 12:00");
        shop.QueueFree();
        await Frames(2);
        // EFFECT_PROCESS disables the parent.
        var worker = new Node();
        worker.Name = "Worker";
        var processSchedule = new ClockSchedule();
        processSchedule.Name = "Schedule";
        processSchedule.Clock = "t790_sched";
        processSchedule.Effect = ClockSchedule.EffectMode.Process;
        worker.AddChild(processSchedule);
        TimeServer.ClockSetTime("t790_sched", Monday + 8.0 * Hour);
        AddChild(worker);
        await Frames(2);
        ExpectEqual(worker.ProcessMode, Node.ProcessModeEnum.Disabled, "EFFECT_PROCESS disables the parent while inactive");
        TimeServer.ClockSetTime("t790_sched", Monday + 10.0 * Hour);
        await Frames(2);
        ExpectEqual(worker.ProcessMode, Node.ProcessModeEnum.Inherit, "EFFECT_PROCESS restores the process mode while active");
        worker.QueueFree();
        await Frames(2);
        // Active at the start: activated is emitted once after the connection.
        var startCounts = new Dictionary<string, int>();
        var early = new Node();
        early.Name = "Early";
        var earlySchedule = new ClockSchedule();
        earlySchedule.Name = "Schedule";
        earlySchedule.Clock = "t790_sched";
        earlySchedule.Activated += () => Bump(startCounts, "activated");
        early.AddChild(earlySchedule);
        AddChild(early);
        await Frames(3);
        ExpectEqual(Get(startCounts, "activated"), 1, "a schedule that is active at the start reports once");
        early.QueueFree();
        await Frames(2);
        TimeServer.RemoveClock("t790_sched");
    }

    private async Task TestClockCycle()
    {
        AddClock("t790_cycle", Clock.ClockKind.Simulation, 6.0 * Hour);
        TimeServer.ClockSetPaused("t790_cycle", true);
        var scene = new Node();
        scene.Name = "CycleScene";
        AddChild(scene);
        var animation = new Animation();
        animation.Length = 2.0f;
        var library = new AnimationLibrary();
        library.AddAnimation("day", animation);
        var player = new AnimationPlayer();
        player.Name = "AnimationPlayer";
        player.AddAnimationLibrary("", library);
        scene.AddChild(player);
        var cycle = new ClockCycle();
        cycle.Name = "Cycle";
        ExpectEqual(cycle.Period, Clock.ClockUnit.Day, "ClockCycle.period default");
        ExpectEqual(cycle.PreviewProgress, 0.0, "ClockCycle.preview_progress default");
        ExpectEqual(cycle.Clock, (StringName)"", "ClockCycle.clock default");
        ExpectEqual(cycle.Animation, (StringName)"", "ClockCycle.animation default");
        cycle.Clock = "t790_cycle";
        cycle.AnimationPlayer = new NodePath("../AnimationPlayer");
        cycle.Animation = "day";
        scene.AddChild(cycle);
        ExpectEqual(cycle.AnimationPlayer, new NodePath("../AnimationPlayer"), "ClockCycle.animation_player roundtrip");
        ExpectEqual(cycle.Animation, (StringName)"day", "ClockCycle.animation roundtrip");
        await Frames(2);
        Expect(Near(cycle.GetProgress(), 0.25, 0.01), "get_progress at 06:00 is a quarter of the day");
        Expect(Near(player.CurrentAnimationPosition, 0.5, 0.05), "the animation is at a quarter of its length");
        TimeServer.ClockSetTime("t790_cycle", 12.0 * Hour);
        await Frames(2);
        Expect(Near(cycle.GetProgress(), 0.5, 0.01), "get_progress at noon is 0.5");
        Expect(Near(player.CurrentAnimationPosition, 1.0, 0.05), "the animation is at half its length");
        cycle.Period = Clock.ClockUnit.Hour;
        ExpectEqual(cycle.Period, Clock.ClockUnit.Hour, "ClockCycle.period roundtrip");
        TimeServer.ClockSetTime("t790_cycle", 30.0 * Minute);
        await Frames(2);
        Expect(Near(cycle.GetProgress(), 0.5, 0.01), "get_progress with an hour period at 00:30 is 0.5");
        cycle.PreviewProgress = 0.75;
        ExpectEqual(cycle.PreviewProgress, 0.75, "ClockCycle.preview_progress roundtrip");
        scene.QueueFree();
        await Frames(2);
        TimeServer.RemoveClock("t790_cycle");
    }
}
