extends FeatureTest
## Full API test of Node Tables (Node.create_node_table, DataTable.create_from_nodes). Same tests as scripts/cs/Test.cs.

const CSV_PATH := "user://node_tables_test.csv"


func _run_tests() -> void:
	_test_modes()
	_test_paths()
	_test_filters()
	_test_exclude()
	_test_script_class()
	_test_apply()
	_test_file_round_trip()


# Level (Node) with Player (Node2D), Hud (Control) and Unit (NodeTableUnit) with Unit/Shadow (Node2D).
func _make_level() -> Node:
	var level := Node.new()
	level.name = "Level"
	var player := Node2D.new()
	player.name = "Player"
	player.position = Vector2(10, 20)
	level.add_child(player)
	var hud := Control.new()
	hud.name = "Hud"
	hud.visible = false
	level.add_child(hud)
	var unit := NodeTableUnit.new()
	unit.name = "Unit"
	level.add_child(unit)
	var shadow := Node2D.new()
	shadow.name = "Shadow"
	unit.add_child(shadow)
	add_child(level)
	return level


func _paths(table: DataTable) -> PackedStringArray:
	var paths := PackedStringArray()
	for row in table.get_row_count():
		paths.append(table.get_cell(row, 0))
	return paths


func _test_modes() -> void:
	var level := _make_level()
	var children := level.create_node_table(Node.NODE_TABLE_CHILDREN)
	expect_equal(_paths(children), PackedStringArray(["Player", "Hud", "Unit"]), "NODE_TABLE_CHILDREN has one row per child")
	var descendants := level.create_node_table(Node.NODE_TABLE_DESCENDANTS)
	expect_equal(_paths(descendants), PackedStringArray(["Player", "Hud", "Unit", "Unit/Shadow"]), "NODE_TABLE_DESCENDANTS is in tree order")
	var self_and_children := level.create_node_table(Node.NODE_TABLE_SELF_AND_CHILDREN)
	expect_equal(_paths(self_and_children), PackedStringArray([".", "Player", "Hud", "Unit"]), "NODE_TABLE_SELF_AND_CHILDREN starts with the node itself")
	var all := level.create_node_table(Node.NODE_TABLE_SELF_AND_DESCENDANTS)
	expect_equal(all.get_row_count(), 5, "NODE_TABLE_SELF_AND_DESCENDANTS has every node")
	expect_equal(all.get_column_name(0), &"node_path", "node_path is the first column")
	expect_equal(all.key_column, &"node_path", "node_path is the key column")
	expect_equal(all.get_value("Player", &"position"), Vector2(10, 20), "a cell holds the property value")
	level.free()


func _test_paths() -> void:
	var level := _make_level()
	var absolute := level.create_node_table(Node.NODE_TABLE_CHILDREN, PackedStringArray(["p:visible"]), false)
	var prefix := str(level.get_path())
	expect_equal(absolute.get_cell(0, 0), prefix + "/Player", "use_relative_paths false gives absolute paths")
	var unit := level.get_node("Unit")
	var relative := unit.create_node_table(Node.NODE_TABLE_SELF_AND_CHILDREN)
	expect_equal(_paths(relative), PackedStringArray([".", "Shadow"]), "relative paths start at the calling node")
	level.free()


func _test_filters() -> void:
	var level := _make_level()
	var table := level.create_node_table(Node.NODE_TABLE_CHILDREN, PackedStringArray(["p:visible", "c:Node2D", "t:Color"]))
	expect_equal(table.get_column_name(1), &"visible", "p: comes first in filter order")
	expect_equal(table.get_column_name(2), &"position", "c:Node2D follows with its own properties")
	expect(table.find_column(&"modulate") > 2, "t:Color adds the Color properties")
	expect(table.find_column(&"process_mode") == -1, "properties outside the filter are no columns")
	var hud_row := table.find_row("Hud")
	expect(not table.has_cell(hud_row, table.find_column(&"skew")), "a node without the property has an absent cell")
	expect_equal(table.get_value("Hud", &"visible"), false, "a Control has the visible cell")
	expect_equal(table.get_column_type(table.find_column(&"position")), TYPE_VECTOR2, "the column type comes from the first present value")
	var options := SerializerOptions.new()
	options.property_filter = PackedStringArray(["position", "c:Node2D"])
	var same := DataTable.create_from_nodes(level, Node.NODE_TABLE_CHILDREN, options)
	expect_equal(same.get_column_count(), 5, "an entry without prefix is p: and duplicates appear once")
	level.free()


