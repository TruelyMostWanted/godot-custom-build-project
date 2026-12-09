using Godot;
using Godot.Collections;

namespace TruelyInteractive.UserClassRows;

/// <summary>A user class with a property that only _Set() and _Get() know. Same as scripts/gd/shop_item_dynamic.gd.</summary>
[GlobalClass]
public partial class ShopItemDynamicCs : Resource
{
    public Dictionary Stats { get; } = new();

    public override Array<Dictionary> _GetPropertyList()
    {
        return new Array<Dictionary>
        {
            new Dictionary
            {
                { "name", "stat_hp" },
                { "type", (int)Variant.Type.Int },
                { "usage", (int)(PropertyUsageFlags.Storage | PropertyUsageFlags.Editor) },
            },
        };
    }

    public override bool _Set(StringName property, Variant value)
    {
        if (property != "stat_hp")
        {
            return false;
        }
        Stats["hp"] = value;
        return true;
    }

    public override Variant _Get(StringName property)
    {
        if (property != "stat_hp")
        {
            return default;
        }
        return Stats.ContainsKey("hp") ? Stats["hp"] : 0;
    }
}
