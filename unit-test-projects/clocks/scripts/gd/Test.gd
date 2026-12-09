extends FeatureTest
## Full API test of Clocks (TimeServer clocks, Clock, ClockCalendar, ClockSet, ClockLabel, TimerLabel, ClockAlarm,
## ClockSchedule, ClockCycle). Same tests as scripts/cs/Test.cs.
## Clocks run in real frames, so the tests use fast clocks (time_scale 60 to 3600) or paused clocks that are set by hand.

const TOLERANCE := 0.15
const MINUTE := 60.0
const HOUR := 3600.0
const DAY := 86400.0
## 1970-01-05 is a Monday.
const MONDAY := 4.0 * DAY
const FIXTURE_PATH := "user://clocks_790_set.tres"
const BUILT_IN: Array[StringName] = [&"game", &"physics", &"always", &"physics_always", &"game_unscaled", &"physics_unscaled", &"always_unscaled", &"physics_always_unscaled", &"real"]


func _run_tests() -> void:
	_test_registration()
	_test_clock_resource()
	_test_calendar_resource()
	_test_clock_set_resource()
	await _test_built_in_clocks()
	await _test_session_clock()
	await _test_play_clock_and_state()
	await _test_simulation_clock_and_signals()
	_test_dates_and_format()
	await _test_timers_on_clocks()
	await _test_timer_node_on_user_clock()
	await _test_clock_label()
	await _test_timer_label()
	await _test_clock_alarm()
	await _test_clock_schedule()
	await _test_clock_cycle()


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _wait_until(condition: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _add_clock(clock_name: StringName, kind: Clock.ClockKind, start: float = 0.0, time_scale: float = 1.0) -> Clock:
	var clock := Clock.new()
	clock.name = clock_name
	clock.kind = kind
	clock.start_time = start
	clock.time_scale = time_scale
	TimeServer.add_clock(clock)
	return clock


func _count_into(counts: Dictionary, key: String) -> void:
	counts[key] = counts.get(key, 0) + 1


func _test_registration() -> void:
	expect(Engine.has_singleton("TimeServer"), "TimeServer is a registered singleton")
	expect(not Engine.has_singleton("TimerServer"), "TimerServer is gone (renamed to TimeServer)")
	for class_name_text in ["Clock", "ClockCalendar", "ClockSet", "ClockLabel", "TimerLabel", "ClockAlarm", "ClockSchedule", "ClockCycle"]:
		expect(ClassDB.class_exists(class_name_text), "%s is registered" % class_name_text)
	expect(ClassDB.is_parent_class("ClockLabel", "Label"), "ClockLabel is a Label")
	expect(ClassDB.is_parent_class("TimerLabel", "Label"), "TimerLabel is a Label")
	expect(ClassDB.is_parent_class("ClockAlarm", "Node"), "ClockAlarm is a Node")
	expect(ClassDB.is_parent_class("ClockSchedule", "Node"), "ClockSchedule is a Node")
	expect(ClassDB.is_parent_class("ClockCycle", "Node"), "ClockCycle is a Node")
	expect(ClassDB.is_parent_class("ClockSet", "Resource"), "ClockSet is a Resource")
	expect(ProjectSettings.has_setting("time/clocks"), "project setting time/clocks exists")
	expect(ProjectSettings.has_setting("application/run/timer_nodes_use_time_server"), "project setting timer_nodes_use_time_server exists")
	expect_equal(Clock.CLOCK_KIND_REAL, 0, "enum CLOCK_KIND_REAL")
	expect_equal(Clock.CLOCK_KIND_SESSION, 1, "enum CLOCK_KIND_SESSION")
	expect_equal(Clock.CLOCK_KIND_PLAY, 2, "enum CLOCK_KIND_PLAY")
	expect_equal(Clock.CLOCK_KIND_SIMULATION, 3, "enum CLOCK_KIND_SIMULATION")
	expect_equal(Clock.PROCESS_MODE_PAUSABLE, 0, "enum PROCESS_MODE_PAUSABLE")
	expect_equal(Clock.PROCESS_MODE_ALWAYS, 1, "enum PROCESS_MODE_ALWAYS")
	expect_equal(Clock.PROCESS_CALLBACK_IDLE, 0, "enum PROCESS_CALLBACK_IDLE")
	expect_equal(Clock.PROCESS_CALLBACK_PHYSICS, 1, "enum PROCESS_CALLBACK_PHYSICS")
	expect_equal(Clock.CLOCK_UNIT_SECOND, 0, "enum CLOCK_UNIT_SECOND")
	expect_equal(Clock.CLOCK_UNIT_MINUTE, 1, "enum CLOCK_UNIT_MINUTE")
	expect_equal(Clock.CLOCK_UNIT_HOUR, 2, "enum CLOCK_UNIT_HOUR")
	expect_equal(Clock.CLOCK_UNIT_DAY, 3, "enum CLOCK_UNIT_DAY")
	expect_equal(Clock.CLOCK_UNIT_MONTH, 4, "enum CLOCK_UNIT_MONTH")
	expect_equal(Clock.CLOCK_UNIT_YEAR, 5, "enum CLOCK_UNIT_YEAR")
	expect_equal(ClockAlarm.REPEAT_ONCE, 0, "enum REPEAT_ONCE")
	expect_equal(ClockAlarm.REPEAT_EVERY_HOUR, 1, "enum REPEAT_EVERY_HOUR")
	expect_equal(ClockAlarm.REPEAT_EVERY_DAY, 2, "enum REPEAT_EVERY_DAY")
	expect_equal(ClockAlarm.REPEAT_EVERY_WEEK, 3, "enum REPEAT_EVERY_WEEK")
	expect_equal(ClockAlarm.REPEAT_EVERY_MONTH, 4, "enum REPEAT_EVERY_MONTH")
	expect_equal(ClockSchedule.EFFECT_NONE, 0, "enum EFFECT_NONE")
	expect_equal(ClockSchedule.EFFECT_VISIBLE, 1, "enum EFFECT_VISIBLE")
	expect_equal(ClockSchedule.EFFECT_PROCESS, 2, "enum EFFECT_PROCESS")


func _test_clock_resource() -> void:
	var clock := Clock.new()
	expect_equal(clock.name, &"", "Clock.name default is empty")
	expect_equal(clock.kind, Clock.CLOCK_KIND_SESSION, "Clock.kind default is SESSION")
	expect_equal(clock.start_time, 0.0, "Clock.start_time default")
	expect_equal(clock.time_scale, 1.0, "Clock.time_scale default")
	expect_equal(clock.process_mode, Clock.PROCESS_MODE_PAUSABLE, "Clock.process_mode default")
	expect_equal(clock.process_callback, Clock.PROCESS_CALLBACK_IDLE, "Clock.process_callback default")
	expect(not clock.ignore_time_scale, "Clock.ignore_time_scale default is false")
	expect_equal(clock.notify_units, 63, "Clock.notify_units default is every unit")
	expect(clock.pause_unfocused, "Clock.pause_unfocused default is true")
	expect(clock.calendar == null, "Clock.calendar default is null")
	clock.name = &"c790"
	clock.kind = Clock.CLOCK_KIND_SIMULATION
	clock.start_time = 123.5
	clock.time_scale = 60.0
	clock.process_mode = Clock.PROCESS_MODE_ALWAYS
	clock.process_callback = Clock.PROCESS_CALLBACK_PHYSICS
	clock.ignore_time_scale = true
	clock.notify_units = 1 << Clock.CLOCK_UNIT_HOUR
	clock.pause_unfocused = false
	var calendar := ClockCalendar.new()
	clock.calendar = calendar
	expect_equal(clock.name, &"c790", "Clock.name roundtrip")
	expect_equal(clock.kind, Clock.CLOCK_KIND_SIMULATION, "Clock.kind roundtrip")
	expect_equal(clock.start_time, 123.5, "Clock.start_time roundtrip")
	expect_equal(clock.time_scale, 60.0, "Clock.time_scale roundtrip")
	expect_equal(clock.process_mode, Clock.PROCESS_MODE_ALWAYS, "Clock.process_mode roundtrip")
	expect_equal(clock.process_callback, Clock.PROCESS_CALLBACK_PHYSICS, "Clock.process_callback roundtrip")
	expect(clock.ignore_time_scale, "Clock.ignore_time_scale roundtrip")
	expect_equal(clock.notify_units, 1 << Clock.CLOCK_UNIT_HOUR, "Clock.notify_units roundtrip")
	expect(not clock.pause_unfocused, "Clock.pause_unfocused roundtrip")
	expect(clock.calendar == calendar, "Clock.calendar roundtrip")


func _test_calendar_resource() -> void:
	var calendar := ClockCalendar.new()
	expect_equal(calendar.hours_per_day, 24, "ClockCalendar.hours_per_day default")
	expect_equal(calendar.minutes_per_hour, 60, "ClockCalendar.minutes_per_hour default")
	expect_equal(calendar.days_per_month, PackedInt32Array([31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]), "ClockCalendar.days_per_month default")
	expect_equal(calendar.month_names.size(), 0, "ClockCalendar.month_names default is empty")
	expect_equal(calendar.weekday_names.size(), 0, "ClockCalendar.weekday_names default is empty")
	calendar.hours_per_day = 20
	calendar.minutes_per_hour = 50
	calendar.days_per_month = PackedInt32Array([30, 30])
	calendar.month_names = PackedStringArray(["Frostfall", "Seedmoon"])
	calendar.weekday_names = PackedStringArray(["Sun", "Moon", "Star"])
	expect_equal(calendar.hours_per_day, 20, "ClockCalendar.hours_per_day roundtrip")
	expect_equal(calendar.minutes_per_hour, 50, "ClockCalendar.minutes_per_hour roundtrip")
	expect_equal(calendar.days_per_month, PackedInt32Array([30, 30]), "ClockCalendar.days_per_month roundtrip")
	expect_equal(calendar.month_names, PackedStringArray(["Frostfall", "Seedmoon"]), "ClockCalendar.month_names roundtrip")
	expect_equal(calendar.weekday_names, PackedStringArray(["Sun", "Moon", "Star"]), "ClockCalendar.weekday_names roundtrip")


func _test_clock_set_resource() -> void:
	var clock_set := ClockSet.new()
	expect_equal(clock_set.clocks.size(), 0, "ClockSet.clocks default is empty")
	var first := Clock.new()
	first.name = &"set_a"
	var second := Clock.new()
	second.name = &"set_b"
	second.kind = Clock.CLOCK_KIND_PLAY
	var clocks: Array[Clock] = [first, second]
	clock_set.clocks = clocks
	expect_equal(clock_set.clocks.size(), 2, "ClockSet.clocks roundtrip")
	expect_equal(ResourceSaver.save(clock_set, FIXTURE_PATH), OK, "ClockSet saves to user://")
	var loaded: ClockSet = ResourceLoader.load(FIXTURE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	expect(loaded != null, "ClockSet loads again")
	if loaded:
		expect_equal(loaded.clocks.size(), 2, "ClockSet keeps both clocks")
		expect_equal(loaded.clocks[1].name, &"set_b", "ClockSet keeps the clock name")
		expect_equal(loaded.clocks[1].kind, Clock.CLOCK_KIND_PLAY, "ClockSet keeps the clock kind")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FIXTURE_PATH))
	expect(not FileAccess.file_exists(FIXTURE_PATH), "fixture is deleted")


