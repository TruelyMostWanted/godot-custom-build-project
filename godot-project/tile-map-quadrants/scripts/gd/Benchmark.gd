extends Node2D
## Measurement for issue 613 (not a check): render CPU time and draw calls of a 2000x2000 layer with the camera on about 1 % of the map.
## Run windowed: godot --path . res://tile-map-quadrants/scenes/benchmark.tscn -- y_sort=0|1 quadrant=16
## Prints one line per case. On an engine without the quadrant API only the all-on case runs (baseline).
## shot=<dir> saves a screenshot per case (pixel comparison between two engine builds, issue 620).
## hold=<seconds> keeps each case running before it is measured (for a sampling profiler, issue 620).

const SIZE := 2000
const FRAMES := 120

var _layer: TileMapLayer
var _shot_dir := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var y_sort := "y_sort=1" in args
	var quadrant := 16
	var hold := 0.0
	for arg in args:
		if arg.begins_with("shot="):
			_shot_dir = arg.get_slice("=", 1)
		if arg.begins_with("hold="):
			hold = float(arg.get_slice("=", 1))
		if arg.begins_with("quadrant="):
			quadrant = int(arg.get_slice("=", 1))
	get_window().size = Vector2i(800, 450)
	var camera := Camera2D.new()
	camera.zoom = Vector2(0.177, 0.177)
	camera.position = Vector2(SIZE * 8, SIZE * 8)
	add_child(camera)

	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(16, 16)
	source.create_tile(Vector2i(0, 0))
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	tile_set.add_source(source, 0)
	_layer = TileMapLayer.new()
	_layer.tile_set = tile_set
	_layer.y_sort_enabled = y_sort
	_layer.rendering_quadrant_size = quadrant
	_layer.collision_enabled = false
	add_child(_layer)
	var t := Time.get_ticks_msec()
	for y in SIZE:
		for x in SIZE:
			_layer.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
	print("filled %d cells in %d ms" % [SIZE * SIZE, Time.get_ticks_msec() - t])

	var viewport := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	await _measure("all quadrants enabled, y_sort=%s, quadrant_size=%d" % [y_sort, quadrant], viewport)

	if not _layer.has_method("set_rendering_quadrants_enabled"):
		# Engine without the quadrant API (base branch): only the all-on case exists.
		get_tree().quit()
		return
	var all := Rect2i(0, 0, ceili(float(SIZE) / quadrant), ceili(float(SIZE) / quadrant))
	var center := Vector2i(SIZE / 2, SIZE / 2) / quadrant
	_layer.call("set_rendering_quadrants_enabled", all, false)
	_layer.call("set_rendering_quadrants_enabled", Rect2i(center - Vector2i(10, 10) * 16 / quadrant, Vector2i(20, 20) * 16 / quadrant), true)
	if hold > 0.0:
		await get_tree().create_timer(hold).timeout
	await _measure("off-screen quadrants disabled, y_sort=%s, quadrant_size=%d" % [y_sort, quadrant], viewport)
	get_tree().quit()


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
