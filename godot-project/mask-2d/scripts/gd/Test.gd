extends FeatureTest
## Full API test of Mask2D: mask, mask_mode, mask_transform, null mask and the rendered result. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_defaults()
	_test_properties()
	_test_hidden_material()
	_test_scene_round_trip()
	if DisplayServer.get_name() == "headless":
		print("  SKIP  rendered checks need a renderer")
		return
	await _test_rendered_modes()
	await _test_rendered_transform_and_null()


func _test_defaults() -> void:
	var mask := Mask2D.new()
	expect(mask is CanvasGroup, "Mask2D is a CanvasGroup")
	expect(mask.mask == null, "mask is null by default")
	expect_equal(mask.mask_mode, Mask2D.MASK_MODE_ALPHA, "mask_mode is alpha by default")
	expect_equal(mask.mask_transform, Transform2D.IDENTITY, "mask_transform is the identity by default")
	expect_equal(mask.fit_margin, 10.0, "fit_margin is inherited")
	mask.free()


func _test_properties() -> void:
	var mask := Mask2D.new()
	var texture := _make_mask_texture(false)
	mask.mask = texture
	expect(mask.mask == texture, "mask can be set")
	for mode in [Mask2D.MASK_MODE_INVERTED_ALPHA, Mask2D.MASK_MODE_LUMINANCE, Mask2D.MASK_MODE_INVERTED_LUMINANCE]:
		mask.mask_mode = mode
		expect_equal(mask.mask_mode, mode, "mask_mode %d can be set" % mode)
	var xform := Transform2D(0.5, Vector2(8, 4))
	mask.mask_transform = xform
	expect_equal(mask.mask_transform, xform, "mask_transform can be set")
	mask.mask = null
	expect(mask.mask == null, "mask can be cleared")
	mask.free()


func _test_hidden_material() -> void:
	var mask := Mask2D.new()
	var shown := false
	for info in mask.get_property_list():
		if info.name == "material" and (info.usage & PROPERTY_USAGE_EDITOR) != 0:
			shown = true
	expect(not shown, "the material is hidden from the inspector")
	mask.free()


func _test_scene_round_trip() -> void:
	var mask := Mask2D.new()
	mask.name = "Mask"
	mask.mask_mode = Mask2D.MASK_MODE_LUMINANCE
	mask.mask_transform = Transform2D(0.0, Vector2(3, 5))
	var packed := PackedScene.new()
	packed.pack(mask)
	var copy: Mask2D = packed.instantiate()
	expect_equal(copy.mask_mode, Mask2D.MASK_MODE_LUMINANCE, "the scene keeps mask_mode")
	expect_equal(copy.mask_transform.origin, Vector2(3, 5), "the scene keeps mask_transform")
	copy.free()
	mask.free()


func _test_rendered_modes() -> void:
	var setup := _make_viewport(Mask2D.MASK_MODE_ALPHA, false)
	var viewport: SubViewport = setup[0]
	var mask: Mask2D = setup[1]
	var cases := [
		[Mask2D.MASK_MODE_ALPHA, 1.0, 0.0],
		[Mask2D.MASK_MODE_INVERTED_ALPHA, 0.0, 1.0],
	]
	for c in cases:
		mask.mask_mode = c[0]
		var img: Image = await _render(viewport)
		expect_equal(img.get_pixel(4, 8).a, c[1], "alpha mode %d: left half" % c[0])
		expect_equal(img.get_pixel(12, 8).a, c[2], "alpha mode %d: right half" % c[0])
	viewport.queue_free()

	setup = _make_viewport(Mask2D.MASK_MODE_LUMINANCE, true)
	viewport = setup[0]
	mask = setup[1]
	cases = [
		[Mask2D.MASK_MODE_LUMINANCE, 1.0, 0.0],
		[Mask2D.MASK_MODE_INVERTED_LUMINANCE, 0.0, 1.0],
	]
	for c in cases:
		mask.mask_mode = c[0]
		var img: Image = await _render(viewport)
		expect_equal(img.get_pixel(4, 8).a, c[1], "luminance mode %d: white half" % c[0])
		expect_equal(img.get_pixel(12, 8).a, c[2], "luminance mode %d: black half" % c[0])
	viewport.queue_free()


func _test_rendered_transform_and_null() -> void:
	var setup := _make_viewport(Mask2D.MASK_MODE_ALPHA, false)
	var viewport: SubViewport = setup[0]
	var mask: Mask2D = setup[1]
	mask.mask_transform = Transform2D(0.0, Vector2(8, 0))
	var img: Image = await _render(viewport)
	expect_equal(img.get_pixel(4, 8).a, 0.0, "a moved mask hides the left half")
	expect_equal(img.get_pixel(12, 8).a, 1.0, "a moved mask shows the right half")
	mask.mask_transform = Transform2D(0.0, Vector2(100, 0))
	img = await _render(viewport)
	expect_equal(img.get_pixel(4, 8).a, 0.0, "outside the texture hides (alpha)")
	mask.mask_mode = Mask2D.MASK_MODE_INVERTED_ALPHA
	img = await _render(viewport)
	expect_equal(img.get_pixel(4, 8).a, 1.0, "outside the texture shows (inverted alpha)")
	mask.mask = null
	img = await _render(viewport)
	expect_equal(img.get_pixel(12, 8).a, 1.0, "a null mask draws unmasked")
	viewport.queue_free()


# 16x16: the left half is white and opaque, the right half is transparent (alpha) or black and opaque (luminance).
func _make_mask_texture(luminance: bool) -> ImageTexture:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 1) if luminance else Color(0, 0, 0, 0))
	image.fill_rect(Rect2i(0, 0, 8, 16), Color.WHITE)
	return ImageTexture.create_from_image(image)


func _make_viewport(mode: Mask2D.MaskMode, luminance: bool) -> Array:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(16, 16)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var mask := Mask2D.new()
	mask.mask = _make_mask_texture(luminance)
	mask.mask_mode = mode
	viewport.add_child(mask)
	var content := ColorRect.new()
	content.size = Vector2(16, 16)
	content.color = Color.RED
	mask.add_child(content)
	return [viewport, mask]


func _render(viewport: SubViewport) -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
