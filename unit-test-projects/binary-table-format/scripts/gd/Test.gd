extends FeatureTest
## Full API test of the binary table format (.gdtable): FORMAT_BINARY, SerializerOptions.binary_layout, the header, the RAW layout and DataTableReader. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_round_trip()
	_test_header()
	_test_version()
	_test_streamed_rows()
	_test_raw()
	_test_options()
	_test_reader()
	_test_reader_errors()
	_test_reader_csv()
	_test_reader_free()
	_test_resource_loader()


func _make_items() -> DataTable:
	var table := DataTable.new()
	table.table_name = "Items"
	table.add_column(&"id", TYPE_INT)
	table.add_column(&"name", TYPE_STRING)
	table.add_column(&"hp", TYPE_INT)
	table.add_row({"id": 1, "name": "Archer", "hp": 40})
	table.add_row({"id": 2, "name": "Knight"})
	table.add_row({"id": 3, "name": "Mage", "hp": 30})
	return table


func _test_round_trip() -> void:
	for layout in [SerializerOptions.TABLE_LAYOUT_ROWS, SerializerOptions.TABLE_LAYOUT_COLUMNS]:
		var options := SerializerOptions.new()
		options.binary_layout = layout
		var bytes := _make_items().to_bytes(DataTable.FORMAT_BINARY, options)
		var table := DataTable.create_from_bytes(bytes, DataTable.FORMAT_BINARY, null, options)
		expect_equal(table.get_row_count(), 3, "binary round trip, layout %d: row count" % layout)
		expect_equal(table.get_cell(0, table.find_column("name")), "Archer", "binary round trip, layout %d: string cell" % layout)
		expect_equal(typeof(table.get_cell(0, table.find_column("name"))), TYPE_STRING, "binary round trip, layout %d: string type" % layout)
		expect_equal(table.get_cell(0, table.find_column("hp")), 40, "binary round trip, layout %d: int cell" % layout)
		expect_equal(typeof(table.get_cell(0, table.find_column("hp"))), TYPE_INT, "binary round trip, layout %d: int type" % layout)
		expect_equal(table.has_cell(1, table.find_column("hp")), false, "binary round trip, layout %d: absent cell" % layout)
		expect_equal(table.table_name, "Items", "binary round trip, layout %d: table name" % layout)
	var path := "user://binary_round_trip.gdtable"
	_make_items().save(path)
	expect_equal(DataTable.load_table(path).get_cell(2, 2), 30, "file round trip")
	DirAccess.remove_absolute(path)


func _test_header() -> void:
	var bytes := _make_items().to_bytes(DataTable.FORMAT_BINARY, null)
	expect_equal(bytes.slice(0, 4).get_string_from_ascii(), "GDTB", "header magic")
	expect_equal(bytes.decode_u16(4), 1, "header major version is 1")
	expect_equal(bytes.decode_u16(6), 1, "header minor version is 1 (row headers, #552)")


func _test_version() -> void:
	var newer_major := _make_items().to_bytes(DataTable.FORMAT_BINARY, null)
	newer_major.encode_u16(4, 2)
	# Expected error: a higher major version is refused.
	expect(DataTable.create_from_bytes(newer_major, DataTable.FORMAT_BINARY) == null, "higher major version gives null")
	var newer_minor := _make_items().to_bytes(DataTable.FORMAT_BINARY, null)
	newer_minor.encode_u16(6, 5)
	expect_equal(DataTable.create_from_bytes(newer_minor, DataTable.FORMAT_BINARY).get_row_count(), 3, "higher minor version is read")


func _test_streamed_rows() -> void:
	var bytes := _make_items().to_bytes(DataTable.FORMAT_BINARY, null)
	bytes.encode_u32(16, 0xFFFFFFFF)
	var table := DataTable.create_from_bytes(bytes, DataTable.FORMAT_BINARY)
	expect_equal(table.get_row_count(), 3, "streamed row count (0xFFFFFFFF) reads to the end")
	var path := "user://binary_streamed.gdtable"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var reader := DataTableReader.new()
	reader.open(path)
	expect_equal(reader.get_row_count(), -1, "streamed file: row count is unknown")
	reader.close()
	DirAccess.remove_absolute(path)


func _test_raw() -> void:
	var table := DataTable.new()
	table.add_column(&"Id", TYPE_INT)
	table.add_column(&"Name", TYPE_STRING)
	table.add_row({"Id": 7, "Name": "ab"})
	var options := SerializerOptions.new()
	options.binary_layout = SerializerOptions.TABLE_LAYOUT_RAW
	var bytes := table.to_bytes(DataTable.FORMAT_BINARY, options)
	expect_equal(Array(bytes), [1, 0, 0, 0, 7, 0, 0, 0, 2, 0, 0, 0, 97, 98], "raw bytes of Id=7, Name=ab")
	var from_raw := DataTable.create_from_bytes(bytes, DataTable.FORMAT_BINARY, table.schema, options)
	expect_equal(from_raw.get_cell(0, 0), 7, "raw read with schema: Id")
	expect_equal(from_raw.get_cell(0, 1), "ab", "raw read with schema: Name")
	# Expected error: a raw file needs a schema.
	expect(DataTable.create_from_bytes(bytes, DataTable.FORMAT_BINARY, null, options) == null, "raw read without schema gives null")


