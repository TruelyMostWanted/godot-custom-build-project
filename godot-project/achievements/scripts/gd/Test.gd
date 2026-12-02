extends FeatureTest
## Full API test of Achievements (AchievementCondition, Achievement, AchievementCatalog, AchievementState,
## AchievementsServer, AchievementItem, AchievementProgressBar, AchievementView, AchievementPopup).
## Same tests as scripts/cs/Test.cs. Engine errors printed on purpose, once each: unknown achievement, duplicate catalog id.

const SAVE_PATH: String = "user://achievements_test.cfg"
const TRES_PATH: String = "user://achievements_test.tres"
const JSON_PATH: String = "user://achievements_test.json"

var _unlocks: Array = []
var _progress_count: int = 0
var _reset_ids: Array = []
var _loaded_catalogs: Array = []
var _unloaded_catalogs: Array = []
var _saved_count: int = 0
var _loaded_count: int = 0


func _run_tests() -> void:
	StatisticsServer.save_path = SAVE_PATH
	_connect_signals()
	_test_condition()
	_test_achievement_properties()
	_test_catalog()
	_test_add_and_queries()
	_test_unlock_and_progress()
	_test_sync_and_reset()
	_test_state()
	_test_errors()
	_test_save_load()
	_test_load_catalog_files()
	_test_progress_bar()
	_test_item()
	_test_view()
	_test_popup()
	await _test_popup_fit()
	_test_project_settings()
	_cleanup()


func _connect_signals() -> void:
	AchievementsServer.achievement_unlocked.connect(_on_achievement_unlocked)
	AchievementsServer.achievement_progress_changed.connect(_on_progress_changed)
	AchievementsServer.achievement_reset.connect(_on_reset)
	AchievementsServer.catalog_loaded.connect(_on_catalog_loaded)
	AchievementsServer.catalog_unloaded.connect(_on_catalog_unloaded)
	AchievementsServer.saved.connect(_on_saved)
	AchievementsServer.loaded.connect(_on_loaded)


func _on_achievement_unlocked(id: StringName, from_sync: bool) -> void:
	_unlocks.append([id, from_sync])


func _on_progress_changed(_id: StringName) -> void:
	_progress_count += 1


func _on_reset(id: StringName) -> void:
	_reset_ids.append(id)


func _on_catalog_loaded(id: StringName) -> void:
	_loaded_catalogs.append(id)


func _on_catalog_unloaded(id: StringName) -> void:
	_unloaded_catalogs.append(id)


func _on_saved() -> void:
	_saved_count += 1


func _on_loaded() -> void:
	_loaded_count += 1


func _make_condition(statistic: StringName, compare: AchievementCondition.Comparison, value: float) -> AchievementCondition:
	var condition: AchievementCondition = AchievementCondition.new()
	condition.statistic = statistic
	condition.compare = compare
	condition.value = value
	return condition


## Catalog "gd": statistic "kills", achievements "first" (kills >= 1) and "hundred" (kills >= 100, hidden, category Combat).
func _make_catalog(id: StringName) -> AchievementCatalog:
	var kills: Statistic = Statistic.new()
	kills.id = &"kills"
	var first: Achievement = Achievement.new()
	first.id = &"first"
	first.display_name = "First"
	first.conditions = [_make_condition(&"kills", AchievementCondition.GREATER_EQUAL, 1)]
	var hundred: Achievement = Achievement.new()
	hundred.id = &"hundred"
	hundred.display_name = "Hundred"
	hundred.hidden = true
	hundred.category = "Combat"
	hundred.conditions = [_make_condition(&"kills", AchievementCondition.GREATER_EQUAL, 100)]
	var catalog: AchievementCatalog = AchievementCatalog.new()
	catalog.id = id
	catalog.statistics = [kills]
	catalog.achievements = [first, hundred]
	return catalog


func _test_condition() -> void:
	var condition: AchievementCondition = AchievementCondition.new()
	expect_equal(condition.compare, AchievementCondition.GREATER_EQUAL, "compare defaults to GREATER_EQUAL")
	expect_equal(condition.value, 0.0, "value defaults to 0")
	condition.statistic = &"kills"
	expect_equal(condition.statistic, &"kills", "statistic round trip")
	condition.value = 5
	expect(condition.is_met(5), "GREATER_EQUAL 5 is met by 5")
	expect(not condition.is_met(4), "GREATER_EQUAL 5 is not met by 4")
	condition.compare = AchievementCondition.EQUAL
	expect(condition.is_met(5), "EQUAL is met")
	condition.compare = AchievementCondition.NOT_EQUAL
	expect(condition.is_met(4), "NOT_EQUAL is met")
	condition.compare = AchievementCondition.LESS_THAN
	expect(condition.is_met(4), "LESS_THAN is met")
	condition.compare = AchievementCondition.LESS_EQUAL
	expect(condition.is_met(5), "LESS_EQUAL is met")
	condition.compare = AchievementCondition.GREATER_THAN
	expect(not condition.is_met(5), "GREATER_THAN is not met by the same value")


