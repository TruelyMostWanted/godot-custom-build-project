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
	_test_formats()
	_test_save_and_load()
	_test_names_and_columns()
	_test_bulk_rows()
	_test_find_row()
	_test_row_header_and_matrix()
	_test_create_from_class()
	_test_arrays()
	_test_property_filter()
	_test_nested_mode()
	_test_nested_deep()
	_test_nested_mixed()
	_test_table_grid()
	_test_table_container()
	_test_operations()
	await _test_load_table()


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
	var shared := DataTableSchema.create_from_data({ "hp": TYPE_INT, "id": TYPE_INT })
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


func _make_items() -> DataTable:
	var table := DataTable.new()
	table.table_name = &"Items"
	table.row_name = &"Item"
	table.add_column(&"Id", TYPE_INT)
	table.add_column(&"Name", TYPE_STRING)
	table.add_row({ "Id": 1, "Name": "Sword" })
	table.add_row({ "Id": 2, "Name": "Shield" })
	return table


func _test_formats() -> void:
	var items := _make_items()
	for format in [DataTable.FORMAT_JSON, DataTable.FORMAT_CSV, DataTable.FORMAT_INI, DataTable.FORMAT_XML, DataTable.FORMAT_YAML, DataTable.FORMAT_TOML]:
		var from_text := DataTable.create_from_text(items.to_text(format), format, items.schema)
		expect_equal(from_text.rows, items.rows, "text round trip, format %d" % format)
	for format in [DataTable.FORMAT_JSON, DataTable.FORMAT_CSV, DataTable.FORMAT_INI, DataTable.FORMAT_XML, DataTable.FORMAT_YAML, DataTable.FORMAT_TOML, DataTable.FORMAT_SQLITE]:
		var from_bytes := DataTable.create_from_bytes(items.to_bytes(format), format, items.schema)
		expect_equal(from_bytes.rows, items.rows, "bytes round trip, format %d" % format)
	var paths := ["user://data_tables_formats.json", "user://data_tables_formats.csv", "user://data_tables_formats.ini", "user://data_tables_formats.xml", "user://data_tables_formats.yaml", "user://data_tables_formats.toml", "user://data_tables_formats.db"]
	for path in paths:
		expect_equal(items.save(path), OK, "save writes %s" % path)
		var loaded := DataTable.load_table(path, items.schema)
		expect_equal(loaded.rows, items.rows, "load_table reads %s" % path)
		DirAccess.remove_absolute(path)
	items.save("user://data_tables_formats.csv")
	var hinted := DataTable.load_table("user://data_tables_formats.csv")
	expect_equal(hinted.get_row_count(), 2, "load_table reads a CSV without a schema")
	DirAccess.remove_absolute("user://data_tables_formats.csv")
	var table := DataTable.create_from_text("id,name,hp\n1,Archer,40\n2,Knight,\n", DataTable.FORMAT_CSV, DataTableSchema.create_from_data({ "id": TYPE_INT, "hp": TYPE_INT }))
	expect_equal(table.get_column_type(2), TYPE_INT, "create_from_text takes types from the schema")
	expect_equal(table.get_column_type(1), TYPE_STRING, "other CSV columns are String")
	expect(not table.has_cell(1, 2), "an empty typed CSV cell is absent")
	expect(table.to_text(DataTable.FORMAT_CSV).begins_with("id,name,hp"), "to_text writes the CSV header")
	var stats := DataTable.new()
	stats.add_column(&"Id", TYPE_INT)
	stats.add_column(&"Tags", TYPE_ARRAY)
	stats.add_row({ "Id": 1, "Tags": ["fast"] })
	expect(stats.get_format_issue(DataTable.FORMAT_CSV) != "", "get_format_issue names a nested column in CSV")
	expect_equal(stats.get_format_issue(DataTable.FORMAT_JSON), "", "get_format_issue is empty for JSON")
	var weapons := DataTable.new()
	weapons.add_column(&"Key", TYPE_STRING)
	weapons.add_column(&"Damage", TYPE_INT)
	weapons.schema.key_column = &"Key"
	weapons.add_row({ "Key": "sword", "Damage": 5 })
	var keyed: Variant = JSON.parse_string(weapons.to_text(DataTable.FORMAT_JSON))
	expect(keyed is Dictionary and keyed.has("sword"), "a Key column writes a dictionary of records")
	var read_back := DataTable.create_from_text(weapons.to_text(DataTable.FORMAT_JSON), DataTable.FORMAT_JSON)
	expect_equal(read_back.schema.key_column, &"Key", "the dictionary keys read back as the Key column")


