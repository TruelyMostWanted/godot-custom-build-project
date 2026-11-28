extends FeatureTest
## Full API test of Load Requests (LoadRequest): every method, property, signal and enum value. Same tests as scripts/cs/Test.cs.
## Signals are emitted on the main thread after the message queue flushed, so the tests wait for frames.

const DIR := "user://load_requests"
const GRADIENT_PATH := "user://load_requests/gradient.tres"
const TEXTURE_PATH := "user://load_requests/texture.tres"
const CURVE_PATH := "user://load_requests/curve.tres"
const MISSING_PATH := "user://load_requests/missing.tres"
const TIMING_PATH := "user://load_requests/timing.cfg"
const MAX_FRAMES := 600

var _watched: LoadRequest
var _ratios: Array[float] = []
var _started_count: int = 0
var _changed_count: int = 0
var _finished_count: int = 0
var _failed_errors: Array[int] = []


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
	expect_equal(LoadRequest.KIND_CUSTOM, 4, "KIND_CUSTOM")
	expect_equal(LoadRequest.KIND_MAX, 5, "KIND_MAX")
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
