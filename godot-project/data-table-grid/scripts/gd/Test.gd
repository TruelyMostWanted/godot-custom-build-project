extends FeatureTest
## Full API test of DataTableGrid (DataTableGrid, plus DataTable.get_sorted_rows). Same tests as scripts/cs/Test.cs.


class ReversedTable extends DataTable:
	func _get_sorted_rows(_column: int, _order: int) -> PackedInt32Array:
		var rows := PackedInt32Array()
		for row in get_row_count():
			rows.append(get_row_count() - 1 - row)
		return rows


class MillisecondGrid extends DataTableGrid:
	func _get_cell_text(row: int, column: int) -> String:
		return "%dms" % roundi(float(table.get_cell(row, column)) * 1000.0) if column == 0 else str(table.get_cell(row, column))

	func _parse_cell_text(_row: int, column: int, text: String) -> Variant:
		return text.trim_suffix("ms").to_float() / 1000.0 if column == 0 and text.ends_with("ms") else null


func _make_table(rows: int) -> DataTable:
	var table := DataTable.new()
	table.add_column(&"id", TYPE_INT)
	table.add_column(&"name", TYPE_STRING)
	table.add_column(&"tint", TYPE_COLOR)
	for i in rows:
		table.add_row({ "id": rows - i, "name": "Unit %d" % i, "tint": Color.RED })
	return table


