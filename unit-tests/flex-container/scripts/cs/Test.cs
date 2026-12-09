using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.FlexContainer;

/// <summary>Full API test of Flex Container. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private Godot.FlexContainer Make(Vector2 size, int count)
    {
        var container = new Godot.FlexContainer();
        container.Gap = 0;
        container.LineGap = 0;
        AddChild(container);
        for (int i = 0; i < count; i++)
        {
            container.AddChild(new Control { CustomMinimumSize = new Vector2(40, 20) });
        }
        container.Size = size;
        return container;
    }

    private static Control Child(Godot.FlexContainer container, int index) => container.GetChild<Control>(index);

    private async Task NextFrame() => await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

    protected override async Task RunTests()
    {
        await TestDefaults();
        await TestJustify();
        await TestGrowShrink();
        await TestWrap();
        await TestAlignDirection();
        TestGap();
    }

    private async Task TestDefaults()
    {
        var c = Make(new Vector2(200, 100), 3);
        await NextFrame();
        ExpectEqual(c.Direction, Godot.FlexContainer.DirectionMode.Row, "default direction");
        ExpectEqual(c.Wrap, Godot.FlexContainer.WrapMode.None, "default wrap");
        ExpectEqual(c.Justify, Godot.FlexContainer.JustifyMode.Start, "default justify");
        ExpectEqual(c.AlignItems, Godot.FlexContainer.AlignMode.Stretch, "default align_items");
        ExpectEqual((float)Child(c, 0).FlexShrink, 1f, "default flex_shrink");
        ExpectEqual((float)Child(c, 0).FlexBasis, -1f, "default flex_basis");
        ExpectEqual(Child(c, 0).FlexAlignSelf, Control.FlexAlign.Auto, "default flex_align_self");
        ExpectEqual(Child(c, 1).Position.X, 40f, "row start position");
        ExpectEqual(Child(c, 1).Size.Y, 100f, "stretch fills cross axis");
        ExpectEqual(c.GetLineCount(), 1, "one line");
        c.QueueFree();
    }

    private async Task TestJustify()
    {
        var c = Make(new Vector2(200, 100), 3);
        var cases = new (Godot.FlexContainer.JustifyMode Mode, float First, float Last)[]
        {
            (Godot.FlexContainer.JustifyMode.Center, 40, 120),
            (Godot.FlexContainer.JustifyMode.End, 80, 160),
            (Godot.FlexContainer.JustifyMode.SpaceBetween, 0, 160),
            (Godot.FlexContainer.JustifyMode.SpaceEvenly, 20, 140),
            (Godot.FlexContainer.JustifyMode.SpaceAround, 13, 147),
        };
        foreach (var item in cases)
        {
            c.Justify = item.Mode;
            await NextFrame();
            ExpectEqual(Child(c, 0).Position.X, item.First, $"justify {item.Mode} first");
            ExpectEqual(Child(c, 2).Position.X, item.Last, $"justify {item.Mode} last");
        }
        c.QueueFree();
    }

    private async Task TestGrowShrink()
    {
        var c = Make(new Vector2(200, 100), 3);
        Child(c, 0).SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
        Child(c, 1).SizeFlagsHorizontal = Control.SizeFlags.ExpandFill;
        await NextFrame();
        ExpectEqual(Child(c, 0).Size.X, 80f, "grow first");
        ExpectEqual(Child(c, 2).Position.X, 160f, "grow keeps last at the end");
        c.QueueFree();

        var s = Make(new Vector2(120, 100), 3);
        for (int i = 0; i < 3; i++)
        {
            Child(s, i).CustomMinimumSize = new Vector2(20, 20);
            Child(s, i).FlexBasis = 60;
        }
        await NextFrame();
        s.Size = new Vector2(120, 100); // the desired size (sum of the bases) grew the container: restore
        await NextFrame();
        ExpectEqual(Child(s, 0).Size.X, 40f, "shrink to fit");
        Child(s, 2).FlexShrink = 0;
        await NextFrame();
        ExpectEqual(Child(s, 0).Size.X, 30f, "shrink skips shrink 0 child");
        ExpectEqual(Child(s, 2).Size.X, 60f, "shrink 0 keeps basis");
        Child(s, 0).FlexShrink = -3;
        Child(s, 0).FlexBasis = -9;
        ExpectEqual((float)Child(s, 0).FlexShrink, 0f, "flex_shrink clamped");
        ExpectEqual((float)Child(s, 0).FlexBasis, -1f, "flex_basis clamped");
        s.QueueFree();
    }

    private async Task TestWrap()
    {
        var c = Make(new Vector2(100, 200), 4);
        c.Gap = 10;
        c.LineGap = 5;
        c.Wrap = Godot.FlexContainer.WrapMode.Wrap;
        c.Size = new Vector2(100, 200); // the unwrapped desired size had grown the container
        await NextFrame();
        ExpectEqual(c.GetLineCount(), 2, "two lines");
        ExpectEqual(Child(c, 2).Position, new Vector2(0, 25), "second line position");
        ExpectEqual(c.GetCombinedMinimumSize().Y, 45f, "minimum height of two lines");
        c.Wrap = Godot.FlexContainer.WrapMode.Reverse;
        await NextFrame();
        ExpectEqual(Child(c, 0).Position.Y, 180f, "wrap reverse first line at the end");
        c.QueueFree();
    }

    private async Task TestAlignDirection()
    {
        var c = Make(new Vector2(200, 100), 3);
        c.AlignItems = Godot.FlexContainer.AlignMode.Center;
        Child(c, 2).FlexAlignSelf = Control.FlexAlign.End;
        await NextFrame();
        ExpectEqual(Child(c, 0).Position.Y, 40f, "align center");
        ExpectEqual(Child(c, 2).Position.Y, 80f, "align_self end");
        c.Direction = Godot.FlexContainer.DirectionMode.RowReverse;
        await NextFrame();
        ExpectEqual(Child(c, 0).Position.X, 160f, "row reverse");
        c.Direction = Godot.FlexContainer.DirectionMode.Column;
        c.AlignItems = Godot.FlexContainer.AlignMode.Stretch;
        Child(c, 2).FlexAlignSelf = Control.FlexAlign.Auto;
        await NextFrame();
        ExpectEqual(Child(c, 2).Position.Y, 40f, "column position");
        ExpectEqual(Child(c, 2).Size.X, 200f, "column stretch");
        c.Direction = Godot.FlexContainer.DirectionMode.ColumnReverse;
        await NextFrame();
        ExpectEqual(Child(c, 0).Position.Y, 80f, "column reverse");
        c.QueueFree();
    }

    private void TestGap()
    {
        var c = new Godot.FlexContainer();
        AddChild(c);
        int themeGap = c.Gap;
        Expect(!c.HasThemeConstantOverride("gap"), "gap without override reads the theme");
        c.Gap = 11;
        Expect(c.HasThemeConstantOverride("gap"), "set gap creates the override");
        ExpectEqual(c.GetThemeConstant("gap"), 11, "gap is the theme override");
        c.Gap = -1;
        Expect(!c.HasThemeConstantOverride("gap"), "negative gap removes the override");
        ExpectEqual(c.Gap, themeGap, "gap back to the theme value");
        c.QueueFree();
    }
}
