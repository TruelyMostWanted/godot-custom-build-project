extends FeatureTest
## Full API test of Physics Intersect Rays: intersect_rays_into() in 3D and 2D and both result classes, every method and property. Same tests as scripts/cs/Test.cs.

var _bodies: Array[Node] = []


func _run_tests() -> void:
	await _test_3d_batch_matches_single_rays()
	await _test_3d_misses_empty_and_reused_result()
	await _test_3d_size_mismatch_returns_zero()
	await _test_3d_exclude_per_ray_own_body()
	await _test_3d_shared_exclude_survives_per_ray()
	await _test_2d_batch()


func _make_box_3d(pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	body.position = pos
	add_child(body)
	_bodies.append(body)
	return body


func _make_box_2d(pos: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20.0, 20.0)
	shape.shape = rect
	body.add_child(shape)
	body.position = pos
	add_child(body)
	_bodies.append(body)
	return body


func _clear_bodies() -> void:
	for body in _bodies:
		body.queue_free()
	_bodies.clear()
	await get_tree().process_frame


func _settle() -> void:
	await get_tree().physics_frame


func _test_3d_batch_matches_single_rays() -> void:
	for col in 10:
		for row in 10:
			_make_box_3d(Vector3(col * 2.0, 0.0, row * 2.0))
	await _settle()
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	for i in 1000:
		var x: float = (i % 10) * 2.0 + (1.0 if i % 7 == 0 else 0.0)
		var z: float = (int(i / 10.0) % 10) * 2.0
		from.append(Vector3(x, 10.0, z))
		to.append(Vector3(x, -10.0, z))
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var parameters := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP)
	var batch := PhysicsIntersectRaysResult3D.new()
	var hit_count: int = space.intersect_rays_into(parameters, from, to, batch, [])
	var single_hits := 0
	var mismatches := 0
	for i in 1000:
		var single := PhysicsIntersectRayResult3D.new()
		var hit: bool = space.intersect_ray_into(PhysicsRayQueryParameters3D.create(from[i], to[i]), single)
		if hit:
			single_hits += 1
		if hit != batch.is_hit(i):
			mismatches += 1
		elif hit and (not batch.get_position(i).is_equal_approx(single.position) or not batch.get_normal(i).is_equal_approx(single.normal)):
			mismatches += 1
		elif hit and (batch.get_collider_rid(i) != single.collider_rid or batch.get_collider_id(i) != single.collider_id or batch.get_collider(i) != single.collider):
			mismatches += 1
		elif hit and (batch.get_collider_shape(i) != single.collider_shape or batch.get_collider_face_index(i) != single.collider_face_index):
			mismatches += 1
	expect_equal(mismatches, 0, "1,000 batch rays equal 1,000 intersect_ray_into calls")
	expect_equal(single_hits, 857, "single calls: 857 of 1,000 rays hit")
	expect_equal(hit_count, 857, "intersect_rays_into returns the hit count")
	expect_equal(batch.hit_count, 857, "result hit_count")
	expect_equal(batch.hits.size(), 1000, "result hits has one entry per ray")
	expect_equal(batch.positions.size(), 1000, "result positions has one entry per ray")
	expect_equal(batch.normals.size(), 1000, "result normals has one entry per ray")
	expect_equal(batch.collider_ids.size(), 1000, "result collider_ids has one entry per ray")
	expect_equal(batch.collider_shapes.size(), 1000, "result collider_shapes has one entry per ray")
	expect_equal(batch.collider_face_indices.size(), 1000, "result collider_face_indices has one entry per ray")
	expect_equal(batch.get_hits().size(), 1000, "get_hits()")
	expect_equal(batch.get_positions().size(), 1000, "get_positions()")
	expect_equal(batch.get_normals().size(), 1000, "get_normals()")
	expect_equal(batch.get_collider_ids().size(), 1000, "get_collider_ids()")
	expect_equal(batch.get_collider_shapes().size(), 1000, "get_collider_shapes()")
	expect_equal(batch.get_collider_face_indices().size(), 1000, "get_collider_face_indices()")
	expect_equal(batch.get_hit_count(), 857, "get_hit_count()")
	expect_equal(batch.is_hit(0), false, "is_hit(0): ray 0 misses (x offset 1.0)")
	expect_equal(batch.is_hit(2), true, "is_hit(2): ray 2 hits")
	expect_equal(batch.get_collider(2) != null, true, "get_collider(2) returns the body")
	expect_equal(batch.get_collider_rid(2) == batch.get_collider(2).get_rid(), true, "get_collider_rid(2) is the body RID")
	expect_equal(batch.get_collider_id(2) != 0, true, "get_collider_id(2) is set")
	expect_equal(batch.get_collider_shape(2), 0, "get_collider_shape(2) is 0")
	expect_equal(batch.get_position(2).is_equal_approx(Vector3(4.0, 0.5, 0.0)), true, "get_position(2) is the box top")
	expect_equal(batch.get_normal(2).is_equal_approx(Vector3.UP), true, "get_normal(2) is UP")
	await _clear_bodies()


