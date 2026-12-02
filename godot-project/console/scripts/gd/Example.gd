extends Node
## Minimal example of Console: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Console


func _ready() -> void:
	ConsoleServer.output_added.connect(_on_output_added)
	ConsoleServer.add_command("give", give_item, "Give an item")
	ConsoleServer.add_command("god", set_god_mode, "Toggle god mode", ConsoleServer.COMMAND_CHEAT)
	var result: ConsoleResult = ConsoleServer.execute("give potion 5")
	print("give returned: ", result.value)
	result = ConsoleServer.execute("give potion five")
	print("give failed: ", error_string(result.error), ", ", result.message)
	result = ConsoleServer.execute("god on")
	print("god without cheats: ", error_string(result.error))
	ConsoleServer.cheats_enabled = true
	ConsoleServer.execute("god on")
	print("completion of 'g': ", ConsoleServer.complete("g"))
	print("usage: ", ConsoleServer.get_command_info("give").usage)
	print("history: ", ConsoleServer.history)
	var console: Console = Console.new()
	console.size = Vector2(480, 240)
	add_child(console)
	console.opened.connect(func() -> void: print("console opened"))
	console.open()
	console.submit("give potion 7")
	console.close()
	console.queue_free()
	ConsoleServer.cheats_enabled = false
	ConsoleServer.remove_command("give")
	ConsoleServer.remove_command("god")
	ConsoleServer.output_added.disconnect(_on_output_added)
	get_tree().quit()


func give_item(item: String, count: int = 1) -> String:
	return "%d x %s" % [count, item]


func set_god_mode(enabled: bool) -> void:
	print("god mode: ", enabled)


func _on_output_added(text: String, level: ConsoleServer.OutputLevel) -> void:
	print("  console [", level, "] ", text)
