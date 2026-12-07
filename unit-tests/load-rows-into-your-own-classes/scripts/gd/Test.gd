extends FeatureTest
## Full API test of typed rows: DataTable.load_array() into your own classes (typed cells, enums by name, setters, _set(), missing and extra columns) and DataTableArrayIndex. Same tests as scripts/cs/Test.cs.

const FORMATS: Array[String] = ["csv", "tsv", "json", "ini", "xml", "yaml", "toml", "gdtable", "sqlite"]


func _run_tests() -> void:
	_test_formats()
	_test_enum_names()
	_test_setter()
	_test_set_override()
	_test_columns()
	_test_keys()
	_test_each_into()
	_test_column_hooks()
	_test_empty()
	_test_hot_reload()
	_test_errors()
	var native: FeatureTest = preload("res://scripts/gd/TestNative.gd").new()
	await native._run_tests()
	_passed += native._passed
	_failed += native._failed
	native.free()


func _make_items() -> Array[ShopItem]:
	var items: Array[ShopItem] = []
	for number in [1, 2, 3]:
		var item := ShopItem.new()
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


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _test_formats() -> void:
	var items := _make_items()
	for format in FORMATS:
		var path := "user://user_class_rows." + format
		expect_equal(DataTable.save_array(items, path), OK, "%s: save_array" % format)
		var loaded: Array[ShopItem] = []
		expect_equal(DataTable.load_array(path, loaded), OK, "%s: load_array" % format)
		expect_equal(loaded.size(), 3, "%s: row count" % format)
		for i in 3:
			expect_equal(loaded[i].id, items[i].id, "%s: id of row %d" % [format, i])
			expect_equal(loaded[i].item_name, items[i].item_name, "%s: item_name of row %d" % [format, i])
			expect_equal(loaded[i].description, items[i].description, "%s: description of row %d" % [format, i])
			expect_equal(loaded[i].item_level, items[i].item_level, "%s: item_level of row %d" % [format, i])
			expect_equal(loaded[i].buy_price, items[i].buy_price, "%s: buy_price of row %d" % [format, i])
			expect_equal(loaded[i].sell_price, items[i].sell_price, "%s: sell_price of row %d" % [format, i])
			expect_equal(loaded[i].required_level, items[i].required_level, "%s: required_level of row %d" % [format, i])
			expect_equal(loaded[i].item_type, items[i].item_type, "%s: item_type of row %d" % [format, i])
			expect_equal(loaded[i].rarity, items[i].rarity, "%s: rarity of row %d" % [format, i])
			expect_equal(loaded[i].max_stack_size, items[i].max_stack_size, "%s: max_stack_size of row %d" % [format, i])
			expect_equal(loaded[i].tradable, items[i].tradable, "%s: tradable of row %d" % [format, i])
			expect_equal(loaded[i].weight, items[i].weight, "%s: weight of row %d" % [format, i])
		DirAccess.remove_absolute(path)


func _test_enum_names() -> void:
	var path := "user://user_class_rows_enums.csv"
	_write_text(path, "id,item_type,rarity\n1,ARMOR,rare\n2,potion,Epic\n3,2,3\n")
	var loaded: Array[ShopItem] = []
	expect_equal(DataTable.load_array(path, loaded), OK, "enums: load_array")
	expect_equal(loaded[0].item_type, ShopItem.ItemType.ARMOR, "enum by name in capitals")
	expect_equal(loaded[0].rarity, ShopItem.Rarity.RARE, "enum by name in lower case")
	expect_equal(loaded[1].item_type, ShopItem.ItemType.POTION, "enum by name in lower case")
	expect_equal(loaded[1].rarity, ShopItem.Rarity.EPIC, "enum by name in capitalized case")
	expect_equal(loaded[2].item_type, ShopItem.ItemType.POTION, "enum by number")
	expect_equal(loaded[2].rarity, ShopItem.Rarity.EPIC, "enum by number, second enum")
	DirAccess.remove_absolute(path)


