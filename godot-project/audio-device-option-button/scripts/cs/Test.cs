using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.AudioDeviceOptionButtons;

/// <summary>Full API test of the Audio Device Option Button (AudioDeviceOptionButton): lists, kinds, stored devices, settings. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override Task RunTests()
    {
        // The devices of the system.
        foreach (var kind in new[] { AudioDeviceOptionButton.Kind.Output, AudioDeviceOptionButton.Kind.Input })
        {
            string[] devices = AudioDeviceOptionButton.GetSystemDevices(kind);
            Expect(devices.Length >= 1 && devices[0] == "Default", $"Default comes first (kind {kind})");
            Expect(Array.IndexOf(devices, "Default", 1) < 0, $"Default is listed once (kind {kind})");
        }

        // The list is built when the button enters the tree.
        var menu = new AudioDeviceOptionButton();
        Expect(menu.ItemCount == 0, "empty before the tree");
        AddChild(menu);
        Expect(menu.GetDevices().SequenceEqual(AudioDeviceOptionButton.GetSystemDevices(AudioDeviceOptionButton.Kind.Output)), "the output devices are listed");
        Expect(menu.ItemCount == menu.GetDevices().Length, "one entry per device");
        Expect(menu.Device == "Default" && menu.Selected == 0, "Default is selected");
        Expect(menu.DeviceKind == AudioDeviceOptionButton.Kind.Output, "output is the default kind");
        menu.DeviceKind = AudioDeviceOptionButton.Kind.Input;
        Expect(menu.GetDevices().SequenceEqual(AudioDeviceOptionButton.GetSystemDevices(AudioDeviceOptionButton.Kind.Input)), "the kind switches the list");
        menu.DeviceKind = AudioDeviceOptionButton.Kind.Output;

        // A stored device that is not plugged in stays visible.
        var selected = new List<string>();
        menu.DeviceSelected += device => selected.Add(device);
        menu.Device = "Headset (unplugged)";
        Expect(Array.IndexOf(menu.GetDevices(), "Headset (unplugged)") >= 0, "an unknown device is added");
        Expect(menu.GetItemText(menu.Selected) == "Headset (unplugged)", "the unknown device is selected");
        menu.EmitSignal(OptionButton.SignalName.ItemSelected, 0);
        Expect(menu.Device == "Default", "selecting an entry sets the device");
        Expect(selected.Count == 1 && selected[0] == "Default", "device_selected is emitted");
        menu.Device = "";
        Expect(menu.Device == "Default", "an empty name is Default");

        // Bound to the settings.
        var bound = new AudioDeviceOptionButton { ApplyToSettings = true };
        AddChild(bound);
        Expect(bound.ApplyToSettings, "apply_to_settings is stored");
        bound.EmitSignal(OptionButton.SignalName.ItemSelected, 0);
        Expect(AudioDeviceSettingsServer.Singleton.OutputDevice == "Default", "the settings keep Default");
        Expect(bound.Device == AudioDeviceSettingsServer.Singleton.OutputDevice, "the button shows the device of the settings");

        menu.QueueFree();
        bound.QueueFree();
        return Task.CompletedTask;
    }
}
