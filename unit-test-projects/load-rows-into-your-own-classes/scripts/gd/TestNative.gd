extends FeatureTest
## Tests of rows loaded into a native C++ class: ShopItemNative from the GDExtension in native/ (build steps: native/README.md).
## Base of scripts/gd/Test.gd, which calls _run_native_tests(); every name has a native prefix so that Test.gd overrides nothing.
## The array is typed at runtime, so that no other check parses a missing class when the extension is not built.

const NATIVE_FORMATS: Array[String] = ["csv", "tsv", "json", "ini", "xml", "yaml", "toml", "gdtable", "sqlite"]
const NATIVE_CLASS := &"ShopItemNative"


func _run_native_tests() -> void:
	if not expect(ClassDB.class_exists(NATIVE_CLASS), "ShopItemNative is registered (run native/build.ps1 first)"):
		return
	_native_test_formats()
	_native_test_each_into()
	_native_test_enum_names()
	_native_test_setter()
	_native_test_columns()
	_native_test_empty()
	_native_test_errors()
	_native_test_load_rows()
	_native_test_keys()


func _native_new_array() -> Array:
	return Array([], TYPE_OBJECT, NATIVE_CLASS, null)


func _native_make_items() -> Array:
	var items := _native_new_array()
	for number in [1, 2, 3]:
		var item: Object = ClassDB.instantiate(NATIVE_CLASS)
		item.id = number
		item.item_name = ["Sword", "Plate", "Elixir"][number - 1]
		item.description = "A, \"quoted\" item"
		item.item_level = number * 2
		item.buy_price = 100 + number
		item.sell_price = 50 + number
		item.required_level = number
		item.item_type = number - 1
		item.rarity = number
		item.max_stack_size = 99
		item.tradable = number % 2 == 1
		item.weight = 1.25 * number
		items.append(item)
	return items


func _native_write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _native_test_formats() -> void:
	var items := _native_make_items()
	for format in NATIVE_FORMATS:
		var path := "user://native_rows." + format
		expect_equal(DataTable.save_array(items, path), OK, "%s: save_array" % format)
		var loaded := _native_new_array()
		expect_equal(DataTable.load_array(path, loaded), OK, "%s: load_array" % format)
		expect_equal(loaded.size(), 3, "%s: row count" % format)
		for i in loaded.size():
			for property in ["id", "item_name", "description", "item_level", "buy_price", "sell_price", "required_level", "item_type", "rarity", "max_stack_size", "tradable", "weight"]:
				expect_equal(loaded[i].get(property), items[i].get(property), "%s: %s of row %d" % [format, property, i])
		DirAccess.remove_absolute(path)


func _native_test_each_into() -> void:
	var items := _native_make_items()
	var schema := DataTable.create_from_array(items).schema
	for format in NATIVE_FORMATS:
		var path := "user://native_rows_each." + format
		expect_equal(DataTable.save_array(items, path), OK, "%s: each: save_array" % format)
		var reader := DataTableReader.new()
		expect_equal(reader.open(path, null, schema), OK, "%s: each: open" % format)
		var flyweight: Object = ClassDB.instantiate(NATIVE_CLASS)
		var names: Array[String] = []
		var same_object := [true]
		reader.read_each_into(flyweight, func(item: Object) -> bool:
			same_object[0] = same_object[0] and item == flyweight
			names.append(item.item_name)
			return false)
		expect_equal(names, ["Sword", "Plate", "Elixir"] as Array[String], "%s: each: names" % format)
		expect(same_object[0], "%s: each: one object for every row" % format)
		expect(reader.is_eof(), "%s: each: at the end" % format)
		DirAccess.remove_absolute(path)


func _native_test_enum_names() -> void:
	var path := "user://native_rows_enums.csv"
	_native_write_text(path, "id,item_type,rarity\n1,ARMOR,rare\n2,potion,Epic\n3,2,3\n")
	var loaded := _native_new_array()
	expect_equal(DataTable.load_array(path, loaded), OK, "enums: load_array")
	expect_equal(loaded[0].item_type, ClassDB.class_get_integer_constant(NATIVE_CLASS, "ARMOR"), "enum by name in capitals")
	expect_equal(loaded[0].rarity, ClassDB.class_get_integer_constant(NATIVE_CLASS, "RARE"), "enum by name in lower case")
	expect_equal(loaded[1].item_type, ClassDB.class_get_integer_constant(NATIVE_CLASS, "POTION"), "enum by name in lower case, second row")
	expect_equal(loaded[1].rarity, ClassDB.class_get_integer_constant(NATIVE_CLASS, "EPIC"), "enum by name in capitalized case")
	expect_equal(loaded[2].item_type, 2, "enum by number")
	DirAccess.remove_absolute(path)


