extends FeatureTest
## Full API test of Binary Layout: BinaryLayout, BinaryRecordReader, BinaryRecordWriter, BinaryRecordSerializer, BinaryRecordDeserializer, BinaryRecordOptions. Same tests as scripts/cs/Test.cs.

const PATH := "user://binary_layout_test.bin"


func _run_tests() -> void:
	_test_layout()
	_test_names()
	_test_writer_reader()
	_test_seek()
	_test_bad_data()
	_test_not_fitting()
	_test_writer_over_file()
	_test_typed_objects()
	_test_files()
	_test_dictionary_key()
	_test_errors()
	_test_options()
	_cleanup()


func _kinds_layout() -> BinaryLayout:
	var layout := BinaryLayout.new()
	layout.add_field("a", BinaryLayout.FIELD_INT8)
	layout.add_field("b", BinaryLayout.FIELD_UINT16)
	layout.add_field("c", BinaryLayout.FIELD_INT32)
	layout.add_field("d", BinaryLayout.FIELD_UINT64)
	layout.add_field("e", BinaryLayout.FIELD_FLOAT32)
	layout.add_field("f", BinaryLayout.FIELD_FLOAT64)
	layout.add_field("g", BinaryLayout.FIELD_BOOL)
	layout.add_field("h", BinaryLayout.FIELD_TEXT, 8)
	layout.add_field("i", BinaryLayout.FIELD_VECTOR2)
	layout.add_field("j", BinaryLayout.FIELD_VECTOR3)
	layout.add_field("k", BinaryLayout.FIELD_COLOR)
	return layout


func _int_layout() -> BinaryLayout:
	var layout := BinaryLayout.new()
	layout.add_field("n", BinaryLayout.FIELD_INT32)
	return layout


func _make_item(label: String, score: int) -> BlmItem:
	var item := BlmItem.new()
	item.label = label
	item.score = score
	item.position = Vector2(1.5, -2)
	item.tint = Color(0.25, 0.5, 0.75, 1)
	return item


func _item_layout() -> BinaryLayout:
	var layout := BinaryLayout.create_from_class(BlmItem)
	layout.set_text_size("label", 16)
	return layout


func _write_bytes(bytes: PackedByteArray) -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _read_bytes() -> PackedByteArray:
	return FileAccess.get_file_as_bytes(PATH)


func _test_layout() -> void:
	var layout := _kinds_layout()
	expect_equal(layout.get_field_count(), 11, "eleven fields")
	expect_equal(layout.get_field_offset(0), 0, "the first offset is 0")
	expect_equal(layout.get_field_offset(1), 1, "an int8 takes one byte")
	expect_equal(layout.get_field_offset(2), 3, "a uint16 takes two bytes")
	expect_equal(layout.get_field_offset(3), 7, "an int32 takes four bytes")
	expect_equal(layout.get_field_name(7), &"h", "get_field_name")
	expect_equal(layout.get_field_kind(7), BinaryLayout.FIELD_TEXT, "get_field_kind")
	expect_equal(layout.get_field_size(7), 8, "a text has its own size")
	expect_equal(layout.get_record_size(), 72, "1 + 2 + 4 + 8 + 4 + 8 + 1 + 8 + 8 + 12 + 16 bytes")
	expect_equal(layout.find_field("H"), 7, "find_field ignores the case")
	expect_equal(layout.find_field("missing"), -1, "find_field returns -1 for a missing name")
	layout.remove_field(0)
	expect_equal(layout.get_field_offset(0), 0, "the offsets are new after remove_field")
	expect_equal(layout.get_record_size(), 71, "the record is one byte smaller")
	layout.clear()
	expect_equal(layout.get_field_count(), 0, "clear removes the fields")
	expect_equal(BinaryLayout.DEFAULT_TEXT_SIZE, 32, "the default text size")


