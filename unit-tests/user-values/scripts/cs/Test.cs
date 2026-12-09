using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.UserValuesGuide;

/// <summary>
/// Full API test of User Values (UserValues, UserValuesServer). Same tests as scripts/gd/Test.gd.
/// Engine errors printed on purpose, once each: a Resource, an Array with a Resource, a Callable, an empty key, a value over max_size_kb.
/// </summary>
public partial class Test : FeatureTest
{
    private const string FilePath = "user://user_values.bin";
    private const string MaxSizeSetting = "application/user_values/max_size_kb";
    private const string KeySetting = "application/user_values/encryption_key";

    private readonly List<string> _changes = new();

    protected override Task RunTests()
    {
        UserValuesServer.Clear();
        TestProjectSettings();
        TestSetAndGet();
        TestTypes();
        TestCopies();
        TestRefused();
        TestLimit();
        TestSignal();
        TestEraseAndClear();
        TestGetValues();
        TestResource();
        TestSave();
        Cleanup();
        return Task.CompletedTask;
    }

    private void OnValueChanged(string key, Variant value)
    {
        var text = value.VariantType == Variant.Type.Nil ? "null" : value.ToString();
        _changes.Add($"{key}={text}");
    }

    private void TestProjectSettings()
    {
        ExpectEqual((long)ProjectSettings.GetSetting(MaxSizeSetting), 2048L, "max_size_kb defaults to 2048");
        ExpectEqual((string)ProjectSettings.GetSetting(KeySetting), "", "encryption_key defaults to empty");
    }

    private void TestSetAndGet()
    {
        ExpectEqual(UserValuesServer.SetValue("tutorial_seen", true), Error.Ok, "SetValue returns Ok");
        Expect(UserValuesServer.HasValue("tutorial_seen"), "HasValue after SetValue");
        ExpectEqual(UserValuesServer.GetValue("tutorial_seen").AsBool(), true, "GetValue returns the value");
        Expect(!UserValuesServer.HasValue("missing"), "HasValue of a missing key is false");
        ExpectEqual(UserValuesServer.GetValue("missing").VariantType, Variant.Type.Nil, "GetValue of a missing key is null");
        ExpectEqual(UserValuesServer.GetValue("missing", 7).AsInt32(), 7, "GetValue returns the default");
        Expect(UserValuesServer.GetKeys().Contains("tutorial_seen"), "GetKeys lists the key");
    }

    private void TestTypes()
    {
        var values = new Godot.Collections.Dictionary
        {
            { "int", 1200 },
            { "float", 0.5 },
            { "string", "Ada" },
            { "string_name", new StringName("hero") },
            { "vector3", new Vector3(1, 2, 3) },
            { "color", Colors.Red },
            { "array", new Godot.Collections.Array { 1, "two", new Vector2I(3, 4) } },
            { "dictionary", new Godot.Collections.Dictionary { { "level", 3 } } },
            { "bytes", new byte[] { 0, 1, 255 } },
        };
        foreach (var (key, expected) in values)
        {
            ExpectEqual(UserValuesServer.SetValue(key.AsString(), expected), Error.Ok, $"SetValue of {key}");
        }
        foreach (var (key, expected) in values)
        {
            var value = UserValuesServer.GetValue(key.AsString());
            ExpectEqual(value.VariantType, expected.VariantType, $"type of {key}");
            ExpectEqual(value.ToString(), expected.ToString(), $"value of {key}");
        }
    }

    private void TestCopies()
    {
        var list = new Godot.Collections.Array { 1 };
        UserValuesServer.SetValue("list", list);
        list.Add(2);
        var returned = UserValuesServer.GetValue("list").AsGodotArray();
        returned.Add(3);
        ExpectEqual(UserValuesServer.GetValue("list").AsGodotArray().Count, 1, "stored arrays are copies");
    }

