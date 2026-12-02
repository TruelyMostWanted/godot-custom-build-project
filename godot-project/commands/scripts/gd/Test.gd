extends FeatureTest
## Full API test of CommandConsole (CommandServer, CommandResult, the availability setting). Same tests as scripts/cs/Test.cs.
## Prints no expected ERROR: duplicate names and bad parameter lists are covered by the unit tests.

const SETTING: String = "application/commands/availability"
const BENCH_COUNT: int = 2000

var _outputs: Array = []
var _console_events: Array = []


func _run_tests() -> void:
	_test_defaults()
	_test_method_info()
	_test_execute_errors()
	_test_override_and_lambdas()
	_test_cheats_and_hidden()
	_test_freed_object()
	_test_history()
	_test_output_added()
	await _test_console_control()
	_test_console_unavailable()
	_test_command_line()
	_test_availability()
	_test_measure()


func give_item(item: String, count: int = 1) -> String:
	return "%d x %s" % [count, item]


func bench(a: int, b: float, c: bool) -> float:
	return a + b if c else b


func _command_names(commands: Array[Command]) -> PackedStringArray:
	var names: PackedStringArray = []
	for command: Command in commands:
		names.append(command.name)
	return names


func _record(text: String, level: CommandServer.OutputLevel) -> void:
	_outputs.append([text, level])


func _test_defaults() -> void:
	expect(CommandServer.is_available(), "available in a debug build by default")
	expect_equal(ProjectSettings.get_setting(SETTING), CommandServer.AVAILABILITY_DEBUG_ONLY, "availability defaults to DEBUG_ONLY")
	expect_equal(CommandServer.history_size, 100, "history_size defaults to 100")
	expect(not CommandServer.cheats_enabled, "cheats are disabled by default")
	expect_equal(Command.COMMAND_CHEAT, 1, "COMMAND_CHEAT is 1")
	expect_equal(Command.COMMAND_HIDDEN, 2, "COMMAND_HIDDEN is 2")


func _test_method_info() -> void:
	var command: Command = CommandServer.add_command("give", give_item, "Give an item")
	expect(command != null, "add_command returns the Command")
	expect_equal(command.name, "give", "Command.name")
	expect(command.callable == Callable(give_item), "Command.callable")
	expect_equal(command.flags, 0, "Command.flags is 0 by default")
	expect(CommandServer.has_command("give"), "has_command is true after add_command")
	expect(CommandServer.get_command("give") == command, "get_command returns the same Command")
	expect(CommandServer.get_command("missing") == null, "get_command is null for an unknown name")
	expect_equal(command.description, "Give an item", "Command.description")
	expect_equal(command.parameters.size(), 2, "two parameters from the method info")
	expect_equal(command.parameters[1].type, TYPE_INT, "count is an int")
	expect_equal(command.parameters[1].default, 1, "count has the GDScript default 1")
	expect_equal(command.usage, "give <item: String> [count: int = 1]", "usage text")
	var result: CommandResult = CommandServer.execute("give potion 5")
	expect(result.ok, "execute succeeds")
	expect_equal(result.error, OK, "error is OK")
	expect_equal(result.value, "5 x potion", "value is the return value")
	expect_equal(result.message, "", "message is empty on success")
	expect_equal(CommandServer.execute("give \"red potion\"").value, "1 x red potion", "quoted token and default value")


func _test_execute_errors() -> void:
	var result: CommandResult = CommandServer.execute("give potion five")
	expect_equal(result.error, ERR_INVALID_PARAMETER, "a wrong type fails")
	expect(result.message.contains("count"), "the message names the parameter")
	expect_equal(CommandServer.execute("give").error, ERR_INVALID_PARAMETER, "a missing parameter fails")
	expect_equal(CommandServer.execute("give a 1 extra").error, ERR_INVALID_PARAMETER, "an extra token fails")
	expect_equal(CommandServer.execute("nothing").error, ERR_DOES_NOT_EXIST, "an unknown command fails")
	expect_equal(CommandServer.execute("give \"open").error, ERR_PARSE_ERROR, "an open quote fails")
	var empty: CommandResult = CommandServer.execute("   ")
	expect(empty.ok, "an empty line is OK")
	expect_equal(empty.value, null, "an empty line has no value")


