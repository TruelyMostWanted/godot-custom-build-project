extends Node
## Minimal example of Container Separation: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Container-Separation


func _ready() -> void:
	# Set the space between children.
	var box := VBoxContainer.new()
	add_child(box)
	box.separation = 12
	print("Separation: ", box.separation)

	# Grid and flow containers have a horizontal and a vertical value.
	var grid := GridContainer.new()
	add_child(grid)
	grid.h_separation = 8
	grid.v_separation = 16
	print("Grid: ", grid.h_separation, " x ", grid.v_separation)

	# Margins of a MarginContainer.
	var margin := MarginContainer.new()
	add_child(margin)
	margin.margin_left = 24
	margin.margin_top = 24
	print("Margin: ", margin.margin_left, ", ", margin.margin_top)

	# Go back to the theme value.
	box.remove_theme_constant_override("separation")
	print("Back to the theme: ", box.separation)
	get_tree().quit()
