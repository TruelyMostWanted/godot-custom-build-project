extends FeatureTest
## Full API test of the Audio Device Option Button (AudioDeviceOptionButton): lists, kinds, stored devices, settings. Same tests as scripts/cs/Test.cs.

var _selected: Array[String] = []


func _on_device_selected(device: String) -> void:
	_selected.append(device)


func _run_tests() -> void:
	# The devices of the system.
	for kind in [AudioDeviceOptionButton.KIND_OUTPUT, AudioDeviceOptionButton.KIND_INPUT]:
		var devices := AudioDeviceOptionButton.get_system_devices(kind)
		expect(devices.size() >= 1 and devices[0] == "Default", "Default comes first (kind %d)" % kind)
		expect(devices.find("Default", 1) < 0, "Default is listed once (kind %d)" % kind)

	# The list is built when the button enters the tree.
	var menu := AudioDeviceOptionButton.new()
	expect(menu.item_count == 0, "empty before the tree")
	add_child(menu)
	expect(menu.get_devices() == AudioDeviceOptionButton.get_system_devices(AudioDeviceOptionButton.KIND_OUTPUT), "the output devices are listed")
	expect(menu.item_count == menu.get_devices().size(), "one entry per device")
	expect(menu.device == "Default" and menu.selected == 0, "Default is selected")
	expect(menu.device_kind == AudioDeviceOptionButton.KIND_OUTPUT, "output is the default kind")
	menu.device_kind = AudioDeviceOptionButton.KIND_INPUT
	expect(menu.get_devices() == AudioDeviceOptionButton.get_system_devices(AudioDeviceOptionButton.KIND_INPUT), "the kind switches the list")
	menu.device_kind = AudioDeviceOptionButton.KIND_OUTPUT

	# A stored device that is not plugged in stays visible.
	menu.device_selected.connect(_on_device_selected)
	menu.device = "Headset (unplugged)"
	expect(menu.get_devices().has("Headset (unplugged)"), "an unknown device is added")
	expect(menu.get_item_text(menu.selected) == "Headset (unplugged)", "the unknown device is selected")
	menu.item_selected.emit(0)
	expect(menu.device == "Default", "selecting an entry sets the device")
	expect(_selected == ["Default"], "device_selected is emitted")
	menu.device = ""
	expect(menu.device == "Default", "an empty name is Default")

	# Bound to the settings.
	var bound := AudioDeviceOptionButton.new()
	bound.apply_to_settings = true
	add_child(bound)
	expect(bound.apply_to_settings, "apply_to_settings is stored")
	bound.item_selected.emit(0)
	expect(AudioDeviceSettingsServer.get_output_device() == "Default", "the settings keep Default")
	expect(bound.device == AudioDeviceSettingsServer.get_output_device(), "the button shows the device of the settings")

	menu.queue_free()
	bound.queue_free()
