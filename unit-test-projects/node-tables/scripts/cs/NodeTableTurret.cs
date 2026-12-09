using Godot;

namespace TruelyInteractive.NodeTables;

/// <summary>A C# script class for the c: filter checks of node tables.</summary>
[GlobalClass]
public partial class NodeTableTurret : Node2D
{
    [Export] public float Range { get; set; } = 4.5f;
    [Export] public int Ammo { get; set; } = 12;
}
