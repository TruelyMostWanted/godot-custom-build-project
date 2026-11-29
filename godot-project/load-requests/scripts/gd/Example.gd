extends Node
## Minimal example of Load Requests: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Load-Requests

const UNIT_PATH := "res://load-requests/resources/unit.tscn"


func _ready() -> void:
	# A bar and a label for the progress.
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(400.0, 24.0)
	add_child(bar)
	var label := Label.new()
	label.position = Vector2(0.0, 40.0)
	add_child(label)

	# Observers show a request on the bar and the label; they update them on every change.
	var bar_observer := LoadRequestObserver.new()
	bar_observer.smoothing = 0.3
	bar.add_child(bar_observer)
	var label_observer := LoadRequestObserver.new()
	label_observer.text_format = "{status} ({percent} %)"
	label.add_child(label_observer)

	# One request for everything that loads: a manifest, a resource and a custom step.
	var request := LoadRequest.new()
	var manifest := FilesManifest.new()
	manifest.folder_paths = PackedStringArray(["res://load-requests/scenes"])
	manifest.extensions = PackedStringArray(["tscn"])
	var scenes := request.add_manifest(manifest, &"scenes")
	scenes.status_text = "Loading scenes"
	request.add_resource("res://icon.svg", "Texture2D", &"icon")
	var server := request.add_custom(&"server")
	server.status_text = "Asking the server"

	# Give the server the largest part of the bar.
	request.weight_mode = LoadRequest.WEIGHT_MODE_CUSTOM
	server.weight = 2.0

	# Show the request on the bar and the label.
	bar_observer.progress = request
	label_observer.progress = request
	request.failed.connect(_on_failed)

	# Start, and complete the custom step when the server answered (here: after half a second).
	request.start()
	get_tree().create_timer(0.5).timeout.connect(server.complete_unit)

	# Wait for the end and take the results.
	await request.finished
	print("State finished: ", request.is_finished())
	print("Ratio: ", request.get_ratio())
	print("Label: ", label.text)
	print("Loaded files: ", request.get_resources().size())
	var icon: Texture2D = request.get_resource("res://icon.svg")
	print("Icon size: ", icon.get_size())

	# Look at the steps.
	for step: LoadRequest in request.get_steps():
		print(step.get_name(), ": ", step.get_completed_count(), " / ", step.get_total_count())

	# Build a scene and spawn many instances of it in slices: the frames keep coming while the nodes are created.
	var world := Node2D.new()
	add_child(world)
	var building := LoadRequest.new()
	var unit_step := building.add_scene(UNIT_PATH, world, &"unit")
	var units := building.add_spawn(load(UNIT_PATH), 500, world, _place_unit, &"units")
	units.status_text = "Deploying units"
	building.start()
	await building.finished
	print("Built: ", unit_step.get_node().name)
	print("Spawned: ", units.get_completed_count(), " / ", units.get_total_count())
	print("Children of the world: ", world.get_child_count())

	# Cancel a request that is not needed anymore.
	var unused := LoadRequest.new()
	unused.add_custom(&"never", 10)
	unused.start()
	unused.cancel()
	print("Canceled: ", unused.get_state() == LoadRequest.STATE_CANCELED)
	get_tree().quit()


func _place_unit(node: Node2D, index: int) -> void:
	node.position = Vector2(index % 25, floorf(index / 25.0)) * 16.0


func _place_unit(node: Node2D, index: int) -> void:
	node.position = Vector2(index % 25, floorf(index / 25.0)) * 16.0


func _on_failed(error: int) -> void:
	print("Loading failed: ", error_string(error))
