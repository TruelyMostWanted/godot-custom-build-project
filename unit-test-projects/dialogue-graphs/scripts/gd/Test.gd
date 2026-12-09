extends FeatureTest
## Full API test of Dialogue Graphs (DialogueLineNode, DialogueChoiceNode, DialogueOption). Same tests as scripts/cs/Test.cs.

const BOX_SCENE := "res://scenes/dialogue_box_gd.tscn"
const SAMPLE_PATH := "res://resources/shop.tres"
const GRAPH_PATH := "user://dialogue_graphs_shop.tres"
const STATE_PATH := "user://dialogue_graphs_state.tres"
const NEWS_TEXT := "The king is coming, you have {gold} gold."
const VOICE_PATH := "user://dialogue_graphs_voice.tres"
const SUBTITLE_PATH := "user://dialogue_graphs_scene.vtt"

var _previous_speakers: DialogueSpeakers


func _run_tests() -> void:
	_setup_speakers()
	_test_line_node()
	_test_option()
	_test_choice_node()
	_test_translation()
	_test_conditions_and_once()
	_test_translatable_strings()
	_test_placeholders_and_plurals()
	_test_auto_advance()
	await _test_voice_player()
	_test_subtitle_path()
	_test_save_and_restore()
	_test_sample_graph()
	await _test_dialogue_box()
	SubtitleServer.speakers = _previous_speakers


# Start(0) -> Line(1) -> Choice(2) [buy: gold >= 10 -> End "bought"(3), chat (once) -> MoodLineNode(4) -> Choice, bye -> End "bye"(5)].
func _make_shop_graph() -> FlowGraph:
	var graph := FlowGraph.new()
	var gold := FlowVariable.new()
	gold.name = &"gold"
	gold.type = TYPE_INT
	gold.default_value = 5
	graph.variables = [gold]
	var start: int = graph.add_node(FlowStartNode.new())
	var hello := DialogueLineNode.new()
	hello.speaker = &"merchant"
	hello.text = "Welcome, traveler!"
	var hello_id: int = graph.add_node(hello)
	var buy := DialogueOption.new()
	buy.port = &"buy"
	buy.text = "Buy a sword"
	buy.condition = "gold >= 10"
	var chat := DialogueOption.new()
	chat.port = &"chat"
	chat.text = "Any news?"
	chat.once = true
	var bye := DialogueOption.new()
	bye.text = "Bye"
	var choice := DialogueChoiceNode.new()
	choice.options = [buy, chat, bye]
	var choice_id: int = graph.add_node(choice)
	var bought := FlowEndNode.new()
	bought.end_name = &"bought"
	var bought_id: int = graph.add_node(bought)
	var news := MoodLineNode.new()
	news.speaker = &"merchant"
	news.text = NEWS_TEXT
	news.mood = "worried"
	var news_id: int = graph.add_node(news)
	var left := FlowEndNode.new()
	left.end_name = &"bye"
	var left_id: int = graph.add_node(left)
	graph.connect_nodes(start, &"out", hello_id, &"in")
	graph.connect_nodes(hello_id, &"out", choice_id, &"in")
	graph.connect_nodes(choice_id, &"buy", bought_id, &"in")
	graph.connect_nodes(choice_id, &"chat", news_id, &"in")
	graph.connect_nodes(news_id, &"out", choice_id, &"in")
	graph.connect_nodes(choice_id, choice.get_option_port(2), left_id, &"in")
	return graph


func _test_line_node() -> void:
	var line := DialogueLineNode.new()
	expect_equal(line.get_title(), "Dialogue Line", "the line title")
	expect_equal(line.get_inline_properties(), PackedStringArray(["speaker", "text"]), "speaker and text are inline properties")
	line.speaker = &"hero"
	expect_equal(line.get_translated_speaker_name(), "hero", "get_translated_speaker_name falls back to the speaker id")
	line.speaker = &"merchant"
	expect_equal(line.get_translated_speaker_name(), "Merchant", "get_translated_speaker_name uses SubtitleServer.speakers")
	expect_equal(line.advance_mode, DialogueLineNode.ADVANCE_MODE_INPUT, "advance_mode defaults to input")
	line.advance_delay = -1.0
	expect_equal(line.advance_delay, 0.0, "advance_delay is not negative")
	line.portrait_path = "res://portraits/merchant_happy.png"
	expect_equal(line.portrait_path, "res://portraits/merchant_happy.png", "portrait_path keeps the path")
	expect_equal(line.get_voice_source(), DialogueLineNode.VOICE_SOURCE_NONE, "no voice and no persona: text only")
	expect(line.load_voice() == null, "load_voice without voice_path is null")
	line.speaker = &"robot"
	expect_equal(line.get_voice_source(), DialogueLineNode.VOICE_SOURCE_TTS, "a speaker with a TTS persona: TTS")
	line.voice_path = _save_voice()
	expect_equal(line.get_voice_source(), DialogueLineNode.VOICE_SOURCE_STREAM, "recorded audio wins")
	expect(line.load_voice() is AudioStream, "load_voice loads the stream when asked")


