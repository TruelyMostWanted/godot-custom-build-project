extends Node
## Minimal example of Dialogue And Cutscenes: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Dialogue-And-Cutscenes


func _ready() -> void:
	# Speakers: Ben has no recordings, so his lines are spoken by text to speech
	var anna := DialogueSpeaker.new()
	anna.id = &"anna"
	anna.display_name = "Anna"
	var ben := DialogueSpeaker.new()
	ben.id = &"ben"
	ben.display_name = "Ben"
	ben.tts_persona = TTSPersona.new()
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(anna)
	speakers.add_speaker(ben)
	SubtitleServer.speakers = speakers

	# Line with a recorded voice (the file and the voice_player are left out: no audio in a headless run)
	var ready_line := DialogueLineNode.new()
	ready_line.speaker = &"anna"
	ready_line.text = "Ready?"
	ready_line.voice_path = "res://voice/anna_ready.ogg"

	# Line without a recording: the speaker's persona speaks it
	var go_line := DialogueLineNode.new()
	go_line.speaker = &"ben"
	go_line.text = "Let's go."
	print("Voice sources: ", ready_line.get_voice_source(), ", ", go_line.get_voice_source())

	# Scene cutscene
	var door := Cutscene.new()
	door.scene_path = "res://dialogue-and-cutscenes/packed-scenes/door.tscn"
	door.animation = &"open"
	var door_node := FlowCutsceneNode.new()
	door_node.cutscene = door
	print("Door source: ", door.get_source(), ", length: ", door.get_length())

	# Choice
	var follow := DialogueOption.new()
	follow.text = "Follow"
	var stay := DialogueOption.new()
	stay.text = "Stay"
	var choice := DialogueChoiceNode.new()
	choice.options = [follow, stay]

	# Video cutscene (one audio track per voice language)
	var ending := Cutscene.new()
	ending.video_path = "res://dialogue-and-cutscenes/resources/clip.ogv"
	ending.video_audio_locales = PackedStringArray(["en", "de", "fr"])
	var ending_node := FlowCutsceneNode.new()
	ending_node.cutscene = ending
	TranslationServer.set_locale_for("audio", "de")
	print("Audio track: ", ending.get_video_audio_track())
	print("Problems: ", ending.validate())
	TranslationServer.clear_locale_for("audio")

	# Graph: ready -> go -> door -> choice [Follow -> ending, Stay -> end]
	var graph := FlowGraph.new()
	var start_id := graph.add_node(FlowStartNode.new())
	var ready_id := graph.add_node(ready_line)
	var go_id := graph.add_node(go_line)
	var door_id := graph.add_node(door_node)
	var choice_id := graph.add_node(choice)
	var ending_id := graph.add_node(ending_node)
	var end_id := graph.add_node(FlowEndNode.new())
	graph.connect_nodes(start_id, &"out", ready_id, &"in")
	graph.connect_nodes(ready_id, &"out", go_id, &"in")
	graph.connect_nodes(go_id, &"out", door_id, &"in")
	graph.connect_nodes(door_id, &"out", choice_id, &"in")
	graph.connect_nodes(choice_id, choice.get_option_port(0), ending_id, &"in")
	graph.connect_nodes(choice_id, choice.get_option_port(1), end_id, &"in")

	# The nodes of the game scene, wired once
	var video := VideoStreamPlayer.new()
	video.name = "Video"
	add_child(video)
	var subtitle_player := SubtitlePlayer.new()
	subtitle_player.name = "SubtitlePlayer"
	add_child(subtitle_player)
	var cutscenes := CutscenePlayer.new()
	cutscenes.name = "CutscenePlayer"
	cutscenes.video_player = ^"../Video"
	cutscenes.subtitle_player = ^"../SubtitlePlayer"
	add_child(cutscenes)
	var player := FlowGraphPlayer.new()
	player.name = "FlowGraphPlayer"
	player.graph = graph
	player.cutscene_player = ^"../CutscenePlayer"
	add_child(player)

	# Play: the lines wait for advance(), the door cutscene takes over, then the choice waits
	player.play()
	var playback := player.get_playback()
	playback.advance()
	playback.advance()
	await cutscenes.started
	print("Door cutscene playing: ", cutscenes.is_playing())

	# Skipping applies the end state and the graph goes on
	cutscenes.skipped.connect(func(): print("Skipped"))
	cutscenes.skip()
	print("At the choice: ", playback.get_current_node() is DialogueChoiceNode)
	playback.choose(1)
	print("Dialogue finished: ", not player.is_playing())

	# An animation without a cutscene
	var open := FlowAnimationNode.new()
	open.animation = &"door/open"
	open.wait_until_finished = false
	print("Animation node: ", open.animation, ", waits: ", open.wait_until_finished)

	get_tree().quit()
