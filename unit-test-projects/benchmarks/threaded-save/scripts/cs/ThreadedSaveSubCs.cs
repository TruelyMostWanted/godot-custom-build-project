using Godot;

namespace TruelyInteractive.ThreadedSaveBench;

/// <summary>Built-in subresource with a C# script, for the threaded-save benchmark.</summary>
public partial class ThreadedSaveSubCs : Resource
{
    [Export] public int Id { get; set; }
    [Export] public string Label { get; set; } = "";
}
