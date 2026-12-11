extends FeatureTest
## Full API test of SQLite (SQLiteDatabase, SQLiteStatement, SQLiteColumn). Same tests as scripts/cs/Test.cs.

const DB_PATH := "user://sqlite_test.db"
const TABLE_DB := "user://sqlite_table_checks.db"
const SHIPPED_DB := "res://resources/items.db"
const MISSING_DB := "user://sqlite_test_missing.db"
const NEW_RES_DB := "res://resources/new.db"
const ODD_TABLE := "odd \"name"
const SCHEMA_SQL := """
CREATE TABLE items (id INTEGER PRIMARY KEY, name VARCHAR(40) NOT NULL DEFAULT 'none', weight DOUBLE, price DECIMAL(10,2));
CREATE TABLE "odd ""name" (a TEXT, b INT, PRIMARY KEY (b, a));
CREATE VIEW heavy AS SELECT id FROM items;
CREATE VIRTUAL TABLE notes USING fts5(body);
INSERT INTO items (name) VALUES ('a'), ('b');
"""

var _db := SQLiteDatabase.new()


func _run_tests() -> void:
	_remove_db()
	_test_open_and_close()
	_test_execute()
	_test_query()
	_test_statement_bind()
	_test_statement_read()
	_test_transactions()
	_test_errors()
	_test_open_modes()
	_test_shipped_database()
	_test_schema()
	_test_resource_file()
	_test_save_formats()
	_remove_db()
	_test_save_extensions()
	_test_options()
	_test_table_round_trip()
	_test_table_errors()
	_test_old_table_and_layout()
	await _test_table_requests()
	_remove_table_db()


func _remove_db() -> void:
	for suffix: String in ["", "-journal"]:
		DirAccess.remove_absolute(DB_PATH + suffix)


func _test_open_and_close() -> void:
	expect(not _db.is_open(), "a new database is not open")
	expect_equal(_db.execute("SELECT 1;"), ERR_UNCONFIGURED, "execute on a closed database returns ERR_UNCONFIGURED")
	expect_equal(_db.open(DB_PATH), OK, "open creates the database in user://")
	expect(_db.is_open(), "is_open is true after open")
	expect_equal(_db.get_database_path(), DB_PATH, "get_database_path returns the path")
	expect_equal(_db.get_open_mode(), SQLiteDatabase.OPEN_MODE_CREATE, "the default open mode is read-write-create")
	expect(FileAccess.file_exists(DB_PATH), "the database file exists")


func _test_execute() -> void:
	expect_equal(_db.execute("CREATE TABLE t (id INTEGER PRIMARY KEY, name TEXT, score REAL, data BLOB, note TEXT);"), OK, "CREATE TABLE")
	expect_equal(_db.execute("INSERT INTO t (name, score, data, note) VALUES (?, ?, ?, ?);", ["Ada", 2.5, PackedByteArray([1, 2, 3]), null]), OK, "INSERT with Array parameters")
	expect_equal(_db.get_changes(), 1, "get_changes after INSERT")
	expect_equal(_db.get_last_insert_rowid(), 1, "get_last_insert_rowid is 1")
	expect_equal(_db.execute("INSERT INTO t (name, score) VALUES (:name, :score);", { "name": "Bob", "score": 7 }), OK, "INSERT with Dictionary parameters")
	expect_equal(_db.get_last_insert_rowid(), 2, "get_last_insert_rowid is 2")
	expect_equal(_db.execute("INSERT INTO t (name) VALUES ($n);", { "n": "Cy" }), OK, "INSERT with a $name parameter")


func _test_query() -> void:
	var rows: Array = _db.query("SELECT id, name, score, data, note FROM t ORDER BY id;")
	expect_equal(rows.size(), 3, "query returns 3 rows")
	var first: Dictionary = rows[0]
	expect_equal(first["id"], 1, "an INTEGER column is an int")
	expect_equal(first["name"], "Ada", "a TEXT column is a String")
	expect_equal(first["score"], 2.5, "a REAL column is a float")
	expect_equal(first["data"], PackedByteArray([1, 2, 3]), "a BLOB column is a PackedByteArray")
	expect(first["note"] == null, "a NULL column is null")
	var named: Array = _db.query("SELECT name FROM t WHERE score > :min;", { "min": 5 })
	expect_equal(named.size(), 1, "query with a named parameter filters")
	var none: Array = _db.query("SELECT name FROM t WHERE id = ?;", [99])
	expect_equal(none.size(), 0, "query without a match is empty")


