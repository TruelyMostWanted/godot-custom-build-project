extends Node
## Minimal example of Binary Layout: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Binary-Layout

const PATH := "user://items.bin"


func _ready() -> void:
	# Describe one record: fixed fields in a fixed order
	var layout := BinaryLayout.new()
	layout.add_field("id", BinaryLayout.FIELD_TEXT, 16)
	layout.add_field("score", BinaryLayout.FIELD_INT32)
	layout.add_field("position", BinaryLayout.FIELD_VECTOR2)
	print("Record size: ", layout.get_record_size(), " bytes")
	# Write records, read them back
	var records: Array = [{"id": "sword", "score": 3, "position": Vector2(1, 2)}, {"id": "shield", "score": 5, "position": Vector2(3, 4)}]
	var writer := BinaryRecordWriter.open(PATH, layout)
	writer.write_records(records)
	writer.close()
	var reader := BinaryRecordReader.open(PATH, layout)
	print(reader.read_records(2))
	# Read one record of a big file without loading the file
	reader.seek_record(1)
	print(reader.read_record())
	reader.close()
	# A result without printing an error
	var result := BinaryRecordDeserializer.try_deserialize(PackedByteArray([1, 2, 3]), null, layout)
	if not result.is_ok():
		print(result.get_error_message())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	get_tree().quit()
