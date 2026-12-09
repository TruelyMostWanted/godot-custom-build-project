extends FeatureTest
## Full API test of the record readers and writers: RecordReader, RecordWriter, the six readers and writers, max_record_size. Same tests as scripts/cs/Test.cs.

const EXTENSIONS: Array[String] = ["csv", "ini", "json", "xml", "yaml", "toml"]


func _run_tests() -> void:
	for extension in EXTENSIONS:
		_test_round_trip(extension)
		_test_buffer(extension)
		_test_fast_scan(extension)
	_test_early_stop()
	_test_atomic_save()
	_test_writer_options()
	_test_csv_rules()
	_test_csv_reader_rows()
	_test_errors()
	_test_parse_document()
	_test_data_table_reader()
	_test_load_without_schema()
	_test_xml_elements()
	_test_cleanup()


func _open_writer(extension: String, path: String) -> RecordWriter:
	match extension:
		"csv":
			return CSVWriter.open(path)
		"ini":
			return INIWriter.open(path)
		"json":
			return JSONWriter.open(path)
		"xml":
			return XMLWriter.open(path)
		"yaml":
			return YAMLWriter.open(path)
	return TOMLWriter.open(path)


func _open_buffer_writer(extension: String) -> RecordWriter:
	match extension:
		"csv":
			return CSVWriter.open_buffer()
		"ini":
			return INIWriter.open_buffer()
		"json":
			return JSONWriter.open_buffer()
		"xml":
			return XMLWriter.open_buffer()
		"yaml":
			return YAMLWriter.open_buffer()
	return TOMLWriter.open_buffer()


func _open_reader(extension: String, path: String) -> RecordReader:
	match extension:
		"csv":
			return CSVReader.open(path)
		"ini":
			return INIReader.open(path)
		"json":
			return JSONReader.open(path)
		"xml":
			return XMLReader.open(path)
		"yaml":
			return YAMLReader.open(path)
	return TOMLReader.open(path)


func _open_buffer_reader(extension: String, bytes: PackedByteArray) -> RecordReader:
	match extension:
		"csv":
			return CSVReader.open_buffer(bytes)
		"ini":
			return INIReader.open_buffer(bytes)
		"json":
			return JSONReader.open_buffer(bytes)
		"xml":
			return XMLReader.open_buffer(bytes)
		"yaml":
			return YAMLReader.open_buffer(bytes)
	return TOMLReader.open_buffer(bytes)


func _record(index: int) -> Dictionary:
	return {"Id": index, "Name": "Item %d" % index, "Level": index % 3}


