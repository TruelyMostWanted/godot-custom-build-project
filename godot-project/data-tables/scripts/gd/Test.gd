extends FeatureTest
## Full API test of Data Tables (DataTable): every method, property, signal and enum. Same tests as scripts/cs/Test.cs.

var _signals: Array = []


func _run_tests() -> void:
	_test_columns()
	_test_rows_and_cells()
	_test_absent_cells()
	_test_column_arrays()
	_test_signals()
	_test_column_type()
	_test_schema()
	_test_find_and_sort()
	_test_validate()
	_test_records()
	_test_csv()
	_test_save_and_load()
	_test_storage_virtuals()
	_test_rename_and_retype_virtuals()
	_test_names_and_columns()
	_test_bulk_rows()
	_test_find_row()
	_test_create_from_class()
	_test_table_grid()
	_test_table_container()


func _make_units() -> DataTable:
	var table := DataTable.new()
	table.add_column(&"id", TYPE_INT)
	table.add_column(&"name", TYPE_STRING)
	table.add_column(&"hp", TYPE_INT)
	table.add_row({ "id": 1, "name": "Archer", "hp": 40 })
	table.add_row({ "id": 2, "name": "Knight" })
	table.add_row({ "id": 3, "name": "Mage", "hp": 30 })
	return table


func _test_columns() -> void:
	var table := DataTable.new()
	expect(table.schema == null, "a new table has no schema")
	table.add_column(&"id", TYPE_INT)
	expect(table.schema != null, "the first column creates the schema")
	table.add_column(&"any")
	table.add_column(&"name", TYPE_STRING, 1)
	expect_equal(table.get_column_count(), 3, "add_column adds columns")
	expect_equal(table.get_column_name(1), &"name", "add_column inserts at the position")
	expect_equal(table.get_column_type(0), TYPE_INT, "get_column_type returns the type")
	expect_equal(table.get_column_type(2), TYPE_NIL, "a column without a type is TYPE_NIL")
	expect_equal(table.find_column(&"any"), 2, "find_column finds a column")
	expect_equal(table.find_column(&"missing"), -1, "find_column returns -1")
	expect_equal(table.schema.get_columns().size(), 3, "columns are fields of the schema")
	table.rename_column(2, &"value")
	expect_equal(table.schema.find_column(&"value"), 2, "rename_column renames the field")
	table.remove_column(1)
	expect_equal(table.get_column_count(), 2, "remove_column removes the column")
	expect_equal(table.schema.get_columns().size(), 2, "remove_column removes the field")


func _test_rows_and_cells() -> void:
	var table := _make_units()
	expect_equal(table.get_row_count(), 3, "add_row adds rows")
	expect_equal(table.get_cell(0, 1), "Archer", "get_cell reads a cell")
	table.set_cell(0, 2, "45")
	expect_equal(table.get_cell(0, 2), 45, "set_cell converts text to the column type")
	table.set_cell(0, 2, 46.0)
	expect_equal(table.get_cell(0, 2), 46, "set_cell converts a whole float to int")
	table.insert_row(0, { "name": "Scout" })
	expect_equal(table.get_row_count(), 4, "insert_row inserts a row")
	expect_equal(table.get_cell(1, 1), "Archer", "insert_row moves the rows down")
	table.remove_rows(0)
	expect_equal(table.get_cell(0, 1), "Archer", "remove_rows removes one row by default")
	table.remove_rows(1, 2)
	expect_equal(table.get_row_count(), 1, "remove_rows removes several rows")
	table.set_row(0, { "id": 9, "hp": 31 })
	expect_equal(table.get_row(0), { "id": 9, "hp": 31 }, "set_row replaces the row")


func _test_absent_cells() -> void:
	var table := _make_units()
	expect(not table.has_cell(1, 2), "a key the row does not have is an absent cell")
	expect_equal(table.get_cell(1, 2), null, "get_cell of an absent cell is null")
	expect(not table.get_row(1).has("hp"), "get_row leaves absent cells out")
	table.erase_cell(0, 2)
	expect(not table.has_cell(0, 2), "erase_cell makes a cell absent")
	table.add_column(&"note")
	table.set_cell(0, 3, null)
	expect(table.has_cell(0, 3), "null is a value in a column without a type")


