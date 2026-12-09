using Godot;

namespace TruelyInteractive.AudioWaveform;

/// <summary>Minimal example of Audio Waveform: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        // Showing the waveform of a player.
        var music = new AudioStreamPlayer();
        music.Stream = GD.Load<AudioStream>("res://audio-files/resources/kept_tone.ogg");
        AddChild(music);
        var waveform = new Godot.AudioWaveform();
        waveform.CustomMinimumSize = new Vector2(400, 80);
        AddChild(waveform);
        waveform.Player = waveform.GetPathTo(music);

        // Reacting to a click.
        waveform.PositionClicked += (time) => GD.Print("Clicked at ", time, " s");

        // Showing a part of the stream.
        waveform.StartTime = 0.0f;
        waveform.EndTime = 0.5f;
        waveform.Mirror = true;

        // Reading the peaks without a control.
        var data = AudioWaveformData.Create(music.Stream);
        if (!data.IsReady())
        {
            await ToSignal(data, AudioWaveformData.SignalName.Generated);
        }
        GD.Print("Length: ", data.GetLength(), " s, loudest peak: ", data.GetMax(0.0f, data.GetLength()));

        // Showing the waveform as a texture.
        var texture = new AudioWaveformTexture();
        texture.Stream = music.Stream;
        texture.Width = 256;
        texture.Height = 64;
        texture.Mode = AudioWaveformTexture.DrawMode.Volume;
        texture.Color = Colors.Orange;
        var icon = new TextureRect();
        icon.Texture = texture;
        AddChild(icon);
        await ToSignal(texture, Resource.SignalName.Changed);
        GD.Print("Texture ready: ", texture.GetSize());

        GetTree().Quit();
    }
}
