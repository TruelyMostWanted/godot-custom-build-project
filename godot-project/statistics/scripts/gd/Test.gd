extends FeatureTest
## Full API test of Statistics (Statistic, StatisticsServer, StatisticLabel, StatisticsView). Same tests as scripts/cs/Test.cs.
## Engine errors printed on purpose, once each: unknown id, duplicate id, increment_only.

const SAVE_PATH: String = "user://statistics_test.cfg"
const MISSING_PATH: String = "user://statistics_missing.cfg"
const AUTO_SAVE_SETTING: String = "application/achievements/auto_save"

var _changes: Array = []
var _statistics_changed_count: int = 0
var _saved_count: int = 0
var _loaded_count: int = 0


func _run_tests() -> void:
	_test_properties()
	_test_register()
	_test_queries()
	_test_set_add_reset_sync()
	_test_clamp_and_truncation()
	_test_increment_only()
	_test_step_and_state()
	_test_signals()
	_test_unregister_keeps_value()
	_test_save_load()
	_test_load_missing()
	_test_label()
	_test_view()
	_test_project_settings()
	_cleanup()


func _on_statistic_changed(id: StringName, old_value: Variant, new_value: Variant, from_sync: bool) -> void:
	_changes.append([id, old_value, new_value, from_sync])


func _on_statistics_changed() -> void:
	_statistics_changed_count += 1


func _on_saved() -> void:
	_saved_count += 1


func _on_loaded() -> void:
	_loaded_count += 1


func _test_properties() -> void:
	var stat: Statistic = Statistic.new()
	expect_equal(stat.value_type, Statistic.TYPE_INT, "value_type defaults to INT")
	expect_equal(stat.max_value, INF, "max_value defaults to INF")
	expect_equal(stat.min_value, -INF, "min_value defaults to -INF")
	expect(not stat.increment_only, "increment_only defaults to false")
	expect_equal(stat.step, 0.0, "step defaults to 0")
	stat.id = &"gd_props"
	expect_equal(stat.id, &"gd_props", "id round trip")
	stat.display_name = "Props"
	expect_equal(stat.display_name, "Props", "display_name round trip")
	stat.description = "Test"
	expect_equal(stat.description, "Test", "description round trip")
	stat.value_type = Statistic.TYPE_FLOAT
	expect_equal(stat.value_type, Statistic.TYPE_FLOAT, "value_type round trip")
	stat.default_value = 2.5
	expect_equal(stat.default_value, 2.5, "default_value round trip")
	stat.min_value = 0.0
	expect_equal(stat.min_value, 0.0, "min_value round trip")
	stat.max_value = 10.0
	expect_equal(stat.max_value, 10.0, "max_value round trip")
	stat.increment_only = true
	expect(stat.increment_only, "increment_only round trip")
	expect_equal(stat.get_typed_default(), 2.5, "get_typed_default keeps FLOAT")
	stat.value_type = Statistic.TYPE_INT
	expect_equal(stat.get_typed_default(), 2, "get_typed_default truncates to INT")


func _test_register() -> void:
	var stat: Statistic = Statistic.new()
	stat.id = &"gd_register"
	expect_equal(StatisticsServer.register_statistic(stat), OK, "register returns OK")
	expect_equal(StatisticsServer.register_statistic(stat), OK, "the same object again is OK")
	var other: Statistic = Statistic.new()
	other.id = &"gd_register"
	expect_equal(StatisticsServer.register_statistic(other), ERR_ALREADY_EXISTS, "another object with the same id fails")


func _test_queries() -> void:
	expect(StatisticsServer.has_statistic(&"gd_register"), "has_statistic is true")
	expect(not StatisticsServer.has_statistic(&"gd_missing"), "has_statistic is false for an unknown id")
	var found: Statistic = StatisticsServer.get_statistic(&"gd_register")
	expect(found.id == &"gd_register", "get_statistic returns the registered statistic")
	var ids: Array[StringName] = StatisticsServer.get_statistic_ids()
	expect(ids.has(&"gd_register"), "get_statistic_ids lists the id")


