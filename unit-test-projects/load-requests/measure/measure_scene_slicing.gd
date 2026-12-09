extends SceneTree
## Measures PackedScene.instantiate() against LoadRequest.add_scene() and add_spawn() (#489).
## Run headless, on the build to compare:
##   godot --headless --path unit-test-projects/load-requests -s res://measure/measure_scene_slicing.gd
## Prints a Markdown table in milliseconds. Like with like: instantiate() and add_scene() use the same PackedScene,
## loaded before (add_scene() gets it from the cache), and both add the root to a node in the tree.
## - Load: loading the file from disk (CACHE_MODE_IGNORE), not part of the other columns.
## - Work max / Work total: the time the main thread works per frame (from process_frame to the end of the nodes'
##   _process(), which runs after the build and the progress signals), not the frame interval. Headless, a frame
##   also sleeps (low-processor sleep, about 6.9 ms, as no window can draw), so the interval says little.
## - Frames: frames from start() until the request finished (with the frames that wait for the cached file).
## - Wall: from start() until the request finished, sleeps included.
## On a build without add_scene() (before #489) only the instantiate() rows are printed.

const DIR := "user://load_requests_measure"
const SCENE_PATH := "user://load_requests_measure/scene_5000.tscn"
const BINARY_PATH := "user://load_requests_measure/scene_5000.scn"
const GROUPS := 50
const PER_GROUP := 99 # 1 root + 50 groups + 50 * 99 leaves = 5001 nodes.
const RUNS := 3
const SPAWNS := 5000


## Runs after the process_frame handlers and the message queue of a frame: ends the work time of the frame.
class Probe extends Node:
	var on_frame_end: Callable

	func _process(_delta: float) -> void:
		on_frame_end.call()


var _frame_start_usec: int = 0
var _measuring: bool = false
var _work_max_usec: int = 0
var _work_total_usec: int = 0
var _frames: int = 0


func _initialize() -> void:
	# Connected first: runs before the build of LoadRequest in the same signal.
	process_frame.connect(_on_process_frame)
	var probe := Probe.new()
	probe.process_priority = 1000 # After every other node.
	probe.on_frame_end = _on_frame_end
	root.add_child(probe)
	_run.call_deferred()


func _on_process_frame() -> void:
	_frame_start_usec = Time.get_ticks_usec()


func _on_frame_end() -> void:
	if not _measuring:
		return
	var work: int = Time.get_ticks_usec() - _frame_start_usec
	_work_max_usec = maxi(_work_max_usec, work)
	_work_total_usec += work
	_frames += 1


func _begin_measuring() -> void:
	_work_max_usec = 0
	_work_total_usec = 0
	_frames = 0
	_measuring = true


func _write_scene() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var scene_root := Node3D.new()
	scene_root.name = "Root"
	for group_index: int in GROUPS:
		var group := Node3D.new()
		group.name = "Group%d" % group_index
		scene_root.add_child(group)
		group.owner = scene_root
		for leaf_index: int in PER_GROUP:
			var leaf := Node3D.new()
			leaf.name = "Leaf%d" % leaf_index
			leaf.position = Vector3(leaf_index, group_index, 0.0)
			leaf.add_to_group(&"leaves", true)
			group.add_child(leaf)
			leaf.owner = scene_root
	var packed := PackedScene.new()
	packed.pack(scene_root)
	ResourceSaver.save(packed, SCENE_PATH)
	ResourceSaver.save(packed, BINARY_PATH)
	scene_root.free()


func _row(case_name: String, load_usec: int, work_max_usec: int, work_total_usec: int, frames: int, wall_usec: int) -> void:
	var load_text: String = "-" if load_usec < 0 else "%.2f" % (load_usec / 1000.0)
	print("| %s | %s | %.2f | %.2f | %d | %.2f |" % [case_name, load_text, work_max_usec / 1000.0, work_total_usec / 1000.0, frames, wall_usec / 1000.0])


func _load_usec(path: String) -> int:
	var start: int = Time.get_ticks_usec()
	var fresh: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var took: int = Time.get_ticks_usec() - start
	fresh = null
	return took


## Runs a request until it finished; prints its row with the work per frame.
func _measure_request(case_name: String, request: LoadRequest, load_usec: int) -> void:
	await process_frame
	_begin_measuring()
	var start: int = Time.get_ticks_usec()
	request.start()
	while request.is_running():
		await process_frame
	var wall: int = Time.get_ticks_usec() - start
	_measuring = false
	_row(case_name, load_usec, _work_max_usec, _work_total_usec, _frames, wall)


func _run() -> void:
	_write_scene()
	var budget: int = ProjectSettings.get_setting("application/run/load_request_frame_budget_msec", 8)
	print("Nodes per scene: %d, budget: %d ms, engine: %s" % [1 + GROUPS * (1 + PER_GROUP), budget, Engine.get_version_info().string])
	print("| Case | Load (ms) | Work max per frame (ms) | Work total (ms) | Frames | Wall (ms) |")
	print("|---|---|---|---|---|---|")
	var has_slicing: bool = LoadRequest.new().has_method(&"add_scene")
	for path: String in [SCENE_PATH, BINARY_PATH]:
		var ext: String = path.get_extension()
		var packed: PackedScene = load(path) # Kept: add_scene() gets the same PackedScene from the cache.
		for run: int in RUNS:
			var load_usec: int = _load_usec(path)
			var parent := Node3D.new()
			root.add_child(parent)
			var start: int = Time.get_ticks_usec()
			var node: Node = packed.instantiate()
			var instantiated: int = Time.get_ticks_usec() - start
			parent.add_child(node)
			var took: int = Time.get_ticks_usec() - start
			_row("instantiate() %s, run %d" % [ext, run + 1], load_usec, instantiated, instantiated, 1, instantiated)
			_row("instantiate() + add_child() %s, run %d" % [ext, run + 1], load_usec, took, took, 1, took)
			parent.free()
			await process_frame
			if not has_slicing:
				continue
			parent = Node3D.new()
			root.add_child(parent)
			var request := LoadRequest.new()
			request.call(&"add_scene", path, parent)
			await _measure_request("add_scene() %s, run %d" % [ext, run + 1], request, load_usec)
			parent.free()
		packed = null

	var unit := PackedScene.new()
	var unit_root := Node3D.new()
	unit.pack(unit_root)
	unit_root.free()
	for run: int in RUNS:
		var parent := Node3D.new()
		root.add_child(parent)
		var start: int = Time.get_ticks_usec()
		for index: int in SPAWNS:
			parent.add_child(unit.instantiate())
		var took: int = Time.get_ticks_usec() - start
		_row("%d x instantiate() + add_child(), run %d" % [SPAWNS, run + 1], -1, took, took, 1, took)
		parent.free()
		await process_frame
		if not has_slicing:
			continue
		parent = Node3D.new()
		root.add_child(parent)
		var request := LoadRequest.new()
		request.call(&"add_spawn", unit, SPAWNS, parent)
		await _measure_request("add_spawn() %d, run %d" % [SPAWNS, run + 1], request, -1)
		parent.free()
	quit()
