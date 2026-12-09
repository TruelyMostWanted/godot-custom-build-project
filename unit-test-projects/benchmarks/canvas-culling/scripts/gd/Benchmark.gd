extends Node2D
## Measurement for issue 620 (not a check): render CPU and GPU time of 10 000 sprites, plain or under one Y-sorted parent.
## Run windowed: godot --path unit-test-projects/benchmarks/canvas-culling res://scenes/sprites.tscn -- [case=all|part|hidden] [hold=<seconds>]
## Without case= it prints one line per case. With hold= it keeps the chosen case running (for a sampling profiler).
## shot=<dir> saves a screenshot per case (pixel comparison between two engine builds, issue 620).
## Cases: all = whole field on screen, part = camera on about 1 % of the field, hidden = camera on about 1 %, 90 % of the sprites hidden,
## turned = part with the camera turned by 30 degrees.

const COUNT := 100
const SPACING := 32.0
const FRAMES := 120

@export var y_sort := false

var _sprites: Array[Sprite2D] = []
var _camera: Camera2D
var _shot_dir := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var only := ""
	var hold := 0.0
	for arg in args:
		if arg.begins_with("case="):
			only = arg.get_slice("=", 1)
		if arg.begins_with("shot="):
			_shot_dir = arg.get_slice("=", 1)
		if arg.begins_with("hold="):
			hold = float(arg.get_slice("=", 1))
	get_window().size = Vector2i(800, 450)
	_camera = Camera2D.new()
	add_child(_camera)

	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	var parent := Node2D.new()
	parent.y_sort_enabled = y_sort
	add_child(parent)
	for y in COUNT:
		for x in COUNT:
			var sprite := Sprite2D.new()
			sprite.texture = texture
			sprite.position = Vector2(x, y) * SPACING
			parent.add_child(sprite)
			_sprites.append(sprite)

	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for case_name in ["all", "part", "hidden", "turned"]:
		if only != "" and only != case_name:
			continue
		_setup(case_name)
		if hold > 0.0:
			print("holding case %s, y_sort=%s for %.0f s" % [case_name, y_sort, hold])
			await get_tree().create_timer(hold).timeout
		await _measure("%s, y_sort=%s, %d sprites" % [case_name, y_sort, COUNT * COUNT], viewport)
	get_tree().quit()


func _setup(case_name: String) -> void:
	var field := COUNT * SPACING
	_camera.position = Vector2(field, field) * 0.5
	if case_name == "all":
		_camera.zoom = Vector2.ONE * 450.0 / field
	else:
		# 800x450 window on 1 % of the field area.
		_camera.zoom = Vector2.ONE * sqrt(800.0 * 450.0 / (field * field * 0.01))
	_camera.ignore_rotation = case_name != "turned"
	_camera.rotation = deg_to_rad(30.0) if case_name == "turned" else 0.0
	for i in _sprites.size():
		_sprites[i].visible = case_name != "hidden" or i % 10 == 0


func _measure(label: String, viewport: RID) -> void:
	for i in 30:
		await get_tree().process_frame
	var cpu := 0.0
	var gpu := 0.0
	var calls := 0
	for i in FRAMES:
		await get_tree().process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if _shot_dir != "":
		var file := label.get_slice(",", 0).replace(" ", "_") + "-" + label.get_slice(",", 1).strip_edges().replace("=", "")
		get_viewport().get_texture().get_image().save_png(_shot_dir.path_join("%s-%s.png" % [get_tree().current_scene.scene_file_path.get_file().get_basename(), file]))
	print("%s: render cpu %.3f ms, gpu %.3f ms, draw calls %.1f (mean of %d frames)" % [label, cpu / FRAMES, gpu / FRAMES, float(calls) / FRAMES, FRAMES])
