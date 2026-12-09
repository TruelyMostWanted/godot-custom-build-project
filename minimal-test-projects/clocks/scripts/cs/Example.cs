using Godot;

namespace TruelyInteractive.Clocks;

/// <summary>Example of Clocks: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        // The nodes the snippets refer to.
        var playTime = new ClockLabel();
        playTime.Name = "PlayTime";
        AddChild(playTime);

        // A play clock: counts the play time over all sessions.
        var play = new Clock();
        play.Name = "play";
        play.Kind = Clock.ClockKind.Play;
        TimeServer.AddClock(play);
        GD.Print(TimeServer.ClockFormat("play")); // "00:00:00:00"

        // An in-game world: one real second is one in-game minute.
        var calendar = new ClockCalendar();
        calendar.HoursPerDay = 20;
        calendar.DaysPerMonth = new int[] { 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30 };
        calendar.MonthNames = new string[] { "Frostfall", "Seedmoon" };
        var world = new Clock();
        world.Name = "world";
        world.Kind = Clock.ClockKind.Simulation;
        world.TimeScale = 60.0;
        world.Calendar = calendar;
        TimeServer.AddClock(world);
        TimeServer.ClockUnitChanged += OnClockUnitChanged;
        GD.Print(TimeServer.ClockFormat("world", "{d}. {month_name} {year}, {hh}:{mm}"));

        // Pause the world and set its time, for example after loading a save.
        TimeServer.ClockSetPaused("world", true);
        TimeServer.ClockSetTime("world", 3.0 * 3600.0);
        GD.Print(TimeServer.ClockGetDatetime("world")["hour"]); // 3
        TimeServer.ClockSetPaused("world", false);

        // Save and load the clocks.
        var save = TimeServer.GetState();
        TimeServer.SetState(save);

        // Show a clock without a script.
        playTime.Clock = "play";
        playTime.Format = "{dd}:{hh}:{mm}:{ss}";

        // Timers on a clock: 10 clock minutes are 10 real seconds on the world clock.
        var info = new TimerInfo();
        info.TotalTime = 10.0 * 60.0;
        info.Clock = "world";
        TimerInstance timer = TimeServer.CreateTimer(info);
        timer.Start();
        timer.Stop();
        TimeServer.FreeRid(timer.GetRid());

        // Alarm, schedule and cycle nodes.
        var alarm = new ClockAlarm();
        alarm.Clock = "world";
        alarm.Repeat = ClockAlarm.RepeatMode.EveryDay;
        alarm.Hour = 9;
        alarm.Minute = 0;
        alarm.Triggered += () => GD.Print("Good morning");
        AddChild(alarm);
        var shop = new Node2D();
        var openHours = new ClockSchedule();
        openHours.Clock = "world";
        openHours.Effect = ClockSchedule.EffectMode.Visible;
        openHours.FromHour = 9;
        openHours.ToHour = 18;
        shop.AddChild(openHours);
        AddChild(shop);

        await ToSignal(GetTree().CreateTimer(0.3), SceneTreeTimer.SignalName.Timeout);
        TimeServer.ClockUnitChanged -= OnClockUnitChanged;
        alarm.QueueFree();
        shop.QueueFree();
        TimeServer.RemoveClock("world");
        TimeServer.RemoveClock("play");
        GetTree().Quit();
    }

    private void OnClockUnitChanged(StringName clock, Clock.ClockUnit unit, long value)
    {
        if (clock == "world" && unit == Clock.ClockUnit.Hour)
        {
            GD.Print(TimeServer.ClockFormat("world", "{hh}:{mm}"));
        }
    }
}
