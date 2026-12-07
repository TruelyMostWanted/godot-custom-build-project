extends FeatureTest
## Full API test of Data Schemas: every method, property and constant of DataTableSchema, DataTableColumn, DataTableValidation and
## DataTableValidationOptions, validate() of every text format, line numbers and big data. Same tests as scripts/cs/Test.cs.
## items.csv has a header, valid rows, invalid rows and one quoted cell over two lines. Rows are 0-based data rows
## (header excluded), lines are 1-based.

const RES := "res://data-schemas/resources/"
const UNITS := "res://data-schemas/resources/units.csv"
const UNITS_SCHEMA := "res://data-schemas/resources/units_schema.tres"
const MANY_ROWS := 100000
const JSON_RECORDS := 3000
const JSON_MS := 2000
const ISSUE_CAP := 200


func _run_tests() -> void:
	_test_defaults()
	_test_constants()
	_test_field_setters()
	_test_enum_values()
	_test_schema_resource()
	_test_csv_file()
	_test_csv_positions()
	_test_csv_columns()
	_test_dictionary()
	_test_options()
	_test_json()
	_test_ini()
	_test_xml()
	_test_nested_and_yaml()
	_test_add_issue()
	_test_file_patterns()
	_test_issue_cap()
	_test_json_lines()
	_test_many_rows()
	_test_create_from_resource()


## id (int, unique, required), name (not empty), rarity (enum), hp (0..100, default 10), code (pattern): items_schema.tres in code.
func _item_schema() -> DataTableSchema:
	var schema := DataTableSchema.create_from_data({ "id": TYPE_INT, "name": TYPE_STRING, "rarity": TYPE_STRING, "hp": TYPE_INT, "code": TYPE_STRING })
	for field: DataTableColumn in schema.columns:
		field.required = field.name == &"id"
	schema.get_column("id").unique = true
	schema.get_column("name").allow_empty = false
	schema.get_column("rarity").set_enum_values(PackedStringArray(["common", "rare"]))
	schema.get_column("hp").set_range(0, 100)
	schema.get_column("hp").default_value = 10
	schema.get_column("code").pattern = "[A-Z]{2}[0-9]+"
	return schema


func _has_issue(result: DataTableValidation, kind: int, field: String, row: int = -1) -> bool:
	for i in result.get_issue_count():
		if result.get_issue_kind(i) == kind and result.get_issue_column_name(i) == field and result.get_issue_row(i) == row:
			return true
	return false


func _paths(result: DataTableValidation) -> PackedStringArray:
	var paths := PackedStringArray()
	for i in result.get_issue_count():
		paths.append(result.get_issue_path(i))
	return paths


func _test_defaults() -> void:
	var field := DataTableColumn.new()
	expect_equal(field.name, &"", "DataTableColumn.name defaults to empty")
	expect_equal(field.type, TYPE_STRING, "DataTableColumn.type defaults to String")
	expect_equal(field.hint, PROPERTY_HINT_NONE, "DataTableColumn.hint defaults to none")
	expect_equal(field.hint_string, "", "DataTableColumn.hint_string defaults to empty")
	expect(not field.required, "DataTableColumn.required defaults to false")
	expect(not field.unique, "DataTableColumn.unique defaults to false")
	expect(field.allow_empty, "DataTableColumn.allow_empty defaults to true")
	expect(field.default_value == null, "DataTableColumn.default_value defaults to null")
	expect_equal(field.description, "", "DataTableColumn.description defaults to empty")
	expect_equal(field.pattern, "", "DataTableColumn.pattern defaults to empty")
	expect(field.schema == null, "DataTableColumn.schema defaults to null")
	expect(field.element_schema == null, "DataTableColumn.element_schema defaults to null")
	expect_equal(field.element_type, TYPE_NIL, "DataTableColumn.element_type defaults to Nil")
	var schema := DataTableSchema.new()
	expect_equal(schema.columns, [], "DataTableSchema.columns defaults to empty")
	expect_equal(schema.extra_columns, DataTableSchema.EXTRA_COLUMN_POLICY_REJECT, "DataTableSchema.extra_columns defaults to REJECT")
	expect(schema.extra_column_template == null, "DataTableSchema.extra_column_template defaults to null")
	expect_equal(schema.file_patterns, PackedStringArray(), "DataTableSchema.file_patterns defaults to empty")
	var options := DataTableValidationOptions.new()
	expect_equal(options.max_issues, 1000, "DataTableValidationOptions.max_issues defaults to 1000")
	expect(not options.stop_on_first, "DataTableValidationOptions.stop_on_first defaults to false")
	expect(not options.keep_positions, "DataTableValidationOptions.keep_positions defaults to false")
	expect(DataTableValidation.new().is_valid(), "a new DataTableValidation is valid")


