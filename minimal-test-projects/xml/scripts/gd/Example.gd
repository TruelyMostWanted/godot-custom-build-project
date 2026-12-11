extends Node
## Minimal example of XML: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/XML


func _ready() -> void:
	# A list of records
	var quests: Array = [{"id": "first_blood", "tags": ["melee", "metal"], "reward": {"gold": 50}}, {"id": "survivor"}]
	var text := XMLSerializer.serialize(quests)
	print(text)
	# One record alone, a value with parts
	print(XMLSerializer.serialize({"name": "Ada", "position": {"x": 4, "y": 2}}))
	# Read back: without a type every value is text
	var records: Array = XMLDeserializer.deserialize(text, null)
	print(records[0].reward.gold)
	# A name, and a file
	var options := XMLOptions.new()
	options.name = "quests"
	XMLSerializer.serialize_to_file("user://quests.xml", quests, options)
	var result := XMLDeserializer.try_deserialize(FileAccess.get_file_as_string("user://quests.xml"), null, options)
	if not result.is_ok():
		print(result.get_error_message(), " at line ", result.get_error_line())
	get_tree().quit()
