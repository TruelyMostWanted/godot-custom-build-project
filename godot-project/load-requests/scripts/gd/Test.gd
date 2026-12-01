extends FeatureTest
## Full API test of Load Requests (LoadRequest, LoadRequestObserver): every method, property, signal and enum value, and the loading cases of the guide. Same tests as scripts/cs/Test.cs.
## Signals are emitted on the main thread after the message queue flushed, so the tests wait for frames.

const DIR := "user://load_requests"
const GRADIENT_PATH := "user://load_requests/gradient.tres"
const TEXTURE_PATH := "user://load_requests/texture.tres"
const CURVE_PATH := "user://load_requests/curve.tres"
const MISSING_PATH := "user://load_requests/missing.tres"
const TIMING_PATH := "user://load_requests/timing.cfg"
const SCENE_PATH := "user://load_requests/scene.tscn"
const SCENE_CHILDREN := 40
const BUDGET_SETTING := "application/run/load_request_frame_budget_msec"
const MAX_FRAMES := 600
const UNIT_PATH := "res://load-requests/resources/unit.tscn"
const MENU_PATH := "res://load-requests/resources/menu.tscn"
const CHUNK_PATH := "res://load-requests/resources/chunk.tscn"
const ARENA_PATH := "res://load-requests/resources/arena.tscn"
const BOOT_MANIFEST_PATH := "res://load-requests/resources/boot.manifest.tres"
const BATTLE_PRELOADS_PATH := "res://load-requests/resources/battle.preloads.tres"
const BATTLE_TIMING_PATH := "user://load_requests/battle.timing"

var _watched: LoadRequest
var _ratios: Array[float] = []
var _started_count: int = 0
var _changed_count: int = 0
var _finished_count: int = 0
var _failed_errors: Array[int] = []
var _setup_indices: Array[int] = []
var _setup_outside_tree: bool = true


func _run_tests() -> void:
	_write_resources()
	# The first test that loads: the files are not cached yet, so the dependency counts as a file.
	await _test_resource_step()
	_test_constants()
	_test_defaults()
	await _test_count_weights()
	await _test_custom_weights()
	await _test_profile_weights()
	await _test_custom_units()
	await _test_streaming()
	await _test_cancel()
	await _test_manifest_step()
	await _test_preloads_step()
	await _test_add_request()
	await _test_missing_file()
	await _test_empty_group()
	await _test_scene_step()
	await _test_scene_without_parent_and_cancel()
	await _test_spawn_step()
	_test_observer_constants()
	_test_observer_defaults()
	await _test_observer_bar()
	await _test_observer_text()
	await _test_observer_visibility()
	await _test_observer_route()
	await _test_observer_smoothing()
	# The loading cases of the guide as a whole. The level change is checked in res://scene-transitions/
	# (live request, custom steps, observers of the template); the Web case needs a build without threads.
	await _test_case_boot()
	await _test_case_streaming()
	await _test_case_combined()


func _write_resources() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var gradient := Gradient.new()
	ResourceSaver.save(gradient, GRADIENT_PATH)
	gradient.take_over_path(GRADIENT_PATH)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	ResourceSaver.save(texture, TEXTURE_PATH)
	var curve := Curve.new()
	ResourceSaver.save(curve, CURVE_PATH)
	# A scene of a root and SCENE_CHILDREN children, every child in a group.
	var scene_root := Node.new()
	scene_root.name = "Root"
	for index: int in SCENE_CHILDREN:
		var child := Node.new()
		child.name = "Child%d" % index
		child.add_to_group(&"load_request_built", true)
		scene_root.add_child(child)
		child.owner = scene_root
	var packed := PackedScene.new()
	packed.pack(scene_root)
	ResourceSaver.save(packed, SCENE_PATH)
	scene_root.free()
	# The local resources are freed when this function returns, so nothing is cached afterwards.


func _watch(request: LoadRequest) -> void:
	_watched = request
	_ratios.clear()
	_started_count = 0
	_changed_count = 0
	_finished_count = 0
	_failed_errors.clear()
	request.started.connect(_on_started)
	request.changed.connect(_on_changed)
	request.finished.connect(_on_finished)
	request.failed.connect(_on_failed)


func _unwatch() -> void:
	_watched = null


func _on_started() -> void:
	_started_count += 1


func _on_changed() -> void:
	_changed_count += 1
	_ratios.append(_watched.get_ratio())


func _on_finished() -> void:
	_finished_count += 1


func _on_failed(error: int) -> void:
	_failed_errors.append(error)


## Waits for the request to leave the running state (with a frame limit).
func _wait(request: LoadRequest) -> void:
	var frames: int = 0
	await get_tree().process_frame
	while request.get_state() == LoadRequest.STATE_RUNNING and frames < MAX_FRAMES:
		await get_tree().process_frame
		frames += 1


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _is_monotonic(values: Array[float]) -> bool:
	var previous: float = 0.0
	for value: float in values:
		if value < previous - 0.00001:
			return false
		previous = value
	return true


