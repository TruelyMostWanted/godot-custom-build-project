extends Node
## Minimal example of Audio Bus Slider: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Audio-Bus-Slider


func _ready() -> void:
	# A slider for the Master bus, 0 to 100 percent
	var slider := AudioBusHSlider.new()
	slider.bus_name = &"Master"
	add_child(slider)
	print("Slider value: ", slider.value)

	# Decibel instead of percent, not saved
	var decibel := AudioBusVSlider.new()
	decibel.bus_name = &"Master"
	decibel.display_mode = AudioBusVSlider.DISPLAY_DECIBEL
	decibel.store = false
	add_child(decibel)
	print("Decibel range: ", decibel.min_value, " to ", decibel.max_value)

	# Mute at zero and a mute button
	slider.mute_on_zero = true
	slider.toggle_mute()
	slider.toggle_mute()
	get_tree().quit()
