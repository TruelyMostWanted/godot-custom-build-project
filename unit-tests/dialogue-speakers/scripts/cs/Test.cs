using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.Speakers;

/// <summary>Full API test of Dialogue Speakers (DialogueSpeaker, DialogueSpeakers, SubtitleServer.Speakers): every method,
/// property and signal. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<DialogueSpeakers> _changes = [];

    protected override Task RunTests()
    {
        TestSpeaker();
        TestSpeakers();
        TestValidate();
        TestTranslatableStrings();
        TestServer();
        TestPersonas();
        TestLabel();
        SubtitleServer.Speakers = null;
        return Task.CompletedTask;
    }

    private static DialogueSpeaker MakeSpeaker(string id, string displayName = "")
    {
        var speaker = new DialogueSpeaker();
        speaker.Id = id;
        speaker.DisplayName = displayName;
        return speaker;
    }

    private void TestSpeaker()
    {
        var speaker = new DialogueSpeaker();
        ExpectEqual(speaker.Id.ToString(), "", "id is empty by default");
        ExpectEqual(speaker.DisplayName, "", "display_name is empty by default");
        ExpectEqual(speaker.PortraitPath, "", "portrait_path is empty by default");
        Expect(speaker.Color == new Color(0, 0, 0, 0), "color has alpha 0 (no color) by default");
        Expect(speaker.TtsPersona == null, "tts_persona is null by default");
        speaker.Id = "anna";
        ExpectEqual(speaker.GetTranslatedName(), "anna", "without display_name the id is the name");
        speaker.DisplayName = "Anna Smith";
        ExpectEqual(speaker.GetTranslatedName(), "Anna Smith", "display_name is the name");
        Expect(speaker.LoadPortrait() == null, "no portrait without a path");
        speaker.PortraitPath = "res://icon.svg";
        Texture2D portrait = speaker.LoadPortrait();
        Expect(portrait != null, "load_portrait loads the texture");
        speaker.Color = Colors.Coral;
        Expect(speaker.Color == Colors.Coral, "color is stored");
        var persona = new TtsPersona();
        speaker.TtsPersona = persona;
        Expect(speaker.TtsPersona == persona, "tts_persona is stored");
        int changed = 0;
        speaker.Changed += () => changed++;
        persona.Rate = 1.5f;
        ExpectEqual(changed, 1, "a persona change is a speaker change");
    }

    private void TestSpeakers()
    {
        var speakers = new DialogueSpeakers();
        Expect(speakers.Speakers.Count == 0, "a new list is empty");
        DialogueSpeaker anna = MakeSpeaker("anna", "Anna");
        speakers.AddSpeaker(anna);
        speakers.AddSpeaker(MakeSpeaker("ben"));
        Expect(speakers.HasSpeaker("anna"), "has_speaker finds anna");
        Expect(speakers.HasSpeaker("ANNA"), "ids ignore case");
        ExpectEqual(speakers.GetSpeaker("Anna").Id.ToString(), "anna", "the id stays as written");
        Expect(!speakers.HasSpeaker("carl"), "has_speaker without carl");
        Expect(speakers.GetSpeaker("anna") == anna, "get_speaker returns the speaker");
        Expect(speakers.GetSpeaker("carl") == null, "get_speaker returns null for unknown ids");
        ExpectEqual(string.Join(",", speakers.GetIds()), "anna,ben", "get_ids in list order");
        int changed = 0;
        speakers.Changed += () => changed++;
        anna.Color = Colors.Red;
        ExpectEqual(changed, 1, "a speaker change is a list change");
        speakers.RemoveSpeaker("anna");
        Expect(!speakers.HasSpeaker("anna"), "remove_speaker removes");
        ExpectEqual(speakers.Speakers.Count, 1, "one speaker left");
        speakers.Speakers = new Array<DialogueSpeaker> { anna };
        ExpectEqual(string.Join(",", speakers.GetIds()), "anna", "speakers can be set as an array");
    }

    private void TestValidate()
    {
        var speakers = new DialogueSpeakers();
        speakers.Speakers = new Array<DialogueSpeaker> { MakeSpeaker("anna"), null, MakeSpeaker(""), MakeSpeaker("ANNA"), MakeSpeaker("a,b") };
        string[] problems = speakers.Validate();
        ExpectEqual(problems.Length, 4, "four problems");
        ExpectEqual(problems[0], "Speaker 1 is empty.", "empty slot");
        ExpectEqual(problems[1], "Speaker 2 has no id.", "empty id");
        ExpectEqual(problems[2], "Speakers 0 and 3 use the same id \"ANNA\" (ids ignore case).", "duplicate id ignoring case");
        ExpectEqual(problems[3], "Speaker 4: the id \"a,b\" contains \",\" or \":\".", "separator in an id");
        var subtitle = new Subtitle();
        var segment = new SubtitleSegment();
        segment.EndTime = 1.0;
        segment.Text = "Hi";
        segment.Speaker = "carl";
        subtitle.AddSegment(segment);
        SubtitleServer.Speakers = speakers;
        ExpectEqual(string.Join(",", subtitle.Validate().UnknownSpeakerSegments), "0", "Subtitle.validate reports unknown speakers");
        SubtitleServer.Speakers = null;
    }

    private void TestTranslatableStrings()
    {
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(MakeSpeaker("anna", "SPEAKER_ANNA"));
        speakers.AddSpeaker(MakeSpeaker("ben"));
        Array<string[]> strings = speakers.GetTranslatableStrings();
        ExpectEqual(strings.Count, 2, "one POT entry per speaker");
        ExpectEqual(string.Join("|", strings[0]), "SPEAKER_ANNA|speaker||Speaker name (anna)", "display name with context speaker");
        ExpectEqual(string.Join("|", strings[1]), "ben|speaker||Speaker name (ben)", "id when the display name is empty");
    }

    private void TestServer()
    {
        Expect(SubtitleServer.Speakers != null, "SubtitleServer.Speakers is never null");
        Expect(ProjectSettings.HasSetting("audio/subtitles/speakers"), "the project setting exists");
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(MakeSpeaker("anna", "Anna Smith"));
        _changes.Clear();
        SubtitleServer.Singleton.SpeakersChanged += OnSpeakersChanged;
        SubtitleServer.Speakers = speakers;
        Expect(SubtitleServer.Speakers == speakers, "speakers is set");
        ExpectEqual(_changes.Count, 1, "speakers_changed on set");
        speakers.GetSpeaker("anna").Color = Colors.Blue;
        ExpectEqual(_changes.Count, 2, "speakers_changed on a speaker change");
        var segment = new SubtitleSegment();
        segment.Text = "Hello";
        segment.Speaker = "anna";
        ExpectEqual(SubtitleServer.GetDisplaySpeaker(null, segment), "Anna Smith", "get_display_speaker uses the display name");
        ExpectEqual(SubtitleServer.GetDisplayText(null, segment), "Hello", "get_display_text stays the line");
        segment.Speaker = "carl";
        ExpectEqual(SubtitleServer.GetDisplaySpeaker(null, segment), "carl", "unknown speakers show their id");
        SubtitleServer.Speakers = null;
        Expect(SubtitleServer.Speakers != null && SubtitleServer.Speakers.Speakers.Count == 0, "null sets an empty list");
        SubtitleServer.Singleton.SpeakersChanged -= OnSpeakersChanged;
        SubtitleServer.LoadProjectSpeakers();
        Expect(SubtitleServer.Speakers != null, "load_project_speakers keeps a list");
    }

    private void TestPersonas()
    {
        var persona = new TtsPersona();
        persona.PersonaName = "robot";
        persona.Rate = 1.5f;
        DialogueSpeaker unit = MakeSpeaker("unit");
        unit.TtsPersona = persona;
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(unit);
        speakers.AddSpeaker(MakeSpeaker("anna"));
        SubtitleServer.Speakers = speakers;
        Expect(TtsServer.HasPersona("unit"), "the persona is registered under the speaker id");
        Expect(!TtsServer.HasPersona("anna"), "a speaker without persona registers none");
        TtsPersona registered = TtsServer.GetPersona("unit");
        ExpectEqual(registered.PersonaName.ToString(), "unit", "the copy is named after the speaker");
        Expect(Mathf.IsEqualApprox(registered.Rate, 1.5f), "the copy has the persona's settings");
        persona.Rate = 0.5f;
        Expect(Mathf.IsEqualApprox(TtsServer.GetPersona("unit").Rate, 0.5f), "edits are registered again");
        SubtitleServer.Speakers = null;
        Expect(!TtsServer.HasPersona("unit"), "the persona is removed with the speakers");
        var gamePersona = new TtsPersona();
        gamePersona.PersonaName = "unit";
        TtsServer.AddPersona(gamePersona);
        SubtitleServer.Speakers = speakers;
        Expect(TtsServer.GetPersona("unit") == gamePersona, "a persona of the game is not overwritten");
        SubtitleServer.Speakers = null;
        Expect(TtsServer.GetPersona("unit") == gamePersona, "a persona of the game is not removed");
        TtsServer.RemovePersona("unit");
    }

    private void TestLabel()
    {
        DialogueSpeaker anna = MakeSpeaker("anna", "Anna Smith");
        anna.Color = new Color(0, 1, 0);
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(anna);
        SubtitleServer.Speakers = speakers;
        var subtitle = new Subtitle();
        var segment = new SubtitleSegment();
        segment.StartTime = 0.0;
        segment.EndTime = 5.0;
        segment.Text = "Hello";
        segment.Speaker = "anna";
        subtitle.AddSegment(segment);
        var player = new Godot.SubtitlePlayer();
        player.Subtitle = subtitle;
        AddChild(player);
        var label = new SubtitleLabel();
        label.FollowAccessibilitySettings = false;
        AddChild(label);
        label.Player = label.GetPathTo(player);
        player.Play(0.5);
        Expect(label.GetSubtitleText().Contains("[color=#00ff00ff]Anna Smith: Hello[/color]"), "SubtitleLabel uses the speaker name and color");
        label.QueueFree();
        player.QueueFree();
    }

    private void OnSpeakersChanged(DialogueSpeakers speakers)
    {
        _changes.Add(speakers);
    }
}
