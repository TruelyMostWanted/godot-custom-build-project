using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DeviceOptionButtons;

/// <summary>Full API test of the Device Option Buttons. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private readonly List<Variant> _selected = new();

    protected override async Task RunTests()
    {
        TestInputDevices();
        TestScreens();
        TestResolutions();
        TestGpus();
        await TestWindows();
        await TestInputActions();
        TestTtsVoices();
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
        // ShowAny is off: Keyboard, Mouse, then the stored device that is not listed otherwise.
        devices.Select(1);
        devices.EmitSignal(OptionButton.SignalName.ItemSelected, 1);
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

    private void TestGpus()
    {
        _selected.Clear();
        var gpus = new GpuOptionButton();
        AddChild(gpus);
        string[] adapters = GpuOptionButton.GetAdapterNames();
        ExpectEqual(gpus.GpuIndex, (int)GpuOptionButton.GpuIndexAutomatic, "Automatic is the default");
        ExpectEqual(gpus.ItemCount, adapters.Length + 1, "Automatic plus one entry per adapter");
        ExpectEqual(gpus.Disabled, adapters.Length == 0, "disabled without an adapter list (Compatibility, Web, headless)");
        gpus.GpuIndex = adapters.Length + 3;
        ExpectEqual((int)gpus.GetItemMetadata(gpus.Selected), adapters.Length + 3, "a stored adapter that is gone stays visible");
        gpus.GpuSelected += (index) => _selected.Add(index);
        gpus.EmitSignal(OptionButton.SignalName.ItemSelected, 0);
        Expect(_selected.Count == 1 && (int)_selected[0] == (int)GpuOptionButton.GpuIndexAutomatic, "gpu_selected gives the index");
        WindowSettingsServer.SetGpuIndex(1);
        ExpectEqual(WindowSettingsServer.GetGpuIndex(), 1, "the GPU is a window setting");
        Expect(WindowSettingsServer.Singleton.GetRestartRequiredNames().Contains("gpu_index"), "a new GPU needs a restart");
        WindowSettingsServer.SetGpuIndex((int)GpuOptionButton.GpuIndexAutomatic);
        gpus.QueueFree();
    }

    private async Task TestWindows()
    {
        _selected.Clear();
        var windows = new WindowOptionButton();
        AddChild(windows);
        int count = windows.ItemCount;
        Expect(count >= 1, "the root window is listed");
        Expect(windows.GetSelectedWindow() == GetTree().Root, "the root window is selected");
        var tool = new Window();
        tool.Title = "Tool window";
        AddChild(tool);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        ExpectEqual(windows.ItemCount, count + 1, "a new window is listed in the next frame");
        windows.WindowSelected += (window) => _selected.Add(window);
        windows.Select(count);
        windows.EmitSignal(OptionButton.SignalName.ItemSelected, count);
        Expect(_selected.Count == 1 && (Window)_selected[0] == tool, "window_selected gives the window");
        tool.Free();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        ExpectEqual(windows.ItemCount, count, "a removed window leaves the list");
        windows.QueueFree();
    }

    private async Task TestInputActions()
    {
        _selected.Clear();
        var actions = new InputActionOptionButton();
        AddChild(actions);
        Expect(!actions.ShowBuiltinActions, "built-in actions are hidden by default");
        Expect(!HasItem(actions, "ui_accept"), "ui_accept is hidden");
        actions.ShowBuiltinActions = true;
        Expect(HasItem(actions, "ui_accept"), "ui_accept is listed on request");
        InputMap.AddAction("option_button_jump_cs");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(HasItem(actions, "option_button_jump_cs"), "a new action is listed in the next frame");
        actions.Action = "option_button_jump_cs";
        ExpectEqual(actions.GetItemText(actions.Selected), "option_button_jump_cs", "action selects its entry");
        actions.ActionSelected += (action) => _selected.Add(action);
        actions.EmitSignal(OptionButton.SignalName.ItemSelected, actions.Selected);
        Expect(_selected.Count == 1 && (StringName)_selected[0] == "option_button_jump_cs", "action_selected gives the name");
        InputMap.EraseAction("option_button_jump_cs");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(!HasItem(actions, "option_button_jump_cs"), "an erased action leaves the list");
        actions.QueueFree();
    }

    private void TestTtsVoices()
    {
        _selected.Clear();
        var voices = new TtsVoiceOptionButton();
        voices.VoiceLanguage = "en";
        AddChild(voices);
        ExpectEqual(voices.VoiceLanguage, "en", "VoiceLanguage is stored");
        ExpectEqual((string)voices.GetItemMetadata(0), "", "Default comes first");
        ExpectEqual(voices.Disabled, !TtsVoiceOptionButton.IsTtsAvailable(), "disabled without text-to-speech");
        voices.Voice = "voice-that-does-not-exist";
        ExpectEqual((string)voices.GetItemMetadata(voices.Selected), "voice-that-does-not-exist", "a stored voice stays visible");
        voices.VoiceSelected += (voice) => _selected.Add(voice);
        voices.EmitSignal(OptionButton.SignalName.ItemSelected, 0);
        Expect(_selected.Count == 1 && (string)_selected[0] == "", "voice_selected gives the voice id");
        voices.QueueFree();
    }

    private static bool HasItem(OptionButton button, string text)
    {
        for (int index = 0; index < button.ItemCount; index++)
        {
            if (button.GetItemText(index) == text)
            {
                return true;
            }
        }
        return false;
    }
}
