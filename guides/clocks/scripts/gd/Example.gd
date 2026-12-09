extends Node
## Example of Clocks: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Clocks


func _ready() -> void:
	# The nodes the snippets refer to.
	var play_time := ClockLabel.new()
	play_time.name = "PlayTime"
	add_child(play_time)

	# A play clock: counts the play time over all sessions.
	var play := Clock.new()
	play.name = &"play"
	play.kind = Clock.CLOCK_KIND_PLAY
	TimeServer.add_clock(play)
	print(TimeServer.clock_format(&"play")) # "00:00:00:00"

	# An in-game world: one real second is one in-game minute.
	var calendar := ClockCalendar.new()
	calendar.hours_per_day = 20
	calendar.days_per_month = PackedInt32Array([30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30])
	calendar.month_names = PackedStringArray(["Frostfall", "Seedmoon"])
	var world := Clock.new()
	world.name = &"world"
	world.kind = Clock.CLOCK_KIND_SIMULATION
	world.time_scale = 60.0
	world.calendar = calendar
	TimeServer.add_clock(world)
	TimeServer.clock_unit_changed.connect(_on_clock_unit_changed)
	print(TimeServer.clock_format(&"world", "{d}. {month_name} {year}, {hh}:{mm}"))

	# Pause the world and set its time, for example after loading a save.
	TimeServer.clock_set_paused(&"world", true)
	TimeServer.clock_set_time(&"world", 3.0 * 3600.0)
	print(TimeServer.clock_get_datetime(&"world").hour) # 3
	TimeServer.clock_set_paused(&"world", false)

	# Save and load the clocks.
	var save: Dictionary = TimeServer.get_state()
	TimeServer.set_state(save)

	# Show a clock without a script.
	play_time.clock = &"play"
	play_time.format = "{dd}:{hh}:{mm}:{ss}"

	# Timers on a clock: 10 clock minutes are 10 real seconds on the world clock.
	var info := TimerInfo.new()
	info.total_time = 10.0 * 60.0
	info.clock = &"world"
	var timer := TimeServer.create_timer(info)
	timer.start()
	timer.stop()
	TimeServer.free_rid(timer.get_rid())

	# Alarm, schedule and cycle nodes.
	var alarm := ClockAlarm.new()
	alarm.clock = &"world"
	alarm.repeat = ClockAlarm.REPEAT_EVERY_DAY
	alarm.hour = 9
	alarm.minute = 0
	alarm.triggered.connect(func(): print("Good morning"))
	add_child(alarm)
	var shop := Node2D.new()
	var open_hours := ClockSchedule.new()
	open_hours.clock = &"world"
	open_hours.effect = ClockSchedule.EFFECT_VISIBLE
	open_hours.from_hour = 9
	open_hours.to_hour = 18
	shop.add_child(open_hours)
	add_child(shop)

	await get_tree().create_timer(0.3).timeout
	TimeServer.clock_unit_changed.disconnect(_on_clock_unit_changed)
	alarm.queue_free()
	shop.queue_free()
	TimeServer.remove_clock(&"world")
	TimeServer.remove_clock(&"play")
	get_tree().quit()


func _on_clock_unit_changed(clock: StringName, unit: int, value: int) -> void:
	if clock == &"world" and unit == Clock.CLOCK_UNIT_HOUR:
		print(TimeServer.clock_format(&"world", "{hh}:{mm}"))
