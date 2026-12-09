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

        // Picking the GPU for the next start.
        var gpus = new GpuOptionButton();
        gpus.GpuSelected += (index) => GD.Print("GPU from the next start: ", index);
        AddChild(gpus);

        // Picking a window.
        var windows = new WindowOptionButton();
        windows.WindowSelected += (window) => GD.Print("Window: ", window.Title);
        AddChild(windows);

        // Picking an input action.
        var actions = new InputActionOptionButton();
        actions.ActionSelected += (action) => GD.Print("Rebind ", action);
        AddChild(actions);

        // Picking a voice.
        var voices = new TtsVoiceOptionButton();
        voices.VoiceLanguage = "en";
        voices.VoiceSelected += (voice) => GD.Print("Voice: ", voice);
        AddChild(voices);

        GD.Print("Devices: ", devices.ItemCount, ", screens: ", screens.ItemCount, ", sizes: ", sizes.ItemCount, ", GPUs: ", gpus.ItemCount, ", windows: ", windows.ItemCount, ", actions: ", actions.ItemCount, ", voices: ", voices.ItemCount);
        GetTree().Quit();
    }
}