func _test_column_arrays() -> void:
	var table := _make_units()
	table.add_column(&"alive", TYPE_BOOL)
	table.add_column(&"speed", TYPE_FLOAT)
	table.add_column(&"tint", TYPE_COLOR)
	table.set_cell(0, 3, true)
	table.set_cell(0, 4, 1.5)
	table.set_cell(0, 5, Color.RED)
	expect_equal(table.get_column_values(2), PackedInt64Array([40, 0, 30]), "an int column is a PackedInt64Array")
	expect(table.get_column_values(1) is PackedStringArray, "a String column is a PackedStringArray")
	expect_equal(table.get_column_values(3), PackedByteArray([1, 0, 0]), "a bool column is a PackedByteArray")
	expect_equal(table.get_column_values(4), PackedFloat64Array([1.5, 0.0, 0.0]), "a float column is a PackedFloat64Array")
	expect_equal(table.get_column_values(5), [Color.RED, null, null], "other columns are an Array")


func _test_signals() -> void:
	var table := _make_units()
	table.cells_changed.connect(_on_signal.bind("cells_changed"))
	table.rows_inserted.connect(_on_signal.bind("rows_inserted"))
	table.rows_removed.connect(_on_signal.bind("rows_removed"))
	table.columns_changed.connect(_on_signal.bind("columns_changed"))
	table.changed.connect(_on_signal.bind("changed"))
	_signals.clear()
	table.set_cell(1, 2, 50)
	expect_equal(_signals, [[1, 2, 1, 1, "cells_changed"], ["changed"]], "set_cell emits cells_changed and changed")
	_signals.clear()
	table.add_row()
	expect_equal(_signals[0], [3, 1, "rows_inserted"], "add_row emits rows_inserted")
	_signals.clear()
	table.remove_rows(0, 2)
	expect_equal(_signals[0], [0, 2, "rows_removed"], "remove_rows emits rows_removed")
	_signals.clear()
	table.add_column(&"level", TYPE_INT)
	expect_equal(_signals[0], ["columns_changed"], "add_column emits columns_changed")
	_signals.clear()
	table.sort_rows(0)
	expect_equal(_signals[0], [0, 0, 2, 4, "cells_changed"], "sort_rows emits cells_changed for all cells")


func _on_signal(...args: Array) -> void:
	_signals.append(args)


func _test_column_type() -> void:
	var table := _make_units()
	var to_text: DataTableValidation = table.set_column_type(2, TYPE_STRING)
	expect(to_text.is_valid(), "every int converts to String")
	expect_equal(table.get_cell(0, 2), "40", "set_column_type converts the cells")
	var to_int: DataTableValidation = table.set_column_type(1, TYPE_INT)
	expect_equal(to_int.get_issue_count(), 3, "names do not convert to int")
	expect_equal(to_int.get_issue_kind(0), DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "the issue is a type mismatch")
	expect(not table.has_cell(0, 1), "a cell that does not convert becomes absent")


func _test_schema() -> void:
	var table := _make_units()
	var level := DataTableColumn.new()
	level.name = &"level"
	level.type = TYPE_INT
	table.schema.add_column(level)
	expect_equal(table.get_column_count(), 4, "a field added to the schema adds a column")
	table.schema.remove_column(1)
	expect_equal(table.get_column_name(1), &"hp", "a field removed from the schema removes its column")
	var shared := DataTableSchema.create_from_dictionary({ "hp": TYPE_INT, "id": TYPE_INT })
	table.schema = shared
	expect_equal(table.get_cell(0, 0), 40, "a new schema keeps cells of fields with the same name")
	var other := DataTable.new()
	other.schema = shared
	table.add_column(&"name", TYPE_STRING)
	expect_equal(other.get_column_count(), 3, "tables with one schema share their columns")
	table.schema = null
	expect_equal(table.get_column_count(), 0, "a null schema removes all columns")


