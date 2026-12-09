extends Node
## Benchmark for #685: 1,000 rays (half hit), single ray queries against one batch, GDScript. Not a check; quits itself.
## Rows: 1 intersect_ray(), 2 intersect_ray_into(), 3 intersect_rays_into() with arrays in locals, 3call the batch call only, 4 batch read with is_hit()/get_position().
## Prints: BENCH gd.<backend>.<row> <median usec per frame> usec. Same hit count and position sum in every row, else push_error.
## Run: `--path unit-test-projects/physics-intersect-rays res://scenes/bench_gd.tscn -- with2d` (with2d adds the 2D rows).

const RAYS: int = 1000
const WARMUP: int = 60
const FRAMES: int = 600

var _hits: int = 0
var _sum: float = 0.0


func _ready() -> void:
	var label: String = ProjectSettings.get_setting("physics/3d/physics_engine", "DEFAULT")
	label = label.replace(" Physics", "").replace("GodotPhysics3D", "godot").to_lower()
	await _bench_3d(label + "3d")
	if "with2d" in OS.get_cmdline_user_args():
		await _bench_2d("godot2d")
	get_tree().quit()


func _time(backend: String, row: String, body: Callable) -> int:
	var times: Array[int] = []
	for frame in WARMUP + FRAMES:
		_hits = 0
		_sum = 0.0
		var start: int = Time.get_ticks_usec()
		body.call()
		var elapsed: int = Time.get_ticks_usec() - start
		if frame >= WARMUP:
			times.append(elapsed)
	times.sort()
	print("BENCH gd.%s.%s %d usec" % [backend, row, times[FRAMES / 2]])
	print("INFO gd.%s.%s hits=%d sum=%.3f" % [backend, row, _hits, _sum])
	return _hits


func _check(backend: String, row: String, hits: int, expected_hits: int, expected_sum: float) -> void:
	if hits != expected_hits or absf(_sum - expected_sum) > 0.01:
		push_error("%s %s differs: hits %d sum %f, expected %d, %f" % [backend, row, hits, _sum, expected_hits, expected_sum])


func _bench_3d(backend: String) -> void:
	for col in 10:
		for row in 10:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			body.add_child(shape)
			body.position = Vector3(col * 2.0, 0.0, row * 2.0)
			add_child(body)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	for i in RAYS:
		var x: float = (i % 10) * 2.0 + (1.0 if i % 2 == 1 else 0.0)
		var z: float = (i / 10 % 10) * 2.0
		from.append(Vector3(x, 10.0, z))
		to.append(Vector3(x, -10.0, z))
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	var single := PhysicsIntersectRayResult3D.new()
	var batch := PhysicsIntersectRaysResult3D.new()
	var none: Array[RID] = []
	_time(backend, "row1", func() -> void:
		for i in RAYS:
			query.from = from[i]
			query.to = to[i]
			var d: Dictionary = space.intersect_ray(query)
			if not d.is_empty():
				var p: Vector3 = d.position
				_hits += 1
				_sum += p.x + p.y + p.z)
	var base_hits: int = _hits
	var base_sum: float = _sum
	_time(backend, "row2", func() -> void:
		for i in RAYS:
			query.from = from[i]
			query.to = to[i]
			if space.intersect_ray_into(query, single):
				var p: Vector3 = single.position
				_hits += 1
				_sum += p.x + p.y + p.z)
	_check(backend, "row2", _hits, base_hits, base_sum)
	_time(backend, "row3", func() -> void:
		space.intersect_rays_into(query, from, to, batch, none)
		var h: PackedByteArray = batch.hits
		var positions: PackedVector3Array = batch.positions
		for i in RAYS:
			if h[i]:
				var p: Vector3 = positions[i]
				_hits += 1
				_sum += p.x + p.y + p.z)
	_check(backend, "row3", _hits, base_hits, base_sum)
	_time(backend, "row3call", func() -> void:
		_hits = space.intersect_rays_into(query, from, to, batch, none))
	_time(backend, "row4", func() -> void:
		space.intersect_rays_into(query, from, to, batch, none)
		for i in RAYS:
			if batch.is_hit(i):
				var p: Vector3 = batch.get_position(i)
				_hits += 1
				_sum += p.x + p.y + p.z)
	_check(backend, "row4", _hits, base_hits, base_sum)


func _bench_2d(backend: String) -> void:
	for col in 10:
		for row in 10:
			var body := StaticBody2D.new()
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(20.0, 20.0)
			shape.shape = rect
			body.add_child(shape)
			body.position = Vector2(col * 40.0, row * 40.0)
			add_child(body)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	for i in RAYS:
		var x: float = (i % 10) * 40.0 + (20.0 if i % 2 == 1 else 0.0)
		var y: float = (i / 10 % 10) * 40.0
		from.append(Vector2(x, y - 100.0))
		to.append(Vector2(x, y + 100.0))
	var space: PhysicsDirectSpaceState2D = get_viewport().world_2d.direct_space_state
	var query := PhysicsRayQueryParameters2D.new()
	var single := PhysicsIntersectRayResult2D.new()
	var batch := PhysicsIntersectRaysResult2D.new()
	var none: Array[RID] = []
	_time(backend, "row1", func() -> void:
		for i in RAYS:
			query.from = from[i]
			query.to = to[i]
			var d: Dictionary = space.intersect_ray(query)
			if not d.is_empty():
				var p: Vector2 = d.position
				_hits += 1
				_sum += p.x + p.y)
	var base_hits: int = _hits
	var base_sum: float = _sum
	_time(backend, "row2", func() -> void:
		for i in RAYS:
			query.from = from[i]
			query.to = to[i]
			if space.intersect_ray_into(query, single):
				var p: Vector2 = single.position
				_hits += 1
				_sum += p.x + p.y)
	_check(backend, "row2", _hits, base_hits, base_sum)
	_time(backend, "row3", func() -> void:
		space.intersect_rays_into(query, from, to, batch, none)
		var h: PackedByteArray = batch.hits
		var positions: PackedVector2Array = batch.positions
		for i in RAYS:
			if h[i]:
				var p: Vector2 = positions[i]
				_hits += 1
				_sum += p.x + p.y)
	_check(backend, "row3", _hits, base_hits, base_sum)
	_time(backend, "row3call", func() -> void:
		_hits = space.intersect_rays_into(query, from, to, batch, none))
	_time(backend, "row4", func() -> void:
		space.intersect_rays_into(query, from, to, batch, none)
		for i in RAYS:
			if batch.is_hit(i):
				var p: Vector2 = batch.get_position(i)
				_hits += 1
				_sum += p.x + p.y)
	_check(backend, "row4", _hits, base_hits, base_sum)
