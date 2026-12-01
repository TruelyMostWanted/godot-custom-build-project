extends FeatureTest
## Full API test of typed rows: DataTable.load_array() into your own classes (typed cells, enums by name, setters, _set(), missing and extra columns) and DataTableArrayIndex. Same tests as scripts/cs/Test.cs.

const FORMATS: Array[String] = ["json", "csv", "ini", "xml", "yaml", "toml", "gdtable"]


func _run_tests() -> void:
	_test_formats()
	_test_enum_names()
	_test_setter()
	_test_set_override()
	_test_columns()
	_test_keys()
	_test_errors()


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
