extends FeatureTest
## Full API test of the TOML module: TOMLOptions, TOMLReader, TOMLWriter, TOMLSerializer, TOMLDeserializer. Same tests as scripts/cs/Test.cs.

const PATH := "user://toml_checks.toml"
const LAYOUT_PATH := "user://toml_checks_data_layout.toml"


func _run_tests() -> void:
	_test_format_rules()
	_test_typed_round_trip()
	_test_nested_and_lists()
	_test_one_object_alone()
	_test_empty_values_and_null()
	_test_read_forms()
	_test_name_and_options()
	_test_errors()
	_test_files_and_layout()
	_test_reader_writer()
	await _test_requests()
	_cleanup()


func _make_item(id: int) -> TomlItem:
	var item := TomlItem.new()
	item.id = id
	item.rarity = TomlItem.Rarity.RARE
	item.tags = PackedStringArray(["melee", "metal"])
	return item


func _item_type() -> Array[TomlItem]:
	var proto: Array[TomlItem] = []
	return proto


func _named(name: String) -> TOMLOptions:
	var options := TOMLOptions.new()
	options.name = name
	return options


func _test_format_rules() -> void:
	var records: Array = [{"id": "first_blood", "tags": ["melee", "metal"], "reward": {"gold": 50}}, {"id": "survivor"}]
	var text := TOMLSerializer.serialize(records)
	expect_equal(text, "[[records]]\nid = \"first_blood\"\ntags = [\"melee\", \"metal\"]\n\n[records.reward]\ngold = 50\n\n[[records]]\nid = \"survivor\"\n", "a list is [[records]] tables without a name, a nested object a [records.reward] table")
	expect(not text.contains("$type"), "no type marker is written")
	var back: Array = TOMLDeserializer.deserialize(text, null)
	expect_equal(back.size(), 2, "the file reads as two records")
	expect_equal(back[0].tags, ["melee", "metal"], "a list of values reads as an array")
	expect_equal(back[0].reward.gold, 50, "a number stays a number and a nested object reads as a dictionary")
	var named := TOMLSerializer.serialize(records, _named("quests"))
	expect(named.begins_with("[[quests]]\n"), "options.name is the name of the list")
	var no_blank := TOMLOptions.new()
	no_blank.blank_line = false
	expect(not TOMLSerializer.serialize(records, no_blank).contains("\n\n"), "blank_line false writes no empty line")
	var floats := TOMLSerializer.serialize({"a": 3.5, "b": 128.0, "c": INF, "d": -INF})
	expect_equal(floats, "a = 3.5\nb = 128.0\nc = inf\nd = -inf\n", "a float always has a decimal point, inf and -inf are written as words")
	var quoted := TOMLSerializer.serialize({"a": "line\none", "b": "say \"hi\"", "c": "5"})
	expect(quoted.contains("a = \"line\\none\"") and quoted.contains("b = \"say \\\"hi\\\"\"") and quoted.contains("c = \"5\""), "text is always quoted")
	expect(TOMLDeserializer.try_deserialize("# one\n[[a]]\nid = 1 # two\n", null).is_ok(), "comments are skipped")


func _test_typed_round_trip() -> void:
	var items: Array[TomlItem] = [_make_item(1), _make_item(2)]
	var text := TOMLSerializer.serialize(items)
	expect(text.contains("[[records]]") and text.contains("[records.grid_size]"), "typed objects are [[records]] tables, a value with parts a table")
	expect(text.contains("rarity = \"rare\""), "an enum is its lower-case name")
	expect(not text.contains("$type") and not text.contains("$script"), "no type marker for objects")
	var back: Array = TOMLDeserializer.deserialize(text, _item_type())
	expect_equal(back.size(), 2, "the typed array reads back")
	expect_equal(back[1].id, 2, "an int variable reads back")
	expect_equal(back[1].label, "torch", "a String variable reads back")
	expect_equal(back[1].rarity, TomlItem.Rarity.RARE, "an enum reads back from its name")
	expect_equal(back[1].tint.to_html(), Color(1, 0.5, 0).to_html(), "a color reads back")
	expect_equal(back[1].grid_size, Vector2i(2, 3), "a value with parts reads back from its table")
	expect_equal(back[1].tags, PackedStringArray(["melee", "metal"]), "a list of simple values reads back")
	var target: Array[TomlItem] = []
	expect_equal(TOMLDeserializer.deserialize_into(text, target), OK, "deserialize_into fills a typed array")
	expect_equal(target.size(), 2, "the target holds both records")


