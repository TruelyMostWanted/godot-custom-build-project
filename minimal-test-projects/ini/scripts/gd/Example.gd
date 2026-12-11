extends Node
## Minimal example of INI: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/INI


func _ready() -> void:
	# A list of records
	var quests: Array = [{"id": "first_blood", "tags": ["melee", "metal"], "reward": {"gold": 50}}, {"id": "survivor"}]
	var text := INISerializer.serialize(quests)
	print(text)
	# One record alone, a value with parts
	print(INISerializer.serialize({"name": "Ada", "position": {"x": 4, "y": 2}}))
	# Read back: without a type every value is text
	var records: Array = INIDeserializer.deserialize(text, null)
	print(records[0].reward.gold)
	# A name, and a file
	var options := INIOptions.new()
	options.name = "quests"
	INISerializer.serialize_to_file("user://quests.ini", quests, options)
	var result := INIDeserializer.try_deserialize(FileAccess.get_file_as_string("user://quests.ini"), null, options)
	if not result.is_ok():
		print(result.get_error_message(), " at line ", result.get_error_line())
	get_tree().quit()
