extends Control
## Screenshots for the wiki guide Load-Requests: a loading screen and a corner indicator, both driven by LoadRequestObserver.
## Run with `-- --write-shots` (not headless) to save them to user://load-requests/ and quit.

const SHOTS_DIR := "user://load-requests"
const CHUNK_PATH := "res://load-requests/resources/chunk.tscn"

var _streaming: LoadRequest


func _ready() -> void:
	var write_shots := OS.get_cmdline_user_args().has("--write-shots")

	# A loading screen: a bar and a label, each with an observer.
	var screen := ColorRect.new()
	screen.color = Color(0.08, 0.09, 0.12)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.custom_minimum_size = Vector2(480.0, 0.0)
	column.position = Vector2(-240.0, -30.0)
	screen.add_child(column)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(480.0, 24.0)
	column.add_child(bar)
	var bar_observer := LoadRequestObserver.new()
	bar.add_child(bar_observer)
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var label_observer := LoadRequestObserver.new()
	label_observer.text_format = "{status} ({completed} / {total})"
	label.add_child(label_observer)

	# A request that stays at 60 % for the picture: a custom step of 10 units, 6 done.
	var request := LoadRequest.new()
	var assets := request.add_custom(&"assets", 10)
	assets.status_text = "Loading assets"
	bar_observer.progress = request
	label_observer.progress = request
	request.start()
	assets.complete_unit(6)
	await _show(write_shots, "loading-screen.png")
	screen.hide()

	# A corner indicator over the world: visible while chunks stream in.
	var chunks := Node2D.new()
	add_child(chunks)
	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.position = Vector2(get_viewport_rect().size.x - 220.0, 16.0)
	add_child(corner)
	var spinner := ProgressBar.new()
	spinner.indeterminate = true
	spinner.custom_minimum_size = Vector2(80.0, 12.0)
	corner.add_child(spinner)
	var corner_label := Label.new()
	corner_label.text = "Loading world"
	corner.add_child(corner_label)
	var corner_observer := LoadRequestObserver.new()
	corner.add_child(corner_observer)
	_streaming = LoadRequest.new()
	_streaming.keep_finished_steps = false
	corner_observer.progress = _streaming
	# A custom step keeps the indicator visible for the picture; the chunks build next to it.
	var waiting := _streaming.add_custom(&"chunk_2_0")
	for index: int in 2:
		_streaming.add_scene(CHUNK_PATH, chunks, StringName("chunk_%d_0" % index))
	_streaming.start()
	await get_tree().create_timer(0.5).timeout
	for index: int in chunks.get_child_count():
		var chunk := chunks.get_child(index) as Node2D
		chunk.position = Vector2(40.0 + index * 72.0, 200.0)
	await _show(write_shots, "corner-indicator.png")
	waiting.complete_unit()
	if write_shots:
		get_tree().quit()


func _show(write_shots: bool, file_name: String) -> void:
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	if not write_shots:
		await get_tree().create_timer(2.0).timeout
		return
	DirAccess.make_dir_recursive_absolute(SHOTS_DIR)
	var path := SHOTS_DIR.path_join(file_name)
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", ProjectSettings.globalize_path(path))