func _test_constants() -> void:
	expect_equal(DataTableSchema.EXTRA_COLUMN_POLICY_ALLOW, 1, "EXTRA_COLUMN_POLICY_ALLOW")
	expect_equal(DataTableSchema.EXTRA_COLUMN_POLICY_MATCH_TEMPLATE, 2, "EXTRA_COLUMN_POLICY_MATCH_TEMPLATE")
	expect_equal(DataTableSchema.EXTRA_COLUMN_POLICY_MAX, 3, "EXTRA_COLUMN_POLICY_MAX")
	var kinds := [DataTableValidation.ISSUE_KIND_MISSING_COLUMN, DataTableValidation.ISSUE_KIND_UNKNOWN_COLUMN, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, DataTableValidation.ISSUE_KIND_OUT_OF_RANGE, DataTableValidation.ISSUE_KIND_NOT_IN_ENUM, DataTableValidation.ISSUE_KIND_PATTERN_MISMATCH, DataTableValidation.ISSUE_KIND_EMPTY_REQUIRED, DataTableValidation.ISSUE_KIND_DUPLICATE_KEY, DataTableValidation.ISSUE_KIND_PARSE_ERROR, DataTableValidation.ISSUE_KIND_INVALID_LOCALE, DataTableValidation.ISSUE_KIND_MAX]
	expect_equal(kinds, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 17], "ISSUE_KIND_* of data tables are 0 to 9, ISSUE_KIND_MAX is 17 (Markdown kinds follow)")
	expect_equal(DataTableValidation.POSITION_NONE, -1, "POSITION_NONE is -1")


func _test_field_setters() -> void:
	var field := DataTableColumn.new()
	field.description = "Hit points."
	expect_equal(field.description, "Hit points.", "description")
	field.set_range(1, 200)
	expect_equal(field.hint, PROPERTY_HINT_RANGE, "set_range() sets the hint RANGE")
	expect_equal(field.hint_string, "1.0,200.0,1.0", "set_range() writes min, max and step")
	field.set_enum_values(PackedStringArray(["warrior", "ranger"]))
	expect_equal(field.hint, PROPERTY_HINT_ENUM, "set_enum_values() sets the hint ENUM")
	expect_equal(field.hint_string, "warrior,ranger", "set_enum_values() writes the names")


func _test_enum_values() -> void:
	var quality := DataTableColumn.new()
	quality.name = &"quality"
	quality.type = TYPE_INT
	quality.hint = PROPERTY_HINT_ENUM
	quality.hint_string = "Low,High:5"
	var schema := DataTableSchema.new()
	schema.add_column(quality)
	expect(schema.validate({ "quality": 0 }).is_valid(), "an int enum \"Low,High:5\": Low is 0")
	expect(schema.validate({ "quality": 5 }).is_valid(), "an int enum \"Low,High:5\": High is 5")
	expect(not schema.validate({ "quality": 1 }).is_valid(), "an int enum \"Low,High:5\": 1 is not a value")