func _test_save_and_load() -> void:
	var table := _make_units()
	var path := "user://data_tables_test.tres"
	expect_equal(ResourceSaver.save(table, path), OK, "a table saves as .tres")
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as DataTable
	expect_equal(loaded.rows, table.rows, "a loaded table has the same rows")
	expect(not loaded.has_cell(1, 2), "absent cells stay absent")
	DirAccess.remove_absolute(path)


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


func _test_row_header_and_matrix() -> void:
	var levels: DataTable = DataTable.create_matrix(range(1, 4), ["hp", "attack"], TYPE_INT, 0, &"Level", TYPE_INT)
	expect_equal(levels.get_row_count(), 3, "create_matrix adds a row per row key")
	expect_equal(levels.get_column_name(0), &"Level", "create_matrix names the key column")
	expect_equal(levels.get_column_type(0), TYPE_INT, "the key column has the key type")
	expect_equal(levels.get_column_type(2), TYPE_INT, "the matrix columns have the value type")
	expect_equal(levels.get_value(2, &"hp"), 0, "create_matrix fills the cells with the default")
	expect(levels.has_value(2, &"attack"), "has_value is true for a filled cell")
	levels.set_value(3, &"hp", 30)
	expect_equal(levels.get_value(3, &"hp"), 30, "set_value writes the matrix cell")
	expect_equal(levels.get_value("3", &"hp"), 30, "a text key finds the int key")
	expect_equal(levels.get_value(9, &"hp", -1), -1, "get_value returns the default for a missing row")
	expect(not levels.has_value(9, &"hp"), "has_value is false for a missing row")
	levels.set_value(4, &"hp", 50)
	expect_equal(levels.get_row_count(), 4, "set_value with a new key adds a row")
	levels.set_value(1, &"speed", 7)
	expect_equal(levels.find_column(&"speed"), 3, "set_value adds an unknown matrix column")
	expect_equal(levels.get_value(1, &"speed"), 7, "the new matrix column keeps the value")
	var texts: DataTable = DataTable.create_matrix(["sword", "shield"], ["en", "de"], TYPE_STRING, "")
	expect_equal(texts.get_column_name(0), &"Key", "the default key column is named Key")
	expect_equal(texts.get_column_type(0), TYPE_STRING, "a String key is the default key type")
	texts.set_value("shield", &"de", "Schild")
	expect_equal(texts.get_value("shield", &"de"), "Schild", "set_value writes a String key")
	expect_equal(texts.get_value("sword", &"de"), "", "a default String cell is empty")
	var json_text: String = levels.to_text(DataTable.FORMAT_JSON)
	var from_json: DataTable = DataTable.create_from_text(json_text, DataTable.FORMAT_JSON, levels.schema)
	expect_equal(from_json.schema.key_column, &"Level", "JSON keeps the key column of the schema")
	expect_equal(from_json.get_value(3, &"hp"), 30, "JSON keeps the int keys")
	var bare: DataTable = DataTable.create_from_text(json_text, DataTable.FORMAT_JSON)
	expect_equal(bare.schema.key_column, &"Key", "without a schema the JSON key column is named Key")
	expect_equal(bare.get_value(3, &"hp"), 30, "without a schema the text keys become int")
	var csv: DataTable = DataTable.create_from_text(",en,de\nsword,Schwert,Sword\n", DataTable.FORMAT_CSV)
	expect_equal(csv.schema.key_column, &"Key", "an empty first CSV header cell marks the key column")
	expect_equal(csv.get_value("sword", &"de"), "Sword", "CSV rows are found by the key column")
	# The key column marker: an empty CSV corner cell, the key attribute of the XML root; the .gdtable keeps the name.
	var matrix_csv: String = levels.to_text(DataTable.FORMAT_CSV)
	expect(matrix_csv.begins_with(",hp"), "a matrix writes an empty CSV corner cell")
	var matrix_xml: String = levels.to_text(DataTable.FORMAT_XML)
	expect(matrix_xml.contains('key="Level"'), "a matrix writes the key attribute in XML")
	var xml_back: DataTable = DataTable.create_from_text(matrix_xml, DataTable.FORMAT_XML)
	expect_equal(xml_back.schema.key_column, &"Level", "XML reads the key attribute back")
	expect_equal(xml_back.get_value(3, &"hp"), 30, "the XML matrix keeps its cells")
	var csv_back: DataTable = DataTable.create_from_text(matrix_csv, DataTable.FORMAT_CSV)
	expect_equal(csv_back.schema.key_column, &"Key", "the empty CSV corner reads back as the Key column")
	expect_equal(csv_back.get_value(3, &"hp"), 30, "the CSV matrix keeps its cells and int keys")
	var matrix_path := "user://data_tables_matrix.gdtable"
	expect_equal(levels.save(matrix_path), OK, "a matrix saves as .gdtable")
	var matrix_back := DataTable.load_table(matrix_path)
	expect_equal(matrix_back.schema.key_column, &"Level", "the .gdtable keeps the key column")
	expect_equal(matrix_back.get_value(3, &"hp"), 30, "the .gdtable matrix keeps its cells")
	var matrix_reader := DataTableReader.new()
	expect_equal(matrix_reader.open(matrix_path), OK, "the reader opens the matrix")
	expect_equal(matrix_reader.get_key_column(), &"Level", "DataTableReader.get_key_column() names the key column")
	matrix_reader.close()
	DirAccess.remove_absolute(matrix_path)
	var items: DataTable = DataTable.new()
	items.add_columns({ "id": TYPE_INT, "name": TYPE_STRING })
	items.add_rows([{ "id": 1, "name": "Archer" }, { "id": 2, "name": "Knight" }])
	items.key_column = &"id"
	expect_equal(items.key_column, &"id", "key_column is stored on the table")
	items.rename_column(0, &"code")
	expect_equal(items.key_column, &"code", "rename_column follows the key column")
	expect_equal(items.find_row(2), 1, "find_row uses the renamed key")
	expect_equal(items.get_value(2, &"name"), "Knight", "get_value reads the row of the key")

	# A shared saved schema is copied before the key column is set: the other table keeps the schema as it was.
	var first: DataTable = DataTable.new()
	first.add_columns({ "id": TYPE_INT, "name": TYPE_STRING })
	var shared: DataTableSchema = first.schema
	shared.take_over_path("res://shared_schema_check.tres")
	var second: DataTable = DataTable.new()
	second.schema = shared
	first.key_column = &"id"
	expect_equal(first.key_column, &"id", "the first table has the key column")
	expect(first.schema != shared, "the first table got its own copy of the shared schema")
	expect_equal(shared.key_column, &"", "the shared schema has no key column")
	expect(second.schema == shared and second.key_column == &"", "the second table keeps the shared schema")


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