func _test_achievement_properties() -> void:
	var achievement: Achievement = Achievement.new()
	expect_equal(achievement.hidden_text, "???", "hidden_text defaults to ???")
	expect_equal(achievement.match_mode, Achievement.MATCH_ALL, "match_mode defaults to ALL")
	expect(not achievement.hidden, "hidden defaults to false")
	achievement.id = &"props"
	expect_equal(achievement.id, &"props", "id round trip")
	achievement.display_name = "Props"
	expect_equal(achievement.display_name, "Props", "display_name round trip")
	achievement.description = "Text"
	expect_equal(achievement.description, "Text", "description round trip")
	achievement.category = "Misc"
	expect_equal(achievement.category, "Misc", "category round trip")
	achievement.order = 3
	expect_equal(achievement.order, 3, "order round trip")
	achievement.match_mode = Achievement.MATCH_ANY
	expect_equal(achievement.match_mode, Achievement.MATCH_ANY, "match_mode round trip")
	var icon: PlaceholderTexture2D = PlaceholderTexture2D.new()
	achievement.icon = icon
	expect_equal(achievement.icon, icon, "icon round trip")
	achievement.icon_locked = icon
	expect_equal(achievement.icon_locked, icon, "icon_locked round trip")


func _test_catalog() -> void:
	var catalog: AchievementCatalog = _make_catalog(&"gd")
	expect_equal(catalog.priority, 0, "priority defaults to 0")
	catalog.priority = 2
	expect_equal(catalog.get_prefixed_id(&"first"), &"gd/first", "get_prefixed_id adds the catalog id")
	var copy: AchievementCatalog = AchievementCatalog.new()
	expect_equal(copy.parse_json(catalog.to_json()), OK, "parse_json reads to_json")
	expect_equal(copy.id, &"gd", "json keeps the id")
	expect_equal(copy.priority, 2, "json keeps the priority")
	expect_equal(copy.statistics.size(), 1, "json keeps the statistics")
	expect_equal(copy.achievements.size(), 2, "json keeps the achievements")
	var hundred: Achievement = copy.achievements[1]
	expect(hundred.hidden, "json keeps hidden")
	expect_equal(hundred.category, "Combat", "json keeps category")
	var condition: AchievementCondition = hundred.conditions[0]
	expect_equal(condition.value, 100.0, "json keeps the condition value")


func _test_add_and_queries() -> void:
	expect_equal(AchievementsServer.add_catalog(_make_catalog(&"gd")), OK, "add_catalog returns OK")
	expect(_loaded_catalogs.has(&"gd"), "catalog_loaded is emitted")
	expect(AchievementsServer.has_catalog(&"gd"), "has_catalog is true")
	expect(AchievementsServer.get_catalog(&"gd") != null, "get_catalog returns the catalog")
	expect(AchievementsServer.get_catalog_ids().has(&"gd"), "get_catalog_ids lists it")
	expect(AchievementsServer.has_achievement(&"gd/first"), "achievement ids get the catalog prefix")
	expect_equal(AchievementsServer.get_achievement(&"gd/first").display_name, "First", "get_achievement returns the definition")
	expect(AchievementsServer.get_achievement_ids().has(&"gd/hundred"), "get_achievement_ids lists it")
	expect(StatisticsServer.has_statistic(&"gd/kills"), "the catalog statistic is registered with the prefix")


