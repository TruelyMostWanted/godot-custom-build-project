extends FeatureTest
## Full API test of Dialogue Speakers (DialogueSpeaker, DialogueSpeakers, SubtitleServer.speakers): every method,
## property and signal. Same tests as scripts/cs/Test.cs.

var _changes: Array = []


func _run_tests() -> void:
	_test_speaker()
	_test_speakers()
	_test_validate()
	_test_translatable_strings()
	_test_server()
	_test_personas()
	_test_label()
	SubtitleServer.speakers = null


func _make_speaker(id: StringName, display_name := "") -> DialogueSpeaker:
	var speaker := DialogueSpeaker.new()
	speaker.id = id
	speaker.display_name = display_name
	return speaker


func _test_speaker() -> void:
	var speaker := DialogueSpeaker.new()
	expect_equal(speaker.id, &"", "id is empty by default")
	expect_equal(speaker.display_name, "", "display_name is empty by default")
	expect_equal(speaker.portrait_path, "", "portrait_path is empty by default")
	expect_equal(speaker.color, Color(0, 0, 0, 0), "color has alpha 0 (no color) by default")
	expect(speaker.tts_persona == null, "tts_persona is null by default")
	speaker.id = &"anna"
	expect_equal(speaker.get_translated_name(), "anna", "without display_name the id is the name")
	speaker.display_name = "Anna Smith"
	expect_equal(speaker.get_translated_name(), "Anna Smith", "display_name is the name")
	expect(speaker.load_portrait() == null, "no portrait without a path")
	speaker.portrait_path = "res://icon.svg"
	var portrait: Texture2D = speaker.load_portrait()
	expect(portrait != null, "load_portrait loads the texture")
	speaker.color = Color.CORAL
	expect_equal(speaker.color, Color.CORAL, "color is stored")
	var persona := TTSPersona.new()
	speaker.tts_persona = persona
	expect(speaker.tts_persona == persona, "tts_persona is stored")
	var changed := [0]
	speaker.changed.connect(func(): changed[0] += 1)
	persona.rate = 1.5
	expect_equal(changed[0], 1, "a persona change is a speaker change")


func _test_speakers() -> void:
	var speakers := DialogueSpeakers.new()
	expect(speakers.speakers.is_empty(), "a new list is empty")
	var anna := _make_speaker(&"anna", "Anna")
	speakers.add_speaker(anna)
	speakers.add_speaker(_make_speaker(&"ben"))
	expect(speakers.has_speaker(&"anna"), "has_speaker finds anna")
	expect(speakers.has_speaker(&"ANNA"), "ids ignore case")
	expect_equal(speakers.get_speaker(&"Anna").id, &"anna", "the id stays as written")
	expect(not speakers.has_speaker(&"carl"), "has_speaker without carl")
	expect(speakers.get_speaker(&"anna") == anna, "get_speaker returns the speaker")
	expect(speakers.get_speaker(&"carl") == null, "get_speaker returns null for unknown ids")
	expect_equal(speakers.get_ids(), PackedStringArray(["anna", "ben"]), "get_ids in list order")
	var changed := [0]
	speakers.changed.connect(func(): changed[0] += 1)
	anna.color = Color.RED
	expect_equal(changed[0], 1, "a speaker change is a list change")
	speakers.remove_speaker(&"anna")
	expect(not speakers.has_speaker(&"anna"), "remove_speaker removes")
	expect_equal(speakers.speakers.size(), 1, "one speaker left")
	speakers.speakers = [anna]
	expect_equal(speakers.get_ids(), PackedStringArray(["anna"]), "speakers can be set as an array")


func _test_validate() -> void:
	var speakers := DialogueSpeakers.new()
	speakers.speakers = [_make_speaker(&"anna"), null, _make_speaker(&""), _make_speaker(&"ANNA"), _make_speaker(&"a,b")]
	var problems: PackedStringArray = speakers.validate()
	expect_equal(problems.size(), 4, "four problems")
	expect_equal(problems[0], "Speaker 1 is empty.", "empty slot")
	expect_equal(problems[1], "Speaker 2 has no id.", "empty id")
	expect_equal(problems[2], "Speakers 0 and 3 use the same id \"ANNA\" (ids ignore case).", "duplicate id ignoring case")
	expect_equal(problems[3], "Speaker 4: the id \"a,b\" contains \",\" or \":\".", "separator in an id")
	var subtitle := Subtitle.new()
	var segment := SubtitleSegment.new()
	segment.end_time = 1.0
	segment.text = "Hi"
	segment.speaker = &"carl"
	subtitle.add_segment(segment)
	SubtitleServer.speakers = speakers
	expect_equal(subtitle.validate().unknown_speaker_segments, PackedInt32Array([0]), "Subtitle.validate reports unknown speakers")
	SubtitleServer.speakers = null


