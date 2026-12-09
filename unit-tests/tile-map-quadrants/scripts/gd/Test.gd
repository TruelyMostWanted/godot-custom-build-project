extends FeatureTest
## Full API test of Tile Map Quadrants (TileMapLayer rendering and physics quadrants on and off). Same tests as scripts/cs/Test.cs.
## Rendering has no script-side getter for the hidden canvas items: the tests check the state and that nothing errors.


func _run_tests() -> void:
	_test_math()
	_test_state()
	_test_rect()
	_test_properties()
	_test_size_change()
	await _test_physics()
	await _test_y_sort()


func _tile_set() -> TileSet:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(16, 16)
	source.create_tile(Vector2i(0, 0))
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(16, 16)
	tile_set.add_physics_layer()
	tile_set.add_source(source, 0)
	var data: TileData = source.get_tile_data(Vector2i(0, 0), 0)
	data.add_collision_polygon(0)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
	return tile_set


func _layer(tile_set: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = tile_set
	layer.rendering_quadrant_size = 4
	layer.physics_quadrant_size = 4
	for y in range(0, 12):
		for x in range(0, 12):
			layer.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
	return layer


func _test_math() -> void:
	var layer := TileMapLayer.new()
	layer.rendering_quadrant_size = 16
	layer.physics_quadrant_size = 8
	expect_equal(layer.get_rendering_quadrant_at(Vector2i(15, 16)), Vector2i(0, 1), "get_rendering_quadrant_at")
	expect_equal(layer.get_rendering_quadrant_at(Vector2i(-1, -16)), Vector2i(-1, -1), "get_rendering_quadrant_at negative")
	expect_equal(layer.get_physics_quadrant_at(Vector2i(15, 16)), Vector2i(1, 2), "get_physics_quadrant_at")
	expect_equal(layer.get_rendering_quadrant_rect(Vector2i(2, -1)), Rect2i(32, -16, 16, 16), "get_rendering_quadrant_rect")
	expect_equal(layer.get_physics_quadrant_rect(Vector2i(2, -1)), Rect2i(16, -8, 8, 8), "get_physics_quadrant_rect")
	layer.free()


func _test_state() -> void:
	var layer := TileMapLayer.new()
	expect(layer.is_rendering_quadrant_enabled(Vector2i(3, 2)), "rendering quadrant is on by default")
	expect(layer.is_physics_quadrant_enabled(Vector2i(3, 2)), "physics quadrant is on by default")
	layer.set_rendering_quadrant_enabled(Vector2i(3, 2), false)
	expect(not layer.is_rendering_quadrant_enabled(Vector2i(3, 2)), "rendering quadrant turned off")
	expect(layer.is_physics_quadrant_enabled(Vector2i(3, 2)), "physics quadrant not affected")
	layer.set_physics_quadrant_enabled(Vector2i(-1, 0), false)
	expect(not layer.is_physics_quadrant_enabled(Vector2i(-1, 0)), "physics quadrant turned off")
	layer.set_rendering_quadrant_enabled(Vector2i(3, 2), true)
	expect(layer.is_rendering_quadrant_enabled(Vector2i(3, 2)), "rendering quadrant turned on again")
	layer.free()


func _test_rect() -> void:
	var layer := TileMapLayer.new()
	layer.set_rendering_quadrants_enabled(Rect2i(0, 0, 4, 4), false)
	expect_equal(layer.disabled_rendering_quadrants.size(), 16, "4x4 quadrants turned off")
	layer.set_rendering_quadrants_enabled(Rect2i(1, 1, 2, 2), true)
	expect_equal(layer.disabled_rendering_quadrants.size(), 12, "2x2 quadrants turned on again")
	layer.set_physics_quadrants_enabled(Rect2i(0, 0, 3, 1), false)
	expect_equal(layer.disabled_physics_quadrants.size(), 3, "3 physics quadrants turned off")
	layer.free()


func _test_properties() -> void:
	var layer := TileMapLayer.new()
	layer.disabled_rendering_quadrants = [Vector2i(2, 1), Vector2i(-1, 5)] as Array[Vector2i]
	expect(not layer.is_rendering_quadrant_enabled(Vector2i(-1, 5)), "property turns the quadrant off")
	expect_equal(layer.disabled_rendering_quadrants, [Vector2i(-1, 5), Vector2i(2, 1)] as Array[Vector2i], "property is sorted")
	layer.disabled_physics_quadrants = [Vector2i(7, 7)] as Array[Vector2i]
	expect(not layer.is_physics_quadrant_enabled(Vector2i(7, 7)), "physics property turns the quadrant off")
	layer.disabled_rendering_quadrants = [] as Array[Vector2i]
	expect(layer.is_rendering_quadrant_enabled(Vector2i(-1, 5)), "empty property turns everything on")
	layer.free()


func _test_size_change() -> void:
	var layer := TileMapLayer.new()
	layer.set_rendering_quadrant_enabled(Vector2i(1, 1), false)
	layer.set_physics_quadrant_enabled(Vector2i(2, 2), false)
	layer.rendering_quadrant_size = 32
	expect(layer.disabled_rendering_quadrants.is_empty(), "rendering size change clears the rendering list")
	expect(not layer.is_physics_quadrant_enabled(Vector2i(2, 2)), "rendering size change keeps the physics list")
	layer.physics_quadrant_size = 32
	expect(layer.disabled_physics_quadrants.is_empty(), "physics size change clears the physics list")
	layer.free()


func _hit(layer: TileMapLayer, cell: Vector2i) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = layer.to_global(layer.map_to_local(cell))
	return not layer.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _test_physics() -> void:
	var layer := _layer(_tile_set())
	add_child(layer)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cell := Vector2i(5, 5)
	var quadrant := layer.get_physics_quadrant_at(cell)
	expect(_hit(layer, cell), "cell collides while the quadrant is on")
	layer.set_physics_quadrant_enabled(quadrant, false)
	await get_tree().physics_frame
	expect(not _hit(layer, cell), "cell does not collide while the quadrant is off")
	expect(_hit(layer, Vector2i(0, 0)), "other quadrants still collide")
	expect(layer.get_cell_source_id(cell) == 0, "cell is kept while the quadrant is off")
	layer.set_cell(Vector2i(6, 6), 0, Vector2i(0, 0))
	await get_tree().physics_frame
	expect(not _hit(layer, Vector2i(6, 6)), "a cell painted into the quadrant takes its state")
	layer.set_physics_quadrant_enabled(quadrant, true)
	await get_tree().physics_frame
	expect(_hit(layer, cell), "cell collides again when the quadrant is back on")
	layer.set_rendering_quadrant_enabled(layer.get_rendering_quadrant_at(cell), false)
	layer.set_cell(Vector2i(7, 7), 0, Vector2i(0, 0))
	await get_tree().process_frame
	expect(not layer.is_rendering_quadrant_enabled(layer.get_rendering_quadrant_at(cell)), "rendering quadrant off with a repainted cell")
	layer.queue_free()


func _test_y_sort() -> void:
	var layer := _layer(_tile_set())
	layer.y_sort_enabled = true
	add_child(layer)
	layer.set_rendering_quadrant_enabled(Vector2i(1, 1), false)
	await get_tree().process_frame
	layer.set_rendering_quadrant_enabled(Vector2i(1, 1), true)
	await get_tree().process_frame
	expect(layer.disabled_rendering_quadrants.is_empty(), "Y-sorted layer: last quadrant turned on again")
	layer.set_rendering_quadrant_enabled(Vector2i(1, 1), false)
	await get_tree().process_frame
	layer.x_draw_order_reversed = true
	layer.rendering_quadrant_size = 6
	await get_tree().process_frame
	expect(layer.disabled_rendering_quadrants.is_empty(), "Y-sorted layer: size change clears the list")
	expect_equal(layer.get_rendering_quadrant_rect(Vector2i(1, 0)), Rect2i(6, 0, 6, 6), "Y-sorted layer: quadrants are squares")
	layer.queue_free()