func _run_tests() -> void:
	var table := _make_table(1000)
	var grid := DataTableGrid.new()
	grid.size = Vector2(400, 300)
	grid.table = table
	add_child(grid)

	# Defaults.
	expect(grid.editable, "editable by default")
	expect(grid.commit_edits, "commit_edits by default")
	expect(grid.sortable, "sortable by default")
	expect(grid.row_numbers_visible, "row numbers visible by default")
	expect(grid.column_titles_visible, "column titles visible by default")
	expect(grid.column_types_visible, "column types visible by default")
	expect(grid.select_mode == DataTableGrid.SELECT_MODE_ROWS, "SELECT_MODE_ROWS by default")
	expect(grid.sort_column == DataTableGrid.SORT_COLUMN_NONE, "unsorted by default")
	expect(grid.sort_order == DataTable.SORT_ORDER_ASCENDING, "ascending by default")
	expect(DataTableGrid.SORT_COLUMN_NONE == -1, "SORT_COLUMN_NONE is -1")

	# View mapping.
	expect(grid.get_table_row(10) == 10, "identity without sorting")
	grid.sort_column = 0
	expect(grid.get_table_row(0) == 999, "id 1 is the last table row")
	expect(grid.get_view_row(999) == 0, "and the first view row")
	expect(table.get_sorted_rows(0)[0] == 999, "DataTable.get_sorted_rows gives the same order")
	grid.sort_order = DataTable.SORT_ORDER_DESCENDING
	expect(grid.get_table_row(0) == 0, "descending puts id 1000 first")
	grid.sort_column = DataTableGrid.SORT_COLUMN_NONE

	# Columns.
	grid.set_column_width(1, 150)
	expect(grid.get_column_width(1) == 150, "column width set")
	grid.set_column_width(1, 0)
	expect(grid.get_column_width(1) > 0, "automatic width measured")
	grid.set_column_expand(1, true)
	expect(grid.is_column_expand(1), "column expands")
	grid.set_column_editable(0, false)
	expect(not grid.is_column_editable(0), "column read-only")
	expect(not grid.edit_cell(0, 0), "read-only column does not edit")

	# Selection.
	var changes := [0]
	grid.selection_changed.connect(func() -> void: changes[0] += 1)
	grid.select_cell(5, 1)
	expect(grid.get_selected_cell() == Vector2i(1, 5), "selected cell is (column, row)")
	expect(grid.is_row_selected(5), "its row is selected")
	grid.select_row(7, false)
	expect(grid.get_selected_rows() == PackedInt32Array([5, 7]), "rows added to the selection")
	grid.select_mode = DataTableGrid.SELECT_MODE_CELLS
	grid.select_row(3)
	expect(grid.get_selected_rows() == PackedInt32Array([3]), "cells mode selects the cells of row 3")
	grid.deselect_all()
	expect(grid.get_selected_rows().is_empty(), "nothing selected")
	expect(changes[0] >= 4, "selection_changed emitted")
	grid.select_mode = DataTableGrid.SELECT_MODE_ROWS

	# Selection follows inserted and removed rows.
	grid.select_row(10)
	table.insert_row(0, { "id": 0 })
	expect(grid.is_row_selected(11), "selection moved down with the inserted row")
	table.remove_rows(0, 1)
	expect(grid.is_row_selected(10), "and back up with the removed row")

	# Editing.
	var edited := []
	grid.cell_edited.connect(func(row: int, column: int, value: Variant) -> void: edited.append([row, column, value]))
	expect(grid.edit_cell(2, 1), "String cell edits")
	expect(grid.is_editing(), "editor open")
	grid.cancel_cell_edit()
	expect(not grid.is_editing(), "editor closed")
	expect(edited.is_empty(), "cancel does not report")
	grid.edit_cell(2, 2)
	grid.submit_cell_edit(Color.BLUE)
	expect(table.get_cell(2, 2) == Color.BLUE, "Color cell written")
	expect(edited.size() == 1, "cell_edited once")
	grid.editable = false
	expect(not grid.edit_cell(2, 1), "not editable grid")
	grid.editable = true

	# Editor value (set_cell_edit_value / get_cell_edit_value).
	grid.edit_cell(2, 1)
	expect(grid.get_cell_edit_value() == "Unit 2", "the edit value starts as the cell value")
	grid.set_cell_edit_value("Renamed")
	expect(grid.get_cell_edit_value() == "Renamed", "the editor reports its value")
	grid.cancel_cell_edit()
	expect(table.get_cell(2, 1) == "Unit 2", "cancel leaves the cell unchanged")

	# New signals.
	var pasted := []
	grid.cells_pasted.connect(func(rows: PackedInt32Array, columns: PackedInt32Array, values: Array) -> void: pasted.append([rows, columns, values]))
	grid.cells_pasted.emit(PackedInt32Array([1]), PackedInt32Array([1]), ["Pasted"])
	expect(pasted == [[PackedInt32Array([1]), PackedInt32Array([1]), ["Pasted"]]], "cells_pasted carries rows, columns and values")
	var empty_clicks := [0]
	grid.empty_clicked.connect(func(_at_position: Vector2, _mouse_button_index: int) -> void: empty_clicks[0] += 1)
	grid.empty_clicked.emit(Vector2(10, 10), MOUSE_BUTTON_RIGHT)
	expect(empty_clicks[0] == 1, "empty_clicked emitted")

	# Custom storage sorting (DataTable._get_sorted_rows).
	var reversed := ReversedTable.new()
	reversed.add_column(&"id", TYPE_INT)
	reversed.add_row({ "id": 1 })
	reversed.add_row({ "id": 2 })
	reversed.add_row({ "id": 3 })
	expect(reversed.get_sorted_rows(0) == PackedInt32Array([2, 1, 0]), "get_sorted_rows uses the override")

	# Scrolling.
	grid.ensure_cell_visible(990, 1)
	var rect := grid.get_cell_rect(990, 1)
	expect(rect.position.y >= 0.0 and rect.end.y <= grid.size.y, "row 990 scrolled into view")

	# Display options.
	grid.row_numbers_visible = false
	grid.column_titles_visible = false
	grid.column_types_visible = false
	expect(not grid.row_numbers_visible and not grid.column_titles_visible and not grid.column_types_visible, "display options off")

	# Theme items of the default theme.
	expect(grid.has_theme_stylebox(&"selected_focus"), "theme stylebox selected_focus")
	expect(grid.has_theme_icon(&"sort_ascending"), "theme icon sort_ascending")
	expect(grid.has_theme_color(&"guide_color"), "theme color guide_color")

	# Own text format (DataTableGrid._get_cell_text, _parse_cell_text).
	var seconds := DataTable.new()
	seconds.add_column(&"time", TYPE_FLOAT)
	seconds.add_row({ "time": 1.5 })
	var ms_grid := MillisecondGrid.new()
	ms_grid.size = Vector2(300, 100)
	ms_grid.table = seconds
	add_child(ms_grid)
	expect(ms_grid.get_tooltip(ms_grid.get_cell_rect(0, 0).get_center()) == "1500ms", "_get_cell_text is shown")
	ms_grid.edit_cell(0, 0)
	var editor: LineEdit = ms_grid.find_children("*", "LineEdit", true, false)[0]
	expect(editor.text == "1500ms", "the editor starts with the text of _get_cell_text")
	editor.text = "2500ms"
	editor.text_changed.emit("2500ms")
	ms_grid.edit_cell(0, 0) # Opening an editor applies the open one.
	ms_grid.cancel_cell_edit()
	expect(is_equal_approx(float(seconds.get_cell(0, 0)), 2.5), "_parse_cell_text reads the typed text")
	ms_grid.queue_free()

	grid.queue_free()
