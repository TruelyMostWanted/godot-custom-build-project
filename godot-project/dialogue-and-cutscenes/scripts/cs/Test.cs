using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DialogueAndCutscenes;

/// <summary>
/// Full API test of Dialogue And Cutscenes (Cutscene, CutscenePlayer, FlowCutsceneNode, FlowAnimationNode). Same tests as scripts/gd/Test.gd.
/// A failed start (a missing animation or video) prints an error by design and is covered by the engine's unit tests.
/// </summary>
public partial class Test : FeatureTest
{
    private const string DoorScene = "res://dialogue-and-cutscenes/packed-scenes/door.tscn";
    private const string DoorSample = "res://dialogue-and-cutscenes/resources/door_cutscene.tres";
    private const string EndingSample = "res://dialogue-and-cutscenes/resources/ending_cutscene.tres";
    private const string Clip = "res://video-files/resources/clip.ogv";

    private readonly List<string> _events = [];

    protected override async Task RunTests()
    {
        TestCutsceneDefaults();
        TestCutsceneSource();
        TestCutsceneValidate();
        TestVideoAudioTrack();
        TestSamples();
        TestSceneLength();
        TestPlayerDefaults();
        await TestPlayAndFinish();
        await TestSkip();
        await TestNotSkippable();
        await TestSkipInput();
        await TestSceneCutscene();
        await TestFlowAnimationNode();
        await TestFlowCutsceneNode();
    }

    // A stage with a Target (Node2D), an AnimationPlayer "Animation" with "intro" (1 s: Target:position:x 0 -> 10, method keys at 0.5 s and 1 s),
    // a SubtitlePlayer "Subtitles" and a CutscenePlayer "Cutscenes" that plays "intro".
    private Node MakeStage()
    {
        var stage = new Node();
        AddChild(stage);
        stage.AddChild(new Node2D { Name = "Target" });
        var animationPlayer = new AnimationPlayer { Name = "Animation" };
        stage.AddChild(animationPlayer);
        var intro = new Animation { Length = 1.0f };
        int valueTrack = intro.AddTrack(Animation.TrackType.Value);
        intro.TrackSetPath(valueTrack, "Target:position:x");
        intro.TrackInsertKey(valueTrack, 0.0, 0.0f);
        intro.TrackInsertKey(valueTrack, 1.0, 10.0f);
        int methodTrack = intro.AddTrack(Animation.TrackType.Method);
        intro.TrackSetPath(methodTrack, "Target");
        intro.TrackInsertKey(methodTrack, 0.5, MethodKey("middle"));
        intro.TrackInsertKey(methodTrack, 1.0, MethodKey("last"));
        var library = new AnimationLibrary();
        library.AddAnimation("intro", intro);
        animationPlayer.AddAnimationLibrary("", library);
        stage.AddChild(new Godot.SubtitlePlayer { Name = "Subtitles" });
        var cutscenes = new CutscenePlayer
        {
            Name = "Cutscenes",
            AnimationPlayer = "../Animation",
            SubtitlePlayer = "../Subtitles",
            Cutscene = new Cutscene { Animation = "intro" },
        };
        stage.AddChild(cutscenes);
        return stage;
    }

    private static Godot.Collections.Dictionary MethodKey(string name)
    {
        return new Godot.Collections.Dictionary { ["method"] = "set_meta", ["args"] = new Godot.Collections.Array { name, true } };
    }

    private void LogSignals(CutscenePlayer cutscenes)
    {
        _events.Clear();
        cutscenes.Started += () => _events.Add("started");
        cutscenes.Skipped += () => _events.Add("skipped");
        cutscenes.Finished += () => _events.Add("finished");
        cutscenes.SkipProgress += ratio => _events.Add("progress " + ratio.ToString("0.0", CultureInfo.InvariantCulture));
    }

    private string Events => string.Join(",", _events);