func _test_find_and_sort() -> void:
	var table := _make_units()
	table.add_row({ "id": 4, "name": "Rogue", "hp": 30 })
	expect_equal(table.find_rows(2, 30), PackedInt32Array([2, 3]), "find_rows finds equal cells")
	expect_equal(table.find_rows(2, "40"), PackedInt32Array([0]), "find_rows converts the value")
	table.sort_rows(2)
	expect_equal(table.get_column_values(0), PackedInt64Array([3, 4, 1, 2]), "sort_rows is stable, absent cells last")
	table.sort_rows(2, DataTable.SORT_ORDER_DESCENDING)
	expect_equal(table.get_column_values(0), PackedInt64Array([1, 3, 4, 2]), "SORT_ORDER_DESCENDING sorts largest first")
	table.sort_rows(1, DataTable.SORT_ORDER_ASCENDING)
	expect_equal(table.get_cell(3, 1), "Rogue", "SORT_ORDER_ASCENDING sorts smallest first")


func _test_validate() -> void:
	var table := _make_units()
	expect(table.validate().is_valid(), "a table without rules is valid")
	table.schema.get_column(&"hp").required = true
	var options := DataTableValidationOptions.new()
	options.max_issues = 10
	var validation: DataTableValidation = table.validate(options)
	expect_equal(validation.get_issue_count(), 1, "validate reports the missing hp")
	expect_equal(validation.get_issue_kind(0), DataTableValidation.ISSUE_KIND_MISSING_COLUMN, "the issue is a missing field")


func _test_records() -> void:
	var records: Array = [{ "id": 1, "speed": 1.5 }, { "id": 2, "speed": 2, "tag": "x" }, { "id": 3, "tag": 7 }]
	var table := DataTable.create_from_records(records)
	expect_equal(table.get_column_count(), 3, "the columns are the union of the keys")
	expect_equal(table.get_column_type(1), TYPE_NIL, "int and float give a Variant column")
	expect_equal(typeof(table.get_cell(1, 1)), TYPE_INT, "an int value keeps its type")
	expect_equal(table.get_column_type(2), TYPE_NIL, "mixed types give a Variant column")
	expect(not table.has_cell(0, 2), "a missing key is an absent cell")
	var result: Array = table.rows
	expect_equal(result[2], { "id": 3, "tag": 7 }, "rows leaves absent cells out")


func _test_csv() -> void:
	var csv := CSV.new()
	csv.data = [PackedStringArray(["1", "Archer", "40"]), PackedStringArray(["2", "Knight", ""])]
	csv.header = PackedStringArray(["id", "name", "hp"])
	var schema := DataTableSchema.create_from_dictionary({ "id": TYPE_INT, "hp": TYPE_INT })
	var table := DataTable.create_from_csv(csv, schema)
	expect_equal(table.get_column_type(2), TYPE_INT, "create_from_csv takes types from the schema")
	expect_equal(table.get_column_type(1), TYPE_STRING, "other CSV columns are String")
	expect(not table.has_cell(1, 2), "an empty typed CSV cell is absent")
	var written: CSV = table.to_csv()
	expect_equal(written.header, PackedStringArray(["id", "name", "hp"]), "to_csv writes the header")
	expect_equal(written.get_row(1), PackedStringArray(["2", "Knight", ""]), "to_csv writes absent cells empty")


func _test_save_and_load() -> void:
	var table := _make_units()
	var path := "user://data_tables_test.tres"
	expect_equal(ResourceSaver.save(table, path), OK, "a table saves as .tres")
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as DataTable
	expect_equal(loaded.rows, table.rows, "a loaded table has the same rows")
	expect(not loaded.has_cell(1, 2), "absent cells stay absent")
	DirAccess.remove_absolute(path)


func _test_storage_virtuals() -> void:
	var table := RowsTable.new()
	table.add_column(&"id", TYPE_INT)
	table.add_row({ "id": 2 })
	table.add_row()
	table.add_row({ "id": 1 })
	expect_equal(table.cells.size(), 3, "rows go through _insert_rows")
	expect_equal(table.get_cell(2, 0), 1, "cells go through _set_cell and _get_cell")
	expect(not table.has_cell(1, 0), "_has_cell tells absent cells")
	table.sort_rows(0)
	expect_equal(table.get_column_values(0), PackedInt64Array([1, 2, 0]), "get_column_values and sort_rows work over the virtuals")
	table.remove_rows(0)
	expect_equal(table.get_row_count(), 2, "rows are removed through _remove_rows")


