extends Node
## Minimal example of Value Rules: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Values-And-Rules-Changes


func _ready() -> void:
	# Flags: a list of names
	var item := ValueRulesItem.new()
	item.elements = 6
	item.icon = load("res://value-rules/resources/icon.png")
	var values: Variant = DataMapper.to_values(item)
	print(values)
	# Read back: the enum name, the color hex and the resource path
	var back: ValueRulesItem = DataMapper.from_values(values, ValueRulesItem)
	print(back.elements, " ", back.category, " ", back.tint, " ", back.icon.resource_path)
	get_tree().quit()