func _test_override_and_lambdas() -> void:
	var parameters: Array = [{"name": "to", "type": TYPE_VECTOR3}, {"name": "run", "type": TYPE_BOOL, "default": false, "hint": "Run instead of walk"}]
	var move: Callable = func(to: Vector3, run: bool) -> String: return "%s %s" % [to, run]
	expect(CommandServer.add_command("move", move, "Move", 0, parameters) != null, "add_command with a parameters override")
	expect_equal(CommandServer.execute("move 1,2,3 on").value, "(1.0, 2.0, 3.0) true", "Vector3 and bool tokens")
	expect_equal(CommandServer.execute("move 4,5,6").value, "(4.0, 5.0, 6.0) false", "override default")
	expect_equal(CommandServer.get_command("move").parameters[1].hint, "Run instead of walk", "hint is kept")
	var join: Callable = func(a, b): return a + b
	expect(CommandServer.add_command("join", join) != null, "add_command with an untyped lambda")
	expect_equal(CommandServer.execute("join 1 2").value, "12", "lambda tokens are Strings")
	expect_equal(CommandServer.execute("join 1").error, ERR_INVALID_PARAMETER, "lambda argument count is checked")
	CommandServer.remove_command("move")
	CommandServer.remove_command("join")


func _test_cheats_and_hidden() -> void:
	CommandServer.add_command("god", give_item.bind(1), "God mode", Command.COMMAND_CHEAT)
	CommandServer.add_command("secret", give_item, "", Command.COMMAND_HIDDEN)
	expect_equal(CommandServer.execute("god x").error, ERR_UNAUTHORIZED, "a cheat fails while cheats are disabled")
	expect_equal(CommandServer.complete("g"), PackedStringArray(["give"]), "complete hides cheats while disabled")
	CommandServer.cheats_enabled = true
	expect_equal(CommandServer.execute("god x").value, "1 x x", "a cheat runs while cheats are enabled")
	expect_equal(CommandServer.complete("g"), PackedStringArray(["give", "god"]), "complete lists cheats while enabled")
	CommandServer.cheats_enabled = false
	expect(not _command_names(CommandServer.get_commands()).has("secret"), "get_commands hides hidden commands")
	expect(_command_names(CommandServer.get_commands(true)).has("secret"), "get_commands(true) lists hidden commands")
	expect_equal(CommandServer.get_command("god").flags, Command.COMMAND_CHEAT, "Command.flags of a cheat")
	expect(CommandServer.complete("s").is_empty(), "complete hides hidden commands")
	expect(CommandServer.execute("secret a").ok, "a hidden command runs")
	expect(CommandServer.complete("give ").is_empty(), "complete is empty after a space")
	expect(CommandServer.remove_command("god"), "remove_command returns true")
	expect(not CommandServer.remove_command("god"), "remove_command returns false for an unknown name")
	CommandServer.remove_command("secret")


func _test_freed_object() -> void:
	var helper: Node = Node.new()
	CommandServer.add_command("rename", Callable(helper, "set_name"))
	expect(CommandServer.has_command("rename"), "command of a live object")
	helper.free()
	expect(not CommandServer.has_command("rename"), "command drops with its freed object")
	expect(CommandServer.add_command("rename", give_item) != null, "the name is free again")
	CommandServer.remove_command("rename")


func _test_history() -> void:
	CommandServer.clear_history()
	CommandServer.history_size = 2
	CommandServer.execute("give a")
	CommandServer.execute("give b")
	CommandServer.execute("give b")
	CommandServer.execute("give c")
	expect_equal(CommandServer.history, PackedStringArray(["give b", "give c"]), "history keeps the last lines without repeats")
	expect_equal(CommandServer.get_history().size(), 2, "get_history matches history")
	CommandServer.history_size = 100
	CommandServer.clear_history()
	expect(CommandServer.history.is_empty(), "clear_history empties the history")


func _test_output_added() -> void:
	_outputs.clear()
	CommandServer.output_added.connect(_record)
	CommandServer.execute("give potion 2")
	expect_equal(_outputs, [["give potion 2", CommandServer.OUTPUT_COMMAND], ["2 x potion", CommandServer.OUTPUT_INFO]], "line and result")
	_outputs.clear()
	# The PASS lines printed since the last execute() are log output and come first.
	CommandServer.execute("nothing")
	var line_index: int = _outputs.find(["nothing", CommandServer.OUTPUT_COMMAND])
	expect(line_index >= 0, "the line is reported after the queued log")
	expect_equal(_outputs.size() - line_index, 2, "line and error come last")
	expect_equal(_outputs[-1][1], CommandServer.OUTPUT_ERROR, "the error has OUTPUT_ERROR")
	CommandServer.output_added.disconnect(_record)


