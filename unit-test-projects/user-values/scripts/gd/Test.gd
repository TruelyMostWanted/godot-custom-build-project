extends FeatureTest
## Full API test of User Values (UserValues, UserValuesServer). Same tests as scripts/cs/Test.cs.
## Engine errors printed on purpose, once each: a Resource, an Array with a Resource, a Callable, an empty key, a value over max_size_kb.

const FILE_PATH: String = "user://user_values.bin"
const MAX_SIZE_SETTING: String = "application/user_values/max_size_kb"
const KEY_SETTING: String = "application/user_values/encryption_key"

var _changes: Array = []


func _run_tests() -> void:
	UserValuesServer.clear()
	_test_project_settings()
	_test_set_and_get()
	_test_types()
	_test_copies()
	_test_refused()
	_test_limit()
	_test_signal()
	_test_erase_and_clear()
	_test_get_values()
	_test_resource()
	_test_save()
	_cleanup()


func _on_value_changed(key: String, value: Variant) -> void:
	_changes.append([key, value])


func _test_project_settings() -> void:
	expect_equal(ProjectSettings.get_setting(MAX_SIZE_SETTING), 2048, "max_size_kb defaults to 2048")
	expect_equal(ProjectSettings.get_setting(KEY_SETTING), "", "encryption_key defaults to empty")


func _test_set_and_get() -> void:
	expect_equal(UserValuesServer.set_value("tutorial_seen", true), OK, "set_value returns OK")
	expect(UserValuesServer.has_value("tutorial_seen"), "has_value after set_value")
	expect_equal(UserValuesServer.get_value("tutorial_seen"), true, "get_value returns the value")
	expect(not UserValuesServer.has_value("missing"), "has_value of a missing key is false")
	expect_equal(UserValuesServer.get_value("missing"), null, "get_value of a missing key is null")
	expect_equal(UserValuesServer.get_value("missing", 7), 7, "get_value returns the default")
	expect(UserValuesServer.get_keys().has("tutorial_seen"), "get_keys lists the key")


func _test_types() -> void:
	var values: Dictionary = {
		"int": 1200,
		"float": 0.5,
		"string": "Ada",
		"string_name": &"hero",
		"vector3": Vector3(1, 2, 3),
		"color": Color.RED,
		"array": [1, "two", Vector2i(3, 4)],
		"dictionary": {"level": 3},
		"bytes": PackedByteArray([0, 1, 255]),
	}
	for key: String in values:
		expect_equal(UserValuesServer.set_value(key, values[key]), OK, "set_value of " + key)
	for key: String in values:
		var value: Variant = UserValuesServer.get_value(key)
		expect_equal(typeof(value), typeof(values[key]), "type of " + key)
		expect_equal(value, values[key], "value of " + key)


func _test_copies() -> void:
	var list: Array = [1]
	UserValuesServer.set_value("list", list)
	list.append(2)
	var returned: Array = UserValuesServer.get_value("list")
	returned.append(3)
	expect_equal(UserValuesServer.get_value("list"), [1], "stored arrays are copies")


func _test_refused() -> void:
	var resource: Resource = Resource.new()
	expect_equal(UserValuesServer.set_value("resource", resource), ERR_INVALID_PARAMETER, "a Resource is refused")
	expect_equal(UserValuesServer.set_value("nested", [1, resource]), ERR_INVALID_PARAMETER, "an Array with a Resource is refused")
	expect_equal(UserValuesServer.set_value("callable", _on_value_changed), ERR_INVALID_PARAMETER, "a Callable is refused")
	expect_equal(UserValuesServer.set_value("", 1), ERR_INVALID_PARAMETER, "an empty key is refused")
	expect(not UserValuesServer.has_value("resource"), "a refused value is not stored")
	expect(not UserValuesServer.has_value("nested"), "a refused Array is not stored")


func _test_limit() -> void:
	ProjectSettings.set_setting(MAX_SIZE_SETTING, 1)
	UserValuesServer.clear()
	expect_equal(UserValuesServer.set_value("name", "small"), OK, "a small value fits into 1 KiB")
	expect_equal(UserValuesServer.set_value("big", "x".repeat(2000)), ERR_OUT_OF_MEMORY, "a value over max_size_kb fails")
	expect(not UserValuesServer.has_value("big"), "the value over the limit is not stored")
	expect_equal(UserValuesServer.get_value("name"), "small", "the other values stay")
	ProjectSettings.set_setting(MAX_SIZE_SETTING, 2048)


func _test_signal() -> void:
	UserValuesServer.clear()
	_changes.clear()
	UserValuesServer.value_changed.connect(_on_value_changed)
	UserValuesServer.set_value("slot", 2)
	UserValuesServer.set_value("slot", 2)
	UserValuesServer.set_value("slot", 3)
	UserValuesServer.erase("slot")
	UserValuesServer.value_changed.disconnect(_on_value_changed)
	expect_equal(_changes, [["slot", 2], ["slot", 3], ["slot", null]], "value_changed on change and erase, not on an equal value")


func _test_erase_and_clear() -> void:
	UserValuesServer.set_value("a", 1)
	UserValuesServer.set_value("b", 2)
	UserValuesServer.erase("a")
	expect(not UserValuesServer.has_value("a"), "erase removes the value")
	UserValuesServer.erase("a")
	expect(UserValuesServer.has_value("b"), "erase of a missing key keeps the others")
	UserValuesServer.clear()
	expect(UserValuesServer.get_keys().is_empty(), "clear removes all values")


func _test_get_values() -> void:
	UserValuesServer.set_value("character", "knight")
	var user_values: UserValues = UserValuesServer.get_values()
	expect_equal(user_values.values["character"], "knight", "get_values holds the values")
	user_values.values["character"] = "mage"
	expect_equal(UserValuesServer.get_value("character"), "knight", "get_values is a copy")


func _test_resource() -> void:
	var user_values: UserValues = load("res://resources/user_values_example.tres")
	expect_equal(user_values.values["last_slot"], 2, "the example resource loads")
	expect(user_values.values.is_typed_key(), "values has typed keys")
	expect_equal(user_values.values.get_typed_key_builtin(), TYPE_STRING, "values has String keys")


func _test_save() -> void:
	UserValuesServer.set_value("high_score", 1200)
	expect_equal(UserValuesServer.save(), OK, "save returns OK")
	expect(FileAccess.file_exists(FILE_PATH), "save writes user://user_values.bin")
	expect(not FileAccess.file_exists(FILE_PATH + ".tmp"), "save leaves no temporary file")
	var file: FileAccess = FileAccess.open(FILE_PATH, FileAccess.READ)
	expect_equal(file.get_buffer(4).get_string_from_ascii(), "UVAL", "the file starts with UVAL")
	file.close()


func _cleanup() -> void:
	UserValuesServer.clear()
	UserValuesServer.save()
	DirAccess.remove_absolute(FILE_PATH)