func _test_constants() -> void:
	expect_equal(LoadRequest.KIND_GROUP, 0, "KIND_GROUP")
	expect_equal(LoadRequest.KIND_RESOURCE, 1, "KIND_RESOURCE")
	expect_equal(LoadRequest.KIND_MANIFEST, 2, "KIND_MANIFEST")
	expect_equal(LoadRequest.KIND_PRELOADS, 3, "KIND_PRELOADS")
	expect_equal(LoadRequest.KIND_SCENE, 5, "KIND_SCENE")
	expect_equal(LoadRequest.KIND_SPAWN, 6, "KIND_SPAWN")
	expect_equal(LoadRequest.KIND_CUSTOM, 4, "KIND_CUSTOM")
	expect_equal(LoadRequest.KIND_MAX, 7, "KIND_MAX")
	expect_equal(LoadRequest.STATE_IDLE, 0, "STATE_IDLE")
	expect_equal(LoadRequest.STATE_RUNNING, 1, "STATE_RUNNING")
	expect_equal(LoadRequest.STATE_FINISHED, 2, "STATE_FINISHED")
	expect_equal(LoadRequest.STATE_FAILED, 3, "STATE_FAILED")
	expect_equal(LoadRequest.STATE_CANCELED, 4, "STATE_CANCELED")
	expect_equal(LoadRequest.STATE_MAX, 5, "STATE_MAX")
	expect_equal(LoadRequest.WEIGHT_MODE_COUNT, 0, "WEIGHT_MODE_COUNT")
	expect_equal(LoadRequest.WEIGHT_MODE_PROFILE, 1, "WEIGHT_MODE_PROFILE")
	expect_equal(LoadRequest.WEIGHT_MODE_CUSTOM, 2, "WEIGHT_MODE_CUSTOM")
	expect_equal(LoadRequest.WEIGHT_MODE_MAX, 3, "WEIGHT_MODE_MAX")


func _test_defaults() -> void:
	var request := LoadRequest.new()
	expect_equal(request.get_state(), LoadRequest.STATE_IDLE, "a new request is idle")
	expect_equal(request.get_kind(), LoadRequest.KIND_GROUP, "a new request is a group")
	expect(not request.is_running(), "a new request is not running")
	expect(not request.is_finished(), "a new request is not finished")
	expect_equal(request.get_error(), OK, "a new request has no error")
	expect_equal(request.weight_mode, LoadRequest.WEIGHT_MODE_COUNT, "weight_mode defaults to COUNT")
	expect(is_equal_approx(request.weight, 1.0), "weight defaults to 1.0")
	expect(request.keep_finished_steps, "keep_finished_steps defaults to true")
	expect(not request.indeterminate, "indeterminate defaults to false")
	expect(not request.weigh_files_by_size, "weigh_files_by_size defaults to false")
	expect_equal(request.status_text, "", "status_text defaults to empty")
	expect_equal(request.timing_profile, "", "timing_profile defaults to empty")
	expect_equal(request.get_completed_count(), 0, "completed_count defaults to 0")
	expect_equal(request.get_total_count(), 0, "total_count defaults to 0")
	expect_equal(request.get_steps().size(), 0, "a new group has no steps")
	expect(request.get_current_step() == null, "get_current_step is null without steps")
	expect(request.get_step(&"nothing") == null, "get_step is null for an unknown name")
	expect(request.get_resource("res://nothing.tres") == null, "get_resource is null for an unknown path")
	expect_equal(request.get_resources().size(), 0, "get_resources is empty")
	expect(is_equal_approx(request.get_ratio(), 0.0), "an idle group without units has ratio 0.0")
	request.status_text = "Own text"
	expect_equal(request.get_current_status_text(), "Own text", "get_current_status_text falls back to status_text")
	request.indeterminate = true
	expect(request.indeterminate, "indeterminate can be set")
	request.weigh_files_by_size = true
	expect(request.weigh_files_by_size, "weigh_files_by_size can be set")
	request.weight = 0.5
	expect(is_equal_approx(request.weight, 0.5), "weight can be set")
	request.timing_profile = TIMING_PATH
	expect_equal(request.timing_profile, TIMING_PATH, "timing_profile can be set")
	request.weight_mode = LoadRequest.WEIGHT_MODE_CUSTOM
	expect_equal(request.weight_mode, LoadRequest.WEIGHT_MODE_CUSTOM, "weight_mode can be set")


func _test_count_weights() -> void:
	var group := LoadRequest.new()
	var files := group.add_custom(&"files", 80)
	var extra := group.add_custom(&"extra", 20)
	expect_equal(group.get_steps().size(), 2, "the group has two steps")
	expect_equal(group.get_total_count(), 100, "total_count is the sum over the steps")
	_watch(group)
	group.start()
	files.complete_unit(80)
	await _frames(2)
	expect_equal(group.get_completed_count(), 80, "completed_count is the sum over the steps")
	expect(is_equal_approx(group.get_ratio(), 0.8), "COUNT: 80 of 100 units give 0.8")
	expect(is_equal_approx(files.get_ratio(), 1.0), "the finished step has ratio 1.0")
	extra.complete_unit(20)
	await _wait(group)
	expect_equal(group.get_state(), LoadRequest.STATE_FINISHED, "the group finished")
	expect(is_equal_approx(group.get_ratio(), 1.0), "the finished group has ratio 1.0")
	_unwatch()


func _test_custom_weights() -> void:
	var group := LoadRequest.new()
	group.weight_mode = LoadRequest.WEIGHT_MODE_CUSTOM
	var light := group.add_custom(&"light", 10)
	var heavy := group.add_custom(&"heavy", 10)
	light.weight = 1.0
	heavy.weight = 3.0
	expect(is_equal_approx(heavy.weight, 3.0), "weight of a step is stored")
	group.start()
	light.complete_unit(10)
	await _frames(2)
	expect(is_equal_approx(group.get_ratio(), 0.25), "CUSTOM: weights 1 and 3 give 0.25 after the first step")
	heavy.complete_unit(10)
	await _wait(group)
	expect(group.is_finished(), "the CUSTOM group finished")