func _test_schema_resource() -> void:
	var schema := load(RES + "items_schema.tres") as DataTableSchema
	expect_equal(schema.columns.size(), 5, "items_schema.tres has five fields")
	expect_equal(schema.find_column("hp"), 3, "find_column()")
	expect_equal(schema.find_column("missing"), -1, "find_column() of a missing field")
	expect(schema.get_column("missing") == null, "get_column() of a missing field is null")
	var id_field: DataTableColumn = schema.get_column("id")
	expect(id_field.required, "id is required")
	expect(id_field.unique, "id is unique")
	var hp: DataTableColumn = schema.get_column("hp")
	expect_equal(hp.hint_string, "0,100,1", "hp has the range 0 to 100")
	expect_equal(hp.default_value, 10, "hp has the default 10")
	expect_equal(schema.get_column("rarity").hint_string, "common,rare", "rarity is an enum")
	expect(not schema.get_column("name").allow_empty, "name must not be empty")
	expect_equal(schema.convert_value("hp", "42"), 42, "convert_value() to int")
	expect_equal(schema.convert_value("name", "abc"), "abc", "convert_value() to String")


func _test_csv_file() -> void:
	var schema := load(RES + "items_schema.tres") as DataTableSchema
	var csv := CSV.new()
	expect_equal(csv.load(RES + "items.csv"), OK, "items.csv loads")
	expect_equal(csv.get_row_count(), 4, "items.csv has four data rows")
	var result := csv.validate(schema)
	expect(not result.is_valid(), "items.csv is not valid")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_DUPLICATE_KEY, "id", 2), "duplicate id in row 2")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_EMPTY_REQUIRED, "name", 2), "empty name in row 2")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_NOT_IN_ENUM, "rarity", 2), "rarity epic in row 2")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "hp", 2), "hp x in row 2")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_PATTERN_MISMATCH, "code", 2), "code ab in row 2")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_OUT_OF_RANGE, "hp", 3), "hp 500 in row 3")
	expect_equal(result.get_issue_count(), 6, "six issues in items.csv")
	expect_equal(result.get_invalid_rows(), PackedInt32Array([2, 3]), "get_invalid_rows()")
	expect_equal(result.get_issue_message(0), "\"id\": the value \"2\" is already used by entry 1.", "get_issue_message()")
	expect_equal(result.get_issue_line(0), DataTableValidation.POSITION_NONE, "no line without keep_positions")


func _test_csv_positions() -> void:
	var text: String = FileAccess.get_file_as_string(RES + "items.csv")
	var csv := CSV.new()
	expect_equal(csv.parse(text, true), OK, "parse() with keep_text")
	var options := DataTableValidationOptions.new()
	options.keep_positions = true
	var result := csv.validate(_item_schema(), options)
	expect_equal(result.get_issue_count(), 6, "six issues with positions")
	# Row 1 spans lines 3 and 4, so row 2 is on line 5 and row 3 on line 6.
	for i in result.get_issue_count():
		var row: int = result.get_issue_row(i)
		var line: int = result.get_issue_line(i)
		expect_equal(line, row + 3, "the issue of row %d is on line %d" % [row, row + 3])
	expect_equal(result.get_issue_column(5), 3, "hp is column 3")

	var extra := CSV.new()
	extra.parse("id,name,colour\n1,Sword,red\n")
	var extra_result := extra.validate(_item_schema())
	expect_equal(extra_result.get_issue_count(), 1, "an unknown column is the only issue")
	expect(_has_issue(extra_result, DataTableValidation.ISSUE_KIND_UNKNOWN_COLUMN, "colour"), "unknown column colour")
	var missing := CSV.new()
	missing.parse("name\nSword\n")
	expect(_has_issue(missing.validate(_item_schema()), DataTableValidation.ISSUE_KIND_MISSING_COLUMN, "id"), "missing required column id")
	var broken := CSV.new()
	broken.parse("id\n\"open\n")
	var broken_result := broken.validate(_item_schema())
	expect_equal(broken_result.get_issue_count(), 1, "a parse error is the only issue")
	expect_equal(broken_result.get_issue_kind(0), DataTableValidation.ISSUE_KIND_PARSE_ERROR, "ISSUE_KIND_PARSE_ERROR")
	var valid := CSV.new()
	valid.parse("id,name,rarity,hp,code\n1,Sword,common,10,AB1\n2,Axe,rare,,CD2\n")
	expect(valid.validate(_item_schema()).is_valid(), "a valid CSV is valid (an empty hp is fine)")


