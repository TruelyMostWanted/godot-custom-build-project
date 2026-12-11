extends Node
## Minimal example of Csv Module: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Csv-Module


func _ready() -> void:
	# Write a list of records, read it back
	var records: Array = [{"id": "sword", "power": 3}, {"id": "shield", "power": 5}]
	var text := CSVSerializer.serialize(records)
	print(text)
	var back: Variant = CSVDeserializer.deserialize(text)
	print(back)
	# Options: separator and line ending
	var options := CSVOptions.new()
	options.separator = ";"
	print(CSVSerializer.serialize(records, options))
	# A result without printing an error
	var result := CSVDeserializer.try_deserialize("id,power\n\"open\n")
	if not result.is_ok():
		print(result.get_error_message(), " at line ", result.get_error_line())
	get_tree().quit()