func _test_nested_and_lists() -> void:
	var quest := TomlQuest.new()
	quest.id = "first_blood"
	quest.reward = TomlReward.new()
	quest.reward.gold = 50
	for i in 2:
		var objective := TomlObjective.new()
		objective.text = "kill %d" % i
		objective.count = i + 1
		quest.objectives.append(objective)
	var quests: Array[TomlQuest] = [quest]
	var text := TOMLSerializer.serialize(quests, _named("quests"))
	expect(text.contains("[quests.reward]\ngold = 50"), "a nested object is a [quests.reward] table")
	expect(text.contains("[[quests.objectives]]"), "a list inside an object is [[quests.objectives]] tables")
	var proto: Array[TomlQuest] = []
	var back: Array = TOMLDeserializer.deserialize(text, proto, _named("quests"))
	expect_equal(back.size(), 1, "the quest reads back")
	expect_equal(back[0].reward.gold, 50, "the nested object reads back")
	expect_equal(back[0].objectives.size(), 2, "the list of objects reads back")
	expect_equal(back[0].objectives[1].count, 2, "an element of the list reads back")
	var inline := TOMLSerializer.serialize({"grid": [[{"x": 1}, {"x": 2}], [{"x": 3}]]})
	expect_equal(inline, "grid = [[{ x = 1 }, { x = 2 }], [{ x = 3 }]]\n", "a list of lists of records is written inline")


func _test_one_object_alone() -> void:
	var alone := TOMLSerializer.serialize({"name": "Ada", "position": {"x": 4, "y": 2}})
	expect_equal(alone, "name = \"Ada\"\n\n[position]\nx = 4\ny = 2\n", "one record alone is the values at the top")
	var profile := TOMLSerializer.serialize({"name": "Ada", "position": {"x": 4, "y": 2}}, _named("profile"))
	expect_equal(profile, "[profile]\nname = \"Ada\"\n\n[profile.position]\nx = 4\ny = 2\n", "with a name it is under [profile]")
	var back: Dictionary = TOMLDeserializer.deserialize(alone, null)
	expect_equal(back.name, "Ada", "the top table reads as one dictionary")
	var named: Dictionary = TOMLDeserializer.deserialize(profile, null, _named("profile"))
	expect_equal(named.position.y, 2, "the named table reads as one dictionary")
	expect(TOMLDeserializer.deserialize("", null) == null or TOMLDeserializer.deserialize("", null) == [], "an empty file has no records")


func _test_empty_values_and_null() -> void:
	var text := TOMLSerializer.serialize({"items": [], "label": "", "gone": null, "n": 1})
	expect_equal(text, "items = []\nlabel = \"\"\nn = 1\n", "an empty list is [], empty text is \"\", null leaves the name out")
	var with_null := TOMLSerializer.try_serialize({"list": [1, null]})
	expect_equal(with_null.get_error(), ERR_INVALID_DATA, "a null element of a list fails with ERR_INVALID_DATA")
	var empty_list := TOMLSerializer.serialize([], _named("items"))
	expect_equal(empty_list, "items = []\n", "an empty list with a name is items = []")
	expect_equal(TOMLSerializer.serialize([]), "", "an empty list without a name is an empty text")


func _test_read_forms() -> void:
	var text := "when = 2026-12-11\nclock = 07:32:00\npos = { x = 1, y = 2 }\nbig = 1_000\nhex = 0xFF\nflag = true\nratio = +inf\n"
	var data: Dictionary = TOMLDeserializer.deserialize(text, null)
	expect_equal(data.when, "2026-12-11", "a date reads as text in the form of the file")
	expect_equal(data.clock, "07:32:00", "a time reads as text")
	expect_equal(data.pos.x, 1, "an inline table reads as a dictionary")
	expect_equal(data.big, 1000, "an integer with _ reads")
	expect_equal(data.hex, 255, "a hex integer reads")
	expect_equal(data.flag, true, "a bool reads")
	expect(is_inf(data.ratio), "+inf reads")


func _test_name_and_options() -> void:
	var options := TOMLOptions.create_from_project_settings()
	expect_equal(options.blank_line, ProjectSettings.get_setting("data_files/toml/blank_line"), "create_from_project_settings reads data_files/toml/blank_line")
	expect_equal(options.name, "", "the name has no setting")
	var first := {"a": 1}
	expect_equal(TOMLSerializer.serialize_to_file(PATH, first, _named("first")), OK, "a named write creates the file")
	expect_equal(TOMLSerializer.serialize_to_file(PATH, {"b": 2}, _named("second")), OK, "a second name is appended")
	expect_equal(TOMLSerializer.serialize_to_file(PATH, {"a": 5}, _named("first")), OK, "the first name is replaced")
	var text := FileAccess.get_file_as_string(PATH)
	expect_equal(text, "[first]\na = 5\n\n[second]\nb = 2\n", "the other entry is copied and the named one replaced in place")
	var second: Dictionary = TOMLDeserializer.deserialize_from_file(PATH, null, _named("second"))
	expect_equal(second.b, 2, "a named read takes exactly that entry")
	_cleanup()