func _test_statement_bind() -> void:
	var insert: SQLiteStatement = _db.prepare("INSERT INTO t (name, score, data, note) VALUES (?1, ?2, ?3, ?4);")
	expect(insert != null, "prepare returns a statement")
	expect_equal(insert.get_bind_parameter_count(), 4, "get_bind_parameter_count")
	expect_equal(insert.bind_text(1, "Dee"), OK, "bind_text")
	expect_equal(insert.bind_float(2, 1.5), OK, "bind_float")
	expect_equal(insert.bind_blob(3, PackedByteArray([9, 8])), OK, "bind_blob")
	expect_equal(insert.bind_null(4), OK, "bind_null")
	expect_equal(insert.step(), SQLiteStatement.STEP_RESULT_DONE, "step of an INSERT is done")
	expect_equal(insert.reset(), OK, "reset")
	expect_equal(insert.bind_text(1, "Eve"), OK, "bind again after reset")
	expect_equal(insert.bind_int(2, 4), OK, "bind_int")
	expect_equal(insert.bind_value(3, PackedByteArray()), OK, "bind_value with a blob")
	expect_equal(insert.bind_value(4, "x"), OK, "bind_value with a String")
	expect_equal(insert.step(), SQLiteStatement.STEP_RESULT_DONE, "the second INSERT is done")
	expect_equal(insert.bind_int(9, 1), ERR_INVALID_PARAMETER, "bind with an index out of range fails")
	expect_equal(insert.clear_bindings(), OK, "clear_bindings")
	var named: SQLiteStatement = _db.prepare("SELECT 1 WHERE :id = 1;")
	expect_equal(named.get_bind_parameter_index(":id"), 1, "get_bind_parameter_index")
	expect_equal(named.get_sql(), "SELECT 1 WHERE :id = 1;", "get_sql")
	var invalid: SQLiteStatement = _db.prepare("SELEC")
	expect(invalid == null, "prepare of invalid SQL returns null")
	expect_equal(_db.get_last_error(), ERR_QUERY_FAILED, "a prepare failure sets the last error")


func _test_statement_read() -> void:
	var select: SQLiteStatement = _db.prepare("SELECT id, name, score, data, note FROM t WHERE name = ?;")
	expect_equal(select.bind_text(1, "Dee"), OK, "bind_text on a SELECT")
	expect_equal(select.get_column_count(), 5, "get_column_count")
	expect_equal(select.get_column_name(1), "name", "get_column_name")
	expect_equal(select.step(), SQLiteStatement.STEP_RESULT_ROW, "step returns a row")
	expect_equal(select.get_column_type(0), SQLiteStatement.COLUMN_TYPE_INTEGER, "column type integer")
	expect_equal(select.get_column_type(1), SQLiteStatement.COLUMN_TYPE_TEXT, "column type text")
	expect_equal(select.get_column_type(2), SQLiteStatement.COLUMN_TYPE_FLOAT, "column type float")
	expect_equal(select.get_column_type(3), SQLiteStatement.COLUMN_TYPE_BLOB, "column type blob")
	expect_equal(select.get_column_type(4), SQLiteStatement.COLUMN_TYPE_NULL, "column type null")
	expect_equal(select.get_column_int(0), 4, "get_column_int")
	expect_equal(select.get_column_text(1), "Dee", "get_column_text")
	expect_equal(select.get_column_float(2), 1.5, "get_column_float")
	expect_equal(select.get_column_blob(3), PackedByteArray([9, 8]), "get_column_blob")
	expect(select.get_column_value(4) == null, "get_column_value of NULL is null")
	var row: Dictionary = select.get_row()
	expect_equal(row["name"], "Dee", "get_row")
	expect_equal(select.step(), SQLiteStatement.STEP_RESULT_DONE, "step is done after the last row")
	expect_equal(select.reset(), OK, "reset after the statement finished")
	expect_equal(select.step(), SQLiteStatement.STEP_RESULT_ROW, "reset runs the statement again")
	expect_equal(select.reset(), OK, "reset in the middle of a run")
	expect_equal(select.bind_values(["Eve"]), OK, "bind_values with an Array")
	expect_equal(select.step(), SQLiteStatement.STEP_RESULT_ROW, "a row for the new binding")
	expect_equal(select.get_column_text(1), "Eve", "the bound text is read back")
	var broken: SQLiteStatement = _db.prepare("SELECT no_such_column FROM t;")
	expect(broken == null, "prepare of SQL with an unknown column returns null")
	var error_step: SQLiteStatement = _db.prepare("SELECT abs(-9223372036854775808);")
	expect_equal(error_step.step(), SQLiteStatement.STEP_RESULT_ERROR, "step reports STEP_RESULT_ERROR for a failing statement")


