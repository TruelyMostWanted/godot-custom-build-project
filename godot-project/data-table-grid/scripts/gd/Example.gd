extends Node
## Minimal example of DataTableGrid: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Data-Table-Grid


func _ready() -> void:
	# Show a table.
	var table := DataTable.new()
	table.add_column(&"name", TYPE_STRING)
	table.add_column(&"hp", TYPE_INT)
	table.add_column(&"alive", TYPE_BOOL)
	table.add_row({ "name": "Archer", "hp": 40, "alive": true })
	table.add_row({ "name": "Knight", "hp": 55, "alive": true })
	table.add_row({ "name": "Mage", "hp": 30, "alive": false })
	var grid := DataTableGrid.new()
	grid.table = table
	grid.custom_minimum_size = Vector2(400, 200)
	add_child(grid)
	print("The grid shows the table: ", grid.table == table)

	# Sort the view, not the data.
	grid.sort_column = table.find_column(&"hp")
	grid.sort_order = DataTable.SORT_ORDER_DESCENDING
	var top_row: int = grid.get_table_row(0)
	print("First shown row: ", table.get_cell(top_row, 0))
	print("First table row: ", table.get_cell(0, 0))

	# React to edits.
	grid.cell_edited.connect(_on_cell_edited)
	grid.edit_cell(0, 1)
	grid.submit_cell_edit(45)
	print("Archer hp: ", table.get_cell(0, 1))

	# Let the owner write (undo history): commit_edits off.
	grid.commit_edits = false
	grid.edit_cell(1, 1)
	grid.submit_cell_edit(60)
	print("Knight hp stays: ", table.get_cell(1, 1))

	# Selection in table rows.
	grid.select_mode = DataTableGrid.SELECTION_KIND_ROWS
	grid.select_row(0)
	grid.select_row(2, false)
	print("Selected rows: ", grid.get_selected_rows())

	# Page the view: two rows per page, the second page. The selection stays in table rows.
	grid.row_limit = 2
	grid.row_offset = 2
	print("Rows in the view: ", grid.get_shown_row_count(), ", selected: ", grid.get_selected_row_count())
	grid.row_limit = 0
	grid.row_offset = 0

	# Requests: the grid asks, the owner removes.
	grid.rows_removal_requested.connect(_on_rows_removal_requested.bind(table))
	grid.rows_removal_requested.emit(PackedInt32Array([2]))
	print("Rows left: ", table.get_row_count())

	grid.queue_free()
	get_tree().quit()


func _on_cell_edited(row: int, column: int, value: Variant) -> void:
	print("Edited ", row, ", ", column, ": ", value)


func _on_rows_removal_requested(rows: PackedInt32Array, table: DataTable) -> void:
	table.remove_rows(rows[0], rows.size())