func _test_3d_misses_empty_and_reused_result() -> void:
	for col in 3:
		_make_box_3d(Vector3(col * 2.0, 0.0, 0.0))
	await _settle()
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var parameters := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP)
	var batch := PhysicsIntersectRaysResult3D.new()
	var empty := PackedVector3Array()
	var none: int = space.intersect_rays_into(parameters, empty, empty, batch, [])
	expect_equal(none, 0, "N = 0 returns 0")
	expect_equal(batch.hits.size() + batch.positions.size() + batch.normals.size(), 0, "N = 0 empties the arrays")
	expect_equal(batch.hit_count, 0, "N = 0 hit_count is 0")
	var from_ten := PackedVector3Array()
	var to_ten := PackedVector3Array()
	for i in 10:
		from_ten.append(Vector3(i * 0.5, 10.0, 0.0))
		to_ten.append(Vector3(i * 0.5, -10.0, 0.0))
	space.intersect_rays_into(parameters, from_ten, to_ten, batch, [])
	expect_equal(batch.hits.size(), 10, "reused result: 10 rays")
	var from_three := PackedVector3Array([Vector3(0.0, 10.0, 0.0), Vector3(2.0, 10.0, 0.0), Vector3(50.0, 10.0, 0.0)])
	var to_three := PackedVector3Array([Vector3(0.0, -10.0, 0.0), Vector3(2.0, -10.0, 0.0), Vector3(50.0, -10.0, 0.0)])
	var count_three: int = space.intersect_rays_into(parameters, from_three, to_three, batch, [])
	expect_equal(count_three, 2, "reused result: 3 rays, 2 hits")
	expect_equal(batch.hits.size(), 3, "reused result shrinks to 3 entries")
	expect_equal(batch.positions.size(), 3, "reused result positions shrink to 3")
	expect_equal(batch.hit_count, 2, "reused result hit_count is 2")
	expect_equal(batch.is_hit(2), false, "ray 2 misses far away")
	await _clear_bodies()


func _test_3d_size_mismatch_returns_zero() -> void:
	_make_box_3d(Vector3.ZERO)
	await _settle()
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var parameters := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP)
	var batch := PhysicsIntersectRaysResult3D.new()
	var from_two := PackedVector3Array([Vector3(0.0, 5.0, 0.0), Vector3(0.0, 5.0, 0.0)])
	var to_one := PackedVector3Array([Vector3(0.0, -5.0, 0.0)])
	var mismatch: int = space.intersect_rays_into(parameters, from_two, to_one, batch, [])
	expect_equal(mismatch, 0, "from and to of different size return 0")
	expect_equal(batch.hits.size() + batch.positions.size() + batch.normals.size() + batch.collider_ids.size(), 0, "size mismatch empties the arrays")
	expect_equal(batch.hit_count, 0, "size mismatch hit_count is 0")
	var per_ray: Array[RID] = [RID()]
	var to_two := PackedVector3Array([Vector3(0.0, -5.0, 0.0), Vector3(0.0, -5.0, 0.0)])
	var per_ray_mismatch: int = space.intersect_rays_into(parameters, from_two, to_two, batch, per_ray)
	expect_equal(per_ray_mismatch, 0, "exclude_per_ray of another size returns 0")
	expect_equal(batch.hits.size(), 0, "exclude_per_ray mismatch empties the arrays")
	await _clear_bodies()


func _test_3d_exclude_per_ray_own_body() -> void:
	var own: Array[RID] = []
	for i in 100:
		var body := _make_box_3d(Vector3(i * 2.0, 0.0, 0.0))
		own.append(body.get_rid())
	await _settle()
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var parameters := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO)
	parameters.hit_from_inside = true
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	for i in 100:
		from.append(Vector3(i * 2.0, 0.0, 0.0))
		to.append(Vector3(i * 2.0, 0.0, -5.0))
	var batch := PhysicsIntersectRaysResult3D.new()
	space.intersect_rays_into(parameters, from, to, batch, [])
	var own_hits_without := 0
	for i in 100:
		if batch.is_hit(i) and batch.get_collider_rid(i) == own[i]:
			own_hits_without += 1
	expect_equal(own_hits_without, 100, "without exclude_per_ray every ray reports its own body")
	space.intersect_rays_into(parameters, from, to, batch, own)
	var own_hits_with := 0
	for i in 100:
		if batch.is_hit(i) and batch.get_collider_rid(i) == own[i]:
			own_hits_with += 1
	expect_equal(own_hits_with, 0, "with exclude_per_ray no ray reports its own body")
	await _clear_bodies()