func _test_transactions() -> void:
	expect(not _db.is_in_transaction(), "there is no transaction at first")
	expect_equal(_db.begin_transaction(), OK, "begin_transaction")
	expect(_db.is_in_transaction(), "is_in_transaction while active")
	_db.execute("INSERT INTO t (name) VALUES ('rolled back');")
	expect_equal(_db.rollback(), OK, "rollback")
	expect(not _db.is_in_transaction(), "there is no transaction after rollback")
	expect_equal(_db.query("SELECT id FROM t WHERE name = 'rolled back';").size(), 0, "rollback discards the row")
	expect_equal(_db.begin_transaction(), OK, "begin_transaction again")
	_db.execute("INSERT INTO t (name) VALUES ('kept');")
	expect_equal(_db.commit(), OK, "commit")
	expect(not _db.is_in_transaction(), "there is no transaction after commit")
	expect_equal(_db.query("SELECT id FROM t WHERE name = 'kept';").size(), 1, "commit keeps the row")
	expect_equal(_db.commit(), ERR_QUERY_FAILED, "commit without a transaction fails")
	expect_equal(_db.rollback(), ERR_QUERY_FAILED, "rollback without a transaction fails")


func _test_errors() -> void:
	expect_equal(_db.execute("SELEC 1;"), ERR_QUERY_FAILED, "a syntax error returns ERR_QUERY_FAILED")
	expect_equal(_db.get_last_error(), ERR_QUERY_FAILED, "get_last_error after a syntax error")
	expect(_db.get_last_error_message().contains("syntax error"), "the error message names the syntax error")
	expect_equal(_db.query("SELEC 1;").size(), 0, "query of invalid SQL returns an empty array")
	expect_equal(_db.execute("INSERT INTO t (name, score) VALUES (?, ?);", ["only one"]), ERR_INVALID_PARAMETER, "missing parameters return ERR_INVALID_PARAMETER")
	expect_equal(_db.execute("INSERT INTO t (name) VALUES (?);", [Vector2(1, 2)]), ERR_INVALID_PARAMETER, "an unsupported parameter type returns ERR_INVALID_PARAMETER")
	expect_equal(_db.execute("SELECT 1;"), OK, "a successful call clears the error")
	expect_equal(_db.get_last_error_message(), "", "the message is empty after success")
	_db.close()
	expect(not _db.is_open(), "close closes the database")


func _test_open_modes() -> void:
	expect_equal(_db.open(DB_PATH, SQLiteDatabase.OPEN_MODE_READ_WRITE), OK, "reopen with OPEN_MODE_READ_WRITE")
	expect_equal(_db.query("SELECT id FROM t;").size(), 6, "the committed rows are persistent")
	_db.close()
	expect_equal(_db.open(DB_PATH, SQLiteDatabase.OPEN_MODE_READ_ONLY), OK, "open read-only")
	expect_equal(_db.get_open_mode(), SQLiteDatabase.OPEN_MODE_READ_ONLY, "get_open_mode is read-only")
	expect_equal(_db.query("SELECT id FROM t;").size(), 6, "a read-only database can be queried")
	expect_equal(_db.execute("INSERT INTO t (name) VALUES ('no');"), ERR_FILE_NO_PERMISSION, "INSERT on a read-only database returns ERR_FILE_NO_PERMISSION")
	_db.close()
	var missing := SQLiteDatabase.new()
	expect_equal(missing.open(MISSING_DB, SQLiteDatabase.OPEN_MODE_READ_ONLY), ERR_FILE_NOT_FOUND, "a missing file in read-only mode returns ERR_FILE_NOT_FOUND")
	expect_equal(missing.open(MISSING_DB, SQLiteDatabase.OPEN_MODE_READ_WRITE), ERR_FILE_NOT_FOUND, "a missing file in read-write mode returns ERR_FILE_NOT_FOUND")
	expect_equal(_db.open(NEW_RES_DB), ERR_FILE_NO_PERMISSION, "a writable open on res:// returns ERR_FILE_NO_PERMISSION")
	_remove_db()


