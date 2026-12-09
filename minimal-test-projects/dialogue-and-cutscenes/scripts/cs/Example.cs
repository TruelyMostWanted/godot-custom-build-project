using Godot;

namespace TruelyInteractive.DialogueAndCutscenes;

/// <summary>Minimal example of Dialogue And Cutscenes: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        // Speakers: Ben has no recordings, so his lines are spoken by text to speech
        var anna = new DialogueSpeaker { Id = "anna", DisplayName = "Anna" };
        var ben = new DialogueSpeaker { Id = "ben", DisplayName = "Ben", TtsPersona = new TtsPersona() };
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(anna);
        speakers.AddSpeaker(ben);
        SubtitleServer.Speakers = speakers;

        // Line with a recorded voice (the file and the VoicePlayer are left out: no audio in a headless run)
        var readyLine = new DialogueLineNode { Speaker = "anna", Text = "Ready?", VoicePath = "res://voice/anna_ready.ogg" };

        // Line without a recording: the speaker's persona speaks it
        var goLine = new DialogueLineNode { Speaker = "ben", Text = "Let's go." };
        GD.Print("Voice sources: ", readyLine.GetVoiceSource(), ", ", goLine.GetVoiceSource());

        // Scene cutscene
        var door = new Cutscene { ScenePath = "res://dialogue-and-cutscenes/packed-scenes/door.tscn", Animation = "open" };
        var doorNode = new FlowCutsceneNode { Cutscene = door };
        GD.Print("Door source: ", door.GetSource(), ", length: ", door.GetLength());

        // Choice
        var choice = new DialogueChoiceNode
        {
            Options = [new DialogueOption { Text = "Follow" }, new DialogueOption { Text = "Stay" }],
        };

        // Video cutscene (one audio track per voice language)
        var ending = new Cutscene { VideoPath = "res://dialogue-and-cutscenes/resources/clip.ogv", VideoAudioLocales = ["en", "de", "fr"] };
        var endingNode = new FlowCutsceneNode { Cutscene = ending };
        TranslationServer.SetLocaleFor("audio", "de");
        GD.Print("Audio track: ", ending.GetVideoAudioTrack());
        GD.Print("Problems: ", ending.Validate().Length);
        TranslationServer.ClearLocaleFor("audio");

        // Graph: ready -> go -> door -> choice [Follow -> ending, Stay -> end]
        var graph = new FlowGraph();
        int startId = graph.AddNode(new FlowStartNode());
        int readyId = graph.AddNode(readyLine);
        int goId = graph.AddNode(goLine);
        int doorId = graph.AddNode(doorNode);
        int choiceId = graph.AddNode(choice);
        int endingId = graph.AddNode(endingNode);
        int endId = graph.AddNode(new FlowEndNode());
        graph.ConnectNodes(startId, "out", readyId, "in");
        graph.ConnectNodes(readyId, "out", goId, "in");
        graph.ConnectNodes(goId, "out", doorId, "in");
        graph.ConnectNodes(doorId, "out", choiceId, "in");
        graph.ConnectNodes(choiceId, choice.GetOptionPort(0), endingId, "in");
        graph.ConnectNodes(choiceId, choice.GetOptionPort(1), endId, "in");

        // The nodes of the game scene, wired once
        var video = new VideoStreamPlayer { Name = "Video" };
        AddChild(video);
        var subtitlePlayer = new Godot.SubtitlePlayer { Name = "SubtitlePlayer" };
        AddChild(subtitlePlayer);
        var cutscenes = new CutscenePlayer { Name = "CutscenePlayer", VideoPlayer = "../Video", SubtitlePlayer = "../SubtitlePlayer" };
        AddChild(cutscenes);
        var player = new FlowGraphPlayer { Name = "FlowGraphPlayer", Graph = graph, CutscenePlayer = "../CutscenePlayer" };
        AddChild(player);

        // Play: the lines wait for Advance(), the door cutscene takes over, then the choice waits
        player.Play();
        var playback = player.GetPlayback();
        playback.Advance();
        playback.Advance();
        await ToSignal(cutscenes, CutscenePlayer.SignalName.Started);
        GD.Print("Door cutscene playing: ", cutscenes.IsPlaying());

        // Skipping applies the end state and the graph goes on
        cutscenes.Skipped += () => GD.Print("Skipped");
        cutscenes.Skip();
        GD.Print("At the choice: ", playback.GetCurrentNode() is DialogueChoiceNode);
        playback.Choose(1);
        GD.Print("Dialogue finished: ", !player.IsPlaying());

        // An animation without a cutscene
        var open = new FlowAnimationNode { Animation = "door/open", WaitUntilFinished = false };
        GD.Print("Animation node: ", open.Animation, ", waits: ", open.WaitUntilFinished);

        GetTree().Quit();
    }
}