func _test_placeholders_and_plurals() -> void:
	var blackboard := FlowBlackboard.new()
	blackboard.set_variable(&"coins", 3)
	TextInsertionServer.set_value(&"hero", "Ann")
	TextInsertionServer.set_value(&"coins", 99)
	var line := DialogueLineNode.new()
	line.text = "{hero} has {coins} coins."
	expect_equal(line.get_translated_text(), "Ann has 99 coins.", "placeholders from TextInsertionServer")
	expect_equal(line.get_translated_text(blackboard), "Ann has 3 coins.", "the blackboard comes first")
	var catalog := TextLocalizationCatalog.new()
	catalog.set_channel(&"subtitles")
	var locale: String = TranslationServer.get_locale_for(&"subtitles")
	catalog.set_plural_rule(locale, "nplurals=2; plural=(n != 1);")
	catalog.set_plural_texts(&"DLG_COINS", locale, PackedStringArray(["You found {coins} coin.", "You found {coins} coins."]))
	TextLocalizationServer.add_catalog(catalog, 100)
	line.text = "DLG_COINS"
	line.count_variable = &"coins"
	expect_equal(line.get_translated_text(blackboard), "You found 3 coins.", "count_variable picks the plural form")
	blackboard.set_variable(&"coins", 1)
	expect_equal(line.get_translated_text(blackboard), "You found 1 coin.", "the singular form")
	var subtitle: Subtitle = line.to_subtitle(2.5)
	expect_equal(subtitle.segments.size(), 1, "to_subtitle builds one segment")
	expect_equal(subtitle.segments[0].text, "DLG_COINS", "the segment keeps the raw key")
	expect_equal(subtitle.segments[0].end_time, 2.5, "the segment lasts the duration")
	expect(subtitle.auto_translate, "the subtitle is translated when shown")
	expect_equal(line.to_subtitle().segments[0].end_time, 0.0, "no voice: a negative duration is 0")
	TextLocalizationServer.remove_catalog(catalog)
	TextInsertionServer.remove_value(&"hero")
	TextInsertionServer.remove_value(&"coins")
	var option_graph := _make_shop_graph()
	var choice: DialogueChoiceNode = option_graph.get_node(2)
	choice.options[0].text = "Buy a sword ({gold} gold left)"
	var playback := FlowGraphPlayback.new()
	playback.start(option_graph)
	playback.advance()
	var exits: Array[FlowExit] = playback.get_available_exits()
	expect_equal(exits[0].label, "Buy a sword (5 gold left)", "options get blackboard placeholders")


func _test_auto_advance() -> void:
	var graph := FlowGraph.new()
	var start: int = graph.add_node(FlowStartNode.new())
	var line := DialogueLineNode.new()
	line.text = "Ready?"
	line.advance_mode = DialogueLineNode.ADVANCE_MODE_AFTER_VOICE
	line.advance_delay = 0.5
	var line_id: int = graph.add_node(line)
	var end: int = graph.add_node(FlowEndNode.new())
	graph.connect_nodes(start, &"out", line_id, &"in")
	graph.connect_nodes(line_id, &"out", end, &"in")
	var playback := FlowGraphPlayback.new()
	playback.start(graph)
	playback.process(0.3)
	expect_equal(playback.get_current_node_id(), line_id, "the line waits for advance_delay")
	playback.process(0.3)
	expect(not playback.is_playing(), "the line continues after advance_delay")


