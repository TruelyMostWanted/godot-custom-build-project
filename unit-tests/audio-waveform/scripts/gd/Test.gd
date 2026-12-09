extends FeatureTest
## Full API test of the Audio Waveform (AudioWaveform, AudioWaveformData, AudioWaveformTexture): peaks, source rule, time window, click, empty state. Same tests as scripts/cs/Test.cs.

var _clicked: Array[float] = []


func _on_position_clicked(time: float) -> void:
	_clicked.append(time)


func _run_tests() -> void:
	await _test_data()
	_test_control()
	_test_empty_state()
	await _test_texture()


# Mono PCM16 at the mix rate: the first half is silent, the second half a constant 0.5.
func _make_stream(seconds: float) -> AudioStreamWAV:
	var rate := int(AudioServer.get_mix_rate())
	var frames := int(rate * seconds)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in range(int(frames * 0.5), frames):
		bytes.encode_s16(i * 2, 16384)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream


func _test_data() -> void:
	var empty := AudioWaveformData.create(AudioStreamGenerator.new())
	expect(empty.is_ready(), "a stream without a length is ready at once")
	expect_equal(empty.get_length(), 0.0, "no length")
	expect_equal(empty.get_max(0.0, 1.0), 0.0, "no peaks")

	var data := AudioWaveformData.create(_make_stream(1.0), 20)
	if not data.is_ready():
		await data.generated
	expect(data.is_ready(), "generated is emitted when done")
	expect(is_equal_approx(data.get_length(), 1.0), "the length of the stream")
	expect(absf(data.get_max(0.05, 0.4)) < 0.02, "the silent half has no peaks")
	expect(absf(data.get_max(0.6, 0.95) - 0.5) < 0.02, "the loud half has its maximum")
	expect(absf(data.get_min(0.6, 0.95) - 0.5) < 0.02, "the loud half has its minimum")


func _test_control() -> void:
	var player := AudioStreamPlayer.new()
	add_child(player)
	var waveform := AudioWaveform.new()
	waveform.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	add_child(waveform)
	waveform.size = Vector2(200, 50)

	expect_equal(waveform.frames_per_peak, 20, "frames_per_peak defaults to 20")
	expect(waveform.show_playhead, "the playhead is shown by default")
	expect(waveform.seek_on_click, "a click seeks by default")
	expect(not waveform.mirror, "not mirrored by default")
	waveform.mirror = true
	expect(waveform.mirror, "mirror is stored")
	waveform.frames_per_peak = 40
	expect_equal(waveform.frames_per_peak, 40, "frames_per_peak is stored")

	# The player wins over the stream.
	waveform.stream = _make_stream(2.0)
	player.stream = _make_stream(1.0)
	waveform.player = waveform.get_path_to(player)
	expect_equal(waveform.player, waveform.get_path_to(player), "player is stored")

	# The time window maps the width: 100 of 200 pixels in 0.5..1.0 s is 0.75 s.
	waveform.start_time = 0.5
	waveform.end_time = 1.0
	expect_equal(waveform.start_time, 0.5, "start_time is stored")
	expect_equal(waveform.end_time, 1.0, "end_time is stored")
	waveform.position_clicked.connect(_on_position_clicked)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(100, 25)
	get_viewport().push_input(click)
	expect(_clicked.size() == 1 and is_equal_approx(_clicked[0], 0.75), "position_clicked gives the time in the window")

	waveform.queue_free()
	player.queue_free()


func _test_empty_state() -> void:
	_clicked.clear()
	var waveform := AudioWaveform.new()
	waveform.stream = AudioStreamGenerator.new()
	add_child(waveform)
	waveform.size = Vector2(200, 50)
	waveform.position_clicked.connect(_on_position_clicked)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(100, 25)
	get_viewport().push_input(click)
	expect(_clicked.is_empty(), "a stream without a length gives no click and no error")
	waveform.queue_free()


# 100 x 101 px, red on black, over the 1 s stream: silence first, then a constant 0.5.
func _test_texture() -> void:
	var texture := AudioWaveformTexture.new()
	texture.stream = _make_stream(1.0)
	texture.width = 100
	texture.height = 101
	texture.color = Color.RED
	texture.background_color = Color.BLACK
	expect_equal(texture.get_size(), Vector2(100, 101), "the size is width x height")
	expect(texture.get_image() == null, "no image until the peaks are ready")
	await texture.changed
	var image := texture.get_image()
	expect_equal(image.get_size(), Vector2i(100, 101), "the image has the size of the texture")
	expect_equal(image.get_pixel(10, 50), Color.RED, "silence draws the centre line")
	expect_equal(image.get_pixel(90, 25), Color.RED, "0.5 draws the row at 0.5")
	expect_equal(image.get_pixel(90, 50), Color.BLACK, "0.5 does not draw the centre line")

	texture.mode = AudioWaveformTexture.MODE_VOLUME
	expect_equal(texture.mode, AudioWaveformTexture.MODE_VOLUME, "mode is stored")
	await texture.changed
	expect_equal(texture.get_image().get_pixel(90, 75), Color.RED, "volume fills up to the RMS")
	expect_equal(texture.get_image().get_pixel(90, 25), Color.BLACK, "volume is empty above the RMS")

	texture.mode = AudioWaveformTexture.MODE_WAVEFORM
	texture.begin_time = 0.5
	texture.end_time = 1.0
	expect_equal(texture.begin_time, 0.5, "begin_time is stored")
	expect_equal(texture.end_time, 1.0, "end_time is stored")
	await texture.changed
	expect_equal(texture.get_image().get_pixel(10, 25), Color.RED, "begin_time and end_time show the loud half only")

	texture.begin_time = 0.0
	texture.end_time = 0.0
	texture.channels = AudioWaveformTexture.CHANNELS_SEPARATE
	expect_equal(texture.channels, AudioWaveformTexture.CHANNELS_SEPARATE, "channels is stored")
	await texture.changed
	expect_equal(texture.get_image().get_pixel(10, 25), Color.RED, "the left band has its centre line")
	expect_equal(texture.get_image().get_pixel(10, 75), Color.RED, "the right band has its centre line")
	expect_equal(texture.get_image().get_pixel(10, 50), Color.BLACK, "the bands are apart")

	var empty := AudioWaveformTexture.new()
	empty.width = 8
	empty.height = 9
	empty.background_color = Color.BLUE
	empty.mode = AudioWaveformTexture.MODE_VOLUME
	empty.stream = AudioStreamGenerator.new()
	await empty.changed
	expect_equal(empty.get_image().get_pixel(4, 4), Color.BLUE, "a stream without a length draws the background only")
