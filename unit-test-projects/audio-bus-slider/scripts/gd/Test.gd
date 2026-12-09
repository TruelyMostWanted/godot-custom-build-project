extends FeatureTest
## Full API test of Audio Bus Slider: every method, property and enum. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "SliderMusic")
	_test_horizontal()
	_test_vertical()
	_test_decibel()
	_test_store()
	_test_outside_change()
	_test_unknown_bus()
	_test_mute()
	# The test bus leaves no stored record behind; removed first, so the layout change warns about no missing bus.
	var record := AudioBusSettingsServer.find_record("SliderMusic")
	if record >= 0:
		AudioBusSettingsServer.remove_record(record)
		AudioBusSettingsServer.save()
	AudioServer.remove_bus(AudioServer.bus_count - 1)


func _bus() -> int:
	return AudioServer.get_bus_index("SliderMusic")


func _test_horizontal() -> void:
	var slider := AudioBusHSlider.new()
	slider.bus_name = &"SliderMusic"
	slider.store = false
	# A Range emits value_changed only inside the tree, like a slider of a settings menu.
	add_child(slider)
	expect_equal(slider.display_mode, AudioBusHSlider.DISPLAY_LINEAR, "default display mode")
	expect_equal(slider.max_value, 100.0, "linear maximum")
	slider.value = 50.0
	expect(is_equal_approx(AudioServer.get_bus_volume_linear(_bus()), 0.5), "50 percent is linear 0.5")
	slider.free()


func _test_vertical() -> void:
	var slider := AudioBusVSlider.new()
	slider.bus_name = &"SliderMusic"
	slider.store = false
	add_child(slider)
	slider.value = 100.0
	expect(is_equal_approx(AudioServer.get_bus_volume_db(_bus()), 0.0), "100 percent is 0 dB")
	slider.free()


func _test_decibel() -> void:
	var slider := AudioBusHSlider.new()
	slider.bus_name = &"SliderMusic"
	slider.store = false
	add_child(slider)
	AudioServer.set_bus_volume_db(_bus(), 0.0)
	slider.display_mode = AudioBusHSlider.DISPLAY_DECIBEL
	expect(is_equal_approx(AudioServer.get_bus_volume_db(_bus()), 0.0), "switching the mode keeps the bus volume")
	slider.display_mode = AudioBusHSlider.DISPLAY_LINEAR
	expect(is_equal_approx(AudioServer.get_bus_volume_db(_bus()), 0.0), "switching back keeps the bus volume")
	slider.display_mode = AudioBusHSlider.DISPLAY_DECIBEL
	expect_equal(slider.min_value, -80.0, "decibel minimum")
	expect_equal(slider.max_value, 24.0, "decibel maximum")
	slider.value = -12.0
	expect(is_equal_approx(AudioServer.get_bus_volume_db(_bus()), -12.0), "decibel value is written")
	slider.free()


func _test_store() -> void:
	var slider := AudioBusHSlider.new()
	slider.bus_name = &"SliderMusic"
	slider.display_mode = AudioBusHSlider.DISPLAY_DECIBEL
	add_child(slider)
	expect(slider.store, "store is on by default")
	slider.value = -9.0
	expect(is_equal_approx(AudioBusSettingsServer.get_bus_volume_db(&"SliderMusic"), -9.0), "the settings server has the value")
	slider.free()


func _test_outside_change() -> void:
	var first := AudioBusHSlider.new()
	var second := AudioBusHSlider.new()
	for slider in [first, second]:
		slider.bus_name = &"SliderMusic"
		slider.display_mode = AudioBusHSlider.DISPLAY_DECIBEL
		add_child(slider)
	first.value = -20.0
	expect(is_equal_approx(second.value, -20.0), "a second slider of the bus follows")
	first.free()
	second.free()


func _test_unknown_bus() -> void:
	var slider := AudioBusHSlider.new()
	slider.bus_name = &"NoSuchBus"
	add_child(slider)
	slider.value = 10.0
	expect(is_equal_approx(AudioServer.get_bus_volume_db(0), 0.0), "an unknown bus changes nothing")
	slider.toggle_mute()
	slider.free()


func _test_mute() -> void:
	var slider := AudioBusHSlider.new()
	slider.bus_name = &"SliderMusic"
	slider.store = false
	slider.mute_on_zero = true
	add_child(slider)
	slider.value = 30.0
	slider.value = 0.0
	expect(AudioServer.is_bus_mute(_bus()), "zero mutes the bus")
	slider.value = 30.0
	expect(not AudioServer.is_bus_mute(_bus()), "leaving zero unmutes it")
	slider.toggle_mute()
	expect(AudioServer.is_bus_mute(_bus()), "toggle_mute mutes")
	slider.toggle_mute()
	expect(not AudioServer.is_bus_mute(_bus()), "toggle_mute unmutes")
	slider.free()