func _test_rename_and_retype_virtuals() -> void:
	var table := RowsTable.new()
	table.add_column(&"hp", TYPE_INT)
	table.add_row({ "hp": 40 })
	table.rename_column(0, &"health")
	expect_equal(table.renames, PackedStringArray(["hp>health"]), "rename_column calls _rename_column while the old name is still set")
	expect_equal(table.get_column_name(0), &"health", "the column is renamed after _rename_column")
	table.set_column_type(0, TYPE_STRING)
	expect_equal(table.get_column_type(0), TYPE_STRING, "set_column_type changes the type when _retype_column returns true")
	expect_equal(table.get_cell(0, 0), "40", "_retype_column converted the cells in place")


func _test_names_and_columns() -> void:
	var table := DataTable.new()
	expect_equal(table.table_name, &"", "table_name defaults to empty")
	expect_equal(table.row_name, &"", "row_name defaults to empty")
	table.table_name = &"units"
	table.row_name = &"unit"
	expect_equal(table.table_name, &"units", "table_name is stored")
	expect_equal(table.row_name, &"unit", "row_name is stored")
	table.add_columns({ "id": TYPE_INT, "name": TYPE_STRING })
	expect_equal(table.get_column_count(), 2, "add_columns adds every column")
	expect_equal(table.get_column_types(), { "id": TYPE_INT, "name": TYPE_STRING }, "get_column_types lists the types by name")
	expect_equal(table.columns.size(), 2, "columns lists a DataTableColumn per column")
	expect_equal(table.columns[1].name, &"name", "a column has the name of its column")


func _test_bulk_rows() -> void:
	var table := DataTable.new()
	table.add_columns({ "id": TYPE_INT, "name": TYPE_STRING })
	var inserted := [0]
	table.rows_inserted.connect(func(_row: int, _count: int) -> void: inserted[0] += 1)
	table.add_rows([{ "id": 1, "name": "Archer" }, { "id": 2, "name": "Knight" }])
	expect_equal(table.get_row_count(), 2, "add_rows adds every row")
	table.insert_rows(1, [{ "id": 8, "name": "Mage" }, { "id": 9, "name": "Rogue" }])
	expect_equal(table.get_row_count(), 4, "insert_rows adds the rows at the position")
	expect_equal(table.get_cell(1, 0), 8, "the first inserted row is at the position")
	expect_equal(inserted[0], 2, "add_rows and insert_rows emit rows_inserted once each")
	table.clear_rows()
	expect_equal(table.get_row_count(), 0, "clear_rows removes all rows")
	expect_equal(table.get_column_count(), 2, "clear_rows keeps the columns")


func _test_find_row() -> void:
	var table := DataTable.new()
	table.add_columns({ "id": TYPE_INT, "name": TYPE_STRING })
	table.add_rows([{ "id": 1, "name": "Archer" }, { "id": 2, "name": "Knight" }])
	table.schema.key_column = &"id"
	expect_equal(table.schema.key_column, &"id", "key_column is stored")
	expect_equal(table.find_row(2), 1, "find_row returns the row of the key")
	expect_equal(table.find_row(9), -1, "find_row returns -1 for a missing key")
	table.insert_rows(0, [{ "id": 5, "name": "Mage" }])
	expect_equal(table.find_row(2), 2, "find_row follows inserted rows")


func _test_create_from_class() -> void:
	var from_script := DataTableSchema.create_from_class(DataTableUnit)
	expect_equal(from_script.columns.size(), 3, "a script class gives one column per exported property")
	expect_equal(from_script.get_column("hp").type, TYPE_INT, "an int property is an int column")
	var typed: Array[DataTableUnit] = []
	var from_array := DataTableSchema.create_from_class(typed)
	expect_equal(from_array.columns.size(), 3, "an empty typed array gives the columns of its class")
	expect_equal(from_array.get_column("name").type, TYPE_STRING, "the typed array keeps the column types")
	var table := DataTable.new()
	table.schema = from_array
	table.add_row({ "id": 1, "name": "Archer", "hp": 40 })
	expect_equal(table.get_cell(0, 2), 40, "a table of the class keeps its cells")


