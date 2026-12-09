extends Node
## Minimal example of Node Tables: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Node-Tables


func _ready() -> void:
	var level := Node.new()
	level.name = "Level"
	add_child(level)
	var player := Node2D.new()
	player.name = "Player"
	level.add_child(player)
	var hud := Control.new()
	hud.name = "Hud"
	level.add_child(hud)

	# A table of the descendants: node_path, visible, then every property Control declares.
	var table := level.create_node_table(Node.NODE_TABLE_DESCENDANTS, PackedStringArray(["p:visible", "c:Control"]))
	print("Columns: ", table.get_column_count())
	print("Hud visible: ", table.get_value("Hud", &"visible"))

	# Change cells and write them back.
	table.set_value("Hud", &"visible", false)
	table.set_value("Player", &"visible", false)
	level.apply_node_table(table)
	print("Hud visible after apply: ", hud.visible)

	# The same with SerializerOptions: every Color property, saved as CSV.
	var options := SerializerOptions.new()
	options.property_filter = PackedStringArray(["t:Color"])
	var colors := DataTable.create_from_nodes(level, Node.NODE_TABLE_DESCENDANTS, options)
	colors.save("user://node_tables_example.csv")
	print("Color columns: ", colors.get_column_count() - 1)
	DirAccess.remove_absolute("user://node_tables_example.csv")
	get_tree().quit()
