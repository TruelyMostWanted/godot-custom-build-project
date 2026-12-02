extends FeatureTest
## Full API test of Console (ConsoleServer, ConsoleResult, the availability setting). Same tests as scripts/cs/Test.cs.
## Prints no expected ERROR: duplicate names and bad parameter lists are covered by the unit tests.

const SETTING: String = "application/console/availability"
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
	_test_availability()
	_test_measure()


func give_item(item: String, count: int = 1) -> String:
	return "%d x %s" % [count, item]


func bench(a: int, b: float, c: bool) -> float:
	return a + b if c else b


func _record(text: String, level: ConsoleServer.OutputLevel) -> void:
	_outputs.append([text, level])


func _test_defaults() -> void:
	expect(ConsoleServer.is_available(), "available in a debug build by default")
	expect_equal(ProjectSettings.get_setting(SETTING), ConsoleServer.AVAILABILITY_DEBUG_ONLY, "availability defaults to DEBUG_ONLY")
	expect_equal(ConsoleServer.history_size, 100, "history_size defaults to 100")
	expect(not ConsoleServer.cheats_enabled, "cheats are disabled by default")
	expect_equal(ConsoleServer.COMMAND_CHEAT, 1, "COMMAND_CHEAT is 1")
	expect_equal(ConsoleServer.COMMAND_HIDDEN, 2, "COMMAND_HIDDEN is 2")


func _test_method_info() -> void:
	expect_equal(ConsoleServer.add_command("give", give_item, "Give an item"), OK, "add_command returns OK")
	expect(ConsoleServer.has_command("give"), "has_command is true after add_command")
	var info: Dictionary = ConsoleServer.get_command_info("give")
	expect_equal(info.description, "Give an item", "get_command_info has the description")
	expect_equal(info.parameters.size(), 2, "two parameters from the method info")
	expect_equal(info.parameters[1].type, TYPE_INT, "count is an int")
	expect_equal(info.parameters[1].default, 1, "count has the GDScript default 1")
	expect_equal(info.usage, "give <item: String> [count: int = 1]", "usage text")
	var result: ConsoleResult = ConsoleServer.execute("give potion 5")
	expect(result.ok, "execute succeeds")
	expect_equal(result.error, OK, "error is OK")
	expect_equal(result.value, "5 x potion", "value is the return value")
	expect_equal(result.message, "", "message is empty on success")
	expect_equal(ConsoleServer.execute("give \"red potion\"").value, "1 x red potion", "quoted token and default value")


func _test_execute_errors() -> void:
	var result: ConsoleResult = ConsoleServer.execute("give potion five")
	expect_equal(result.error, ERR_INVALID_PARAMETER, "a wrong type fails")
	expect(result.message.contains("count"), "the message names the parameter")
	expect_equal(ConsoleServer.execute("give").error, ERR_INVALID_PARAMETER, "a missing parameter fails")
	expect_equal(ConsoleServer.execute("give a 1 extra").error, ERR_INVALID_PARAMETER, "an extra token fails")
	expect_equal(ConsoleServer.execute("nothing").error, ERR_DOES_NOT_EXIST, "an unknown command fails")
	expect_equal(ConsoleServer.execute("give \"open").error, ERR_PARSE_ERROR, "an open quote fails")
	var empty: ConsoleResult = ConsoleServer.execute("   ")
	expect(empty.ok, "an empty line is OK")
	expect_equal(empty.value, null, "an empty line has no value")


func _test_override_and_lambdas() -> void:
	var parameters: Array = [{"name": "to", "type": TYPE_VECTOR3}, {"name": "run", "type": TYPE_BOOL, "default": false, "hint": "Run instead of walk"}]
	var move: Callable = func(to: Vector3, run: bool) -> String: return "%s %s" % [to, run]
	expect_equal(ConsoleServer.add_command("move", move, "Move", 0, parameters), OK, "add_command with a parameters override")
	expect_equal(ConsoleServer.execute("move 1,2,3 on").value, "(1.0, 2.0, 3.0) true", "Vector3 and bool tokens")
	expect_equal(ConsoleServer.execute("move 4,5,6").value, "(4.0, 5.0, 6.0) false", "override default")
	expect_equal(ConsoleServer.get_command_info("move").parameters[1].hint, "Run instead of walk", "hint is kept")
	var join: Callable = func(a, b): return a + b
	expect_equal(ConsoleServer.add_command("join", join), OK, "add_command with an untyped lambda")
	expect_equal(ConsoleServer.execute("join 1 2").value, "12", "lambda tokens are Strings")
	expect_equal(ConsoleServer.execute("join 1").error, ERR_INVALID_PARAMETER, "lambda argument count is checked")
	ConsoleServer.remove_command("move")
	ConsoleServer.remove_command("join")