func _test_set_add_reset_sync() -> void:
	expect_equal(StatisticsServer.set_value(&"gd_register", 3), OK, "set_value returns OK")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 3, "get_value returns the value")
	expect_equal(StatisticsServer.add_value(&"gd_register"), OK, "add_value returns OK")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 4, "add_value default amount is 1")
	StatisticsServer.add_value(&"gd_register", 2)
	expect_equal(StatisticsServer.get_value(&"gd_register"), 6, "add_value with amount 2")
	expect_equal(StatisticsServer.reset_value(&"gd_register"), OK, "reset_value returns OK")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 0, "reset_value goes back to the default")
	StatisticsServer.set_value(&"gd_register", 5)
	expect_equal(StatisticsServer.sync_value(&"gd_register", 7), OK, "sync_value returns OK")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 7, "sync_value sets the value")
	expect_equal(StatisticsServer.subtract_value(&"gd_register", 2), OK, "subtract_value returns OK")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 5, "subtract_value with amount 2")
	StatisticsServer.subtract_value(&"gd_register")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 4, "subtract_value default amount is 1")
	StatisticsServer.raise_value(&"gd_register", 3)
	expect_equal(StatisticsServer.get_value(&"gd_register"), 4, "raise_value keeps a higher value")
	StatisticsServer.raise_value(&"gd_register", 9)
	expect_equal(StatisticsServer.get_value(&"gd_register"), 9, "raise_value sets a higher value")
	StatisticsServer.lower_value(&"gd_register", 12)
	expect_equal(StatisticsServer.get_value(&"gd_register"), 9, "lower_value keeps a lower value")
	StatisticsServer.lower_value(&"gd_register", 2)
	expect_equal(StatisticsServer.get_value(&"gd_register"), 2, "lower_value sets a lower value")
	expect_equal(StatisticsServer.set_value(&"gd_unknown", 1), ERR_DOES_NOT_EXIST, "an unknown id fails")


func _test_clamp_and_truncation() -> void:
	var clamped: Statistic = Statistic.new()
	clamped.id = &"gd_clamped"
	clamped.min_value = 0.0
	clamped.max_value = 10.0
	StatisticsServer.register_statistic(clamped)
	StatisticsServer.set_value(&"gd_clamped", 50)
	expect_equal(StatisticsServer.get_value(&"gd_clamped"), 10, "set_value clamps to max_value")
	StatisticsServer.set_value(&"gd_clamped", -5)
	expect_equal(StatisticsServer.get_value(&"gd_clamped"), 0, "set_value clamps to min_value")
	var counter: Statistic = Statistic.new()
	counter.id = &"gd_truncated"
	StatisticsServer.register_statistic(counter)
	StatisticsServer.add_value(&"gd_truncated", 2.7)
	expect_equal(StatisticsServer.get_value(&"gd_truncated"), 2, "a FLOAT amount truncates on an INT statistic")
	var float_stat: Statistic = Statistic.new()
	float_stat.id = &"gd_float"
	float_stat.value_type = Statistic.TYPE_FLOAT
	StatisticsServer.register_statistic(float_stat)
	StatisticsServer.set_value(&"gd_float", 2.5)
	expect_equal(StatisticsServer.get_value(&"gd_float"), 2.5, "a FLOAT statistic keeps the fraction")


func _test_increment_only() -> void:
	var xp: Statistic = Statistic.new()
	xp.id = &"gd_xp"
	xp.increment_only = true
	StatisticsServer.register_statistic(xp)
	StatisticsServer.set_value(&"gd_xp", 5)
	expect_equal(StatisticsServer.set_value(&"gd_xp", 3), ERR_INVALID_PARAMETER, "increment_only refuses a lower value")
	expect_equal(StatisticsServer.get_value(&"gd_xp"), 5, "the value stays after a refused value")
	expect_equal(StatisticsServer.set_value(&"gd_xp", 8), OK, "increment_only accepts a higher value")
	expect_equal(StatisticsServer.sync_value(&"gd_xp", 1), OK, "sync_value ignores increment_only")
	expect_equal(StatisticsServer.get_value(&"gd_xp"), 1, "sync_value sets a lower value")
	expect_equal(StatisticsServer.reset_value(&"gd_xp"), OK, "reset_value ignores increment_only")
	expect_equal(StatisticsServer.get_value(&"gd_xp"), 0, "reset_value sets the default")


