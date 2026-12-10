extends Node
## Minimal example of Data Layout: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Data-Layout


func _ready() -> void:
	# DataLayout from a class
	var layout := DataLayout.create_from_class(DlExampleItem)
	print(layout.columns.size())
	# Typed text values
	var result := layout.convert_values({"id": "5"})
	print(result.get_value())
	get_tree().quit()