func _test_names() -> void:
	var layout := BinaryLayout.new()
	expect_equal(layout.add_field("max_hp", BinaryLayout.FIELD_INT32), OK, "add_field returns OK")
	expect_equal(layout.add_field("text", BinaryLayout.FIELD_TEXT), OK, "a text without a size")
	expect_equal(layout.get_field_size(1), BinaryLayout.DEFAULT_TEXT_SIZE, "a text gets the default size")
	expect_equal(layout.set_text_size("text", 16), OK, "set_text_size returns OK")
	expect_equal(layout.get_record_size(), 20, "4 + 16 bytes")
	expect_equal(layout.set_field_kind(0, BinaryLayout.FIELD_INT8), OK, "set_field_kind returns OK")
	expect_equal(layout.get_record_size(), 17, "1 + 16 bytes")
	expect_equal(layout.set_field_size(0, 99), OK, "set_field_size on a number returns OK")
	expect_equal(layout.get_field_size(0), 1, "only a text has a size of its own")
	layout.truncate = true
	expect(layout.is_truncate(), "truncate is set")
	expect(layout.inner_layouts.is_empty(), "no inner layouts by default")


func _test_writer_reader() -> void:
	var layout := _kinds_layout()
	var record := {"a": -5, "b": 65535, "c": -2000000000, "d": 1 << 62, "e": 0.5, "f": 0.1, "g": true, "h": "abä", "i": Vector2(1, 2), "j": Vector3(1, 2, 3), "k": Color(0.25, 0.5, 0.75, 1)}
	var writer := BinaryRecordWriter.open(PATH, layout)
	expect(writer.is_open(), "the writer is open")
	expect_equal(writer.write_record(record), OK, "write_record returns OK")
	expect_equal(writer.write_records([record]), OK, "write_records returns OK")
	expect_equal(writer.close(), OK, "close returns OK")
	expect(writer.get_result().is_ok(), "the writer result is ok")
	var bytes := _read_bytes()
	expect_equal(bytes.size(), 144, "two records of 72 bytes, no header")
	expect_equal(bytes[0], 0xFB, "a little-endian int8 -5")
	expect_equal(bytes[1], 0xFF, "the uint16 starts with its low byte")
	var reader := BinaryRecordReader.open(PATH, layout)
	expect(reader.is_open(), "the reader is open")
	expect_equal(reader.get_record_count(), 2, "two records")
	var back: Dictionary = reader.read_record()
	expect_equal(back.a, -5, "int8 round trips")
	expect_equal(back.b, 65535, "uint16 round trips")
	expect_equal(back.c, -2000000000, "int32 round trips")
	expect_equal(back.d, 1 << 62, "uint64 round trips")
	expect_equal(back.e, 0.5, "float32 round trips")
	expect_equal(back.f, 0.1, "float64 round trips")
	expect_equal(back.g, true, "bool round trips")
	expect_equal(back.h, "abä", "text round trips as UTF-8")
	expect_equal(back.i, Vector2(1, 2), "Vector2 round trips")
	expect_equal(back.j, Vector3(1, 2, 3), "Vector3 round trips")
	expect_equal(back.k, Color(0.25, 0.5, 0.75, 1), "Color round trips")
	expect(not reader.is_eof(), "one record is left")
	reader.read_record()
	expect(reader.is_eof(), "the end is reached")
	expect(reader.read_record() == null, "no record after the last one")
	expect(reader.get_result().is_ok(), "the reader result is ok")
	reader.close()


