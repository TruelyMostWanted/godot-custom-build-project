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
	var hp_values: PackedInt64Array = units.get_column(hp_column)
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
	print("Names by hp: ", units.get_column(units.find_column(&"name")))

	# Validate with the rules of the columns.
	var hp_field: DataField = units.schema.get_field(&"hp")
	hp_field.required = true
	var validation: DataValidation = units.validate()
	print("Issues: ", validation.get_issue_count())

	# Records (JSON, YAML, TOML).
	var records: Array = JSON.parse_string('[{"id": 1, "tags": ["fast"]}, {"id": 2}]')
	var from_json := DataTable.create_from_records(records)
	print("JSON columns: ", from_json.get_column_count())
	print("Back to JSON: ", JSON.stringify(from_json.to_records()))

	# CSV.
	var csv: CSV = units.to_csv()
	print("CSV header: ", csv.header)
	var from_csv := DataTable.create_from_csv(csv, units.schema)
	print("CSV hp type: ", type_string(from_csv.get_column_type(from_csv.find_column(&"hp"))))

	# Share the columns between tables.
	var shared := DataSchema.create_from_dictionary({ "id": TYPE_INT, "name": TYPE_STRING })
	var heroes := DataTable.new()
	heroes.schema = shared
	var villains := DataTable.new()
	villains.schema = shared
	heroes.add_column(&"level", TYPE_INT)
	print("Villain columns: ", villains.get_column_count())

	get_tree().quit()


func _on_cells_changed(row: int, column: int, row_count: int, column_count: int) -> void:
	print("Cells changed at ", row, ", ", column, " (", row_count, " x ", column_count, ")")


func _on_rows_inserted(row: int, count: int) -> void:
	print(count, " row inserted at ", row)