func _test_profile_weights() -> void:
	var profile := ConfigFile.new()
	profile.set_value("durations", "short", 100)
	profile.set_value("durations", "long", 300)
	profile.save(TIMING_PATH)
	var group := LoadRequest.new()
	group.weight_mode = LoadRequest.WEIGHT_MODE_PROFILE
	group.timing_profile = TIMING_PATH
	var short_step := group.add_custom(&"short", 5)
	var long_step := group.add_custom(&"long", 5)
	group.start()
	short_step.complete_unit(5)
	await _frames(2)
	expect(is_equal_approx(group.get_ratio(), 0.25), "PROFILE: durations 100 and 300 give 0.25 after the short step")
	long_step.complete_unit(5)
	await _wait(group)
	expect(group.is_finished(), "the PROFILE group finished")
	var saved := ConfigFile.new()
	expect_equal(saved.load(TIMING_PATH), OK, "the timing profile can be loaded again")
	expect(saved.has_section("durations"), "the finished group saved the durations")
	expect(saved.has_section_key("durations", "short"), "the duration of the short step is saved under its name")
	expect(saved.has_section_key("durations", "long"), "the duration of the long step is saved under its name")


func _test_custom_units() -> void:
	var group := LoadRequest.new()
	var first := group.add_custom(&"first", 0)
	var second := group.add_custom(&"second")
	first.status_text = "First"
	second.status_text = "Second"
	expect_equal(first.get_kind(), LoadRequest.KIND_CUSTOM, "add_custom makes a custom step")
	expect_equal(first.get_name(), &"first", "get_name returns the name of the step")
	expect_equal(second.get_total_count(), 1, "the total of add_custom defaults to 1")
	expect(group.get_step(&"second") == second, "get_step finds a step by its name")
	expect(group.get_steps().size() == 2, "get_steps lists both steps")
	expect(group.get_steps()[0] == first, "get_steps keeps the order of adding")
	_watch(group)
	group.start()
	await _frames(2)
	expect(group.is_running(), "the group is running after start")
	expect_equal(_started_count, 1, "started was emitted once")
	expect(not first.is_finished(), "a custom step with a total of 0 does not finish")
	expect(group.get_current_step() == first, "get_current_step is the first unfinished step")
	expect_equal(group.get_current_status_text(), "First", "get_current_status_text of the current step")
	first.set_total_count(4)
	first.set_completed_count(3)
	await _frames(2)
	expect(is_equal_approx(first.get_ratio(), 0.75), "completed_count and total_count give the ratio 0.75")
	expect_equal(group.get_completed_count(), 3, "the group sums completed_count")
	expect_equal(group.get_total_count(), 5, "the group sums total_count")
	expect(_changed_count > 0, "changed was emitted")
	first.complete_unit()
	await _frames(2)
	expect(first.is_finished(), "the step finished when completed_count reached total_count")
	expect(group.get_current_step() == second, "get_current_step moves to the next step")
	expect_equal(group.get_current_status_text(), "Second", "get_current_status_text moves to the next step")
	group.indeterminate = true
	expect(group.indeterminate, "indeterminate of a running group")
	second.complete_unit()
	await _wait(group)
	expect(group.is_finished(), "the group finished")
	expect_equal(_finished_count, 1, "finished was emitted once")
	expect_equal(_failed_errors.size(), 0, "failed was not emitted")
	expect(group.get_current_step() == null, "get_current_step is null when everything is finished")
	_unwatch()


func _test_streaming() -> void:
	var group := LoadRequest.new()
	group.keep_finished_steps = false
	expect(not group.keep_finished_steps, "keep_finished_steps can be set to false")
	var burst := group.add_custom(&"burst")
	_watch(group)
	group.start()
	burst.complete_unit()
	await _wait(group)
	expect(group.is_finished(), "the streaming group finished")
	expect_equal(group.get_steps().size(), 0, "the finished step left the group")
	expect_equal(_started_count, 1, "started was emitted for the first burst")
	expect_equal(_finished_count, 1, "finished was emitted for the first burst")
	var next := group.add_custom(&"next")
	group.start()
	next.complete_unit()
	await _wait(group)
	expect(group.is_finished(), "the streaming group finished again")
	expect_equal(group.get_steps().size(), 0, "the second step left the group too")
	expect_equal(_started_count, 2, "started is emitted again for the second burst")
	expect_equal(_finished_count, 2, "finished is emitted again for the second burst")
	expect_equal(group.get_total_count(), 2, "the units of removed steps stay with the group")
	expect_equal(group.get_completed_count(), 2, "the completed units of removed steps stay with the group")
	expect(is_equal_approx(group.get_ratio(), 1.0), "the streaming group has ratio 1.0 when finished")
	_unwatch()
	var pair := LoadRequest.new()
	pair.keep_finished_steps = false
	var one := pair.add_custom(&"one")
	pair.add_custom(&"two")
	pair.start()
	one.complete_unit()
	await _frames(2)
	expect_equal(pair.get_steps().size(), 1, "the finished step left the running group")
	expect_equal(pair.get_completed_count(), 1, "completed_count does not drop when a step leaves")
	expect_equal(pair.get_total_count(), 2, "total_count does not drop when a step leaves")
	expect(is_equal_approx(pair.get_ratio(), 0.5), "the ratio does not drop when a step leaves")
	expect(pair.is_running(), "the group runs until the last step is done")