func _test_step_and_state() -> void:
	var stack: Statistic = Statistic.new()
	stack.id = &"gd_stack"
	stack.step = 5.0
	StatisticsServer.register_statistic(stack)
	StatisticsServer.set_value(&"gd_stack", 12)
	expect_equal(StatisticsServer.get_value(&"gd_stack"), 10, "step rounds down to a multiple")
	StatisticsServer.set_value(&"gd_stack", 13)
	expect_equal(StatisticsServer.get_value(&"gd_stack"), 15, "step rounds up to a multiple")
	var price: Statistic = Statistic.new()
	price.id = &"gd_price"
	price.value_type = Statistic.TYPE_FLOAT
	price.step = 0.25
	StatisticsServer.register_statistic(price)
	StatisticsServer.set_value(&"gd_price", 1.1)
	expect_equal(StatisticsServer.get_value(&"gd_price"), 1.0, "a FLOAT step rounds the value")
	var state: StatisticState = StatisticsServer.get_state(&"gd_stack")
	expect_equal(state.id, &"gd_stack", "state id")
	expect_equal(state.value, 15, "state value")
	expect(state.changed_time > 0, "state changed_time is set after a change")
	expect(not state.from_sync, "state from_sync is false after set_value")
	StatisticsServer.sync_value(&"gd_stack", 20)
	expect_equal(state.value, 15, "a state is a copy")
	expect(StatisticsServer.get_state(&"gd_stack").from_sync, "state from_sync is true after sync_value")
	var states: Array[StatisticState] = StatisticsServer.get_states()
	expect(states.size() >= 2, "get_states lists the registered statistics")


func _test_signals() -> void:
	StatisticsServer.set_value(&"gd_register", 0)
	StatisticsServer.statistic_changed.connect(_on_statistic_changed)
	_changes.clear()
	StatisticsServer.set_value(&"gd_register", 4)
	StatisticsServer.sync_value(&"gd_register", 9)
	StatisticsServer.set_value(&"gd_register", 9)
	expect_equal(_changes.size(), 2, "no signal for an unchanged value")
	expect_equal(_changes[0], [&"gd_register", 0, 4, false], "statistic_changed of set_value")
	expect_equal(_changes[1], [&"gd_register", 4, 9, true], "statistic_changed of sync_value has from_sync true")
	StatisticsServer.statistic_changed.disconnect(_on_statistic_changed)
	StatisticsServer.statistics_changed.connect(_on_statistics_changed)
	_statistics_changed_count = 0
	var temp: Statistic = Statistic.new()
	temp.id = &"gd_temp"
	StatisticsServer.register_statistic(temp)
	expect_equal(_statistics_changed_count, 1, "statistics_changed on register")
	StatisticsServer.unregister_statistic(&"gd_temp")
	expect_equal(_statistics_changed_count, 2, "statistics_changed on unregister")


func _test_unregister_keeps_value() -> void:
	var keep: Statistic = Statistic.new()
	keep.id = &"gd_keep"
	StatisticsServer.register_statistic(keep)
	StatisticsServer.set_value(&"gd_keep", 42)
	expect_equal(StatisticsServer.unregister_statistic(&"gd_keep"), OK, "unregister_statistic returns OK")
	expect(not StatisticsServer.has_statistic(&"gd_keep"), "the id is gone after unregister")
	var again: Statistic = Statistic.new()
	again.id = &"gd_keep"
	StatisticsServer.register_statistic(again)
	expect_equal(StatisticsServer.get_value(&"gd_keep"), 42, "the value is applied again on registration")


