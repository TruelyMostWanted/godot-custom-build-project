using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.ContainerSeparation;

/// <summary>Full API test of Container Separation: Separation, HSeparation, VSeparation and Margin* properties. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override Task RunTests()
    {
        TestBoxContainer();
        TestSplitContainer();
        TestFlowContainer();
        TestGridContainer();
        TestMarginContainer();
        TestTreeLessGetter();
        TestRevert();
        TestThemeVariation();
        TestLayoutFollowsValue();
        TestSceneRoundTrip();
        TestOldScene();
        TestPropertyList();
        return Task.CompletedTask;
    }

    private void TestBoxContainer()
    {
        var box = new HBoxContainer();
        AddChild(box);
        int inherited = box.GetThemeConstant("separation");
        ExpectEqual(box.Separation, inherited, "Separation returns the theme value");
        Expect(!box.HasThemeConstantOverride("separation"), "reading does not create an override");
        box.Separation = inherited + 6;
        ExpectEqual(box.Separation, inherited + 6, "Separation can be set");
        ExpectEqual(box.GetThemeConstant("separation"), inherited + 6, "set writes the theme constant override");
        Expect(box.HasThemeConstantOverride("separation"), "set creates the override");
        box.Separation = -3;
        ExpectEqual(box.Separation, -3, "negative separation is allowed");
        box.QueueFree();
    }

    private void TestSplitContainer()
    {
        var split = new HSplitContainer();
        AddChild(split);
        ExpectEqual(split.Separation, split.GetThemeConstant("separation"), "split Separation returns the theme value");
        split.Separation = 30;
        ExpectEqual(split.Separation, 30, "split Separation can be set");
        Expect(split.HasThemeConstantOverride("separation"), "split set creates the override");
        split.QueueFree();
    }

    private void TestFlowContainer()
    {
        var flow = new HFlowContainer();
        AddChild(flow);
        ExpectEqual(flow.HSeparation, flow.GetThemeConstant("h_separation"), "flow HSeparation returns the theme value");
        ExpectEqual(flow.VSeparation, flow.GetThemeConstant("v_separation"), "flow VSeparation returns the theme value");
        flow.HSeparation = 11;
        flow.VSeparation = 12;
        ExpectEqual(flow.HSeparation, 11, "flow HSeparation can be set");
        ExpectEqual(flow.VSeparation, 12, "flow VSeparation can be set");
        flow.QueueFree();
    }

    private void TestGridContainer()
    {
        var grid = new GridContainer();
        AddChild(grid);
        ExpectEqual(grid.HSeparation, grid.GetThemeConstant("h_separation"), "grid HSeparation returns the theme value");
        ExpectEqual(grid.VSeparation, grid.GetThemeConstant("v_separation"), "grid VSeparation returns the theme value");
        grid.HSeparation = 7;
        grid.VSeparation = 9;
        ExpectEqual(grid.GetHSeparation(), 7, "GetHSeparation returns the set value");
        ExpectEqual(grid.GetVSeparation(), 9, "GetVSeparation returns the set value");
        grid.QueueFree();
    }

    private void TestMarginContainer()
    {
        var margin = new MarginContainer();
        AddChild(margin);
        ExpectEqual(margin.MarginLeft, 0, "MarginLeft defaults to the theme value");
        margin.MarginLeft = 1;
        margin.MarginTop = 2;
        margin.MarginRight = 3;
        margin.MarginBottom = 4;
        ExpectEqual(margin.GetMarginSize(Side.Left), 1, "MarginLeft sets the left margin");
        ExpectEqual(margin.GetMarginSize(Side.Top), 2, "MarginTop sets the top margin");
        ExpectEqual(margin.GetMarginSize(Side.Right), 3, "MarginRight sets the right margin");
        ExpectEqual(margin.GetMarginSize(Side.Bottom), 4, "MarginBottom sets the bottom margin");
        margin.QueueFree();
    }

    private void TestTreeLessGetter()
    {
        var box = new VBoxContainer();
        Expect(box.Separation > 0, "getter outside the tree returns the default theme value, not 0");
        box.Separation = 21;
        ExpectEqual(box.Separation, 21, "setter outside the tree works");
        AddChild(box);
        ExpectEqual(box.Separation, 21, "the value stays after entering the tree");
        box.QueueFree();
    }

    private void TestRevert()
    {
        var box = new HBoxContainer();
        AddChild(box);
        int inherited = box.Separation;
        Expect(!box.PropertyCanRevert("separation"), "no revert without an override");
        box.Separation = inherited + 10;
        Expect(box.PropertyCanRevert("separation"), "revert is offered with an override");
        ExpectEqual((int)box.PropertyGetRevert("separation"), inherited, "revert value is the theme value");
        box.Separation = inherited;
        Expect(!box.HasThemeConstantOverride("separation"), "setting the theme value in the tree removes the override");
        box.QueueFree();
    }

    private void TestThemeVariation()
    {
        var theme = new Theme();
        theme.SetTypeVariation("WideBox", "HBoxContainer");
        theme.SetConstant("separation", "WideBox", 30);
        var holder = new Control();
        holder.Theme = theme;
        AddChild(holder);
        var box = new HBoxContainer();
        box.ThemeTypeVariation = "WideBox";
        holder.AddChild(box);
        ExpectEqual(box.Separation, 30, "Separation follows the theme type variation");
        box.Separation = 5;
        ExpectEqual(box.Separation, 5, "the override wins over the variation");
        box.RemoveThemeConstantOverride("separation");
        ExpectEqual(box.Separation, 30, "removing the override shows the variation again");
        holder.QueueFree();
    }

    private void TestLayoutFollowsValue()
    {
        var box = new HBoxContainer();
        AddChild(box);
        var first = new Control();
        var second = new Control();
        first.CustomMinimumSize = new Vector2(10, 10);
        second.CustomMinimumSize = new Vector2(10, 10);
        box.AddChild(first);
        box.AddChild(second);
        box.Separation = 5;
        ExpectEqual(box.GetCombinedMinimumSize().X, 25f, "minimum size at separation 5");
        box.Separation = 20;
        ExpectEqual(box.GetCombinedMinimumSize().X, 40f, "minimum size at separation 20");
        box.QueueFree();
    }

    private void TestSceneRoundTrip()
    {
        var box = new HBoxContainer();
        box.Name = "Box";
        box.Separation = 13;
        var packed = new PackedScene();
        packed.Pack(box);
        var state = packed.GetState();
        var names = new List<string>();
        for (int index = 0; index < state.GetNodePropertyCount(0); index++)
        {
            names.Add(state.GetNodePropertyName(0, index));
        }
        Expect(names.Contains("theme_override_constants/separation"), "the scene stores the override");
        Expect(!names.Contains("separation"), "the scene does not store the property");
        var copy = packed.Instantiate<HBoxContainer>();
        ExpectEqual(copy.Separation, 13, "the instantiated scene has the value");
        copy.Free();
        box.Free();
    }

    private void TestOldScene()
    {
        var old = new HBoxContainer();
        old.Name = "Old";
        old.Set("theme_override_constants/separation", 21);
        var packed = new PackedScene();
        packed.Pack(old);
        var copy = packed.Instantiate<HBoxContainer>();
        ExpectEqual(copy.Separation, 21, "an old scene (override only) reads through the property");
        copy.Free();
        old.Free();
    }

    private void TestPropertyList()
    {
        var box = new HBoxContainer();
        bool found = false;
        foreach (var info in box.GetPropertyList())
        {
            if ((string)info["name"] == "separation")
            {
                found = true;
                long usage = (long)info["usage"];
                Expect((usage & (long)PropertyUsageFlags.Storage) == 0, "separation is not stored");
                Expect((usage & (long)PropertyUsageFlags.Editor) != 0, "separation is shown in the inspector");
            }
        }
        Expect(found, "separation is in the property list");
        box.Free();
    }
}
