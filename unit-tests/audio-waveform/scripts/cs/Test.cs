using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.AudioWaveform;

/// <summary>Full API test of the Audio Waveform (AudioWaveform, AudioWaveformData, AudioWaveformTexture). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<double> _clicked = new();

    protected override async Task RunTests()
    {
        await TestData();
        TestControl();
        TestEmptyState();
        await TestTexture();
    }

    // Mono PCM16 at the mix rate: the first half is silent, the second half a constant 0.5.
    private static AudioStreamWav MakeStream(float seconds)
    {
        int rate = (int)AudioServer.GetMixRate();
        int frames = (int)(rate * seconds);
        var bytes = new byte[frames * 2];
        for (int i = frames / 2; i < frames; i++)
        {
            bytes[i * 2 + 1] = 0x40;
        }
        var stream = new AudioStreamWav();
        stream.Format = AudioStreamWav.FormatEnum.Format16Bits;
        stream.MixRate = rate;
        stream.Data = bytes;
        return stream;
    }

    private async Task TestData()
    {
        var empty = AudioWaveformData.Create(new AudioStreamGenerator());
        Expect(empty.IsReady(), "a stream without a length is ready at once");
        ExpectEqual(empty.GetLength(), 0.0f, "no length");
        ExpectEqual(empty.GetMax(0.0f, 1.0f), 0.0f, "no peaks");

        var data = AudioWaveformData.Create(MakeStream(1.0f), 20);
        if (!data.IsReady())
        {
            await ToSignal(data, AudioWaveformData.SignalName.Generated);
        }
        Expect(data.IsReady(), "generated is emitted when done");
        Expect(Mathf.IsEqualApprox(data.GetLength(), 1.0f), "the length of the stream");
        Expect(Mathf.Abs(data.GetMax(0.05f, 0.4f)) < 0.02f, "the silent half has no peaks");
        Expect(Mathf.Abs(data.GetMax(0.6f, 0.95f) - 0.5f) < 0.02f, "the loud half has its maximum");
        Expect(Mathf.Abs(data.GetMin(0.6f, 0.95f) - 0.5f) < 0.02f, "the loud half has its minimum");
    }

    private void TestControl()
    {
        var player = new AudioStreamPlayer();
        AddChild(player);
        var waveform = new Godot.AudioWaveform();
        waveform.AddThemeStyleboxOverride("background", new StyleBoxEmpty());
        AddChild(waveform);
        waveform.Size = new Vector2(200, 50);

        ExpectEqual(waveform.FramesPerPeak, 20, "frames_per_peak defaults to 20");
        Expect(waveform.ShowPlayhead, "the playhead is shown by default");
        Expect(waveform.SeekOnClick, "a click seeks by default");
        Expect(!waveform.Mirror, "not mirrored by default");
        waveform.Mirror = true;
        Expect(waveform.Mirror, "mirror is stored");
        waveform.FramesPerPeak = 40;
        ExpectEqual(waveform.FramesPerPeak, 40, "frames_per_peak is stored");

        // The player wins over the stream.
        waveform.Stream = MakeStream(2.0f);
        player.Stream = MakeStream(1.0f);
        waveform.Player = waveform.GetPathTo(player);
        ExpectEqual(waveform.Player, waveform.GetPathTo(player), "player is stored");

        // The time window maps the width: 100 of 200 pixels in 0.5..1.0 s is 0.75 s.
        waveform.StartTime = 0.5f;
        waveform.EndTime = 1.0f;
        ExpectEqual(waveform.StartTime, 0.5f, "start_time is stored");
        ExpectEqual(waveform.EndTime, 1.0f, "end_time is stored");
        waveform.PositionClicked += OnPositionClicked;
        var click = new InputEventMouseButton();
        click.ButtonIndex = MouseButton.Left;
        click.Pressed = true;
        click.Position = new Vector2(100, 25);
        GetViewport().PushInput(click);
        Expect(_clicked.Count == 1 && Mathf.IsEqualApprox(_clicked[0], 0.75), "position_clicked gives the time in the window");

        waveform.QueueFree();
        player.QueueFree();
    }

    private void TestEmptyState()
    {
        _clicked.Clear();
        var waveform = new Godot.AudioWaveform();
        waveform.Stream = new AudioStreamGenerator();
        AddChild(waveform);
        waveform.Size = new Vector2(200, 50);
        waveform.PositionClicked += OnPositionClicked;
        var click = new InputEventMouseButton();
        click.ButtonIndex = MouseButton.Left;
        click.Pressed = true;
        click.Position = new Vector2(100, 25);
        GetViewport().PushInput(click);
        Expect(_clicked.Count == 0, "a stream without a length gives no click and no error");
        waveform.QueueFree();
    }

    // 100 x 101 px, red on black, over the 1 s stream: silence first, then a constant 0.5.
    private async Task TestTexture()
    {
        var texture = new AudioWaveformTexture();
        texture.Stream = MakeStream(1.0f);
        texture.Width = 100;
        texture.Height = 101;
        texture.Color = Colors.Red;
        texture.BackgroundColor = Colors.Black;
        ExpectEqual(texture.GetSize(), new Vector2(100, 101), "the size is width x height");
        Expect(texture.GetImage() == null, "no image until the peaks are ready");
        await ToSignal(texture, Resource.SignalName.Changed);
        Image image = texture.GetImage();
        ExpectEqual(image.GetSize(), new Vector2I(100, 101), "the image has the size of the texture");
        ExpectEqual(image.GetPixel(10, 50), Colors.Red, "silence draws the centre line");
        ExpectEqual(image.GetPixel(90, 25), Colors.Red, "0.5 draws the row at 0.5");
        ExpectEqual(image.GetPixel(90, 50), Colors.Black, "0.5 does not draw the centre line");

        texture.Mode = AudioWaveformTexture.DrawMode.Volume;
        ExpectEqual(texture.Mode, AudioWaveformTexture.DrawMode.Volume, "mode is stored");
        await ToSignal(texture, Resource.SignalName.Changed);
        ExpectEqual(texture.GetImage().GetPixel(90, 75), Colors.Red, "volume fills up to the RMS");
        ExpectEqual(texture.GetImage().GetPixel(90, 25), Colors.Black, "volume is empty above the RMS");

        texture.Mode = AudioWaveformTexture.DrawMode.Waveform;
        texture.BeginTime = 0.5f;
        texture.EndTime = 1.0f;
        ExpectEqual(texture.BeginTime, 0.5f, "begin_time is stored");
        ExpectEqual(texture.EndTime, 1.0f, "end_time is stored");
        await ToSignal(texture, Resource.SignalName.Changed);
        ExpectEqual(texture.GetImage().GetPixel(10, 25), Colors.Red, "begin_time and end_time show the loud half only");

        texture.BeginTime = 0.0f;
        texture.EndTime = 0.0f;
        texture.Channels = AudioWaveformTexture.ChannelLayout.Separate;
        ExpectEqual(texture.Channels, AudioWaveformTexture.ChannelLayout.Separate, "channels is stored");
        await ToSignal(texture, Resource.SignalName.Changed);
        ExpectEqual(texture.GetImage().GetPixel(10, 25), Colors.Red, "the left band has its centre line");
        ExpectEqual(texture.GetImage().GetPixel(10, 75), Colors.Red, "the right band has its centre line");
        ExpectEqual(texture.GetImage().GetPixel(10, 50), Colors.Black, "the bands are apart");

        var empty = new AudioWaveformTexture();
        empty.Width = 8;
        empty.Height = 9;
        empty.BackgroundColor = Colors.Blue;
        empty.Mode = AudioWaveformTexture.DrawMode.Volume;
        empty.Stream = new AudioStreamGenerator();
        await ToSignal(empty, Resource.SignalName.Changed);
        ExpectEqual(empty.GetImage().GetPixel(4, 4), Colors.Blue, "a stream without a length draws the background only");
    }

    private void OnPositionClicked(double time)
    {
        _clicked.Add(time);
    }
}
