extends Node
## Minimal example of Node Records: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Node-Records


func _ready() -> void:
	# Collect: the chosen classes and variables of the nodes below Level
	var selection := PropertySelection.new()
	selection.classes = ["Marker2D", "Area2D"]
	selection.properties = ["enemy_id", "count", "spawner"]
	var records := NodeRecords.collect($Level, selection)
	print(records)
	# Apply: write the records back, a missing node is a warning
	var result := NodeRecords.apply($Level, records)
	print(result.get_value(), " ", result.get_warnings())
	# Path calls: the path of a node from the root and back
	print($Level/Spawners/RatSpawner.get_path_from_root())
	print($Level/Spawners/RatSpawner.get_path_to_root())
	get_tree().quit()
