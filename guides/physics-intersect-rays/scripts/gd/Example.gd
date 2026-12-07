extends Node
## Minimal example of Physics Intersect Rays: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Physics-Intersect-Rays


func _ready() -> void:
	# One box on the floor, five rays straight down: three hit it, two miss.
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	body.add_child(shape)
	add_child(body)
	await get_tree().physics_frame

	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var parameters := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP)
	var from := PackedVector3Array([Vector3(0, 5, 0), Vector3(0.4, 5, 0), Vector3(3, 5, 0), Vector3(-0.4, 5, 0), Vector3(9, 5, 0)])
	var to := PackedVector3Array([Vector3(0, -5, 0), Vector3(0.4, -5, 0), Vector3(3, -5, 0), Vector3(-0.4, -5, 0), Vector3(9, -5, 0)])
	var result := PhysicsIntersectRaysResult3D.new()
	var hit_count: int = space.intersect_rays_into(parameters, from, to, result, [])
	print("Hits: ", hit_count)

	var hits := result.hits
	var positions := result.positions
	for i in from.size():
		if hits[i]:
			print("Ray %d hit at %s" % [i, positions[i]])
		else:
			print("Ray %d missed" % i)
	get_tree().quit()
