extends FeatureTest
## Full API test of Dialogue And Cutscenes (Cutscene, CutscenePlayer, FlowCutsceneNode, FlowAnimationNode). Same tests as scripts/cs/Test.cs.
## A failed start (a missing animation or video) prints an error by design and is covered by the engine's unit tests.

const DOOR_SCENE := "res://dialogue-and-cutscenes/packed-scenes/door.tscn"
const DOOR_SAMPLE := "res://dialogue-and-cutscenes/resources/door_cutscene.tres"
const ENDING_SAMPLE := "res://dialogue-and-cutscenes/resources/ending_cutscene.tres"

var _events: Array = []


func _run_tests() -> void:
	_test_cutscene_defaults()
	_test_cutscene_source()
	_test_cutscene_validate()
	_test_video_audio_track()
	_test_samples()
	_test_scene_length()
	_test_player_defaults()
	await _test_play_and_finish()
	await _test_skip()
	await _test_not_skippable()
	await _test_skip_input()
	await _test_scene_cutscene()
	await _test_flow_animation_node()
	await _test_flow_cutscene_node()


# A stage with a Target (Node2D), an AnimationPlayer "Animation" with "intro" (1 s: Target:position:x 0 -> 10, method keys at 0.5 s and 1 s),
# a SubtitlePlayer "Subtitles" and a CutscenePlayer "Cutscenes" that plays "intro".
func _make_stage() -> Node:
	var stage := Node.new()
	add_child(stage)
	var target := Node2D.new()
	target.name = "Target"
	stage.add_child(target)
	var animation_player := AnimationPlayer.new()
	animation_player.name = "Animation"
	stage.add_child(animation_player)
	var intro := Animation.new()
	intro.length = 1.0
	var value_track := intro.add_track(Animation.TYPE_VALUE)
	intro.track_set_path(value_track, ^"Target:position:x")
	intro.track_insert_key(value_track, 0.0, 0.0)
	intro.track_insert_key(value_track, 1.0, 10.0)
	var method_track := intro.add_track(Animation.TYPE_METHOD)
	intro.track_set_path(method_track, ^"Target")
	intro.track_insert_key(method_track, 0.5, {"method": "set_meta", "args": ["middle", true]})
	intro.track_insert_key(method_track, 1.0, {"method": "set_meta", "args": ["last", true]})
	var library := AnimationLibrary.new()
	library.add_animation(&"intro", intro)
	animation_player.add_animation_library(&"", library)
	var subtitles := SubtitlePlayer.new()
	subtitles.name = "Subtitles"
	stage.add_child(subtitles)
	var cutscenes := CutscenePlayer.new()
	cutscenes.name = "Cutscenes"
	cutscenes.animation_player = ^"../Animation"
	cutscenes.subtitle_player = ^"../Subtitles"
	var cutscene := Cutscene.new()
	cutscene.animation = &"intro"
	cutscenes.cutscene = cutscene
	stage.add_child(cutscenes)
	return stage


func _log_signals(cutscenes: CutscenePlayer) -> void:
	_events.clear()
	cutscenes.started.connect(func(): _events.append("started"))
	cutscenes.skipped.connect(func(): _events.append("skipped"))
	cutscenes.finished.connect(func(): _events.append("finished"))
	cutscenes.skip_progress.connect(func(ratio: float): _events.append("progress %.1f" % ratio))


func _test_cutscene_defaults() -> void:
	var cutscene := Cutscene.new()
	expect_equal(cutscene.scene_path, "", "scene_path is empty by default")
	expect_equal(cutscene.animation, &"", "animation is empty by default")
	expect_equal(cutscene.video_path, "", "video_path is empty by default")
	expect_equal(cutscene.video_audio_locales.size(), 0, "video_audio_locales is empty by default")
	expect(cutscene.skippable, "skippable is true by default")
	expect_equal(cutscene.skip_hold_time, 0.0, "skip_hold_time is 0 by default")
	cutscene.skip_hold_time = -1.0
	expect_equal(cutscene.skip_hold_time, 0.0, "skip_hold_time is not negative")
	cutscene.skippable = false
	expect(not cutscene.skippable, "skippable can be turned off")