func _test_translatable_strings() -> void:
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(_make_speaker(&"anna", "SPEAKER_ANNA"))
	speakers.add_speaker(_make_speaker(&"ben"))
	var strings: Array = speakers.get_translatable_strings()
	expect_equal(strings.size(), 2, "one POT entry per speaker")
	expect_equal(strings[0], PackedStringArray(["SPEAKER_ANNA", "speaker", "", "Speaker name (anna)"]), "display name with context speaker")
	expect_equal(strings[1], PackedStringArray(["ben", "speaker", "", "Speaker name (ben)"]), "id when the display name is empty")


func _test_server() -> void:
	expect(SubtitleServer.speakers != null, "SubtitleServer.speakers is never null")
	expect(ProjectSettings.has_setting("audio/subtitles/speakers"), "the project setting exists")
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(_make_speaker(&"anna", "Anna Smith"))
	_changes.clear()
	SubtitleServer.speakers_changed.connect(_on_speakers_changed)
	SubtitleServer.speakers = speakers
	expect(SubtitleServer.speakers == speakers, "speakers is set")
	expect_equal(_changes.size(), 1, "speakers_changed on set")
	speakers.get_speaker(&"anna").color = Color.BLUE
	expect_equal(_changes.size(), 2, "speakers_changed on a speaker change")
	var segment := SubtitleSegment.new()
	segment.text = "Hello"
	segment.speaker = &"anna"
	expect_equal(SubtitleServer.get_display_speaker(null, segment), "Anna Smith", "get_display_speaker uses the display name")
	expect_equal(SubtitleServer.get_display_text(null, segment), "Hello", "get_display_text stays the line")
	segment.speaker = &"carl"
	expect_equal(SubtitleServer.get_display_speaker(null, segment), "carl", "unknown speakers show their id")
	SubtitleServer.speakers = null
	expect(SubtitleServer.speakers != null and SubtitleServer.speakers.speakers.is_empty(), "null sets an empty list")
	SubtitleServer.speakers_changed.disconnect(_on_speakers_changed)
	SubtitleServer.load_project_speakers()
	expect(SubtitleServer.speakers != null, "load_project_speakers keeps a list")


func _test_personas() -> void:
	var persona := TTSPersona.new()
	persona.persona_name = &"robot"
	persona.rate = 1.5
	var unit := _make_speaker(&"unit")
	unit.tts_persona = persona
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(unit)
	speakers.add_speaker(_make_speaker(&"anna"))
	SubtitleServer.speakers = speakers
	expect(TTSServer.has_persona(&"unit"), "the persona is registered under the speaker id")
	expect(not TTSServer.has_persona(&"anna"), "a speaker without persona registers none")
	var registered: TTSPersona = TTSServer.get_persona(&"unit")
	expect_equal(registered.persona_name, &"unit", "the copy is named after the speaker")
	expect(is_equal_approx(registered.rate, 1.5), "the copy has the persona's settings")
	persona.rate = 0.5
	expect(is_equal_approx(TTSServer.get_persona(&"unit").rate, 0.5), "edits are registered again")
	SubtitleServer.speakers = null
	expect(not TTSServer.has_persona(&"unit"), "the persona is removed with the speakers")
	var game_persona := TTSPersona.new()
	game_persona.persona_name = &"unit"
	TTSServer.add_persona(game_persona)
	SubtitleServer.speakers = speakers
	expect(TTSServer.get_persona(&"unit") == game_persona, "a persona of the game is not overwritten")
	SubtitleServer.speakers = null
	expect(TTSServer.get_persona(&"unit") == game_persona, "a persona of the game is not removed")
	TTSServer.remove_persona(&"unit")


func _test_label() -> void:
	var anna := _make_speaker(&"anna", "Anna Smith")
	anna.color = Color(0, 1, 0)
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(anna)
	SubtitleServer.speakers = speakers
	var subtitle := Subtitle.new()
	var segment := SubtitleSegment.new()
	segment.start_time = 0.0
	segment.end_time = 5.0
	segment.text = "Hello"
	segment.speaker = &"anna"
	subtitle.add_segment(segment)
	var player := SubtitlePlayer.new()
	player.subtitle = subtitle
	add_child(player)
	var label := SubtitleLabel.new()
	label.follow_accessibility_settings = false
	add_child(label)
	label.player = label.get_path_to(player)
	player.play(0.5)
	expect(label.get_subtitle_text().contains("[color=#00ff00ff]Anna Smith: Hello[/color]"), "SubtitleLabel uses the speaker name and color")
	label.queue_free()
	player.queue_free()


func _on_speakers_changed(speakers: DialogueSpeakers) -> void:
	_changes.append(speakers)
