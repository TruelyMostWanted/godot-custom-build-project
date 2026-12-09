extends Node
## Minimal example of Statistics: the snippets of the wiki guide, in order. Same as scripts/cs/Example.cs.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Statistics

const SAVE_PATH: String = "user://statistics_example.cfg"


func _ready() -> void:
	var kills: Statistic = Statistic.new()
	kills.id = &"gd_example_kills"
	kills.display_name = "Enemies killed"
	var statistics: Statistics = Statistics.new()
	statistics.entries.append(kills)
	StatisticsServer.add_statistics(statistics)
	StatisticsServer.statistic_changed.connect(_on_statistic_changed)
	StatisticsServer.add_value(&"gd_example_kills")
	StatisticsServer.add_value(&"gd_example_kills", 2)
	var value: Variant = StatisticsServer.get_value(&"gd_example_kills")
	print("kills: ", value)
	StatisticsServer.subtract_value(&"gd_example_kills")
	StatisticsServer.raise_value(&"gd_example_kills", 10)
	StatisticsServer.lower_value(&"gd_example_kills", 5)
	var state: StatisticState = StatisticsServer.get_state(&"gd_example_kills")
	print("state: ", state.value, " changed at ", state.changed_time)
	StatisticsServer.set_value(&"gd_example_kills", 3)
	StatisticsServer.save_path = SAVE_PATH
	var error: Error = StatisticsServer.save()
	print("save: ", error_string(error))
	StatisticsServer.set_value(&"gd_example_kills", 0)
	error = StatisticsServer.load()
	print("load: ", error_string(error))
	value = StatisticsServer.get_value(&"gd_example_kills")
	print("kills after load: ", value)
	# Edit in the Data Table dock
	var table: DataTable = statistics.to_data_table()
	table.set_cell(0, table.find_column("max_value"), 100.0)
	error = statistics.set_from_data_table(table)
	print("set_from_data_table: ", error_string(error))
	StatisticsServer.unload_statistics(&"")
	StatisticsServer.statistic_changed.disconnect(_on_statistic_changed)
	StatisticsServer.save_path = ""
	# Loads the player file again: the kept values of the unloaded ids are dropped, so quitting saves nothing of the test.
	StatisticsServer.load()
	DirAccess.remove_absolute(SAVE_PATH)
	get_tree().quit()


func _on_statistic_changed(id: StringName, old_value: Variant, new_value: Variant, from_sync: bool) -> void:
	print("  stat ", id, ": ", old_value, " -> ", new_value, " (sync: ", from_sync, ")")
