extends Control
## Example of the CommandConsole node placed in a scene: it starts closed, this script opens it and runs a few lines.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Class-CommandConsole

@onready var console: CommandConsole = $CommandConsole


func _ready() -> void:
	CommandServer.add_command("give", give_item, "Give an item")
	console.opened.connect(func() -> void: print("console opened"))
	console.closed.connect(func() -> void: print("console closed"))
	console.open()
	console.submit("give potion 5")
	console.submit("give potion five")
	console.submit("unknown")


func give_item(item: String, count: int = 1) -> String:
	return "%d x %s" % [count, item]
