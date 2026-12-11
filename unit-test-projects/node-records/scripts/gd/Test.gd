extends FeatureTest
## Full API test of Node Records and the path calls of Node: collect, apply, scopes, selections, node variables. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	await get_tree().process_frame
	_test_collect_keys()
	_test_collect_selection()
	_test_collect_scope()
	_test_apply()
	_test_node_variables()
	_test_path_calls()


## Builds Level (at /root/Level) with Spawners/RatSpawner, Spawners/BatSpawner, Chests/Chest and Player.
func _make_level() -> Node2D:
	var level := Node2D.new()
	level.name = "Level"
	get_tree().root.add_child(level)
	var spawners := Node2D.new()
	spawners.name = "Spawners"
	level.add_child(spawners)
	var rat := RecordSpawner.new()
	rat.name = "RatSpawner"
	rat.enemy_id = &"rat"
	rat.count = 5
	spawners.add_child(rat)
	var bat := RecordSpawner.new()
	bat.name = "BatSpawner"
	bat.enemy_id = &"bat"
	bat.count = 2
	spawners.add_child(bat)
	var chests := Node2D.new()
	chests.name = "Chests"
	level.add_child(chests)
	var chest := RecordChest.new()
	chest.name = "Chest"
	chest.spawner = rat
	chests.add_child(chest)
	var player := Node2D.new()
	player.name = "Player"
	level.add_child(player)
	return level


func _free_level(level: Node) -> void:
	get_tree().root.remove_child(level)
	level.free()


func _test_collect_keys() -> void:
	var level := _make_level()
	var records := NodeRecords.collect(level)
	expect_equal(records.size(), 3, "collect gives one record per node with a chosen variable")
	expect_equal(records[0].keys(), ["node_path", "type", "script", "enemy_id", "count"], "a record starts with node_path, type, script, then the variables")
	expect_equal(records[0]["node_path"], "Spawners/RatSpawner", "node_path is relative to the node passed")
	expect_equal(records[0]["type"], "Marker2D", "type is the engine class")
	expect(String(records[0]["script"]).ends_with("Spawner.gd"), "script is the script path")
	expect_equal(records[0]["enemy_id"], "rat", "enemy_id is written as text")
	expect_equal(records[0]["count"], 5, "count is written as an int")
	expect_equal(records[1]["node_path"], "Spawners/BatSpawner", "records follow the tree order")
	expect_equal(records[2]["node_path"], "Chests/Chest", "the chest comes after the spawners")
	expect_equal(records[2].keys(), ["node_path", "type", "script", "spawner"], "the chest record holds its node variable")
	var own := NodeRecords.collect(level.get_node("Spawners/RatSpawner"), null, NodeRecords.SCOPE_SELF_AND_DESCENDANTS)
	expect_equal(own[0]["node_path"], ".", "the node passed is \".\" in its own record")
	_free_level(level)


func _test_collect_selection() -> void:
	var level := _make_level()
	var selection := PropertySelection.new()
	selection.classes = PackedStringArray(["RecordSpawner"])
	selection.properties = PackedStringArray(["enemy_id"])
	var records := NodeRecords.collect(level, selection)
	expect_equal(records.size(), 2, "a script class counts as a node class")
	expect_equal(records[0].keys(), ["node_path", "type", "script", "enemy_id"], "only the chosen variable is in the record")
	var markers := PropertySelection.new()
	markers.classes = PackedStringArray(["Marker2D"])
	markers.properties = PackedStringArray(["position"])
	var positions := NodeRecords.collect(level, markers)
	expect_equal(positions.size(), 2, "a built-in class chooses the nodes of that class")
	expect(positions[0].has("position"), "a built-in variable like position is chosen")
	var options := DataMapperOptions.new()
	options.selection = selection
	expect_equal(NodeRecords.collect(level, null, NodeRecords.SCOPE_SELF_AND_DESCENDANTS, options)[0].keys().size(), 4, "the selection of the options is used without a selection")
	_free_level(level)


func _test_collect_scope() -> void:
	var level := _make_level()
	expect_equal(NodeRecords.SCOPE_CHILDREN, 0, "SCOPE_CHILDREN value")
	expect_equal(NodeRecords.SCOPE_DESCENDANTS, 1, "SCOPE_DESCENDANTS value")
	expect_equal(NodeRecords.SCOPE_SELF_AND_CHILDREN, 2, "SCOPE_SELF_AND_CHILDREN value")
	expect_equal(NodeRecords.SCOPE_SELF_AND_DESCENDANTS, 3, "SCOPE_SELF_AND_DESCENDANTS value")
	expect_equal(NodeRecords.collect(level.get_node("Spawners"), null, NodeRecords.SCOPE_CHILDREN).size(), 2, "SCOPE_CHILDREN takes the direct children")
	expect_equal(NodeRecords.collect(level, null, NodeRecords.SCOPE_DESCENDANTS).size(), 3, "SCOPE_DESCENDANTS skips the node itself")
	expect_equal(NodeRecords.collect(level.get_node("Chests"), null, NodeRecords.SCOPE_SELF_AND_CHILDREN).size(), 1, "SCOPE_SELF_AND_CHILDREN takes the node and its children")
	_free_level(level)


func _test_apply() -> void:
	var level := _make_level()
	var records := NodeRecords.collect(level)
	records[1]["count"] = 9
	var result := NodeRecords.apply(level, records)
	expect_equal(result.get_value(), 3, "apply gives the number of applied records")
	expect_equal(result.get_warnings().size(), 0, "a clean round trip has no warnings")
	expect_equal(level.get_node("Spawners/BatSpawner").get("count"), 9, "apply writes count")
	var bad := [{"node_path": "Missing", "type": "Marker2D"}, {"node_path": "Spawners/RatSpawner", "type": "Area2D", "count": 4}]
	var missing := NodeRecords.apply(level, bad)
	expect_equal(missing.get_value(), 0, "records without a node or of another type are not counted")
	expect_equal(missing.get_warnings().size(), 2, "each of them is one warning")
	expect_equal(level.get_node("Spawners/RatSpawner").get("count"), 5, "a record of another type writes nothing")
	_free_level(level)


func _test_node_variables() -> void:
	var level := _make_level()
	var rat := level.get_node("Spawners/RatSpawner")
	var chest: RecordChest = level.get_node("Chests/Chest")
	var records := NodeRecords.collect(level)
	expect(String(records[2]["spawner"]).ends_with("RatSpawner"), "a node variable is written as a path")
	chest.spawner = null
	NodeRecords.apply(level, records)
	expect(chest.spawner == rat, "the path is read back to the same node")
	_free_level(level)


func _test_path_calls() -> void:
	var level := _make_level()
	var player := level.get_node("Player")
	expect_equal(String(player.get_path_from_node(level)), "Player", "get_path_from_node gives the path from the node")
	expect_equal(String(player.get_path_from_root()), "Level/Player", "get_path_from_root gives the path from the root")
	expect_equal(String(player.get_path_from_window()), "Level/Player", "get_path_from_window gives the path from the window")
	expect_equal(String(player.get_path_from_viewport()), "Level/Player", "get_path_from_viewport gives the path from the viewport")
	expect_equal(String(player.get_path_to_root()), "../..", "get_path_to_root gives the path to the root")
	expect_equal(String(player.get_path_to_window()), "../..", "get_path_to_window gives the path to the window")
	expect_equal(String(player.get_path_to_viewport()), "../..", "get_path_to_viewport gives the path to the viewport")
	_free_level(level)
