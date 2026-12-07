extends Node
## Minimal example of Flex Container: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Flex-Container


func _ready() -> void:
	var row := FlexContainer.new()
	row.size = Vector2(300, 100)
	add_child(row)
	row.wrap = FlexContainer.WRAP_WRAP
	row.justify = FlexContainer.JUSTIFY_SPACE_BETWEEN
	row.gap = 8
	for i in 4:
		var card := Panel.new()
		card.custom_minimum_size = Vector2(100, 40)
		row.add_child(card)
	# Per child: grow, shrink, basis and align_self.
	var first: Control = row.get_child(0)
	first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first.flex_basis = 120
	first.flex_shrink = 0
	first.flex_align_self = Control.FLEX_ALIGN_CENTER
	await get_tree().process_frame
	print("Lines: ", row.get_line_count())
	get_tree().quit()