func _test_shipped_database() -> void:
	var shipped := SQLiteDatabase.new()
	expect_equal(shipped.open(SHIPPED_DB, SQLiteDatabase.OPEN_MODE_READ_ONLY), OK, "open the database in res:// read-only")
	var count: Array = shipped.query("SELECT COUNT(*) AS n FROM items;")
	expect_equal(count[0]["n"], 3, "the shipped database has 3 rows")
	var names: Array = []
	for row: Dictionary in shipped.query("SELECT name FROM items ORDER BY id;"):
		names.append(row["name"])
	expect_equal(names, ["sword", "shield", "potion"], "the shipped rows are read in order")
	expect_equal(shipped.execute("DELETE FROM items;"), ERR_FILE_NO_PERMISSION, "writing to the shipped database is refused")
	shipped.close()
	expect_equal(DirAccess.copy_absolute(SHIPPED_DB, DB_PATH), OK, "copy_absolute copies the database to user://")
	expect_equal(shipped.open(DB_PATH), OK, "open the copy")
	expect_equal(shipped.execute("INSERT INTO items (name) VALUES (?);", ["bow"]), OK, "the copy is writable")
	expect_equal(shipped.query("SELECT id FROM items;").size(), 4, "the copy has 4 rows")
	shipped.close()
	_remove_db()


