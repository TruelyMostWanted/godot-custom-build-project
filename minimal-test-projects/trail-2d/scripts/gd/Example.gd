extends Node2D
## Minimal example of Trail 2d: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Trail-2d


func _ready() -> void:
	# A moving sprite
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = PlaceholderTexture2D.new()
	add_child(sprite)

	# Add a Trail2D as a child of the sprite
	var trail: Trail2D = Trail2D.new()
	trail.width = 16.0
	sprite.add_child(trail)

	# Keep the last 0.6 seconds
	trail.limit_mode = Trail2D.LIMIT_MODE_LIFETIME
	trail.lifetime = 0.6

	# Width and color over the trail length (offset 0 is the head)
	var width_curve: Curve = Curve.new()
	width_curve.add_point(Vector2(0.0, 1.0))
	width_curve.add_point(Vector2(1.0, 0.0))
	trail.width_curve = width_curve
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 0.8, 0.2, 1.0))
	gradient.set_color(1, Color(1.0, 0.2, 0.0, 0.0))
	trail.gradient = gradient

	# Move the sprite, the trail follows
	var tween: Tween = create_tween()
	tween.tween_property(sprite, "position", Vector2(400.0, 100.0), 0.5)
	await tween.finished
	print("Points: ", trail.get_point_count(), ", length: ", trail.get_current_length())

	# Keep the last 150 pixels instead
	trail.limit_mode = Trail2D.LIMIT_MODE_MAX_LENGTH
	trail.max_length = 150.0

	# Stop adding points, the trail runs out
	trail.emitting = false

	# Clear the trail at once
	trail.clear()
	print("Points after clear: ", trail.get_point_count())
	get_tree().quit()