func _test_built_in_clocks() -> void:
	var clocks := TimeServer.get_clocks()
	for i in BUILT_IN.size():
		expect(clocks.size() > i and clocks[i] == BUILT_IN[i], "get_clocks lists built-in clock %s at %d" % [BUILT_IN[i], i])
		expect(TimeServer.has_clock(BUILT_IN[i]), "has_clock(%s)" % BUILT_IN[i])
	expect(not TimeServer.has_clock(&"no_such_clock_790"), "has_clock is false for an unknown clock")
	expect_equal(TimeServer.clock_get_kind(&"real"), Clock.CLOCK_KIND_REAL, "real clock has kind REAL")
	expect(not TimeServer.clock_is_paused(&"game"), "built-in clock is not paused")
	expect_equal(TimeServer.clock_get_time_scale(&"game_unscaled"), 1.0, "built-in clock time scale is 1.0")
	await _wait(0.2)
	var before := TimeServer.clock_get_time(&"game")
	var before_unscaled := TimeServer.clock_get_time(&"game_unscaled")
	await _wait(0.3)
	expect(absf((TimeServer.clock_get_time(&"game") - before) - 0.3) < TOLERANCE, "game clock advances with frames (%.3f)" % (TimeServer.clock_get_time(&"game") - before))
	expect(absf((TimeServer.clock_get_time(&"game_unscaled") - before_unscaled) - 0.3) < TOLERANCE, "game_unscaled clock advances with frames (%.3f)" % (TimeServer.clock_get_time(&"game_unscaled") - before_unscaled))
	expect(TimeServer.clock_get_time(&"physics") > 0.0, "physics clock advances")
	var system_time := Time.get_unix_time_from_system()
	expect(absf(TimeServer.clock_get_time(&"real") - system_time) < 86400.0, "real clock shows the system time (within the time zone offset)")
	expect_equal(TimeServer.clock_format(&"real", "{year}").length(), 4, "real clock formats a year")
	var real_date: Dictionary = TimeServer.clock_get_datetime(&"real")
	expect(int(real_date.year) >= 2026, "real clock datetime has the current year")
	var progress := TimeServer.clock_get_progress(&"real", Clock.CLOCK_UNIT_DAY)
	expect(progress >= 0.0 and progress <= 1.0, "real clock day progress is between 0 and 1")