func _test_cheats_and_hidden() -> void:
	ConsoleServer.add_command("god", give_item.bind(1), "God mode", ConsoleServer.COMMAND_CHEAT)
	ConsoleServer.add_command("secret", give_item, "", ConsoleServer.COMMAND_HIDDEN)
	expect_equal(ConsoleServer.execute("god x").error, ERR_UNAUTHORIZED, "a cheat fails while cheats are disabled")
	expect_equal(ConsoleServer.complete("g"), PackedStringArray(["give"]), "complete hides cheats while disabled")
	ConsoleServer.cheats_enabled = true
	expect_equal(ConsoleServer.execute("god x").value, "1 x x", "a cheat runs while cheats are enabled")
	expect_equal(ConsoleServer.complete("g"), PackedStringArray(["give", "god"]), "complete lists cheats while enabled")
	ConsoleServer.cheats_enabled = false
	expect(not ConsoleServer.get_commands().has("secret"), "get_commands hides hidden commands")
	expect(ConsoleServer.get_commands(true).has("secret"), "get_commands(true) lists hidden commands")
	expect(ConsoleServer.complete("s").is_empty(), "complete hides hidden commands")
	expect(ConsoleServer.execute("secret a").ok, "a hidden command runs")
	expect(ConsoleServer.complete("give ").is_empty(), "complete is empty after a space")
	expect(ConsoleServer.remove_command("god"), "remove_command returns true")
	expect(not ConsoleServer.remove_command("god"), "remove_command returns false for an unknown name")
	ConsoleServer.remove_command("secret")


func _test_freed_object() -> void:
	var helper: Node = Node.new()
	ConsoleServer.add_command("rename", Callable(helper, "set_name"))
	expect(ConsoleServer.has_command("rename"), "command of a live object")
	helper.free()
	expect(not ConsoleServer.has_command("rename"), "command drops with its freed object")
	expect_equal(ConsoleServer.add_command("rename", give_item), OK, "the name is free again")
	ConsoleServer.remove_command("rename")


func _test_history() -> void:
	ConsoleServer.clear_history()
	ConsoleServer.history_size = 2
	ConsoleServer.execute("give a")
	ConsoleServer.execute("give b")
	ConsoleServer.execute("give b")
	ConsoleServer.execute("give c")
	expect_equal(ConsoleServer.history, PackedStringArray(["give b", "give c"]), "history keeps the last lines without repeats")
	expect_equal(ConsoleServer.get_history().size(), 2, "get_history matches history")
	ConsoleServer.history_size = 100
	ConsoleServer.clear_history()
	expect(ConsoleServer.history.is_empty(), "clear_history empties the history")


func _test_output_added() -> void:
	_outputs.clear()
	ConsoleServer.output_added.connect(_record)
	ConsoleServer.execute("give potion 2")
	expect_equal(_outputs, [["give potion 2", ConsoleServer.OUTPUT_COMMAND], ["2 x potion", ConsoleServer.OUTPUT_INFO]], "line and result")
	_outputs.clear()
	# The PASS lines printed since the last execute() are log output and come first.
	ConsoleServer.execute("nothing")
	var line_index: int = _outputs.find(["nothing", ConsoleServer.OUTPUT_COMMAND])
	expect(line_index >= 0, "the line is reported after the queued log")
	expect_equal(_outputs.size() - line_index, 2, "line and error come last")
	expect_equal(_outputs[-1][1], ConsoleServer.OUTPUT_ERROR, "the error has OUTPUT_ERROR")
	ConsoleServer.output_added.disconnect(_record)


func _on_console_opened() -> void:
	_console_events.append("opened")


func _on_console_closed() -> void:
	_console_events.append("closed")


func _test_console_control() -> void:  # Async: input events are delivered with the next frame.
	var console: Console = Console.new()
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
	expect_equal(ConsoleServer.history[-1], "give potion 3", "submit runs the line through ConsoleServer")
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
	ConsoleServer.clear_history()


func _test_console_unavailable() -> void:
	ProjectSettings.set_setting(SETTING, ConsoleServer.AVAILABILITY_NEVER)
	var console: Console = Console.new()
	add_child(console)
	console.open()
	expect(not console.is_open() and not console.visible, "a console stays hidden while the server is unavailable")
	console.show()
	expect(not console.visible, "showing it by hand is undone")
	console.free()
	ProjectSettings.set_setting(SETTING, ConsoleServer.AVAILABILITY_DEBUG_ONLY)


func _test_availability() -> void:
	ProjectSettings.set_setting(SETTING, ConsoleServer.AVAILABILITY_NEVER)
	expect(not ConsoleServer.is_available(), "NEVER makes the console unavailable")
	expect_equal(ConsoleServer.execute("give a").error, ERR_UNAVAILABLE, "execute fails while unavailable")
	ProjectSettings.set_setting(SETTING, ConsoleServer.AVAILABILITY_ALWAYS)
	expect(ConsoleServer.is_available(), "ALWAYS makes the console available")
	ProjectSettings.set_setting(SETTING, ConsoleServer.AVAILABILITY_DEBUG_ONLY)
	ConsoleServer.clear_history()


func _test_measure() -> void:
	ConsoleServer.add_command("bench", bench)
	var start: int = Time.get_ticks_usec()
	for _i: int in BENCH_COUNT:
		ConsoleServer.execute("bench 1 2.5 true")
	var average_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / BENCH_COUNT
	print("execute() with 3 parameters: expected < 0.05 ms, measured ", snappedf(average_ms, 0.0001), " ms")
	expect(average_ms < 0.05, "execute() with 3 parameters below 0.05 ms")
	expect_equal(ConsoleServer.execute("bench 1 2.5 true").value, 3.5, "bench result")
	ConsoleServer.remove_command("bench")
	ConsoleServer.remove_command("give")
	ConsoleServer.clear_history()