func _test_cancel() -> void:
	var group := LoadRequest.new()
	var unit := group.add_custom(&"unit", 5)
	_watch(group)
	group.start()
	group.cancel()
	expect_equal(group.get_state(), LoadRequest.STATE_CANCELED, "cancel sets STATE_CANCELED")
	unit.complete_unit(5)
	await _frames(5)
	expect_equal(group.get_state(), LoadRequest.STATE_CANCELED, "the canceled group stays canceled")
	expect_equal(_finished_count, 0, "finished does not follow cancel")
	expect_equal(_failed_errors.size(), 0, "failed does not follow cancel")
	expect(not group.is_running(), "a canceled group is not running")
	_unwatch()


func _test_resource_step() -> void:
	var request := LoadRequest.new()
	request.weigh_files_by_size = true
	var texture_step := request.add_resource(TEXTURE_PATH)
	var curve_step := request.add_resource(CURVE_PATH, "Curve", &"curve")
	expect_equal(texture_step.get_kind(), LoadRequest.KIND_RESOURCE, "add_resource makes a resource step")
	expect_equal(texture_step.get_name(), StringName(TEXTURE_PATH), "the step is named after the path")
	expect_equal(curve_step.get_name(), &"curve", "the step uses the given name")
	_watch(request)
	request.start()
	await _wait(request)
	expect_equal(request.get_state(), LoadRequest.STATE_FINISHED, "the request finished")
	expect_equal(texture_step.get_total_count(), 2, "the dependency counts as a file: total_count 2")
	expect_equal(texture_step.get_completed_count(), 2, "the file and its dependency completed")
	expect_equal(curve_step.get_total_count(), 1, "a file without dependencies: total_count 1")
	expect_equal(request.get_total_count(), 3, "the group sums the files")
	expect_equal(request.get_completed_count(), 3, "the group sums the completed files")
	expect(_ratios.size() > 0, "changed was emitted while loading")
	expect(_is_monotonic(_ratios), "get_ratio is monotonic at every changed")
	var last: float = _ratios.back()
	expect(is_equal_approx(last, 1.0), "the last recorded ratio is 1.0")
	expect(is_equal_approx(request.get_ratio(), 1.0), "the finished request has ratio 1.0")
	expect_equal(_started_count, 1, "started was emitted once")
	expect_equal(_finished_count, 1, "finished was emitted once")
	expect_equal(_failed_errors.size(), 0, "failed was not emitted")
	expect(request.get_resource(TEXTURE_PATH) is GradientTexture1D, "get_resource returns the loaded resource")
	expect(request.get_resource(CURVE_PATH) is Curve, "get_resource returns the second resource")
	expect(request.get_resource(GRADIENT_PATH) == null, "dependencies are not returned")
	var resources: Dictionary = request.get_resources()
	expect_equal(resources.size(), 2, "get_resources has both resources")
	expect(resources.has(TEXTURE_PATH), "get_resources is keyed by path")
	expect(resources[CURVE_PATH] is Curve, "get_resources maps a path to its resource")
	expect(request.get_step(&"curve") == curve_step, "get_step finds the resource step")
	_unwatch()


func _test_manifest_step() -> void:
	var manifest := FilesManifest.new()
	manifest.file_paths = PackedStringArray([GRADIENT_PATH, CURVE_PATH])
	var group := LoadRequest.new()
	var step := group.add_manifest(manifest, &"files")
	expect_equal(step.get_kind(), LoadRequest.KIND_MANIFEST, "add_manifest makes a manifest step")
	_watch(group)
	group.start()
	await _wait(group)
	expect(group.is_finished(), "the manifest group finished")
	expect_equal(step.get_total_count(), 2, "every file of the manifest is one unit")
	expect_equal(step.get_completed_count(), 2, "both files completed")
	expect(is_equal_approx(group.get_ratio(), 1.0), "ratio 1.0 after the manifest loaded")
	expect(group.get_resource(CURVE_PATH) is Curve, "get_resource returns a file of the manifest")
	expect_equal(group.get_resources().size(), 2, "get_resources has both files")
	expect(_is_monotonic(_ratios), "get_ratio is monotonic during the manifest step")
	_unwatch()


func _test_preloads_step() -> void:
	var preloads := Preloads.new()
	preloads.paths = PackedStringArray([CURVE_PATH])
	var keys: Dictionary[String, String] = {}
	keys["curve_key"] = CURVE_PATH
	preloads.keys = keys
	var group := LoadRequest.new()
	var step := group.add_preloads(preloads, &"preloads")
	expect_equal(step.get_kind(), LoadRequest.KIND_PRELOADS, "add_preloads makes a preloads step")
	_watch(group)
	group.start()
	await _wait(group)
	expect(group.is_finished(), "the preloads group finished")
	expect_equal(step.get_total_count(), 1, "each file of the paths is one unit")
	expect(ResourceDatabase.has_resource(CURVE_PATH), "the ResourceDatabase has the preloaded path")
	expect(ResourceDatabase.has_resource("curve_key"), "the ResourceDatabase has the key")
	ResourceDatabase.clear()
	_unwatch()


func _test_add_request() -> void:
	var inner := LoadRequest.new()
	var unit := inner.add_custom(&"unit", 2)
	var group := LoadRequest.new()
	var added := group.add_request(inner, &"inner_request")
	expect(added == inner, "add_request returns the added request")
	expect_equal(inner.get_name(), &"inner_request", "add_request renames the step")
	expect(group.get_step(&"inner_request") == inner, "the added request is a step of the group")
	_watch(group)
	group.start()
	unit.complete_unit(2)
	await _wait(group)
	expect(group.is_finished(), "the group with an added request finished")
	expect(inner.is_finished(), "the added request finished")
	expect(is_equal_approx(group.get_ratio(), 1.0), "ratio 1.0 after the added request finished")
	_unwatch()


