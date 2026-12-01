extends FeatureTest
## Full API test of Container Separation: separation, h_separation, v_separation and margin_* properties. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_box_container()
	_test_split_container()
	_test_flow_container()
	_test_grid_container()
	_test_margin_container()
	_test_tree_less_getter()
	_test_revert()
	_test_theme_variation()
	_test_layout_follows_value()
	_test_scene_round_trip()
	_test_old_scene()
	_test_property_list()


func _test_box_container() -> void:
	var box := HBoxContainer.new()
	add_child(box)
	var inherited: int = box.get_theme_constant("separation")
	expect_equal(box.separation, inherited, "separation returns the theme value")
	expect(not box.has_theme_constant_override("separation"), "reading does not create an override")
	box.separation = inherited + 6
	expect_equal(box.separation, inherited + 6, "separation can be set")
	expect_equal(box.get_theme_constant("separation"), inherited + 6, "set writes the theme constant override")
	expect(box.has_theme_constant_override("separation"), "set creates the override")
	box.separation = -3
	expect_equal(box.separation, -3, "negative separation is allowed")
	box.queue_free()


func _test_split_container() -> void:
	var split := HSplitContainer.new()
	add_child(split)
	expect_equal(split.separation, split.get_theme_constant("separation"), "split separation returns the theme value")
	split.separation = 30
	expect_equal(split.separation, 30, "split separation can be set")
	expect(split.has_theme_constant_override("separation"), "split set creates the override")
	split.queue_free()


func _test_flow_container() -> void:
	var flow := HFlowContainer.new()
	add_child(flow)
	expect_equal(flow.h_separation, flow.get_theme_constant("h_separation"), "flow h_separation returns the theme value")
	expect_equal(flow.v_separation, flow.get_theme_constant("v_separation"), "flow v_separation returns the theme value")
	flow.h_separation = 11
	flow.v_separation = 12
	expect_equal(flow.h_separation, 11, "flow h_separation can be set")
	expect_equal(flow.v_separation, 12, "flow v_separation can be set")
	flow.queue_free()


func _test_grid_container() -> void:
	var grid := GridContainer.new()
	add_child(grid)
	expect_equal(grid.h_separation, grid.get_theme_constant("h_separation"), "grid h_separation returns the theme value")
	expect_equal(grid.v_separation, grid.get_theme_constant("v_separation"), "grid v_separation returns the theme value")
	grid.h_separation = 7
	grid.v_separation = 9
	expect_equal(grid.get_h_separation(), 7, "get_h_separation returns the set value")
	expect_equal(grid.get_v_separation(), 9, "get_v_separation returns the set value")
	grid.queue_free()


func _test_margin_container() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	expect_equal(margin.margin_left, 0, "margin_left defaults to the theme value")
	margin.margin_left = 1
	margin.margin_top = 2
	margin.margin_right = 3
	margin.margin_bottom = 4
	expect_equal(margin.get_margin_size(SIDE_LEFT), 1, "margin_left sets the left margin")
	expect_equal(margin.get_margin_size(SIDE_TOP), 2, "margin_top sets the top margin")
	expect_equal(margin.get_margin_size(SIDE_RIGHT), 3, "margin_right sets the right margin")
	expect_equal(margin.get_margin_size(SIDE_BOTTOM), 4, "margin_bottom sets the bottom margin")
	margin.queue_free()


func _test_tree_less_getter() -> void:
	var box := VBoxContainer.new()
	expect(box.separation > 0, "getter outside the tree returns the default theme value, not 0")
	box.separation = 21
	expect_equal(box.separation, 21, "setter outside the tree works")
	add_child(box)
	expect_equal(box.separation, 21, "the value stays after entering the tree")
	box.queue_free()


func _test_revert() -> void:
	var box := HBoxContainer.new()
	add_child(box)
	var inherited: int = box.separation
	expect(not box.property_can_revert("separation"), "no revert without an override")
	box.separation = inherited + 10
	expect(box.property_can_revert("separation"), "revert is offered with an override")
	expect_equal(box.property_get_revert("separation"), inherited, "revert value is the theme value")
	box.separation = inherited
	expect(not box.has_theme_constant_override("separation"), "setting the theme value in the tree removes the override")
	box.queue_free()


func _test_theme_variation() -> void:
	var theme := Theme.new()
	theme.set_type_variation("WideBox", "HBoxContainer")
	theme.set_constant("separation", "WideBox", 30)
	var holder := Control.new()
	holder.theme = theme
	add_child(holder)
	var box := HBoxContainer.new()
	box.theme_type_variation = "WideBox"
	holder.add_child(box)
	expect_equal(box.separation, 30, "separation follows the theme type variation")
	box.separation = 5
	expect_equal(box.separation, 5, "the override wins over the variation")
	box.remove_theme_constant_override("separation")
	expect_equal(box.separation, 30, "removing the override shows the variation again")
	holder.queue_free()


func _test_layout_follows_value() -> void:
	var box := HBoxContainer.new()
	add_child(box)
	var first := Control.new()
	var second := Control.new()
	first.custom_minimum_size = Vector2(10, 10)
	second.custom_minimum_size = Vector2(10, 10)
	box.add_child(first)
	box.add_child(second)
	box.separation = 5
	expect_equal(box.get_combined_minimum_size().x, 25.0, "minimum size at separation 5")
	box.separation = 20
	expect_equal(box.get_combined_minimum_size().x, 40.0, "minimum size at separation 20")
	box.queue_free()


func _test_scene_round_trip() -> void:
	var box := HBoxContainer.new()
	box.name = "Box"
	box.separation = 13
	var packed := PackedScene.new()
	packed.pack(box)
	var state := packed.get_state()
	var names: Array[String] = []
	for index in state.get_node_property_count(0):
		names.append(state.get_node_property_name(0, index))
	expect("theme_override_constants/separation" in names, "the scene stores the override")
	expect(not ("separation" in names), "the scene does not store the property")
	var copy: HBoxContainer = packed.instantiate()
	expect_equal(copy.separation, 13, "the instantiated scene has the value")
	copy.free()
	box.free()


func _test_old_scene() -> void:
	var old := HBoxContainer.new()
	old.name = "Old"
	old.set("theme_override_constants/separation", 21)
	var packed := PackedScene.new()
	packed.pack(old)
	var copy: HBoxContainer = packed.instantiate()
	expect_equal(copy.separation, 21, "an old scene (override only) reads through the property")
	copy.free()
	old.free()


func _test_property_list() -> void:
	var box := HBoxContainer.new()
	var found := false
	for info in box.get_property_list():
		if info.name == "separation":
			found = true
			expect((info.usage & PROPERTY_USAGE_STORAGE) == 0, "separation is not stored")
			expect((info.usage & PROPERTY_USAGE_EDITOR) != 0, "separation is shown in the inspector")
	expect(found, "separation is in the property list")
	box.free()