func _test_round_trip(extension: String) -> void:
	var label := "round trip " + extension
	var path := "user://record_readers_%s.%s" % [extension, extension]
	var writer := _open_writer(extension, path)
	expect(writer != null, label + ": writer opens")
	expect_equal(writer.is_open(), true, label + ": writer is open")
	expect_equal(writer.get_path(), path, label + ": writer path")
	for index in 5:
		expect_equal(writer.write_record(_record(index)), OK, label + ": write record %d" % index)
	expect_equal(writer.get_record_count(), 5, label + ": record count")
	expect_equal(writer.get_columns(), PackedStringArray(["Id", "Name", "Level"]), label + ": columns")
	expect_equal(FileAccess.file_exists(path + ".tmp"), true, label + ": the temporary file exists while writing")
	expect_equal(writer.close(), OK, label + ": close")
	expect_equal(writer.is_open(), false, label + ": writer closed")
	expect_equal(FileAccess.file_exists(path), true, label + ": file exists")
	expect_equal(FileAccess.file_exists(path + ".tmp"), false, label + ": temporary file is gone")
	var reader := _open_reader(extension, path)
	expect(reader != null, label + ": reader opens")
	expect_equal(reader.get_path(), path, label + ": reader path")
	expect_equal(reader.is_open(), true, label + ": reader is open")
	expect_equal(reader.is_streamed(), true, label + ": streamed")
	expect_equal(reader.get_record_index(), 0, label + ": index before the first record")
	var first := reader.read_record()
	expect_equal(str(first["Name"]), "Item 0", label + ": first name")
	expect_equal(int(first["Level"]), 0, label + ": first level")
	expect_equal(reader.get_record_index(), 1, label + ": index after one record")
	expect_equal(reader.is_eof(), false, label + ": not at the end")
	expect_equal(reader.skip_records(2), OK, label + ": skip")
	expect_equal(str(reader.read_record()["Name"]), "Item 3", label + ": record after a skip")
	var rest := reader.read_records(10)
	expect_equal(rest.size(), 1, label + ": rest")
	expect_equal(str(rest[0]["Name"]), "Item 4", label + ": last name")
	expect_equal(reader.is_eof(), true, label + ": eof right after the last record")
	expect_equal(reader.count_records(), 5, label + ": count")
	expect_equal(reader.seek_record(1), OK, label + ": seek back after the end")
	expect_equal(reader.is_eof(), false, label + ": not at the end after a seek")
	expect_equal(str(reader.read_record()["Name"]), "Item 1", label + ": record after a seek")
	expect_equal(reader.seek_record(5), OK, label + ": seek to the end")
	expect_equal(reader.is_eof(), true, label + ": at the end after a seek")
	expect_equal(reader.seek_record(6), ERR_FILE_EOF, label + ": seek behind the end")
	expect_equal(reader.get_error(), OK, label + ": no error")
	expect_equal(reader.get_error_message(), "", label + ": no error message")
	expect_equal(reader.get_error_line(), 0, label + ": no error line")
	reader.close()
	expect_equal(reader.is_open(), false, label + ": reader closed")
	expect_equal(DirAccess.remove_absolute(path), OK, label + ": remove the file")


func _test_buffer(extension: String) -> void:
	var label := "buffer " + extension
	var writer := _open_buffer_writer(extension)
	expect_equal(writer.get_path(), "", label + ": no path")
	writer.write_records([_record(0), _record(1)])
	expect_equal(writer.close(), OK, label + ": close")
	var bytes := writer.get_buffer()
	expect(bytes.size() > 0, label + ": bytes")
	expect_equal(writer.get_text().to_utf8_buffer(), bytes, label + ": text is the bytes")
	expect(writer.get_text().contains("Item 1"), label + ": text has a record")
	var reader := _open_buffer_reader(extension, bytes)
	expect_equal(reader.get_path(), "", label + ": reader has no path")
	expect_equal(reader.count_records(), 2, label + ": count")
	expect_equal(str(reader.read_record()["Name"]), "Item 0", label + ": first record")
	expect_equal(str(reader.read_record()["Name"]), "Item 1", label + ": second record")
	expect_equal(reader.is_eof(), true, label + ": eof")


func _test_fast_scan(extension: String) -> void:
	# 700 records are more than one read-ahead of the fast scanners: the same values come back as from the generic readers.
	var label := "fast scan " + extension
	var path := "user://record_readers_fast_%s.%s" % [extension, extension]
	var odd := "He said \"hi\", \\ Zürich 日本"
	var writer := _open_writer(extension, path)
	for index in 700:
		var text := odd if index == 3 else "Item %d" % index
		writer.write_record({"Id": index, "Name": text, "Price": index * 0.25 + 1.5, "Flag": index % 3 == 0, "Rarity": "common" if index % 2 == 0 else "rare"})
	expect_equal(writer.close(), OK, label + ": close")
	var reader := _open_reader(extension, path)
	expect_equal(reader.is_streamed(), true, label + ": streamed")
	var records := reader.read_records(1000)
	expect_equal(records.size(), 700, label + ": all records")
	expect_equal(reader.is_eof(), true, label + ": at the end")
	expect_equal(str(records[3]["Name"]), odd, label + ": quotes, comma, backslash and unicode are kept")
	expect_equal(str(records[4]["Name"]), "Item 4", label + ": plain text")
	expect_equal(int(records[650]["Id"]), 650, label + ": number")
	expect_equal(is_equal_approx(float(records[650]["Price"]), 650 * 0.25 + 1.5), true, label + ": float")
	expect_equal(str(records[650]["Flag"]).to_lower(), "false", label + ": bool false")
	expect_equal(str(records[651]["Flag"]).to_lower(), "true", label + ": bool true")
	expect_equal(str(records[651]["Rarity"]), "rare", label + ": plain word")
	expect_equal(reader.seek_record(5), OK, label + ": seek")
	expect_equal(int(reader.read_record()["Id"]), 5, label + ": record after a seek")
	reader.close()
	expect_equal(DirAccess.remove_absolute(path), OK, label + ": remove the file")


