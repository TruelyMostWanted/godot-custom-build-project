extends FeatureTest
## Full API test of CFG: values, parse and parse errors, kept text, files, the extension rule, the class tree and TextFile.
## Same tests as scripts/cs/Test.cs.

const ROOT := "user://cfg/gd/"
const SAMPLE := "; audio settings\nvolume=0.8\nmuted=true\nname=\"Forest\"\n"
const NOTE := "[a]\n; kept\nx=1\n"


func _run_tests() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	_test_values()
	_test_parse()
	_test_parse_errors()
	_test_kept_text()
	_test_files()
	_test_classes()
	_test_text_file()
	_cleanup()


func _test_values() -> void:
	var cfg := CFG.new()
	cfg.set_value("volume", 0.8)
	cfg.set_value("muted", true)
	cfg.set_value("name", "Forest")
	expect_equal(cfg.get_value("volume", 1.0), 0.8, "set_value() and get_value() of a float")
	expect_equal(cfg.get_value("language", "en"), "en", "get_value() returns the default of a missing key")
	expect(cfg.has_key("muted"), "has_key() of a set key")
	expect(not cfg.has_key("language"), "has_key() of a missing key")
	expect_equal(cfg.get_keys().size(), 3, "get_keys() has 3 keys")
	expect_equal(cfg.data["name"], "Forest", "data holds the values")
	expect(cfg.erase_key("muted"), "erase_key() of a set key")
	expect(not cfg.has_key("muted"), "erase_key() removes the key")
	expect_equal(cfg.get_keys().size(), 2, "get_keys() after erase_key()")


func _test_parse() -> void:
	var cfg := CFG.new()
	expect_equal(cfg.parse(SAMPLE), OK, "parse() of a file with ; comments")
	expect_equal(cfg.get_value("volume"), 0.8, "parse(): a float")
	expect_equal(cfg.get_value("muted"), true, "parse(): a bool")
	expect_equal(cfg.get_value("name"), "Forest", "parse(): a quoted String")
	expect_equal(cfg.get_keys().size(), 3, "parse(): 3 keys")


func _test_parse_errors() -> void:
	var cfg := CFG.new()
	expect_equal(cfg.parse("volume=0.8\n[audio]\nmuted=false\n"), ERR_PARSE_ERROR, "a [section] line fails")
	expect_equal(cfg.get_error_line(), 2, "error line of the [section] line")
	expect(cfg.get_error_message() != "", "the error message is set")


func _test_kept_text() -> void:
	var cfg := CFG.new()
	expect_equal(cfg.parse(SAMPLE, true), OK, "parse() with keep_text")
	expect_equal(cfg.get_text(), SAMPLE, "get_text() keeps the ; comments until the data changes")
	cfg.set_value("volume", 0.5)
	expect(cfg.get_text() != SAMPLE, "set_value() changes the text")
	expect_equal(cfg.get_text(), cfg.encode_to_text(), "after set_value() the text is encoded from the data")


func _test_files() -> void:
	var path := ROOT + "settings.cfg"
	var cfg := CFG.new()
	cfg.set_value("volume", 0.8)
	cfg.set_value("name", "Forest")
	expect_equal(cfg.save(path), OK, "save() to .cfg")
	var loaded := CFG.new()
	expect_equal(loaded.load(path), OK, "load() of the .cfg")
	expect_equal(loaded.get_value("name"), "Forest", "load() reads the saved value")
	expect_equal(ResourceSaver.save(cfg, ROOT + "settings.tres"), ERR_FILE_UNRECOGNIZED, "ResourceSaver.save() to .tres fails")
	expect_equal(ResourceSaver.save(cfg, ROOT + "settings.txt"), ERR_FILE_UNRECOGNIZED, "ResourceSaver.save() to .txt fails")
	expect_equal(ResourceSaver.save(cfg, path), OK, "ResourceSaver.save() to .cfg")


func _test_classes() -> void:
	expect(not ClassDB.can_instantiate("TextDataFile"), "TextDataFile is abstract")
	expect(ClassDB.is_parent_class("TextFile", "Resource"), "TextFile is a Resource")
	expect(ClassDB.is_parent_class("TextDataFile", "TextFile"), "TextDataFile is a TextFile")
	expect(ClassDB.is_parent_class("CFG", "TextDataFile"), "CFG is a TextDataFile")
	expect(ClassDB.is_parent_class("CFG", "TextFile"), "CFG is a TextFile")
	expect(ClassDB.is_parent_class("JSON", "TextFile"), "JSON is a TextFile")
	expect(not ClassDB.is_parent_class("ConfigFile", "TextFile"), "ConfigFile is outside the tree")
	expect_equal(CFG.new().get_recognized_extensions(), PackedStringArray(["cfg"]), "CFG extension is cfg")


func _test_text_file() -> void:
	var text_file := TextFile.new()
	expect(not text_file.has_text(), "has_text() of a new TextFile is false")
	expect_equal(text_file.get_error_message(), "", "get_error_message() of a new TextFile is empty")
	expect_equal(text_file.get_error_line(), 0, "get_error_line() of a new TextFile is 0")
	text_file.set_text(NOTE)
	expect(text_file.has_text(), "has_text() after set_text()")
	expect_equal(text_file.get_text(), NOTE, "get_text() returns the set text")
	var path := ROOT + "note.txt"
	expect_equal(text_file.save(path), OK, "TextFile save() to .txt")
	var loaded := TextFile.new()
	expect_equal(loaded.load(path), OK, "TextFile load() of the .txt")
	expect_equal(loaded.get_text(), NOTE, "save() and load() round trip the text")


func _cleanup() -> void:
	for file_name: String in ["settings.cfg", "settings.txt", "settings.tres", "note.txt"]:
		DirAccess.remove_absolute(ROOT + file_name)