func _native_test_setter() -> void:
	var path := "user://native_rows_setter.csv"
	_native_write_text(path, "item_level\n5\n500\n")
	var loaded := _native_new_array()
	expect_equal(DataTable.load_array(path, loaded), OK, "setter: load_array")
	expect_equal(loaded[0].item_level, 5, "the C++ setter keeps a value in range")
	expect_equal(loaded[1].item_level, 99, "the C++ setter limits the value")
	DirAccess.remove_absolute(path)


func _native_test_columns() -> void:
	var path := "user://native_rows_columns.csv"
	_native_write_text(path, "id,item_name,color\n7,Axe,red\n")
	var loaded := _native_new_array()
	var validation := DataTableValidation.new()
	expect_equal(DataTable.load_array(path, loaded, null, validation), OK, "columns: load_array")
	expect_equal(loaded[0].id, 7, "columns: id")
	expect_equal(loaded[0].weight, 0.5, "a missing column keeps the C++ default")
	var unknown := 0
	var missing := 0
	for i in validation.get_issue_count():
		if validation.get_issue_kind(i) == DataTableValidation.ISSUE_KIND_UNKNOWN_COLUMN:
			unknown += 1
		if validation.get_issue_kind(i) == DataTableValidation.ISSUE_KIND_MISSING_COLUMN:
			missing += 1
	expect_equal(unknown, 1, "one extra column in the validation")
	expect_equal(missing, 10, "ten missing columns in the validation")
	DirAccess.remove_absolute(path)


func _native_test_empty() -> void:
	var path := "user://native_rows_empty.csv"
	_native_write_text(path, "")
	var loaded := _native_make_items()
	expect_equal(DataTable.load_array(path, loaded), OK, "an empty file: load_array")
	expect_equal(loaded.size(), 0, "an empty file gives no rows")
	_native_write_text(path, "id,item_name\n")
	loaded = _native_make_items()
	expect_equal(DataTable.load_array(path, loaded), OK, "a file with only a header: load_array")
	expect_equal(loaded.size(), 0, "a file with only a header gives no rows")
	DirAccess.remove_absolute(path)


func _native_test_keys() -> void:
	var items := _native_make_items()
	var index := DataTableArrayIndex.create(items, &"id")
	expect_equal(index.get_by_key(2).item_name, "Plate", "get_by_key with an int")
	expect_equal(index.get_by_key("3").item_name, "Elixir", "get_by_key with text")
	expect_equal(index.get_by_key(9), null, "get_by_key of a missing key")


func _native_test_errors() -> void:
	var path := "user://native_rows_errors.csv"
	# Expected errors: each load_array() below prints an ERROR and leaves the target as it is.
	var loaded := _native_make_items()
	expect(DataTable.load_array("user://native_rows_missing.csv", loaded) != OK, "missing file is an error")
	expect_equal(loaded.size(), 3, "target stays after a missing file")
	_native_write_text(path, "id,item_name
abc,Sword
")
	loaded = _native_new_array()
	expect(DataTable.load_array(path, loaded) != OK or loaded[0].id == 0, "a text in an int column is an error or 0")
	var unknown := Array([], TYPE_OBJECT, &"NoSuchClass", null)
	expect(DataTable.load_array(path, unknown) != OK, "an unknown class is an error")
	DirAccess.remove_absolute(path)


# The C++ helper ShopItemNative.load_rows() calls DataTable::load_array() through godot-cpp.
func _native_test_load_rows() -> void:
	var path := "user://native_rows_helper.csv"
	_native_write_text(path, "id,item_name
5,Bow
")
	var rows: Array = ClassDB.class_call_static(NATIVE_CLASS, &"load_rows", path)
	expect_equal(rows.size(), 1, "load_rows from C++: row count")
	expect_equal(rows[0].item_name, "Bow", "load_rows from C++: item_name")
	DirAccess.remove_absolute(path)