func _test_seek() -> void:
	var layout := _int_layout()
	var records: Array = []
	for i in 1000:
		records.append({"n": i})
	var writer := BinaryRecordWriter.open(PATH, layout)
	writer.write_records(records)
	writer.close()
	expect_equal(_read_bytes().size(), 4000, "1000 records of 4 bytes")
	var reader := BinaryRecordReader.open(PATH, layout)
	expect_equal(reader.get_record_count(), 1000, "the count comes from the file size")
	expect_equal(reader.seek_record(999), OK, "seek to the last record")
	expect_equal(reader.get_record_index(), 999, "get_record_index")
	var last: Dictionary = reader.read_record()
	expect_equal(last.n, 999, "the last record")
	expect_equal(reader.seek_record(1000), OK, "seek behind the last record")
	expect(reader.is_eof(), "that is the end")
	expect_equal(reader.seek_record(1001), ERR_PARAMETER_RANGE_ERROR, "seek out of range")
	expect_equal(reader.seek_record(0), OK, "seek back to the start")
	expect_equal(reader.read_records(3).size(), 3, "read_records reads three records")
	reader.close()
	var odd := _read_bytes()
	odd.append(1)
	_write_bytes(odd)
	var broken := BinaryRecordReader.open(PATH, layout)
	expect(not broken.is_open(), "a file of the wrong size is not open")
	expect_equal(broken.get_result().get_error(), ERR_FILE_CORRUPT, "the error is FILE_CORRUPT")
	_write_bytes(PackedByteArray())
	var empty := BinaryRecordReader.open(PATH, layout)
	expect(empty.is_open(), "an empty file is open")
	expect_equal(empty.get_record_count(), 0, "it holds no record")
	var nothing := BinaryRecordReader.open(PATH, BinaryLayout.new())
	expect_equal(nothing.get_result().get_error(), ERR_UNCONFIGURED, "a layout without fields is unconfigured")


func _test_bad_data() -> void:
	var layout := BinaryLayout.new()
	layout.add_field("flag", BinaryLayout.FIELD_BOOL)
	_write_bytes(PackedByteArray([7]))
	var reader := BinaryRecordReader.open(PATH, layout)
	expect(reader.read_record() == null, "a bad bool byte gives no record")
	expect_equal(reader.get_result().get_error(), ERR_INVALID_DATA, "the error is INVALID_DATA")
	reader.close()
	layout.clear()
	layout.add_field("text", BinaryLayout.FIELD_TEXT, 4)
	_write_bytes(PackedByteArray([0xC3, 0x28, 0, 0]))
	reader = BinaryRecordReader.open(PATH, layout)
	reader.read_record()
	expect_equal(reader.get_result().get_error(), ERR_INVALID_DATA, "a text that is no UTF-8 fails")
	reader.close()
	layout.clear()
	layout.add_field("big", BinaryLayout.FIELD_UINT64)
	_write_bytes(PackedByteArray([0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]))
	reader = BinaryRecordReader.open(PATH, layout)
	reader.read_record()
	expect_equal(reader.get_result().get_error(), ERR_INVALID_DATA, "a uint64 above int64 fails")
	reader.close()


func _test_not_fitting() -> void:
	var layout := BinaryLayout.new()
	layout.add_field("small", BinaryLayout.FIELD_INT8)
	layout.add_field("text", BinaryLayout.FIELD_TEXT, 4)
	var writer := BinaryRecordWriter.open(PATH, layout)
	expect_equal(writer.write_record({"small": 128, "text": "ok"}), ERR_INVALID_DATA, "128 does not fit an int8")
	expect_equal(writer.write_record({"small": 127, "text": "ok"}), ERR_INVALID_DATA, "the writer stays stopped")
	writer.close()
	writer = BinaryRecordWriter.open(PATH, layout)
	expect_equal(writer.write_record({"small": 127, "text": "toolong"}), ERR_INVALID_DATA, "a text of 7 bytes does not fit 4")
	writer.close()
	layout.truncate = true
	writer = BinaryRecordWriter.open(PATH, layout)
	expect_equal(writer.write_record({"small": 127, "text": "abcä"}), OK, "truncate cuts the text")
	writer.close()
	var reader := BinaryRecordReader.open(PATH, layout)
	var back: Dictionary = reader.read_record()
	expect_equal(back.text, "abc", "the cut is at a character border")
	reader.close()
	layout.truncate = false
	var small := BinaryLayout.new()
	small.add_field("a", BinaryLayout.FIELD_INT16)
	small.add_field("b", BinaryLayout.FIELD_INT16)
	writer = BinaryRecordWriter.open(PATH, small)
	expect_equal(writer.write_record({"a": 1, "zzz": 5}), OK, "a missing field and an unknown key are no error")
	writer.close()
	expect_equal(_read_bytes(), PackedByteArray([1, 0, 0, 0]), "the missing field is zero bytes")
	expect_equal(writer.get_result().get_warnings().size(), 2, "two warnings")


