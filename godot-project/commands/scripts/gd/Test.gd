extends FeatureTest
## Full API test of the command server (Command, Commands, CommandServer, CommandResult). Same tests as scripts/cs/Test.cs.
## Prints no expected ERROR or WARNING: duplicate names and short value collisions are covered by the unit tests.

const RECORD: StringName = &"commands_test/record"
const HISTORY_PATH: String = "user://commands_test_history.txt"
const BENCH_COUNT: int = 2000

var _calls: Array[Dictionary] = []
var _outputs: Array = []
var _commands: Commands


func _run_tests() -> void:
	_test_defaults()
	_test_command_resource()
	_setup()
	_test_resolution()
	_test_examples()
	_test_quoting()
	_test_placeholders()
	_test_errors()
	_test_kinds()
	_test_help_and_completion()
	_test_history()
	_test_output_added()
	_test_index_follows_changes()
	_test_measure()
	_test_command_line()
	_test_command_console()
	_teardown()


func record(args: Dictionary) -> int:
	_calls.append(args)
	return args.size()


func _on_output_added(text: String, level: CommandServer.OutputLevel) -> void:
	_outputs.append([text, level])


func _column(column_name: StringName, type: Variant.Type, required: bool, default_value: Variant = null, hint: PropertyHint = PROPERTY_HINT_NONE, hint_string: String = "") -> DataTableColumn:
	var column: DataTableColumn = DataTableColumn.new()
	column.name = column_name
	column.type = type
	column.required = required
	column.default_value = default_value
	column.hint = hint
	column.hint_string = hint_string
	return column


func _command(domain: String, command_name: String, subcommand: String, columns: Array[DataTableColumn] = [], kind: Command.CommandKind = Command.KIND_GAMEPLAY, flags: int = 0) -> Command:
	var schema: DataTableSchema = DataTableSchema.new()
	schema.columns = columns
	var command: Command = Command.new()
	command.domain = domain
	command.name = command_name
	command.subcommand = subcommand
	command.kind = kind
	command.flags = flags
	command.call_name = RECORD
	command.parameters = schema
	return command


func _last_call() -> Dictionary:
	return _calls.back() if not _calls.is_empty() else {}


func _test_defaults() -> void:
	var kinds: int = Command.KIND_CHAT | Command.KIND_GAMEPLAY | Command.KIND_DEBUG
	expect_equal(CommandServer.enabled_kinds, kinds, "enabled_kinds defaults to CHAT | GAMEPLAY | DEBUG in a debug build")
	expect_equal(CommandServer.history_size, 100, "history_size defaults to 100")
	expect_equal(CommandServer.history_path, "user://command_history.txt", "history_path default")
	expect_equal(ProjectSettings.get_setting("application/commands/console"), false, "the console setting defaults to false")
	expect(CommandServer.is_console_available(), "the console is available in a debug build")
	expect_equal(Command.KIND_CHAT, 1, "KIND_CHAT is 1")
	expect_equal(Command.KIND_CHEAT, 16, "KIND_CHEAT is 16")
	expect_equal(Command.FLAG_SHORT_VALUES, 2, "FLAG_SHORT_VALUES is 2")


func _test_command_resource() -> void:
	var amount: DataTableColumn = _column(&"ItemAmount", TYPE_INT, false, 1, PROPERTY_HINT_RANGE, "1,99")
	var name_column: DataTableColumn = _column(&"ItemName", TYPE_STRING, true)
	var command: Command = _command("item", "slot", "set", [name_column, amount])
	expect_equal(command.get_full_name(), "item slot set", "get_full_name joins domain, name and subcommand")
	expect_equal(command.get_usage(), "/item slot set <ItemName: String> [ItemAmount: int = 1]", "get_usage lists required and optional columns")
	expect_equal(command.kind, Command.KIND_GAMEPLAY, "kind")
	var group: Commands = Commands.new()
	group.entries = [command]
	expect_equal(group.entries.size(), 1, "Commands.entries holds the command")