func _test_early_stop() -> void:
	var path := "user://record_readers_early.json"
	var writer := JSONWriter.open(path)
	for index in 1000:
		writer.write_record(_record(index))
	writer.close()
	var reader := JSONReader.open(path)
	var read := 0
	while not reader.is_eof():
		var record := reader.read_record()
		read += 1
		if record["Name"] == "Item 9":
			break
	expect_equal(read, 10, "early stop: records read")
	expect_equal(reader.get_record_index(), 10, "early stop: index")
	expect_equal(reader.is_eof(), false, "early stop: not at the end")
	expect_equal(reader.get_table_name(), "", "early stop: a list at the root has no table name")
	reader.seek_record(500)
	expect_equal(str(reader.read_record()["Name"]), "Item 500", "early stop: seek ahead")
	reader.close()
	DirAccess.remove_absolute(path)


func _test_atomic_save() -> void:
	var path := "user://record_readers_atomic.json"
	var first := JSONWriter.open(path)
	first.write_record({"Name": "Old"})
	first.close()
	var writer := JSONWriter.open(path)
	writer.set_key_column("Id")
	expect_equal(writer.get_key_column(), "Id", "atomic save: key column")
	expect_equal(writer.write_record({"Id": "a", "Name": "New"}), OK, "atomic save: first record")
	expect_equal(JSONReader.open(path).read_record()["Name"], "Old", "atomic save: the file is the old one while writing")
	expect_equal(writer.write_record({"Id": "a", "Name": "Again"}), ERR_INVALID_DATA, "atomic save: a repeated key fails")
	expect_equal(writer.is_open(), false, "atomic save: the writer is closed by the error")
	expect_equal(writer.get_error(), ERR_INVALID_DATA, "atomic save: error")
	expect(writer.get_error_message().contains("repeated"), "atomic save: error message")
	expect_equal(FileAccess.file_exists(path + ".tmp"), false, "atomic save: the temporary file is removed")
	expect_equal(JSONReader.open(path).read_record()["Name"], "Old", "atomic save: the old file is untouched")
	var done := JSONWriter.open(path)
	done.write_record({"Name": "New"})
	expect_equal(done.close(), OK, "atomic save: close")
	expect_equal(JSONReader.open(path).read_record()["Name"], "New", "atomic save: the file is replaced on close")
	DirAccess.remove_absolute(path)


func _test_writer_options() -> void:
	var csv := CSVWriter.open_buffer()
	csv.set_columns(PackedStringArray(["a", "b"]))
	expect_equal(csv.write_row([1, 2]), OK, "writer: write_row")
	expect_equal(csv.write_row([3]), OK, "writer: a short row")
	expect_equal(csv.write_comment("no comments in CSV"), ERR_UNAVAILABLE, "writer: CSV has no comments")
	csv.close()
	expect_equal(csv.get_text().replace("\r\n", "\n"), "a,b\n1,2\n3,\n", "writer: CSV text")
	var ini := INIWriter.open_buffer()
	ini.set_table_name("Things")
	expect_equal(ini.get_table_name(), "Things", "writer: table name")
	expect_equal(ini.write_comment("generated"), OK, "writer: INI comment")
	ini.write_record({"Name": "Sword"})
	ini.close()
	expect(ini.get_text().contains("; generated"), "writer: comment text")
	expect(ini.get_text().contains("[Things.0]"), "writer: section name")
	var xml := XMLWriter.open_buffer()
	xml.set_table_name("Things")
	xml.set_row_name("Thing")
	expect_equal(xml.get_row_name(), "Thing", "writer: row name")
	xml.write_record({"Name": "Sword"})
	xml.close()
	expect(xml.get_text().contains("<Things>"), "writer: root element")
	expect(xml.get_text().contains("<Thing"), "writer: record element")
	var keyed := JSONWriter.open_buffer()
	keyed.set_key_column("Id")
	keyed.write_record({"Id": "sword", "Name": "Sword"})
	keyed.close()
	var reader := JSONReader.open_buffer(keyed.get_buffer())
	var record := reader.read_record()
	expect_equal(record["Key"], "sword", "writer: the key column becomes the key")
	expect_equal(record["Name"], "Sword", "writer: keyed record")


