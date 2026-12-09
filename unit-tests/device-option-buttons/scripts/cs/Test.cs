using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DeviceOptionButtons;

/// <summary>Full API test of the Device Option Buttons. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<Variant> _selected = new();

    protected override Task RunTests()
    {
        TestInputDevices();
        TestScreens();
        TestResolutions();
        TestGraphicsPresets();
        return Task.CompletedTask;
    }

    private void TestInputDevices()
    {
        var devices = new InputDeviceOptionButton();
        AddChild(devices);
        ExpectEqual(devices.Device, (int)InputDeviceOptionButton.DeviceAny, "Any device is the default");
        Expect(devices.ShowAny && devices.ShowKeyboard && devices.ShowMouse && devices.ShowJoypads, "every kind is shown by default");
        ExpectEqual((int)devices.GetItemMetadata(0), (int)InputDeviceOptionButton.DeviceAny, "Any device comes first");
        ExpectEqual(devices.GetItemText(1), "Keyboard", "then the keyboard");
        ExpectEqual(devices.GetItemText(2), "Mouse", "then the mouse");
        ExpectEqual(devices.ItemCount, 3 + Input.GetConnectedJoypads().Count, "one entry per gamepad");

        devices.Device = 0;
        devices.ShowAny = false;
        ExpectEqual(devices.GetItemText(devices.Selected), "Keyboard", "device 0 without a gamepad selects the keyboard");
        devices.Device = 7;
        ExpectEqual(devices.GetItemText(devices.Selected), "Gamepad 8", "a stored gamepad that is not connected stays visible");

        devices.ApplyToSettings = true;
        devices.DeviceSelected += (device) => _selected.Add(device);
        devices.Select(2);
        devices.EmitSignal(OptionButton.SignalName.ItemSelected, 2);
        Expect(_selected.Count == 1 && (int)_selected[0] == 0, "device_selected gives the device of the mouse");
        ExpectEqual(InputSettingsServer.GetFirstPlayerDeviceId(), 0, "the settings get the device");
        InputSettingsServer.SetFirstPlayerDeviceId((int)InputDeviceOptionButton.DeviceAny);
        devices.QueueFree();
    }

    private void TestScreens()
    {
        _selected.Clear();
        var screens = new ScreenOptionButton();
        AddChild(screens);
        ExpectEqual(screens.Screen, (int)DisplayServer.ScreenPrimary, "Primary is the default");
        Expect(!screens.ApplyToSettings, "not bound to the settings by default");
        ExpectEqual(screens.ItemCount, DisplayServer.GetScreenCount() + 1, "Primary plus one entry per screen");
        ExpectEqual(screens.Selected, 0, "Primary is selected");
        screens.Screen = 9;
        ExpectEqual((int)screens.GetItemMetadata(screens.Selected), 9, "a stored screen that is not connected stays visible");
        screens.ScreenSelected += (screen) => _selected.Add(screen);
        screens.EmitSignal(OptionButton.SignalName.ItemSelected, 0);
        Expect(_selected.Count == 1 && (int)_selected[0] == (int)DisplayServer.ScreenPrimary, "screen_selected gives the screen");
        screens.QueueFree();
    }

    private void TestResolutions()
    {
        _selected.Clear();
        var sizes = new ResolutionOptionButton();
        Expect(sizes.IncludeCurrent, "the current size is included by default");
        Expect(sizes.Resolutions.Length == 0, "the built-in list is the default");
        sizes.IncludeCurrent = false;
        sizes.Resolutions = new[] { new Vector2(800, 600), new Vector2(640, 480) };
        sizes.Resolution = new Vector2I(10000, 9000);
        AddChild(sizes);
        ExpectEqual((Vector2I)sizes.GetItemMetadata(sizes.Selected), new Vector2I(10000, 9000), "a stored size stays visible");
        ExpectEqual((Vector2I)sizes.GetItemMetadata(sizes.ItemCount - 1), new Vector2I(10000, 9000), "the sizes are sorted, smallest first");
        sizes.ResolutionSelected += (size) => _selected.Add(size);
        sizes.EmitSignal(OptionButton.SignalName.ItemSelected, 0);
        Expect(_selected.Count == 1 && (Vector2I)_selected[0] == (Vector2I)sizes.GetItemMetadata(0), "resolution_selected gives the size");
        ExpectEqual(sizes.Screen, (int)DisplayServer.ScreenPrimary, "the primary screen limits the list by default");
        sizes.QueueFree();
    }

    private void TestGraphicsPresets()
    {
        _selected.Clear();
        var presets = new GraphicsPresetOptionButton();
        AddChild(presets);
        var names = GraphicsPresetSettingsServer.GetPresetNames();
        ExpectEqual(presets.ItemCount, names.Length + 1, "the presets plus Custom");
        ExpectEqual((string)presets.GetItemMetadata(presets.ItemCount - 1), GraphicsPresetSettingsServer.GetCustomPresetName(), "Custom comes last");
        presets.Preset = "Missing preset";
        ExpectEqual((string)presets.GetItemMetadata(presets.Selected), "Missing preset", "a stored preset that no longer exists stays visible");
        presets.PresetSelected += (preset) => _selected.Add(preset);
        presets.EmitSignal(OptionButton.SignalName.ItemSelected, presets.ItemCount - 2);
        Expect(_selected.Count == 1 && (string)_selected[0] == (string)presets.GetItemMetadata(presets.ItemCount - 2), "preset_selected gives the name");
        presets.QueueFree();
    }
}
