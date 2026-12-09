extends Node
## Minimal example of Device Option Buttons: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Device-Option-Buttons


func _ready() -> void:
	# Picking the input device.
	var devices := InputDeviceOptionButton.new()
	devices.show_mouse = false
	devices.device_selected.connect(func(device: int) -> void: print("Player 1 device: ", device))
	add_child(devices)

	# Picking the screen.
	var screens := ScreenOptionButton.new()
	screens.screen_selected.connect(func(screen: int) -> void: print("Screen: ", screen))
	add_child(screens)

	# Picking the resolution.
	var sizes := ResolutionOptionButton.new()
	sizes.resolution_selected.connect(func(size: Vector2i) -> void: print("Window size: ", size))
	add_child(sizes)
	if OS.has_feature("mobile"):
		sizes.hide()

	# Picking the graphics preset.
	var presets := GraphicsPresetOptionButton.new()
	presets.preset_selected.connect(func(preset: String) -> void: print("Preset: ", preset))
	add_child(presets)

	print("Devices: ", devices.item_count, ", screens: ", screens.item_count, ", sizes: ", sizes.item_count, ", presets: ", presets.item_count)
	get_tree().quit()
