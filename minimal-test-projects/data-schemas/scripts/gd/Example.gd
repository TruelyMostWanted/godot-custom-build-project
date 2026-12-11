extends Node
## Minimal example of Data Schemas: the snippets of the wiki guide, in order, one function per section.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Data-Schemas
## In the editor: the schema in the Inspector, live errors in the script editor and the CSV Table dock (no code).


func _ready() -> void:
	# Using the API
	_using_the_api()
	_build_in_code()
	# Lines, options and the result
	_lines()
	# Validate an INI file
	_validate_ini()
	# Validate JSON
	_validate_json()
	# Validate YAML and TOML
	_validate_yaml()
	# Validate XML
	_validate_xml()
	# Check all data files in one step: an EditorScript, editor only (File > Run in the script editor).
	get_tree().quit()


func _using_the_api() -> void:
	# CSV.new() and load(path) instead of load(): the engine prints a false "Resource file not found" for a Keep File CSV.
	var units := CSV.new()
	units.load("res://data-schemas/resources/units.csv")
	var schema := load("res://data-schemas/resources/units_schema.tres") as DataTableSchema
	var result := units.validate(schema)
	for i in result.get_issue_count():
		print("Row %d, column %d: %s" % [result.get_issue_row(i), result.get_issue_column(i), result.get_issue_message(i)])


func _build_in_code() -> void:
	var schema := DataTableSchema.create_from_data({ "name": TYPE_STRING, "hp": TYPE_INT, "ranged": TYPE_BOOL })
	schema.get_column("name").unique = true
	schema.get_column("hp").set_range(1, 200)
	var unit_class := DataTableColumn.new()
	unit_class.name = &"class"
	unit_class.set_enum_values(PackedStringArray(["warrior", "ranger", "caster"]))
	schema.add_column(unit_class)
	print("Fields: ", schema.columns.size())


func _lines() -> void:
	var schema := load("res://data-schemas/resources/units_schema.tres") as DataTableSchema
	var options := DataTableValidationOptions.new()
	options.keep_positions = true
	var units := CSV.new()
	units.parse(FileAccess.get_file_as_string("res://data-schemas/resources/units.csv"), true)
	var result := units.validate(schema, options)
	print(result.get_issue_line(0))


func _validate_ini() -> void:
	var section := DataTableColumn.new()
	section.name = &"section"
	section.type = TYPE_DICTIONARY
	section.schema = DataTableSchema.create_from_data({ "hp": TYPE_INT, "name": TYPE_STRING })
	var schema := DataTableSchema.new()
	schema.extra_columns = DataTableSchema.EXTRA_COLUMN_POLICY_MATCH_TEMPLATE
	schema.extra_column_template = section
	var result := (load("res://data-schemas/resources/monsters.ini") as INI).validate(schema)
	for i in result.get_issue_count():
		print(result.get_issue_path(i), ": ", result.get_issue_message(i))


func _validate_json() -> void:
	var schema := DataTableSchema.create_from_data({ "name": TYPE_STRING, "hp": TYPE_INT, "drops": [TYPE_STRING] })
	var text := FileAccess.get_file_as_string("res://data-schemas/resources/enemies.json")
	var result := schema.validate(JSON.parse_string(text)["enemies"])
	result.resolve_lines(text)
	for i in result.get_issue_count():
		print("Line ", result.get_issue_line(i), ": ", result.get_issue_message(i))


func _validate_yaml() -> void:
	var schema := DataTableSchema.create_from_data({ "enemies": [{ "name": TYPE_STRING, "hp": TYPE_INT }] })
	schema.extra_columns = DataTableSchema.EXTRA_COLUMN_POLICY_ALLOW
	schema.get_column("enemies").element_schema.extra_columns = DataTableSchema.EXTRA_COLUMN_POLICY_ALLOW
	var options := DataTableValidationOptions.new()
	var result := schema.validate(YAMLDeserializer.deserialize_from_file("res://data-schemas/resources/enemies.yaml"), options)
	print("enemies.yaml valid: ", result.is_valid())


func _validate_xml() -> void:
	var spawn := DataTableSchema.create_from_data({ "enemy": TYPE_STRING, "x": TYPE_INT, "y": TYPE_INT })
	var spawns := DataTableColumn.new()
	spawns.name = &"spawn"
	spawns.type = TYPE_ARRAY
	spawns.element_schema = spawn
	var level := DataTableSchema.create_from_data({ "name": TYPE_STRING, "time": TYPE_INT, "music": TYPE_STRING })
	level.add_column(spawns)
	var result := (load("res://data-schemas/resources/level.xml") as XML).validate(level)
	print("level.xml valid: ", result.is_valid())
