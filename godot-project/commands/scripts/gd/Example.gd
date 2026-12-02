extends Node
## Minimal example of the command server: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Commands

const PLAYER_ID: int = 17

var commands: Commands = preload("res://commands/resources/example_commands.tres")


func _ready() -> void:
	CallableServer.register_callable(&"commands_example/reload", reload)
	CallableServer.register_callable(&"commands_example/emote", emote)
	CallableServer.register_callable(&"commands_example/item_add", add_item)
	CallableServer.register_callable(&"commands_example/item_slot_set", set_slot)
	TextInsertionServer.register_provider(&"self", get_player_id)
	CommandServer.add_commands(commands)

	var result: CommandResult = CommandServer.run("/reload")
	print("/reload: ", result.value)
	result = CommandServer.run("/emote dance")
	print("/emote dance: ", result.value)
	result = CommandServer.run("/dance")
	print("/dance: ", result.value)
	result = CommandServer.run("/item add torch 20 {self}")
	print("/item add: ", result.value)
	result = CommandServer.run("/item slot set 1 torch 20 {self}")
	print("/item slot set: ", result.value)
	result = CommandServer.run("/item add torch 500")
	print("failed: ", error_string(result.error), ", ", result.message)
	print("usage: ", CommandServer.resolve("/item add").get_usage())
	print("completion of '/item ': ", CommandServer.complete("/item "))
	print("help:\n", CommandServer.run("/help item").value)

	var line: CommandLine = CommandLine.new()
	line.executed.connect(func(command_result: CommandResult) -> void: print("line ran: ", command_result.value))
	line.text_submitted_plain.connect(func(text: String) -> void: print("chat: ", text))
	add_child(line)
	line.submit("/item add torch 20 {self}")
	line.submit("hello everyone")

	var console: CommandConsole = CommandConsole.new()
	console.open_action = &"ui_text_completion_query"
	console.touch_open_enabled = true
	add_child(console)
	console.open()
	console.submit("/help item")
	print("console open: ", console.is_open())

	CommandServer.remove_commands(commands)
	TextInsertionServer.unregister_provider(&"self")
	CallableServer.unregister_all(self)
	get_tree().quit()


func get_player_id() -> int:
	return PLAYER_ID


func reload(_args: Dictionary) -> String:
	return "renderer reloaded"


func emote(args: Dictionary) -> String:
	return "you %s" % args.Emote.to_lower()


func add_item(args: Dictionary) -> String:
	return "%d x %s into inventory %d" % [args.ItemAmount, args.ItemName, args.TargetInventory]


func set_slot(args: Dictionary) -> String:
	return "slot %d: %d x %s of inventory %d" % [args.Slot, args.ItemAmount, args.ItemName, args.TargetInventory]