func _test_missing_file() -> void:
	var group := LoadRequest.new()
	var missing := group.add_resource(MISSING_PATH)
	var good := group.add_resource(CURVE_PATH, "", &"good")
	_watch(group)
	group.start()
	await _wait(group)
	expect_equal(group.get_state(), LoadRequest.STATE_FAILED, "a missing file fails the request")
	expect_equal(_failed_errors.size(), 1, "failed was emitted once")
	expect(_failed_errors.size() > 0 and _failed_errors[0] != OK, "failed carries an error")
	expect(group.get_error() != OK, "get_error returns the first error")
	expect_equal(_finished_count, 0, "finished is not emitted after a failure")
	expect(missing.get_error() != OK, "the failed step has the error")
	expect(good.get_error() == OK, "the other step has no error")
	await _frames(5)
	expect(group.get_resource(CURVE_PATH) is Curve, "the other step keeps loading")
	expect(group.get_resource(MISSING_PATH) == null, "get_resource is null for the failed file")
	expect(not group.get_resources().has(MISSING_PATH), "get_resources leaves out failed files")
	_unwatch()


func _test_empty_group() -> void:
	var group := LoadRequest.new()
	_watch(group)
	group.start()
	expect(group.is_running(), "the state is running when start returns")
	await _wait(group)
	expect(group.is_finished(), "a group without steps finishes after start")
	expect_equal(_finished_count, 1, "finished is emitted when there is nothing to load")
	expect(is_equal_approx(group.get_ratio(), 1.0), "a finished group without units has ratio 1.0")
	_unwatch()


func _setup_unit(node: Node, index: int) -> void:
	_setup_outside_tree = _setup_outside_tree and not node.is_inside_tree()
	node.name = "Unit%d" % index
	_setup_indices.append(index)


func _test_scene_step() -> void:
	expect_equal(ProjectSettings.get_setting(BUDGET_SETTING), 8, "the frame budget defaults to 8 ms")
	ProjectSettings.set_setting(BUDGET_SETTING, 0)
	var parent := Node.new()
	add_child(parent)
	var request := LoadRequest.new()
	var arena := request.add_scene(SCENE_PATH, parent, &"arena")
	expect_equal(arena.get_kind(), LoadRequest.KIND_SCENE, "add_scene makes a scene step")
	expect_equal(arena.get_name(), &"arena", "the scene step uses the given name")
	expect(arena.get_node() == null, "get_node is null before the scene is built")
	_watch(request)
	request.start()
	var slices: int = 0
	var previous: int = 0
	var frames: int = 0
	while request.is_running() and frames < MAX_FRAMES:
		await get_tree().process_frame
		var count: int = arena.get_completed_count()
		if count > previous:
			slices += 1
		previous = count
		frames += 1
	expect(request.is_finished(), "the scene step finished")
	expect_equal(_finished_count, 1, "finished was emitted once")
	expect(slices >= SCENE_CHILDREN + 1, "budget 0: one node per frame")
	expect_equal(arena.get_total_count(), 1 + SCENE_CHILDREN + 1, "total_count: the file and the nodes")
	expect_equal(arena.get_completed_count(), 1 + SCENE_CHILDREN + 1, "completed_count: the file and the nodes")
	expect(_is_monotonic(_ratios), "get_ratio is monotonic while the scene is built")
	expect(is_equal_approx(request.get_ratio(), 1.0), "the finished scene step has ratio 1.0")
	var built: Node = arena.get_node()
	expect(built != null, "get_node returns the built root")
	if built != null:
		expect(built.get_parent() == parent, "the root was added to the parent")
		expect_equal(built.get_child_count(), SCENE_CHILDREN, "every child was built")
		expect_equal(built.scene_file_path, SCENE_PATH, "the root has the scene file path")
		expect(built.get_node(^"Child0").owner == built, "the children are owned by the root")
	expect_equal(get_tree().get_nodes_in_group(&"load_request_built").size(), SCENE_CHILDREN, "the groups of the scene are set")
	expect(request.get_resource(SCENE_PATH) is PackedScene, "get_resource returns the PackedScene")
	ProjectSettings.set_setting(BUDGET_SETTING, 8)
	parent.free()
	_unwatch()


func _test_scene_without_parent_and_cancel() -> void:
	var orphan := LoadRequest.new()
	var step := orphan.add_scene(SCENE_PATH)
	orphan.start()
	await _wait(orphan)
	expect(orphan.is_finished(), "a scene step without a parent finished")
	var root: Node = step.get_node()
	expect(root != null and root.get_parent() == null, "without a parent the root stays outside the tree")
	if root != null:
		root.free()
	expect(step.get_node() == null, "get_node is null after the root was freed")

	ProjectSettings.set_setting(BUDGET_SETTING, 0)
	var parent := Node.new()
	add_child(parent)
	var canceled := LoadRequest.new()
	var canceled_step := canceled.add_scene(SCENE_PATH, parent)
	canceled.start()
	var frames: int = 0
	while canceled_step.get_completed_count() < 3 and frames < MAX_FRAMES:
		await get_tree().process_frame
		frames += 1
	canceled.cancel()
	await _frames(3)
	expect_equal(canceled.get_state(), LoadRequest.STATE_CANCELED, "cancel while building")
	expect_equal(parent.get_child_count(), 0, "a canceled scene is not added")
	expect(canceled_step.get_node() == null, "a canceled scene step has no node")
	ProjectSettings.set_setting(BUDGET_SETTING, 8)
	parent.free()