func _test_writer_over_file() -> void:
	var layout := _int_layout()
	var writer := BinaryRecordWriter.open(PATH, layout)
	writer.write_record({"n": 7})
	expect(FileAccess.file_exists(PATH + ".tmp"), "the writer writes a temp file")
	expect_equal(writer.close(), OK, "close returns OK")
	expect_equal(_read_bytes(), PackedByteArray([7, 0, 0, 0]), "the file holds the record")
	expect(not FileAccess.file_exists(PATH + ".tmp"), "the temp file is renamed")
	writer = BinaryRecordWriter.open(PATH, layout)
	writer.write_record({"n": 9})
	writer.write_record({"n": 9})
	expect_equal(writer.close(), OK, "a write over an existing file")
	expect_equal(_read_bytes(), PackedByteArray([9, 0, 0, 0, 9, 0, 0, 0]), "close writes all records")
	writer = BinaryRecordWriter.open(PATH, layout)
	expect_equal(writer.write_record({"n": "text"}), ERR_INVALID_DATA, "a text in an int32 field")
	expect_equal(writer.close(), ERR_INVALID_DATA, "close returns the error")
	expect_equal(_read_bytes(), PackedByteArray([9, 0, 0, 0, 9, 0, 0, 0]), "the old file stays after an error")
	expect(not FileAccess.file_exists(PATH + ".tmp"), "no temp file is left")


func _test_typed_objects() -> void:
	var layout := _item_layout()
	var items: Array[BlmItem] = [_make_item("first_blood", 3), _make_item("survivor", -1)]
	var bytes := BinaryRecordSerializer.serialize(items, layout)
	expect_equal(bytes.size(), 2 * layout.get_record_size(), "no header, no type marker")
	expect_equal(bytes[0], "f".unicode_at(0), "the first bytes are the text of the first label")
	var back: Array[BlmItem] = []
	expect_equal(BinaryRecordDeserializer.deserialize_into(bytes, back, layout), OK, "deserialize_into returns OK")
	expect_equal(back.size(), 2, "two objects are back")
	expect_equal(back[0].label, "first_blood", "label round trips")
	expect_equal(back[0].score, 3, "score round trips")
	expect_equal(back[0].position, Vector2(1.5, -2), "the Vector2 is built from its parts")
	expect_equal(back[0].tint, Color(0.25, 0.5, 0.75, 1), "the Color is built from its parts")
	expect_equal(back[1].score, -1, "a negative number round trips")
	var built: Array = BinaryRecordDeserializer.deserialize(bytes, back, layout)
	expect_equal(built.size(), 2, "deserialize builds the objects")
	var flat: Array = BinaryRecordDeserializer.deserialize(bytes, null, layout)
	expect_equal(flat.size(), 2, "type = null gives the flat records")
	expect_equal(flat[0].label, "first_blood", "the flat record holds the label")
	var result := BinaryRecordSerializer.try_serialize(items, layout)
	expect(result.is_ok(), "try_serialize is ok")
	expect_equal(result.get_value().size(), bytes.size(), "try_serialize returns the bytes")