func _test_csv_columns() -> void:
	var units := CSV.new()
	units.load(UNITS)
	var schema := load(UNITS_SCHEMA) as DataTableSchema
	var result := units.validate(schema)
	expect_equal(result.get_invalid_rows(), PackedInt32Array([3]), "units.csv: only the ghost row is invalid")
	expect_equal(result.get_issue_column(0), 1, "class is column 1")
	expect_equal(result.get_issue_column(1), 2, "hp is column 2")
	expect_equal(result.get_issue_column(2), 3, "ranged is column 3")
	var reordered := CSV.new()
	reordered.parse("ranged,hp,class,name\nmaybe,60,ranger,archer\n")
	var reordered_result := reordered.validate(schema)
	expect_equal(reordered_result.get_issue_column(0), 0, "columns map to fields by header name, not order")


func _test_dictionary() -> void:
	var schema := _item_schema()
	var data := { "name": "", "rarity": "epic", "hp": 150, "code": "x1", "colour": "red" }
	var result := schema.validate(data)
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_MISSING_COLUMN, "id"), "missing field id")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_EMPTY_REQUIRED, "name"), "empty name")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_NOT_IN_ENUM, "rarity"), "rarity not in enum")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_OUT_OF_RANGE, "hp"), "hp out of range")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_PATTERN_MISMATCH, "code"), "code pattern mismatch")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_UNKNOWN_COLUMN, "colour"), "unknown field colour")
	expect_equal(result.get_issue_count(), 6, "six issues for the Dictionary")
	data["id"] = "abc"
	var typed := schema.validate(data)
	expect(_has_issue(typed, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "id"), "id is not an int")
	schema.extra_columns = DataTableSchema.EXTRA_COLUMN_POLICY_ALLOW
	var allowed := schema.validate(data)
	expect(not _has_issue(allowed, DataTableValidation.ISSUE_KIND_UNKNOWN_COLUMN, "colour"), "EXTRA_COLUMN_POLICY_ALLOW accepts unknown fields")


func _test_options() -> void:
	var schema := _item_schema()
	var data := { "hp": 500, "code": "?" }
	var options := DataTableValidationOptions.new()
	options.stop_on_first = true
	expect_equal(schema.validate(data, options).get_issue_count(), 1, "stop_on_first gives one issue")
	options.stop_on_first = false
	options.max_issues = 2
	expect_equal(schema.validate(data, options).get_issue_count(), 2, "max_issues caps the issues")
	expect_equal(schema.validate(data).get_issue_count(), 3, "without options all three issues")
	var records := []
	for i in 1500:
		records.append({ "id": "x" })
	var ids := DataTableSchema.create_from_data({ "id": TYPE_INT })
	expect_equal(ids.validate(records).get_issue_count(), 1000, "the default max_issues is 1000")
	options.max_issues = -1
	expect_equal(ids.validate(records, options).get_issue_count(), 1500, "max_issues = -1 keeps all issues")