func _test_voice_player() -> void:
	var graph := FlowGraph.new()
	var start: int = graph.add_node(FlowStartNode.new())
	var first := DialogueLineNode.new()
	first.text = "Ready?"
	first.voice_path = _save_voice()
	first.advance_mode = DialogueLineNode.ADVANCE_MODE_AFTER_VOICE
	var first_id: int = graph.add_node(first)
	var second := DialogueLineNode.new()
	second.text = "Let's go."
	second.voice_path = first.voice_path
	var second_id: int = graph.add_node(second)
	var third := DialogueLineNode.new()
	third.text = "Text only."
	var third_id: int = graph.add_node(third)
	graph.connect_nodes(start, &"out", first_id, &"in")
	graph.connect_nodes(first_id, &"out", second_id, &"in")
	graph.connect_nodes(second_id, &"out", third_id, &"in")
	var player := FlowGraphPlayer.new()
	var voice := AudioStreamPlayer.new()
	voice.name = "Voice"
	player.add_child(voice)
	add_child(player)
	player.graph = graph
	player.voice_player = ^"Voice"
	expect_equal(player.play(), OK, "play with a voice player")
	expect(player.is_voicing(), "the waiting line is voiced")
	expect(voice.stream is AudioStream, "the voice player got the stream of voice_path")
	voice.finished.emit()
	expect(not player.is_voicing(), "the voice ended")
	await get_tree().process_frame
	await get_tree().process_frame
	expect_equal(player.get_playback().get_current_node_id(), second_id, "after the voice the line continues by itself")
	expect(player.is_voicing(), "the next line is voiced")
	player.get_playback().advance()
	expect(not player.is_voicing(), "advance stops the voice")
	expect(not voice.playing, "the voice player stopped")
	expect_equal(player.get_playback().get_current_node_id(), third_id, "the text-only line waits")
	expect(voice.stream == null, "the voice stream is released when the line is left")
	player.callback_mode_process = FlowGraphPlayer.CALLBACK_MODE_PROCESS_MANUAL
	player.play()
	player.process(5.0)
	expect_equal(player.get_playback().get_current_node_id(), first_id, "manual process waits for the voice")
	voice.finished.emit()
	player.process(0.0)
	expect_equal(player.get_playback().get_current_node_id(), second_id, "manual process continues after the voice")
	player.queue_free()


func _test_subtitle_path() -> void:
	var subtitle := Subtitle.new()
	for i in 2:
		var segment := SubtitleSegment.new()
		segment.start_time = i
		segment.end_time = i + 1.0
		segment.text = "Ready?" if i == 0 else "Let's go."
		segment.speaker = &"anna" if i == 0 else &"ben"
		subtitle.add_segment(segment)
	ResourceSaver.save(subtitle, SUBTITLE_PATH)
	var graph := FlowGraph.new()
	var start: int = graph.add_node(FlowStartNode.new())
	var line := DialogueLineNode.new()
	line.text = "Unused, the file decides"
	line.subtitle_path = SUBTITLE_PATH
	line.advance_mode = DialogueLineNode.ADVANCE_MODE_AFTER_VOICE
	var line_id: int = graph.add_node(line)
	var next := DialogueLineNode.new()
	next.text = "Next."
	var next_id: int = graph.add_node(next)
	graph.connect_nodes(start, &"out", line_id, &"in")
	graph.connect_nodes(line_id, &"out", next_id, &"in")
	expect_equal(line.load_subtitle().get_segment_count(), 2, "load_subtitle reads subtitle_path")
	line.subtitle_path = ""
	expect_equal(line.load_subtitle().get_segment_count(), 1, "without a file load_subtitle uses the text")
	line.subtitle_path = SUBTITLE_PATH
	var player := FlowGraphPlayer.new()
	var subtitles := SubtitlePlayer.new()
	subtitles.name = "Subtitles"
	player.add_child(subtitles)
	add_child(player)
	player.graph = graph
	player.callback_mode_process = FlowGraphPlayer.CALLBACK_MODE_PROCESS_MANUAL
	player.subtitle_player = ^"Subtitles"
	player.play()
	expect(player.is_voicing(), "the line runs its subtitle")
	expect_equal(subtitles.get_playback().get_current_segment().speaker, &"anna", "the first segment is shown")
	player.process(1.25)
	expect_equal(subtitles.get_playback().get_current_segment().speaker, &"ben", "the times of the file decide")
	player.process(1.0)
	expect(not player.is_voicing(), "the line ends after the last segment")
	player.process(0.0)
	expect_equal(player.get_playback().get_current_node_id(), next_id, "the graph continues after the line")
	line.advance_delay = 0.5
	player.play()
	player.process(2.25)
	player.process(0.2)
	expect_equal(player.get_playback().get_current_node_id(), line_id, "advance_delay counts only the time after the line end")
	player.process(0.1)
	expect_equal(player.get_playback().get_current_node_id(), next_id, "the graph continues after advance_delay")
	player.queue_free()


