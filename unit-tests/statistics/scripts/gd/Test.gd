extends FeatureTest
## Full API test of Statistics (Statistic, StatisticsServer, StatisticLabel, StatisticsView). Same tests as scripts/cs/Test.cs. Data table: a doubled id and a bad condition text print an error.
## Engine errors printed on purpose, once each: unknown id, duplicate Statistics id, null Statistics, unknown unload, increment_only.

const SAVE_PATH: String = "user://statistics_test.cfg"
const MISSING_PATH: String = "user://statistics_missing.cfg"
const JSON_PATH: String = "user://statistics_test.json"
const AUTO_SAVE_SETTING: String = "analytics/statistics/auto_save"

var _changes: Array = []
var _loaded_ids: Array = []
var _unloaded_ids: Array = []
var _game: Statistics = Statistics.new()
var _saved_count: int = 0
var _loaded_count: int = 0


func _run_tests() -> void:
	_test_properties()
	_test_add_statistics()
	_test_queries()
	_test_set_add_reset_sync()
	_test_clamp_and_truncation()
	_test_increment_only()
	_test_step_and_state()
	_test_signals()
	_test_unload_keeps_value()
	_test_prefix()
	_test_priority()
	_test_json()
	_test_save_load()
	_test_load_missing()
	_test_label()
	_test_view()
	_test_data_table()
	_test_project_settings()
	_cleanup()


func _on_statistic_changed(id: StringName, old_value: Variant, new_value: Variant, from_sync: bool) -> void:
	_changes.append([id, old_value, new_value, from_sync])


func _on_statistics_loaded(id: StringName) -> void:
	_loaded_ids.append(id)


func _on_statistics_unloaded(id: StringName) -> void:
	_unloaded_ids.append(id)


# Adds a statistic to the shared game Statistics (empty id) and loads it again.
func _register(stat: Statistic) -> Error:
	_game.entries.append(stat)
	if StatisticsServer.has_statistics(&""):
		StatisticsServer.unload_statistics(&"")
	return StatisticsServer.add_statistics(_game)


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


func _test_add_statistics() -> void:
	var entry: Statistic = Statistic.new()
	entry.id = &"kills"
	var pack: Statistics = Statistics.new()
	pack.id = &"gd_pack"
	pack.entries.append(entry)
	expect_equal(StatisticsServer.add_statistics(pack), OK, "add_statistics returns OK")
	expect_equal(StatisticsServer.add_statistics(pack), ERR_ALREADY_EXISTS, "the same Statistics id again fails")
	var twin: Statistics = Statistics.new()
	twin.id = &"gd_pack"
	expect_equal(StatisticsServer.add_statistics(twin), ERR_ALREADY_EXISTS, "another Statistics with the same id fails")
	expect_equal(StatisticsServer.add_statistics(null), ERR_INVALID_PARAMETER, "null is an invalid parameter")
	expect(StatisticsServer.has_statistics(&"gd_pack"), "has_statistics is true")
	expect(not StatisticsServer.has_statistics(&"gd_nothing"), "has_statistics is false for an unknown id")
	expect(StatisticsServer.get_statistics(&"gd_pack") == pack, "get_statistics returns the added resource")
	expect(StatisticsServer.get_loaded_ids().has(&"gd_pack"), "get_loaded_ids lists the id")
	expect_equal(StatisticsServer.unload_statistics(&"gd_pack"), OK, "unload_statistics returns OK")
	expect(not StatisticsServer.has_statistics(&"gd_pack"), "the Statistics id is gone after unload")
	expect_equal(StatisticsServer.unload_statistics(&"gd_pack"), ERR_DOES_NOT_EXIST, "unload of an unknown id fails")
	var stat: Statistic = Statistic.new()
	stat.id = &"gd_register"
	expect_equal(_register(stat), OK, "add_statistics of the shared game Statistics returns OK")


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
	_register(clamped)
	StatisticsServer.set_value(&"gd_clamped", 50)
	expect_equal(StatisticsServer.get_value(&"gd_clamped"), 10, "set_value clamps to max_value")
	StatisticsServer.set_value(&"gd_clamped", -5)
	expect_equal(StatisticsServer.get_value(&"gd_clamped"), 0, "set_value clamps to min_value")
	var counter: Statistic = Statistic.new()
	counter.id = &"gd_truncated"
	_register(counter)
	StatisticsServer.add_value(&"gd_truncated", 2.7)
	expect_equal(StatisticsServer.get_value(&"gd_truncated"), 2, "a FLOAT amount truncates on an INT statistic")
	var float_stat: Statistic = Statistic.new()
	float_stat.id = &"gd_float"
	float_stat.value_type = Statistic.TYPE_FLOAT
	_register(float_stat)
	StatisticsServer.set_value(&"gd_float", 2.5)
	expect_equal(StatisticsServer.get_value(&"gd_float"), 2.5, "a FLOAT statistic keeps the fraction")