func _test_schema() -> void:
	expect_equal(_db.open(DB_PATH), OK, "open a database for the schema tests")
	expect_equal(_db.get_table_names(), PackedStringArray(), "an empty database has no tables")
	expect_equal(_db.execute(SCHEMA_SQL), OK, "create tables, a view and a virtual table")
	var names: PackedStringArray = PackedStringArray(["items", "notes", ODD_TABLE])
	expect_equal(_db.get_table_names(), names, "get_table_names lists tables and virtual tables by name, without views and shadow tables")
	expect(_db.has_table("ITEMS"), "has_table ignores case")
	expect(_db.has_table(ODD_TABLE), "has_table with a quote in the name")
	expect(not _db.has_table("heavy"), "a view is not a table")
	expect(not _db.has_table("notes_data"), "FTS5 shadow tables are hidden")
	var columns: Array[SQLiteColumn] = _db.get_columns("items")
	expect_equal(columns.size(), 4, "get_columns returns every column")
	expect_equal(columns[0].name, "id", "SQLiteColumn.name")
	expect_equal(columns[0].primary_key_index, 1, "INTEGER PRIMARY KEY is key column 1")
	expect_equal(columns[0].affinity, SQLiteColumn.AFFINITY_INTEGER, "INTEGER has INTEGER affinity")
	expect_equal(columns[1].declared_type, "VARCHAR(40)", "SQLiteColumn.declared_type is as written")
	expect(columns[1].not_null, "SQLiteColumn.not_null")
	expect_equal(columns[1].default_value, "'none'", "SQLiteColumn.default_value is SQL text")
	expect_equal(columns[1].primary_key_index, 0, "a column outside the key has index 0")
	expect_equal(columns[1].affinity, SQLiteColumn.AFFINITY_TEXT, "VARCHAR has TEXT affinity")
	expect_equal(columns[2].affinity, SQLiteColumn.AFFINITY_REAL, "DOUBLE has REAL affinity")
	expect_equal(columns[2].default_value, "", "no default is an empty string")
	expect_equal(columns[3].affinity, SQLiteColumn.AFFINITY_NUMERIC, "DECIMAL has NUMERIC affinity")
	var blob_table: Array[SQLiteColumn] = _db.get_columns("notes")
	expect_equal(blob_table[0].affinity, SQLiteColumn.AFFINITY_BLOB, "a column without a type has BLOB affinity")
	var odd: Array[SQLiteColumn] = _db.get_columns(ODD_TABLE)
	expect_equal([odd[0].primary_key_index, odd[1].primary_key_index], [2, 1], "composite key positions")
	expect_equal(_db.get_column_names("items"), PackedStringArray(["id", "name", "weight", "price"]), "get_column_names")
	expect_equal(_db.get_column_count("items"), 4, "get_column_count")
	expect_equal(_db.get_row_count("items"), 2, "get_row_count")
	expect_equal(_db.get_row_count("Items"), 2, "get_row_count ignores case")
	expect_equal(_db.get_row_count(ODD_TABLE), 0, "get_row_count of a quoted name")
	var layout := _db.get_table_layout("items")
	expect_equal(layout.columns.size(), 4, "get_table_layout has one column per table column")
	expect_equal(layout.get_column("id").value_type, TYPE_INT, "INTEGER is TYPE_INT")
	expect_equal(layout.get_column("name").value_type, TYPE_STRING, "VARCHAR is TYPE_STRING")
	expect_equal(layout.get_column("weight").value_type, TYPE_FLOAT, "DOUBLE is TYPE_FLOAT")
	expect_equal(layout.get_column("price").value_type, TYPE_NIL, "DECIMAL has no type")
	expect_equal(_db.get_table_layout("notes").get_column("body").value_type, TYPE_NIL, "a column without a type has no type")
	expect_equal(_db.get_row_count("missing"), -1, "get_row_count of an unknown table is -1")
	expect_equal(_db.get_last_error(), ERR_DOES_NOT_EXIST, "an unknown table sets ERR_DOES_NOT_EXIST")
	expect(_db.get_columns("missing").is_empty(), "get_columns of an unknown table is empty")
	expect(_db.get_table_layout("missing") == null, "get_table_layout of an unknown table is null")
	expect_equal(_db.get_column_count("missing"), -1, "get_column_count of an unknown table is -1")
	expect_equal(_db.get_row_count("items\"; DROP TABLE items; --"), -1, "a name with SQL in it is just an unknown table")
	expect(_db.has_table("items"), "the table is still there")
	_db.close()
	_remove_db()


func _test_resource_file() -> void:
	var loaded: SQLiteDatabase = load(SHIPPED_DB)
	expect(not loaded.is_open(), "a loaded database is not open yet")
	expect_equal(loaded.resource_path, SHIPPED_DB, "resource_path is the file")
	expect_equal(loaded.open(), OK, "open without a path opens the loaded file")
	expect_equal(loaded.get_open_mode(), SQLiteDatabase.OPEN_MODE_READ_ONLY, "a file in res:// opens read-only")
	expect_equal(loaded.get_database_path(), SHIPPED_DB, "get_database_path of the loaded file")
	expect_equal(loaded.get_table_names(), PackedStringArray(["items"]), "the tables of the shipped database")
	expect_equal(loaded.get_row_count("items"), 3, "the rows of the shipped database")
	loaded.close()
	var empty := SQLiteDatabase.new()
	expect_equal(empty.open(), ERR_INVALID_PARAMETER, "open without a path needs a loaded file")


func _test_save_formats() -> void:
	var database := SQLiteDatabase.new()
	var extensions := ResourceSaver.get_recognized_extensions(database)
	expect(extensions.has("db"), "the save dialog offers .db")
	expect(extensions.has("sqlite"), "the save dialog offers .sqlite")
	expect(extensions.has("sqlite3"), "the save dialog offers .sqlite3")
	expect(not extensions.has("tres"), "the save dialog does not offer .tres")
	expect(not extensions.has("res"), "the save dialog does not offer .res")
	var tres_path := "user://sqlite_save_format.tres"
	expect(ResourceSaver.save(database, tres_path) != OK, "saving as .tres is refused")
	expect(not FileAccess.file_exists(tres_path), "no .tres file is written")
	var new_path := "user://sqlite_save_format.db"
	expect_equal(ResourceSaver.save(database, new_path), OK, "saving as .db creates the database file")
	expect(FileAccess.file_exists(new_path), "the new database file exists")
	var created: SQLiteDatabase = load(new_path)
	expect_equal(created.open(new_path), OK, "the new database file opens")
	expect_equal(created.execute("CREATE TABLE t (id INTEGER);"), OK, "a table can be created in the new database")
	created.close()
	DirAccess.remove_absolute(new_path)