func _test_cutscene_source() -> void:
	var cutscene := Cutscene.new()
	expect_equal(cutscene.get_source(), Cutscene.SOURCE_NONE, "an empty cutscene has no source")
	cutscene.animation = &"intro"
	expect_equal(cutscene.get_source(), Cutscene.SOURCE_ANIMATION, "an animation is SOURCE_ANIMATION")
	expect_equal(cutscene.get_length(), -1.0, "the length of a current-scene animation is unknown")
	cutscene.scene_path = DOOR_SCENE
	expect_equal(cutscene.get_source(), Cutscene.SOURCE_SCENE, "a scene path is SOURCE_SCENE")
	cutscene.video_path = "res://video-files/resources/clip.ogv"
	expect_equal(cutscene.get_source(), Cutscene.SOURCE_VIDEO, "a video path wins over the scene")
	expect_equal(Cutscene.SOURCE_MAX, 4, "SOURCE_MAX is the size of the enum")


func _test_cutscene_validate() -> void:
	var cutscene := Cutscene.new()
	expect_equal(cutscene.validate().size(), 1, "nothing to play is a problem")
	cutscene.animation = &"intro"
	expect(cutscene.validate().is_empty(), "an animation is valid")
	cutscene.scene_path = DOOR_SCENE
	cutscene.video_path = "res://video-files/resources/clip.ogv"
	expect_equal(cutscene.validate().size(), 1, "a scene and a video at once is a problem")
	cutscene.scene_path = ""
	expect(cutscene.validate().is_empty(), "a video is valid")
	cutscene.video_audio_locales = PackedStringArray(["en", "en", ""])
	expect_equal(cutscene.validate().size(), 2, "a duplicate and an empty locale are problems")
	cutscene.video_path = ""
	cutscene.video_audio_locales = PackedStringArray(["en"])
	expect_equal(cutscene.validate().size(), 1, "locales without a video are a problem")


func _test_video_audio_track() -> void:
	var cutscene := Cutscene.new()
	cutscene.video_path = "res://video-files/resources/clip.ogv"
	expect_equal(cutscene.get_video_audio_track(), -1, "without locales the audio track stays as it is")
	cutscene.video_audio_locales = PackedStringArray(["en", "de", "fr"])
	TranslationServer.set_locale_for("audio", "fr")
	expect_equal(cutscene.get_video_audio_track(), 2, "the track of the audio locale")
	TranslationServer.set_locale_for("audio", "de_AT")
	expect_equal(cutscene.get_video_audio_track(), 1, "the parent locale picks the track")
	TranslationServer.set_locale_for("audio", "ja")
	expect_equal(cutscene.get_video_audio_track(), 0, "an unknown locale falls back to track 0")
	TranslationServer.clear_locale_for("audio")


func _test_samples() -> void:
	var door := load(DOOR_SAMPLE) as Cutscene
	expect_equal(door.get_source(), Cutscene.SOURCE_SCENE, "the sample door cutscene plays a scene")
	expect(door.validate().is_empty(), "the sample door cutscene is valid")
	var ending := load(ENDING_SAMPLE) as Cutscene
	expect_equal(ending.get_source(), Cutscene.SOURCE_VIDEO, "the sample ending cutscene plays a video")
	expect_equal(ending.video_audio_locales, PackedStringArray(["en", "de", "fr"]), "the sample ending has three audio tracks")
	expect_equal(ending.skip_hold_time, 1.0, "the sample ending needs a one second hold to skip")
	expect(ending.validate().is_empty(), "the sample ending cutscene is valid")


func _test_scene_length() -> void:
	var door := load(DOOR_SAMPLE) as Cutscene
	expect(is_equal_approx(door.get_length(), 0.5), "the length of the scene's animation is read without instancing it")
	var unknown := Cutscene.new()
	unknown.scene_path = DOOR_SCENE
	unknown.animation = &"missing"
	expect_equal(unknown.get_length(), -1.0, "an unknown animation has no length")


func _test_player_defaults() -> void:
	var cutscenes := CutscenePlayer.new()
	expect(cutscenes.cutscene == null, "cutscene is null by default")
	expect(cutscenes.animation_player.is_empty(), "animation_player is empty by default")
	expect(cutscenes.video_player.is_empty(), "video_player is empty by default")
	expect(cutscenes.subtitle_player.is_empty(), "subtitle_player is empty by default")
	expect(cutscenes.scene_parent.is_empty(), "scene_parent is empty by default")
	expect_equal(cutscenes.skip_action, &"ui_cancel", "skip_action is ui_cancel by default")
	expect(not cutscenes.is_playing(), "a new player does not play")
	cutscenes.skip()
	cutscenes.stop()
	expect(not cutscenes.is_playing(), "skip and stop do nothing without a cutscene")
	cutscenes.free()