func _test_increment_only() -> void:
	var xp: Statistic = Statistic.new()
	xp.id = &"gd_xp"
	xp.increment_only = true
	_register(xp)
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
	_register(stack)
	StatisticsServer.set_value(&"gd_stack", 12)
	expect_equal(StatisticsServer.get_value(&"gd_stack"), 10, "step rounds down to a multiple")
	StatisticsServer.set_value(&"gd_stack", 13)
	expect_equal(StatisticsServer.get_value(&"gd_stack"), 15, "step rounds up to a multiple")
	var price: Statistic = Statistic.new()
	price.id = &"gd_price"
	price.value_type = Statistic.TYPE_FLOAT
	price.step = 0.25
	_register(price)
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
	StatisticsServer.statistics_loaded.connect(_on_statistics_loaded)
	StatisticsServer.statistics_unloaded.connect(_on_statistics_unloaded)
	_loaded_ids.clear()
	_unloaded_ids.clear()
	var temp: Statistic = Statistic.new()
	temp.id = &"gd_temp"
	var temp_set: Statistics = Statistics.new()
	temp_set.id = &"gd_temp_set"
	temp_set.entries.append(temp)
	StatisticsServer.add_statistics(temp_set)
	expect_equal(_loaded_ids, [&"gd_temp_set"], "statistics_loaded on add_statistics")
	StatisticsServer.unload_statistics(&"gd_temp_set")
	expect_equal(_unloaded_ids, [&"gd_temp_set"], "statistics_unloaded on unload_statistics")
	StatisticsServer.statistics_loaded.disconnect(_on_statistics_loaded)
	StatisticsServer.statistics_unloaded.disconnect(_on_statistics_unloaded)


func _test_unload_keeps_value() -> void:
	var keep: Statistic = Statistic.new()
	keep.id = &"keep"
	var keep_set: Statistics = Statistics.new()
	keep_set.id = &"gd_keep"
	keep_set.entries.append(keep)
	StatisticsServer.add_statistics(keep_set)
	StatisticsServer.set_value(&"gd_keep/keep", 42)
	expect_equal(StatisticsServer.unload_statistics(&"gd_keep"), OK, "unload_statistics returns OK")
	expect(not StatisticsServer.has_statistic(&"gd_keep/keep"), "the statistic id is gone after unload")
	StatisticsServer.add_statistics(keep_set)
	expect_equal(StatisticsServer.get_value(&"gd_keep/keep"), 42, "the value is applied again on add_statistics")


func _test_prefix() -> void:
	var kills: Statistic = Statistic.new()
	kills.id = &"kills"
	var pack: Statistics = Statistics.new()
	pack.id = &"gd_prefix"
	pack.entries.append(kills)
	expect_equal(pack.get_prefixed_id(&"kills"), &"gd_prefix/kills", "get_prefixed_id adds the Statistics id")
	StatisticsServer.add_statistics(pack)
	expect(StatisticsServer.has_statistic(&"gd_prefix/kills"), "the entry id is prefixed with the Statistics id")
	expect(not StatisticsServer.has_statistic(&"kills"), "the unprefixed id is not registered")
	expect_equal(StatisticsServer.add_value(&"gd_prefix/kills"), OK, "a prefixed statistic can be changed")
	var plain: Statistics = Statistics.new()
	expect_equal(plain.get_prefixed_id(&"kills"), &"kills", "an empty Statistics id adds no prefix")


func _test_priority() -> void:
	var low: Statistic = Statistic.new()
	low.id = &"x"
	low.display_name = "low"
	var low_set: Statistics = Statistics.new()
	low_set.id = &"gd_a"
	low_set.entries.append(low)
	StatisticsServer.add_statistics(low_set)
	# The shared game Statistics owns the empty id: swap it for the high priority one.
	StatisticsServer.unload_statistics(&"")
	var high: Statistic = Statistic.new()
	high.id = &"gd_a/x"
	high.display_name = "high"
	var high_set: Statistics = Statistics.new()
	high_set.priority = 3
	high_set.entries.append(high)
	StatisticsServer.add_statistics(high_set)
	expect_equal(StatisticsServer.get_statistic(&"gd_a/x").display_name, "high", "the higher priority wins on equal ids")
	StatisticsServer.unload_statistics(&"")
	expect_equal(StatisticsServer.get_statistic(&"gd_a/x").display_name, "low", "the lower priority is back after unloading the higher")
	StatisticsServer.add_statistics(_game)


