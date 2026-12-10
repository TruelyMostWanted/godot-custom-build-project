extends FeatureTest
## Full API test of Data Layout: DataLayout, DataLayoutColumn and Command.parameters. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_create_from_class()
	_test_create_from_array()
	_test_create_from_record()
	_test_find_and_get_column()
	_test_convert_values()
	_test_column()
	_test_resource_path_kind()
	_test_command_parameters()


func _test_create_from_class() -> void:
	var layout := DataLayout.create_from_class(DlItem)
	expect_equal(layout.columns.size(), 3, "create_from_class has one column per stored variable")
	expect_equal(layout.columns[0].name, &"id", "the first column is id")
	expect_equal(layout.columns[0].value_type, TYPE_INT, "id is an int")
	var options := DataMapperOptions.new()
	options.selection = PropertySelection.new()
	options.selection.properties = PackedStringArray(["id"])
	expect_equal(DataLayout.create_from_class(DlItem, options).columns.size(), 1, "the selection picks the columns")


func _test_create_from_array() -> void:
	var typed: Array[DlItem] = []
	expect_equal(DataLayout.create_from_array(typed).columns.size(), 3, "create_from_array of a typed array")
	expect_equal(DataLayout.create_from_array([]).columns.size(), 0, "an empty untyped array gives an empty layout")
	expect_equal(DataLayout.create_from_array([{"a": 1}]).columns.size(), 1, "the first element of an untyped array")


func _test_create_from_record() -> void:
	var layout := DataLayout.create_from_record({"a": "12", "b": "1.5", "c": "true", "d": "007", "e": "text"})
	expect_equal(layout.get_column("a").value_type, TYPE_INT, "12 is an int")
	expect_equal(layout.get_column("b").value_type, TYPE_FLOAT, "1.5 is a float")
	expect_equal(layout.get_column("c").value_type, TYPE_BOOL, "true is a bool")
	expect_equal(layout.get_column("d").value_type, TYPE_STRING, "a leading zero stays a String")
	expect_equal(layout.get_column("e").value_type, TYPE_STRING, "text is a String")


func _test_find_and_get_column() -> void:
	var layout := DataLayout.create_from_class(DlItem)
	expect_equal(layout.find_column("label"), 1, "find_column by name")
	expect_equal(layout.find_column("Label"), 1, "find_column in another name case")
	expect_equal(layout.find_column("missing"), -1, "find_column returns -1")
	expect(layout.get_column("missing") == null, "get_column returns null")
	expect_equal(layout.get_column("id").name, &"id", "get_column returns the column")


func _test_convert_values() -> void:
	var layout := DataLayout.create_from_class(DlItem)
	var result := layout.convert_values({"id": "5", "label": "axe"})
	expect(result.is_ok(), "convert_values is ok")
	expect_equal(result.get_value().id, 5, "the text is typed to int")
	var rows := layout.convert_values([{"id": "1"}, {"id": "x"}])
	expect(rows.is_ok(), "a cell that does not convert is not an error")
	expect_equal(rows.get_warnings().size(), 1, "a bad cell adds a warning")
	expect_equal(rows.get_value()[1].id, "x", "a bad cell keeps its text")
	expect(not layout.convert_values(5).is_ok(), "convert_values fails on a non record")


func _test_column() -> void:
	var column := DataLayoutColumn.new()
	column.name = &"rarity"
	column.value_type = TYPE_INT
	column.kind = DataLayoutColumn.KIND_ENUM
	column.enum_names = PackedStringArray(["COMMON", "RARE"])
	column.object_class = &"Texture2D"
	expect_equal(column.kind, DataLayoutColumn.KIND_ENUM, "kind getter")
	expect_equal(column.enum_names.size(), 2, "enum_names getter")
	expect_equal(column.object_class, &"Texture2D", "object_class getter")
	var info := column.get_property_info()
	expect_equal(info.name, "rarity", "property info name")
	expect_equal(info.type, TYPE_INT, "property info type")
	expect_equal(info.hint, PROPERTY_HINT_ENUM, "property info hint")
	expect_equal(DataLayoutColumn.KIND_NONE, 0, "KIND_NONE")
	expect_equal(DataLayoutColumn.KIND_FLAGS, 2, "KIND_FLAGS")
	expect_equal(DataLayoutColumn.KIND_RESOURCE_PATH, 3, "KIND_RESOURCE_PATH")
	expect_equal(DataLayoutColumn.KIND_NODE_PATH, 4, "KIND_NODE_PATH")


func _test_resource_path_kind() -> void:
	var layout := DataLayout.create_from_class(DlPaths)
	expect_equal(layout.columns.size(), 4, "create_from_class reads the four variables of DlPaths")
	var icon := layout.get_column("icon")
	expect_equal(icon.kind, DataLayoutColumn.KIND_RESOURCE_PATH, "an engine resource class is stored as its path")
	expect_equal(icon.value_type, TYPE_OBJECT, "the value type of a resource column is TYPE_OBJECT")
	expect_equal(icon.object_class, &"Texture2D", "the class of the resource column")
	expect_equal(layout.get_column("icon_file").kind, DataLayoutColumn.KIND_RESOURCE_PATH, "a String with a file hint is a resource path")
	expect_equal(layout.get_column("plain").kind, DataLayoutColumn.KIND_NONE, "a plain Resource has no path kind")
	expect_equal(layout.get_column("inner").kind, DataLayoutColumn.KIND_NONE, "a script class is a record inside the record")
	var info := icon.get_property_info()
	expect_equal(info.hint, PROPERTY_HINT_RESOURCE_TYPE, "the property info of a resource path has the resource hint")
	expect_equal(info.hint_string, "Texture2D", "the hint string is the class")
	expect_equal(layout.get_column("icon_file").get_property_info().hint, PROPERTY_HINT_FILE, "a String path has the file hint")
	var column := DataLayoutColumn.new()
	column.name = &"any"
	column.value_type = TYPE_OBJECT
	column.kind = DataLayoutColumn.KIND_RESOURCE_PATH
	expect_equal(column.get_property_info().hint_string, "Resource", "no class means Resource")


func _test_command_parameters() -> void:
	var amount := DataLayoutColumn.new()
	amount.name = &"ItemAmount"
	amount.value_type = TYPE_INT
	var layout := DataLayout.new()
	layout.columns = [amount]
	var command := Command.new()
	command.domain = "item"
	command.name = "add"
	command.parameters = layout
	expect_equal(command.get_usage(), "/item add <ItemAmount: int>", "a parameter without a default is required")
	command.default_values = [1]
	expect_equal(command.default_values, [1], "default_values getter")
	expect_equal(command.get_usage(), "/item add [ItemAmount: int = 1]", "a parameter with a default is optional")
	expect_equal(command.parameters, layout, "parameters getter")