func _setup() -> void:
	CallableServer.register_callable(RECORD, record)
	TextInsertionServer.set_value(&"self", 17)
	CommandServer.history_path = ""
	CommandServer.clear_history()
	CommandServer.output_added.connect(_on_output_added)
	var item_name: DataTableColumn = _column(&"ItemName", TYPE_STRING, true)
	var item_amount: DataTableColumn = _column(&"ItemAmount", TYPE_INT, false, 1, PROPERTY_HINT_RANGE, "1,99")
	var target: DataTableColumn = _column(&"TargetInventory", TYPE_INT, false)
	var slot: DataTableColumn = _column(&"Slot", TYPE_INT, true)
	var emote: DataTableColumn = _column(&"Emote", TYPE_STRING, true, null, PROPERTY_HINT_ENUM, "Dance,Laugh,Wave")
	var list: Array[Command] = []
	list.append(_command("reload", "", ""))
	list.append(_command("emote", "", "", [emote, _column(&"Target", TYPE_INT, false)], Command.KIND_CHAT, Command.FLAG_SHORT_VALUES))
	list.append(_command("item", "", "", [_column(&"Query", TYPE_STRING, false, "all")]))
	list.append(_command("item", "add", "", [item_name, item_amount, target]))
	list.append(_command("item", "add all", "", [target]))
	list.append(_command("item", "slot", "set", [slot, item_name, item_amount, target]))
	list.append(_command("item", "slot", "clear", [slot]))
	list.append(_command("god", "", "", [], Command.KIND_CHEAT))
	list.append(_command("cheats", "", "enable", [], Command.KIND_API))
	list.append(_command("secret", "", "", [], Command.KIND_GAMEPLAY, Command.FLAG_HIDDEN))
	var broken: Command = _command("broken", "", "")
	broken.call_name = &"commands_test/not_registered"
	list.append(broken)
	_commands = Commands.new()
	_commands.entries = list
	CommandServer.add_commands(_commands)


func _teardown() -> void:
	CommandServer.remove_commands(_commands)
	CommandServer.output_added.disconnect(_on_output_added)
	CommandServer.enabled_kinds = Command.KIND_CHAT | Command.KIND_GAMEPLAY | Command.KIND_DEBUG
	CommandServer.history_path = "user://command_history.txt"
	TextInsertionServer.remove_value(&"self")
	CallableServer.unregister_all(self)


func _test_resolution() -> void:
	expect_equal(CommandServer.resolve("/reload").get_full_name(), "reload", "domain only")
	expect_equal(CommandServer.resolve("/item add torch").get_full_name(), "item add", "name")
	expect_equal(CommandServer.resolve("/item add all 3").get_full_name(), "item add all", "the longest name wins")
	expect_equal(CommandServer.resolve("/item slot set 1 torch").get_full_name(), "item slot set", "subcommand")
	expect_equal(CommandServer.resolve("/item sword").get_full_name(), "item", "default variant")
	expect_equal(CommandServer.resolve("/dance").get_full_name(), "emote", "short value")
	expect(CommandServer.resolve("/item slot") == null, "no default variant resolves to null")
	expect(CommandServer.resolve("/unknown") == null, "unknown domain resolves to null")


func _test_examples() -> void:
	_calls.clear()
	expect(CommandServer.run("/reload").ok, "/reload runs")
	var result: CommandResult = CommandServer.run("/item add torch 20 {self}")
	expect(result.ok, "/item add torch 20 {self} runs")
	expect_equal(result.value, 3, "the return value is the result value")
	expect_equal(_last_call(), {"ItemName": "torch", "ItemAmount": 20, "TargetInventory": 17}, "/item add passes typed values")
	expect(CommandServer.run("/item slot set 1 torch 20 {self}").ok, "/item slot set runs")
	expect_equal(_last_call(), {"Slot": 1, "ItemName": "torch", "ItemAmount": 20, "TargetInventory": 17}, "/item slot set passes typed values")
	expect(CommandServer.run("/item add torch").ok, "defaults fill missing words")
	expect_equal(_last_call(), {"ItemName": "torch", "ItemAmount": 1, "TargetInventory": 0}, "column default, else the empty value")
	expect(CommandServer.run("/emote dance").ok, "/emote dance runs")
	var long_form: Dictionary = _last_call()
	expect(CommandServer.run("/dance").ok, "/dance runs")
	expect_equal(_last_call(), long_form, "/dance equals /emote dance")
	expect_equal(long_form, {"Emote": "Dance", "Target": 0}, "enum names match case-insensitively")


func _test_quoting() -> void:
	expect(CommandServer.run("/item \"add\"").ok, "quoted name runs the default variant")
	expect_equal(_last_call(), {"Query": "add"}, "a quoted word is a value")
	expect(CommandServer.run("/item add \"torch with spaces\" 2").ok, "quoted value with spaces")
	expect_equal(_last_call().ItemName, "torch with spaces", "quotes keep spaces")


func _test_placeholders() -> void:
	expect(CommandServer.run("/item add torch 2 {self}").ok, "placeholder value")
	expect_equal(typeof(_last_call().TargetInventory), TYPE_INT, "{self} stays an int")
	expect(CommandServer.run("/item add torch 2 \"{self}0\"").ok, "text with a placeholder inside")
	expect_equal(_last_call().TargetInventory, 170, "mixed text converts to the column type")
	expect_equal(CommandServer.run("/item add torch 2 {nobody}").error, ERR_CANT_RESOLVE, "unknown placeholder")


