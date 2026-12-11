extends FeatureTest
## Full API test of Json: JSONOptions, JSONReader, JSONWriter, JSONSerializer, JSONDeserializer, JSONFormatter, JSONEdit. Same tests as scripts/cs/Test.cs.

const DIR := "user://json_checks"
const MAX_FRAMES := 600

var _checked_count: int = 0


func _run_tests() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_test_numbers()
	_test_reader()
	_test_refused()
	_test_round_trip()
	_test_one_object_and_values()
	_test_named_entry()
	_test_writer()
	_test_options()
	_test_formatter()
	_test_layout_files()
	await _test_request()
	_test_edit()
	_cleanup()


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _items() -> Array[JsItem]:
	return JsItem.new().make_items()


func _test_numbers() -> void:
	var records: Array = JSONDeserializer.deserialize('[{"a": 3, "b": 3.0, "c": 1e2, "d": -7}]')
	var record: Dictionary = records[0]
	expect_equal(typeof(record.a), TYPE_INT, "a number without point or exponent reads as int")
	expect_equal(record.a, 3, "the int keeps its value")
	expect_equal(typeof(record.b), TYPE_FLOAT, "a number with a point reads as float")
	expect_equal(typeof(record.c), TYPE_FLOAT, "a number with an exponent reads as float")
	expect_equal(record.d, -7, "a negative int")


func _test_reader() -> void:
	var path := DIR + "/stream.json"
	_write(path, '[{"id": 1},\r\n{"id": 2},\n{"id": 3}]')
	var reader := JSONReader.open(path)
	expect(reader.is_open(), "JSONReader.open opens the file")
	var ids: Array[int] = []
	while not reader.is_eof():
		var record: Dictionary = reader.read_record()
		ids.append(record.id)
	expect_equal(ids, [1, 2, 3] as Array[int], "the reader streams the records in order")
	expect(reader.get_result().is_ok(), "no error after the last record")
	expect_equal(reader.read_record(), null, "read_record returns null at the end")
	expect(reader.get_line() >= 1, "get_line is 1-based")
	reader.close()
	expect(not reader.is_open(), "close ends the reader")

	var again := JSONReader.open(path)
	expect_equal(again.read_records(2).size(), 2, "read_records reads up to count records")
	again.close()

	var missing := JSONReader.open(DIR + "/missing.json")
	expect(not missing.is_open(), "a failed open leaves the reader closed")
	expect_equal(missing.get_result().get_error(), ERR_FILE_NOT_FOUND, "the result holds the open error")
	expect(missing.is_eof(), "a failed reader is at its end")

	var empty_path := DIR + "/empty_list.json"
	_write(empty_path, "[ ]")
	var empty := JSONReader.open(empty_path)
	expect(empty.is_eof(), "an empty list has no record")
	empty.close()


func _test_refused() -> void:
	var comment := JSONDeserializer.try_deserialize("[1, // note\n2]")
	expect(not comment.is_ok(), "a // comment is refused")
	expect_equal(comment.get_error(), ERR_PARSE_ERROR, "a comment is a parse error")
	expect_equal(comment.get_error_line(), 1, "the error names the line")
	expect(comment.get_error_column() > 0, "the error names the column")
	expect_equal(comment.get_value(), null, "an error result has no value")
	var block := JSONDeserializer.try_deserialize("/* x */ [1]")
	expect_equal(block.get_error(), ERR_PARSE_ERROR, "a /* */ comment is refused")
	var trailing := JSONDeserializer.try_deserialize('{"a": 1,}')
	expect_equal(trailing.get_error(), ERR_PARSE_ERROR, "a trailing comma is refused")