func _test_csv_rules() -> void:
	var reader := CSVReader.open_buffer("a,b\n1,\n2,\"\"\n3,4,5\n".to_utf8_buffer())
	expect_equal(reader.get_header(), PackedStringArray(["a", "b"]), "csv rules: header")
	var empty_cell := reader.read_record()
	expect_equal(empty_cell.has("b"), false, "csv rules: an empty unquoted cell is absent")
	var quoted := reader.read_record()
	expect_equal(quoted["b"], "", "csv rules: a quoted empty cell is an empty text")
	var extra := reader.read_record()
	expect_equal(extra["column_3"], "5", "csv rules: an extra cell adds a column")
	expect_equal(reader.is_eof(), true, "csv rules: eof")


func _test_csv_reader_rows() -> void:
	var reader := CSVReader.open_buffer("a,b\n1,2\n3,4\n5,6\n".to_utf8_buffer())
	expect_equal(reader.read_row(), PackedStringArray(["1", "2"]), "csv rows: read_row")
	var rows := reader.read_rows(5)
	expect_equal(rows.size(), 2, "csv rows: read_rows stops at the end")
	expect_equal(rows[1], PackedStringArray(["5", "6"]), "csv rows: last row")
	expect_equal(reader.read_row().size(), 0, "csv rows: an empty row at the end")
	var semicolon_format := CSV.new()
	semicolon_format.delimiter = ";"
	var semicolon := CSVReader.open_buffer("a;b\n1;2\n".to_utf8_buffer(), null, semicolon_format)
	expect_equal(semicolon.get_header(), PackedStringArray(["a", "b"]), "csv rows: delimiter option")


func _test_errors() -> void:
	var broken := CSVReader.open_buffer("a,b\n1,2\n\"3,4\n".to_utf8_buffer())
	expect_equal(broken.read_record()["a"], "1", "errors: the record before the error")
	expect_equal(broken.read_record().size(), 0, "errors: a broken record reads as empty")
	expect_equal(broken.get_error(), ERR_PARSE_ERROR, "errors: parse error")
	expect(broken.get_error_message().length() > 0, "errors: message")
	expect(broken.get_error_line() >= 3, "errors: line")
	expect_equal(broken.is_eof(), true, "errors: the reader stops")
	var options := SerializerOptions.new()
	expect_equal(options.max_record_size, 16777216, "errors: max_record_size default")
	options.max_record_size = 16
	expect_equal(options.max_record_size, 16, "errors: max_record_size set")
	var large := CSVReader.open_buffer("a\nthis record is much larger than sixteen bytes\n".to_utf8_buffer(), options)
	large.read_record()
	expect_equal(large.get_error(), ERR_OUT_OF_MEMORY, "errors: a record above max_record_size")