func _test_table_grid() -> void:
	var table := _make_units()
	var grid := DataTableGrid.new()
	grid.size = Vector2(400, 300)
	grid.table = table
	add_child(grid)

	# Header editing.
	expect_equal(grid.column_edit, DataTableGrid.COLUMN_EDIT_RESIZE, "only resizing by default")
	expect(not grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "title"), "rename refused without COLUMN_EDIT_RENAME")
	grid.column_edit = DataTableGrid.COLUMN_EDIT_RENAME | DataTableGrid.COLUMN_EDIT_RETYPE
	expect(grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "title"), "rename applies")
	expect_equal(table.get_column_name(1), &"title", "rename changes the table")
	expect(not grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "id"), "a name the table has is refused")
	expect(not grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, ""), "an empty name is refused")
	expect(not grid.apply_column_edit(2, DataTableGrid.COLUMN_ACTION_INSERT), "insert needs COLUMN_EDIT_STRUCTURE")
	expect(grid.apply_column_edit(2, DataTableGrid.COLUMN_ACTION_RETYPE, TYPE_STRING), "retype applies")
	expect_equal(table.get_column_type(2), TYPE_STRING, "retype changes the table")
	expect(not grid.apply_column_edit(2, DataTableGrid.COLUMN_ACTION_RETYPE, TYPE_STRING), "the same type is refused")

	# Filter.
	expect_equal(grid.get_shown_row_count(), 3, "every row shown without a filter")
	grid.set_filter("ight", table.find_column(&"title"))
	expect_equal(grid.get_shown_row_count(), 1, "the filter shows the matching rows")
	expect_equal(grid.get_view_row(1), 0, "the matching row gets the first view row")
	expect_equal(grid.get_view_row(0), -1, "a row hidden by the filter has no view row")
	grid.filter_text = ""
	expect_equal(grid.get_shown_row_count(), 3, "an empty filter shows every row again")

	# Selection without selection.
	grid.select_mode = DataTableGrid.SELECT_MODE_NONE
	expect_equal(grid.select_mode, DataTableGrid.SELECT_MODE_NONE, "SELECT_MODE_NONE set")
	grid.select_mode = DataTableGrid.SELECT_MODE_ROWS

	# Enum column: an OptionButton is the editor.
	table.add_column(&"rank", TYPE_STRING)
	table.schema.get_column(&"rank").set_enum_values(["bronze", "silver", "gold"])
	var rank_column := table.find_column(&"rank")
	expect(grid.edit_cell(0, rank_column), "an enum column opens an editor")
	grid.submit_cell_edit("gold")
	expect_equal(table.get_cell(0, rank_column), "gold", "the enum value is written")
	expect(not grid.is_editing(), "submit closes the editor")

	grid.queue_free()


