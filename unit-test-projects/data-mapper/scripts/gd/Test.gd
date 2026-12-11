extends FeatureTest
## Full API test of Data Mapper: DataMapper, DataMapperOptions, DataResult, PropertySelection. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_to_values()
	_test_from_values()
	_test_from_values_into()
	_test_try_calls()
	_test_options()
	_test_selection()
	_test_converters()
	_test_tables()
	_test_parts()
	_test_list_text()
	_test_data_result()


func _make_item(id: int) -> DmItem:
	var item := DmItem.new()
	item.id = id
	item.rarity = DmItem.Rarity.RARE
	return item


func _test_to_values() -> void:
	var values: Variant = DataMapper.to_values(_make_item(3))
	expect_equal(values.id, 3, "to_values writes id")
	expect_equal(values.label, "torch", "to_values writes default values too")
	expect_equal(values.rarity, "rare", "to_values writes the enum name (lower case, model #828)")
	expect_equal(values.tint, "#ff8000ff", "to_values writes the color as hex")
	expect(not values.has("resource_name"), "to_values does not map resource_name")
	var typed: Array[DmItem] = [_make_item(1), _make_item(2)]
	var list: Variant = DataMapper.to_values(typed)
	expect_equal(list.size(), 2, "to_values maps a typed array")


func _test_from_values() -> void:
	var item: DmItem = DataMapper.from_values({"id": 7, "rarity": "RARE"}, DmItem)
	expect_equal(item.id, 7, "from_values sets id")
	expect_equal(item.rarity, DmItem.Rarity.RARE, "from_values reads the enum name")
	var number: Variant = DataMapper.from_values("120", TYPE_INT)
	expect_equal(number, 120, "from_values reads text as int")
	expect_equal(DataMapper.from_values({"a": 1}, null), {"a": 1}, "from_values with null type returns the values")


func _test_from_values_into() -> void:
	var entries: Array[DmItem] = []
	var err := DataMapper.from_values_into([{"id": 1}, {"id": 2}], entries)
	expect_equal(err, OK, "from_values_into returns OK")
	expect_equal(entries.size(), 2, "from_values_into fills the typed array")
	expect_equal(entries[1].id, 2, "from_values_into maps the records")
	var result := DataMapper.try_from_values_into([{"id": 5}], entries)
	expect(result.is_ok(), "try_from_values_into is ok")
	expect_equal(entries.size(), 1, "from_values_into clears the target first")


func _test_try_calls() -> void:
	var ok := DataMapper.try_to_values(_make_item(1))
	expect(ok.is_ok(), "try_to_values is ok")
	expect_equal(ok.get_value().id, 1, "try_to_values carries the value")
	var failed := DataMapper.try_from_values({"id": "abc"}, DmItem)
	expect(not failed.is_ok(), "try_from_values fails on a bad value")
	expect_equal(failed.get_error_variable(), "id", "the error names the variable")
	expect(failed.get_value() == null, "the value is null after an error")
	var bad_type := DataMapper.try_from_values({}, 12345.0)
	expect(not bad_type.is_ok(), "try_from_values rejects an invalid type")


func _test_options() -> void:
	var options := DataMapperOptions.new()
	options.enum_form = DataMapperOptions.ENUM_FORM_NUMBER
	options.color_form = DataMapperOptions.COLOR_FORM_PARTS
	options.name_case = DataMapperOptions.NAME_CASE_PASCAL
	var values: Variant = DataMapper.to_values(_make_item(1), options)
	expect_equal(values.Rarity, 1, "ENUM_FORM_NUMBER writes the number")
	expect_equal(values.Tint.r, 1.0, "COLOR_FORM_PARTS writes r")
	var back: DmItem = DataMapper.from_values(values, DmItem, options)
	expect_equal(back.rarity, DmItem.Rarity.RARE, "reading accepts the options form")
	var plain: DmItem = DataMapper.from_values({"rarity": 1, "tint": "#ff8000"}, DmItem)
	expect_equal(plain.rarity, DmItem.Rarity.RARE, "reading accepts every enum form")
	options.name_case = DataMapperOptions.NAME_CASE_CAMEL
	expect(DataMapper.to_values(_make_item(1), options).has("id"), "NAME_CASE_CAMEL keeps id")
	options.name_case = DataMapperOptions.NAME_CASE_AS_DECLARED
	expect(DataMapper.to_values(_make_item(1), options).has("label"), "NAME_CASE_AS_DECLARED keeps label")
	options.name_case = DataMapperOptions.NAME_CASE_SNAKE
	expect_equal(options.name_case, DataMapperOptions.NAME_CASE_SNAKE, "name_case getter")
	expect(DataMapperOptions.create_from_project_settings() != null, "create_from_project_settings returns options")


