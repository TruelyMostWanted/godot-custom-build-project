extends FeatureTest
## Test of Subtitles Dock (#487): the subtitle the dock starts from for a dialogue line, saved next to the voice the
## way the dock saves it, is the file a SubtitlePlayer finds. The dock itself is covered by the editor playtest and the
## engine's unit tests. Same tests as scripts/cs/Test.cs.

const DIR := "user://subtitles-dock"
const VOICE := DIR + "/anna_ready.tres"
const SIDECAR := DIR + "/anna_ready.srt"


func _run_tests() -> void:
	_prepare()
	_test_line_subtitle()
	_test_sidecar_saved()
	await _test_player_finds_sidecar()
	_test_video_cutscene()


func _prepare() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	DirAccess.remove_absolute(SIDECAR)
	var voice := AudioStreamWAV.new()
	voice.format = AudioStreamWAV.FORMAT_8_BITS
	voice.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(16000)
	voice.data = data
	expect_equal(ResourceSaver.save(voice, VOICE), OK, "the 2 s voice is saved")


func _make_line() -> DialogueLineNode:
	var line := DialogueLineNode.new()
	line.speaker = &"anna"
	line.text = "Ready?"
	line.voice_path = VOICE
	return line


func _test_line_subtitle() -> void:
	var line := _make_line()
	expect_equal(line.get_voice_source(), DialogueLineNode.VOICE_SOURCE_STREAM, "a line with voice_path has a recorded voice")
	var subtitle := line.to_subtitle()
	expect_equal(subtitle.get_segment_count(), 1, "the line text is one segment")
	var segment := subtitle.get_segment(0)
	expect_equal(segment.text, "Ready?", "the segment has the line text")
	expect_equal(segment.speaker, &"anna", "the segment has the line speaker")
	expect_equal(segment.start_time, 0.0, "the segment starts with the voice")
	expect(is_equal_approx(segment.end_time, 2.0), "the segment ends with the voice")
	expect(subtitle.auto_translate, "the subtitle translates the line text when it is shown")


func _test_sidecar_saved() -> void:
	var line := _make_line()
	var subtitle := line.to_subtitle()
	subtitle.get_segment(0).end_time = 0.8
	var path := line.voice_path.get_basename() + ".srt"
	expect_equal(path, SIDECAR, "the sidecar is next to the voice")
	expect_equal(ResourceSaver.save(subtitle, path), OK, "the sidecar is saved")
	expect(ResourceLoader.exists(SIDECAR, "Subtitle"), "the sidecar loads as a Subtitle")
	var loaded: Subtitle = ResourceLoader.load(SIDECAR, "Subtitle", ResourceLoader.CACHE_MODE_IGNORE)
	expect_equal(loaded.get_segment(0).text, "Ready?", "the saved text")
	expect(is_equal_approx(loaded.get_segment(0).end_time, 0.8), "the saved timing")


func _test_player_finds_sidecar() -> void:
	var line := _make_line()
	var audio := AudioStreamPlayer.new()
	add_child(audio)
	audio.stream = line.load_voice()
	expect_equal(audio.stream.subtitle_path, "", "the voice has no subtitle_path: the sidecar is found by its name")
	var player := SubtitlePlayer.new()
	add_child(player)
	player.sync_node = player.get_path_to(audio)
	audio.play()
	for i: int in 3:
		await get_tree().process_frame
	var shown := player.get_playback().get_subtitle()
	expect(shown != null, "SubtitlePlayer loads the sidecar of the voice")
	if shown != null:
		expect_equal(shown.get_segment(0).text, "Ready?", "SubtitlePlayer shows the line text")
	audio.queue_free()
	player.queue_free()


func _test_video_cutscene() -> void:
	var cutscene := Cutscene.new()
	cutscene.video_path = "res://cutscenes/ending.ogv"
	expect_equal(cutscene.get_source(), Cutscene.SOURCE_VIDEO, "a cutscene with video_path is a video cutscene (opens in the dock)")
	cutscene.video_path = ""
	cutscene.scene_path = "res://door.tscn"
	expect_equal(cutscene.get_source(), Cutscene.SOURCE_SCENE, "a scene cutscene brings its subtitles with its audio keys")
