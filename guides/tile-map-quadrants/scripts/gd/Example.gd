extends Node
## Minimal example of Tile Map Quadrants: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Tile-Map-Quadrants


func _ready() -> void:
	var ground := TileMapLayer.new()
	add_child(ground)

	# Turn one rendering quadrant off: its tiles are not drawn, the cells stay.
	ground.set_rendering_quadrant_enabled(Vector2i(3, 2), false)
	print(ground.is_rendering_quadrant_enabled(Vector2i(3, 2)))

	# Turn the collision of the quadrant around a cell off.
	var quadrant := ground.get_physics_quadrant_at(Vector2i(40, 5))
	ground.set_physics_quadrant_enabled(quadrant, false)
	print(ground.get_physics_quadrant_rect(quadrant))

	# Turn a block of quadrants off at once.
	ground.set_rendering_quadrants_enabled(Rect2i(0, 0, 4, 4), false)
	print(ground.disabled_rendering_quadrants.size())

	get_tree().quit()