func _test_3d_shared_exclude_survives_per_ray() -> void:
	var top := _make_box_3d(Vector3.ZERO)
	var below := _make_box_3d(Vector3(0.0, -3.0, 0.0))
	await _settle()
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var parameters := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO)
	var shared: Array[RID] = [top.get_rid()]
	parameters.exclude = shared
	var from := PackedVector3Array([Vector3(0.0, 5.0, 0.0), Vector3(0.0, 5.0, 0.0)])
	var to := PackedVector3Array([Vector3(0.0, -10.0, 0.0), Vector3(0.0, -10.0, 0.0)])
	var per_ray: Array[RID] = [top.get_rid(), RID()]
	var batch := PhysicsIntersectRaysResult3D.new()
	space.intersect_rays_into(parameters, from, to, batch, per_ray)
	expect_equal(batch.get_collider_rid(0), below.get_rid(), "ray 0 skips the shared and per-ray body and hits the one below")
	expect_equal(batch.get_collider_rid(1), below.get_rid(), "ray 1 still skips the shared body (not erased by ray 0)")
	expect_equal(parameters.exclude.size(), 1, "the shared exclude set keeps its size")
	expect_equal(parameters.exclude[0] == top.get_rid(), true, "the shared exclude set still holds the body")
	await _clear_bodies()


func _test_2d_batch() -> void:
	for i in 10:
		_make_box_2d(Vector2(i * 40.0, 0.0))
	await _settle()
	var space: PhysicsDirectSpaceState2D = get_viewport().world_2d.direct_space_state
	var parameters := PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO)
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	for i in 10:
		from.append(Vector2(i * 40.0, -100.0))
		to.append(Vector2(i * 40.0, 100.0))
		from.append(Vector2(i * 40.0 + 20.0, -100.0))
		to.append(Vector2(i * 40.0 + 20.0, 100.0))
	var batch := PhysicsIntersectRaysResult2D.new()
	var hit_count: int = space.intersect_rays_into(parameters, from, to, batch, [])
	expect_equal(hit_count, 10, "2D: 10 of 20 rays hit")
	expect_equal(batch.get_hit_count(), 10, "2D: get_hit_count()")
	var mismatches := 0
	for i in 20:
		var single := PhysicsIntersectRayResult2D.new()
		var hit: bool = space.intersect_ray_into(PhysicsRayQueryParameters2D.create(from[i], to[i]), single)
		if hit != batch.is_hit(i):
			mismatches += 1
		elif hit and (not batch.get_position(i).is_equal_approx(single.position) or not batch.get_normal(i).is_equal_approx(single.normal)):
			mismatches += 1
		elif hit and (batch.get_collider_rid(i) != single.collider_rid or batch.get_collider_id(i) != single.collider_id or batch.get_collider(i) != single.collider or batch.get_collider_shape(i) != single.collider_shape):
			mismatches += 1
	expect_equal(mismatches, 0, "2D: 20 batch rays equal 20 intersect_ray_into calls")
	expect_equal(batch.hits.size(), 20, "2D: hits has one entry per ray")
	expect_equal(batch.positions.size(), 20, "2D: positions has one entry per ray")
	expect_equal(batch.normals.size(), 20, "2D: normals has one entry per ray")
	expect_equal(batch.collider_ids.size(), 20, "2D: collider_ids has one entry per ray")
	expect_equal(batch.collider_shapes.size(), 20, "2D: collider_shapes has one entry per ray")
	expect_equal(batch.get_hits().size(), 20, "2D: get_hits()")
	expect_equal(batch.get_positions().size(), 20, "2D: get_positions()")
	expect_equal(batch.get_normals().size(), 20, "2D: get_normals()")
	expect_equal(batch.get_collider_ids().size(), 20, "2D: get_collider_ids()")
	expect_equal(batch.get_collider_shapes().size(), 20, "2D: get_collider_shapes()")
	expect_equal(batch.is_hit(1), false, "2D: ray 1 misses beside the box")
	expect_equal(batch.is_hit(0), true, "2D: ray 0 hits")
	expect_equal(batch.get_position(0).is_equal_approx(Vector2(0.0, -10.0)), true, "2D: get_position(0) is the box top edge")
	var empty_count: int = space.intersect_rays_into(parameters, PackedVector2Array(), PackedVector2Array(), batch, [])
	expect_equal(empty_count, 0, "2D: N = 0 returns 0")
	expect_equal(batch.get_hits().size(), 0, "2D: N = 0 empties the arrays")
	var mismatch: int = space.intersect_rays_into(parameters, from, PackedVector2Array([Vector2.ZERO]), batch, [])
	expect_equal(mismatch, 0, "2D: size mismatch returns 0")
	expect_equal(batch.get_hits().size(), 0, "2D: size mismatch empties the arrays")
	await _clear_bodies()