func _test_unlock_and_progress() -> void:
	expect(not AchievementsServer.is_unlocked(&"gd/first"), "locked at the start")
	StatisticsServer.add_value(&"gd/kills", 1)
	expect(AchievementsServer.is_unlocked(&"gd/first"), "a statistic change unlocks")
	expect(_unlocks.has([&"gd/first", false]), "achievement_unlocked is emitted with from_sync false")
	expect(AchievementsServer.get_unlock_time(&"gd/first") > 0, "get_unlock_time is a Unix time")
	expect(_progress_count > 0, "achievement_progress_changed is emitted for the locked one")
	StatisticsServer.add_value(&"gd/kills", 49)
	var progress: PackedFloat64Array = AchievementsServer.get_condition_progress(&"gd/hundred", 0)
	expect_equal(progress[0], 50.0, "condition progress current")
	expect_equal(progress[1], 100.0, "condition progress goal")
	expect_equal(AchievementsServer.get_progress(&"gd/hundred"), 0.0, "no condition met yet")
	expect_equal(AchievementsServer.get_progress(&"gd/first"), 1.0, "unlocked is 1")
	var count: int = _unlocks.size()
	expect_equal(AchievementsServer.unlock(&"gd/first"), OK, "unlock of an unlocked one is OK")
	expect_equal(_unlocks.size(), count, "no second signal")


func _test_sync_and_reset() -> void:
	expect_equal(AchievementsServer.sync_unlock(&"gd/hundred", 1700000000), OK, "sync_unlock returns OK")
	expect(_unlocks.has([&"gd/hundred", true]), "sync_unlock signals from_sync true")
	expect_equal(AchievementsServer.get_unlock_time(&"gd/hundred"), 1700000000, "sync_unlock keeps the store time")
	expect_equal(AchievementsServer.reset(&"gd/hundred"), OK, "reset returns OK")
	expect(_reset_ids.has(&"gd/hundred"), "achievement_reset is emitted")
	expect(not AchievementsServer.is_unlocked(&"gd/hundred"), "reset locks again")


func _test_state() -> void:
	var state: AchievementState = AchievementsServer.get_state(&"gd/hundred")
	expect_equal(state.id, &"gd/hundred", "state id")
	expect(not state.unlocked, "state unlocked")
	expect_equal(state.unlock_time, 0, "state unlock_time of a locked one")
	expect_equal(state.progress, 0.0, "state progress")
	expect(not state.from_sync, "state from_sync")
	expect_equal(state.get_condition_count(), 1, "state condition count")
	expect_equal(state.get_condition_progress(0)[0], 50.0, "state condition progress")
	var states: Array[AchievementState] = AchievementsServer.get_states()
	expect_equal(states.size(), AchievementsServer.get_achievement_ids().size(), "get_states returns one per achievement")


func _test_errors() -> void:
	expect_equal(AchievementsServer.unlock(&"gd/missing"), ERR_DOES_NOT_EXIST, "unlock of an unknown id fails")
	expect_equal(AchievementsServer.add_catalog(_make_catalog(&"gd")), ERR_ALREADY_EXISTS, "a second catalog with the same id fails")
	expect(not AchievementsServer.is_unlocked(&"gd/missing"), "is_unlocked of an unknown id is false")


func _test_save_load() -> void:
	var saved_before: int = _saved_count
	var loaded_before: int = _loaded_count
	expect_equal(AchievementsServer.save(), OK, "save returns OK")
	expect_equal(_saved_count, saved_before + 1, "saved is emitted")
	expect(not AchievementsServer.is_dirty(), "not dirty after save")
	var file: ConfigFile = ConfigFile.new()
	expect_equal(file.load(SAVE_PATH), OK, "the save file exists")
	expect(file.has_section_key("achievements", "gd/first"), "the unlock is saved")
	AchievementsServer.reset(&"gd/first")
	expect_equal(AchievementsServer.load(), OK, "load returns OK")
	expect_equal(_loaded_count, loaded_before + 1, "loaded is emitted")
	expect(AchievementsServer.is_unlocked(&"gd/first"), "load restores the unlock")


func _test_load_catalog_files() -> void:
	expect_equal(ResourceSaver.save(_make_catalog(&"gd_tres"), TRES_PATH), OK, "the catalog saves as .tres")
	expect_equal(AchievementsServer.load_catalog(TRES_PATH), OK, "load_catalog reads a .tres")
	expect(AchievementsServer.has_achievement(&"gd_tres/first"), "the .tres achievements are loaded")
	var file: FileAccess = FileAccess.open(JSON_PATH, FileAccess.WRITE)
	file.store_string(_make_catalog(&"gd_json").to_json())
	file.close()
	expect_equal(AchievementsServer.load_catalog(JSON_PATH), OK, "load_catalog reads achievements.json")
	expect(AchievementsServer.has_achievement(&"gd_json/hundred"), "the JSON achievements are loaded")
	expect_equal(AchievementsServer.unload_catalog(&"gd_json"), OK, "unload_catalog returns OK")
	expect(_unloaded_catalogs.has(&"gd_json"), "catalog_unloaded is emitted")
	expect(not StatisticsServer.has_statistic(&"gd_json/kills"), "unload unregisters the catalog statistics")
	AchievementsServer.unload_catalog(&"gd_tres")


