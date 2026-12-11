extends Node
## Minimal example of YAML: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/YAML


func _ready() -> void:
	# A list of records, block style, no type marker
	var statistics: Array = [{"id": "kills", "value": 3}, {"id": "no", "tags": ["melee", "metal"], "note": null}]
	var text := YAMLSerializer.serialize(statistics)
	print(text)
	# Read back: a quoted "no" is text, 3 is an int
	var records: Array = YAMLDeserializer.deserialize(text, null)
	print(records[0].value, " ", records[1].id)
	# A name puts the list under items:, a file call writes and reads a file
	var options := YAMLOptions.new()
	options.name = "items"
	YAMLSerializer.serialize_to_file("user://statistics.yaml", statistics, options)
	var result := YAMLDeserializer.try_deserialize_from_file("user://statistics.yaml", null, options)
	if not result.is_ok():
		print(result.get_error_message(), " at line ", result.get_error_line())
	# Anchors and aliases are read, the value is copied; the first document is used
	var reader := YAMLReader.open("user://statistics.yaml", options)
	print(reader.read_records(10).size())
	reader.close()
	get_tree().quit()
