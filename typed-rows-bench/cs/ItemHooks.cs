using Godot;
using Godot.Collections;

// #588 correctness: an exported property with a setter and a dynamic property handled by _Set()/_Get().
[GlobalClass]
public partial class ItemHooks : Resource
{
    int _itemLevel;
    public int SetCalls;
    public long DynStored;

    [Export] public int Id { get; set; }

    [Export]
    public int ItemLevel
    {
        get => _itemLevel;
        set
        {
            _itemLevel = value * 2;
            SetCalls++;
        }
    }

    public override Array<Dictionary> _GetPropertyList() => new()
    {
        new Dictionary { { "name", "Dyn" }, { "type", (int)Variant.Type.Int }, { "usage", (int)PropertyUsageFlags.Storage } },
    };

    public override bool _Set(StringName property, Variant value)
    {
        if (property == "Dyn")
        {
            DynStored = value.AsInt64() * 10;
            return true;
        }
        return false;
    }

    public override Variant _Get(StringName property) => property == "Dyn" ? DynStored : default;
}
