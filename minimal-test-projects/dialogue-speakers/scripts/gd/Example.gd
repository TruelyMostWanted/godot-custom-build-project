extends Node
## Minimal example of Dialogue Speakers: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Dialogue-Speakers


func _ready() -> void:
	# Describe a speaker.
	var anna := DialogueSpeaker.new()
	anna.id = &"anna"
	anna.display_name = "Anna"
	anna.color = Color.CORAL
	anna.portrait_path = "res://icon.svg"

	# Give the speaker a text-to-speech voice.
	var voice := TTSPersona.new()
	voice.language = "en"
	voice.rate = 1.1
	anna.tts_persona = voice

	# Collect the speakers of the game.
	var ben := DialogueSpeaker.new()
	ben.id = &"ben"
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(anna)
	speakers.add_speaker(ben)
	print("Problems: ", speakers.validate())

	# Use them in the project (normally set in audio/subtitles/speakers).
	SubtitleServer.speakers_changed.connect(_on_speakers_changed)
	SubtitleServer.speakers = speakers

	# Show a line: name, color and portrait come from the speaker.
	var speaker: DialogueSpeaker = SubtitleServer.speakers.get_speaker(&"anna")
	var name_text: String = speaker.get_translated_name()
	var portrait: Texture2D = speaker.load_portrait()
	print("Name: ", name_text, " color: ", speaker.color, " portrait: ", portrait)

	# Subtitles name the speaker by id.
	var segment := SubtitleSegment.new()
	segment.text = "Hello!"
	segment.speaker = &"anna"
	print("Subtitle speaker: ", SubtitleServer.get_display_speaker(null, segment))

	# Speak a line without a recording with the speaker's voice.
	print("Persona registered: ", TTSServer.has_persona(&"anna"))
	if TTSServer.is_available():
		TTSServer.speak_with_persona("Hello!", &"anna")

	SubtitleServer.speakers = null
	get_tree().quit()


func _on_speakers_changed(speakers: DialogueSpeakers) -> void:
	print("Speakers: ", speakers.get_ids())