func _test_session_clock() -> void:
	_add_clock(&"t790_session", Clock.CLOCK_KIND_SESSION, 90061.0)
	expect(TimeServer.has_clock(&"t790_session"), "add_clock adds the clock")
	expect(&"t790_session" in TimeServer.get_clocks(), "get_clocks lists the new clock")
	expect_equal(TimeServer.clock_get_kind(&"t790_session"), Clock.CLOCK_KIND_SESSION, "clock_get_kind")
	expect(absf(TimeServer.clock_get_time(&"t790_session") - 90061.0) < TOLERANCE, "clock starts at start_time")
	expect_equal(TimeServer.clock_format(&"t790_session"), "01:01:01:01", "session clock formats as a duration")
	var session_date: Dictionary = TimeServer.clock_get_datetime(&"t790_session")
	expect_equal(session_date.day, 1, "session clock datetime has the days passed")
	var counts := {}
	var on_paused := func(clock: StringName, paused: bool) -> void:
		if clock == &"t790_session":
			_count_into(counts, "paused_true" if paused else "paused_false")
	var on_time_set := func(clock: StringName) -> void:
		if clock == &"t790_session":
			_count_into(counts, "time_set")
	TimeServer.clock_paused_changed.connect(on_paused)
	TimeServer.clock_time_set.connect(on_time_set)
	TimeServer.clock_set_paused(&"t790_session", true)
	expect(TimeServer.clock_is_paused(&"t790_session"), "clock_set_paused pauses the clock")
	expect_equal(counts.get("paused_true", 0), 1, "clock_paused_changed(true) is emitted")
	var frozen := TimeServer.clock_get_time(&"t790_session")
	await _wait(0.2)
	expect_equal(TimeServer.clock_get_time(&"t790_session"), frozen, "a paused clock does not advance")
	TimeServer.clock_set_time(&"t790_session", 500.0)
	expect_equal(TimeServer.clock_get_time(&"t790_session"), 500.0, "clock_set_time sets the time")
	expect_equal(counts.get("time_set", 0), 1, "clock_time_set is emitted")
	TimeServer.clock_set_paused(&"t790_session", false)
	expect(not TimeServer.clock_is_paused(&"t790_session"), "clock_set_paused resumes the clock")
	expect_equal(counts.get("paused_false", 0), 1, "clock_paused_changed(false) is emitted")
	TimeServer.clock_set_time_scale(&"t790_session", 10.0)
	expect_equal(TimeServer.clock_get_time_scale(&"t790_session"), 10.0, "clock_set_time_scale sets the speed")
	var start := TimeServer.clock_get_time(&"t790_session")
	await _wait(0.4)
	var gained := TimeServer.clock_get_time(&"t790_session") - start
	expect(gained > 2.5 and gained < 5.5, "the clock runs ten times faster (gained %.2f)" % gained)
	TimeServer.clock_paused_changed.disconnect(on_paused)
	TimeServer.clock_time_set.disconnect(on_time_set)
	TimeServer.remove_clock(&"t790_session")
	expect(not TimeServer.has_clock(&"t790_session"), "remove_clock removes the clock")
	var state: Dictionary = TimeServer.get_state()
	expect(not state.clocks.has("t790_session"), "session clocks are never saved")


