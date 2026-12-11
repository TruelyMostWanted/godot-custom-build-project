extends Node
## Minimal example of Json: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Json

const PATH := "user://statistics.json"


func _ready() -> void:
	# A list of records, written without a type marker.
	var text := '[\n\t{ "id": "kills", "value": 3 },\n\t{ "id": "deaths", "value": 1 }\n]\n'
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()

	# Read the records one by one.
	var reader := JSONReader.open(PATH)
	while not reader.is_eof():
		var record: Dictionary = reader.read_record()
		print(record.id, ": ", record.value, " (", type_string(typeof(record.value)), ")")
	reader.close()

	# Check without printing an error.
	var result := JSONDeserializer.try_deserialize("[1, // comment\n2]")
	print("Comment refused: ", result.get_error() == ERR_PARSE_ERROR, " at line ", result.get_error_line())

	DirAccess.remove_absolute(PATH)
	get_tree().quit()