func _test_round_trip() -> void:
	var path := DIR + "/items.json"
	var items := _items()
	expect_equal(JSONSerializer.serialize_to_file(path, items), OK, "serialize_to_file writes the typed array")
	var text := _read(path)
	expect(not text.contains("$type"), "no type marker is written")
	expect(text.contains('"rarity": "rare"'), "the enum is written by name")
	var back: Array[JsItem] = []
	expect_equal(JSONDeserializer.deserialize_from_file_into(path, back), OK, "deserialize_from_file_into reads the typed array")
	expect_equal(back.size(), 2, "both records come back")
	expect_equal(back[0].id, 1, "the id")
	expect_equal(back[0].rarity, JsItem.Rarity.RARE, "the enum")
	expect(back[0].tint.is_equal_approx(Color(1, 128.0 / 255.0, 0)), "the color, stored as 8-bit hex")
	expect_equal(back[0].tags, PackedStringArray(["melee", "metal"]), "the packed array")
	expect_equal(back[0].child.id, 10, "the nested object")
	expect_equal(back[1].label, "bow", "the second record")
	expect(back[1].child == null, "a null object stays null")

	var try_text := JSONSerializer.try_serialize(items)
	expect(try_text.is_ok(), "try_serialize is ok")
	expect_equal(typeof(try_text.get_value()), TYPE_STRING, "try_serialize returns the text")
	expect(JSONSerializer.try_serialize_to_file(path, items).is_ok(), "try_serialize_to_file is ok")
	var back_two: Array[JsItem] = []
	expect(JSONDeserializer.try_deserialize_from_file_into(path, back_two).is_ok(), "try_deserialize_from_file_into is ok")
	var back_three: Array[JsItem] = []
	expect(JSONDeserializer.try_deserialize_into(JSONSerializer.serialize(items), back_three).is_ok(), "try_deserialize_into is ok")
	expect_equal(back_three.size(), 2, "the text form reads the typed array too")
	var plain: Array = JSONDeserializer.deserialize_from_file(path)
	expect_equal(plain.size(), 2, "without a type the plain values come back")
	expect_equal(JSONDeserializer.try_deserialize_from_file(path).get_value().size(), 2, "try_deserialize_from_file returns the plain values")
	var empty: Array[JsItem] = []
	expect_equal(JSONSerializer.serialize(empty), "[]\n", "an empty list is []")


func _test_one_object_and_values() -> void:
	var item := _items()[0]
	var text := JSONSerializer.serialize(item)
	expect(text.begins_with("{"), "one object is one JSON object")
	var back: JsItem = JSONDeserializer.deserialize(text, JsItem)
	expect_equal(back.id, 1, "deserialize builds the object from a script")
	var into := JsItem.new()
	expect_equal(JSONDeserializer.deserialize_into(text, into), OK, "deserialize_into fills an object")
	expect_equal(into.child.id, 10, "deserialize_into reads the nested object")
	var document := {"list": [[1, 2], [], {}], "none": null, "text": "", "flag": true}
	var back_document: Dictionary = JSONDeserializer.deserialize(JSONSerializer.serialize(document))
	expect_equal(back_document, document, "nested lists, empty values and null round-trip")


func _test_named_entry() -> void:
	var path := DIR + "/named.json"
	_write(path, '{ "version": 2, "items": ["old"], "after": { "k": "v" } }')
	var options := JSONOptions.new()
	options.name = "items"
	expect_equal(JSONSerializer.serialize_to_file(path, _items(), options), OK, "a named write succeeds")
	var text := _read(path)
	expect(text.contains('"version": 2'), "the entry before is kept")
	expect(text.contains('"after": { "k": "v" }'), "the entry after is kept")
	expect(not text.contains("old"), "the named entry is replaced")
	var back: Array[JsItem] = []
	expect_equal(JSONDeserializer.deserialize_from_file_into(path, back, options), OK, "a named read takes that entry")
	expect_equal(back.size(), 2, "both records of the entry")
	var wrong := JSONOptions.new()
	wrong.name = "nothing"
	var result := JSONDeserializer.try_deserialize_from_file(path, null, wrong)
	expect_equal(result.get_error(), ERR_DOES_NOT_EXIST, "a missing entry is ERR_DOES_NOT_EXIST")
	var reader := JSONReader.open(path, options)
	expect_equal(reader.read_records(10).size(), 2, "JSONReader takes the named entry")
	reader.close()
	var fresh := DIR + "/named_new.json"
	JSONSerializer.serialize_to_file(fresh, _items(), options)
	expect(_read(fresh).begins_with('{\n\t"items": ['), "a new file wraps the list in the entry")