func _test_setter() -> void:
	var path := "user://user_class_rows_checked.csv"
	_write_text(path, "level\n5\n500\n")
	var loaded: Array[ShopItemChecked] = []
	var validation := DataTableValidation.new()
	expect_equal(DataTable.load_array(path, loaded, null, validation), OK, "setter: load_array")
	expect_equal(loaded[0].level, 5, "setter keeps a value in range")
	expect_equal(loaded[1].level, 99, "setter limits the value")
	expect_equal(validation.get_issue_count(), 0, "setter: an adjusted value is no issue")
	DirAccess.remove_absolute(path)


func _test_set_override() -> void:
	var path := "user://user_class_rows_dynamic.csv"
	_write_text(path, "stat_hp\n7\n9\n")
	var loaded: Array[ShopItemDynamic] = []
	expect_equal(DataTable.load_array(path, loaded), OK, "_set: load_array")
	expect_equal(loaded.size(), 2, "_set: row count")
	expect_equal(loaded[0].stats.get("hp"), 7, "_set() received the first cell")
	expect_equal(loaded[1].stats.get("hp"), 9, "_set() received the second cell")
	DirAccess.remove_absolute(path)


func _test_columns() -> void:
	var path := "user://user_class_rows_columns.csv"
	_write_text(path, "id,item_name,color\n7,Axe,red\n")
	var loaded: Array[ShopItem] = []
	var validation := DataTableValidation.new()
	expect_equal(DataTable.load_array(path, loaded, null, validation), OK, "columns: load_array")
	expect_equal(loaded[0].id, 7, "columns: id")
	expect_equal(loaded[0].weight, 0.5, "missing column keeps the default")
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


func _test_keys() -> void:
	var items := _make_items()
	var index := DataTableArrayIndex.create(items, &"id")
	expect_equal(index.get_key_column(), &"id", "key column")
	expect_equal(index.get_by_key(2).item_name, "Plate", "get_by_key with an int")
	expect_equal(index.get_by_key("3").item_name, "Elixir", "get_by_key with text")
	expect_equal(index.get_by_key(9), null, "get_by_key of a missing key")
	expect_equal(index.has_key(9), false, "has_key of a missing key")
	var bow := ShopItem.new()
	bow.id = 9
	items.append(bow)
	expect_equal(index.has_key(9), true, "has_key after the array grew")
	items[0].id = 40
	expect_equal(index.get_by_key(1), null, "get_by_key of the old key after the key changed")
	index.rebuild()
	expect_equal(index.get_by_key(40).item_name, "Sword", "get_by_key of the new key after rebuild")


func _test_errors() -> void:
	var loaded: Array[ShopItem] = _make_items()
	# Expected error: the file does not exist, the target stays as it is.
	expect(DataTable.load_array("user://user_class_rows_missing.csv", loaded) != OK, "missing file is an error")
	expect_equal(loaded.size(), 3, "target stays after an error")


func _test_each_into() -> void:
	var items := _make_items()
	var schema := DataTable.create_from_array(items).schema
	for format in FORMATS:
		var path := "user://user_class_rows_each." + format
		expect_equal(DataTable.save_array(items, path), OK, "%s: each: save_array" % format)
		var reader := DataTableReader.new()
		expect_equal(reader.open(path, null, schema), OK, "%s: each: open" % format)
		var flyweight := ShopItem.new()
		var names: Array[String] = []
		var levels: Array[int] = []
		var same_object := [true]
		reader.read_each_into(flyweight, func(item: ShopItem) -> bool:
			same_object[0] = same_object[0] and item == flyweight
			names.append(item.item_name)
			levels.append(item.item_level)
			return false)
		expect_equal(names, ["Sword", "Plate", "Elixir"] as Array[String], "%s: each: names" % format)
		expect_equal(levels, [2, 4, 6] as Array[int], "%s: each: levels" % format)
		expect(same_object[0], "%s: each: one object for every row" % format)
		expect(reader.is_eof(), "%s: each: at the end" % format)
		expect_equal(flyweight.item_name, "Elixir", "%s: each: the object holds the last row" % format)
		# Stop after one row: the callback returns true.
		reader.open(path, null, schema)
		var count := reader.read_each_into(flyweight, func(_item: ShopItem) -> bool: return true)
		expect_equal(count, 1, "%s: each: the callback stops" % format)
		DirAccess.remove_absolute(path)


