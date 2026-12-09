extends FeatureTest
## Full API test of the Audio Waveform (AudioWaveform, AudioWaveformData): peaks, source rule, time window, click, empty state. Same tests as scripts/cs/Test.cs.

var _clicked: Array[float] = []


func _on_position_clicked(time: float) -> void:
	_clicked.append(time)


func _run_tests() -> void:
	await _test_data()
	_test_control()
	_test_empty_state()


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
