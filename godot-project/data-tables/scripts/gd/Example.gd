extends Node
## Minimal example of Data Tables: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Data-Tables


func _ready() -> void:
	# Create a table.
	var units := DataTable.new()
	units.add_column(&"id", TYPE_INT)
	units.add_column(&"name", TYPE_STRING)
	units.add_column(&"hp", TYPE_INT)
	units.add_row({ "id": 1, "name": "Archer", "hp": 40 })
	units.add_row({ "id": 2, "name": "Knight" })
	units.add_row({ "id": 3, "name": "Mage", "hp": 30 })
	print("Rows: ", units.get_row_count())

	# Read and write cells.
	var hp_column: int = units.find_column(&"hp")
	units.set_cell(1, hp_column, "55")
	var knight_hp: int = units.get_cell(1, hp_column)
	print("Knight hp: ", knight_hp)

	# Absent cells.
	units.erase_cell(1, hp_column)
	var has_hp: bool = units.has_cell(1, hp_column)
	var knight: Dictionary = units.get_row(1)
	print("Knight has hp: ", has_hp)
	print("Knight row: ", knight)

	# Read a whole column.
	var hp_values: PackedInt64Array = units.get_column_values(hp_column)
	print("All hp: ", hp_values)

	# React to changes.
	units.cells_changed.connect(_on_cells_changed)
	units.rows_inserted.connect(_on_rows_inserted)
	units.set_cell(0, hp_column, 45)
	units.add_row({ "id": 4, "name": "Rogue", "hp": 35 })

	# Find and sort rows.
	var strong: PackedInt32Array = units.find_rows(hp_column, 45)
	print("Rows with 45 hp: ", strong)
	units.sort_rows(hp_column, DataTable.SORT_ORDER_DESCENDING)
	print("Names by hp: ", units.get_column_values(units.find_column(&"name")))

	# Validate with the rules of the columns.
	var hp_field: DataTableColumn = units.schema.get_column(&"hp")
	hp_field.required = true
	var validation: DataTableValidation = units.validate()
	print("Issues: ", validation.get_issue_count())

	# Records (JSON, YAML, TOML).
	var records: Array = JSON.parse_string('[{"id": 1, "tags": ["fast"]}, {"id": 2}]')
	var from_json := DataTable.create_from_records(records)
	print("JSON columns: ", from_json.get_column_count())
	print("Back to JSON: ", JSON.stringify(from_json.rows))

	# Formats: save the same table in every format, then load it back.
	var items := DataTable.new()
	items.table_name = &"Items"
	items.row_name = &"Item"
	items.add_column(&"Id", TYPE_INT)
	items.add_column(&"Name", TYPE_STRING)
	items.add_row({ "Id": 1, "Name": "Sword" })
	items.add_row({ "Id": 2, "Name": "Shield" })
	items.save("user://items.json")
	items.save("user://items.csv")
	items.save("user://items.ini")
	items.save("user://items.xml")
	items.save("user://items.yaml")
	items.save("user://items.toml")
	items.save("user://items.db")
	var loaded := DataTable.load_table("user://items.yaml", items.schema)
	print("Loaded rows: ", loaded.get_row_count())
	var csv_table := DataTable.load_table("user://items.csv")
	print("CSV columns: ", csv_table.get_column_count())

	# The same table as text, in each format.
	print(items.to_text(DataTable.FORMAT_JSON))
	print(items.to_text(DataTable.FORMAT_CSV))
	print(items.to_text(DataTable.FORMAT_INI))
	print(items.to_text(DataTable.FORMAT_XML))
	print(items.to_text(DataTable.FORMAT_YAML))
	print(items.to_text(DataTable.FORMAT_TOML))
	print(items.to_text(DataTable.FORMAT_SQLITE))

	# A nested column does not fit CSV.
	var stats := DataTable.new()
	stats.add_column(&"Id", TYPE_INT)
	stats.add_column(&"Tags", TYPE_ARRAY)
	stats.add_row({ "Id": 1, "Tags": ["fast"] })
	print("Issue: ", stats.get_format_issue(DataTable.FORMAT_CSV))

	# A Key column writes a dictionary of records.
	var weapons := DataTable.new()
	weapons.add_column(&"Key", TYPE_STRING)
	weapons.add_column(&"Damage", TYPE_INT)
	weapons.schema.key_column = &"Key"
	weapons.add_row({ "Key": "sword", "Damage": 5 })
	print(weapons.to_text(DataTable.FORMAT_JSON))

	# Share the columns between tables.
	var shared := DataTableSchema.create_from_dictionary({ "id": TYPE_INT, "name": TYPE_STRING })
	var heroes := DataTable.new()
	heroes.schema = shared
	var villains := DataTable.new()
	villains.schema = shared
	heroes.add_column(&"level", TYPE_INT)
	print("Villain columns: ", villains.get_column_count())

	# Names, bulk rows and find_row() by the key column.
	units.table_name = &"units"
	units.row_name = &"unit"
	units.add_rows([{ "id": 5, "name": "Druid" }])
	units.schema.key_column = &"id"
	print("Row of id 2: ", units.find_row(2))

	# A schema from a class, also from an empty typed array.
	var typed: Array[DataTableUnit] = []
	var from_class := DataTableSchema.create_from_class(typed)
	print("Class columns: ", from_class.columns.size())

	# Show the table in a grid, and let the user rename and retype columns.
	var grid := DataTableGrid.new()
	grid.table = units
	grid.custom_minimum_size = Vector2(400, 200)
	add_child(grid)
	grid.column_edit = DataTableGrid.COLUMN_PERMISSION_RENAME | DataTableGrid.COLUMN_PERMISSION_RETYPE
	grid.apply_column_edit(1, DataTableGrid.COLUMN_ACTION_RENAME, "title")
	print("Column 1 is now: ", units.get_column_name(1))

	# Filter the view: the table keeps all rows.
	grid.set_filter("ight", units.find_column(&"title"))
	print("Rows shown: ", grid.get_shown_row_count(), " of ", units.get_row_count())
	grid.filter_text = ""

	# An enum column: the editor is an OptionButton.
	units.add_column(&"rank", TYPE_STRING)
	units.schema.get_column(&"rank").set_enum_values(["bronze", "silver", "gold"])
	grid.edit_cell(0, units.find_column(&"rank"))
	grid.submit_cell_edit("gold")
	print("Archer rank: ", units.get_cell(0, units.find_column(&"rank")))

	# A read-only list: clicks are reported, nothing gets selected.
	grid.select_mode = DataTableGrid.SELECTION_KIND_NONE

	# A container: the grid with a toolbar, a search field and a status bar.
	var box := DataTableContainer.new()
	box.table = units
	var history := UndoRedo.new()
	box.undo_redo = history
	box.toolbar_buttons = DataTableContainer.TOOLBAR_ADD_ROW | DataTableContainer.TOOLBAR_REMOVE_ROWS | DataTableContainer.TOOLBAR_UNDO | DataTableContainer.TOOLBAR_REDO
	box.set_empty_text("No units")
	box.set_status_message("Loaded")
	box.get_toolbar().add_child(Button.new())
	add_child(box)

	# An edit in the container is one undo step.
	box.get_grid().edit_cell(0, hp_column)
	box.get_grid().submit_cell_edit("70")
	print("Archer hp after edit: ", units.get_cell(0, hp_column))
	history.undo()
	print("Archer hp after undo: ", units.get_cell(0, hp_column))

	# The container does not own the history: remove it, then free it.
	box.undo_redo = null
	history.free()

	# Arrays: a typed array of resources is a table, and the other way round.
	var squad: Array[DataTableUnit] = []
	for index in 2:
		var unit := DataTableUnit.new()
		unit.id = index + 1
		unit.name = "Unit %d" % (index + 1)
		squad.append(unit)
	var squad_table := DataTable.create_from_array(squad)
	print("Squad rows: ", squad_table.get_row_count())
	DataTable.save_array(squad, "user://squad.csv")
	var loaded_squad: Array[DataTableUnit] = []
	DataTable.load_array("user://squad.csv", loaded_squad)
	print("Loaded units: ", loaded_squad.size())

	# Only some columns, and a nested resource as dotted columns
	var gear: Array[DataTableGear] = [DataTableGear.new()]
	gear[0].data = DataTableGearData.new()
	var gear_options := SerializerOptions.new()
	gear_options.property_filter = PackedStringArray(["p:name", "t:Color", "p:data.price"])
	gear_options.nested_mode = SerializerOptions.NESTED_FLATTEN
	var gear_table := DataTable.create_from_array(gear, null, gear_options)
	print("Gear columns: ", gear_table.get_column_count())

	# Row header and matrix: a levels x stats matrix with int keys.
	var levels: DataTable = DataTable.create_matrix(range(1, 4), ["hp", "attack"], TYPE_INT, 0, &"Level", TYPE_INT)
	levels.set_value(2, &"attack", 12)
	var attack: int = levels.get_value(2, &"attack")
	print("Level 2 attack: ", attack)

	# The key column is marked in the file: CSV leaves the corner cell empty, XML writes key="Level".
	var matrix_path := "user://levels_example.gdtable"
	levels.save(matrix_path)
	var reader := DataTableReader.new()
	reader.open(matrix_path)
	print("Key column of the file: ", reader.get_key_column())
	reader.close()
	DirAccess.remove_absolute(matrix_path)

	# Item ids x locales: String keys.
	var texts: DataTable = DataTable.create_matrix(["sword", "shield"], ["en", "de"], TYPE_STRING, "")
	texts.set_value("shield", &"de", "Schild")
	var shield_de: String = texts.get_value("shield", &"de")
	print("Shield (de): ", shield_de)

	# A key column on a normal table: get_value reads the row of the key.
	var monsters: DataTable = DataTable.new()
	monsters.add_columns({ "id": TYPE_INT, "name": TYPE_STRING })
	monsters.add_row({ "id": 1, "name": "Slime" })
	monsters.add_row({ "id": 2, "name": "Orc" })
	monsters.key_column = &"id"
	var orc_name: String = monsters.get_value(2, &"name")
	print("Monster 2: ", orc_name)
	get_tree().quit()


func _on_cells_changed(row: int, column: int, row_count: int, column_count: int) -> void:
	print("Cells changed at ", row, ", ", column, " (", row_count, " x ", column_count, ")")


func _on_rows_inserted(row: int, count: int) -> void:
	print(count, " row inserted at ", row)