    private async Task NextFrame()
    {
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private void TestCutsceneDefaults()
    {
        var cutscene = new Cutscene();
        ExpectEqual(cutscene.ScenePath, "", "ScenePath is empty by default");
        ExpectEqual(cutscene.Animation, (StringName)"", "Animation is empty by default");
        ExpectEqual(cutscene.VideoPath, "", "VideoPath is empty by default");
        ExpectEqual(cutscene.VideoAudioLocales.Length, 0, "VideoAudioLocales is empty by default");
        Expect(cutscene.Skippable, "Skippable is true by default");
        ExpectEqual(cutscene.SkipHoldTime, 0.0, "SkipHoldTime is 0 by default");
        cutscene.SkipHoldTime = -1.0;
        ExpectEqual(cutscene.SkipHoldTime, 0.0, "SkipHoldTime is not negative");
        cutscene.Skippable = false;
        Expect(!cutscene.Skippable, "Skippable can be turned off");
    }

    private void TestCutsceneSource()
    {
        var cutscene = new Cutscene();
        ExpectEqual(cutscene.GetSource(), Cutscene.Source.None, "an empty cutscene has no source");
        cutscene.Animation = "intro";
        ExpectEqual(cutscene.GetSource(), Cutscene.Source.Animation, "an animation is Source.Animation");
        ExpectEqual(cutscene.GetLength(), -1.0, "the length of a current-scene animation is unknown");
        cutscene.ScenePath = DoorScene;
        ExpectEqual(cutscene.GetSource(), Cutscene.Source.Scene, "a scene path is Source.Scene");
        cutscene.VideoPath = Clip;
        ExpectEqual(cutscene.GetSource(), Cutscene.Source.Video, "a video path wins over the scene");
        ExpectEqual((int)Cutscene.Source.Max, 4, "Source.Max is the size of the enum");
    }

    private void TestCutsceneValidate()
    {
        var cutscene = new Cutscene();
        ExpectEqual(cutscene.Validate().Length, 1, "nothing to play is a problem");
        cutscene.Animation = "intro";
        ExpectEqual(cutscene.Validate().Length, 0, "an animation is valid");
        cutscene.ScenePath = DoorScene;
        cutscene.VideoPath = Clip;
        ExpectEqual(cutscene.Validate().Length, 1, "a scene and a video at once is a problem");
        cutscene.ScenePath = "";
        ExpectEqual(cutscene.Validate().Length, 0, "a video is valid");
        cutscene.VideoAudioLocales = ["en", "en", ""];
        ExpectEqual(cutscene.Validate().Length, 2, "a duplicate and an empty locale are problems");
        cutscene.VideoPath = "";
        cutscene.VideoAudioLocales = ["en"];
        ExpectEqual(cutscene.Validate().Length, 1, "locales without a video are a problem");
    }

    private void TestVideoAudioTrack()
    {
        var cutscene = new Cutscene { VideoPath = Clip };
        ExpectEqual(cutscene.GetVideoAudioTrack(), -1, "without locales the audio track stays as it is");
        cutscene.VideoAudioLocales = ["en", "de", "fr"];
        TranslationServer.SetLocaleFor("audio", "fr");
        ExpectEqual(cutscene.GetVideoAudioTrack(), 2, "the track of the audio locale");
        TranslationServer.SetLocaleFor("audio", "de_AT");
        ExpectEqual(cutscene.GetVideoAudioTrack(), 1, "the parent locale picks the track");
        TranslationServer.SetLocaleFor("audio", "ja");
        ExpectEqual(cutscene.GetVideoAudioTrack(), 0, "an unknown locale falls back to track 0");
        TranslationServer.ClearLocaleFor("audio");
    }

    private void TestSamples()
    {
        var door = GD.Load<Cutscene>(DoorSample);
        ExpectEqual(door.GetSource(), Cutscene.Source.Scene, "the sample door cutscene plays a scene");
        ExpectEqual(door.Validate().Length, 0, "the sample door cutscene is valid");
        var ending = GD.Load<Cutscene>(EndingSample);
        ExpectEqual(ending.GetSource(), Cutscene.Source.Video, "the sample ending cutscene plays a video");
        Expect(ending.VideoAudioLocales.SequenceEqual(["en", "de", "fr"]), "the sample ending has three audio tracks");
        ExpectEqual(ending.SkipHoldTime, 1.0, "the sample ending needs a one second hold to skip");
        ExpectEqual(ending.Validate().Length, 0, "the sample ending cutscene is valid");
    }

    private void TestSceneLength()
    {
        var door = GD.Load<Cutscene>(DoorSample);
        Expect(Mathf.IsEqualApprox(door.GetLength(), 0.5), "the length of the scene's animation is read without instancing it");
        var unknown = new Cutscene { ScenePath = DoorScene, Animation = "missing" };
        ExpectEqual(unknown.GetLength(), -1.0, "an unknown animation has no length");
    }

    private void TestPlayerDefaults()
    {
        var cutscenes = new CutscenePlayer();
        Expect(cutscenes.Cutscene == null, "Cutscene is null by default");
        Expect(cutscenes.AnimationPlayer.IsEmpty, "AnimationPlayer is empty by default");
        Expect(cutscenes.VideoPlayer.IsEmpty, "VideoPlayer is empty by default");
        Expect(cutscenes.SubtitlePlayer.IsEmpty, "SubtitlePlayer is empty by default");
        Expect(cutscenes.SceneParent.IsEmpty, "SceneParent is empty by default");
        ExpectEqual(cutscenes.SkipAction, (StringName)"ui_cancel", "SkipAction is ui_cancel by default");
        Expect(!cutscenes.IsPlaying(), "a new player does not play");
        cutscenes.Skip();
        cutscenes.Stop();
        Expect(!cutscenes.IsPlaying(), "Skip and Stop do nothing without a cutscene");
        cutscenes.Free();
    }

    private async Task TestPlayAndFinish()
    {
        Node stage = MakeStage();
        var cutscenes = stage.GetNode<CutscenePlayer>("Cutscenes");
        var animationPlayer = stage.GetNode<AnimationPlayer>("Animation");
        var subtitles = stage.GetNode<Godot.SubtitlePlayer>("Subtitles");
        LogSignals(cutscenes);
        cutscenes.Prepare();
        cutscenes.Play();
        ExpectEqual(Events, "started", "an animation of the current scene starts at once");
        Expect(cutscenes.IsPlaying(), "IsPlaying is true while it plays");
        Expect(animationPlayer.IsPlaying(), "the animation plays");
        ExpectEqual<string>(animationPlayer.CurrentAnimation, "intro", "the animation of the cutscene plays");
        ExpectEqual(subtitles.SyncNode.ToString(), "../Animation", "the subtitles follow the animation");
        animationPlayer.Advance(1.5);
        ExpectEqual(Events, "started,finished", "a cutscene that plays to its end only emits Finished");
        Expect(!cutscenes.IsPlaying(), "it does not play after the end");
        Expect(subtitles.SyncNode.IsEmpty, "the SyncNode of the subtitles is restored");
        stage.QueueFree();
        await NextFrame();
    }

    private async Task TestSkip()
    {
        Node stage = MakeStage();
        var cutscenes = stage.GetNode<CutscenePlayer>("Cutscenes");
        var animationPlayer = stage.GetNode<AnimationPlayer>("Animation");
        var target = stage.GetNode<Node2D>("Target");
        var subtitles = stage.GetNode<Godot.SubtitlePlayer>("Subtitles");
        LogSignals(cutscenes);
        cutscenes.Play();
        _events.Clear();
        cutscenes.Skip();
        await NextFrame(); // method keys are deferred
        ExpectEqual(Events, "skipped,finished", "Skip emits Skipped, then Finished");
        Expect(!cutscenes.IsPlaying(), "a skipped cutscene does not play");
        Expect(!animationPlayer.IsPlaying(), "the animation stopped");
        Expect(Mathf.IsEqualApprox(target.Position.X, 10.0f), "value tracks get their end values");
        Expect(target.GetMeta("last", false).AsBool(), "the last method key is called");
        Expect(!target.GetMeta("middle", false).AsBool(), "method keys in between are not called");
        Expect(subtitles.SyncNode.IsEmpty, "the SyncNode of the subtitles is restored");
        stage.QueueFree();
        await NextFrame();
    }

    private async Task TestNotSkippable()
    {
        Node stage = MakeStage();
        var cutscenes = stage.GetNode<CutscenePlayer>("Cutscenes");
        LogSignals(cutscenes);
        cutscenes.Cutscene.Skippable = false;
        cutscenes.Play();
        _events.Clear();
        cutscenes.Skip();
        Expect(cutscenes.IsPlaying(), "Skip does nothing for a cutscene that is not skippable");
        ExpectEqual(Events, "", "no signal is emitted");
        cutscenes.Stop();
        Expect(!cutscenes.IsPlaying(), "Stop ends it");
        ExpectEqual(Events, "", "Stop emits no signal");
        stage.QueueFree();
        await NextFrame();
    }

    private void Press(StringName action, bool pressed)
    {
        GetViewport().PushInput(new InputEventAction { Action = action, Pressed = pressed });
    }

    private async Task TestSkipInput()
    {
        Node stage = MakeStage();
        var cutscenes = stage.GetNode<CutscenePlayer>("Cutscenes");
        LogSignals(cutscenes);
        cutscenes.Play();
        _events.Clear();
        Press("ui_cancel", true);
        ExpectEqual(Events, "skipped,finished", "the skip action skips a cutscene on press");
        // With a hold time the action must be held: pressing starts the hold, releasing cancels it.
        cutscenes.Cutscene.SkipHoldTime = 5.0;
        cutscenes.Play();
        _events.Clear();
        Press("ui_cancel", true);
        Expect(cutscenes.IsPlaying(), "pressing the action is not enough with a hold time");
        Press("ui_cancel", false);
        Expect(cutscenes.IsPlaying(), "releasing the action keeps the cutscene");
        Expect(_events.Contains("progress 0.0"), "SkipProgress reports 0.0 when the hold starts and ends");
        cutscenes.SkipAction = "";
        _events.Clear();
        Press("ui_cancel", true);
        Expect(cutscenes.IsPlaying(), "an empty SkipAction skips nothing");
        cutscenes.Stop();
        stage.QueueFree();
        await NextFrame();
    }

    private async Task TestSceneCutscene()
    {
        var cutscenes = new CutscenePlayer();
        AddChild(cutscenes);
        LogSignals(cutscenes);
        cutscenes.Cutscene = GD.Load<Cutscene>(DoorSample);
        cutscenes.Prepare();
        cutscenes.Play();
        Expect(cutscenes.IsPlaying(), "IsPlaying is true while the scene loads");
        await ToSignal(cutscenes, CutscenePlayer.SignalName.Started);
        ExpectEqual(cutscenes.GetChildCount(), 1, "the scene is instanced under the player");
        var door = cutscenes.GetChild<Node2D>(0);
        ExpectEqual(door.Name, (StringName)"Door", "the instanced scene is the door");
        Expect(door.GetNode<AnimationPlayer>("AnimationPlayer").IsPlaying(), "its animation plays");
        cutscenes.Skip();
        Expect(Mathf.IsEqualApprox(door.Position.X, 100.0f), "skipping applies the end state of the scene's animation");
        ExpectEqual(Events, "started,skipped,finished", "started, skipped and finished");
        await NextFrame();
        ExpectEqual(cutscenes.GetChildCount(), 0, "the instanced scene is freed");
        // Stop while the scene loads cancels the load without signals.
        _events.Clear();
        cutscenes.Play();
        cutscenes.Stop();
        Expect(!cutscenes.IsPlaying(), "Stop cancels a cutscene that still loads");
        ExpectEqual(Events, "", "Stop emits no signal");
        cutscenes.QueueFree();
        await NextFrame();
    }

    // Start -> node -> End
    private static FlowGraph MakeGraph(FlowNode node)
    {
        var graph = new FlowGraph();
        int start = graph.AddNode(new FlowStartNode());
        int id = graph.AddNode(node);
        int end = graph.AddNode(new FlowEndNode());
        graph.ConnectNodes(start, "out", id, "in");
        graph.ConnectNodes(id, "out", end, "in");
        return graph;
    }

    private static FlowGraphPlayer MakePlayer(Node stage)
    {
        var player = new FlowGraphPlayer { AnimationPlayer = "../Animation", CutscenePlayer = "../Cutscenes" };
        stage.AddChild(player);
        return player;
    }

    private async Task TestFlowAnimationNode()
    {
        var node = new FlowAnimationNode();
        ExpectEqual(node.Animation, (StringName)"", "Animation is empty by default");
        Expect(node.WaitUntilFinished, "WaitUntilFinished is true by default");
        ExpectEqual(node.GetCategory(), "Scene", "the category is Scene");
        ExpectEqual(node.GetOutputPorts().Count, 1, "one flow output");
        ExpectEqual(node.GetConfigurationWarnings().Length, 1, "no animation is a configuration warning");
        node.Animation = "intro";
        ExpectEqual(node.GetConfigurationWarnings().Length, 0, "an animation clears the warning");
        Node stage = MakeStage();
        var animationPlayer = stage.GetNode<AnimationPlayer>("Animation");
        FlowGraphPlayer player = MakePlayer(stage);
        player.Graph = MakeGraph(node);
        ExpectEqual(player.AnimationPlayer.ToString(), "../Animation", "FlowGraphPlayer.AnimationPlayer is set");
        ExpectEqual(player.Play(), Error.Ok, "Play");
        Expect(animationPlayer.IsPlaying(), "the node plays its animation");
        Expect(player.IsPlaying(), "the graph waits for the animation");
        animationPlayer.Advance(1.5);
        Expect(!player.IsPlaying(), "the graph goes on when the animation ends");
        // Without waiting, the graph goes on at once and the animation runs on.
        node.WaitUntilFinished = false;
        ExpectEqual(player.Play(), Error.Ok, "Play without waiting");
        Expect(!player.IsPlaying(), "the graph does not wait");
        Expect(animationPlayer.IsPlaying(), "the animation runs on");
        stage.QueueFree();
        await NextFrame();
    }

    private async Task TestFlowCutsceneNode()
    {
        var node = new FlowCutsceneNode();
        Expect(node.Cutscene == null, "Cutscene is null by default");
        ExpectEqual(node.GetCategory(), "Scene", "the category is Scene");
        ExpectEqual(node.GetConfigurationWarnings().Length, 1, "no cutscene is a configuration warning");
        var cutscene = new Cutscene();
        node.Cutscene = cutscene;
        Expect(node.Cutscene == cutscene, "the node keeps its cutscene");
        ExpectEqual(node.GetConfigurationWarnings().Length, 1, "the problems of the cutscene are the warnings");
        cutscene.Animation = "intro";
        ExpectEqual(node.GetConfigurationWarnings().Length, 0, "a valid cutscene clears the warnings");
        Node stage = MakeStage();
        var cutscenes = stage.GetNode<CutscenePlayer>("Cutscenes");
        FlowGraphPlayer player = MakePlayer(stage);
        player.Graph = MakeGraph(node);
        ExpectEqual(player.CutscenePlayer.ToString(), "../Cutscenes", "FlowGraphPlayer.CutscenePlayer is set");
        ExpectEqual(player.Play(), Error.Ok, "Play");
        Expect(cutscenes.IsPlaying(), "the node plays its cutscene on the cutscene player");
        Expect(cutscenes.Cutscene == cutscene, "the cutscene player got the cutscene of the node");
        cutscenes.Skip();
        Expect(!player.IsPlaying(), "a skipped cutscene continues the graph");
        ExpectEqual(player.Play(), Error.Ok, "Play again");
        Expect(cutscenes.IsPlaying(), "the cutscene plays again");
        player.Stop();
        Expect(!cutscenes.IsPlaying(), "leaving the node early stops the cutscene");
        stage.QueueFree();
        await NextFrame();
    }
}
