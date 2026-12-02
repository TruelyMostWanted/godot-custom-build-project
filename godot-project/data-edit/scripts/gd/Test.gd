extends FeatureTest
## Full API test of Data Edit: format, target, schema, check_delay, max_check_size, check(), get_*(), splice(), checked and CheckState. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_defaults()
	_test_json_check()
	_test_checked_signal()
	_test_size_limit()
	_test_target()
	_test_formats()
	_test_schema()
	_test_splice()
	await _test_check_after_pause()


func _make_edit() -> DataEdit:
	var edit := DataEdit.new()
	add_child(edit)
	edit.check_delay = 0.0
	return edit


func _test_defaults() -> void:
	var edit := DataEdit.new()
	add_child(edit)
	expect_equal(edit.format, DataTable.FORMAT_JSON, "default format is JSON")
	expect_equal(edit.check_delay, 0.5, "default check_delay")
	expect_equal(edit.max_check_size, -1, "default max_check_size")
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_UNCHECKED, "unchecked at the start")
	expect(edit.target == null, "no target")
	expect(edit.schema == null, "no schema")
	expect(edit.get_validation() == null, "no validation")
	expect_equal(edit.get_error_line(), 0, "no error line")
	expect_equal(edit.get_error_column(), 0, "no error column")
	expect_equal(edit.get_error_message(), "", "no error message")
	expect(edit.get_issue_lines().is_empty(), "no issue lines")
	expect(edit is CodeEdit, "DataEdit is a CodeEdit")
	edit.queue_free()


func _test_json_check() -> void:
	var edit := _make_edit()
	edit.text = '{"a": 1}'
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid JSON")
	edit.text = '{\n"a": 1,\n"b": ]\n}'
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_INVALID, "invalid JSON")
	expect(edit.get_error_line() >= 1, "the error has a 1-based line")
	expect(edit.get_error_message() != "", "the error has a message")
	expect_equal(edit.get_issue_lines().size(), 1, "one marked line")
	expect(edit.get_line_background_color(edit.get_error_line() - 1).a > 0.0, "the error line is marked")
	edit.text = "{}"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid again")
	expect(edit.get_issue_lines().is_empty(), "the marks are cleared")
	expect_equal(edit.get_line_background_color(0).a, 0.0, "the line is no longer marked")
	edit.queue_free()


func _test_checked_signal() -> void:
	var edit := _make_edit()
	var states: Array = []
	edit.checked.connect(func(state: DataEdit.CheckState) -> void: states.append(state))
	edit.text = "[1, 2]"
	edit.check()
	edit.check()
	edit.text = "[1, 2"
	edit.check()
	expect_equal(states, [DataEdit.CHECK_STATE_VALID, DataEdit.CHECK_STATE_INVALID], "checked only when the result changes")
	edit.queue_free()


func _test_size_limit() -> void:
	var edit := _make_edit()
	edit.text = "[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]"
	edit.max_check_size = 8
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_SKIPPED, "a text above max_check_size is skipped")
	edit.max_check_size = 1024
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "check() runs within max_check_size")
	edit.queue_free()


func _test_target() -> void:
	var edit := _make_edit()
	var csv := CSV.new()
	edit.target = csv
	expect_equal(edit.format, DataTable.FORMAT_CSV, "the target sets the format")
	expect(edit.target == csv, "target getter")
	edit.text = "id,name\n1,Sword\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "CSV text is valid")
	expect_equal(csv.get_parsed_text(), "id,name\n1,Sword\n", "the target keeps the text")
	edit.target = null
	expect(edit.target == null, "target can be cleared")
	edit.queue_free()


func _test_formats() -> void:
	var edit := _make_edit()
	edit.format = DataTable.FORMAT_INI
	edit.text = "[section]\nkey=1\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid INI")
	edit.text = "[section\nkey=1\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_INVALID, "invalid INI")
	edit.format = DataTable.FORMAT_XML
	edit.text = "<a><b/></a>"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid XML")
	edit.text = "<a><b></a>"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_INVALID, "invalid XML")
	edit.format = DataTable.FORMAT_YAML
	edit.text = "name: Castle # comment\nunits:\n  - id: knight\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid YAML")
	edit.format = DataTable.FORMAT_TOML
	edit.text = "[server]\nport = 80\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid TOML")
	edit.text = "[server\nport = 80\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_INVALID, "invalid TOML")
	expect(edit.syntax_highlighter != null, "every text format has a highlighter")
	edit.queue_free()


func _test_schema() -> void:
	var edit := _make_edit()
	edit.format = DataTable.FORMAT_CSV
	var hp := DataTableColumn.new()
	hp.column_name = &"hp"
	hp.value_type = TYPE_INT
	var schema := DataTableSchema.new()
	schema.add_column(hp)
	edit.schema = schema
	expect(edit.schema == schema, "schema getter")
	edit.text = "hp\n5\nlots\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_INVALID, "the schema issue makes the text invalid")
	expect(edit.get_validation() != null, "the validation is available")
	expect_equal(edit.get_validation().get_issue_count(), 1, "one issue")
	expect_equal(edit.get_issue_lines(), PackedInt32Array([3]), "the issue is on line 3")
	expect(edit.get_error_message().begins_with("Line 3"), "the message names the line")
	edit.text = "hp\n5\n6\n"
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "valid against the schema")
	edit.queue_free()


func _test_splice() -> void:
	var edit := _make_edit()
	edit.text = '{\n  "a": 1,\n  "b": 2\n}'
	edit.set_caret_line(3)
	var at: int = edit.text.find("1")
	edit.splice(at, at + 1, "100")
	expect_equal(edit.text, '{\n  "a": 100,\n  "b": 2\n}', "splice replaces a range")
	expect_equal(edit.get_caret_line(), 3, "the caret line stays")
	edit.splice(0, edit.text.length(), "[]")
	expect_equal(edit.text, "[]", "splice of the whole text")
	edit.check()
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_VALID, "the patched text is checked")
	edit.queue_free()


func _test_check_after_pause() -> void:
	var edit := DataEdit.new()
	add_child(edit)
	edit.check_delay = 0.05
	var states: Array = []
	edit.checked.connect(func(state: DataEdit.CheckState) -> void: states.append(state))
	edit.text = "[1, 2"
	await get_tree().create_timer(0.4).timeout
	expect_equal(edit.get_check_state(), DataEdit.CHECK_STATE_INVALID, "the text is checked after the pause")
	expect_equal(states, [DataEdit.CHECK_STATE_INVALID], "checked was emitted once")
	edit.queue_free()
