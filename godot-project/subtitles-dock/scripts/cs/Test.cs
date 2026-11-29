using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.SubtitlesDock;

/// <summary>
/// Test of Subtitles Dock (#487): the subtitle the dock starts from for a dialogue line, saved next to the voice the
/// way the dock saves it, is the file a SubtitlePlayer finds. Same tests as scripts/gd/Test.gd.
/// </summary>
public partial class Test : FeatureTest
{
    private const string Dir = "user://subtitles-dock-cs";
    private const string Voice = Dir + "/anna_ready.tres";
    private const string Sidecar = Dir + "/anna_ready.srt";

    protected override async Task RunTests()
    {
        Prepare();
        TestLineSubtitle();
        TestSidecarSaved();
        await TestPlayerFindsSidecar();
        TestVideoCutscene();
    }

    private void Prepare()
    {
        DirAccess.MakeDirRecursiveAbsolute(Dir);
        DirAccess.RemoveAbsolute(Sidecar);
        var voice = new AudioStreamWav();
        voice.Format = AudioStreamWav.FormatEnum.Format8Bits;
        voice.MixRate = 8000;
        voice.Data = new byte[16000];
        ExpectEqual(ResourceSaver.Save(voice, Voice), Error.Ok, "the 2 s voice is saved");
    }

    private static DialogueLineNode MakeLine()
    {
        var line = new DialogueLineNode();
        line.Speaker = "anna";
        line.Text = "Ready?";
        line.VoicePath = Voice;
        return line;
    }

    private void TestLineSubtitle()
    {
        var line = MakeLine();
        ExpectEqual(line.GetVoiceSource(), DialogueLineNode.VoiceSource.Stream, "a line with voice_path has a recorded voice");
        var subtitle = line.ToSubtitle();
        ExpectEqual(subtitle.GetSegmentCount(), 1, "the line text is one segment");
        var segment = subtitle.GetSegment(0);
        ExpectEqual(segment.Text, "Ready?", "the segment has the line text");
        ExpectEqual(segment.Speaker, (StringName)"anna", "the segment has the line speaker");
        ExpectEqual(segment.StartTime, 0.0, "the segment starts with the voice");
        Expect(Mathf.IsEqualApprox((float)segment.EndTime, 2.0f), "the segment ends with the voice");
        Expect(subtitle.AutoTranslate, "the subtitle translates the line text when it is shown");
    }

    private void TestSidecarSaved()
    {
        var line = MakeLine();
        var subtitle = line.ToSubtitle();
        subtitle.GetSegment(0).EndTime = 0.8;
        string path = line.VoicePath.GetBaseName() + ".srt";
        ExpectEqual(path, Sidecar, "the sidecar is next to the voice");
        ExpectEqual(ResourceSaver.Save(subtitle, path), Error.Ok, "the sidecar is saved");
        Expect(ResourceLoader.Exists(Sidecar, "Subtitle"), "the sidecar loads as a Subtitle");
        var loaded = ResourceLoader.Load<Subtitle>(Sidecar, "Subtitle", ResourceLoader.CacheMode.Ignore);
        ExpectEqual(loaded.GetSegment(0).Text, "Ready?", "the saved text");
        Expect(Mathf.IsEqualApprox((float)loaded.GetSegment(0).EndTime, 0.8f), "the saved timing");
    }

    private async Task TestPlayerFindsSidecar()
    {
        var line = MakeLine();
        var audio = new AudioStreamPlayer();
        AddChild(audio);
        audio.Stream = line.LoadVoice();
        ExpectEqual(audio.Stream.SubtitlePath, "", "the voice has no subtitle_path: the sidecar is found by its name");
        var player = new Godot.SubtitlePlayer();
        AddChild(player);
        player.SyncNode = player.GetPathTo(audio);
        audio.Play();
        for (int frame = 0; frame < 3; frame++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        var shown = player.GetPlayback().GetSubtitle();
        Expect(shown != null, "SubtitlePlayer loads the sidecar of the voice");
        if (shown != null)
        {
            ExpectEqual(shown.GetSegment(0).Text, "Ready?", "SubtitlePlayer shows the line text");
        }
        audio.QueueFree();
        player.QueueFree();
    }

    private void TestVideoCutscene()
    {
        var cutscene = new Cutscene();
        cutscene.VideoPath = "res://cutscenes/ending.ogv";
        ExpectEqual(cutscene.GetSource(), Cutscene.Source.Video, "a cutscene with video_path is a video cutscene (opens in the dock)");
        cutscene.VideoPath = "";
        cutscene.ScenePath = "res://door.tscn";
        ExpectEqual(cutscene.GetSource(), Cutscene.Source.Scene, "a scene cutscene brings its subtitles with its audio keys");
    }
}
