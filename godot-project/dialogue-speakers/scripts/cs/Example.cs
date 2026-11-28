using Godot;

namespace TruelyInteractive.Speakers;

/// <summary>Minimal example of Dialogue Speakers: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Describe a speaker.
        var anna = new DialogueSpeaker();
        anna.Id = "anna";
        anna.DisplayName = "Anna";
        anna.Color = Colors.Coral;
        anna.PortraitPath = "res://icon.svg";

        // Give the speaker a text-to-speech voice.
        var voice = new TtsPersona();
        voice.Language = "en";
        voice.Rate = 1.1f;
        anna.TtsPersona = voice;

        // Collect the speakers of the game.
        var ben = new DialogueSpeaker();
        ben.Id = "ben";
        var speakers = new DialogueSpeakers();
        speakers.AddSpeaker(anna);
        speakers.AddSpeaker(ben);
        GD.Print("Problems: ", string.Join(", ", speakers.Validate()));

        // Use them in the project (normally set in audio/subtitles/speakers).
        SubtitleServer.Singleton.SpeakersChanged += OnSpeakersChanged;
        SubtitleServer.Speakers = speakers;

        // Show a line: name, color and portrait come from the speaker.
        DialogueSpeaker speaker = SubtitleServer.Speakers.GetSpeaker("anna");
        string nameText = speaker.GetTranslatedName();
        Texture2D portrait = speaker.LoadPortrait();
        GD.Print("Name: ", nameText, " color: ", speaker.Color, " portrait: ", portrait);

        // Subtitles name the speaker by id.
        var segment = new SubtitleSegment();
        segment.Text = "Hello!";
        segment.Speaker = "anna";
        GD.Print("Subtitle speaker: ", SubtitleServer.GetDisplaySpeaker(null, segment));

        // Speak a line without a recording with the speaker's voice.
        GD.Print("Persona registered: ", TtsServer.HasPersona("anna"));
        if (TtsServer.IsAvailable())
        {
            TtsServer.SpeakWithPersona("Hello!", "anna");
        }

        SubtitleServer.Singleton.SpeakersChanged -= OnSpeakersChanged;
        SubtitleServer.Speakers = null;
        GetTree().Quit();
    }

    private static void OnSpeakersChanged(DialogueSpeakers speakers)
    {
        GD.Print("Speakers: ", string.Join(", ", speakers.GetIds()));
    }
}
