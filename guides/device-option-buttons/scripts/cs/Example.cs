using Godot;

namespace TruelyInteractive.DeviceOptionButtons;

/// <summary>Minimal example of Device Option Buttons: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Picking the input device.
        var devices = new InputDeviceOptionButton();
        devices.ShowMouse = false;
        devices.DeviceSelected += (device) => GD.Print("Player 1 device: ", device);
        AddChild(devices);

        // Picking the screen.
        var screens = new ScreenOptionButton();
        screens.ScreenSelected += (screen) => GD.Print("Screen: ", screen);
        AddChild(screens);

        // Picking the resolution.
        var sizes = new ResolutionOptionButton();
        sizes.ResolutionSelected += (size) => GD.Print("Window size: ", size);
        AddChild(sizes);
        if (OS.HasFeature("mobile"))
        {
            sizes.Hide();
        }

        // Picking the graphics preset.
        var presets = new GraphicsPresetOptionButton();
        presets.PresetSelected += (preset) => GD.Print("Preset: ", preset);
        AddChild(presets);

        GD.Print("Devices: ", devices.ItemCount, ", screens: ", screens.ItemCount, ", sizes: ", sizes.ItemCount, ", presets: ", presets.ItemCount);
        GetTree().Quit();
    }
}