    private void TestRefused()
    {
        var resource = new Resource();
        ExpectEqual(UserValuesServer.SetValue("resource", resource), Error.InvalidParameter, "a Resource is refused");
        ExpectEqual(UserValuesServer.SetValue("nested", new Godot.Collections.Array { 1, resource }), Error.InvalidParameter, "an Array with a Resource is refused");
        ExpectEqual(UserValuesServer.SetValue("callable", Callable.From(Cleanup)), Error.InvalidParameter, "a Callable is refused");
        ExpectEqual(UserValuesServer.SetValue("", 1), Error.InvalidParameter, "an empty key is refused");
        Expect(!UserValuesServer.HasValue("resource"), "a refused value is not stored");
        Expect(!UserValuesServer.HasValue("nested"), "a refused Array is not stored");
    }

    private void TestLimit()
    {
        ProjectSettings.SetSetting(MaxSizeSetting, 1);
        UserValuesServer.Clear();
        ExpectEqual(UserValuesServer.SetValue("name", "small"), Error.Ok, "a small value fits into 1 KiB");
        ExpectEqual(UserValuesServer.SetValue("big", new string('x', 2000)), Error.OutOfMemory, "a value over max_size_kb fails");
        Expect(!UserValuesServer.HasValue("big"), "the value over the limit is not stored");
        ExpectEqual(UserValuesServer.GetValue("name").AsString(), "small", "the other values stay");
        ProjectSettings.SetSetting(MaxSizeSetting, 2048);
    }

    private void TestSignal()
    {
        UserValuesServer.Clear();
        _changes.Clear();
        UserValuesServer.ValueChanged += OnValueChanged;
        UserValuesServer.SetValue("slot", 2);
        UserValuesServer.SetValue("slot", 2);
        UserValuesServer.SetValue("slot", 3);
        UserValuesServer.Erase("slot");
        UserValuesServer.ValueChanged -= OnValueChanged;
        ExpectEqual(string.Join(",", _changes), "slot=2,slot=3,slot=null", "ValueChanged on change and erase, not on an equal value");
    }

    private void TestEraseAndClear()
    {
        UserValuesServer.SetValue("a", 1);
        UserValuesServer.SetValue("b", 2);
        UserValuesServer.Erase("a");
        Expect(!UserValuesServer.HasValue("a"), "Erase removes the value");
        UserValuesServer.Erase("a");
        Expect(UserValuesServer.HasValue("b"), "Erase of a missing key keeps the others");
        UserValuesServer.Clear();
        Expect(UserValuesServer.GetKeys().Length == 0, "Clear removes all values");
    }

    private void TestGetValues()
    {
        UserValuesServer.SetValue("character", "knight");
        UserValues userValues = UserValuesServer.GetValues();
        ExpectEqual(userValues.Values["character"].AsString(), "knight", "GetValues holds the values");
        userValues.Values["character"] = "mage";
        ExpectEqual(UserValuesServer.GetValue("character").AsString(), "knight", "GetValues is a copy");
    }

    private void TestResource()
    {
        var userValues = GD.Load<UserValues>("res://resources/user_values_example.tres");
        ExpectEqual(userValues.Values["last_slot"].AsInt32(), 2, "the example resource loads");
        ExpectEqual(userValues.Values.Keys.Count, 2, "the example resource has two values");
    }

    private void TestSave()
    {
        UserValuesServer.SetValue("high_score", 1200);
        ExpectEqual(UserValuesServer.Save(), Error.Ok, "Save returns Ok");
        Expect(FileAccess.FileExists(FilePath), "Save writes user://user_values.bin");
        Expect(!FileAccess.FileExists(FilePath + ".tmp"), "Save leaves no temporary file");
        using var file = FileAccess.Open(FilePath, FileAccess.ModeFlags.Read);
        ExpectEqual(file.GetBuffer(4).GetStringFromAscii(), "UVAL", "the file starts with UVAL");
    }

    private void Cleanup()
    {
        UserValuesServer.Clear();
        UserValuesServer.Save();
        DirAccess.RemoveAbsolute(FilePath);
    }
}
