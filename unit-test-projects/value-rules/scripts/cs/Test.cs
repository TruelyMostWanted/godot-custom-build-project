using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.ValueRules;

/// <summary>Full test of the value rules of DataMapper: flags, enums, colors, resources with a file. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private GDScript _ruleScript;

    protected override Task RunTests()
    {
        _ruleScript = GD.Load<GDScript>("res://scripts/gd/RuleItem.gd");
        TestFlags();
        TestEnum();
        TestColor();
        TestResourceFiles();
        return Task.CompletedTask;
    }

    private GodotObject MakeItem()
    {
        var item = (GodotObject)_ruleScript.New();
        item.Set("elements", 6);
        return item;
    }

    private void TestFlags()
    {
        var values = Godot.DataMapper.ToValues(MakeItem(), null).AsGodotDictionary();
        ExpectEqual(values["elements"].AsGodotArray().Count, 2, "flags are a list of two names");
        ExpectEqual(values["elements"].AsGodotArray()[0].ToString(), "ice", "the first flag is ice in lower case");
        ExpectEqual(values["elements"].AsGodotArray()[1].ToString(), "poison", "the second flag is poison in lower case");
        var record = new Godot.Collections.Dictionary { { "elements", new Godot.Collections.Array { "fire", "POISON" } } };
        var back = Godot.DataMapper.FromValues(record, _ruleScript).AsGodotObject();
        ExpectEqual((long)back.Get("elements"), 5L, "FromValues reads the names of the flags in any case");
        var empty = (GodotObject)_ruleScript.New();
        ExpectEqual(Godot.DataMapper.ToValues(empty, null).AsGodotDictionary()["elements"].AsGodotArray().Count, 0, "no flag set gives an empty list");
    }

    private void TestEnum()
    {
        var item = MakeItem();
        item.Set("category", 1);
        var values = Godot.DataMapper.ToValues(item, null).AsGodotDictionary();
        ExpectEqual(values["category"].ToString(), "armor", "an enum is written as its name in lower case");
        var record = new Godot.Collections.Dictionary { { "category", "WEAPON" } };
        var back = Godot.DataMapper.FromValues(record, _ruleScript).AsGodotObject();
        ExpectEqual((long)back.Get("category"), 0L, "an enum name is read in any case");
    }

    private void TestColor()
    {
        var values = Godot.DataMapper.ToValues(MakeItem(), null).AsGodotDictionary();
        ExpectEqual(values["tint"].ToString(), "#ff800080", "a translucent color is written as #rrggbbaa");
        var opaque = Godot.DataMapper.ToValues(new Color(1.0f, 0.5f, 0.0f), null).AsString();
        ExpectEqual(opaque, "#ff8000ff", "an opaque color is written as #rrggbbaa too");
        var record = new Godot.Collections.Dictionary { { "tint", "#00ff00ff" } };
        var back = Godot.DataMapper.FromValues(record, _ruleScript).AsGodotObject();
        ExpectEqual((Color)back.Get("tint"), Colors.Green, "a color is read from its hex code");
    }

    private void TestResourceFiles()
    {
        var item = MakeItem();
        item.Set("icon", GD.Load<Texture2D>("res://resources/icon.png"));
        item.Set("sound", GD.Load<AudioStream>("res://resources/sound.wav"));
        item.Set("preset", GD.Load<Resource>("res://resources/preset.tres"));
        var values = Godot.DataMapper.ToValues(item, null).AsGodotDictionary();
        ExpectEqual(values["icon"].ToString(), "res://resources/icon.png", "a png resource with a file is written as its path");
        ExpectEqual(values["sound"].ToString(), "res://resources/sound.wav", "a wav resource with a file is written as its path");
        ExpectEqual(values["preset"].ToString(), "res://resources/preset.tres", "a tres resource with a file is written as its path");
        var back = Godot.DataMapper.FromValues(values, _ruleScript).AsGodotObject();
        ExpectEqual(((Resource)back.Get("icon")).ResourcePath, "res://resources/icon.png", "the png path is read back to the resource");
        Expect(back.Get("sound").AsGodotObject() is AudioStream, "the wav path is read back to an audio stream");
        ExpectEqual(((Resource)back.Get("preset")).ResourcePath, "res://resources/preset.tres", "the tres path is read back to the resource");
    }
}
