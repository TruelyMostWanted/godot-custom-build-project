using Godot;

namespace TruelyInteractive.FlexContainer;

/// <summary>Minimal example of Flex Container: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        var row = new Godot.FlexContainer { Size = new Vector2(300, 100) };
        AddChild(row);
        row.Wrap = Godot.FlexContainer.WrapMode.Wrap;
        row.Justify = Godot.FlexContainer.JustifyMode.SpaceBetween;
        row.Gap = 8;
        for (int i = 0; i < 4; i++)
        {
            row.AddChild(new Panel { CustomMinimumSize = new Vector2(100, 40) });
        }
        // Per child: grow, shrink, basis and align_self.
        var first = row.GetChild<Control>(0);
        first.SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
        first.FlexBasis = 120;
        first.FlexShrink = 0;
        first.FlexAlignSelf = Control.FlexAlign.Center;
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        GD.Print("Lines: ", row.GetLineCount());
        GetTree().Quit();
    }
}
