extends Node
## Minimal example of Threaded Saving: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Threaded-Saving

var _done := false


func _ready() -> void:
	var world: Gradient = Gradient.new()
	var request: SaveRequest = ResourceSaver.save_threaded_request(world, "user://threaded_saving_example.res", ResourceSaver.FLAG_COMPRESS)
	request.changed.connect(_on_progress)
	request.finished.connect(_on_world_saved)
	request.failed.connect(func(error): push_error(error_string(error)))
	await request.finished
	request = null
	world = null
	await get_tree().process_frame
	DirAccess.remove_absolute("user://threaded_saving_example.res")
	get_tree().quit()


func _on_world_saved() -> void:
	print("World saved")


func _on_progress() -> void:
	print("Progress changed")