func _test_json() -> void:
	var level: Statistic = Statistic.new()
	level.id = &"level"
	level.max_value = 9.0
	level.increment_only = true
	var source: Statistics = Statistics.new()
	source.id = &"gd_json"
	source.priority = 2
	source.entries.append(level)
	var text: String = source.to_json()
	var copy: Statistics = Statistics.new()
	expect_equal(copy.parse_json(text), OK, "parse_json returns OK")
	expect_equal(copy.id, &"gd_json", "json round trip keeps the id")
	expect_equal(copy.priority, 2, "json round trip keeps the priority")
	expect_equal(copy.entries.size(), 1, "json round trip keeps the entries")
	expect_equal(copy.entries[0].id, &"level", "json round trip keeps the entry id")
	expect_equal(copy.entries[0].max_value, 9.0, "json round trip keeps max_value")
	expect(copy.entries[0].increment_only, "json round trip keeps increment_only")
	var file: FileAccess = FileAccess.open(JSON_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	expect_equal(StatisticsServer.load_statistics(JSON_PATH), OK, "load_statistics loads a .json file")
	expect(StatisticsServer.has_statistic(&"gd_json/level"), "the json entry is registered with the prefix")
	expect_equal(StatisticsServer.load_statistics(JSON_PATH), ERR_ALREADY_EXISTS, "the same Statistics id cannot be loaded twice")
	DirAccess.remove_absolute(JSON_PATH)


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
	expect(not check.has_section("other"), "the file is written whole: no other section")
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
	_register(stat)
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


func _test_data_table() -> void:
	var source: Statistics = Statistics.new()
	var kills: Statistic = Statistic.new()
	kills.id = &"kills"
	kills.display_name = "Kills"
	kills.min_value = 0.0
	kills.increment_only = true
	var distance: Statistic = Statistic.new()
	distance.id = &"distance"
	distance.value_type = Statistic.TYPE_FLOAT
	distance.max_value = 100.5
	source.entries = [kills, distance]
	var table: DataTable = source.to_data_table()
	expect_equal(table.get_row_count(), 2, "to_data_table has one row per statistic")
	expect_equal(table.get_cell(1, table.find_column("value_type")), "float", "value_type is shown by name")
	expect(not table.has_cell(0, table.find_column("max_value")), "an open limit has no cell")
	var target: Statistics = Statistics.new()
	expect_equal(target.set_from_data_table(table), OK, "set_from_data_table accepts its own table")
	expect_equal(target.to_json(), source.to_json(), "the round trip loses nothing")
	table.set_cell(0, table.find_column("display_name"), "Enemies")
	expect_equal(target.set_from_data_table(table), OK, "an edited table is accepted")
	expect_equal(target.entries[0].display_name, "Enemies", "the edit arrives in the entry")
	table.add_row()
	table.set_cell(2, table.find_column("id"), "kills")
	expect_equal(target.set_from_data_table(table), ERR_INVALID_DATA, "a doubled id is refused")
	expect_equal(target.entries.size(), 2, "a refused table changes nothing")


func _test_project_settings() -> void:
	expect_equal(ProjectSettings.get_setting("analytics/statistics/enabled"), false, "enabled defaults to false")
	expect_equal(ProjectSettings.get_setting("analytics/statistics/definitions"), "", "definitions defaults to empty")
	expect_equal(ProjectSettings.get_setting("analytics/statistics/values"), "user://statistics.cfg", "values defaults to user://statistics.cfg")
	expect_equal(ProjectSettings.get_setting(AUTO_SAVE_SETTING), 0, "auto_save defaults to On Unlock")
	expect_equal(ProjectSettings.get_setting("analytics/statistics/auto_save_interval"), 60.0, "auto_save_interval defaults to 60")
	expect_equal(ProjectSettings.get_setting("analytics/statistics/auto_load_packs"), false, "auto_load_packs defaults to false")
	ProjectSettings.set_setting(AUTO_SAVE_SETTING, StatisticsServer.AUTO_SAVE_INTERVAL)
	expect_equal(ProjectSettings.get_setting(AUTO_SAVE_SETTING), 1, "auto_save can be set to Interval")
	ProjectSettings.set_setting(AUTO_SAVE_SETTING, StatisticsServer.AUTO_SAVE_ON_UNLOCK)


func _cleanup() -> void:
	StatisticsServer.saved.disconnect(_on_saved)
	StatisticsServer.loaded.disconnect(_on_loaded)
	for id: StringName in StatisticsServer.get_loaded_ids():
		StatisticsServer.unload_statistics(id)
	StatisticsServer.save_path = ""
	# Loads the player file again: the kept values of the unloaded ids are dropped, so quitting saves nothing of the test.
	StatisticsServer.load()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