func _test_play_clock_and_state() -> void:
	var play := _add_clock(&"t790_play", Clock.CLOCK_KIND_PLAY)
	expect(play.pause_unfocused, "play clock pauses while unfocused by default")
	_add_clock(&"t790_sim_state", Clock.CLOCK_KIND_SIMULATION, 1000.0, 2.0)
	await _wait(0.3)
	var played := TimeServer.clock_get_time(&"t790_play")
	expect(played > 0.1 and played < 1.0, "play clock counts play time (%.2f)" % played)
	expect_equal(TimeServer.clock_get_kind(&"t790_play"), Clock.CLOCK_KIND_PLAY, "play clock kind")
	TimeServer.clock_set_time(&"t790_play", 1234.0)
	TimeServer.clock_set_paused(&"t790_sim_state", true)
	TimeServer.clock_set_time(&"t790_sim_state", 5000.0)
	var state: Dictionary = TimeServer.get_state()
	expect_equal(state.version, 1, "get_state has version 1")
	var play_entry: Dictionary = {}
	var sim_entry: Dictionary = {}
	for key in state.clocks:
		if str(key) == "t790_play":
			play_entry = state.clocks[key]
		if str(key) == "t790_sim_state":
			sim_entry = state.clocks[key]
	expect(absf(float(play_entry.get("time", 0.0)) - 1234.0) < 1.0, "get_state saves the play time")
	expect(not play_entry.get("paused", true), "get_state saves the play pause state")
	expect(not play_entry.has("time_scale"), "get_state saves time_scale only for simulation clocks")
	expect_equal(sim_entry.get("time", 0.0), 5000.0, "get_state saves the simulation time")
	expect(sim_entry.get("paused", false), "get_state saves the simulation pause state")
	expect_equal(sim_entry.get("time_scale", 0.0), 2.0, "get_state saves the simulation speed")
	var counts := {}
	var on_time_set := func(clock: StringName) -> void:
		_count_into(counts, str(clock))
	TimeServer.clock_time_set.connect(on_time_set)
	var restore := {"version": 1, "clocks": {"t790_play": {"time": 777.0, "paused": true}, "t790_sim_state": {"time": 42.0, "paused": false, "time_scale": 4.0}}}
	TimeServer.set_state(restore)
	expect_equal(TimeServer.clock_get_time(&"t790_play"), 777.0, "set_state restores the play time")
	expect(TimeServer.clock_is_paused(&"t790_play"), "set_state restores the pause state")
	expect_equal(TimeServer.clock_get_time(&"t790_sim_state"), 42.0, "set_state restores the simulation time")
	expect(not TimeServer.clock_is_paused(&"t790_sim_state"), "set_state resumes the simulation clock")
	expect_equal(TimeServer.clock_get_time_scale(&"t790_sim_state"), 4.0, "set_state restores the simulation speed")
	expect_equal(counts.get("t790_play", 0), 1, "set_state emits clock_time_set for the play clock")
	expect_equal(counts.get("t790_sim_state", 0), 1, "set_state emits clock_time_set for the simulation clock")
	TimeServer.clock_time_set.disconnect(on_time_set)
	TimeServer.remove_clock(&"t790_play")
	TimeServer.remove_clock(&"t790_sim_state")


func _test_simulation_clock_and_signals() -> void:
	var world := Clock.new()
	world.name = &"t790_world"
	world.kind = Clock.CLOCK_KIND_SIMULATION
	world.start_time = MONDAY + 8.0 * HOUR + 59.0 * MINUTE
	world.time_scale = 3600.0
	world.notify_units = (1 << Clock.CLOCK_UNIT_MINUTE) | (1 << Clock.CLOCK_UNIT_HOUR)
	TimeServer.add_clock(world)
	var events: Array = []
	var on_unit := func(clock: StringName, unit: int, value: int) -> void:
		if clock == &"t790_world":
			events.append([unit, value])
	TimeServer.clock_unit_changed.connect(on_unit)
	await _wait(1.3)
	var hours := 0
	var minutes := 0
	var seconds := 0
	for event in events:
		if event[0] == Clock.CLOCK_UNIT_HOUR:
			hours += 1
		if event[0] == Clock.CLOCK_UNIT_MINUTE:
			minutes += 1
		if event[0] == Clock.CLOCK_UNIT_SECOND:
			seconds += 1
	expect(hours >= 1, "clock_unit_changed is emitted for hours (%d)" % hours)
	expect(minutes >= 1, "clock_unit_changed is emitted for minutes (%d)" % minutes)
	expect_equal(seconds, 0, "units outside notify_units are not emitted")
	TimeServer.clock_unit_changed.disconnect(on_unit)
	var elapsed := TimeServer.clock_get_time(&"t790_world") - (MONDAY + 8.0 * HOUR + 59.0 * MINUTE)
	expect(elapsed > 3600.0 * 0.8 and elapsed < 3600.0 * 2.0, "simulation clock runs at time_scale (%.0f s)" % elapsed)
	TimeServer.remove_clock(&"t790_world")


