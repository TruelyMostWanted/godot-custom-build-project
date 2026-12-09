using Godot;

namespace TruelyInteractive.UserClassRows;

/// <summary>A user class whose setter limits the value: LoadArray() runs it. Same as scripts/gd/shop_item_checked.gd.</summary>
[GlobalClass]
public partial class ShopItemCheckedCs : Resource
{
    private int _level = 1;

    [Export]
    public int Level
    {
        get => _level;
        set => _level = Mathf.Clamp(value, 1, 99);
    }
}
