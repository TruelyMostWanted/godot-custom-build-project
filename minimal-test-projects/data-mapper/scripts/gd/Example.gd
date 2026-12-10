extends Node
## Minimal example of Data Mapper: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Data-Mapper


func _ready() -> void:
	# DataMapper
	var item := DmExampleItem.new()
	var values: Variant = DataMapper.to_values(item)
	print(values)
	var entries: Array[DmExampleItem] = []
	DataMapper.from_values_into([values], entries)
	print(entries.size())
	var result := DataMapper.try_from_values({"id": 1}, DmExampleItem)
	if not result.is_ok():
		print(result.get_error_message(), " at ", result.get_error_variable())
	get_tree().quit()
