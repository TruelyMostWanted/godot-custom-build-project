extends Node
## Minimal example of Text Files: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Text-Files


func _ready() -> void:
	var log: TextFile = TextFile.new()
	log.set_text("started\n")
	print("save: ", log.save("user://run.log"))
	var cfg: CFG = CFG.new()
	print("parse: ", cfg.parse("volume=0.8\n[audio]\nmuted=false\n"), " at line ", cfg.get_error_line())
	print("message: ", cfg.get_error_message())
	DirAccess.remove_absolute("user://run.log")
	get_tree().quit()