func _test_dates_and_format() -> void:
	expect_equal(TimeServer.format_time(90061.0, "{d}:{hh}:{mm}:{ss}"), "1:01:01:01", "format_time with {d}")
	expect_equal(TimeServer.format_time(75.0), "01:15", "format_time default format")
	expect_equal(TimeServer.format_time(0.2, "{mm}:{ss}", true), "00:01", "format_time round_up")
	_add_clock(&"t790_greg", Clock.CLOCK_KIND_SIMULATION, DAY + 14.0 * HOUR + 5.0 * MINUTE)
	TimeServer.clock_set_paused(&"t790_greg", true)
	var date: Dictionary = TimeServer.clock_get_datetime(&"t790_greg")
	expect_equal(date.year, 1970, "datetime year")
	expect_equal(date.month, 1, "datetime month")
	expect_equal(date.day, 2, "datetime day")
	expect_equal(date.hour, 14, "datetime hour")
	expect_equal(date.minute, 5, "datetime minute")
	expect_equal(date.second, 0, "datetime second")
	expect_equal(date.weekday, 5, "datetime weekday (Friday is 5)")
	expect_equal(date.month_name, "January", "datetime month_name")
	expect_equal(date.weekday_name, "Friday", "datetime weekday_name")
	expect_equal(date.weekday_count, 7, "datetime weekday_count")
	expect_equal(TimeServer.clock_format(&"t790_greg", "{d}. {month_name} {year}, {hh}:{mm}"), "2. January 1970, 14:05", "clock_format of a date")
	var later: Dictionary = TimeServer.clock_get_datetime_at(&"t790_greg", 31.0 * DAY)
	expect_equal(later.month, 2, "clock_get_datetime_at looks at another time")
	var unchanged: Dictionary = TimeServer.clock_get_datetime(&"t790_greg")
	expect_equal(unchanged.month, 1, "clock_get_datetime_at does not move the clock")
	TimeServer.clock_set_time(&"t790_greg", 12.0 * HOUR)
	expect(absf(TimeServer.clock_get_progress(&"t790_greg", Clock.CLOCK_UNIT_DAY) - 0.5) < 0.01, "progress of the day at noon is 0.5")
	TimeServer.clock_set_time(&"t790_greg", 12.0 * HOUR + 30.0 * MINUTE)
	expect(absf(TimeServer.clock_get_progress(&"t790_greg", Clock.CLOCK_UNIT_HOUR) - 0.5) < 0.01, "progress of the hour at half past is 0.5")
	TimeServer.clock_set_time(&"t790_greg", 12.0 * HOUR + 30.0)
	expect(absf(TimeServer.clock_get_progress(&"t790_greg", Clock.CLOCK_UNIT_MINUTE) - 0.5) < 0.01, "progress of the minute at 30 s is 0.5")
	TimeServer.remove_clock(&"t790_greg")
	var calendar := ClockCalendar.new()
	calendar.hours_per_day = 20
	calendar.days_per_month = PackedInt32Array([30, 30])
	calendar.month_names = PackedStringArray(["Frostfall", "Seedmoon"])
	var elder := Clock.new()
	elder.name = &"t790_elder"
	elder.kind = Clock.CLOCK_KIND_SIMULATION
	elder.start_time = 61.0 * 20.0 * HOUR + 3.0 * HOUR
	elder.calendar = calendar
	TimeServer.add_clock(elder)
	TimeServer.clock_set_paused(&"t790_elder", true)
	var elder_date: Dictionary = TimeServer.clock_get_datetime(&"t790_elder")
	expect_equal(elder_date.year, 2, "calendar year")
	expect_equal(elder_date.month, 1, "calendar month")
	expect_equal(elder_date.day, 2, "calendar day")
	expect_equal(elder_date.hour, 3, "calendar hour")
	expect_equal(elder_date.month_name, "Frostfall", "calendar month name")
	TimeServer.remove_clock(&"t790_elder")


func _test_timers_on_clocks() -> void:
	_add_clock(&"t790_fast", Clock.CLOCK_KIND_SESSION, 0.0, 600.0)
	var info := TimerInfo.new()
	info.total_time = 300.0
	info.clock = &"t790_fast"
	expect_equal(info.clock, &"t790_fast", "TimerInfo.clock roundtrip")
	var instance := TimeServer.create_timer(info)
	var rid := instance.get_rid()
	expect_equal(TimeServer.timer_get_clock(rid), &"t790_fast", "create_timer uses TimerInfo.clock")
	var counts := {}
	instance.timeout.connect(func() -> void: _count_into(counts, "timeout"))
	instance.start()
	await _wait(0.1)
	expect(instance.is_running(), "a timer on a fast clock runs")
	TimeServer.clock_set_paused(&"t790_fast", true)
	var left := instance.get_time_left()
	await _wait(0.2)
	expect(absf(instance.get_time_left() - left) < 0.01, "a paused clock stops its timers")
	expect(instance.is_running(), "the timer stays running while its clock is paused")
	TimeServer.clock_set_paused(&"t790_fast", false)
	var ended := await _wait_until(func() -> bool: return counts.get("timeout", 0) > 0, 2.0)
	expect(ended, "the timer ends after 300 clock seconds (about 0.5 s of play)")
	TimeServer.free_rid(rid)
	var raw := TimeServer.timer_create()
	TimeServer.timer_set_total_time(raw, 100.0)
	TimeServer.timer_set_clock(raw, &"t790_fast")
	expect_equal(TimeServer.timer_get_clock(raw), &"t790_fast", "timer_set_clock")
	TimeServer.timer_set_info(raw, info, true)
	expect_equal(TimeServer.timer_get_clock(raw), &"t790_fast", "timer_set_info with include_clock keeps the clock of the info")
	TimeServer.timer_set_clock(raw, &"game")
	TimeServer.timer_set_info(raw, info, false)
	expect_equal(TimeServer.timer_get_clock(raw), &"game", "timer_set_info without include_clock keeps the timer clock")
	TimeServer.free_rid(raw)
	TimeServer.remove_clock(&"t790_fast")