func _test_options() -> void:
	var options := SerializerOptions.new()
	expect_equal(options.binary_layout, SerializerOptions.TABLE_LAYOUT_ROWS, "default binary layout is rows")
	options.binary_layout = SerializerOptions.TABLE_LAYOUT_COLUMNS
	expect_equal(options.binary_layout, SerializerOptions.TABLE_LAYOUT_COLUMNS, "binary layout is set to columns")
	expect_equal(SerializerOptions.TABLE_LAYOUT_ROWS, 0, "enum: rows is 0")
	expect_equal(SerializerOptions.TABLE_LAYOUT_COLUMNS, 1, "enum: columns is 1")
	expect_equal(SerializerOptions.TABLE_LAYOUT_RAW, 2, "enum: raw is 2")
	expect(SerializerOptions.TABLE_LAYOUT_MAX > SerializerOptions.TABLE_LAYOUT_RAW, "enum: max is above raw")
	expect_equal(DataTable.FORMAT_BINARY, 6, "format binary value is 6")


func _test_reader() -> void:
	var path := "user://binary_reader.gdtable"
	_make_items().save(path)
	var reader := DataTableReader.new()
	expect_equal(reader.is_open(), false, "reader starts closed")
	expect_equal(reader.open(path), OK, "open a binary file")
	expect_equal(reader.is_open(), true, "reader is open")
	var columns := reader.get_columns()
	expect_equal(columns.size(), 3, "column count")
	expect_equal(str(columns[0].name), "id", "column 1 name")
	expect_equal(columns[1].type, TYPE_STRING, "column 2 type")
	expect_equal(reader.get_row_count(), 3, "row count of a rows file")
	expect_equal(reader.get_row_index(), 0, "row index at the start")
	var first := reader.read_row()
	expect_equal(first["id"], 1, "first row id")
	expect_equal(reader.get_row_index(), 1, "row index after one row")
	var second := reader.read_row()
	expect_equal(second.has("hp"), false, "absent cell is not in the row")
	var rest := DataTable.new()
	expect_equal(reader.read_rows(rest, 5), ERR_FILE_EOF, "read_rows at the end of the file")
	expect_equal(rest.get_row_count(), 1, "read_rows stops at the end")
	expect_equal(reader.is_eof(), true, "eof after the last row")
	expect_equal(reader.read_row().is_empty(), true, "read_row at the end is empty")
	expect_equal(reader.read_object(BinaryTableItem.new()), ERR_FILE_EOF, "read_object at the end")
	expect_equal(reader.seek_row(0), OK, "seek back to row 0")
	var item := BinaryTableItem.new()
	expect_equal(reader.read_object(item), OK, "read_object sets the properties")
	expect_equal(item.id, 1, "read_object: id")
	expect_equal(item.name, "Archer", "read_object: name")
	expect_equal(item.hp, 40, "read_object: hp")
	expect_equal(reader.seek_row(2), OK, "seek forward to row 2")
	expect_equal(reader.read_row()["id"], 3, "row 2 after seek forward")
	# Expected error: seeking after the end fails.
	expect(reader.seek_row(10) != OK, "seek after the end fails")
	reader.close()
	expect_equal(reader.is_open(), false, "reader is closed")
	expect_equal(reader.get_row_count(), 0, "row count is 0 when closed")
	DirAccess.remove_absolute(path)


func _test_reader_errors() -> void:
	var path := "user://binary_bad.gdtable"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("not a table")
	file.close()
	var reader := DataTableReader.new()
	# Expected error: the file is not a table.
	expect_equal(reader.open(path), ERR_CANT_OPEN, "bad file opens with ERR_CANT_OPEN")
	expect_equal(reader.is_open(), false, "bad file leaves the reader closed")
	DirAccess.remove_absolute(path)


func _test_reader_csv() -> void:
	var path := "user://binary_items.csv"
	_make_items().save(path)
	var options := SerializerOptions.new()
	options.infer_types = true
	var reader := DataTableReader.new()
	reader.open(path, options)
	expect_equal(reader.get_row_count(), -1, "csv row count is unknown")
	var row := reader.read_row()
	expect_equal(row["id"], 1, "csv int cell value")
	expect_equal(typeof(row["id"]), TYPE_INT, "csv int cell is typed by infer_types")
	reader.close()
	DirAccess.remove_absolute(path)


func _test_reader_free() -> void:
	var path := "user://binary_free.gdtable"
	_make_items().save(path)
	var reader := DataTableReader.new()
	reader.open(path)
	reader.read_row()
	reader = null
	expect_equal(DirAccess.remove_absolute(path), OK, "file deleted after the reader is freed mid-file")


func _test_resource_loader() -> void:
	var path := "user://binary_resource.gdtable"
	expect_equal(ResourceSaver.save(_make_items(), path), OK, "ResourceSaver writes a .gdtable file")
	expect_equal(ResourceLoader.get_resource_type(path), "DataTable", "the loader types a .gdtable file as DataTable")
	var loaded = load(path)
	expect(loaded is DataTable, "load() of a .gdtable file gives a DataTable")
	expect_equal(loaded.get_row_count(), 3, "loaded table: row count")
	expect_equal(loaded.get_cell(0, loaded.find_column("name")), "Archer", "loaded table: string cell")
	expect_equal(loaded.has_cell(1, loaded.find_column("hp")), false, "loaded table: absent cell")
	expect_equal(loaded.table_name, "Items", "loaded table: table name")
	DirAccess.remove_absolute(path)
	if FileAccess.file_exists(path + ".uid"):
		DirAccess.remove_absolute(path + ".uid")