# The save dialog offers only the database extensions (#752).
func _test_save_extensions() -> void:
	var extensions: PackedStringArray = ResourceSaver.get_recognized_extensions(SQLiteDatabase.new())
	for extension: String in ["db", "sqlite", "sqlite3", "db3"]:
		expect(extension in extensions, "SQLiteDatabase offers .%s" % extension)
	expect(not "tres" in extensions, "SQLiteDatabase offers no .tres")
	expect(not "res" in extensions, "SQLiteDatabase offers no .res")


func _remove_table_db() -> void:
	for suffix: String in ["", "-journal", "-wal", "-shm"]:
		DirAccess.remove_absolute(TABLE_DB + suffix)


func _items() -> Array[SqliteItem]:
	var items: Array[SqliteItem] = []
	for entry: Array in [["sword", 120, 1], ["shield", 80, 0], ["bow", 60, 0]]:
		var item := SqliteItem.new()
		item.id = entry[0]
		item.price = entry[1]
		item.kind = entry[2]
		item.tags = PackedStringArray(["melee", "metal"])
		item.data = PackedByteArray([0, 1, 254, 255])
		if item.id == "sword":
			for i in 2:
				var objective := SqliteObjective.new()
				objective.label = "sword-%d" % i
				objective.done = i == 0
				item.objectives.append(objective)
		items.append(item)
	return items


func _item_type() -> Array[SqliteItem]:
	var proto: Array[SqliteItem] = []
	return proto


func _keyed(key: String) -> SQLiteOptions:
	var options := SQLiteOptions.new()
	options.key = key
	return options


func _open_table_db() -> SQLiteDatabase:
	_remove_table_db()
	var db := SQLiteDatabase.new()
	expect_equal(db.open(TABLE_DB), OK, "the table database opens")
	return db


func _declared(db: SQLiteDatabase, table: String, column_name: String) -> String:
	for column: SQLiteColumn in db.get_columns(table):
		if column.name == column_name:
			return column.declared_type
	return "<missing>"


func _test_options() -> void:
	var options := SQLiteOptions.new()
	expect_equal(options.key, "", "SQLiteOptions.key is empty by default")
	expect_equal(options.build_on_worker, false, "SQLiteOptions.build_on_worker is false by default")
	options.key = "id"
	options.build_on_worker = true
	expect_equal(options.key, "id", "SQLiteOptions.key is set")
	expect_equal(options.build_on_worker, true, "SQLiteOptions.build_on_worker is set")
	var mapping := DataMapperOptions.new()
	options.mapping = mapping
	expect(options.mapping == mapping, "SQLiteOptions.mapping is set")
	expect(SQLiteOptions.create_from_project_settings() is SQLiteOptions, "create_from_project_settings returns SQLiteOptions")
	var saved := "user://sqlite_options_check.tres"
	expect_equal(ResourceSaver.save(options, saved), OK, "SQLiteOptions saves as a .tres")
	var loaded: SQLiteOptions = load(saved)
	expect_equal(loaded.key, "id", "SQLiteOptions.key survives a .tres")
	DirAccess.remove_absolute(saved)