func _test_arrays() -> void:
	var units: Array[DataTableUnit] = []
	var names := ["Archer", "Knight", "Mage"]
	for index in 3:
		var unit := DataTableUnit.new()
		unit.id = index + 1
		unit.name = names[index]
		unit.hp = 40 + index
		units.append(unit)
	var table := DataTable.create_from_array(units)
	expect_equal(table.get_row_count(), 3, "one row per element")
	expect_equal(table.get_column_count(), 3, "one column per exported property")
	expect_equal(table.get_cell(1, table.find_column(&"name")), "Knight", "a cell is the property of the element")
	var back: Array[DataTableUnit] = []
	expect_equal(table.fill_array(back), OK, "fill_array fills a typed array")
	expect_equal(back.size(), 3, "one element per row")
	expect_equal(back[2].hp, 42, "the element has the cells as properties")
	expect_equal(table.fill_array(back), OK, "fill_array clears the target first")
	expect_equal(back.size(), 3, "the target is cleared")

	var empty: Array[DataTableUnit] = []
	var empty_table := DataTable.create_from_array(empty)
	expect_equal(empty_table.get_row_count(), 0, "an empty typed array has no rows")
	expect(empty_table.find_column(&"hp") != -1, "an empty typed array still has the columns of its class")

	# An absent cell keeps the default of the property; a text cell is converted.
	var partial := DataTable.new()
	partial.add_column(&"id", TYPE_INT)
	partial.add_column(&"hp", TYPE_STRING)
	partial.add_row({ "id": 7 })
	partial.add_row({ "id": 8, "hp": "55" })
	var partial_units: Array[DataTableUnit] = []
	partial.fill_array(partial_units)
	expect_equal(partial_units[0].hp, 0, "an absent cell keeps the default")
	expect_equal(partial_units[1].hp, 55, "a text cell is converted to the property type")

	# Records.
	var records: Array[Dictionary] = [{ "id": 1, "name": "Archer" }, { "id": 2 }]
	var record_table := DataTable.create_from_array(records)
	expect(not record_table.has_cell(1, 1), "a missing key is an absent cell")
	var records_back: Array[Dictionary] = []
	record_table.fill_array(records_back)
	expect_equal(records_back[1], { "id": 2 }, "records keep their keys")

	# Files, without a table.
	for extension: String in ["csv", "json", "ini", "xml", "yaml", "toml"]:
		var path := "user://data_tables_units." + extension
		expect_equal(DataTable.save_array(units, path), OK, "save_array writes " + extension)
		var loaded: Array[DataTableUnit] = []
		expect_equal(DataTable.load_array(path, loaded), OK, "load_array reads " + extension)
		expect_equal(loaded.size(), 3, "all rows of " + extension)
		expect_equal(loaded[1].name, "Knight", "the text of " + extension)
		expect_equal(loaded[2].hp, 42, "the numbers of " + extension)