func _test_selection() -> void:
	var selection := PropertySelection.new()
	expect(selection.is_empty(), "a new selection is empty")
	selection.properties = PackedStringArray(["id"])
	expect(not selection.is_empty(), "a selection with a property is not empty")
	expect_equal(selection.properties, PackedStringArray(["id"]), "properties getter")
	selection.classes = PackedStringArray(["DmItem"])
	expect_equal(selection.classes, PackedStringArray(["DmItem"]), "classes getter")
	var options := DataMapperOptions.new()
	options.selection = selection
	var values: Variant = DataMapper.to_values(_make_item(4), options)
	expect_equal(values.keys(), ["id"], "only the selected variable is taken")
	expect_equal(options.selection, selection, "selection getter")


func _convert_to(item: DmItem) -> Variant:
	return "item:%d" % item.id


func _convert_from(values: Variant) -> DmItem:
	return _make_item(int(String(values).get_slice(":", 1)))


func _test_converters() -> void:
	expect(not DataMapper.has_converter(DmItem), "no converter at first")
	DataMapper.register_converter(DmItem, _convert_to, _convert_from)
	expect(DataMapper.has_converter(DmItem), "has_converter after register")
	expect(DataMapper.has_converter(_make_item(1)), "has_converter accepts an object")
	expect_equal(DataMapper.to_values(_make_item(9)), "item:9", "the converter writes")
	var item: DmItem = DataMapper.from_values("item:9", DmItem)
	expect_equal(item.id, 9, "the converter reads")
	expect(DataMapper.unregister_converter(DmItem), "unregister_converter returns true")
	expect(not DataMapper.unregister_converter(DmItem), "unregister_converter returns false the second time")


func _test_tables() -> void:
	var records := [{"id": 1, "tags": [{"name": "a"}, {"name": "b"}]}]
	var tables: Dictionary = DataMapper.values_to_tables(records, "items")
	expect(tables.has("items"), "values_to_tables has the main table")
	expect(tables.has("items.tags"), "values_to_tables has the inner table")
	expect_equal(tables["items.tags"].size(), 2, "inner table has 2 rows")
	var back: Variant = DataMapper.tables_to_values(tables, "items")
	expect_equal(back, records, "tables_to_values restores the records")


func _test_parts() -> void:
	var size: Dictionary = DataMapper.to_values(Vector2i(3, 4))
	expect_equal(size.size(), 2, "a Vector2i is a record of 2 parts")
	expect_equal(size["x"], 3, "the part x")
	expect_equal(size["y"], 4, "the part y")
	var rect: Dictionary = DataMapper.to_values(Rect2(1, 2, 3, 4))
	expect(rect["position"].has("x"), "a Rect2 has a position record")
	expect_equal(rect["size"]["y"], 4.0, "the size record has y")
	expect_equal(DataMapper.from_values(rect, TYPE_RECT2), Rect2(1, 2, 3, 4), "a Rect2 reads back from its record")
	var transform := Transform3D(Basis(Vector3(1, 2, 3), Vector3(4, 5, 6), Vector3(7, 8, 9)), Vector3(10, 11, 12))
	var back: Transform3D = DataMapper.from_values(DataMapper.to_values(transform), TYPE_TRANSFORM3D)
	expect(back.is_equal_approx(transform), "a Transform3D reads back from its record")
	expect_equal(DataMapper.from_values([5, 6], TYPE_VECTOR2I), Vector2i(5, 6), "a Vector2i reads back from a list")


func _test_list_text() -> void:
	var item: DmItem = DataMapper.from_values({"tags": "x,\"y,z\""}, DmItem)
	expect_equal(item.tags, PackedStringArray(["x", "y,z"]), "a text with a quoted comma is split into a list")
	var empty: DmItem = DataMapper.from_values({"tags": ""}, DmItem)
	expect_equal(empty.tags.size(), 0, "an empty text is an empty list")
	var spaced: DmItem = DataMapper.from_values({"tags": "1, 2,3"}, DmItem)
	expect_equal(spaced.tags.size(), 3, "three elements, spaces around a comma are dropped")
	var written: Dictionary = DataMapper.to_values(item)
	expect_equal(written["tags"], ["x", "y,z"], "to_values writes a list, not a text")


func _test_data_result() -> void:
	var warnings := PackedStringArray(["w1"])
	var result := DataResult.create(5, ERR_INVALID_DATA, "bad", 3, 4, "id", warnings)
	expect(not result.is_ok(), "is_ok is false")
	expect(result.get_value() == null, "get_value is null after an error")
	expect_equal(result.get_error(), ERR_INVALID_DATA, "get_error")
	expect_equal(result.get_error_message(), "bad", "get_error_message")
	expect_equal(result.get_error_line(), 3, "get_error_line")
	expect_equal(result.get_error_column(), 4, "get_error_column")
	expect_equal(result.get_error_variable(), "id", "get_error_variable")
	expect_equal(result.get_warnings(), warnings, "get_warnings")
	var good := DataResult.create(5, OK)
	expect(good.is_ok(), "an OK result is ok")
	expect_equal(good.get_value(), 5, "get_value of an OK result")