func _test_exclude() -> void:
	var level := _make_level()
	var options := SerializerOptions.new()
	options.property_filter = PackedStringArray(["c:Node", "c:CanvasItem", "c:Control"])
	options.filter_mode = SerializerOptions.FILTER_EXCLUDE
	var table := DataTable.create_from_nodes(level, Node.NODE_TABLE_CHILDREN, options)
	expect(table.find_column(&"visible") == -1, "FILTER_EXCLUDE removes the matches")
	expect(table.find_column(&"position") != -1, "FILTER_EXCLUDE keeps the other stored properties")
	level.free()


func _test_script_class() -> void:
	var level := _make_level()
	var table := level.create_node_table(Node.NODE_TABLE_CHILDREN, PackedStringArray(["c:NodeTableUnit"]))
	expect_equal(table.get_column_count(), 3, "c: takes a GDScript class_name")
	expect_equal(table.get_column_name(1), &"speed", "the first script property")
	expect_equal(table.get_value("Unit", &"lives"), 3, "the script property value")
	expect(not table.has_cell(table.find_row("Player"), 2), "a node without the script has absent cells")
	level.free()


func _test_apply() -> void:
	var level := _make_level()
	var table := level.create_node_table(Node.NODE_TABLE_DESCENDANTS, PackedStringArray(["p:visible", "p:position", "p:lives"]))
	table.set_value("Player", &"position", Vector2(5, 6))
	table.set_value("Hud", &"visible", true)
	table.set_value("Unit", &"lives", 9)
	var shadow: Node2D = level.get_node("Unit/Shadow")
	shadow.position = Vector2(1, 1)
	table.erase_cell(table.find_row("Unit/Shadow"), table.find_column(&"position"))
	expect_equal(level.apply_node_table(table), OK, "apply_node_table returns OK")
	var player: Node2D = level.get_node("Player")
	expect_equal(player.position, Vector2(5, 6), "a changed cell is written back")
	var hud: Control = level.get_node("Hud")
	expect_equal(hud.visible, true, "a changed bool cell is written back")
	var unit: NodeTableUnit = level.get_node("Unit")
	expect_equal(unit.lives, 9, "a script property is written back")
	expect_equal(shadow.position, Vector2(1, 1), "an absent cell leaves the property unchanged")
	expect_equal(table.apply_to_nodes(level), OK, "apply_to_nodes is the same as apply_node_table")
	level.free()


func _test_file_round_trip() -> void:
	var level := _make_level()
	var table := level.create_node_table(Node.NODE_TABLE_CHILDREN, PackedStringArray(["p:visible", "p:lives"]))
	table.set_value("Hud", &"visible", true)
	table.set_value("Unit", &"lives", 7)
	expect_equal(table.save(CSV_PATH), OK, "a node table saves as CSV")
	var loaded := DataTable.load_table(CSV_PATH)
	expect(loaded != null, "the CSV loads back")
	expect_equal(level.apply_node_table(loaded), OK, "the loaded table applies")
	var hud: Control = level.get_node("Hud")
	expect_equal(hud.visible, true, "the loaded bool cell is written back")
	var unit: NodeTableUnit = level.get_node("Unit")
	expect_equal(unit.lives, 7, "the loaded int cell is written back")
	DirAccess.remove_absolute(CSV_PATH)
	level.free()
