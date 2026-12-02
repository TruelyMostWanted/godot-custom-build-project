extends Node
## Minimal example of Statistics: the snippets of the wiki guide, in order. Same as scripts/cs/Example.cs.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Statistics

const SAVE_PATH: String = "user://statistics_example.cfg"


func _ready() -> void:
	var kills: Statistic = Statistic.new()
	kills.id = &"gd_example_kills"
	kills.display_name = "Enemies killed"
	StatisticsServer.register_statistic(kills)
	StatisticsServer.stat_changed.connect(_on_stat_changed)
	StatisticsServer.add_stat(&"gd_example_kills")
	StatisticsServer.add_stat(&"gd_example_kills", 2)
	var value: Variant = StatisticsServer.get_stat(&"gd_example_kills")
	print("kills: ", value)
	StatisticsServer.save_path = SAVE_PATH
	var error: Error = StatisticsServer.save()
	print("save: ", error_string(error))
	StatisticsServer.set_stat(&"gd_example_kills", 0)
	error = StatisticsServer.load()
	print("load: ", error_string(error))
	value = StatisticsServer.get_stat(&"gd_example_kills")
	print("kills after load: ", value)
	StatisticsServer.unregister_statistic(&"gd_example_kills")
	StatisticsServer.stat_changed.disconnect(_on_stat_changed)
	StatisticsServer.save_path = ""
	# Loads the player file again: the kept values of the unregistered ids are dropped, so quitting saves nothing of the test.
	StatisticsServer.load()
	DirAccess.remove_absolute(SAVE_PATH)
	get_tree().quit()


func _on_stat_changed(id: StringName, old_value: Variant, new_value: Variant, from_sync: bool) -> void:
	print("  stat ", id, ": ", old_value, " -> ", new_value, " (sync: ", from_sync, ")")