func _make_gear() -> Array[DataTableGear]:
	var gear: Array[DataTableGear] = []
	for index in 2:
		var item := DataTableGear.new()
		item.id = index + 1
		item.name = "Gear %d" % (index + 1)
		item.tint = Color.RED
		item.data = DataTableGearData.new()
		item.data.price = 10 * (index + 1)
		item.data.label = "L%d" % (index + 1)
		gear.append(item)
	return gear


func _column_names(table: DataTable) -> PackedStringArray:
	var names := PackedStringArray()
	for column in table.get_column_count():
		names.append(str(table.get_column_name(column)))
	return names


func _test_property_filter() -> void:
	var gear := _make_gear()
	var options := SerializerOptions.new()
	options.property_filter = PackedStringArray(["p:name"])
	expect_equal(_column_names(DataTable.create_from_array(gear, null, options)), PackedStringArray(["name"]), "p:name keeps one column")
	options.property_filter = PackedStringArray(["c:DataTableGear"])
	var by_class := _column_names(DataTable.create_from_array(gear, null, options))
	expect(by_class.has("id") and by_class.has("name") and by_class.has("tint"), "c:Class keeps the properties the class declares")
	options.property_filter = PackedStringArray(["t:Color"])
	expect_equal(_column_names(DataTable.create_from_array(gear, null, options)), PackedStringArray(["tint"]), "t:Color keeps the Color properties")
	options.property_filter = PackedStringArray(["t:Color", "p:id"])
	var mixed := _column_names(DataTable.create_from_array(gear, null, options))
	expect_equal(mixed, PackedStringArray(["tint", "id"]), "mixed entries; include mode: the columns follow the order of the filter")
	options.property_filter = PackedStringArray(["name", "id"])
	expect_equal(_column_names(DataTable.create_from_array(gear, null, options)), PackedStringArray(["name", "id"]), "an entry without a prefix is a property, in filter order")
	options.property_filter = PackedStringArray(["p:tint"])
	options.filter_mode = SerializerOptions.FILTER_EXCLUDE
	var excluded := _column_names(DataTable.create_from_array(gear, null, options))
	expect(not excluded.has("tint"), "FILTER_EXCLUDE leaves the listed property out")
	expect(excluded.has("id") and excluded.has("name"), "FILTER_EXCLUDE writes all other properties")
	options.property_filter = PackedStringArray(["t:Color"])
	expect(not _column_names(DataTable.create_from_array(gear, null, options)).has("tint"), "FILTER_EXCLUDE with t:Color")
	var path := "user://data_tables_gear_filter.csv"
	options.filter_mode = SerializerOptions.FILTER_INCLUDE_ONLY
	options.property_filter = PackedStringArray(["p:name", "p:id"])
	expect_equal(DataTable.save_array(gear, path, options), OK, "save_array with a filter")
	expect_equal(FileAccess.get_file_as_string(path).split("\n")[0].strip_edges(), "name,id", "save_array writes the columns in filter order")
	var loaded: Array[DataTableGear] = []
	expect_equal(DataTable.load_array(path, loaded), OK, "load_array reads the filtered file")
	expect_equal(loaded[1].name, "Gear 2", "the filtered column is read back")


