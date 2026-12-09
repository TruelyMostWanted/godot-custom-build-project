using Godot;

namespace TruelyInteractive.DataTables;

/// <summary>A nested resource of ItemEntry: the nested-mode checks of SerializerOptions.</summary>
[GlobalClass]
public partial class PriceData : Resource
{
    [Export] public long Price { get; set; }
    [Export] public string Currency { get; set; } = "";
}
