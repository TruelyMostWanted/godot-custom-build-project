extends Node
## Minimal example of Load Requests: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Load-Requests

const UNIT_PATH := "res://load-requests/resources/unit.tscn"
const MENU_PATH := "res://load-requests/resources/menu.tscn"
const LEVEL_PATH := "res://load-requests/resources/level.tscn"
const CHUNK_PATH := "res://load-requests/resources/chunk.tscn"
const ARENA_PATH := "res://load-requests/resources/arena.tscn"
const BOOT_MANIFEST := preload("res://load-requests/resources/boot.manifest.tres")
const BATTLE_PRELOADS := preload("res://load-requests/resources/battle.preloads.tres")
const TIMING_PROFILE := "user://load-requests/battle.timing"

var _streaming: LoadRequest
var _chunks: Node2D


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

	# Only for this example: a scene change frees the current scene, which would end the example.
	get_tree().current_scene = null

	# Boot: load the assets and the main menu, then show the menu.
	var boot := LoadRequest.new()
	var assets := boot.add_manifest(BOOT_MANIFEST, &"assets")
	assets.status_text = "Loading assets"
	var menu_step := boot.add_scene(MENU_PATH, null, &"menu")
	menu_step.status_text = "Building the menu"
	bar_observer.progress = boot
	label_observer.progress = boot
	boot.start()
	await boot.finished
	var menu := boot.get_step(&"menu").get_node()
	print("Menu built outside the tree: ", not menu.is_inside_tree())
	get_tree().change_scene_to_node(menu)
	await get_tree().scene_changed

	# Level change: a loading screen loads the level behind it.
	var loading_screen := TransitionScreen.create_template(TransitionScreen.TEMPLATE_LOADING)
	get_tree().change_scene_with_transition(LEVEL_PATH, loading_screen)
	# Only for this example: wait until the screen is gone, as only one transition runs at a time.
	await get_tree().scene_changed
	var first_screen := get_tree().root.find_children("*", "TransitionScreen", false, false)[0] as TransitionScreen
	await first_screen.finished

	# Level change with a step of your own: the scene changes when the server answered.
	var screen: TransitionScreen = loading_screen.instantiate()
	screen.next_scene = LEVEL_PATH
	var server_step := screen.get_load_progress().add_custom(&"server")
	server_step.status_text = "Connecting"
	get_tree().root.add_child(screen)
	await server_step.started
	await get_tree().create_timer(0.3).timeout
	server_step.complete_unit()
	await screen.finished
	print("Level: ", get_tree().current_scene.name)

	# Background streaming: a corner indicator is visible while chunks load.
	var corner := Control.new()
	corner.position = Vector2(1000.0, 8.0)
	add_child(corner)
	var spinner := ProgressBar.new()
	spinner.indeterminate = true
	spinner.custom_minimum_size = Vector2(120.0, 12.0)
	corner.add_child(spinner)
	var corner_observer := LoadRequestObserver.new()
	corner.add_child(corner_observer)
	_streaming = LoadRequest.new()
	_streaming.keep_finished_steps = false
	corner_observer.progress = _streaming
	_chunks = Node2D.new()
	add_child(_chunks)
	_on_chunk_needed(Vector2i(0, 0))
	_on_chunk_needed(Vector2i(1, 0))
	await _streaming.finished
	print("Chunks: ", _chunks.get_child_count())
	print("Steps left in the request: ", _streaming.get_steps().size())
	print("Indicator visible: ", corner.visible)

	# Combined: assets, a scene, 5000 spawns and a step of your own, weighted by the last run.
	var battle_world := Node2D.new()
	add_child(battle_world)
	var units_node := Node2D.new()
	battle_world.add_child(units_node)
	var battle := LoadRequest.new()
	battle.timing_profile = TIMING_PROFILE
	battle.weight_mode = LoadRequest.WEIGHT_MODE_PROFILE
	battle.add_preloads(BATTLE_PRELOADS, &"assets")
	var arena := battle.add_scene(ARENA_PATH, battle_world, &"arena")
	var soldiers := battle.add_spawn(load(UNIT_PATH), 5000, units_node, _place_unit, &"soldiers")
	soldiers.status_text = "Deploying units"
	var navigation := battle.add_custom(&"navigation")
	navigation.status_text = "Generating navigation"
	arena.finished.connect(navigation.complete_unit)
	bar_observer.progress = battle
	label_observer.progress = battle
	battle.start()
	await battle.finished
	print("Soldiers: ", soldiers.get_completed_count(), " / ", soldiers.get_total_count())
	print("Timing profile saved: ", FileAccess.file_exists(TIMING_PROFILE))

	# Web: the same code. Without threads the request loads one file per frame.
	print("Threads: ", OS.has_feature("threads"))
	get_tree().quit()


func _on_chunk_needed(coord: Vector2i) -> void:
	var step_name := StringName("chunk_%d_%d" % [coord.x, coord.y])
	_streaming.add_scene(CHUNK_PATH, _chunks, step_name)
	_streaming.start()


func _place_unit(node: Node2D, index: int) -> void:
	node.position = Vector2(index % 25, floorf(index / 25.0)) * 16.0


func _on_failed(error: int) -> void:
	print("Loading failed: ", error_string(error))