func _test_nested_mode() -> void:
	var gear := _make_gear()
	var options := SerializerOptions.new()
	options.nested_mode = SerializerOptions.NESTED_DEFAULT
	var default_table := DataTable.create_from_array(gear, null, options)
	expect(default_table.find_column(&"data") != -1, "NESTED_DEFAULT: the nested resource stays one column")
	var default_cell: Dictionary = default_table.get_cell(0, default_table.find_column(&"data"))
	expect_equal(default_cell.get("price"), 10, "NESTED_DEFAULT: a nested resource without a path is a record of its fields")
	expect_equal(default_cell.get("label"), "L1", "NESTED_DEFAULT: the record holds every field")
	options.nested_mode = SerializerOptions.NESTED_OBJECT
	var object_table := DataTable.create_from_array(gear, null, options)
	expect(object_table.find_column(&"data") != -1, "NESTED_OBJECT: one column with the object")
	var object_cell: Dictionary = object_table.get_cell(1, object_table.find_column(&"data"))
	expect_equal(object_cell.get("price"), 20, "NESTED_OBJECT: the object holds the price")
	expect_equal(object_cell.get("label"), "L2", "NESTED_OBJECT: the object holds the label")
	expect(not object_cell.has("$type"), "NESTED_OBJECT: no $type when the class is the declared one")
	options.nested_mode = SerializerOptions.NESTED_PATH
	var data_path := "user://data_tables_gear_data.tres"
	expect_equal(ResourceSaver.save(gear[1].data, data_path), OK, "a nested resource saves as a file")
	gear[1].data.take_over_path(data_path)
	var path_table := DataTable.create_from_array(gear, null, options)
	expect(path_table.find_column(&"data") != -1, "NESTED_PATH: one column with the resource path")
	expect_equal(path_table.get_cell(1, path_table.find_column(&"data")), data_path, "NESTED_PATH: the cell is the resource path")
	DirAccess.remove_absolute(data_path)
	# The file is gone: the entry holds a sub-resource again (a column of files and sub-resources is never flattened).
	gear[1].data.resource_path = ""
	options.nested_mode = SerializerOptions.NESTED_FLATTEN
	var flat := DataTable.create_from_array(gear, null, options)
	expect(flat.find_column(&"data.price") != -1, "NESTED_FLATTEN: the column data.price")
	expect(flat.find_column(&"data.label") != -1, "NESTED_FLATTEN: the column data.label")
	expect_equal(flat.get_cell(1, flat.find_column(&"data.price")), 20, "NESTED_FLATTEN: the cell holds the nested value")
	options.property_filter = PackedStringArray(["p:name", "p:data.price"])
	var filtered := _column_names(DataTable.create_from_array(gear, null, options))
	expect_equal(filtered, PackedStringArray(["name", "data.price"]), "p:data.price selects a nested field")
	var path := "user://data_tables_gear_flat.csv"
	options.property_filter = PackedStringArray()
	expect_equal(DataTable.save_array(gear, path, options), OK, "save_array with NESTED_FLATTEN")
	expect(FileAccess.get_file_as_string(path).split("\n")[0].contains("data.price"), "the file has the dotted column")
	var loaded: Array[DataTableGear] = []
	expect_equal(DataTable.load_array(path, loaded), OK, "load_array reads dotted columns")
	expect_equal(loaded.size(), 2, "all rows of the flattened file")
	expect_equal(loaded[1].data.price, 20, "load_array sets the nested property from data.price")
	expect_equal(loaded[0].data.label, "L1", "load_array sets the nested label from data.label")