func _test_timer_node_on_user_clock() -> void:
	_add_clock(&"t790_node", Clock.CLOCK_KIND_SESSION, 0.0, 600.0)
	var info := TimerInfo.new()
	info.total_time = 300.0
	info.clock = &"t790_node"
	var timer := Timer.new()
	timer.name = &"NodeTimer"
	timer.timer_info = info
	add_child(timer)
	var counts := {}
	timer.timeout.connect(func() -> void: _count_into(counts, "timeout"))
	timer.start()
	expect(timer.get_timer_rid().is_valid(), "a Timer with a user clock runs on TimeServer without the project setting")
	expect_equal(TimeServer.timer_get_clock(timer.get_timer_rid()), &"t790_node", "the Timer node uses the user clock")
	var ended := await _wait_until(func() -> bool: return counts.get("timeout", 0) > 0, 2.0)
	expect(ended, "the Timer node times out on the fast user clock")
	timer.queue_free()
	await _frames(2)
	TimeServer.remove_clock(&"t790_node")


func _test_clock_label() -> void:
	_add_clock(&"t790_label", Clock.CLOCK_KIND_SESSION, 90061.0)
	TimeServer.clock_set_paused(&"t790_label", true)
	var label := ClockLabel.new()
	expect_equal(label.format, "{dd}:{hh}:{mm}:{ss}", "ClockLabel.format default")
	expect_equal(label.refresh, Clock.CLOCK_UNIT_SECOND, "ClockLabel.refresh default")
	expect_equal(label.clock, &"", "ClockLabel.clock default")
	label.clock = &"t790_label"
	add_child(label)
	await _frames(2)
	expect_equal(label.text, "01:01:01:01", "ClockLabel shows the clock")
	label.format = "{dd}:{hh}:{mm}"
	label.refresh = Clock.CLOCK_UNIT_MINUTE
	expect_equal(label.format, "{dd}:{hh}:{mm}", "ClockLabel.format roundtrip")
	expect_equal(label.refresh, Clock.CLOCK_UNIT_MINUTE, "ClockLabel.refresh roundtrip")
	await _frames(2)
	expect_equal(label.text, "01:01:01", "ClockLabel shows the new format")
	TimeServer.clock_set_time(&"t790_label", 2.0 * HOUR)
	await _frames(2)
	expect_equal(label.text, "00:02:00", "ClockLabel follows clock_set_time")
	label.clock = &"t790_label_missing"
	await _frames(2)
	expect_equal(label.text, "", "ClockLabel of a missing clock is empty")
	label.queue_free()
	await _frames(2)
	TimeServer.remove_clock(&"t790_label")


func _test_timer_label() -> void:
	var holder := Node.new()
	holder.name = &"TimerLabelHolder"
	add_child(holder)
	var info := TimerInfo.new()
	info.total_time = 60.0
	var timer := Timer.new()
	timer.name = &"RoundTimer"
	timer.timer_info = info
	holder.add_child(timer)
	var label := TimerLabel.new()
	label.name = &"Label"
	expect_equal(label.format, "{mm}:{ss}", "TimerLabel.format default")
	expect(not label.round_up, "TimerLabel.round_up default is false")
	expect_equal(label.timer, NodePath(""), "TimerLabel.timer default is empty")
	label.timer = NodePath("../RoundTimer")
	label.round_up = true
	holder.add_child(label)
	expect_equal(label.timer, NodePath("../RoundTimer"), "TimerLabel.timer roundtrip")
	expect(label.round_up, "TimerLabel.round_up roundtrip")
	timer.start()
	await _frames(3)
	expect_equal(label.text, "01:00", "TimerLabel with round_up shows 01:00 right after the start")
	label.round_up = false
	await _frames(3)
	expect_equal(label.text, "00:59", "TimerLabel without round_up shows 00:59")
	label.format = "{m}m"
	expect_equal(label.format, "{m}m", "TimerLabel.format roundtrip")
	await _frames(3)
	expect_equal(label.text, "0m", "TimerLabel shows the new format")
	label.timer = NodePath("../Missing")
	await _frames(2)
	expect_equal(label.text, "", "TimerLabel without a Timer is empty")
	timer.stop()
	holder.queue_free()
	await _frames(2)


