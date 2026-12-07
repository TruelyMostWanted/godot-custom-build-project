extends Node
## Minimal example of CFG: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/CFG


func _ready() -> void:
	var cfg := CFG.new()
	cfg.set_value("volume", 0.8)
	cfg.set_value("muted", false)
	print("volume: ", cfg.get_value("volume", 1.0))
	print("language: ", cfg.get_value("language", "en"))
	print("save: ", cfg.save("user://audio.cfg"))
	var loaded := CFG.new()
	print("load: ", loaded.load("user://audio.cfg"))
	print("muted: ", loaded.get_value("muted"))
	var bad := CFG.new()
	print("section: ", bad.parse("volume=0.8\n[audio]\nmuted=false\n"), " at line ", bad.get_error_line())
	DirAccess.remove_absolute("user://audio.cfg")
	get_tree().quit()
