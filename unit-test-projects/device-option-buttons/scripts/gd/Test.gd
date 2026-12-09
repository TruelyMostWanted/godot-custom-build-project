extends FeatureTest
## Full API test of the Device Option Buttons (InputDeviceOptionButton, ScreenOptionButton, ResolutionOptionButton, GPUOptionButton, WindowOptionButton, InputActionOptionButton, TTSVoiceOptionButton). Same tests as scripts/cs/Test.cs.

var _selected: Array = []


func _on_selected(value: Variant) -> void:
	_selected.append(value)


func _run_tests() -> void:
	_test_input_devices()
	_test_screens()
	_test_resolutions()
	_test_gpus()
	await _test_windows()
	await _test_input_actions()
	_test_tts_voices()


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
	# show_any is off: Keyboard, Mouse, then the stored device that is not listed otherwise.
	devices.select(1)
	devices.item_selected.emit(1)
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



func _test_gpus() -> void:
	_selected.clear()
	var gpus := GPUOptionButton.new()
	add_child(gpus)
	var adapters := GPUOptionButton.get_adapter_names()
	expect_equal(gpus.gpu_index, GPUOptionButton.GPU_INDEX_AUTOMATIC, "Automatic is the default")
	expect_equal(gpus.item_count, adapters.size() + 1, "Automatic plus one entry per adapter")
	expect_equal(gpus.disabled, adapters.is_empty(), "disabled without an adapter list (Compatibility, Web, headless)")
	gpus.gpu_index = adapters.size() + 3
	expect_equal(gpus.get_item_metadata(gpus.selected), adapters.size() + 3, "a stored adapter that is gone stays visible")
	gpus.gpu_selected.connect(_on_selected)
	gpus.item_selected.emit(0)
	expect_equal(_selected, [GPUOptionButton.GPU_INDEX_AUTOMATIC], "gpu_selected gives the index")
	WindowSettingsServer.set_gpu_index(1)
	expect_equal(WindowSettingsServer.get_gpu_index(), 1, "the GPU is a window setting")
	expect(WindowSettingsServer.get_restart_required_names().has("gpu_index"), "a new GPU needs a restart")
	WindowSettingsServer.set_gpu_index(GPUOptionButton.GPU_INDEX_AUTOMATIC)
	gpus.queue_free()


func _test_windows() -> void:
	_selected.clear()
	var windows := WindowOptionButton.new()
	add_child(windows)
	var count := windows.item_count
	expect(count >= 1, "the root window is listed")
	expect_equal(windows.get_selected_window(), get_tree().root, "the root window is selected")
	var tool := Window.new()
	tool.title = "Tool window"
	add_child(tool)
	await get_tree().process_frame
	expect_equal(windows.item_count, count + 1, "a new window is listed in the next frame")
	windows.window_selected.connect(_on_selected)
	windows.select(count)
	windows.item_selected.emit(count)
	expect_equal(_selected, [tool], "window_selected gives the window")
	tool.free()
	await get_tree().process_frame
	expect_equal(windows.item_count, count, "a removed window leaves the list")
	windows.queue_free()


func _test_input_actions() -> void:
	_selected.clear()
	var actions := InputActionOptionButton.new()
	add_child(actions)
	expect(not actions.show_builtin_actions, "built-in actions are hidden by default")
	expect(not _has_item(actions, "ui_accept"), "ui_accept is hidden")
	actions.show_builtin_actions = true
	expect(_has_item(actions, "ui_accept"), "ui_accept is listed on request")
	InputMap.add_action("option_button_jump")
	await get_tree().process_frame
	expect(_has_item(actions, "option_button_jump"), "a new action is listed in the next frame")
	actions.action = &"option_button_jump"
	expect_equal(actions.get_item_text(actions.selected), "option_button_jump", "action selects its entry")
	actions.action_selected.connect(_on_selected)
	actions.item_selected.emit(actions.selected)
	expect_equal(_selected, [&"option_button_jump"], "action_selected gives the name")
	InputMap.erase_action("option_button_jump")
	await get_tree().process_frame
	expect(not _has_item(actions, "option_button_jump"), "an erased action leaves the list")
	actions.queue_free()


func _test_tts_voices() -> void:
	_selected.clear()
	var voices := TTSVoiceOptionButton.new()
	voices.voice_language = "en"
	add_child(voices)
	expect_equal(voices.voice_language, "en", "voice_language is stored")
	expect_equal(voices.get_item_metadata(0), "", "Default comes first")
	expect_equal(voices.disabled, not TTSVoiceOptionButton.is_tts_available(), "disabled without text-to-speech")
	voices.voice = "voice-that-does-not-exist"
	expect_equal(voices.get_item_metadata(voices.selected), "voice-that-does-not-exist", "a stored voice stays visible")
	voices.voice_selected.connect(_on_selected)
	voices.item_selected.emit(0)
	expect_equal(_selected, [""], "voice_selected gives the voice id")
	voices.queue_free()


func _has_item(button: OptionButton, text: String) -> bool:
	for index in button.item_count:
		if button.get_item_text(index) == text:
			return true
	return false
