extends Node
## Minimal example of Record Readers And Writers: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Record-Readers-And-Writers


func _ready() -> void:
	# Write a table record by record.
	var writer := JSONWriter.open("user://items.json")
	for index in 10000:
		writer.write_record({"Id": index, "Name": "Item %d" % index, "Level": index % 5})
	writer.close()
	# Read it record by record.
	var reader := JSONReader.open("user://items.json")
	var cells := 0
	while not reader.is_eof():
		var record := reader.read_record()
		cells += record.size()
	print("Cells read: ", cells)
	# Stop early: the rest of the file is never read.
	reader.seek_record(0)
	while not reader.is_eof():
		var record := reader.read_record()
		if record["Name"] == "Item 9":
			break
	print("Stopped at record: ", reader.get_record_index())
	# One page of 50 records, starting at record 5000.
	reader.seek_record(5000)
	var page := reader.read_records(50)
	print("Page: ", page.size(), " records, first ", page[0]["Name"])
	# Count the records (one scan of the file).
	print("Total: ", reader.count_records())
	# Close the reader: the file is free again.
	reader.close()
	# Write to memory.
	var memory := CSVWriter.open_buffer()
	memory.write_record({"Id": 1, "Name": "Sword"})
	memory.close()
	print(memory.get_text())
	# Atomic save: an error keeps the old file.
	var keyed := JSONWriter.open("user://items.json")
	keyed.set_key_column("Id")
	keyed.write_record({"Id": "a", "Name": "New"})
	var error := keyed.write_record({"Id": "a", "Name": "Again"})
	print("Repeated key: ", error_string(error), ", old file kept: ", JSONReader.open("user://items.json").count_records())
	# Clean up.
	DirAccess.remove_absolute("user://items.json")
	get_tree().quit()