func _test_spawn_step() -> void:
	ProjectSettings.set_setting(BUDGET_SETTING, 0)
	var unit := PackedScene.new()
	var unit_root := Node.new()
	unit.pack(unit_root)
	unit_root.free()
	var parent := Node.new()
	add_child(parent)
	_setup_indices.clear()
	_setup_outside_tree = true
	var request := LoadRequest.new()
	var spawn := request.add_spawn(unit, 20, parent, _setup_unit, &"units")
	expect_equal(spawn.get_kind(), LoadRequest.KIND_SPAWN, "add_spawn makes a spawn step")
	expect_equal(spawn.get_total_count(), 20, "total_count of a spawn step is the count")
	_watch(request)
	request.start()
	var frames: int = 0
	var in_step: bool = true
	while spawn.is_running() and frames < MAX_FRAMES:
		await get_tree().process_frame
		in_step = in_step and parent.get_child_count() == spawn.get_completed_count()
		frames += 1
	expect(request.is_finished(), "the spawn step finished")
	expect(in_step, "each instance is added as it is built")
	expect(frames >= 20, "budget 0: one instance per frame")
	expect_equal(spawn.get_completed_count(), 20, "completed_count counts the instances")
	expect_equal(_setup_indices.size(), 20, "setup was called for every instance")
	expect(_setup_indices.size() == 20 and _setup_indices[19] == 19, "setup gets the index")
	expect(_setup_outside_tree, "setup runs before add_child")
	expect(parent.get_node_or_null(^"Unit19") != null, "setup can name the instance")
	expect(spawn.get_node() == null, "get_node is null for a spawn step")
	expect(_is_monotonic(_ratios), "get_ratio is monotonic while spawning")
	_unwatch()

	var canceled := LoadRequest.new()
	canceled.add_spawn(unit, 1000, parent)
	canceled.start()
	await _frames(3)
	canceled.cancel()
	await _frames(1)
	var after: int = parent.get_child_count()
	await _frames(3)
	expect_equal(parent.get_child_count(), after, "cancel stops the spawning")
	expect(after < 1020, "the canceled spawn stopped early")

	var empty := LoadRequest.new()
	empty.add_spawn(unit, 0, parent)
	empty.start()
	await _wait(empty)
	expect(empty.is_finished(), "a spawn of 0 instances finishes at once")
	ProjectSettings.set_setting(BUDGET_SETTING, 8)
	parent.free()


# LoadRequestObserver


func _test_observer_constants() -> void:
	expect_equal(LoadRequestObserver.SOURCE_PROPERTY, 0, "SOURCE_PROPERTY is 0")
	expect_equal(LoadRequestObserver.SOURCE_RUNNING_TRANSITION, 1, "SOURCE_RUNNING_TRANSITION is 1")
	expect_equal(LoadRequestObserver.SOURCE_MAX, 2, "SOURCE_MAX is 2")
	expect_equal(LoadRequestObserver.DISPLAY_AUTO, 0, "DISPLAY_AUTO is 0")
	expect_equal(LoadRequestObserver.DISPLAY_RATIO, 1, "DISPLAY_RATIO is 1")
	expect_equal(LoadRequestObserver.DISPLAY_TEXT, 2, "DISPLAY_TEXT is 2")
	expect_equal(LoadRequestObserver.DISPLAY_VISIBLE_WHILE_RUNNING, 3, "DISPLAY_VISIBLE_WHILE_RUNNING is 3")
	expect_equal(LoadRequestObserver.DISPLAY_MAX, 4, "DISPLAY_MAX is 4")


func _test_observer_defaults() -> void:
	var observer := LoadRequestObserver.new()
	expect_equal(observer.source, LoadRequestObserver.SOURCE_PROPERTY, "source defaults to SOURCE_PROPERTY")
	expect(observer.progress == null, "progress defaults to null")
	expect_equal(observer.step, &"", "step defaults to empty")
	expect(observer.target.is_empty(), "target defaults to empty (the parent)")
	expect_equal(observer.display, LoadRequestObserver.DISPLAY_AUTO, "display defaults to DISPLAY_AUTO")
	expect_equal(observer.text_format, "{completed} / {total}", "text_format defaults to {completed} / {total}")
	expect_equal(observer.smoothing, 0.0, "smoothing defaults to 0")
	expect(is_equal_approx(observer.preview_ratio, 0.6), "preview_ratio defaults to 0.6")
	expect_equal(observer.preview_status_text, "Loading", "preview_status_text defaults to Loading")
	observer.preview_ratio = 2.0
	expect_equal(observer.preview_ratio, 1.0, "preview_ratio is clamped to 1")
	observer.smoothing = -1.0
	expect_equal(observer.smoothing, 0.0, "smoothing is not negative")
	observer.free()


func _test_observer_bar() -> void:
	var bar := ProgressBar.new()
	add_child(bar)
	bar.value = 30.0
	var observer := LoadRequestObserver.new()
	bar.add_child(observer)
	var request := LoadRequest.new()
	var server := request.add_custom(&"server")
	var files := request.add_custom(&"files", 3)
	server.indeterminate = true
	var updates: Array[LoadRequest] = []
	observer.updated.connect(func(shown: LoadRequest) -> void: updates.append(shown))
	observer.progress = request
	expect(observer.progress == request, "progress is set")
	expect(is_equal_approx(bar.value, 0.0), "an idle request shows an empty bar")
	request.start()
	expect(bar.indeterminate, "the bar is indeterminate while the current step is")
	server.complete_unit()
	files.complete_unit()
	expect(is_equal_approx(bar.value, 0.0), "nothing changes before the events arrive")
	await _frames(2)
	expect(is_equal_approx(bar.value, 50.0), "the bar shows the ratio after the event")
	expect(not bar.indeterminate, "the bar is determinate once the server answered")
	expect(updates.size() >= 2, "updated is emitted on started and changed")
	expect(not updates.is_empty() and updates.back() == request, "updated passes the shown request")
	files.complete_unit(2)
	await _wait(request)
	expect(is_equal_approx(bar.value, 100.0), "a finished request fills the bar")
	var other := LoadRequest.new()
	other.add_custom(&"only", 2)
	observer.progress = other
	expect(is_equal_approx(bar.value, 0.0), "another request is shown at once")
	await _frames(2)
	var count: int = updates.size()
	request.status_text = "Done"
	await _frames(2)
	expect_equal(updates.size(), count, "the previous request is not observed any more")
	bar.free()