func _test_writer() -> void:
	var path := DIR + "/writer.json"
	var writer := JSONWriter.open(path)
	expect_equal(writer.write_record({"id": "kills", "value": 3}), OK, "write_record")
	expect_equal(writer.write_records([{"id": "deaths", "value": 1}]), OK, "write_records")
	expect_equal(writer.close(), OK, "close finishes the file")
	expect_equal(_read(path), '[\n\t{ "id": "kills", "value": 3 },\n\t{ "id": "deaths", "value": 1 }\n]\n', "records of simple values are one line each")
	expect(not FileAccess.file_exists(path + ".tmp"), "the temp file is gone after close")
	var reader := JSONReader.open(path)
	var record: Dictionary = reader.read_record()
	expect_equal(typeof(record.value), TYPE_INT, "value reads back as int")
	reader.close()


func _test_options() -> void:
	var options := JSONOptions.new()
	expect_equal(options.indent, "\t", "the default indent is a tab")
	expect_equal(options.name, "", "the default name is empty")
	expect(options.layout == null, "the default layout is null")
	expect(not options.build_on_worker, "build_on_worker is off")
	expect(options.mapping != null, "mapping is never null")
	options.mapping = null
	expect(options.mapping != null, "setting mapping to null gives a fresh one")
	expect_equal(JSONOptions.create_from_project_settings().indent, "\t", "create_from_project_settings uses the project setting")
	options.indent = "  "
	expect_equal(JSONSerializer.serialize({"a": {"b": {"c": 1}}}, options), '{\n  "a": {\n    "b": { "c": 1 }\n  }\n}\n', "the indent is applied")
	options.indent = ""
	expect_equal(JSONSerializer.serialize({"a": {"b": {"c": 1}}}, options), '{"a":{"b":{"c":1}}}\n', "an empty indent writes one line")

	options.indent = "    "
	options.name = "items"
	options.build_on_worker = true
	options.mapping.name_case = DataMapperOptions.NAME_CASE_CAMEL
	var path := DIR + "/options.tres"
	expect_equal(ResourceSaver.save(options, path), OK, "JSONOptions saves as .tres")
	var loaded: JSONOptions = load(path)
	expect_equal(loaded.indent, "    ", "indent is saved")
	expect_equal(loaded.name, "items", "name is saved")
	expect(loaded.build_on_worker, "build_on_worker is saved")
	expect_equal(loaded.mapping.name_case, DataMapperOptions.NAME_CASE_CAMEL, "the mapping sub-resource is saved")


func _test_formatter() -> void:
	var source := '{"b":1.50,"a":[1e3,2],"c":{"d":[{"e":null}]}}'
	var pretty := JSONFormatter.pretty_print(source)
	expect_equal(pretty, '{\n\t"b": 1.50,\n\t"a": [1e3, 2],\n\t"c": {\n\t\t"d": [\n\t\t\t{ "e": null }\n\t\t]\n\t}\n}\n', "pretty_print keeps number texts and key order")
	expect_equal(JSONFormatter.minify(pretty), source, "minify removes the white space")
	var options := JSONOptions.new()
	options.indent = ""
	expect_equal(JSONFormatter.pretty_print("[1, 2]", options), "[1,2]", "pretty_print with an empty indent is one line")