func _test_column_hooks() -> void:
	var items := _make_items()
	var path := "user://user_class_rows_columns.gdtable"
	expect_equal(DataTable.save_array(items, path), OK, "hooks: save_array")
	var reader := DataTableReader.new()
	expect_equal(reader.open(path), OK, "hooks: open")
	var names: Array = []
	for column in reader.get_columns():
		names.append(column.name)
	var page: Array = reader.read_columns(2)
	expect_equal(page.size(), names.size(), "hooks: one array per column")
	var id_column := names.find(&"id")
	var name_column := names.find(&"item_name")
	expect_equal(page[id_column], PackedInt64Array([1, 2]), "hooks: int column is a PackedInt64Array")
	expect_equal(page[name_column], PackedStringArray(["Sword", "Plate"]), "hooks: String column is a PackedStringArray")
	expect_equal(reader.get_absent_cells(id_column).size(), 0, "hooks: no absent cells")
	var rest: Array = reader.read_columns(2)
	expect_equal(rest[id_column], PackedInt64Array([3]), "hooks: the next page")
	expect(reader.is_eof(), "hooks: at the end")
	# Typed save: columns without a Dictionary per row, one cell absent.
	var table := DataTable.new()
	table.add_column("number", TYPE_INT)
	table.add_column("label", TYPE_STRING)
	expect_equal(table.set_column_values(0, PackedInt64Array([10, 20, 30])), OK, "hooks: set_column_values creates the rows")
	expect_equal(table.set_column_values(1, PackedStringArray(["a", "", "c"]), PackedInt64Array([2])), OK, "hooks: set_column_values with an absent cell")
	expect_equal(table.get_row_count(), 3, "hooks: row count")
	expect_equal(table.get_cell(2, 0), 30, "hooks: cell")
	expect_equal(table.has_cell(1, 1), false, "hooks: the cell is absent")
	expect_equal(table.get_absent_cells(1), PackedInt64Array([2]), "hooks: get_absent_cells")
	expect_equal(table.get_absent_cells(0).size(), 0, "hooks: a column without absent cells")
	# Expected error: a PackedFloat64Array does not fit an int column.
	expect(table.set_column_values(0, PackedFloat64Array([1.0, 2.0, 3.0])) != OK, "hooks: a wrong array type is an error")
	DirAccess.remove_absolute(path)


func _test_empty() -> void:
	var path := "user://user_class_rows_empty.csv"
	_write_text(path, "")
	var loaded: Array[ShopItem] = _make_items()
	expect_equal(DataTable.load_array(path, loaded), OK, "an empty file: load_array")
	expect_equal(loaded.size(), 0, "an empty file gives no rows")
	_write_text(path, "id,item_name
")
	loaded = _make_items()
	expect_equal(DataTable.load_array(path, loaded), OK, "a file with only a header: load_array")
	expect_equal(loaded.size(), 0, "a file with only a header gives no rows")
	DirAccess.remove_absolute(path)


func _test_hot_reload() -> void:
	var path := "user://user_class_rows_reload.csv"
	_write_text(path, "id
1
")
	var script := GDScript.new()
	script.source_code = "extends Resource
@export var id: int
"
	expect_equal(script.reload(), OK, "reload: the first version compiles")
	var first := Array([], TYPE_OBJECT, &"Resource", script)
	expect_equal(DataTable.load_array(path, first), OK, "reload: load_array with the first version")
	expect_equal(first[0].id, 1, "reload: id with the first version")
	expect_equal(first[0].get("bonus"), null, "reload: the new property is not there yet")
	_write_text(path, "id,bonus
1,5
")
	# A script cannot reload while instances exist: free the first rows.
	first.clear()
	script.source_code = "extends Resource
@export var id: int
@export var bonus: int
"
	expect_equal(script.reload(), OK, "reload: the second version compiles")
	var second := Array([], TYPE_OBJECT, &"Resource", script)
	expect_equal(DataTable.load_array(path, second), OK, "reload: load_array with the second version")
	expect_equal(second[0].id, 1, "reload: id with the second version")
	expect_equal(second[0].get("bonus"), 5, "reload: the new property gets its cell")
	DirAccess.remove_absolute(path)