func _test_json() -> void:
	var text: String = FileAccess.get_file_as_string(RES + "items.json")
	var data: Array = JSON.parse_string(text)
	var schema := DataTableSchema.create_from_data({ "id": TYPE_INT, "name": TYPE_STRING, "stats": { "atk": TYPE_INT }, "tags": [TYPE_STRING], "drops": [{ "item": TYPE_STRING, "count": TYPE_INT }] })
	expect_equal(schema.columns.size(), 5, "create_from_data() makes five fields")
	expect(schema.get_column("id").required, "create_from_data() fields are required")
	expect_equal(schema.get_column("stats").type, TYPE_DICTIONARY, "a Dictionary value is a nested schema")
	expect_equal(schema.get_column("tags").element_type, TYPE_STRING, "an Array of a type is a list")
	expect(schema.get_column("drops").element_schema != null, "an Array of a Dictionary is a list of records")
	schema.get_column("id").unique = true
	var result := schema.validate(data)
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_DUPLICATE_KEY, "id", 1), "duplicate id in record 1")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "atk", 1), "the nested atk is not an int")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "tags", 1), "a tags element is not a String")
	expect(_has_issue(result, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "count", 1), "count in drops is not an int")
	expect_equal(result.get_issue_count(), 4, "four issues in items.json")
	expect_equal(result.get_invalid_rows(), PackedInt32Array([1]), "the index of a JSON array is the row")
	expect(_paths(result).has("1/drops/0/count"), "get_issue_path() of the nested count")
	result.resolve_lines(text)
	for i in result.get_issue_count():
		expect_equal(result.get_issue_line(i), 3, "resolve_lines(): issue %d is on line 3" % i)
	expect(schema.validate(data.slice(0, 1)).is_valid(), "the first record alone is valid")


func _test_ini() -> void:
	var section := DataTableColumn.new()
	section.name = &"section"
	section.type = TYPE_DICTIONARY
	section.schema = DataTableSchema.create_from_data({ "hp": TYPE_INT, "name": TYPE_STRING })
	var schema := DataTableSchema.new()
	schema.extra_columns = DataTableSchema.EXTRA_COLUMN_POLICY_MATCH_TEMPLATE
	schema.extra_column_template = section
	var monsters := load(RES + "monsters.ini") as INI
	var result := monsters.validate(schema)
	expect_equal(result.get_issue_count(), 2, "two issues in monsters.ini")
	expect_equal(_paths(result), PackedStringArray(["orc/hp", "orc"]), "the paths orc/hp (type) and orc (missing name)")

	var text: String = FileAccess.get_file_as_string(RES + "monsters.ini")
	var parsed := INI.new()
	parsed.parse(text, true)
	var options := DataTableValidationOptions.new()
	options.keep_positions = true
	var with_lines := parsed.validate(schema, options)
	expect_equal(with_lines.get_issue_line(0), 6, "the type mismatch of orc/hp is on line 6")
	expect_equal(with_lines.get_issue_line(1), 5, "the missing name of orc is on the header line 5")
	var unknown := parsed.validate(DataTableSchema.new())
	expect(_has_issue(unknown, DataTableValidation.ISSUE_KIND_UNKNOWN_COLUMN, "goblin"), "without a template the sections are unknown fields")


func _test_xml() -> void:
	var xml := XML.new()
	xml.parse("<items><item id=\"1\"><name>Sword</name></item><item id=\"x\"/></items>")
	var item := DataTableSchema.create_from_data({ "id": TYPE_INT })
	var item_name := DataTableColumn.new()
	item_name.name = &"name"
	item.add_column(item_name)
	var items := DataTableColumn.new()
	items.name = &"item"
	items.type = TYPE_ARRAY
	items.element_schema = item
	var root := DataTableSchema.new()
	root.add_column(items)
	var result := xml.validate(root)
	expect_equal(result.get_issue_count(), 1, "one XML issue")
	expect_equal(result.get_issue_kind(0), DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "an attribute that is not an int")
	expect_equal(result.get_issue_path(0), "item/1/id", "repeated children are an Array: path item/1/id")


