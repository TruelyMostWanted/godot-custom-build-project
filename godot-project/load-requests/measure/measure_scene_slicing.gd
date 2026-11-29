extends SceneTree
## Measures PackedScene.instantiate() against LoadRequest.add_scene() and add_spawn() (#489).
## Run headless, on the build to compare:
##   godot --headless --path godot-project -s res://load-requests/measure/measure_scene_slicing.gd
## Prints a Markdown table: the longest frame and the total time per case, in milliseconds.
## On a build without add_scene() (before #489) only the instantiate() rows are printed.

const DIR := "user://load_requests_measure"
const SCENE_PATH := "user://load_requests_measure/scene_5000.tscn"
const BINARY_PATH := "user://load_requests_measure/scene_5000.scn"
const GROUPS := 50
const PER_GROUP := 99 # 1 root + 50 groups + 50 * 99 leaves = 5001 nodes.
const RUNS := 3

var _last_frame_usec: int = 0
var _max_frame_usec: int = 0
var _frames: int = 0


func _initialize() -> void:
	process_frame.connect(_on_process_frame)
	_run.call_deferred()


func _on_process_frame() -> void:
	var now: int = Time.get_ticks_usec()
	if _last_frame_usec > 0:
		_max_frame_usec = maxi(_max_frame_usec, now - _last_frame_usec)
	_last_frame_usec = now
	_frames += 1


func _reset_frames() -> void:
	_last_frame_usec = 0
	_max_frame_usec = 0
	_frames = 0


func _write_scene() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var root := Node3D.new()
	root.name = "Root"
	for group_index: int in GROUPS:
		var group := Node3D.new()
		group.name = "Group%d" % group_index
		root.add_child(group)
		group.owner = root
		for leaf_index: int in PER_GROUP:
			var leaf := Node3D.new()
			leaf.name = "Leaf%d" % leaf_index
			leaf.position = Vector3(leaf_index, group_index, 0.0)
			leaf.add_to_group(&"leaves", true)
			group.add_child(leaf)
			leaf.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, SCENE_PATH)
	ResourceSaver.save(packed, BINARY_PATH)
	root.free()


func _row(case_name: String, frame_usec: int, total_usec: int, frames: int) -> void:
	print("| %s | %.2f | %.2f | %d |" % [case_name, frame_usec / 1000.0, total_usec / 1000.0, frames])


func _run() -> void:
	_write_scene()
	var budget: int = ProjectSettings.get_setting("application/run/load_request_frame_budget_msec", 8)
	print("Nodes per scene: %d, budget: %d ms, engine: %s" % [1 + GROUPS * (1 + PER_GROUP), budget, Engine.get_version_info().string])
	print("| Case | Frame time max (ms) | Total time (ms) | Frames |")
	print("|---|---|---|---|")
	for path: String in [SCENE_PATH, BINARY_PATH]:
		var packed: PackedScene = load(path)
		for run: int in RUNS:
			var start: int = Time.get_ticks_usec()
			var node: Node = packed.instantiate()
			var took: int = Time.get_ticks_usec() - start
			_row("instantiate() %s, run %d" % [path.get_extension(), run + 1], took, took, 1)
			node.free()
		packed = null

	var probe := LoadRequest.new()
	if not probe.has_method(&"add_scene"):
		quit()
		return
	for path: String in [SCENE_PATH, BINARY_PATH]:
		for run: int in RUNS:
			# The file loads again (on a worker thread where threads exist), then its nodes build in slices.
			var parent := Node3D.new()
			root.add_child(parent)
			var request := LoadRequest.new()
			request.call(&"add_scene", path, parent)
			await process_frame
			_reset_frames()
			var start: int = Time.get_ticks_usec()
			request.start()
			while request.is_running():
				await process_frame
			_row("add_scene() %s, run %d" % [path.get_extension(), run + 1], _max_frame_usec, Time.get_ticks_usec() - start, _frames)
			parent.free()

	var unit := PackedScene.new()
	var unit_root := Node3D.new()
	unit.pack(unit_root)
	unit_root.free()
	for run: int in RUNS:
		var parent := Node3D.new()
		root.add_child(parent)
		var start: int = Time.get_ticks_usec()
		for index: int in 5000:
			parent.add_child(unit.instantiate())
		var took: int = Time.get_ticks_usec() - start
		_row("5000 x instantiate() + add_child(), run %d" % [run + 1], took, took, 1)
		parent.free()
	for run: int in RUNS:
		var parent := Node3D.new()
		root.add_child(parent)
		var request := LoadRequest.new()
		request.call(&"add_spawn", unit, 5000, parent)
		await process_frame
		_reset_frames()
		var start: int = Time.get_ticks_usec()
		request.start()
		while request.is_running():
			await process_frame
		_row("add_spawn() 5000, run %d" % [run + 1], _max_frame_usec, Time.get_ticks_usec() - start, _frames)
		parent.free()
	quit()
