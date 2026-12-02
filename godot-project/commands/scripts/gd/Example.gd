extends Node
## Minimal example of CommandConsole: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Commands


func _ready() -> void:
	CommandServer.output_added.connect(_on_output_added)
	CommandServer.add_command("give", give_item, "Give an item")
	CommandServer.add_command("god", set_god_mode, "Toggle god mode", Command.COMMAND_CHEAT)
	var result: CommandResult = CommandServer.execute("give potion 5")
	print("give returned: ", result.value)
	result = CommandServer.execute("give potion five")
	print("give failed: ", error_string(result.error), ", ", result.message)
	result = CommandServer.execute("god on")
	print("god without cheats: ", error_string(result.error))
	CommandServer.cheats_enabled = true
	CommandServer.execute("god on")
	print("completion of 'g': ", CommandServer.complete("g"))
	print("usage: ", CommandServer.get_command("give").usage)
	print("history: ", CommandServer.history)
	var console: CommandConsole = CommandConsole.new()
	console.size = Vector2(480, 240)
	add_child(console)
	console.opened.connect(func() -> void: print("console opened"))
	console.open()
	console.submit("give potion 7")
	console.close()
	console.queue_free()
	CommandServer.cheats_enabled = false
	CommandServer.remove_command("give")
	CommandServer.remove_command("god")
	CommandServer.output_added.disconnect(_on_output_added)
	get_tree().quit()


func give_item(item: String, count: int = 1) -> String:
	return "%d x %s" % [count, item]


func set_god_mode(enabled: bool) -> void:
	print("god mode: ", enabled)


func _on_output_added(text: String, level: CommandServer.OutputLevel) -> void:
	print("  console [", level, "] ", text)
