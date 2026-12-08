extends FeatureTest
## INI section tables (engine #728): every section prefix of an INI file is a table of its own.
## Same tests as scripts/cs/Test.cs.

const ROOT := "user://ini-section-tables/gd/"
const MASTER := "[Audiobus.Master]\n; master volume\nvolume_db = 0.0\nmuted=false\n; end of master\n\n"
const COMMENTED := "; audio settings\n" + MASTER + "; the music bus\n[Audiobus.Music]\nvolume_db=-6.0\n; music is loud\nmuted=true\n\n; the window\n[Window]\n; size\nwidth=1280\n"
const AUDIO := "; audio\n[Audiobus.Master]\nvolume_db=0.0\n\n[Audiobus.Music]\nvolume_db=-6.0\nmuted=true\n\n; the window\n[Window]\nwidth=1280\n"


func _run_tests() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	_test_example()
	_test_table_names()
	_test_one_section()
	_test_list()
	_test_write_one_table()
	_test_save_keeps_comments()
	DirAccess.remove_absolute(ROOT + "audio.ini")
	DirAccess.remove_absolute(ROOT + "items.ini")


func _write_audio() -> String:
	var path := ROOT + "audio.ini"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(AUDIO)
	file.close()
	return path


func _test_example() -> void:
	var path := _write_audio()
	var buses := DataTable.new()
	buses.table_name = &"Audiobus"
	expect_equal(buses.load(path), OK, "load() of the table Audiobus")
	expect_equal(buses.get_row_count(), 2, "Audiobus has the rows Master and Music")
	expect_equal(buses.get_key_column(), &"Key", "the section names are the String key column")
	expect_equal(buses.get_value("Music", &"volume_db"), -6.0, "get_value() by the section name")
	expect_equal(buses.get_value("Music", &"muted"), true, "a bool cell")


func _test_table_names() -> void:
	var path := _write_audio()
	var names := DataTable.get_file_table_names(path)
	expect_equal(names, PackedStringArray(["Audiobus", "Window"]), "get_file_table_names() in file order")
	var first := DataTable.new()
	expect_equal(first.load(path), OK, "load() without table_name")
	expect_equal(first.table_name, &"Audiobus", "an empty table_name reads the first table")
	var unknown := DataTable.new()
	unknown.table_name = &"Nothing"
	expect_equal(unknown.load(path), OK, "load() of a name that is no table")
	expect_equal(unknown.table_name, &"Audiobus", "a name that is no table reads the first table, like SQLite")


func _test_one_section() -> void:
	var path := _write_audio()
	var window := DataTable.new()
	window.table_name = &"Window"
	expect_equal(window.load(path), OK, "load() of the table Window")
	expect_equal(window.get_row_count(), 1, "a section without a separator is one row")
	expect_equal(window.find_column(&"Key"), -1, "the one row has no key column")
	expect_equal(window.get_cell(0, window.find_column(&"width")), 1280, "an int cell")


func _test_list() -> void:
	var path := ROOT + "items.ini"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[Items.0]\nname=\"Sword\"\n\n[Items.1]\nname=\"Shield\"\n")
	file.close()
	var items := DataTable.load_table(path)
	expect(items != null, "load_table() of a list")
	expect_equal(items.table_name, &"Items", "the prefix is the table name")
	expect_equal(items.find_column(&"Key"), -1, "numbered sections have no key column")
	expect_equal(items.get_cell(1, items.find_column(&"name")), "Shield", "the rows in their order")


func _test_write_one_table() -> void:
	var path := _write_audio()
	var buses := DataTable.new()
	buses.table_name = &"Audiobus"
	buses.load(path)
	buses.set_cell(0, buses.find_column(&"volume_db"), -3.0)
	expect_equal(buses.save(path), OK, "save() of one table into the file")
	var text := FileAccess.get_file_as_string(path)
	expect(text.begins_with("; audio\n[Audiobus.Master]\n"), "the comment above the table stays")
	expect(text.ends_with("\n\n; the window\n[Window]\nwidth=1280\n"), "the other table and its comment stay")
	expect_equal(DataTable.get_file_table_names(path), PackedStringArray(["Audiobus", "Window"]), "both tables are still in the file")
	var again := DataTable.new()
	again.table_name = &"Audiobus"
	again.load(path)
	expect_equal(again.get_value("Master", &"volume_db"), -3.0, "the written value reads back")


func _test_save_keeps_comments() -> void:
	var path := ROOT + "audio.ini"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(COMMENTED)
	file.close()
	var buses := DataTable.new()
	buses.table_name = &"Audiobus"
	buses.load(path)
	expect_equal(buses.save(path), OK, "save() without a change")
	expect_equal(FileAccess.get_file_as_string(path), COMMENTED, "an unchanged table keeps the file byte for byte")
	buses.set_cell(1, buses.find_column(&"volume_db"), -3.0)
	buses.set_cell(1, buses.find_column(&"muted"), false)
	buses.save(path)
	var expected := COMMENTED.replace("volume_db=-6.0", "volume_db=-3.0").replace("muted=true", "muted=false")
	expect_equal(FileAccess.get_file_as_string(path), expected, "changed values change their lines only, the comments inside the table stay")
	buses.add_row({"Key": "Sfx", "volume_db": -1.0})
	buses.save(path)
	expected = expected.replace("muted=false\n\n; the window", "muted=false\n\n[Audiobus.Sfx]\nvolume_db=-1.0\n\n; the window")
	expect_equal(FileAccess.get_file_as_string(path), expected, "a new row adds its section only")
	buses.remove_rows(0)
	buses.save(path)
	expected = expected.replace(MASTER, "")
	expect_equal(FileAccess.get_file_as_string(path), expected, "a removed row takes its section, the other comments stay")
