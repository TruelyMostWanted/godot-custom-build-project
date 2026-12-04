using Godot;

namespace TruelyInteractive.ThreadedSaveBench;

/// <summary>Built-in subresource with a C# script, for the threaded-save benchmark.</summary>
[GlobalClass]
public partial class SubCs : Resource
{
    [Export] public int Id { get; set; }
    [Export] public string Label { get; set; } = "";
}
