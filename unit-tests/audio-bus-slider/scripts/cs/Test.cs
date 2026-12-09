using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.AudioBusSlider;

/// <summary>Full API test of Audio Bus Slider. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override Task RunTests()
    {
        AudioServer.AddBus();
        AudioServer.SetBusName(AudioServer.BusCount - 1, "SliderMusic");
        TestHorizontal();
        TestVertical();
        TestDecibel();
        TestStore();
        TestOutsideChange();
        TestUnknownBus();
        TestMute();
        // The test bus leaves no stored record behind; removed first, so the layout change warns about no missing bus.
        int record = AudioBusSettingsServer.Singleton.FindRecord("SliderMusic");
        if (record >= 0)
        {
            AudioBusSettingsServer.Singleton.RemoveRecord(record);
            AudioBusSettingsServer.Singleton.Save();
        }
        AudioServer.RemoveBus(AudioServer.BusCount - 1);
        return Task.CompletedTask;
    }

    private static int Bus()
    {
        return AudioServer.GetBusIndex("SliderMusic");
    }

    private void TestHorizontal()
    {
        var slider = new AudioBusHSlider();
        slider.BusName = "SliderMusic";
        slider.Store = false;
        // A Range emits ValueChanged only inside the tree, like a slider of a settings menu.
        AddChild(slider);
        ExpectEqual((int)slider.DisplayMode, (int)AudioBusHSlider.DisplayModeEnum.Linear, "default display mode");
        ExpectEqual(slider.MaxValue, 100.0, "linear maximum");
        slider.Value = 50.0;
        Expect(Mathf.IsEqualApprox(AudioServer.GetBusVolumeLinear(Bus()), 0.5f), "50 percent is linear 0.5");
        slider.Free();
    }

    private void TestVertical()
    {
        var slider = new AudioBusVSlider();
        slider.BusName = "SliderMusic";
        slider.Store = false;
        AddChild(slider);
        slider.Value = 100.0;
        Expect(Mathf.IsEqualApprox(AudioServer.GetBusVolumeDb(Bus()), 0.0f), "100 percent is 0 dB");
        slider.Free();
    }

    private void TestDecibel()
    {
        var slider = new AudioBusHSlider();
        slider.BusName = "SliderMusic";
        slider.Store = false;
        AddChild(slider);
        AudioServer.SetBusVolumeDb(Bus(), 0.0f);
        slider.DisplayMode = AudioBusHSlider.DisplayModeEnum.Decibel;
        Expect(Mathf.IsEqualApprox(AudioServer.GetBusVolumeDb(Bus()), 0.0f), "switching the mode keeps the bus volume");
        slider.DisplayMode = AudioBusHSlider.DisplayModeEnum.Linear;
        Expect(Mathf.IsEqualApprox(AudioServer.GetBusVolumeDb(Bus()), 0.0f), "switching back keeps the bus volume");
        slider.DisplayMode = AudioBusHSlider.DisplayModeEnum.Decibel;
        ExpectEqual(slider.MinValue, -80.0, "decibel minimum");
        ExpectEqual(slider.MaxValue, 24.0, "decibel maximum");
        slider.Value = -12.0;
        Expect(Mathf.IsEqualApprox(AudioServer.GetBusVolumeDb(Bus()), -12.0f), "decibel value is written");
        slider.Free();
    }

    private void TestStore()
    {
        var slider = new AudioBusHSlider();
        slider.BusName = "SliderMusic";
        slider.DisplayMode = AudioBusHSlider.DisplayModeEnum.Decibel;
        AddChild(slider);
        Expect(slider.Store, "store is on by default");
        slider.Value = -9.0;
        Expect(Mathf.IsEqualApprox(AudioBusSettingsServer.GetBusVolumeDb("SliderMusic"), -9.0f), "the settings server has the value");
        slider.Free();
    }

    private void TestOutsideChange()
    {
        var first = new AudioBusHSlider();
        var second = new AudioBusHSlider();
        first.BusName = "SliderMusic";
        second.BusName = "SliderMusic";
        first.DisplayMode = AudioBusHSlider.DisplayModeEnum.Decibel;
        second.DisplayMode = AudioBusHSlider.DisplayModeEnum.Decibel;
        AddChild(first);
        AddChild(second);
        first.Value = -20.0;
        Expect(Mathf.IsEqualApprox((float)second.Value, -20.0f), "a second slider of the bus follows");
        first.Free();
        second.Free();
    }

    private void TestUnknownBus()
    {
        var slider = new AudioBusHSlider();
        slider.BusName = "NoSuchBus";
        AddChild(slider);
        slider.Value = 10.0;
        Expect(Mathf.IsEqualApprox(AudioServer.GetBusVolumeDb(0), 0.0f), "an unknown bus changes nothing");
        slider.ToggleMute();
        slider.Free();
    }

    private void TestMute()
    {
        var slider = new AudioBusHSlider();
        slider.BusName = "SliderMusic";
        slider.Store = false;
        slider.MuteOnZero = true;
        AddChild(slider);
        slider.Value = 30.0;
        slider.Value = 0.0;
        Expect(AudioServer.IsBusMute(Bus()), "zero mutes the bus");
        slider.Value = 30.0;
        Expect(!AudioServer.IsBusMute(Bus()), "leaving zero unmutes it");
        slider.ToggleMute();
        Expect(AudioServer.IsBusMute(Bus()), "toggle_mute mutes");
        slider.ToggleMute();
        Expect(!AudioServer.IsBusMute(Bus()), "toggle_mute unmutes");
        slider.Free();
    }
}