func _test_errors() -> void:
	expect_equal(CommandServer.run("/unknown").error, ERR_DOES_NOT_EXIST, "unknown command")
	expect_equal(CommandServer.run("/item slot 1").error, ERR_DOES_NOT_EXIST, "missing subcommand")
	expect_equal(CommandServer.run("/item add \"torch").error, ERR_PARSE_ERROR, "missing closing quote")
	expect_equal(CommandServer.run("/item add").error, ERR_INVALID_PARAMETER, "missing required word")
	expect_equal(CommandServer.run("/item add torch 1 2 3").error, ERR_INVALID_PARAMETER, "too many words")
	var result: CommandResult = CommandServer.run("/item add torch many")
	expect_equal(result.error, ERR_INVALID_DATA, "conversion error")
	expect_equal(result.message, "ItemAmount expects int, got \"many\".", "the message names the column")
	expect_equal(CommandServer.run("/item add torch 500").error, ERR_PARAMETER_RANGE_ERROR, "range hint")
	expect_equal(CommandServer.run("/emote fly").error, ERR_PARAMETER_RANGE_ERROR, "enum hint")
	expect_equal(CommandServer.run("/god").error, ERR_UNAUTHORIZED, "CHEAT is not enabled")
	expect_equal(CommandServer.run("/broken").error, ERR_UNCONFIGURED, "no callable under call_name")
	expect(not CommandServer.run("/god").ok, "ok is false on error")


func _test_kinds() -> void:
	expect(CommandServer.run("/cheats enable").ok, "API runs from code")
	expect_equal(CommandServer.run("/cheats enable", true).error, ERR_UNAUTHORIZED, "API typed needs its bit")
	CommandServer.enabled_kinds = CommandServer.enabled_kinds | Command.KIND_API | Command.KIND_CHEAT
	expect(CommandServer.run("/cheats enable", true).ok, "API typed with its bit")
	expect(CommandServer.run("/god").ok, "CHEAT with its bit")
	CommandServer.enabled_kinds = Command.KIND_DEBUG
	expect_equal(CommandServer.run("/reload").error, ERR_UNAUTHORIZED, "GAMEPLAY disabled")
	expect_equal(CommandServer.run("/dance").error, ERR_UNAUTHORIZED, "CHAT disabled")
	CommandServer.enabled_kinds = Command.KIND_CHAT | Command.KIND_GAMEPLAY | Command.KIND_DEBUG


func _test_help_and_completion() -> void:
	var help: String = CommandServer.run("/help").value
	expect(help.contains("/item add <ItemName: String> [ItemAmount: int = 1] [TargetInventory: int]"), "/help lists the usage")
	expect(not help.contains("/secret"), "/help skips hidden commands")
	expect(not help.contains("/god"), "/help skips disabled kinds")
	expect(String(CommandServer.run("/help item").value).begins_with("/item"), "/help item lists one domain")
	expect_equal(CommandServer.complete("/it"), PackedStringArray(["item"]), "completes the domain")
	expect_equal(CommandServer.complete("/item "), PackedStringArray(["add", "slot"]), "completes names")
	expect_equal(CommandServer.complete("/item slot "), PackedStringArray(["clear", "set"]), "completes subcommands")
	expect_equal(CommandServer.complete("/emote L"), PackedStringArray(["Laugh"]), "completes enum values")
	expect(CommandServer.complete("/da").has("dance"), "completes short values")
	expect(CommandServer.complete("/item add torch 2 {se").has("{self}"), "completes placeholders")


func _test_history() -> void:
	CommandServer.clear_history()
	CommandServer.run("/reload", true)
	CommandServer.run("/reload")
	CommandServer.run("/item", true)
	CommandServer.run("/item", true)
	expect_equal(CommandServer.history, PackedStringArray(["/reload", "/item"]), "typed lines only, no repeats")
	CommandServer.history_size = 1
	expect_equal(CommandServer.history, PackedStringArray(["/item"]), "history_size drops old lines")
	CommandServer.history_size = 100
	CommandServer.history_path = HISTORY_PATH
	CommandServer.clear_history()
	CommandServer.run("/reload", true)
	CommandServer.history_path = ""
	CommandServer.history_path = HISTORY_PATH
	expect_equal(CommandServer.history, PackedStringArray(["/reload"]), "the history is loaded from history_path")
	CommandServer.history_path = ""
	DirAccess.remove_absolute(HISTORY_PATH)