func _test_layout_files() -> void:
	var id := DataLayoutColumn.new()
	id.name = "id"
	id.value_type = TYPE_STRING
	var grid := DataLayoutColumn.new()
	grid.name = "grid_size"
	grid.value_type = TYPE_VECTOR2I
	var columns: Array[DataLayoutColumn] = [id, grid]
	var layout := DataLayout.new()
	layout.columns = columns
	var path := DIR + "/stats.json"
	expect_equal(JSONSerializer.get_layout_path(path), DIR + "/stats_data_layout.json", "the layout file sits next to the data")
	expect_equal(JSONSerializer.get_layout_path(path, "objectives"), DIR + "/stats.objectives_data_layout.json", "one layout file per table")
	expect_equal(JSONSerializer.save_layout(path, layout), OK, "save_layout writes the layout file")
	var text := _read(JSONSerializer.get_layout_path(path))
	expect(text.contains('"type": "vector2i"'), "the column key stays type")
	expect(not text.contains("value_type"), "value_type is not written")
	var loaded := JSONDeserializer.load_layout(path)
	expect_equal(loaded.columns.size(), 2, "load_layout reads both columns")
	expect_equal(loaded.columns[1].value_type, TYPE_VECTOR2I, "type: vector2i loads into value_type")
	expect_equal(loaded.columns[1].name, &"grid_size", "the name")
	expect(JSONSerializer.try_save_layout(path, layout, "objectives").is_ok(), "try_save_layout is ok")
	expect(JSONDeserializer.try_load_layout(path, "objectives").is_ok(), "try_load_layout is ok")
	expect_equal(JSONDeserializer.try_load_layout(DIR + "/none.json").get_error(), ERR_FILE_NOT_FOUND, "a missing layout file is ERR_FILE_NOT_FOUND")


func _wait(request: LoadRequest) -> void:
	var frames: int = 0
	await get_tree().process_frame
	while request.get_state() == LoadRequest.STATE_RUNNING and frames < MAX_FRAMES:
		await get_tree().process_frame
		frames += 1


func _test_request() -> void:
	var path := DIR + "/request.json"
	var write_request := JSONSerializer.request_serialize_to_file(path, _items())
	await _wait(write_request)
	expect_equal(write_request.get_state(), LoadRequest.STATE_FINISHED, "request_serialize_to_file finishes")
	expect(write_request.get_result().is_ok(), "the write result is ok")
	var back: Array[JsItem] = []
	var request := JSONDeserializer.request_deserialize_from_file_into(path, back)
	await _wait(request)
	expect_equal(request.get_state(), LoadRequest.STATE_FINISHED, "request_deserialize_from_file_into finishes")
	expect(request.get_result().is_ok(), "the read result is ok")
	expect_equal(back.size(), 2, "the request filled the typed array")
	var missing: Array[JsItem] = []
	var failed := JSONDeserializer.request_deserialize_from_file_into(DIR + "/gone.json", missing)
	await _wait(failed)
	expect_equal(failed.get_state(), LoadRequest.STATE_FAILED, "a missing file fails the request")
	expect_equal(failed.get_result().get_error(), ERR_FILE_NOT_FOUND, "the result holds the error")


func _on_checked(_result: DataResult) -> void:
	_checked_count += 1


func _test_edit() -> void:
	var edit := JSONEdit.new()
	add_child(edit)
	expect_equal(edit.check_delay, 0.5, "the default check_delay")
	expect_equal(edit.max_check_size, -1, "the default max_check_size")
	edit.checked.connect(_on_checked)
	edit.text = "[1,\n}"
	edit.check()
	expect_equal(edit.get_result().get_error(), ERR_PARSE_ERROR, "the check finds the error")
	expect_equal(edit.get_result().get_error_line(), 2, "the check names the line")
	edit.text = "[1]"
	edit.check()
	expect(edit.get_result().is_ok(), "a valid text passes")
	expect_equal(_checked_count, 2, "checked is emitted after each check")
	edit.options = JSONOptions.new()
	expect(edit.options != null, "options can be set")
	edit.queue_free()


func _cleanup() -> void:
	var dir := DirAccess.open(DIR)
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(DIR)