func _save_voice() -> String:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(88200) # 1 s of silence
	wav.data = data
	ResourceSaver.save(wav, VOICE_PATH)
	return VOICE_PATH


func _setup_speakers() -> void:
	_previous_speakers = SubtitleServer.speakers
	var merchant := DialogueSpeaker.new()
	merchant.id = &"merchant"
	merchant.display_name = "Merchant"
	var robot := DialogueSpeaker.new()
	robot.id = &"robot"
	robot.tts_persona = TTSPersona.new()
	var speakers := DialogueSpeakers.new()
	speakers.add_speaker(merchant)
	speakers.add_speaker(robot)
	SubtitleServer.speakers = speakers

func _test_option() -> void:
	var option := DialogueOption.new()
	expect_equal(option.port, &"", "port defaults to empty")
	expect_equal(option.text, "", "text defaults to empty")
	expect_equal(option.condition, "", "condition defaults to empty")
	expect(not option.once, "once defaults to false")


func _test_choice_node() -> void:
	var named := DialogueOption.new()
	named.port = &"buy"
	var choice := DialogueChoiceNode.new()
	choice.options = [named, DialogueOption.new()]
	expect_equal(choice.get_option_port(0), &"buy", "get_option_port returns the port of a named option")
	expect_equal(choice.get_option_port(1), &"option_1", "get_option_port returns option_<index> for an unnamed option")
	var ports: Array[StringName] = []
	for port: FlowPort in choice.get_output_ports():
		ports.append(port.name)
	expect_equal(ports, [&"buy", &"option_1"], "one flow output per option")


func _test_translation() -> void:
	var locale: String = TranslationServer.get_locale()
	var catalog := TextLocalizationCatalog.new()
	catalog.set_text(&"DLG_BYE", locale, "Goodbye!", &"shop")
	TextLocalizationServer.add_catalog(catalog, 100)
	var lines := TextLocalizationCatalog.new()
	lines.set_channel(&"subtitles") # Line texts follow the subtitles channel, options the interface.
	lines.set_text(&"DLG_HELLO", TranslationServer.get_locale_for(&"subtitles"), "Welcome!", &"shop")
	TextLocalizationServer.add_catalog(lines, 100)
	var line := DialogueLineNode.new()
	line.text = "DLG_HELLO"
	expect_equal(line.get_translated_text(), "DLG_HELLO", "without context the key stays")
	line.translation_context = &"shop"
	expect_equal(line.get_translated_text(), "Welcome!", "get_translated_text uses translation_context")
	var bye := DialogueOption.new()
	bye.text = "DLG_BYE"
	var choice := DialogueChoiceNode.new()
	choice.options = [bye]
	choice.translation_context = &"shop"
	var graph := FlowGraph.new()
	var start: int = graph.add_node(FlowStartNode.new())
	var choice_id: int = graph.add_node(choice)
	graph.connect_nodes(start, &"out", choice_id, &"in")
	var playback := FlowGraphPlayback.new()
	playback.start(graph)
	var exits: Array[FlowExit] = playback.get_available_exits()
	expect_equal(exits[0].label, "Goodbye!", "option labels are translated with the choice context")
	TextLocalizationServer.remove_catalog(catalog)
	TextLocalizationServer.remove_catalog(lines)


func _test_conditions_and_once() -> void:
	var playback := FlowGraphPlayback.new()
	var finished: Array[int] = []
	playback.finished.connect(func(end_id: int): finished.append(end_id))
	expect_equal(playback.start(_make_shop_graph()), OK, "start the shop dialogue")
	expect(playback.get_current_node() is DialogueLineNode, "waits at the first line")
	expect_equal(playback.advance(), OK, "advance leaves a line")
	var exits: Array[FlowExit] = playback.get_available_exits()
	expect_equal(exits.size(), 3, "one exit per option")
	expect(not exits[0].enabled, "condition gold >= 10 is false with 5 gold")
	expect_equal(exits[1].label, "Any news?", "the exit label is the option text")
	expect_equal(exits[1].node_id, 4, "the exit leads to the connected node")
	expect_equal(exits[2].port, &"option_2", "the exit port of an unnamed option")
	expect_equal(playback.choose(0), ERR_UNAVAILABLE, "choose on a disabled option fails")
	expect_equal(playback.choose(1), OK, "choose an enabled option")
	expect_equal(playback.get_current_node_id(), 4, "the chosen option leads to the news line")
	playback.advance()
	exits = playback.get_available_exits()
	expect(not exits[1].enabled, "a once option is disabled after it was taken")
	playback.set_variable(&"gold", 20)
	exits = playback.get_available_exits()
	expect(exits[0].enabled, "the condition sees the new variable value")
	expect_equal(playback.choose(0), OK, "choose buy")
	expect_equal(finished, [3], "the dialogue finishes at the bought end")