func _test_table_round_trip() -> void:
	var db := _open_table_db()
	expect_equal(SQLiteSerializer.serialize_to_table(db, "items", _items(), _keyed("id")), OK, "serialize_to_table writes a typed array")
	expect_equal(db.get_row_count("items"), 3, "one row per item")
	expect_equal(db.get_row_count("items.objectives"), 2, "a list of objects is the inner table items.objectives")
	expect_equal(_declared(db, "items", "id"), "TEXT", "the key is TEXT")
	expect_equal(_declared(db, "items", "price"), "INTEGER", "an int is INTEGER")
	expect_equal(_declared(db, "items", "ratio"), "REAL", "a float is REAL")
	expect_equal(_declared(db, "items", "data"), "BLOB", "bytes are BLOB")
	expect(_declared(db, "items", "grid_size.x").begins_with("INTEGER"), "a value with parts is one column per part")
	expect(_declared(db, "items", "tags").begins_with("TEXT"), "a list of text is TEXT")
	for table: String in db.get_table_names():
		for column: SQLiteColumn in db.get_columns(table):
			expect(not column.name.begins_with("$"), "no type marker column in %s" % table)
	var target: Array[SqliteItem] = []
	expect_equal(SQLiteDeserializer.deserialize_table_into(db, "items", target, _keyed("id")), OK, "deserialize_table_into fills a typed array")
	expect_equal(target.size(), 3, "three items are read")
	expect_equal(target[0].id, "sword", "the order is the insertion order")
	expect_equal(target[0].price, 120, "an int reads back")
	expect_equal(target[0].ratio, 0.5, "a float reads back")
	expect_equal(target[0].active, true, "a bool reads back")
	expect_equal(target[0].kind, SqliteItem.Kind.COMMON, "an enum reads back")
	expect_equal(target[1].id, "shield", "the second item")
	expect_equal(target[0].tint.to_html(), Color(1, 0, 0).to_html(), "a color reads back")
	expect_equal(target[0].grid_size, Vector2i(2, 1), "a value with parts reads back")
	expect_equal(target[0].tags, PackedStringArray(["melee", "metal"]), "a list of text reads back")
	expect_equal(target[0].data, PackedByteArray([0, 1, 254, 255]), "bytes read back")
	expect_equal(target[0].objectives.size(), 2, "the inner list reads back")
	expect_equal(target[0].objectives[1].label, "sword-1", "an inner element reads back")
	expect_equal(target[0].objectives[0].done, true, "an inner bool reads back")
	expect_equal(target[1].objectives.size(), 0, "an item without an inner list reads an empty list")
	var typed: Variant = SQLiteDeserializer.deserialize_table(db, "items", _item_type(), _keyed("id"))
	expect(typed is Array, "deserialize_table with a type reads an array")
	var plain: Variant = SQLiteDeserializer.deserialize_table(db, "items", null, _keyed("id"))
	expect(plain is Array and plain[0] is Dictionary, "deserialize_table without a type reads dictionaries")
	expect_equal(SQLiteSerializer.serialize_to_table(db, "plain", _items()), OK, "serialize_to_table without a key")
	var plain_target: Array[SqliteItem] = []
	expect_equal(SQLiteDeserializer.deserialize_table_into(db, "plain", plain_target), OK, "a table without a key reads back")
	expect_equal(plain_target[0].objectives.size(), 2, "the hidden row number links the inner rows")
	var one := _items()[0]
	expect_equal(SQLiteSerializer.serialize_to_table(db, "one", one, _keyed("id")), OK, "one object alone is a one-row table")
	expect_equal(SQLiteDeserializer.deserialize_table(db, "one", SqliteItem, _keyed("id")).id, "sword", "one object reads back")
	var empty: Array[SqliteItem] = []
	expect_equal(SQLiteSerializer.serialize_to_table(db, "empty", empty, _keyed("id")), OK, "an empty list creates the table")
	expect(db.has_table("empty"), "the empty table exists")
	expect(SQLiteSerializer.try_serialize_to_table(db, "tried", _items(), _keyed("id")).is_ok(), "try_serialize_to_table returns an ok result")
	var tried_target: Array[SqliteItem] = []
	expect(SQLiteDeserializer.try_deserialize_table_into(db, "tried", tried_target, _keyed("id")).is_ok(), "try_deserialize_table_into returns an ok result")
	var tried := SQLiteDeserializer.try_deserialize_table(db, "tried", _item_type(), _keyed("id"))
	expect(tried.is_ok(), "try_deserialize_table returns an ok result")
	expect_equal(tried.get_value().size(), 3, "the result holds the items")
	expect_equal(SQLiteSerializer.serialize_to_table(db, "items", _items(), _keyed("id")), OK, "writing an existing table replaces it")
	expect_equal(db.get_row_count("items"), 3, "a replaced table has no duplicate rows")
	db.begin_transaction()
	expect_equal(SQLiteSerializer.serialize_to_table(db, "inner", _items(), _keyed("id")), OK, "a write inside a transaction of the caller")
	expect(db.is_in_transaction(), "the transaction of the caller stays open")
	db.rollback()
	expect(not db.has_table("inner"), "a rolled back write leaves no table")
	db.close()