func _lines_of_last_run() -> Array:
	var start: int = _outputs.find_custom(func(entry: Array) -> bool: return entry[1] == CommandServer.OUTPUT_COMMAND)
	return _outputs.slice(start)


func _test_output_added() -> void:
	_outputs.clear()
	CommandServer.run("/item add torch 2")
	var lines: Array = _lines_of_last_run()
	expect_equal(lines.size(), 2, "the line and the result are reported")
	expect_equal(lines[0], ["/item add torch 2", CommandServer.OUTPUT_COMMAND], "the line comes first")
	expect_equal(lines[1], ["3", CommandServer.OUTPUT_INFO], "then the result")
	_outputs.clear()
	CommandServer.run("/unknown")
	lines = _lines_of_last_run()
	expect_equal(lines[1], ["Unknown command \"/unknown\".", CommandServer.OUTPUT_ERROR], "errors are reported")


func _test_index_follows_changes() -> void:
	var reload: Command = CommandServer.resolve("/reload")
	reload.domain = "refresh"
	expect(CommandServer.resolve("/reload") == null, "the old domain is gone after a change")
	expect(CommandServer.resolve("/refresh") == reload, "the new domain resolves")
	reload.domain = "reload"


func _test_measure() -> void:
	CommandServer.output_added.disconnect(_on_output_added)
	var start: int = Time.get_ticks_usec()
	for _i: int in BENCH_COUNT:
		CommandServer.run("/item add torch 20 {self}")
	var run_us: float = float(Time.get_ticks_usec() - start) / BENCH_COUNT
	print("run /item add torch 20 {self}: expected < 20 us, measured ", snappedf(run_us, 0.01), " us")
	expect(run_us < 20.0, "run() below 20 us")
	CommandServer.output_added.connect(_on_output_added)


var _plain: Array[String] = []
var _executed: Array[CommandResult] = []


func _press(line: Control, keycode: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	line.grab_focus()
	get_viewport().push_input(event)


func _test_command_line() -> void:
	var line: CommandLine = CommandLine.new()
	add_child(line)
	line.executed.connect(func(result: CommandResult) -> void: _executed.append(result))
	line.text_submitted_plain.connect(func(text: String) -> void: _plain.append(text))
	expect_equal(line.command_prefix, "/", "command_prefix defaults to /")

	line.submit("/item add torch 2")
	expect_equal(_executed.size(), 1, "a prefixed line runs and emits executed")
	expect(_executed[0].ok, "the result is ok")
	line.submit("hello there")
	expect_equal(_executed.size(), 1, "a chat line does not run")
	expect_equal(_plain, ["hello there"] as Array[String], "a chat line emits text_submitted_plain")
	expect(line.submit("") == null, "an empty line does nothing")
	expect_equal(line.text, "", "submit clears the field")

	CommandServer.clear_history()
	line.submit("/reload")
	line.submit("/item sword")
	line.text = "draft"
	_press(line, KEY_UP)
	expect_equal(line.text, "/item sword", "Up shows the newest history line")
	_press(line, KEY_UP)
	expect_equal(line.text, "/reload", "Up again shows the older line")
	_press(line, KEY_DOWN)
	_press(line, KEY_DOWN)
	expect_equal(line.text, "draft", "Down past the newest line restores the draft")

	line.text = "/it"
	_press(line, KEY_TAB)
	expect_equal(line.text, "/item ", "Tab completes a domain")
	line.text = "/emote L"
	_press(line, KEY_TAB)
	expect_equal(line.text, "/emote Laugh ", "Tab completes an enum value")
	line.text = "/item add torch 2 {se"
	_press(line, KEY_TAB)
	expect_equal(line.text, "/item add torch 2 {self} ", "Tab completes a placeholder")
	line.text = "hello it"
	_press(line, KEY_TAB)
	expect_equal(line.text, "hello it", "Tab leaves chat text alone")

	line.command_prefix = "!"
	line.submit("!reload")
	expect_equal(_executed.size(), 4, "a custom prefix runs commands")
	line.free()
	_plain.clear()
	_executed.clear()


func _test_command_console() -> void:
	var console: CommandConsole = CommandConsole.new()
	console.size = Vector2(400, 300)
	add_child(console)
	expect(not console.is_open(), "a console starts closed")
	console.open()
	expect(console.is_open(), "open() opens it")
	expect(console.visible, "an open console is visible")
	console.toggle()
	expect(not console.is_open(), "toggle() closes it")
	expect_equal(console.max_lines, 500, "max_lines default")
	expect(console.touch_open_enabled, "touch_open_enabled default")
	expect(console.submit("/item add torch 2").ok, "submit() runs a command line")
	console.free()