func _test_nested_deep() -> void:
	var slots: Array[DataTableGearSlot] = []
	for index in 2:
		var slot := DataTableGearSlot.new()
		slot.slot = "S%d" % index
		slot.gear = _make_gear()[index]
		slots.append(slot)
	var options := SerializerOptions.new()
	options.property_filter = PackedStringArray(["slot", "gear.name", "gear.data.price"])
	var path := "user://data_tables_slot_deep.csv"
	expect_equal(DataTable.save_array(slots, path, options), OK, "save_array writes two nested levels")
	var loaded: Array[DataTableGearSlot] = []
	expect_equal(DataTable.load_array(path, loaded, options), OK, "load_array reads two nested levels")
	expect_equal(loaded.size(), 2, "one slot per row")
	expect_equal(loaded[1].slot, "S1", "the plain column is read back")
	expect_equal(loaded[1].gear.name, "Gear 2", "level one is created from the declared class")
	expect_equal(loaded[1].gear.data.price, 20, "level two is created from the declared class of level one")
	DirAccess.remove_absolute(path)


# Resources in files and sub-resources in one column: each row comes back in its own form (engine #497).
func _test_nested_mixed() -> void:
	var data_path := "user://data_tables_gear_mixed.tres"
	var in_file := DataTableGearData.new()
	in_file.price = 99
	in_file.label = "file"
	expect_equal(ResourceSaver.save(in_file, data_path), OK, "mixed: the resource in a file is saved")
	in_file.take_over_path(data_path)
	for order: Array in [["file", "embedded", "null"], ["embedded", "file", "null"]]:
		var gear := _make_gear_mixed(order, in_file)
		for extension: String in ["json", "csv", "ini", "cfg", "xml"]:
			var path := "user://data_tables_gear_mixed." + extension
			var context := "mixed, %s first, %s" % [order[0], extension]
			expect_equal(DataTable.save_array(gear, path), OK, context + ": save_array")
			expect(not FileAccess.get_file_as_string(path).contains("res://{"), context + ": no record is written as a path")
			var loaded: Array[DataTableGear] = []
			expect_equal(DataTable.load_array(path, loaded), OK, context + ": load_array")
			_expect_gear_mixed(loaded, order, data_path, context)
			DirAccess.remove_absolute(path)
		var table := DataTable.create_from_array(gear)
		var filled: Array[DataTableGear] = []
		expect_equal(table.fill_array(filled), OK, "mixed, %s first, DataTable: fill_array" % order[0])
		_expect_gear_mixed(filled, order, data_path, "mixed, %s first, DataTable" % order[0])
	DirAccess.remove_absolute(data_path)


func _make_gear_mixed(order: Array, in_file: DataTableGearData) -> Array[DataTableGear]:
	var gear: Array[DataTableGear] = []
	for index in order.size():
		var item := DataTableGear.new()
		item.id = index + 1
		item.name = "Gear %d" % (index + 1)
		if order[index] == "file":
			item.data = in_file
		elif order[index] == "embedded":
			item.data = DataTableGearData.new()
			item.data.price = 10 * (index + 1)
			item.data.label = "L%d" % (index + 1)
		gear.append(item)
	return gear


func _expect_gear_mixed(loaded: Array[DataTableGear], order: Array, data_path: String, context: String) -> void:
	if not expect_equal(loaded.size(), order.size(), context + ": one element per row"):
		return
	for index in order.size():
		var data := loaded[index].data
		var row := "%s: row %d" % [context, index]
		if order[index] == "file":
			expect(data != null and data.resource_path == data_path, row + " keeps the resource in a file")
		elif order[index] == "embedded":
			expect(data != null and data.resource_path.is_empty(), row + " is a sub-resource again")
			expect_equal(data.price if data != null else -1, 10 * (index + 1), row + " keeps the price")
			expect_equal(data.label if data != null else "", "L%d" % (index + 1), row + " keeps the label")
		else:
			expect(data == null, row + " stays null")