func _test_nested_and_yaml() -> void:
	var shape := { "name": TYPE_STRING, "pos": { "x": TYPE_INT }, "tags": [TYPE_STRING] }
	var schema := DataTableSchema.create_from_data(shape)
	expect_equal(schema.get_column("pos").schema.get_column("x").type, TYPE_INT, "a nested field type")
	expect(schema.validate({ "name": "a", "pos": { "x": 1 }, "tags": ["t"] }).is_valid(), "a valid nested Dictionary")
	var bad := schema.validate({ "name": "a", "pos": { "x": "no" }, "tags": ["t", 2] })
	expect(_has_issue(bad, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "x"), "the nested x is not an int")
	expect(_has_issue(bad, DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "tags"), "an array element is not a String")
	schema.remove_column(0)
	expect_equal(schema.find_column("name"), -1, "remove_column()")

	var full := DataTableSchema.create_from_data(shape)
	var yaml := YAML.new()
	yaml.parse("name: Hero\npos:\n  x: 1\ntags:\n  - a\n  - b\n")
	expect(yaml.validate(full).is_valid(), "a valid YAML document")
	yaml.parse("name: Hero\npos:\n  x: nope\ntags:\n  - a\n")
	expect(_has_issue(yaml.validate(full), DataTableValidation.ISSUE_KIND_TYPE_MISMATCH, "x"), "YAML: the nested x is not an int")
	yaml.parse("name: Hero\n")
	var missing := yaml.validate(full)
	expect(_has_issue(missing, DataTableValidation.ISSUE_KIND_MISSING_COLUMN, "pos"), "YAML: missing pos")
	expect(_has_issue(missing, DataTableValidation.ISSUE_KIND_MISSING_COLUMN, "tags"), "YAML: missing tags")
	var toml := TOML.new()
	toml.parse("name = \"Hero\"\ntags = [\"a\"]\n[pos]\nx = 1\n")
	expect(toml.validate(full).is_valid(), "a valid TOML document")


func _test_add_issue() -> void:
	var result := DataTableValidation.new()
	result.add_issue(DataTableValidation.ISSUE_KIND_NOT_IN_ENUM, "\"gem\" is no item.", &"drop", "3/drop", 3)
	result.add_issue(DataTableValidation.ISSUE_KIND_NOT_IN_ENUM, "\"ore\" is no item.", &"drop", "1/drop", 1, 2, 7)
	result.add_issue(DataTableValidation.ISSUE_KIND_NOT_IN_ENUM, "\"gem\" is no item.", &"drop", "3/drop", 3)
	expect(not result.is_valid(), "add_issue() makes the result invalid")
	expect_equal(result.get_issue_count(), 3, "add_issue() adds an issue")
	expect_equal(result.get_issue_message(1), "\"ore\" is no item.", "add_issue(): message")
	expect_equal(result.get_issue_column_name(1), &"drop", "add_issue(): field")
	expect_equal(result.get_issue_path(1), "1/drop", "add_issue(): path")
	expect_equal(result.get_issue_row(1), 1, "add_issue(): row")
	expect_equal(result.get_issue_column(1), 2, "add_issue(): column")
	expect_equal(result.get_issue_line(1), 7, "add_issue(): line")
	expect_equal(result.get_issue_column(0), DataTableValidation.POSITION_NONE, "add_issue() without a column")
	expect_equal(result.get_invalid_rows(), PackedInt32Array([1, 3]), "get_invalid_rows() lists each row once, sorted")


func _test_file_patterns() -> void:
	var schema := load(RES + "items_schema.tres") as DataTableSchema
	expect_equal(schema.file_patterns, PackedStringArray(["res://data-schemas/resources/items.csv"]), "file_patterns")
	var units := load(UNITS_SCHEMA) as DataTableSchema
	expect(UNITS.match(units.file_patterns[0]), "the pattern of units_schema.tres matches units.csv")
	expect(not "res://other/units.csv".match(units.file_patterns[0]), "the pattern does not match another path")
	expect_equal(typeof(ProjectSettings.get_setting("filesystem/data/schema_files")), TYPE_PACKED_STRING_ARRAY, "the project setting filesystem/data/schema_files")


func _test_issue_cap() -> void:
	var lines := PackedStringArray(["id,name,hp"])
	for i in 500:
		lines.append("%d,Item %d,500" % [i, i])
	var csv := CSV.new()
	csv.parse("\n".join(lines) + "\n", true)
	var options := DataTableValidationOptions.new()
	options.keep_positions = true
	options.max_issues = ISSUE_CAP
	var result := csv.validate(_item_schema(), options)
	expect_equal(result.get_issue_count(), ISSUE_CAP, "max_issues caps the issues of 500 rows at 200")
	expect_equal(result.get_issue_line(ISSUE_CAP - 1), ISSUE_CAP + 1, "the capped issues have their lines")