func _test_clock_alarm() -> void:
	_add_clock(&"t790_alarm", Clock.CLOCK_KIND_SIMULATION, MONDAY + 8.0 * HOUR + 58.0 * MINUTE, 60.0)
	var daily := ClockAlarm.new()
	expect_equal(daily.repeat, ClockAlarm.REPEAT_EVERY_DAY, "ClockAlarm.repeat default")
	expect_equal(daily.day, -1, "ClockAlarm.day default")
	expect_equal(daily.hour, -1, "ClockAlarm.hour default")
	expect_equal(daily.minute, 0, "ClockAlarm.minute default")
	expect_equal(daily.clock, &"", "ClockAlarm.clock default")
	daily.name = &"Daily"
	daily.clock = &"t790_alarm"
	daily.repeat = ClockAlarm.REPEAT_EVERY_DAY
	daily.hour = 9
	daily.minute = 0
	var once := ClockAlarm.new()
	once.name = &"Once"
	once.clock = &"t790_alarm"
	once.repeat = ClockAlarm.REPEAT_ONCE
	once.day = 5
	once.hour = 9
	once.minute = 0
	var weekly := ClockAlarm.new()
	weekly.repeat = ClockAlarm.REPEAT_EVERY_WEEK
	weekly.day = 1
	weekly.hour = 6
	weekly.minute = 30
	var monthly := ClockAlarm.new()
	monthly.repeat = ClockAlarm.REPEAT_EVERY_MONTH
	monthly.day = 15
	expect_equal(weekly.repeat, ClockAlarm.REPEAT_EVERY_WEEK, "ClockAlarm.repeat EVERY_WEEK roundtrip")
	expect_equal(weekly.day, 1, "ClockAlarm.day roundtrip")
	expect_equal(weekly.hour, 6, "ClockAlarm.hour roundtrip")
	expect_equal(weekly.minute, 30, "ClockAlarm.minute roundtrip")
	expect_equal(monthly.repeat, ClockAlarm.REPEAT_EVERY_MONTH, "ClockAlarm.repeat EVERY_MONTH roundtrip")
	monthly.free()
	weekly.free()
	var counts := {}
	daily.triggered.connect(func() -> void: _count_into(counts, "daily"))
	once.triggered.connect(func() -> void: _count_into(counts, "once"))
	add_child(daily)
	add_child(once)
	await _wait(0.5)
	expect_equal(counts.get("daily", 0), 0, "the alarm does not trigger before its time")
	var fired := await _wait_until(func() -> bool: return counts.get("daily", 0) > 0 and counts.get("once", 0) > 0, 3.0)
	expect(fired, "the alarms trigger when the clock shows 09:00")
	expect_equal(counts.get("daily", 0), 1, "the daily alarm triggers once")
	expect_equal(counts.get("once", 0), 1, "the once alarm triggers once")
	await _wait(1.0)
	expect_equal(counts.get("once", 0), 1, "the once alarm does not trigger again")
	TimeServer.clock_set_time(&"t790_alarm", MONDAY + 3.0 * DAY + 8.0 * HOUR)
	TimeServer.clock_set_time(&"t790_alarm", MONDAY + 3.0 * DAY + 9.0 * HOUR + 10.0 * MINUTE)
	await _frames(3)
	expect_equal(counts.get("daily", 0), 1, "a clock jump triggers nothing")
	daily.queue_free()
	once.queue_free()
	await _frames(2)
	TimeServer.remove_clock(&"t790_alarm")
	_add_clock(&"t790_alarm_fast", Clock.CLOCK_KIND_SIMULATION, 0.0, 3600.0)
	var hourly := ClockAlarm.new()
	hourly.name = &"Hourly"
	hourly.clock = &"t790_alarm_fast"
	hourly.repeat = ClockAlarm.REPEAT_EVERY_HOUR
	hourly.minute = 0
	hourly.triggered.connect(func() -> void: _count_into(counts, "hourly"))
	add_child(hourly)
	await _wait(2.3)
	expect(counts.get("hourly", 0) >= 2, "the hourly alarm triggers every clock hour (%d)" % counts.get("hourly", 0))
	hourly.queue_free()
	await _frames(2)
	TimeServer.remove_clock(&"t790_alarm_fast")


