using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DialogueGraphs;

using FlowGraphPlayback = Godot.FlowGraphPlayback;

/// <summary>Full API test of Dialogue Graphs (DialogueLineNode, DialogueChoiceNode, DialogueOption). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string BoxScene = "res://scenes/dialogue_box_cs.tscn";
    private const string SamplePath = "res://resources/shop.tres";
    private const string GraphPath = "user://dialogue_graphs_shop_cs.tres";
    private const string StatePath = "user://dialogue_graphs_state_cs.tres";
    private const string NewsText = "The king is coming, you have {gold} gold.";
    private const string VoicePath = "user://dialogue_graphs_voice_cs.tres";
    private const string SubtitleFile = "user://dialogue_graphs_scene_cs.vtt";

    private DialogueSpeakers _previousSpeakers;

    protected override async Task RunTests()
    {
        SetupSpeakers();
        TestLineNode();
        TestOption();
        TestChoiceNode();
        TestTranslation();
        TestConditionsAndOnce();
        TestTranslatableStrings();
        TestPlaceholdersAndPlurals();
        TestAutoAdvance();
        await TestVoicePlayer();
        TestSubtitlePath();
        TestSaveAndRestore();
        TestSampleGraph();
        await TestDialogueBox();
        SubtitleServer.Speakers = _previousSpeakers;
    }

    // Start(0) -> Line(1) -> Choice(2) [buy: gold >= 10 -> End "bought"(3), chat (once) -> MoodLineNodeCs(4) -> Choice, bye -> End "bye"(5)].
    private static FlowGraph MakeShopGraph()
    {
        var graph = new FlowGraph
        {
            Variables = [new FlowVariable { Name = "gold", Type = Variant.Type.Int, DefaultValue = 5 }],
        };
        int start = graph.AddNode(new FlowStartNode());
        int hello = graph.AddNode(new DialogueLineNode { Speaker = "merchant", Text = "Welcome, traveler!" });
        var choice = new DialogueChoiceNode
        {
            Options =
            [
                new DialogueOption { Port = "buy", Text = "Buy a sword", Condition = "gold >= 10" },
                new DialogueOption { Port = "chat", Text = "Any news?", Once = true },
                new DialogueOption { Text = "Bye" },
            ],
        };
        int choiceId = graph.AddNode(choice);
        int bought = graph.AddNode(new FlowEndNode { EndName = "bought" });
        int news = graph.AddNode(new MoodLineNodeCs { Speaker = "merchant", Text = NewsText, Mood = "worried" });
        int left = graph.AddNode(new FlowEndNode { EndName = "bye" });
        graph.ConnectNodes(start, "out", hello, "in");
        graph.ConnectNodes(hello, "out", choiceId, "in");
        graph.ConnectNodes(choiceId, "buy", bought, "in");
        graph.ConnectNodes(choiceId, "chat", news, "in");
        graph.ConnectNodes(news, "out", choiceId, "in");
        graph.ConnectNodes(choiceId, choice.GetOptionPort(2), left, "in");
        return graph;
    }

    private void TestLineNode()
    {
        var line = new DialogueLineNode();
        ExpectEqual(line.GetTitle(), "Dialogue Line", "the line title");
        Expect(line.GetInlineProperties().SequenceEqual(["speaker", "text"]), "Speaker and Text are inline properties");
        line.Speaker = "hero";
        ExpectEqual(line.GetTranslatedSpeakerName(), "hero", "GetTranslatedSpeakerName falls back to the speaker id");
        line.Speaker = "merchant";
        ExpectEqual(line.GetTranslatedSpeakerName(), "Merchant", "GetTranslatedSpeakerName uses SubtitleServer.Speakers");
        ExpectEqual(line.AdvanceMode, DialogueLineNode.AdvanceModeEnum.Input, "AdvanceMode defaults to input");
        line.AdvanceDelay = -1.0;
        ExpectEqual(line.AdvanceDelay, 0.0, "AdvanceDelay is not negative");
        line.PortraitPath = "res://portraits/merchant_happy.png";
        ExpectEqual(line.PortraitPath, "res://portraits/merchant_happy.png", "PortraitPath keeps the path");
        ExpectEqual(line.GetVoiceSource(), DialogueLineNode.VoiceSource.None, "no voice and no persona: text only");
        Expect(line.LoadVoice() == null, "LoadVoice without VoicePath is null");
        line.Speaker = "robot";
        ExpectEqual(line.GetVoiceSource(), DialogueLineNode.VoiceSource.Tts, "a speaker with a TTS persona: TTS");
        line.VoicePath = SaveVoice();
        ExpectEqual(line.GetVoiceSource(), DialogueLineNode.VoiceSource.Stream, "recorded audio wins");
        Expect(line.LoadVoice() != null, "LoadVoice loads the stream when asked");
    }

    private void TestPlaceholdersAndPlurals()
    {
        var blackboard = new FlowBlackboard();
        blackboard.SetVariable("coins", 3);
        TextInsertionServer.SetValue("hero", "Ann");
        TextInsertionServer.SetValue("coins", 99);
        var line = new DialogueLineNode { Text = "{hero} has {coins} coins." };
        ExpectEqual(line.GetTranslatedText(), "Ann has 99 coins.", "placeholders from TextInsertionServer");
        ExpectEqual(line.GetTranslatedText(blackboard), "Ann has 3 coins.", "the blackboard comes first");
        var catalog = new TextLocalizationCatalog();
        catalog.SetChannel("subtitles");
        string locale = TranslationServer.GetLocaleFor("subtitles");
        catalog.SetPluralRule(locale, "nplurals=2; plural=(n != 1);");
        catalog.SetPluralTexts("DLG_COINS", locale, ["You found {coins} coin.", "You found {coins} coins."]);
        TextLocalizationServer.Singleton.AddCatalog(catalog, 100);
        line.Text = "DLG_COINS";
        line.CountVariable = "coins";
        ExpectEqual(line.GetTranslatedText(blackboard), "You found 3 coins.", "CountVariable picks the plural form");
        blackboard.SetVariable("coins", 1);
        ExpectEqual(line.GetTranslatedText(blackboard), "You found 1 coin.", "the singular form");
        Subtitle subtitle = line.ToSubtitle(2.5);
        ExpectEqual(subtitle.Segments.Count, 1, "ToSubtitle builds one segment");
        ExpectEqual(subtitle.Segments[0].Text, "DLG_COINS", "the segment keeps the raw key");
        ExpectEqual(subtitle.Segments[0].EndTime, 2.5, "the segment lasts the duration");
        Expect(subtitle.AutoTranslate, "the subtitle is translated when shown");
        ExpectEqual(line.ToSubtitle().Segments[0].EndTime, 0.0, "no voice: a negative duration is 0");
        TextLocalizationServer.Singleton.RemoveCatalog(catalog);
        TextInsertionServer.RemoveValue("hero");
        TextInsertionServer.RemoveValue("coins");
        FlowGraph optionGraph = MakeShopGraph();
        var choice = (DialogueChoiceNode)optionGraph.GetNode(2);
        choice.Options[0].Text = "Buy a sword ({gold} gold left)";
        var playback = new FlowGraphPlayback();
        playback.Start(optionGraph);
        playback.Advance();
        ExpectEqual(playback.GetAvailableExits()[0].Label, "Buy a sword (5 gold left)", "options get blackboard placeholders");
    }

    private void TestAutoAdvance()
    {
        var graph = new FlowGraph();
        int start = graph.AddNode(new FlowStartNode());
        int lineId = graph.AddNode(new DialogueLineNode { Text = "Ready?", AdvanceMode = DialogueLineNode.AdvanceModeEnum.AfterVoice, AdvanceDelay = 0.5 });
        int end = graph.AddNode(new FlowEndNode());
        graph.ConnectNodes(start, "out", lineId, "in");
        graph.ConnectNodes(lineId, "out", end, "in");
        var playback = new FlowGraphPlayback();
        playback.Start(graph);
        playback.Process(0.3);
        ExpectEqual(playback.GetCurrentNodeId(), lineId, "the line waits for AdvanceDelay");
        playback.Process(0.3);
        Expect(!playback.IsPlaying(), "the line continues after AdvanceDelay");
    }

    private async Task TestVoicePlayer()
    {
        var graph = new FlowGraph();
        int start = graph.AddNode(new FlowStartNode());
        string voicePath = SaveVoice();
        int firstId = graph.AddNode(new DialogueLineNode { Text = "Ready?", VoicePath = voicePath, AdvanceMode = DialogueLineNode.AdvanceModeEnum.AfterVoice });
        int secondId = graph.AddNode(new DialogueLineNode { Text = "Let's go.", VoicePath = voicePath });
        int thirdId = graph.AddNode(new DialogueLineNode { Text = "Text only." });
        graph.ConnectNodes(start, "out", firstId, "in");
        graph.ConnectNodes(firstId, "out", secondId, "in");
        graph.ConnectNodes(secondId, "out", thirdId, "in");
        var player = new FlowGraphPlayer();
        var voice = new AudioStreamPlayer { Name = "Voice" };
        player.AddChild(voice);
        AddChild(player);
        player.Graph = graph;
        player.VoicePlayer = "Voice";
        ExpectEqual(player.Play(), Error.Ok, "Play with a voice player");
        Expect(player.IsVoicing(), "the waiting line is voiced");
        Expect(voice.Stream != null, "the voice player got the stream of VoicePath");
        voice.EmitSignal(AudioStreamPlayer.SignalName.Finished);
        Expect(!player.IsVoicing(), "the voice ended");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), secondId, "after the voice the line continues by itself");
        Expect(player.IsVoicing(), "the next line is voiced");
        player.GetPlayback().Advance();
        Expect(!player.IsVoicing(), "Advance stops the voice");
        Expect(!voice.Playing, "the voice player stopped");
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), thirdId, "the text-only line waits");
        Expect(voice.Stream == null, "the voice stream is released when the line is left");
        player.CallbackModeProcess = FlowGraphPlayer.CallbackModeProcessEnum.Manual;
        player.Play();
        player.Process(5.0);
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), firstId, "manual process waits for the voice");
        voice.EmitSignal(AudioStreamPlayer.SignalName.Finished);
        player.Process(0.0);
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), secondId, "manual process continues after the voice");
        player.QueueFree();
    }

    private void TestSubtitlePath()
    {
        var subtitle = new Subtitle();
        subtitle.AddSegment(new SubtitleSegment { StartTime = 0.0, EndTime = 1.0, Text = "Ready?", Speaker = "anna" });
        subtitle.AddSegment(new SubtitleSegment { StartTime = 1.0, EndTime = 2.0, Text = "Let's go.", Speaker = "ben" });
        ResourceSaver.Save(subtitle, SubtitleFile);
        var graph = new FlowGraph();
        int start = graph.AddNode(new FlowStartNode());
        var line = new DialogueLineNode { Text = "Unused, the file decides", SubtitlePath = SubtitleFile, AdvanceMode = DialogueLineNode.AdvanceModeEnum.AfterVoice };
        int lineId = graph.AddNode(line);
        int nextId = graph.AddNode(new DialogueLineNode { Text = "Next." });
        graph.ConnectNodes(start, "out", lineId, "in");
        graph.ConnectNodes(lineId, "out", nextId, "in");
        ExpectEqual(line.LoadSubtitle().GetSegmentCount(), 2, "LoadSubtitle reads SubtitlePath");
        line.SubtitlePath = "";
        ExpectEqual(line.LoadSubtitle().GetSegmentCount(), 1, "without a file LoadSubtitle uses the text");
        line.SubtitlePath = SubtitleFile;
        var player = new FlowGraphPlayer();
        var subtitles = new SubtitlePlayer { Name = "Subtitles" };
        player.AddChild(subtitles);
        AddChild(player);
        player.Graph = graph;
        player.CallbackModeProcess = FlowGraphPlayer.CallbackModeProcessEnum.Manual;
        player.SubtitlePlayer = "Subtitles";
        player.Play();
        Expect(player.IsVoicing(), "the line runs its subtitle");
        ExpectEqual(subtitles.GetPlayback().GetCurrentSegment().Speaker, (StringName)"anna", "the first segment is shown");
        player.Process(1.25);
        ExpectEqual(subtitles.GetPlayback().GetCurrentSegment().Speaker, (StringName)"ben", "the times of the file decide");
        player.Process(1.0);
        Expect(!player.IsVoicing(), "the line ends after the last segment");
        player.Process(0.0);
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), nextId, "the graph continues after the line");
        line.AdvanceDelay = 0.5;
        player.Play();
        player.Process(2.25);
        player.Process(0.2);
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), lineId, "advance_delay counts only the time after the line end");
        player.Process(0.1);
        ExpectEqual(player.GetPlayback().GetCurrentNodeId(), nextId, "the graph continues after advance_delay");
        player.QueueFree();
    }

    private static string SaveVoice()
    {
        var data = new byte[88200]; // 1 s of silence.
        var wav = new AudioStreamWav { Format = AudioStreamWav.FormatEnum.Format16Bits, Data = data };
        ResourceSaver.Save(wav, VoicePath);
        return VoicePath;
    }

    private void SetupSpeakers()
    {
        _previousSpeakers = SubtitleServer.Speakers;
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(new DialogueSpeaker { Id = "merchant", DisplayName = "Merchant" });
        speakers.AddSpeaker(new DialogueSpeaker { Id = "robot", TtsPersona = new TtsPersona() });
        SubtitleServer.Speakers = speakers;
    }

    private void TestOption()
    {
        var option = new DialogueOption();
        ExpectEqual(option.Port, (StringName)"", "Port defaults to empty");
        ExpectEqual(option.Text, "", "Text defaults to empty");
        ExpectEqual(option.Condition, "", "Condition defaults to empty");
        Expect(!option.Once, "Once defaults to false");
    }

    private void TestChoiceNode()
    {
        var choice = new DialogueChoiceNode { Options = [new DialogueOption { Port = "buy" }, new DialogueOption()] };
        ExpectEqual(choice.GetOptionPort(0), (StringName)"buy", "GetOptionPort returns the port of a named option");
        ExpectEqual(choice.GetOptionPort(1), (StringName)"option_1", "GetOptionPort returns option_<index> for an unnamed option");
        string[] ports = choice.GetOutputPorts().Select(port => port.Name.ToString()).ToArray();
        Expect(ports.SequenceEqual(["buy", "option_1"]), "one flow output per option");
    }

    private void TestTranslation()
    {
        string locale = TranslationServer.GetLocale();
        var catalog = new TextLocalizationCatalog();
        catalog.SetText("DLG_BYE", locale, "Goodbye!", "shop");
        TextLocalizationServer.Singleton.AddCatalog(catalog, 100);
        var lines = new TextLocalizationCatalog();
        lines.SetChannel("subtitles"); // Line texts follow the subtitles channel, options the interface.
        lines.SetText("DLG_HELLO", TranslationServer.GetLocaleFor("subtitles"), "Welcome!", "shop");
        TextLocalizationServer.Singleton.AddCatalog(lines, 100);
        var line = new DialogueLineNode { Text = "DLG_HELLO" };
        ExpectEqual(line.GetTranslatedText(), "DLG_HELLO", "without context the key stays");
        line.TranslationContext = "shop";
        ExpectEqual(line.GetTranslatedText(), "Welcome!", "GetTranslatedText uses TranslationContext");
        var choice = new DialogueChoiceNode { Options = [new DialogueOption { Text = "DLG_BYE" }], TranslationContext = "shop" };
        var graph = new FlowGraph();
        int start = graph.AddNode(new FlowStartNode());
        int choiceId = graph.AddNode(choice);
        graph.ConnectNodes(start, "out", choiceId, "in");
        var playback = new FlowGraphPlayback();
        playback.Start(graph);
        var exits = playback.GetAvailableExits();
        ExpectEqual(exits[0].Label, "Goodbye!", "option labels are translated with the choice context");
        TextLocalizationServer.Singleton.RemoveCatalog(catalog);
        TextLocalizationServer.Singleton.RemoveCatalog(lines);
    }

    private void TestConditionsAndOnce()
    {
        var playback = new FlowGraphPlayback();
        var finished = new System.Collections.Generic.List<long>();
        playback.Finished += endId => finished.Add(endId);
        ExpectEqual(playback.Start(MakeShopGraph()), Error.Ok, "start the shop dialogue");
        Expect(playback.GetCurrentNode() is DialogueLineNode, "waits at the first line");
        ExpectEqual(playback.Advance(), Error.Ok, "Advance leaves a line");
        var exits = playback.GetAvailableExits();
        ExpectEqual(exits.Count, 3, "one exit per option");
        Expect(!exits[0].Enabled, "condition gold >= 10 is false with 5 gold");
        ExpectEqual(exits[1].Label, "Any news?", "the exit label is the option text");
        ExpectEqual(exits[1].NodeId, 4, "the exit leads to the connected node");
        ExpectEqual(exits[2].Port, (StringName)"option_2", "the exit port of an unnamed option");
        ExpectEqual(playback.Choose(0), Error.Unavailable, "Choose on a disabled option fails");
        ExpectEqual(playback.Choose(1), Error.Ok, "Choose an enabled option");
        ExpectEqual(playback.GetCurrentNodeId(), 4, "the chosen option leads to the news line");
        playback.Advance();
        exits = playback.GetAvailableExits();
        Expect(!exits[1].Enabled, "a once option is disabled after it was taken");
        playback.SetVariable("gold", 20);
        exits = playback.GetAvailableExits();
        Expect(exits[0].Enabled, "the condition sees the new variable value");
        ExpectEqual(playback.Choose(0), Error.Ok, "Choose buy");
        Expect(finished.SequenceEqual([3L]), "the dialogue finishes at the bought end");
    }

    private void TestTranslatableStrings()
    {
        string[] ids = MakeShopGraph().GetTranslatableStrings().Select(entry => entry[0]).ToArray();
        foreach (string text in new[] { "Welcome, traveler!", "Buy a sword", "Any news?", "Bye", NewsText, "worried" })
        {
            Expect(ids.Contains(text), $"translatable string: {text}");
        }
        var line = new DialogueLineNode { Text = "DLG_COINS", Speaker = "merchant", VoicePath = "res://voice/coins.ogg", CountVariable = "coins" };
        ExpectEqual(line.GetTranslatableStrings()[0][3], "Speaker: merchant\nVoice: res://voice/coins.ogg\nPlural by: coins", "the POT comment names speaker, voice and plural");
    }

    private void TestSaveAndRestore()
    {
        ExpectEqual(ResourceSaver.Save(MakeShopGraph(), GraphPath), Error.Ok, "save the graph as .tres");
        var graph = ResourceLoader.Load(GraphPath, "", ResourceLoader.CacheMode.Replace) as FlowGraph;
        var playback = new FlowGraphPlayback();
        playback.Start(graph);
        playback.Advance();
        playback.Choose(1);
        playback.Advance();
        ExpectEqual(ResourceSaver.Save(playback.GetState(), StatePath), Error.Ok, "save the state");
        var state = ResourceLoader.Load(StatePath, "", ResourceLoader.CacheMode.Ignore) as FlowGraphState;
        var restored = new FlowGraphPlayback();
        var waiting = new System.Collections.Generic.List<long>();
        restored.NodeWaiting += (id, node) => waiting.Add(id);
        ExpectEqual(restored.SetState(state), Error.Ok, "SetState restores the dialogue");
        Expect(waiting.SequenceEqual([2L]), "SetState emits NodeWaiting for the choice again");
        var exits = restored.GetAvailableExits();
        Expect(!exits[1].Enabled, "a taken once option stays taken after the restore");
        ExpectEqual(restored.Choose(2), Error.Ok, "Choose bye after the restore");
        Expect(!restored.IsPlaying(), "the restored dialogue finishes");
    }

    private void TestSampleGraph()
    {
        var graph = GD.Load<FlowGraph>(SamplePath);
        Expect(graph.Validate().IsValid(), "the sample shop.tres is a valid graph");
        var choice = (DialogueChoiceNode)graph.GetNode(2);
        ExpectEqual(choice.Options.Count, 3, "the sample choice has three options");
    }

    private async Task TestDialogueBox()
    {
        var player = new FlowGraphPlayer { Graph = MakeShopGraph() };
        AddChild(player);
        var box = GD.Load<PackedScene>(BoxScene).Instantiate<DialogueBox>();
        AddChild(box);
        box.Attach(player);
        ExpectEqual(player.Play(), Error.Ok, "Play");
        ExpectEqual(box.SpeakerLabel.Text, "Merchant", "the box shows the speaker");
        ExpectEqual(box.TextLabel.Text, "Welcome, traveler!", "the box shows the line");
        box.ContinueButton.EmitSignal(BaseButton.SignalName.Pressed);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        ExpectEqual(box.ChoiceBox.GetChildCount(), 2, "the box shows the two enabled options");
        var chatButton = box.ChoiceBox.GetChild<Button>(0);
        chatButton.EmitSignal(BaseButton.SignalName.Pressed);
        ExpectEqual(box.TextLabel.Text, "The king is coming, you have 5 gold.", "the box formats variables into the line");
        box.ContinueButton.EmitSignal(BaseButton.SignalName.Pressed);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        ExpectEqual(box.ChoiceBox.GetChildCount(), 1, "only bye is left");
        var byeButton = box.ChoiceBox.GetChild<Button>(0);
        byeButton.EmitSignal(BaseButton.SignalName.Pressed);
        Expect(!player.IsPlaying(), "the dialogue finished");
        Expect(!box.Visible, "the box hides at the end");
        box.QueueFree();
        player.QueueFree();
    }
}
