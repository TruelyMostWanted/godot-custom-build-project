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

	# Picking the GPU for the next start.
	var gpus := GPUOptionButton.new()
	gpus.gpu_selected.connect(func(index: int) -> void: print("GPU from the next start: ", index))
	add_child(gpus)

	# Picking a window.
	var windows := WindowOptionButton.new()
	windows.window_selected.connect(func(window: Window) -> void: print("Window: ", window.title))
	add_child(windows)

	# Picking an input action.
	var actions := InputActionOptionButton.new()
	actions.action_selected.connect(func(action: StringName) -> void: print("Rebind ", action))
	add_child(actions)

	# Picking a voice.
	var voices := TTSVoiceOptionButton.new()
	voices.voice_language = "en"
	voices.voice_selected.connect(func(voice: String) -> void: print("Voice: ", voice))
	add_child(voices)

	print("Devices: ", devices.item_count, ", screens: ", screens.item_count, ", sizes: ", sizes.item_count, ", GPUs: ", gpus.item_count, ", windows: ", windows.item_count, ", actions: ", actions.item_count, ", voices: ", voices.item_count)
	get_tree().quit()
