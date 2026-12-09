extends FeatureTest
## Full API test of Flex Container: every method, property, signal and enum. Same tests as scripts/cs/Test.cs.


func _make(size: Vector2, count: int) -> FlexContainer:
	var container := FlexContainer.new()
	container.gap = 0
	container.line_gap = 0
	add_child(container)
	for i in count:
		var child := Control.new()
		child.custom_minimum_size = Vector2(40, 20)
		container.add_child(child)
	container.size = size
	return container


func _child(container: FlexContainer, index: int) -> Control:
	return container.get_child(index)


func _run_tests() -> void:
	await _test_defaults()
	await _test_justify()
	await _test_grow_shrink()
	await _test_wrap()
	await _test_align_direction()
	_test_gap()


func _test_defaults() -> void:
	var c := _make(Vector2(200, 100), 3)
	await get_tree().process_frame
	expect_equal(c.direction, FlexContainer.DIRECTION_ROW, "default direction")
	expect_equal(c.wrap, FlexContainer.WRAP_NONE, "default wrap")
	expect_equal(c.justify, FlexContainer.JUSTIFY_START, "default justify")
	expect_equal(c.align_items, FlexContainer.ALIGN_STRETCH, "default align_items")
	expect_equal(_child(c, 0).flex_shrink, 1.0, "default flex_shrink")
	expect_equal(_child(c, 0).flex_basis, -1.0, "default flex_basis")
	expect_equal(_child(c, 0).flex_align_self, Control.FLEX_ALIGN_AUTO, "default flex_align_self")
	expect_equal(_child(c, 1).position.x, 40.0, "row start position")
	expect_equal(_child(c, 1).size.y, 100.0, "stretch fills cross axis")
	expect_equal(c.get_line_count(), 1, "one line")
	c.queue_free()


func _test_justify() -> void:
	var c := _make(Vector2(200, 100), 3)
	var expected := {
		FlexContainer.JUSTIFY_CENTER: [40.0, 120.0],
		FlexContainer.JUSTIFY_END: [80.0, 160.0],
		FlexContainer.JUSTIFY_SPACE_BETWEEN: [0.0, 160.0],
		FlexContainer.JUSTIFY_SPACE_EVENLY: [20.0, 140.0],
		FlexContainer.JUSTIFY_SPACE_AROUND: [13.0, 147.0],
	}
	for mode in expected:
		c.justify = mode
		await get_tree().process_frame
		expect_equal(_child(c, 0).position.x, expected[mode][0], "justify %d first" % mode)
		expect_equal(_child(c, 2).position.x, expected[mode][1], "justify %d last" % mode)
	c.queue_free()


func _test_grow_shrink() -> void:
	var c := _make(Vector2(200, 100), 3)
	_child(c, 0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_child(c, 1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	await get_tree().process_frame
	expect_equal(_child(c, 0).size.x, 80.0, "grow first")
	expect_equal(_child(c, 2).position.x, 160.0, "grow keeps last at the end")
	c.queue_free()

	var s := _make(Vector2(120, 100), 3)
	for i in 3:
		_child(s, i).custom_minimum_size = Vector2(20, 20)
		_child(s, i).flex_basis = 60
	await get_tree().process_frame
	s.size = Vector2(120, 100) # the desired size (sum of the bases) grew the container: restore
	await get_tree().process_frame
	expect_equal(_child(s, 0).size.x, 40.0, "shrink to fit")
	_child(s, 2).flex_shrink = 0
	await get_tree().process_frame
	expect_equal(_child(s, 0).size.x, 30.0, "shrink skips shrink 0 child")
	expect_equal(_child(s, 2).size.x, 60.0, "shrink 0 keeps basis")
	_child(s, 0).flex_shrink = -3
	_child(s, 0).flex_basis = -9
	expect_equal(_child(s, 0).flex_shrink, 0.0, "flex_shrink clamped")
	expect_equal(_child(s, 0).flex_basis, -1.0, "flex_basis clamped")
	s.queue_free()


func _test_wrap() -> void:
	var c := _make(Vector2(100, 200), 4)
	c.gap = 10
	c.line_gap = 5
	c.wrap = FlexContainer.WRAP_WRAP
	c.size = Vector2(100, 200) # the unwrapped desired size had grown the container
	await get_tree().process_frame
	expect_equal(c.get_line_count(), 2, "two lines")
	expect_equal(_child(c, 2).position, Vector2(0, 25), "second line position")
	expect_equal(c.get_combined_minimum_size().y, 45.0, "minimum height of two lines")
	c.wrap = FlexContainer.WRAP_REVERSE
	await get_tree().process_frame
	expect_equal(_child(c, 0).position.y, 180.0, "wrap reverse first line at the end")
	c.queue_free()


func _test_align_direction() -> void:
	var c := _make(Vector2(200, 100), 3)
	c.align_items = FlexContainer.ALIGN_CENTER
	_child(c, 2).flex_align_self = Control.FLEX_ALIGN_END
	await get_tree().process_frame
	expect_equal(_child(c, 0).position.y, 40.0, "align center")
	expect_equal(_child(c, 2).position.y, 80.0, "align_self end")
	c.direction = FlexContainer.DIRECTION_ROW_REVERSE
	await get_tree().process_frame
	expect_equal(_child(c, 0).position.x, 160.0, "row reverse")
	c.direction = FlexContainer.DIRECTION_COLUMN
	c.align_items = FlexContainer.ALIGN_STRETCH
	_child(c, 2).flex_align_self = Control.FLEX_ALIGN_AUTO
	await get_tree().process_frame
	expect_equal(_child(c, 2).position.y, 40.0, "column position")
	expect_equal(_child(c, 2).size.x, 200.0, "column stretch")
	c.direction = FlexContainer.DIRECTION_COLUMN_REVERSE
	await get_tree().process_frame
	expect_equal(_child(c, 0).position.y, 80.0, "column reverse")
	c.queue_free()


func _test_gap() -> void:
	var c := FlexContainer.new()
	add_child(c)
	var theme_gap := c.gap
	expect(not c.has_theme_constant_override("gap"), "gap without override reads the theme")
	c.gap = 11
	expect(c.has_theme_constant_override("gap"), "set gap creates the override")
	expect_equal(c.get_theme_constant("gap"), 11, "gap is the theme override")
	c.gap = -1
	expect(not c.has_theme_constant_override("gap"), "negative gap removes the override")
	expect_equal(c.gap, theme_gap, "gap back to the theme value")
	c.queue_free()