func _test_files() -> void:
	var layout := _item_layout()
	var items: Array[BlmItem] = [_make_item("first_blood", 3)]
	expect_equal(BinaryRecordSerializer.serialize_to_file(PATH, items, layout), OK, "serialize_to_file returns OK")
	expect_equal(_read_bytes().size(), layout.get_record_size(), "one record in the file")
	var back: Array[BlmItem] = []
	expect_equal(BinaryRecordDeserializer.deserialize_from_file_into(PATH, back, layout), OK, "deserialize_from_file_into returns OK")
	expect_equal(back[0].label, "first_blood", "the record is read back")
	var flat: Array = BinaryRecordDeserializer.deserialize_from_file(PATH, null, layout)
	expect_equal(flat[0].score, 3, "deserialize_from_file reads flat records")
	var reader := BinaryRecordReader.open(PATH, layout)
	expect_equal(reader.get_record_count(), 1, "the reader sees one record")
	expect_equal(reader.read_record().label, "first_blood", "the reader reads the label")
	reader.close()
	var empty: Array[BlmItem] = []
	expect_equal(BinaryRecordSerializer.serialize_to_file(PATH, empty, layout), OK, "an empty list is written")
	expect_equal(_read_bytes().size(), 0, "an empty list is an empty file")


func _test_dictionary_key() -> void:
	var layout := BinaryLayout.new()
	layout.add_field("key", BinaryLayout.FIELD_TEXT, 8)
	layout.add_field("score", BinaryLayout.FIELD_INT32)
	var records := {"alpha": {"score": 4}, "beta": {"score": 9}}
	var bytes := BinaryRecordSerializer.serialize(records, layout)
	expect_equal(bytes.size(), 24, "two records of 12 bytes")
	var back: Dictionary = BinaryRecordDeserializer.deserialize(bytes, TYPE_DICTIONARY, layout)
	expect_equal(back.size(), 2, "two entries")
	expect_equal(back.beta.score, 9, "the key field names the entry")
	var plain := BinaryLayout.new()
	plain.add_field("score", BinaryLayout.FIELD_INT32)
	var result := BinaryRecordSerializer.try_serialize(records, plain)
	expect_equal(result.get_error(), ERR_INVALID_PARAMETER, "a Dictionary needs the key field")


func _test_errors() -> void:
	var layout := _item_layout()
	var items: Array[BlmItem] = [_make_item("a", 1)]
	var no_layout := BinaryRecordSerializer.try_serialize(items, null)
	expect_equal(no_layout.get_error(), ERR_INVALID_PARAMETER, "no layout is an error")
	var options := BinaryRecordOptions.new()
	options.key = "nothing"
	var no_key := BinaryRecordSerializer.try_serialize(items, layout, options)
	expect_equal(no_key.get_error(), ERR_INVALID_PARAMETER, "a key that is no field")
	var wrong := BinaryRecordDeserializer.try_deserialize(PackedByteArray([1, 2, 3]), null, layout)
	expect_equal(wrong.get_error(), ERR_FILE_CORRUPT, "bytes of another layout")
	var missing := BinaryRecordDeserializer.try_deserialize_from_file_into("user://binary_layout_missing.bin", items, layout)
	expect_equal(missing.get_error(), ERR_FILE_NOT_FOUND, "a missing file")
	expect(missing.get_value() == null, "an error carries no value")
	var plain := BinaryLayout.new()
	plain.add_field("id", BinaryLayout.FIELD_TEXT)
	plain.add_field("value", BinaryLayout.FIELD_INT32)
	var clash := BinaryRecordSerializer.try_serialize([{"id": "a", "value": 1}], plain)
	expect_equal(clash.get_error(), ERR_DUPLICATE_SYMBOL, "a variable named like a generated field")
	expect_equal(clash.get_error_variable(), "value", "the error names the variable")


func _test_options() -> void:
	var options := BinaryRecordOptions.new()
	expect_equal(options.key, "", "no key by default")
	expect_equal(options.build_on_worker, false, "build_on_worker is off by default")
	expect(options.mapping != null, "the mapping is never null")
	options.mapping = null
	expect(options.mapping != null, "a null mapping is replaced")
	expect(BinaryRecordOptions.create_from_project_settings() != null, "create_from_project_settings returns options")


func _cleanup() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