func _test_observer_text() -> void:
	var label := Label.new()
	add_child(label)
	var observer := LoadRequestObserver.new()
	add_child(observer)
	observer.target = observer.get_path_to(label)
	expect(observer.target == observer.get_path_to(label), "target is set")
	var request := LoadRequest.new()
	observer.progress = request
	expect_equal(label.text, "", "no 0 / 0 while the total is not known")
	var files := request.add_custom(&"files", 4)
	files.status_text = "Streaming assets"
	request.start()
	files.complete_unit()
	await _frames(2)
	expect_equal(label.text, "1 / 4", "text_format shows the counts")
	observer.text_format = "{status}: {percent} %"
	expect_equal(label.text, "Streaming assets: 25 %", "status and percent")
	observer.step = &"world"
	expect(observer.progress == request, "step does not change progress")
	expect_equal(label.text, "", "a step that does not exist yet shows as idle")
	var world := request.add_custom(&"world", 2)
	world.status_text = "Building the world"
	world.complete_unit()
	await _frames(2)
	expect_equal(label.text, "Building the world: 50 %", "a step added later is found on the next change")
	files.complete_unit(3)
	world.complete_unit()
	await _wait(request)
	expect_equal(label.text, "Building the world: 100 %", "100 % only when finished")
	var queue := LoadRequest.new()
	queue.indeterminate = true
	queue.status_text = "Place in queue: 642"
	observer.step = &""
	observer.text_format = "{status}"
	observer.progress = queue
	expect_equal(label.text, "Place in queue: 642", "a status-only format shows without a total")
	observer.display = LoadRequestObserver.DISPLAY_TEXT
	expect_equal(observer.display, LoadRequestObserver.DISPLAY_TEXT, "display is set")
	observer.free()
	label.free()


func _test_observer_visibility() -> void:
	var spinner := Control.new()
	add_child(spinner)
	var observer := LoadRequestObserver.new()
	spinner.add_child(observer)
	var streaming := LoadRequest.new()
	streaming.keep_finished_steps = false
	observer.progress = streaming
	expect(not spinner.visible, "an idle request hides the spinner")
	var chunk := streaming.add_custom(&"chunk")
	streaming.start()
	expect(spinner.visible, "started shows the spinner at once")
	chunk.complete_unit()
	await _wait(streaming)
	expect(not spinner.visible, "finished hides the spinner")
	var next := streaming.add_custom(&"chunk")
	streaming.start()
	expect(spinner.visible, "the spinner shows again on the next start")
	next.complete_unit()
	await _wait(streaming)
	expect(not spinner.visible, "and hides again")
	spinner.free()


func _test_observer_route() -> void:
	var route := Line2D.new()
	route.points = PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10)])
	add_child(route)
	var path := Path2D.new()
	path.curve = Curve2D.new()
	path.curve.add_point(Vector2(0, 0))
	path.curve.add_point(Vector2(100, 0))
	add_child(path)
	var ship := PathFollow2D.new()
	expect(ship.loop, "the ship loops by default")
	path.add_child(ship)
	var request := LoadRequest.new()
	var files := request.add_custom(&"files", 4)
	var line_observer := LoadRequestObserver.new()
	line_observer.progress = request
	route.add_child(line_observer)
	var ship_observer := LoadRequestObserver.new()
	ship_observer.progress = request
	ship.add_child(ship_observer)
	expect_equal(route.get_point_count(), 1, "nothing loaded: the route is only its start point")
	request.start()
	files.complete_unit(3)
	await _frames(2)
	expect_equal(route.get_point_count(), 3, "three quarters of the route")
	expect(route.get_point_count() == 3 and route.get_point_position(2).is_equal_approx(Vector2(10, 5)), "the last point is interpolated")
	expect(is_equal_approx(ship.progress_ratio, 0.75), "the ship follows the ratio")
	line_observer.display = LoadRequestObserver.DISPLAY_VISIBLE_WHILE_RUNNING
	expect(route.get_point_count() == 3 and route.get_point_position(2) == Vector2(10, 10), "another display gives the line its points back")
	line_observer.display = LoadRequestObserver.DISPLAY_AUTO
	expect(route.get_point_count() == 3 and route.get_point_position(2).is_equal_approx(Vector2(10, 5)), "the ratio cuts the line again")
	route.remove_child(line_observer)
	expect(route.get_point_count() == 3 and route.get_point_position(2) == Vector2(10, 10), "the line gets its points back when the observer leaves")
	line_observer.free()
	files.complete_unit()
	await _wait(request)
	expect(is_equal_approx(ship.progress_ratio, 1.0), "the ship arrives when the request is finished")
	expect(is_equal_approx(ship.progress, 100.0), "a looping ship stays at the end")
	route.free()
	path.free()