func _test_save_load() -> void:
	StatisticsServer.save_path = SAVE_PATH
	StatisticsServer.saved.connect(_on_saved)
	StatisticsServer.loaded.connect(_on_loaded)
	StatisticsServer.set_value(&"gd_register", 12)
	StatisticsServer.set_value(&"gd_float", 3.25)
	expect(StatisticsServer.is_dirty(), "is_dirty is true after a change")
	var file: ConfigFile = ConfigFile.new()
	file.set_value("other", "kept", "yes")
	file.save(SAVE_PATH)
	expect_equal(StatisticsServer.save(), OK, "save returns OK")
	expect(not StatisticsServer.is_dirty(), "save clears is_dirty")
	expect_equal(_saved_count, 1, "saved is emitted")
	var check: ConfigFile = ConfigFile.new()
	expect_equal(check.load(SAVE_PATH), OK, "the save file is a ConfigFile")
	expect(check.has_section_key("statistics", "gd_register"), "gd_register is a key of section statistics")
	expect_equal(check.get_value("statistics", "gd_register"), 12, "saved int value")
	expect_equal(check.get_value("statistics", "gd_float"), 3.25, "saved float value")
	expect_equal(check.get_value("other", "kept"), "yes", "the other section is kept")
	StatisticsServer.set_value(&"gd_register", 0)
	expect_equal(StatisticsServer.load(), OK, "load returns OK")
	expect_equal(_loaded_count, 1, "loaded is emitted")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 12, "load restores the int value")
	expect_equal(StatisticsServer.get_value(&"gd_float"), 3.25, "load restores the float value")


func _test_load_missing() -> void:
	StatisticsServer.save_path = MISSING_PATH
	StatisticsServer.set_value(&"gd_register", 5)
	expect_equal(StatisticsServer.load(), ERR_FILE_NOT_FOUND, "load of a missing file returns ERR_FILE_NOT_FOUND")
	expect_equal(StatisticsServer.get_value(&"gd_register"), 0, "load of a missing file resets to the defaults")
	expect_equal(_loaded_count, 2, "loaded is emitted for a missing file")
	StatisticsServer.save_path = SAVE_PATH


func _test_label() -> void:
	var stat: Statistic = Statistic.new()
	stat.id = &"gd_label"
	stat.display_name = "Name"
	StatisticsServer.register_statistic(stat)
	StatisticsServer.set_value(&"gd_label", 3)
	var label: StatisticLabel = StatisticLabel.new()
	add_child(label)
	label.statistic = &"gd_label"
	expect_equal(label.text, "Name: 3", "label text with the default format")
	label.format = "{value}"
	expect_equal(label.text, "3", "label format {value}")
	StatisticsServer.set_value(&"gd_label", 4)
	expect_equal(label.text, "4", "label updates on statistic_changed")
	remove_child(label)
	label.free()


func _test_view() -> void:
	var view: StatisticsView = StatisticsView.new()
	add_child(view)
	var table: Variant = view.get_table()
	var ids: Array[StringName] = StatisticsServer.get_statistic_ids()
	expect_equal(table.get_row_count(), ids.size(), "one row per registered statistic")
	var row: int = ids.find(&"gd_label")
	expect_equal(str(table.get_cell(row, 1)), "4", "the value cell shows the value")
	remove_child(view)
	view.free()


func _test_project_settings() -> void:
	expect_equal(ProjectSettings.get_setting("application/achievements/save_path"), "user://achievements.cfg", "save_path defaults to user://achievements.cfg")
	expect_equal(ProjectSettings.get_setting(AUTO_SAVE_SETTING), 0, "auto_save defaults to On Unlock")
	expect_equal(ProjectSettings.get_setting("application/achievements/auto_save_interval"), 60.0, "auto_save_interval defaults to 60")
	ProjectSettings.set_setting(AUTO_SAVE_SETTING, StatisticsServer.AUTO_SAVE_INTERVAL)
	expect_equal(ProjectSettings.get_setting(AUTO_SAVE_SETTING), 1, "auto_save can be set to Interval")
	ProjectSettings.set_setting(AUTO_SAVE_SETTING, StatisticsServer.AUTO_SAVE_ON_UNLOCK)


func _cleanup() -> void:
	StatisticsServer.saved.disconnect(_on_saved)
	StatisticsServer.loaded.disconnect(_on_loaded)
	StatisticsServer.statistics_changed.disconnect(_on_statistics_changed)
	var ids: Array[StringName] = StatisticsServer.get_statistic_ids()
	for id: StringName in ids:
		if String(id).begins_with("gd_"):
			StatisticsServer.unregister_statistic(id)
	StatisticsServer.save_path = ""
	# Loads the player file again: the kept values of the unregistered ids are dropped, so quitting saves nothing of the test.
	StatisticsServer.load()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