func _test_json_lines() -> void:
	var schema := _item_schema()
	var records := PackedStringArray()
	for i in JSON_RECORDS:
		records.append("{\"id\": %d, \"name\": \"Item %d\", \"hp\": %d}" % [i, i, 500 if i % 3 == 0 else 10])
	var text := "[\n" + ",\n".join(records) + "\n]\n"
	var data: Array = JSON.parse_string(text)
	var options := DataTableValidationOptions.new()
	options.max_issues = -1
	var start: int = Time.get_ticks_msec()
	var result := schema.validate(data, options)
	result.resolve_lines(text)
	var elapsed: int = Time.get_ticks_msec() - start
	expect_equal(result.get_issue_count(), JSON_RECORDS / 3, "1000 issues in 3000 JSON records")
	expect_equal(result.get_issue_line(999), result.get_issue_row(999) + 2, "resolve_lines(): line = row + 2")
	expect(elapsed < JSON_MS, "validate() and resolve_lines() of 3000 records under %d ms (%d ms)" % [JSON_MS, elapsed])


func _test_many_rows() -> void:
	var lines := PackedStringArray(["id,name,hp"])
	for i in MANY_ROWS:
		lines.append("%d,Item %d,%d" % [i, i, i % 100])
	var csv := CSV.new()
	csv.parse("\n".join(lines) + "\n")
	var start: int = Time.get_ticks_msec()
	var result := csv.validate(_item_schema())
	print("  INFO  %d rows validated in %d ms" % [MANY_ROWS, Time.get_ticks_msec() - start])
	expect(result.is_valid(), "100 000 valid rows validate")


## The sample resource is a DataTableSchema: it has an enum, a typed array of resources, a nested resource and a packed array.
func _test_create_from_resource() -> void:
	var sample := DataTableSchema.new()
	sample.add_column(DataTableColumn.new())
	var schema: DataTableSchema = DataTableSchema.create_from_resource(sample)
	expect(schema != null, "create_from_resource returns a schema")
	expect_equal(schema.extra_columns, DataTableSchema.EXTRA_COLUMN_POLICY_ALLOW, "create_from_resource allows extra fields")
	var names := PackedStringArray()
	for field: DataTableColumn in schema.columns:
		names.append(field.name)
	expect(names.has("columns") and names.has("extra_columns") and names.has("file_patterns"), "one field per stored property")
	expect_equal(schema.get_column("extra_columns").type, TYPE_STRING, "an enum is a String field (names)")
	expect_equal(schema.get_column("extra_columns").hint, PROPERTY_HINT_ENUM, "the enum hint is kept")
	expect_equal(schema.get_column("columns").type, TYPE_ARRAY, "an array is an Array field")
	expect(schema.get_column("columns").element_schema != null, "an array of resources has an element schema")
	expect(schema.get_column("columns").element_schema.get_column("name") != null, "the element schema describes DataTableColumn")
	expect_equal(schema.get_column("extra_column_template").type, TYPE_NIL, "an unset resource stays untyped")
	expect(schema.get_column("resource_name") == null, "Resource base properties are left out")
	expect_equal(schema.get_column("file_patterns").type, TYPE_PACKED_STRING_ARRAY, "a packed array keeps its type")
	expect(not schema.get_column("columns").required, "generated fields are optional")
	var options := SerializerOptions.new()
	options.enums_as_names = false
	expect_equal(DataTableSchema.create_from_resource(sample, options).get_column("extra_columns").type, TYPE_INT, "an enum stays a number without enums_as_names")
	var data := { "type": "DataTableSchema", "extra_columns": "Allow" }
	expect(schema.validate(data).is_valid(), "data as the text formats write it validates")
	data["extra_columns"] = "Maybe"
	expect(not schema.validate(data).is_valid(), "an unknown enum name is an issue")
