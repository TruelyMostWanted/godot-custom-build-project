extends FeatureTest
## Full API test of the Device Option Buttons (InputDeviceOptionButton, ScreenOptionButton, ResolutionOptionButton, GraphicsPresetOptionButton). Same tests as scripts/cs/Test.cs.

var _selected: Array = []


func _on_selected(value: Variant) -> void:
	_selected.append(value)


func _run_tests() -> void:
	_test_input_devices()
	_test_screens()
	_test_resolutions()
	_test_graphics_presets()


func _test_input_devices() -> void:
	var devices := InputDeviceOptionButton.new()
	add_child(devices)
	expect_equal(devices.device, InputDeviceOptionButton.DEVICE_ANY, "Any device is the default")
	expect(devices.show_any and devices.show_keyboard and devices.show_mouse and devices.show_joypads, "every kind is shown by default")
	expect_equal(devices.get_item_metadata(0), InputDeviceOptionButton.DEVICE_ANY, "Any device comes first")
	expect_equal(devices.get_item_text(1), "Keyboard", "then the keyboard")
	expect_equal(devices.get_item_text(2), "Mouse", "then the mouse")
	expect_equal(devices.item_count, 3 + Input.get_connected_joypads().size(), "one entry per gamepad")

	devices.device = 0
	devices.show_any = false
	expect_equal(devices.get_item_text(devices.selected), "Keyboard", "device 0 without a gamepad selects the keyboard")
	devices.device = 7
	expect_equal(devices.get_item_text(devices.selected), "Gamepad 8", "a stored gamepad that is not connected stays visible")

	devices.apply_to_settings = true
	devices.device_selected.connect(_on_selected)
	devices.select(2)
	devices.item_selected.emit(2)
	expect_equal(_selected, [0], "device_selected gives the device of the mouse")
	expect_equal(InputSettingsServer.get_first_player_device_id(), 0, "the settings get the device")
	InputSettingsServer.set_first_player_device_id(InputDeviceOptionButton.DEVICE_ANY)
	devices.queue_free()


func _test_screens() -> void:
	_selected.clear()
	var screens := ScreenOptionButton.new()
	add_child(screens)
	expect_equal(screens.screen, DisplayServer.SCREEN_PRIMARY, "Primary is the default")
	expect(not screens.apply_to_settings, "not bound to the settings by default")
	expect_equal(screens.item_count, DisplayServer.get_screen_count() + 1, "Primary plus one entry per screen")
	expect_equal(screens.selected, 0, "Primary is selected")
	screens.screen = 9
	expect_equal(screens.get_item_metadata(screens.selected), 9, "a stored screen that is not connected stays visible")
	screens.screen_selected.connect(_on_selected)
	screens.item_selected.emit(0)
	expect_equal(_selected, [DisplayServer.SCREEN_PRIMARY], "screen_selected gives the screen")
	screens.queue_free()


func _test_resolutions() -> void:
	_selected.clear()
	var sizes := ResolutionOptionButton.new()
	expect(sizes.include_current, "the current size is included by default")
	expect(sizes.resolutions.is_empty(), "the built-in list is the default")
	sizes.include_current = false
	sizes.resolutions = PackedVector2Array([Vector2(800, 600), Vector2(640, 480)])
	sizes.resolution = Vector2i(10000, 9000)
	add_child(sizes)
	expect_equal(sizes.get_item_metadata(sizes.selected), Vector2i(10000, 9000), "a stored size stays visible")
	expect_equal(sizes.get_item_metadata(sizes.item_count - 1), Vector2i(10000, 9000), "the sizes are sorted, smallest first")
	sizes.resolution_selected.connect(_on_selected)
	sizes.item_selected.emit(0)
	expect_equal(_selected, [sizes.get_item_metadata(0)], "resolution_selected gives the size")
	expect_equal(sizes.screen, DisplayServer.SCREEN_PRIMARY, "the primary screen limits the list by default")
	sizes.queue_free()


func _test_graphics_presets() -> void:
	_selected.clear()
	var presets := GraphicsPresetOptionButton.new()
	add_child(presets)
	var names := GraphicsPresetSettingsServer.get_preset_names()
	expect_equal(presets.item_count, names.size() + 1, "the presets plus Custom")
	expect_equal(presets.get_item_metadata(presets.item_count - 1), GraphicsPresetSettingsServer.get_custom_preset_name(), "Custom comes last")
	presets.preset = "Missing preset"
	expect_equal(presets.get_item_metadata(presets.selected), "Missing preset", "a stored preset that no longer exists stays visible")
	presets.preset_selected.connect(_on_selected)
	presets.item_selected.emit(presets.item_count - 2)
	expect_equal(_selected, [presets.get_item_metadata(presets.item_count - 2)], "preset_selected gives the name")
	presets.queue_free()
