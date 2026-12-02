extends Node
## Minimal example of Achievements: the snippets of the wiki guide, in order. Same as scripts/cs/Example.cs.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Achievements

const SAVE_PATH: String = "user://achievements_example.cfg"
const JSON_PATH: String = "user://achievements_example.json"


func _ready() -> void:
	StatisticsServer.save_path = SAVE_PATH
	var kills: Statistic = Statistic.new()
	kills.id = &"kills"
	kills.display_name = "Enemies killed"
	var condition: AchievementCondition = AchievementCondition.new()
	condition.statistic = &"kills"
	condition.compare = AchievementCondition.GREATER_EQUAL
	condition.value = 10
	var slayer: Achievement = Achievement.new()
	slayer.id = &"slayer"
	slayer.display_name = "Slayer"
	slayer.description = "Defeat 10 enemies."
	slayer.conditions = [condition]
	var catalog: AchievementCatalog = AchievementCatalog.new()
	catalog.id = &"gd_example"
	catalog.statistics = [kills]
	catalog.achievements = [slayer]
	AchievementsServer.achievement_unlocked.connect(_on_achievement_unlocked)
	var error: Error = AchievementsServer.add_catalog(catalog)
	print("add_catalog: ", error_string(error))
	StatisticsServer.add_value(&"gd_example/kills", 4)
	var progress: PackedFloat64Array = AchievementsServer.get_condition_progress(&"gd_example/slayer", 0)
	print("progress: ", progress[0], " / ", progress[1])
	StatisticsServer.add_value(&"gd_example/kills", 6)
	var state: AchievementState = AchievementsServer.get_state(&"gd_example/slayer")
	print("unlocked: ", state.unlocked, " at ", state.unlock_time)
	AchievementsServer.unload_catalog(&"gd_example")
	var file: FileAccess = FileAccess.open(JSON_PATH, FileAccess.WRITE)
	file.store_string(catalog.to_json())
	file.close()
	error = AchievementsServer.load_catalog(JSON_PATH)
	print("load_catalog: ", error_string(error))
	print("ids: ", AchievementsServer.get_achievement_ids())
	AchievementsServer.unload_catalog(&"gd_example")
	AchievementsServer.achievement_unlocked.disconnect(_on_achievement_unlocked)
	_cleanup()
	get_tree().quit()


func _on_achievement_unlocked(id: StringName, from_sync: bool) -> void:
	print("unlocked: ", id, " from_sync: ", from_sync)


func _cleanup() -> void:
	StatisticsServer.save_path = ""
	# Loads the player file again, so quitting saves nothing of the example.
	StatisticsServer.load()
	AchievementsServer.load()
	DirAccess.remove_absolute(SAVE_PATH)
	DirAccess.remove_absolute(JSON_PATH)