func _test_parse_document() -> void:
	var json := JSONReader.open_buffer("{\"a\": [1, 2]}".to_utf8_buffer())
	var json_document: Dictionary = json.parse_document()
	expect_equal(json_document["a"].size(), 2, "parse_document: json document")
	expect_equal(json.get_error(), OK, "parse_document: json no error")
	var ini := INIReader.open_buffer("[Items.0]\nId=1\n".to_utf8_buffer())
	expect_equal(typeof(ini.parse_document()), TYPE_DICTIONARY, "parse_document: ini sections")
	var toml := TOMLReader.open_buffer("[[Items]]\nId = 1\n".to_utf8_buffer())
	expect_equal(toml.parse_document()["Items"].size(), 1, "parse_document: toml document")
	var yaml := YAMLReader.open_buffer("- Id: 1\n".to_utf8_buffer())
	expect_equal(yaml.parse_document().size(), 1, "parse_document: yaml document")
	var broken := JSONReader.open_buffer("[{\"Id\": 1},\n{\"Id\": 2,]".to_utf8_buffer())
	expect_equal(typeof(broken.parse_document()), TYPE_NIL, "parse_document: a broken document gives null")
	expect(broken.get_error() != OK, "parse_document: error set")
	expect(broken.get_error_message().begins_with("Line 2"), "parse_document: error line is 1-based")
	expect_equal(broken.get_error_line(), 2, "parse_document: get_error_line is 1-based")


func _test_data_table_reader() -> void:
	var table := DataTable.new()
	table.add_column(&"Id", TYPE_INT)
	table.add_column(&"Name", TYPE_STRING)
	for index in 4:
		table.add_row({"Id": index, "Name": "Item %d" % index})
	for extension in EXTENSIONS:
		var path := "user://record_readers_table.%s" % extension
		expect_equal(table.save(path), OK, "table " + extension + ": save")
		var reader := DataTableReader.new()
		expect_equal(reader.open(path), OK, "table " + extension + ": open")
		var rows := 0
		while not reader.is_eof():
			var row := reader.read_row()
			expect_equal(row["Name"], "Item %d" % rows, "table " + extension + ": row %d" % rows)
			rows += 1
		expect_equal(rows, 4, "table " + extension + ": rows")
		reader.close()
		var loaded := DataTable.load_table(path)
		expect_equal(loaded.get_row_count(), 4, "table " + extension + ": load")
		DirAccess.remove_absolute(path)


func _test_load_without_schema() -> void:
	var path := "user://record_readers_untyped.csv"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("a,b,c,d\n1,1.50,true,1\n2,2,false,2.5\n3,x,true,3\n")
	file.close()
	var table := DataTable.load_table(path)
	expect_equal(table.get_row_count(), 3, "untyped load: rows")
	expect_equal(table.get_column_type(table.find_column(&"a")), TYPE_INT, "untyped load: whole numbers are int")
	expect_equal(table.get_column_type(table.find_column(&"b")), TYPE_STRING, "untyped load: numbers and a text make a text column")
	expect_equal(table.get_cell(0, table.find_column(&"b")), "1.50", "untyped load: the text of an earlier cell is kept")
	expect_equal(table.get_cell(1, table.find_column(&"b")), "2", "untyped load: a whole number keeps its text")
	expect_equal(table.get_column_type(table.find_column(&"c")), TYPE_BOOL, "untyped load: true and false are bool")
	expect_equal(table.get_column_type(table.find_column(&"d")), TYPE_FLOAT, "untyped load: int and float make float")
	expect_equal(table.get_cell(0, table.find_column(&"d")), 1.0, "untyped load: the int is a float")
	DirAccess.remove_absolute(path)


func _test_xml_elements() -> void:
	var writer := XMLWriter.new()
	writer.begin_element("root")
	writer.write_element("child", "text")
	writer.end_element()
	expect(writer.get_output().contains("<child>text</child>"), "xml elements: element mode still works")


func _test_cleanup() -> void:
	var path := "user://record_readers_cleanup.csv"
	var writer := CSVWriter.open(path)
	writer.write_record({"a": 1})
	writer.close()
	var reader := CSVReader.open(path)
	reader.read_record()
	expect_equal(reader.is_eof(), true, "cleanup: at the end")
	expect_equal(DirAccess.remove_absolute(path), OK, "cleanup: the file is released at the end, before close()")
	reader.close()
	var dropped := CSVWriter.open(path)
	dropped.write_record({"a": 1})
	dropped = null
	expect_equal(FileAccess.file_exists(path), true, "cleanup: freeing a writer closes it")
	expect_equal(FileAccess.file_exists(path + ".tmp"), false, "cleanup: no temporary file after freeing")
	DirAccess.remove_absolute(path)