func _test_table_grid() -> void:
	var table := _make_units()
	var grid := DataTableGrid.new()
	grid.size = Vector2(400, 300)
	grid.table = table
	add_child(grid)

	# Header editing.
	expect_equal(grid.column_edit, DataTableGrid.COLUMN_PERMISSION_RESIZE, "only resizing by default")
	expect(not grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "title"), "rename refused without COLUMN_PERMISSION_RENAME")
	grid.column_edit = DataTableGrid.COLUMN_PERMISSION_RENAME | DataTableGrid.COLUMN_PERMISSION_RETYPE
	expect(grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "title"), "rename applies")
	expect_equal(table.get_column_name(1), &"title", "rename changes the table")
	expect(not grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "id"), "a name the table has is refused")
	expect(not grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, ""), "an empty name is refused")
	expect(not grid.apply_column_edit(2, DataTableGrid.COLUMN_ACTION_INSERT), "insert needs COLUMN_PERMISSION_STRUCTURE")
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
	grid.select_mode = DataTableGrid.SELECTION_KIND_NONE
	expect_equal(grid.select_mode, DataTableGrid.SELECTION_KIND_NONE, "SELECTION_KIND_NONE set")
	grid.select_mode = DataTableGrid.SELECTION_KIND_ROWS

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
	expect(box.page_size == 100, "pages of 100 rows by default")
	expect(box.get_grid().row_limit == 100, "the grid shows pages of 100 rows")
	box.page_size = 0
	expect(box.get_grid().row_limit == 0, "page_size 0 shows all rows")
	box.page_size = 100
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

	# Toolbar buttons: add and remove by default, a custom button comes after the built-in ones, the search field stays last.
	expect_equal(box.toolbar_buttons, DataTableContainer.TOOLBAR_ADD_ROW | DataTableContainer.TOOLBAR_REMOVE_ROWS, "add and remove rows by default")
	box.toolbar_buttons = DataTableContainer.TOOLBAR_ADD_ROW | DataTableContainer.TOOLBAR_REMOVE_ROWS | DataTableContainer.TOOLBAR_UNDO | DataTableContainer.TOOLBAR_REDO
	expect_equal(box.toolbar_buttons, 15, "toolbar_buttons sets the built-in buttons")
	var custom := Button.new()
	box.get_toolbar().add_child(custom)
	expect(box.get_toolbar().get_child(-2) == custom, "a custom button comes after the built-in ones, right before the search field")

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


func _make_operation_table() -> DataTable:
	var table: DataTable = DataTable.new()
	table.add_column(&"id", TYPE_INT)
	table.add_column(&"name", TYPE_STRING)
	table.add_row({ "id": 1, "name": "Archer" })
	table.add_row({ "id": 2, "name": "Knight" })
	return table


