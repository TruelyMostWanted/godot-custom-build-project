using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.AudioWaveform;

/// <summary>Full API test of the Audio Waveform (AudioWaveform, AudioWaveformData). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<double> _clicked = new();

    protected override async Task RunTests()
    {
        await TestData();
        TestControl();
        TestEmptyState();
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

    private void OnPositionClicked(double time)
    {
        _clicked.Add(time);
    }
}