func _test_errors() -> void:
	var missing := TOMLDeserializer.try_deserialize("[[items]]\nid = \"a\"\n", null, _named("quests"))
	expect_equal(missing.get_error(), ERR_DOES_NOT_EXIST, "a name without an entry fails with ERR_DOES_NOT_EXIST")
	var broken := TOMLDeserializer.try_deserialize("id = 1\nno equal sign\n", null)
	expect_equal(broken.get_error(), ERR_PARSE_ERROR, "a line without an equal sign fails with ERR_PARSE_ERROR")
	expect_equal(broken.get_error_line(), 2, "the error has its line")
	expect(broken.get_value() == null, "an error carries no value")
	var twice := TOMLDeserializer.try_deserialize("a = 1\na = 2\n", null)
	expect_equal(twice.get_error(), ERR_PARSE_ERROR, "a key twice fails with ERR_PARSE_ERROR")
	var too_big := TOMLDeserializer.try_deserialize("n = 9223372036854775808\n", null)
	expect(not too_big.is_ok(), "an integer outside int64 fails")
	var wrong_file := TOMLDeserializer.try_deserialize_from_file_into("user://toml_does_not_exist.toml", [])
	expect(not wrong_file.is_ok(), "a missing file fails")
	var bad_value := TOMLDeserializer.try_deserialize("id = \"abc\"\n", TomlItem)
	expect(not bad_value.is_ok(), "a value that does not convert fails")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("not = = valid\n")
	file.close()
	var before := FileAccess.get_file_as_string(PATH)
	expect_equal(TOMLSerializer.try_serialize_to_file(PATH, {"a": 1}, _named("first")).get_error(), ERR_INVALID_DATA, "a named write over an invalid file fails with ERR_INVALID_DATA")
	expect_equal(FileAccess.get_file_as_string(PATH), before, "the old file stays as it was")
	_cleanup()


func _test_files_and_layout() -> void:
	var items: Array[TomlItem] = [_make_item(1), _make_item(2)]
	expect_equal(TOMLSerializer.serialize_to_file(PATH, items), OK, "serialize_to_file writes the file")
	expect(FileAccess.file_exists(LAYOUT_PATH), "typed objects write the layout file next to the data")
	expect(FileAccess.get_file_as_string(PATH).begins_with("[[toml_checks]]"), "without a name the list is named after the file")
	var plain: Array = TOMLDeserializer.deserialize_from_file(PATH, null)
	expect_equal(plain.size(), 2, "the file reads without a type")
	expect_equal(plain[1].id, 2, "the layout file types the values")
	var typed: Array = TOMLDeserializer.deserialize_from_file(PATH, _item_type())
	expect_equal(typed[0].tags.size(), 2, "the file reads as typed objects")
	var target: Array[TomlItem] = []
	var result := TOMLDeserializer.try_deserialize_from_file_into(PATH, target)
	expect(result.is_ok(), "try_deserialize_from_file_into returns an ok result")
	expect_equal(target.size(), 2, "and fills the target")
	_cleanup()


func _test_reader_writer() -> void:
	var writer := TOMLWriter.open(PATH)
	var records: Array = []
	for id in ["a", "b", "c"]:
		records.append({"id": id})
	expect_equal(writer.write_records(records), OK, "write_records writes")
	expect_equal(writer.close(), OK, "close renames the temp file")
	var reader := TOMLReader.open(PATH)
	expect(reader.is_open(), "the reader is open")
	expect_equal(reader.read_record().id, "a", "read_record returns the first record")
	expect_equal(reader.read_records(5).size(), 2, "read_records returns the rest")
	expect(reader.is_eof(), "is_eof after the last record")
	expect(reader.read_record() == null, "read_record returns null at the end")
	expect(reader.get_result().is_ok(), "the result is ok")
	reader.close()
	var missing := TOMLReader.open("user://toml_does_not_exist.toml")
	expect(not missing.is_open(), "open of a missing file returns a reader that is not open")
	expect(missing.get_result().get_error() != OK, "and its result holds the error")
	_cleanup()


func _test_requests() -> void:
	var items: Array[TomlItem] = [_make_item(3)]
	var save := TOMLSerializer.request_serialize_to_file(PATH, items)
	await save.finished
	expect(save.get_result().is_ok(), "request_serialize_to_file writes the file")
	var target: Array[TomlItem] = []
	var load_request := TOMLDeserializer.request_deserialize_from_file_into(PATH, target)
	await load_request.finished
	expect(load_request.get_result().is_ok(), "request_deserialize_from_file_into reads the file")
	expect_equal(target.size(), 1, "the target is filled on the main thread")


func _cleanup() -> void:
	for path in [PATH, LAYOUT_PATH, PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
