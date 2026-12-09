extends Node
## Minimal example of Audio Waveform: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Audio-Waveform


func _ready() -> void:
	# Showing the waveform of a player.
	var music := AudioStreamPlayer.new()
	music.stream = load("res://audio-files/resources/kept_tone.ogg")
	add_child(music)
	var waveform := AudioWaveform.new()
	waveform.custom_minimum_size = Vector2(400, 80)
	add_child(waveform)
	waveform.player = waveform.get_path_to(music)

	# Reacting to a click.
	waveform.position_clicked.connect(func(time: float) -> void: print("Clicked at ", time, " s"))

	# Showing a part of the stream.
	waveform.start_time = 0.0
	waveform.end_time = 0.5
	waveform.mirror = true

	# Reading the peaks without a control.
	var data := AudioWaveformData.create(music.stream)
	if not data.is_ready():
		await data.generated
	print("Length: ", data.get_length(), " s, loudest peak: ", data.get_max(0.0, data.get_length()))

	# Showing the waveform as a texture.
	var texture := AudioWaveformTexture.new()
	texture.stream = music.stream
	texture.width = 256
	texture.height = 64
	texture.mode = AudioWaveformTexture.MODE_VOLUME
	texture.color = Color.ORANGE
	var icon := TextureRect.new()
	icon.texture = texture
	add_child(icon)
	await texture.changed
	print("Texture ready: ", texture.get_size())

	get_tree().quit()
