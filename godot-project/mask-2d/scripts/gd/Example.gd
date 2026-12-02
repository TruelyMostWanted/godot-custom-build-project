extends Node
## Minimal example of Mask2D: the snippets of the wiki guide, in order. Same as scripts/cs/Example.cs.


func _ready() -> void:
	# A mask from a texture, built here from an image.
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, 32, 64), Color.WHITE)
	var mask_texture := ImageTexture.create_from_image(image)

	# The children of a Mask2D are the masked content.
	var mask := Mask2D.new()
	add_child(mask)
	var content := ColorRect.new()
	content.size = Vector2(64, 64)
	content.color = Color.ORANGE
	mask.add_child(content)
	mask.mask = mask_texture
	print("Mask: ", mask.mask, ", mode: ", mask.mask_mode)

	# Invert the mask.
	mask.mask_mode = Mask2D.MASK_MODE_INVERTED_ALPHA

	# Move the mask inside the node.
	mask.mask_transform = Transform2D(0.0, Vector2(16, 0))
	print("Transform: ", mask.mask_transform)

	# No mask: the children are drawn unmasked.
	mask.mask = null
	get_tree().quit()