func _test_clock_schedule() -> void:
	var defaults := ClockSchedule.new()
	expect_equal(defaults.from_hour, 9, "ClockSchedule.from_hour default")
	expect_equal(defaults.from_minute, 0, "ClockSchedule.from_minute default")
	expect_equal(defaults.to_hour, 18, "ClockSchedule.to_hour default")
	expect_equal(defaults.to_minute, 0, "ClockSchedule.to_minute default")
	expect_equal(defaults.weekdays, 2147483647, "ClockSchedule.weekdays default is every day")
	expect_equal(defaults.effect, ClockSchedule.EFFECT_NONE, "ClockSchedule.effect default")
	expect_equal(defaults.clock, &"", "ClockSchedule.clock default")
	defaults.free()
	_add_clock(&"t790_sched", Clock.CLOCK_KIND_SIMULATION, MONDAY + 8.0 * HOUR)
	TimeServer.clock_set_paused(&"t790_sched", true)
	var shop := Node2D.new()
	shop.name = &"Shop"
	var schedule := ClockSchedule.new()
	schedule.name = &"Schedule"
	schedule.clock = &"t790_sched"
	schedule.effect = ClockSchedule.EFFECT_VISIBLE
	schedule.from_hour = 9
	schedule.from_minute = 30
	schedule.to_hour = 18
	schedule.to_minute = 0
	var counts := {}
	schedule.activated.connect(func() -> void: _count_into(counts, "activated"))
	schedule.deactivated.connect(func() -> void: _count_into(counts, "deactivated"))
	shop.add_child(schedule)
	add_child(shop)
	await _frames(2)
	expect_equal(schedule.from_minute, 30, "ClockSchedule.from_minute roundtrip")
	expect_equal(schedule.effect, ClockSchedule.EFFECT_VISIBLE, "ClockSchedule.effect roundtrip")
	expect(not schedule.is_active(), "the schedule is inactive at 08:00")
	expect(not shop.visible, "EFFECT_VISIBLE hides the parent while inactive")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 9.0 * HOUR + 15.0 * MINUTE)
	await _frames(2)
	expect(not schedule.is_active(), "the schedule is inactive at 09:15 (starts 09:30)")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 10.0 * HOUR)
	await _frames(2)
	expect(schedule.is_active(), "the schedule is active at 10:00")
	expect(shop.visible, "EFFECT_VISIBLE shows the parent while active")
	expect_equal(counts.get("activated", 0), 1, "activated is emitted once")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 18.0 * HOUR)
	await _frames(2)
	expect(not schedule.is_active(), "the end time is not included")
	expect_equal(counts.get("deactivated", 0), 1, "deactivated is emitted once")
	expect(not shop.visible, "the parent is hidden again")
	# Weekdays: bit 0 is Sunday, so Tuesday is bit 2.
	schedule.weekdays = 1 << 2
	expect_equal(schedule.weekdays, 4, "ClockSchedule.weekdays roundtrip")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 10.0 * HOUR)
	await _frames(2)
	expect(not schedule.is_active(), "Monday is not in the weekdays")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + DAY + 10.0 * HOUR)
	await _frames(2)
	expect(schedule.is_active(), "Tuesday is in the weekdays")
	# A window over midnight.
	schedule.weekdays = 2147483647
	schedule.from_hour = 22
	schedule.from_minute = 0
	schedule.to_hour = 6
	schedule.to_minute = 0
	expect_equal(schedule.to_hour, 6, "ClockSchedule.to_hour roundtrip")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 23.0 * HOUR)
	await _frames(2)
	expect(schedule.is_active(), "the window over midnight is active at 23:00")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + DAY + 5.0 * HOUR)
	await _frames(2)
	expect(schedule.is_active(), "the window over midnight is active at 05:00")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + DAY + 12.0 * HOUR)
	await _frames(2)
	expect(not schedule.is_active(), "the window over midnight is inactive at 12:00")
	shop.queue_free()
	await _frames(2)
	# EFFECT_PROCESS disables the parent.
	var worker := Node.new()
	worker.name = &"Worker"
	var process_schedule := ClockSchedule.new()
	process_schedule.name = &"Schedule"
	process_schedule.clock = &"t790_sched"
	process_schedule.effect = ClockSchedule.EFFECT_PROCESS
	worker.add_child(process_schedule)
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 8.0 * HOUR)
	add_child(worker)
	await _frames(2)
	expect_equal(worker.process_mode, Node.PROCESS_MODE_DISABLED, "EFFECT_PROCESS disables the parent while inactive")
	TimeServer.clock_set_time(&"t790_sched", MONDAY + 10.0 * HOUR)
	await _frames(2)
	expect_equal(worker.process_mode, Node.PROCESS_MODE_INHERIT, "EFFECT_PROCESS restores the process mode while active")
	worker.queue_free()
	await _frames(2)
	# Active at the start: activated is emitted once after the connection.
	var start_counts := {}
	var early := Node.new()
	early.name = &"Early"
	var early_schedule := ClockSchedule.new()
	early_schedule.name = &"Schedule"
	early_schedule.clock = &"t790_sched"
	early_schedule.activated.connect(func() -> void: _count_into(start_counts, "activated"))
	early.add_child(early_schedule)
	add_child(early)
	await _frames(3)
	expect_equal(start_counts.get("activated", 0), 1, "a schedule that is active at the start reports once")
	early.queue_free()
	await _frames(2)
	TimeServer.remove_clock(&"t790_sched")


func _test_clock_cycle() -> void:
	_add_clock(&"t790_cycle", Clock.CLOCK_KIND_SIMULATION, 6.0 * HOUR)
	TimeServer.clock_set_paused(&"t790_cycle", true)
	var scene := Node.new()
	scene.name = &"CycleScene"
	add_child(scene)
	var animation := Animation.new()
	animation.length = 2.0
	var library := AnimationLibrary.new()
	library.add_animation(&"day", animation)
	var player := AnimationPlayer.new()
	player.name = &"AnimationPlayer"
	player.add_animation_library(&"", library)
	scene.add_child(player)
	var cycle := ClockCycle.new()
	cycle.name = &"Cycle"
	expect_equal(cycle.period, Clock.CLOCK_UNIT_DAY, "ClockCycle.period default")
	expect_equal(cycle.preview_progress, 0.0, "ClockCycle.preview_progress default")
	expect_equal(cycle.clock, &"", "ClockCycle.clock default")
	expect_equal(cycle.animation, &"", "ClockCycle.animation default")
	cycle.clock = &"t790_cycle"
	cycle.animation_player = NodePath("../AnimationPlayer")
	cycle.animation = &"day"
	scene.add_child(cycle)
	expect_equal(cycle.animation_player, NodePath("../AnimationPlayer"), "ClockCycle.animation_player roundtrip")
	expect_equal(cycle.animation, &"day", "ClockCycle.animation roundtrip")
	await _frames(2)
	expect(absf(cycle.get_progress() - 0.25) < 0.01, "get_progress at 06:00 is a quarter of the day")
	expect(absf(player.current_animation_position - 0.5) < 0.05, "the animation is at a quarter of its length")
	TimeServer.clock_set_time(&"t790_cycle", 12.0 * HOUR)
	await _frames(2)
	expect(absf(cycle.get_progress() - 0.5) < 0.01, "get_progress at noon is 0.5")
	expect(absf(player.current_animation_position - 1.0) < 0.05, "the animation is at half its length")
	cycle.period = Clock.CLOCK_UNIT_HOUR
	expect_equal(cycle.period, Clock.CLOCK_UNIT_HOUR, "ClockCycle.period roundtrip")
	TimeServer.clock_set_time(&"t790_cycle", 30.0 * MINUTE)
	await _frames(2)
	expect(absf(cycle.get_progress() - 0.5) < 0.01, "get_progress with an hour period at 00:30 is 0.5")
	cycle.preview_progress = 0.75
	expect_equal(cycle.preview_progress, 0.75, "ClockCycle.preview_progress roundtrip")
	scene.queue_free()
	await _frames(2)
	TimeServer.remove_clock(&"t790_cycle")