func _test_operations() -> void:
	# Apply, revert (undo) and apply again (redo) one cell edit.
	var table: DataTable = _make_operation_table()
	var name_column: int = table.find_column(&"name")
	var edit: DataOperation = DataOperation.set_cells(PackedInt32Array([0]), PackedInt32Array([name_column]), ["Scout"])
	expect_equal(table.apply_operation(edit), OK, "apply_operation applies a cell edit")
	expect_equal(table.get_cell(0, name_column), "Scout", "the applied edit writes the cell")
	expect_equal(table.revert_operation(edit), OK, "revert_operation undoes the edit")
	expect_equal(table.get_cell(0, name_column), "Archer", "revert restores the old value")
	expect_equal(table.apply_operation(edit), OK, "apply_operation redoes the edit")
	expect_equal(table.get_cell(0, name_column), "Scout", "redo writes the value again")
	expect_equal(table.apply_operation(edit), ERR_ALREADY_IN_USE, "an applied operation is not applied twice")

	# remove_rows and its revert keep the cells.
	table = _make_operation_table()
	var remove: DataOperation = DataOperation.remove_rows(PackedInt32Array([0]))
	expect_equal(table.apply_operation(remove), OK, "apply_operation removes rows")
	expect_equal(table.get_row_count(), 1, "remove_rows removes the row")
	expect_equal(table.revert_operation(remove), OK, "revert_operation restores the rows")
	expect_equal(table.get_row_count(), 2, "revert brings the row count back")
	expect_equal(table.get_cell(0, name_column), "Archer", "revert keeps the cells of the first row")
	expect_equal(table.get_cell(1, name_column), "Knight", "revert keeps the cells of the second row")

	# A group is one undo step: insert_rows and set_cells revert together.
	table = _make_operation_table()
	var add_mage: DataOperation = DataOperation.insert_rows(2, [{ "id": 3, "name": "Mage" }])
	var fill_guard: DataOperation = DataOperation.set_cells(PackedInt32Array([0]), PackedInt32Array([name_column]), ["Guard"])
	var parts: Array[DataOperation] = [add_mage, fill_guard]
	var group: DataOperation = DataOperation.group(parts)
	expect_equal(table.apply_operation(group), OK, "apply_operation applies a group")
	expect_equal(table.get_row_count(), 3, "the group inserts the row")
	expect_equal(table.get_cell(0, name_column), "Guard", "the group sets the cell")
	expect_equal(table.revert_operation(group), OK, "revert_operation undoes the group")
	expect_equal(table.get_row_count(), 2, "one revert removes the inserted row")
	expect_equal(table.get_cell(0, name_column), "Archer", "one revert restores the cell")

	# merge joins two edits of the same cell: the first old value, the last new value.
	table = _make_operation_table()
	var first: DataOperation = DataOperation.set_cells(PackedInt32Array([0]), PackedInt32Array([0]), [5])
	var next: DataOperation = DataOperation.set_cells(PackedInt32Array([0]), PackedInt32Array([0]), [7])
	expect_equal(table.apply_operation(first), OK, "apply_operation applies the first edit")
	expect_equal(first.merge(next), true, "merge joins two edits of the same cell")
	expect_equal(table.revert_operation(first), OK, "revert_operation undoes the merged edit")
	expect_equal(table.get_cell(0, 0), 1, "revert restores the first old value")
	expect_equal(table.apply_operation(first), OK, "apply_operation redoes the merged edit")
	expect_equal(table.get_cell(0, 0), 7, "redo writes the last new value")

	# LIFO: an older operation cannot be reverted after the row count changed.
	table = _make_operation_table()
	var older: DataOperation = DataOperation.set_cells(PackedInt32Array([0]), PackedInt32Array([name_column]), ["Scout"])
	var newer: DataOperation = DataOperation.remove_rows(PackedInt32Array([1]))
	expect_equal(table.apply_operation(older), OK, "apply_operation applies the older edit")
	expect_equal(table.apply_operation(newer), OK, "apply_operation applies the newer removal")
	expect_equal(table.revert_operation(older), ERR_INVALID_DATA, "revert of an older operation after a row removal is refused")
	expect_equal(table.revert_operation(newer), OK, "the newest operation reverts first")
	expect_equal(table.revert_operation(older), OK, "the older operation reverts after the newer one")
	expect_equal(table.get_cell(0, name_column), "Archer", "the LIFO undo restores the cell")


func _test_load_table() -> void:
	var path := "user://load_table_200.csv"
	var text := "id,name\n"
	for i in range(1, 201):
		text += "%d,Unit %d\n" % [i, i]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

	var box := DataTableContainer.new()
	add_child(box)
	var results: Array = []
	box.load_finished.connect(func(error: int) -> void: results.append(error))
	expect_equal(box.load_table(path), OK, "load_table opens the file")
	expect_equal(box.is_loading(), true, "is_loading is true while the load runs")
	while box.is_loading():
		await get_tree().process_frame
	expect_equal(results.back(), OK, "load_finished reports OK")
	expect_equal(box.table.get_row_count(), 200, "load_table loads 200 rows")
	expect_equal(box.is_loading(), false, "is_loading is false after the load")
	expect_equal(box.get_load_progress(), 1.0, "get_load_progress is 1.0 after the load")

	results.clear()
	expect_equal(box.load_table(path), OK, "a second load_table opens the file")
	box.cancel_load()
	while box.is_loading():
		await get_tree().process_frame
	expect_equal(results.back(), ERR_SKIP, "cancel_load finishes with ERR_SKIP")
	expect_equal(box.is_loading(), false, "is_loading is false after cancel_load")

	box.queue_free()
	DirAccess.remove_absolute(path)


func _has_label(node: Node, text: String) -> bool:
	for child in node.get_children(true):
		if child is Label and child.text == text:
			return true
		if _has_label(child, text):
			return true
	return false