func _test_play_and_finish() -> void:
	var stage := _make_stage()
	var cutscenes := stage.get_node("Cutscenes") as CutscenePlayer
	var animation_player := stage.get_node("Animation") as AnimationPlayer
	var subtitles := stage.get_node("Subtitles") as SubtitlePlayer
	_log_signals(cutscenes)
	cutscenes.prepare()
	cutscenes.play()
	expect_equal(_events, ["started"], "an animation of the current scene starts at once")
	expect(cutscenes.is_playing(), "is_playing is true while it plays")
	expect(animation_player.is_playing(), "the animation plays")
	expect_equal(animation_player.current_animation, "intro", "the animation of the cutscene plays")
	expect_equal(subtitles.sync_node, ^"../Animation", "the subtitles follow the animation")
	animation_player.advance(1.5)
	expect_equal(_events, ["started", "finished"], "a cutscene that plays to its end only emits finished")
	expect(not cutscenes.is_playing(), "it does not play after the end")
	expect(subtitles.sync_node.is_empty(), "the sync_node of the subtitles is restored")
	stage.queue_free()
	await get_tree().process_frame


func _test_skip() -> void:
	var stage := _make_stage()
	var cutscenes := stage.get_node("Cutscenes") as CutscenePlayer
	var animation_player := stage.get_node("Animation") as AnimationPlayer
	var target := stage.get_node("Target") as Node2D
	var subtitles := stage.get_node("Subtitles") as SubtitlePlayer
	_log_signals(cutscenes)
	cutscenes.play()
	_events.clear()
	cutscenes.skip()
	await get_tree().process_frame # method keys are deferred
	expect_equal(_events, ["skipped", "finished"], "skip emits skipped, then finished")
	expect(not cutscenes.is_playing(), "a skipped cutscene does not play")
	expect(not animation_player.is_playing(), "the animation stopped")
	expect(is_equal_approx(target.position.x, 10.0), "value tracks get their end values")
	expect(target.get_meta("last", false), "the last method key is called")
	expect(not target.get_meta("middle", false), "method keys in between are not called")
	expect(subtitles.sync_node.is_empty(), "the sync_node of the subtitles is restored")
	stage.queue_free()
	await get_tree().process_frame


func _test_not_skippable() -> void:
	var stage := _make_stage()
	var cutscenes := stage.get_node("Cutscenes") as CutscenePlayer
	_log_signals(cutscenes)
	cutscenes.cutscene.skippable = false
	cutscenes.play()
	_events.clear()
	cutscenes.skip()
	expect(cutscenes.is_playing(), "skip does nothing for a cutscene that is not skippable")
	expect_equal(_events, [], "no signal is emitted")
	cutscenes.stop()
	expect(not cutscenes.is_playing(), "stop ends it")
	expect_equal(_events, [], "stop emits no signal")
	stage.queue_free()
	await get_tree().process_frame


