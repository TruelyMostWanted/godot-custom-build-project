using Godot;

namespace TruelyInteractive.ValueRules;

/// <summary>Minimal example of Value Rules: the snippets of the wiki guide, in order.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Values-And-Rules-Changes</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Flags: a list of names
        var script = GD.Load<GDScript>("res://value-rules/scripts/gd/ValueRulesItem.gd");
        var item = (GodotObject)script.New();
        item.Set("elements", 6);
        item.Set("icon", GD.Load<Texture2D>("res://value-rules/resources/icon.png"));
        var values = Godot.DataMapper.ToValues(item, null);
        GD.Print(values);
        // Read back: the enum name, the color hex and the resource path
        var back = Godot.DataMapper.FromValues(values, script).AsGodotObject();
        GD.Print(back.Get("elements"), " ", back.Get("category"), " ", back.Get("tint"), " ", ((Resource)back.Get("icon")).ResourcePath);
        GetTree().Quit();
    }
}