func _test_observer_smoothing() -> void:
	var bar := ProgressBar.new()
	add_child(bar)
	var observer := LoadRequestObserver.new()
	observer.smoothing = 0.5
	bar.add_child(observer)
	var request := LoadRequest.new()
	var files := request.add_custom(&"files", 2)
	observer.progress = request
	request.start()
	files.complete_unit()
	await _frames(2)
	expect(bar.value < 50.0, "smoothing: the bar glides instead of jumping")
	expect(observer.is_processing_internal(), "smoothing processes while the bar moves")
	await get_tree().create_timer(0.7).timeout
	expect(is_equal_approx(bar.value, 50.0), "smoothing reaches the ratio")
	expect(not observer.is_processing_internal(), "no processing once the ratio is reached")
	request.cancel()
	bar.free()


# Loading cases


## Boot: a manifest and the main menu in one request; the menu is built outside the tree for change_scene_to_node().
func _test_case_boot() -> void:
	var bar := ProgressBar.new()
	add_child(bar)
	var observer := LoadRequestObserver.new()
	bar.add_child(observer)
	var boot := LoadRequest.new()
	var assets := boot.add_manifest(load(BOOT_MANIFEST_PATH), &"assets")
	var menu_step := boot.add_scene(MENU_PATH, null, &"menu")
	observer.progress = boot
	_watch(boot)
	boot.start()
	await _wait(boot)
	expect(boot.is_finished(), "boot: the request finished")
	expect_equal(assets.get_completed_count(), 2, "boot: both files of the manifest are loaded")
	var menu := menu_step.get_node()
	expect(menu != null and not menu.is_inside_tree(), "boot: the menu is built outside the tree")
	expect(menu != null and menu.get_node_or_null(^"Title") != null, "boot: the menu is built with its children")
	expect(boot.get_step(&"menu") == menu_step, "boot: get_step() finds the menu step by name")
	expect(_is_monotonic(_ratios), "boot: the ratio never goes back")
	expect(is_equal_approx(bar.value, 100.0), "boot: the observer filled the bar")
	_unwatch()
	if menu != null:
		menu.free()
	bar.free()


## Background streaming: chunk scenes are built into their parent and leave the request; a corner indicator follows the bursts.
func _test_case_streaming() -> void:
	var corner := Control.new()
	add_child(corner)
	var observer := LoadRequestObserver.new()
	corner.add_child(observer)
	var chunks := Node2D.new()
	add_child(chunks)
	var streaming := LoadRequest.new()
	streaming.keep_finished_steps = false
	observer.progress = streaming
	streaming.add_scene(CHUNK_PATH, chunks, &"chunk_0_0")
	streaming.add_scene(CHUNK_PATH, chunks, &"chunk_1_0")
	streaming.start()
	expect(corner.visible, "streaming: the indicator is visible while chunks load")
	await _wait(streaming)
	expect(streaming.is_finished(), "streaming: the first burst finished")
	expect_equal(chunks.get_child_count(), 2, "streaming: both chunks are in their parent")
	expect_equal(streaming.get_steps().size(), 0, "streaming: finished chunks left the request")
	expect(not corner.visible, "streaming: the indicator hides when the burst finished")
	streaming.add_scene(CHUNK_PATH, chunks, &"chunk_0_1")
	streaming.start()
	expect(corner.visible, "streaming: the indicator shows again for the next chunk")
	await _wait(streaming)
	expect_equal(chunks.get_child_count(), 3, "streaming: the next chunk is in its parent")
	expect(not corner.visible, "streaming: the indicator hides again")
	corner.free()
	chunks.free()


## Combined: preloads, a scene, 5000 spawns and a custom step completed by the scene step, weighted by a timing profile.
func _test_case_combined() -> void:
	DirAccess.remove_absolute(BATTLE_TIMING_PATH)
	var world := Node2D.new()
	add_child(world)
	var units := Node2D.new()
	world.add_child(units)
	for run: int in 2:
		var battle := LoadRequest.new()
		battle.timing_profile = BATTLE_TIMING_PATH
		battle.weight_mode = LoadRequest.WEIGHT_MODE_PROFILE
		battle.add_preloads(load(BATTLE_PRELOADS_PATH), &"assets")
		var arena := battle.add_scene(ARENA_PATH, world, &"arena")
		var soldiers := battle.add_spawn(load(UNIT_PATH), 5000, units, Callable(), &"soldiers")
		var navigation := battle.add_custom(&"navigation")
		arena.finished.connect(navigation.complete_unit)
		_watch(battle)
		battle.start()
		var frames: int = 0
		while battle.is_running() and frames < MAX_FRAMES:
			await get_tree().process_frame
			frames += 1
		var label := "combined run %d: " % (run + 1)
		expect(battle.is_finished(), label + "the request finished")
		expect(frames > 1, label + "the request ran over several frames")
		expect(arena.get_node() != null and arena.get_node().get_parent() == world, label + "the arena is in its parent")
		expect_equal(soldiers.get_completed_count(), 5000, label + "every soldier is spawned")
		expect_equal(units.get_child_count(), 5000 * (run + 1), label + "the soldiers are in their parent")
		expect(navigation.is_finished(), label + "the custom step finished after the arena")
		expect(FileAccess.file_exists(BATTLE_TIMING_PATH), label + "the timing profile is saved")
		expect(_is_monotonic(_ratios), label + "the ratio never goes back")
		expect(is_equal_approx(battle.get_ratio(), 1.0), label + "the ratio is 1.0 when finished")
		_unwatch()
	world.free()
	DirAccess.remove_absolute(BATTLE_TIMING_PATH)
