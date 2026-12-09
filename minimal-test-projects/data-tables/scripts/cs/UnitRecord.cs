using Godot;

namespace TruelyInteractive.DataTables;

/// <summary>A unit record: the script class of the CreateFromClass() test.</summary>
[GlobalClass]
public partial class UnitRecord : Resource
{
    [Export] public long Id { get; set; }
    [Export] public string Name { get; set; } = "";
    [Export] public long Hp { get; set; }
}
