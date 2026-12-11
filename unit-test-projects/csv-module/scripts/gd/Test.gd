extends FeatureTest
## Full API test of Csv Module: CSVReader, CSVWriter, CSVSerializer, CSVDeserializer, CSVOptions. Same tests as scripts/cs/Test.cs.

const PATH := "user://csv_module_test.csv"


func _run_tests() -> void:
	_test_serialize()
	_test_round_trip_typed()
	_test_one_object()
	_test_reader()
	_test_writer()
	_test_options()
	_test_files()
	_test_errors()
	_cleanup()


func _make_item(label: String, power: int, rarity: int) -> CsvmItem:
	var item := CsvmItem.new()
	item.label = label
	item.power = power
	item.rarity = rarity as CsvmItem.Rarity
	return item


func _test_serialize() -> void:
	var records: Array = [{"id": "sword", "power": 3}, {"id": "shield", "power": 5}]
	var text := CSVSerializer.serialize(records)
	expect_equal(text, "id,power\nsword,3\nshield,5\n", "serialize writes the column names, then the rows")
	expect(not text.contains("$type"), "no type marker in the text")
	var back: Variant = CSVDeserializer.deserialize(text)
	expect_equal(back.size(), 2, "deserialize reads two records")
	expect_equal(str(back[1].power), "5", "deserialize without a type reads text")


func _test_round_trip_typed() -> void:
	var items: Array[CsvmItem] = [_make_item("sword", 3, 1), _make_item("", 5, 0)]
	var text := CSVSerializer.serialize(items)
	expect(text.begins_with("label,power,rarity\n"), "the header holds the variable names")
	var back: Array[CsvmItem] = []
	var err := CSVDeserializer.deserialize_into(text, back)
	expect_equal(err, OK, "deserialize_into returns OK")
	expect_equal(back.size(), 2, "two objects are back")
	expect_equal(back[0].label, "sword", "label round trips")
	expect_equal(back[0].rarity, CsvmItem.Rarity.RARE, "the enum round trips")
	expect_equal(back[1].label, "", "an empty value stays empty")


func _test_one_object() -> void:
	var result := CSVSerializer.try_serialize(_make_item("bow", 7, 1))
	expect(result.is_ok(), "try_serialize of one object is ok")
	var item: CsvmItem = CSVDeserializer.deserialize(result.get_value(), CsvmItem)
	expect_equal(item.label, "bow", "one object round trips")
	expect_equal(item.power, 7, "its number round trips")


func _test_reader() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("id;note\n1;\"a;b\"\n2;\"two\nlines\"\n")
	file.close()
	var reader := CSVReader.open(PATH)
	expect(reader.is_open(), "open opens the file")
	expect_equal(reader.get_separator(), ";", "the separator is detected")
	expect_equal(reader.get_column_names(), PackedStringArray(["id", "note"]), "column names")
	var first: Dictionary = reader.read_record()
	expect_equal(first.note, "a;b", "a quoted cell keeps the separator")
	var second: Dictionary = reader.read_record()
	expect_equal(second.note, "two\nlines", "a quoted cell keeps the line break")
	expect(reader.read_record() == null, "no record after the last one")
	expect(reader.is_eof(), "the end is reached")
	reader.close()


func _test_writer() -> void:
	var writer := CSVWriter.open(PATH)
	expect_equal(writer.write_record({"id": "a,b", "power": 1}), OK, "write_record returns OK")
	expect_equal(writer.close(), OK, "close returns OK")
	var file := FileAccess.open(PATH, FileAccess.READ)
	expect_equal(file.get_as_text(), "id,power\n\"a,b\",1\n", "a cell with the separator is quoted")
	file.close()


func _test_options() -> void:
	var options := CSVOptions.new()
	options.separator = ";"
	options.line_ending = CSVOptions.LINE_ENDING_CRLF
	var text := CSVSerializer.serialize([{"a": 1, "b": 2}], options)
	expect_equal(text, "a;b\r\n1;2\r\n", "separator and line ending are used")
	var plain := CSVOptions.new()
	expect_equal(plain.header, true, "header is on by default")
	expect_equal(plain.separator, "", "the separator is empty (detected) by default")


func _test_files() -> void:
	var records: Array = [{"id": "x", "power": 1}]
	expect_equal(CSVSerializer.serialize_to_file(PATH, records), OK, "serialize_to_file returns OK")
	expect(FileAccess.file_exists(PATH), "the file exists")
	var back: Variant = CSVDeserializer.deserialize_from_file(PATH)
	expect_equal(back[0].id, "x", "deserialize_from_file reads the record")


func _test_errors() -> void:
	var target: Array[CsvmItem] = []
	var result := CSVDeserializer.try_deserialize_from_file_into("user://csv_module_missing.csv", target)
	expect(not result.is_ok(), "a missing file is an error result")
	expect_equal(result.get_error(), ERR_FILE_NOT_FOUND, "the error is FILE_NOT_FOUND")
	expect(result.get_value() == null, "an error carries no value")
	var clash := CSVSerializer.try_serialize([{"index": 1}])
	expect(not clash.is_ok(), "a variable named like a generated column is refused")
	expect_equal(clash.get_error_variable(), "index", "the error names the variable")


func _cleanup() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