func _on_console_opened() -> void:
	_console_events.append("opened")


func _on_console_closed() -> void:
	_console_events.append("closed")


func _test_console_control() -> void:  # Async: input events are delivered with the next frame.
	var console: CommandConsole = CommandConsole.new()
	console.size = Vector2(400, 300)
	add_child(console)
	expect_equal(console.max_lines, 500, "max_lines defaults to 500")
	expect(console.touch_open_enabled, "touch_open_enabled defaults to true")
	expect_equal(console.open_action, &"", "open_action defaults to empty")
	expect(not console.visible and not console.is_open(), "a console starts closed")
	_console_events.clear()
	console.opened.connect(_on_console_opened)
	console.closed.connect(_on_console_closed)
	console.open()
	expect(console.is_open() and console.visible, "open() shows the console")
	console.submit("give potion 3")
	expect_equal(CommandServer.history[-1], "give potion 3", "submit runs the line through CommandServer")
	console.toggle()
	expect(not console.is_open(), "toggle() closes an open console")
	console.toggle()
	expect(console.is_open(), "toggle() opens a closed console")
	console.close()
	expect_equal(_console_events, ["opened", "closed", "opened", "closed"], "opened and closed are emitted once per change")
	console.max_lines = 0
	expect_equal(console.max_lines, 1, "max_lines is at least 1")
	console.clear()
	InputMap.add_action("check_console_toggle")
	console.open_action = &"check_console_toggle"
	var press: InputEventAction = InputEventAction.new()
	press.action = "check_console_toggle"
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	expect(console.is_open(), "the open action opens the console")
	var press_again: InputEventAction = InputEventAction.new()
	press_again.action = "check_console_toggle"
	press_again.pressed = true
	Input.parse_input_event(press_again)
	await get_tree().process_frame
	expect(not console.is_open(), "the open action closes the console")
	InputMap.erase_action("check_console_toggle")
	console.free()
	CommandServer.clear_history()


func _test_command_line() -> void:
	var line: CommandLine = CommandLine.new()
	add_child(line)
	var values: Array = []
	line.executed.connect(func(result: CommandResult) -> void: values.append(result.value))
	var result: CommandResult = line.submit("give potion 4")
	expect(result.ok, "CommandLine.submit returns the CommandResult")
	expect_equal(values, ["4 x potion"], "executed carries the result")
	expect(line.text.is_empty(), "submit clears the line")
	line.free()


func _test_console_unavailable() -> void:
	ProjectSettings.set_setting(SETTING, CommandServer.AVAILABILITY_NEVER)
	var console: CommandConsole = CommandConsole.new()
	add_child(console)
	console.open()
	expect(not console.is_open() and not console.visible, "a console stays hidden while the server is unavailable")
	console.show()
	expect(not console.visible, "showing it by hand is undone")
	console.free()
	ProjectSettings.set_setting(SETTING, CommandServer.AVAILABILITY_DEBUG_ONLY)


func _test_availability() -> void:
	ProjectSettings.set_setting(SETTING, CommandServer.AVAILABILITY_NEVER)
	expect(not CommandServer.is_available(), "NEVER makes the console unavailable")
	expect_equal(CommandServer.execute("give a").error, ERR_UNAVAILABLE, "execute fails while unavailable")
	ProjectSettings.set_setting(SETTING, CommandServer.AVAILABILITY_ALWAYS)
	expect(CommandServer.is_available(), "ALWAYS makes the console available")
	ProjectSettings.set_setting(SETTING, CommandServer.AVAILABILITY_DEBUG_ONLY)
	CommandServer.clear_history()


func _test_measure() -> void:
	CommandServer.add_command("bench", bench)
	var start: int = Time.get_ticks_usec()
	for _i: int in BENCH_COUNT:
		CommandServer.execute("bench 1 2.5 true")
	var average_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / BENCH_COUNT
	print("execute() with 3 parameters: expected < 0.05 ms, measured ", snappedf(average_ms, 0.0001), " ms")
	expect(average_ms < 0.05, "execute() with 3 parameters below 0.05 ms")
	expect_equal(CommandServer.execute("bench 1 2.5 true").value, 3.5, "bench result")
	CommandServer.remove_command("bench")
	CommandServer.remove_command("give")
	CommandServer.clear_history()
