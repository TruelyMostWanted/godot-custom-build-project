using Godot;

namespace TruelyInteractive.AudioBusSlider;

/// <summary>Minimal example of Audio Bus Slider: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // A slider for the Master bus, 0 to 100 percent
        var slider = new AudioBusHSlider();
        slider.BusName = "Master";
        AddChild(slider);
        GD.Print("Slider value: ", slider.Value);

        // Decibel instead of percent, not saved
        var decibel = new AudioBusVSlider();
        decibel.BusName = "Master";
        decibel.DisplayMode = AudioBusVSlider.DisplayModeEnum.Decibel;
        decibel.Store = false;
        AddChild(decibel);
        GD.Print("Decibel range: ", decibel.MinValue, " to ", decibel.MaxValue);

        // Mute at zero and a mute button
        slider.MuteOnZero = true;
        slider.ToggleMute();
        slider.ToggleMute();
        GetTree().Quit();
    }
}
