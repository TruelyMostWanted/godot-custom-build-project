extends Node
## Minimal example of the binary table format (.gdtable): the snippets of the wiki guide, in order. Same as scripts/cs/Example.cs.


func _ready() -> void:
	# Save a table as binary and load it back.
	var items := DataTable.new()
	items.table_name = "Items"
	items.add_column(&"id", TYPE_INT)
	items.add_column(&"name", TYPE_STRING)
	items.add_column(&"hp", TYPE_INT)
	items.add_row({"id": 1, "name": "Archer", "hp": 40})
	items.add_row({"id": 2, "name": "Knight"})
	items.add_row({"id": 3, "name": "Mage", "hp": 30})
	items.save("user://items.gdtable")
	var loaded := DataTable.load_table("user://items.gdtable")
	print("Loaded rows: ", loaded.get_row_count())

	# A .gdtable file is a DataTable resource: load() and ResourceSaver work too.
	var resource: DataTable = load("user://items.gdtable")
	print("Loaded with load(): ", resource.get_row_count())
	ResourceSaver.save(resource, "user://items_copy.gdtable")

	# Save in the columns layout.
	var columns_options := SerializerOptions.new()
	columns_options.binary_layout = SerializerOptions.TABLE_LAYOUT_COLUMNS
	items.save("user://items_columns.gdtable", columns_options)
	var loaded_columns := DataTable.load_table("user://items_columns.gdtable")
	print("Columns layout rows: ", loaded_columns.get_row_count())

	# Raw layout: no header, the schema is needed to read the bytes.
	var raw_options := SerializerOptions.new()
	raw_options.binary_layout = SerializerOptions.TABLE_LAYOUT_RAW
	var raw_bytes := items.to_bytes(DataTable.FORMAT_BINARY, raw_options)
	var from_raw := DataTable.create_from_bytes(raw_bytes, DataTable.FORMAT_BINARY, items.schema, raw_options)
	print("Raw bytes: ", raw_bytes.size(), " rows: ", from_raw.get_row_count())

	# Stream the rows of a file one by one.
	var reader := DataTableReader.new()
	reader.open("user://items.gdtable")
	while not reader.is_eof():
		print(reader.read_row())
	reader.close()

	# Read one row into an object: the properties are named like the columns.
	var item := BinaryTableItem.new()
	reader.open("user://items.gdtable")
	reader.read_object(item)
	print("First item: ", item.id, " ", item.name, " ", item.hp)

	# Jump to row 2 (0-based) and read from there.
	reader.seek_row(2)
	print("Row at 2: ", reader.read_row())
	reader.close()

	# Remove the files of this example.
	DirAccess.remove_absolute("user://items.gdtable")
	DirAccess.remove_absolute("user://items_columns.gdtable")
	DirAccess.remove_absolute("user://items_copy.gdtable")
	get_tree().quit()
