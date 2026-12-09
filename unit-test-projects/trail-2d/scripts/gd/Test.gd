extends FeatureTest
## Full API test of Trail 2d (Trail2D: properties, methods, enum, Line2D look, limits). Same tests as scripts/cs/Test.cs.
## Movement is driven by the frame delta, so the checks use wide ranges instead of exact values.

const SPEED: float = 400.0


func _run_tests() -> void:
	_test_class_and_defaults()
	_test_property_roundtrip()
	_test_saved_properties()
	await _test_lifetime()
	await _test_max_length()
	await _test_emitting()
	await _test_local_coords()
	await _test_clear_and_line_look()


func _make_trail() -> Array:
	var mover: Node2D = Node2D.new()
	var trail: Trail2D = Trail2D.new()
	mover.add_child(trail)
	add_child(mover)
	return [mover, trail]


func _move(mover: Node2D, seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		var delta: float = get_process_delta_time()
		mover.position.x += SPEED * delta
		elapsed += delta
		await get_tree().process_frame


func _test_class_and_defaults() -> void:
	var trail: Trail2D = Trail2D.new()
	expect(ClassDB.class_exists(&"Trail2D"), "Trail2D is registered")
	expect(ClassDB.is_parent_class(&"Trail2D", &"Line2D"), "Trail2D inherits Line2D")
	expect(trail.emitting, "emitting is true by default")
	expect_equal(trail.limit_mode, Trail2D.LIMIT_MODE_LIFETIME, "limit_mode is LIFETIME by default")
	expect_equal(trail.lifetime, 0.5, "lifetime is 0.5 by default")
	expect_equal(trail.max_length, 200.0, "max_length is 200 by default")
	expect_equal(trail.min_section_length, 4.0, "min_section_length is 4 by default")
	expect(not trail.local_coords, "local_coords is false by default")
	expect_equal(trail.get_point_count(), 0, "a new trail has no points")
	expect_equal(trail.get_current_length(), 0.0, "a new trail has length 0")
	expect_equal(Trail2D.LIMIT_MODE_LIFETIME, 0, "LIMIT_MODE_LIFETIME is 0")
	expect_equal(Trail2D.LIMIT_MODE_MAX_LENGTH, 1, "LIMIT_MODE_MAX_LENGTH is 1")
	trail.free()


func _test_property_roundtrip() -> void:
	var trail: Trail2D = Trail2D.new()
	trail.emitting = false
	trail.limit_mode = Trail2D.LIMIT_MODE_MAX_LENGTH
	trail.lifetime = 1.5
	trail.max_length = 80.0
	trail.min_section_length = 10.0
	trail.local_coords = true
	expect(not trail.emitting, "emitting set")
	expect_equal(trail.limit_mode, Trail2D.LIMIT_MODE_MAX_LENGTH, "limit_mode set")
	expect_equal(trail.lifetime, 1.5, "lifetime set")
	expect_equal(trail.max_length, 80.0, "max_length set")
	expect_equal(trail.min_section_length, 10.0, "min_section_length set")
	expect(trail.local_coords, "local_coords set")
	trail.lifetime = -1.0
	expect_equal(trail.lifetime, 0.0, "a negative lifetime is clamped to 0")
	trail.max_length = -1.0
	expect_equal(trail.max_length, 0.0, "a negative max_length is clamped to 0")
	trail.free()


func _test_saved_properties() -> void:
	var trail: Trail2D = Trail2D.new()
	var points_stored: bool = false
	for property in trail.get_property_list():
		if property.name == "points" or property.name == "closed":
			points_stored = points_stored or (property.usage & PROPERTY_USAGE_STORAGE) != 0
	expect(not points_stored, "points and closed are not saved, the trail rebuilds them")
	trail.free()


func _test_lifetime() -> void:
	var nodes: Array = _make_trail()
	var mover: Node2D = nodes[0]
	var trail: Trail2D = nodes[1]
	trail.lifetime = 0.3
	trail.min_section_length = 2.0
	await _move(mover, 1.0)
	expect(trail.get_point_count() >= 2, "a moving node leaves a trail")
	expect(trail.get_point_position(0).is_equal_approx(Vector2.ZERO), "point 0 is the head at the node")
	expect(trail.get_point_position(trail.get_point_count() - 1).x < 0.0, "the tail lies behind the node")
	var expected: float = SPEED * trail.lifetime
	expect(trail.get_current_length() > expected * 0.5 and trail.get_current_length() < expected * 1.5, "the length is about speed x lifetime (%s)" % trail.get_current_length())
	await get_tree().create_timer(0.6).timeout
	expect_equal(trail.get_point_count(), 0, "a node at rest loses its trail after the lifetime")
	mover.free()


func _test_max_length() -> void:
	var nodes: Array = _make_trail()
	var mover: Node2D = nodes[0]
	var trail: Trail2D = nodes[1]
	trail.limit_mode = Trail2D.LIMIT_MODE_MAX_LENGTH
	trail.max_length = 60.0
	trail.min_section_length = 2.0
	await _move(mover, 0.8)
	expect(absf(trail.get_current_length() - 60.0) < 0.5, "the length is clamped to max_length (%s)" % trail.get_current_length())
	await get_tree().create_timer(0.4).timeout
	expect(absf(trail.get_current_length() - 60.0) < 0.5, "a trail limited by length does not shrink with time")
	mover.free()


func _test_emitting() -> void:
	var nodes: Array = _make_trail()
	var mover: Node2D = nodes[0]
	var trail: Trail2D = nodes[1]
	trail.lifetime = 0.3
	await _move(mover, 0.5)
	trail.emitting = false
	await _move(mover, 0.1)
	expect(not trail.get_point_position(0).is_equal_approx(Vector2.ZERO), "the head stays behind when emitting is off")
	await get_tree().create_timer(0.6).timeout
	expect_equal(trail.get_point_count(), 0, "the trail runs out when emitting is off")
	trail.emitting = true
	expect_equal(trail.get_point_count(), 0, "emitting on starts a fresh trail")
	mover.free()


func _test_local_coords() -> void:
	var holder: Node2D = Node2D.new()
	var mover: Node2D = Node2D.new()
	var global_trail: Trail2D = Trail2D.new()
	var local_trail: Trail2D = Trail2D.new()
	local_trail.local_coords = true
	global_trail.lifetime = 5.0
	local_trail.lifetime = 5.0
	mover.add_child(global_trail)
	mover.add_child(local_trail)
	holder.add_child(mover)
	add_child(holder)
	await _move(holder, 0.5)
	expect(global_trail.get_current_length() > SPEED * 0.2, "global points record the movement of the parent's parent")
	expect_equal(local_trail.get_current_length(), 0.0, "local points ignore it")
	holder.free()


func _test_clear_and_line_look() -> void:
	var nodes: Array = _make_trail()
	var mover: Node2D = nodes[0]
	var trail: Trail2D = nodes[1]
	trail.width = 12.0
	trail.default_color = Color.RED
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	trail.width_curve = curve
	var gradient: Gradient = Gradient.new()
	trail.gradient = gradient
	expect_equal(trail.width, 12.0, "width comes from Line2D")
	expect_equal(trail.default_color, Color.RED, "default_color comes from Line2D")
	expect(trail.width_curve == curve, "width_curve comes from Line2D")
	expect(trail.gradient == gradient, "gradient comes from Line2D")
	await _move(mover, 0.3)
	expect(trail.get_point_count() >= 2, "the trail has points before clear")
	trail.clear()
	expect_equal(trail.get_point_count(), 0, "clear() removes the points")
	expect_equal(trail.get_current_length(), 0.0, "clear() resets the length")
	mover.free()
