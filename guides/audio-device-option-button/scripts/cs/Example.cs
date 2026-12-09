using Godot;

namespace TruelyInteractive.AudioDeviceOptionButtons;

/// <summary>Minimal example of Audio Device Option Button: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Adding the menu.
        var output = new AudioDeviceOptionButton { DeviceKind = AudioDeviceOptionButton.Kind.Output };
        output.DeviceSelected += device => GD.Print("Output: ", device);
        AddChild(output);

        // The microphone.
        var input = new AudioDeviceOptionButton { DeviceKind = AudioDeviceOptionButton.Kind.Input };
        AddChild(input);

        // Saving the choice.
        var saved = new AudioDeviceOptionButton { ApplyToSettings = true };
        AddChild(saved);

        GetTree().Quit();
    }
}