func _test_progress_bar() -> void:
	var bar: AchievementProgressBar = AchievementProgressBar.new()
	bar.achievement = &"gd/hundred"
	expect_equal(bar.condition_index, -1, "condition_index defaults to -1")
	bar.condition_index = 0
	add_child(bar)
	expect_equal(bar.max_value, 100.0, "the bar max is the goal")
	expect_equal(bar.value, 50.0, "the bar value is the statistic")
	StatisticsServer.add_value(&"gd/kills", 10)
	expect_equal(bar.value, 60.0, "the bar follows the statistic")
	bar.condition_index = -1
	expect_equal(bar.max_value, 1.0, "overall: max is the condition count")
	remove_child(bar)
	bar.free()


func _test_item() -> void:
	var item: AchievementItem = AchievementItem.new()
	item.achievement = &"gd/hundred"
	expect_equal(item.achievement, &"gd/hundred", "achievement round trip")
	add_child(item)
	expect(item.get_theme_constant(&"icon_size") > 0, "the theme has icon_size")
	remove_child(item)
	item.free()


func _test_view() -> void:
	var view: AchievementView = AchievementView.new()
	expect_equal(view.filter, AchievementView.FILTER_ALL, "filter defaults to ALL")
	view.filter = AchievementView.FILTER_LOCKED
	expect_equal(view.filter, AchievementView.FILTER_LOCKED, "filter round trip")
	add_child(view)
	remove_child(view)
	view.free()


func _test_popup() -> void:
	var popup: AchievementPopup = AchievementPopup.new()
	expect_equal(popup.corner, CORNER_BOTTOM_RIGHT, "corner defaults to bottom right")
	expect_equal(popup.duration, 4.0, "duration defaults to 4")
	expect(not popup.show_synced, "show_synced defaults to false")
	popup.corner = CORNER_TOP_LEFT
	expect_equal(popup.corner, CORNER_TOP_LEFT, "corner round trip")
	add_child(popup)
	expect(not popup.visible, "hidden while idle")
	popup.show_achievement(&"gd/first")
	expect(popup.visible, "show_achievement shows it")
	expect_equal(popup.get_current_achievement(), &"gd/first", "get_current_achievement")
	popup.show_achievement(&"gd/hundred")
	expect_equal(popup.get_queued_count(), 1, "the second one waits")
	remove_child(popup)
	popup.free()


func _test_popup_fit() -> void:
	AchievementsServer.get_achievement(&"gd/first").description = "A very long description that wraps over many lines when the popup is still at width zero on its first layout pass, so the minimum height is huge at first."
	var parent: Control = Control.new()
	parent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(parent)
	var popup: AchievementPopup = AchievementPopup.new()
	parent.add_child(popup)
	popup.show_achievement(&"gd/first")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	expect(popup.visible, "the popup is visible for the fit check")
	expect(absf(popup.size.y - popup.get_combined_minimum_size().y) <= 1.0, "the popup height follows its minimum size on the first show")
	remove_child(parent)
	parent.free()


func _test_project_settings() -> void:
	expect_equal(ProjectSettings.get_setting("application/achievements/catalog"), "", "catalog defaults to empty")
	expect_equal(ProjectSettings.get_setting("application/achievements/auto_load_packs"), false, "auto_load_packs defaults to false")


func _cleanup() -> void:
	AchievementsServer.achievement_unlocked.disconnect(_on_achievement_unlocked)
	AchievementsServer.achievement_progress_changed.disconnect(_on_progress_changed)
	AchievementsServer.achievement_reset.disconnect(_on_reset)
	AchievementsServer.catalog_loaded.disconnect(_on_catalog_loaded)
	AchievementsServer.catalog_unloaded.disconnect(_on_catalog_unloaded)
	AchievementsServer.saved.disconnect(_on_saved)
	AchievementsServer.loaded.disconnect(_on_loaded)
	AchievementsServer.unload_catalog(&"gd")
	StatisticsServer.save_path = ""
	# Loads the player file again, so quitting saves nothing of the test.
	StatisticsServer.load()
	AchievementsServer.load()
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(TRES_PATH)
	DirAccess.remove_absolute(JSON_PATH)