func _press(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	get_viewport().push_unhandled_input(event)


func _test_skip_input() -> void:
	var stage := _make_stage()
	var cutscenes := stage.get_node("Cutscenes") as CutscenePlayer
	_log_signals(cutscenes)
	cutscenes.play()
	_events.clear()
	_press(&"ui_cancel", true)
	expect_equal(_events, ["skipped", "finished"], "the skip action skips a cutscene on press")
	# With a hold time the action must be held: pressing starts the hold, releasing cancels it.
	cutscenes.cutscene.skip_hold_time = 5.0
	cutscenes.play()
	_events.clear()
	_press(&"ui_cancel", true)
	expect(cutscenes.is_playing(), "pressing the action is not enough with a hold time")
	_press(&"ui_cancel", false)
	expect(cutscenes.is_playing(), "releasing the action keeps the cutscene")
	expect(_events.has("progress 0.0"), "skip_progress reports 0.0 when the hold starts and ends")
	cutscenes.skip_action = &""
	_events.clear()
	_press(&"ui_cancel", true)
	expect(cutscenes.is_playing(), "an empty skip_action skips nothing")
	cutscenes.stop()
	stage.queue_free()
	await get_tree().process_frame


func _test_scene_cutscene() -> void:
	var cutscenes := CutscenePlayer.new()
	add_child(cutscenes)
	_log_signals(cutscenes)
	cutscenes.cutscene = load(DOOR_SAMPLE) as Cutscene
	cutscenes.prepare()
	cutscenes.play()
	expect(cutscenes.is_playing(), "is_playing is true while the scene loads")
	await cutscenes.started
	expect_equal(cutscenes.get_child_count(), 1, "the scene is instanced under the player")
	var door := cutscenes.get_child(0) as Node2D
	expect_equal(door.name, &"Door", "the instanced scene is the door")
	expect((door.get_node("AnimationPlayer") as AnimationPlayer).is_playing(), "its animation plays")
	cutscenes.skip()
	expect(is_equal_approx(door.position.x, 100.0), "skipping applies the end state of the scene's animation")
	expect_equal(_events, ["started", "skipped", "finished"], "started, skipped and finished")
	await get_tree().process_frame
	expect_equal(cutscenes.get_child_count(), 0, "the instanced scene is freed")
	# stop() while the scene loads cancels the load without signals.
	_events.clear()
	cutscenes.play()
	cutscenes.stop()
	expect(not cutscenes.is_playing(), "stop cancels a cutscene that still loads")
	expect_equal(_events, [], "stop emits no signal")
	cutscenes.queue_free()
	await get_tree().process_frame


# Start -> node -> End
func _make_graph(node: FlowNode) -> FlowGraph:
	var graph := FlowGraph.new()
	var start := graph.add_node(FlowStartNode.new())
	var id := graph.add_node(node)
	var end := graph.add_node(FlowEndNode.new())
	graph.connect_nodes(start, &"out", id, &"in")
	graph.connect_nodes(id, &"out", end, &"in")
	return graph


func _make_player(stage: Node) -> FlowGraphPlayer:
	var player := FlowGraphPlayer.new()
	player.animation_player = ^"../Animation"
	player.cutscene_player = ^"../Cutscenes"
	stage.add_child(player)
	return player


func _test_flow_animation_node() -> void:
	var node := FlowAnimationNode.new()
	expect_equal(node.animation, &"", "animation is empty by default")
	expect(node.wait_until_finished, "wait_until_finished is true by default")
	expect_equal(node.get_category(), "Scene", "the category is Scene")
	expect_equal(node.get_output_ports().size(), 1, "one flow output")
	expect_equal(node.get_configuration_warnings().size(), 1, "no animation is a configuration warning")
	node.animation = &"intro"
	expect(node.get_configuration_warnings().is_empty(), "an animation clears the warning")
	var stage := _make_stage()
	var animation_player := stage.get_node("Animation") as AnimationPlayer
	var player := _make_player(stage)
	player.graph = _make_graph(node)
	expect_equal(player.animation_player, ^"../Animation", "FlowGraphPlayer.animation_player is set")
	expect_equal(player.play(), OK, "play")
	expect(animation_player.is_playing(), "the node plays its animation")
	expect(player.is_playing(), "the graph waits for the animation")
	animation_player.advance(1.5)
	expect(not player.is_playing(), "the graph goes on when the animation ends")
	# Without waiting, the graph goes on at once and the animation runs on.
	node.wait_until_finished = false
	expect_equal(player.play(), OK, "play without waiting")
	expect(not player.is_playing(), "the graph does not wait")
	expect(animation_player.is_playing(), "the animation runs on")
	stage.queue_free()
	await get_tree().process_frame


func _test_flow_cutscene_node() -> void:
	var node := FlowCutsceneNode.new()
	expect(node.cutscene == null, "cutscene is null by default")
	expect_equal(node.get_category(), "Scene", "the category is Scene")
	expect_equal(node.get_configuration_warnings().size(), 1, "no cutscene is a configuration warning")
	var cutscene := Cutscene.new()
	node.cutscene = cutscene
	expect(node.cutscene == cutscene, "the node keeps its cutscene")
	expect_equal(node.get_configuration_warnings().size(), 1, "the problems of the cutscene are the warnings")
	cutscene.animation = &"intro"
	expect(node.get_configuration_warnings().is_empty(), "a valid cutscene clears the warnings")
	var stage := _make_stage()
	var cutscenes := stage.get_node("Cutscenes") as CutscenePlayer
	var player := _make_player(stage)
	player.graph = _make_graph(node)
	expect_equal(player.cutscene_player, ^"../Cutscenes", "FlowGraphPlayer.cutscene_player is set")
	expect_equal(player.play(), OK, "play")
	expect(cutscenes.is_playing(), "the node plays its cutscene on the cutscene player")
	expect(cutscenes.cutscene == cutscene, "the cutscene player got the cutscene of the node")
	cutscenes.skip()
	expect(not player.is_playing(), "a skipped cutscene continues the graph")
	expect_equal(player.play(), OK, "play again")
	expect(cutscenes.is_playing(), "the cutscene plays again")
	player.stop()
	expect(not cutscenes.is_playing(), "leaving the node early stops the cutscene")
	stage.queue_free()
	await get_tree().process_frame