func _test_translatable_strings() -> void:
	var ids: Array[String] = []
	for entry: PackedStringArray in _make_shop_graph().get_translatable_strings():
		ids.append(entry[0])
	for text: String in ["Welcome, traveler!", "Buy a sword", "Any news?", "Bye", NEWS_TEXT, "worried"]:
		expect(text in ids, "translatable string: %s" % text)
	var line := DialogueLineNode.new()
	line.text = "DLG_COINS"
	line.speaker = &"merchant"
	line.voice_path = "res://voice/coins.ogg"
	line.count_variable = &"coins"
	var entry: PackedStringArray = line.get_translatable_strings()[0]
	expect_equal(entry[3], "Speaker: merchant\nVoice: res://voice/coins.ogg\nPlural by: coins", "the POT comment names speaker, voice and plural")


func _test_save_and_restore() -> void:
	expect_equal(ResourceSaver.save(_make_shop_graph(), GRAPH_PATH), OK, "save the graph as .tres")
	var graph: FlowGraph = ResourceLoader.load(GRAPH_PATH, "", ResourceLoader.CACHE_MODE_REPLACE) as FlowGraph
	var playback := FlowGraphPlayback.new()
	playback.start(graph)
	playback.advance()
	playback.choose(1)
	playback.advance()
	expect_equal(ResourceSaver.save(playback.get_state(), STATE_PATH), OK, "save the state")
	var state: FlowGraphState = ResourceLoader.load(STATE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as FlowGraphState
	var restored := FlowGraphPlayback.new()
	var waiting: Array[int] = []
	restored.node_waiting.connect(func(id: int, _node: FlowNode): waiting.append(id))
	expect_equal(restored.set_state(state), OK, "set_state restores the dialogue")
	expect_equal(waiting, [2], "set_state emits node_waiting for the choice again")
	var exits: Array[FlowExit] = restored.get_available_exits()
	expect(not exits[1].enabled, "a taken once option stays taken after the restore")
	expect_equal(restored.choose(2), OK, "choose bye after the restore")
	expect(not restored.is_playing(), "the restored dialogue finishes")


func _test_sample_graph() -> void:
	var graph: FlowGraph = load(SAMPLE_PATH)
	expect(graph.validate().is_valid(), "the sample shop.tres is a valid graph")
	var choice: DialogueChoiceNode = graph.get_node(2)
	expect_equal(choice.options.size(), 3, "the sample choice has three options")


func _test_dialogue_box() -> void:
	var player := FlowGraphPlayer.new()
	player.graph = _make_shop_graph()
	add_child(player)
	var box_scene: PackedScene = load(BOX_SCENE)
	var box: DialogueBox = box_scene.instantiate()
	add_child(box)
	box.attach(player)
	expect_equal(player.play(), OK, "play")
	expect_equal(box.speaker_label.text, "Merchant", "the box shows the speaker")
	expect_equal(box.text_label.text, "Welcome, traveler!", "the box shows the line")
	box.continue_button.pressed.emit()
	await get_tree().process_frame
	expect_equal(box.choice_box.get_child_count(), 2, "the box shows the two enabled options")
	var chat_button: Button = box.choice_box.get_child(0)
	chat_button.pressed.emit()
	expect_equal(box.text_label.text, "The king is coming, you have 5 gold.", "the box formats variables into the line")
	box.continue_button.pressed.emit()
	await get_tree().process_frame
	expect_equal(box.choice_box.get_child_count(), 1, "only bye is left")
	var bye_button: Button = box.choice_box.get_child(0)
	bye_button.pressed.emit()
	expect(not player.is_playing(), "the dialogue finished")
	expect(not box.visible, "the box hides at the end")
	box.queue_free()
	player.queue_free()