func _test_table_container() -> void:
	var table := _make_units()
	var box := DataTableContainer.new()
	box.table = table
	add_child(box)

	# Parts and visibility.
	expect(box.get_grid().table == table, "the grid shows the table")
	expect(box.get_toolbar() != null, "get_toolbar returns the toolbar")
	expect(box.get_status_bar() != null, "get_status_bar returns the status bar")
	expect(box.toolbar_visible, "the toolbar is shown by default")
	expect(box.search_visible, "the search field is shown by default")
	expect(box.status_bar_visible, "the status bar is shown by default")
	box.toolbar_visible = false
	expect(not box.is_toolbar_visible(), "toolbar_visible hides the toolbar")
	box.toolbar_visible = true
	box.search_visible = false
	expect(not box.is_search_visible(), "search_visible hides the search field")
	box.search_visible = true
	box.status_bar_visible = false
	expect(not box.is_status_bar_visible(), "status_bar_visible hides the status bar")
	box.status_bar_visible = true
	box.editable = false
	expect(not box.get_grid().editable, "editable is forwarded to the grid")
	box.editable = true

	# Toolbar buttons: add and remove by default, a custom button comes after the built-in ones.
	expect_equal(box.toolbar_buttons, DataTableContainer.TOOLBAR_ADD_ROW | DataTableContainer.TOOLBAR_REMOVE_ROWS, "add and remove rows by default")
	box.toolbar_buttons = DataTableContainer.TOOLBAR_ADD_ROW | DataTableContainer.TOOLBAR_REMOVE_ROWS | DataTableContainer.TOOLBAR_UNDO | DataTableContainer.TOOLBAR_REDO
	expect_equal(box.toolbar_buttons, 15, "toolbar_buttons sets the built-in buttons")
	var custom := Button.new()
	box.get_toolbar().add_child(custom)
	expect(box.get_toolbar().get_child(-1) == custom, "a custom button comes after the built-in ones")

	# Empty text and status message.
	var empty := DataTable.new()
	empty.add_column(&"id", TYPE_INT)
	box.table = empty
	box.set_empty_text("Nothing here")
	expect(_has_label(box, "Nothing here"), "set_empty_text sets the empty text")
	box.set_empty_text("")
	expect(_has_label(box, "No rows"), "an empty text restores the default")
	box.set_status_message("Saved")
	expect(_has_label(box, "Saved"), "set_status_message shows the message")
	box.set_status_message("")
	expect(not _has_label(box, "Saved"), "an empty message clears it")
	box.table = table

	# Undo and redo with a history: each edit is one step.
	var history := UndoRedo.new()
	box.undo_redo = history
	expect(box.undo_redo == history, "undo_redo returns the history")
	expect(not box.get_grid().commit_edits, "the container applies the edits itself")
	var hp_column := table.find_column(&"hp")
	box.get_grid().edit_cell(0, hp_column)
	box.get_grid().submit_cell_edit("70")
	expect_equal(table.get_cell(0, hp_column), 70, "the cell edit is written")
	history.undo()
	expect_equal(table.get_cell(0, hp_column), 40, "undo restores the cell")
	history.redo()
	expect_equal(table.get_cell(0, hp_column), 70, "redo writes the cell again")
	box.undo_redo = null
	expect(box.get_grid().commit_edits, "null gives commit_edits back")
	history.free()

	# Without a history the owner answers the requests.
	var requests: Array = []
	box.undo_requested.connect(func() -> void: requests.append("undo"))
	box.redo_requested.connect(func() -> void: requests.append("redo"))
	box.undo_requested.emit()
	box.redo_requested.emit()
	expect_equal(requests, ["undo", "redo"], "the requests reach the owner")
	box.set_undo_enabled(false)
	box.set_redo_enabled(false)

	box.queue_free()


func _has_label(node: Node, text: String) -> bool:
	for child in node.get_children(true):
		if child is Label and child.text == text:
			return true
		if _has_label(child, text):
			return true
	return false


# A table whose cells live in a script: one Dictionary per row, column index -> value.
class RowsTable extends DataTable:
	var cells: Array[Dictionary] = []

	func _get_row_count() -> int:
		return cells.size()

	func _get_cell(row: int, column: int) -> Variant:
		return cells[row][column]

	func _has_cell(row: int, column: int) -> bool:
		return cells[row].has(column)

	func _set_cell(row: int, column: int, value: Variant) -> void:
		cells[row][column] = value

	func _erase_cell(row: int, column: int) -> void:
		cells[row].erase(column)

	func _insert_rows(row: int, count: int) -> void:
		for index in count:
			cells.insert(row, {})

	func _remove_rows(row: int, count: int) -> void:
		for index in count:
			cells.remove_at(row)

	func _insert_column(_column: int) -> void:
		pass

	func _remove_column(_column: int) -> void:
		pass

	var renames: PackedStringArray = []

	func _rename_column(column: int, new_name: StringName) -> void:
		renames.append("%s>%s" % [get_column_name(column), new_name])

	# In place: the cells are converted here and the column keeps its place.
	func _retype_column(column: int, new_type: int) -> bool:
		for row: Dictionary in cells:
			if row.has(column):
				row[column] = type_convert(row[column], new_type)
		return true