func _test_table_errors() -> void:
	var db := _open_table_db()
	expect_equal(SQLiteSerializer.try_serialize_to_table(null, "items", _items()).get_error(), ERR_UNCONFIGURED, "no database is ERR_UNCONFIGURED")
	expect_equal(SQLiteSerializer.try_serialize_to_table(db, "", _items()).get_error(), ERR_INVALID_PARAMETER, "an empty table name is refused")
	expect_equal(SQLiteSerializer.try_serialize_to_table(db, "a.b", _items()).get_error(), ERR_INVALID_PARAMETER, "a dot in the table name is refused")
	expect_equal(SQLiteSerializer.try_serialize_to_table(db, "sqlite_items", _items()).get_error(), ERR_INVALID_PARAMETER, "a name with the sqlite_ prefix is refused")
	var target: Array[SqliteItem] = []
	expect_equal(SQLiteDeserializer.try_deserialize_table_into(db, "missing", target).get_error(), ERR_FILE_NOT_FOUND, "a missing table is ERR_FILE_NOT_FOUND")
	expect_equal(SQLiteSerializer.serialize_to_table(db, "items", _items(), _keyed("id")), OK, "a keyed table is written")
	var path := db.get_database_path()
	db.close()
	expect_equal(db.open(path, SQLiteDatabase.OPEN_MODE_READ_ONLY), OK, "the database opens read-only")
	expect_equal(SQLiteSerializer.try_serialize_to_table(db, "items", _items()).get_error(), ERR_FILE_CANT_WRITE, "a read-only database is ERR_FILE_CANT_WRITE")
	db.close()


func _test_old_table_and_layout() -> void:
	var db := _open_table_db()
	db.execute("CREATE TABLE \"old\" (\"label\" TEXT PRIMARY KEY, \"done\" BOOLEAN) WITHOUT ROWID;")
	db.execute("INSERT INTO \"old\" VALUES ('b', 1), ('a', 0);")
	var plain: Array = SQLiteDeserializer.deserialize_table(db, "old", null)
	expect_equal(plain.size(), 2, "a 0.3.2 table reads two rows")
	expect_equal(plain[0].label, "a", "a WITHOUT ROWID table is read in key order")
	expect_equal(typeof(plain[1].done), TYPE_BOOL, "a BOOLEAN column reads as bool")
	var target: Array[SqliteObjective] = []
	expect_equal(SQLiteDeserializer.deserialize_table_into(db, "old", target), OK, "a 0.3.2 table fills a typed array")
	expect_equal(target[1].label, "b", "the typed element has the label")
	expect_equal(target[1].done, true, "the typed element has the bool")
	SQLiteSerializer.serialize_to_table(db, "items", _items(), _keyed("id"))
	var layout := db.get_table_layout("items")
	expect(layout != null, "get_table_layout returns a DataLayout")
	expect(layout.columns.size() >= 8, "the layout has the columns of the table")
	db.close()


func _test_table_requests() -> void:
	var db := _open_table_db()
	var save := SQLiteSerializer.request_serialize_to_table(db, "items", _items(), _keyed("id"))
	expect_equal(db.execute("SELECT 1;"), ERR_BUSY, "a held database is busy")
	await save.finished
	expect(save.get_result().is_ok(), "request_serialize_to_table writes the table")
	expect_equal(db.execute("SELECT 1;"), OK, "the database is free after the request")
	expect_equal(db.get_row_count("items"), 3, "the table has three rows")
	var target: Array[SqliteItem] = []
	var load_request := SQLiteDeserializer.request_deserialize_table_into(db, "items", target, _keyed("id"))
	await load_request.finished
	expect(load_request.get_result().is_ok(), "request_deserialize_table_into reads the table")
	expect_equal(target.size(), 3, "the target is filled on the main thread")
	db.close()
