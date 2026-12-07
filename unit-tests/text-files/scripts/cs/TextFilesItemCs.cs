using Godot;

namespace TruelyInteractive.TextFilesFormat;

/// <summary>Script class for the Text Files round trips. Same fields as scripts/gd/text_files_item.gd.</summary>
[GlobalClass]
public partial class TextFilesItemCs : Resource
{
    [Export] public string ItemName { get; set; } = "";
    [Export] public int Count { get; set; } = 0;
    [Export] public float Weight { get; set; } = 0.0f;
}
