extends Node
## Minimal example of Audio Device Option Button: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Audio-Device-Option-Button


func _ready() -> void:
	# Adding the menu.
	var output := AudioDeviceOptionButton.new()
	output.device_kind = AudioDeviceOptionButton.KIND_OUTPUT
	output.device_selected.connect(func(device: String) -> void: print("Output: ", device))
	add_child(output)

	# The microphone.
	var input := AudioDeviceOptionButton.new()
	input.device_kind = AudioDeviceOptionButton.KIND_INPUT
	add_child(input)

	# Saving the choice.
	var saved := AudioDeviceOptionButton.new()
	saved.apply_to_settings = true
	add_child(saved)

	get_tree().quit()
