using System;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.Trail2d;

/// <summary>
/// Full API test of Trail 2d (Trail2D: properties, methods, enum, Line2D look, limits). Same tests as scripts/gd/Test.gd.
/// Movement is driven by the frame delta, so the checks use wide ranges instead of exact values.
/// </summary>
public partial class Test : FeatureTest
{
    private const float Speed = 400.0f;

    protected override async Task RunTests()
    {
        TestClassAndDefaults();
        TestPropertyRoundtrip();
        TestSavedProperties();
        await TestLifetime();
        await TestMaxLength();
        await TestEmitting();
        await TestLocalCoords();
        await TestClearAndLineLook();
    }

    private (Node2D Mover, Trail2D Trail) MakeTrail()
    {
        var mover = new Node2D();
        var trail = new Trail2D();
        mover.AddChild(trail);
        AddChild(mover);
        return (mover, trail);
    }

    private async Task Move(Node2D mover, double seconds)
    {
        double elapsed = 0.0;
        while (elapsed < seconds)
        {
            double delta = GetProcessDeltaTime();
            mover.Position += new Vector2((float)(Speed * delta), 0.0f);
            elapsed += delta;
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private void TestClassAndDefaults()
    {
        var trail = new Trail2D();
        Expect(ClassDB.ClassExists("Trail2D"), "Trail2D is registered");
        Expect(ClassDB.IsParentClass("Trail2D", "Line2D"), "Trail2D inherits Line2D");
        Expect(trail.Emitting, "emitting is true by default");
        ExpectEqual(trail.LimitMode, Trail2D.LimitModeEnum.Lifetime, "limit_mode is LIFETIME by default");
        ExpectEqual((float)trail.Lifetime, 0.5f, "lifetime is 0.5 by default");
        ExpectEqual((float)trail.MaxLength, 200.0f, "max_length is 200 by default");
        ExpectEqual((float)trail.MinSectionLength, 4.0f, "min_section_length is 4 by default");
        Expect(!trail.LocalCoords, "local_coords is false by default");
        ExpectEqual(trail.GetPointCount(), 0, "a new trail has no points");
        ExpectEqual((float)trail.GetCurrentLength(), 0.0f, "a new trail has length 0");
        ExpectEqual((int)Trail2D.LimitModeEnum.Lifetime, 0, "LIMIT_MODE_LIFETIME is 0");
        ExpectEqual((int)Trail2D.LimitModeEnum.MaxLength, 1, "LIMIT_MODE_MAX_LENGTH is 1");
        trail.Free();
    }

    private void TestPropertyRoundtrip()
    {
        var trail = new Trail2D();
        trail.Emitting = false;
        trail.LimitMode = Trail2D.LimitModeEnum.MaxLength;
        trail.Lifetime = 1.5f;
        trail.MaxLength = 80.0f;
        trail.MinSectionLength = 10.0f;
        trail.LocalCoords = true;
        Expect(!trail.Emitting, "emitting set");
        ExpectEqual(trail.LimitMode, Trail2D.LimitModeEnum.MaxLength, "limit_mode set");
        ExpectEqual((float)trail.Lifetime, 1.5f, "lifetime set");
        ExpectEqual((float)trail.MaxLength, 80.0f, "max_length set");
        ExpectEqual((float)trail.MinSectionLength, 10.0f, "min_section_length set");
        Expect(trail.LocalCoords, "local_coords set");
        trail.Lifetime = -1.0f;
        ExpectEqual((float)trail.Lifetime, 0.0f, "a negative lifetime is clamped to 0");
        trail.MaxLength = -1.0f;
        ExpectEqual((float)trail.MaxLength, 0.0f, "a negative max_length is clamped to 0");
        trail.Free();
    }

    private void TestSavedProperties()
    {
        var trail = new Trail2D();
        bool pointsStored = false;
        foreach (var property in trail.GetPropertyList())
        {
            string name = (string)property["name"];
            if (name == "points" || name == "closed")
            {
                pointsStored |= (property["usage"].AsInt64() & (long)PropertyUsageFlags.Storage) != 0;
            }
        }
        Expect(!pointsStored, "points and closed are not saved, the trail rebuilds them");
        trail.Free();
    }

    private async Task TestLifetime()
    {
        var (mover, trail) = MakeTrail();
        trail.Lifetime = 0.3f;
        trail.MinSectionLength = 2.0f;
        await Move(mover, 1.0);
        Expect(trail.GetPointCount() >= 2, "a moving node leaves a trail");
        Expect(trail.GetPointPosition(0).IsEqualApprox(Vector2.Zero), "point 0 is the head at the node");
        Expect(trail.GetPointPosition(trail.GetPointCount() - 1).X < 0.0f, "the tail lies behind the node");
        double expected = Speed * trail.Lifetime;
        double length = trail.GetCurrentLength();
        Expect(length > expected * 0.5 && length < expected * 1.5, $"the length is about speed x lifetime ({length})");
        await ToSignal(GetTree().CreateTimer(0.6), SceneTreeTimer.SignalName.Timeout);
        ExpectEqual(trail.GetPointCount(), 0, "a node at rest loses its trail after the lifetime");
        mover.Free();
    }

    private async Task TestMaxLength()
    {
        var (mover, trail) = MakeTrail();
        trail.LimitMode = Trail2D.LimitModeEnum.MaxLength;
        trail.MaxLength = 60.0f;
        trail.MinSectionLength = 2.0f;
        await Move(mover, 0.8);
        Expect(Math.Abs(trail.GetCurrentLength() - 60.0) < 0.5, $"the length is clamped to max_length ({trail.GetCurrentLength()})");
        await ToSignal(GetTree().CreateTimer(0.4), SceneTreeTimer.SignalName.Timeout);
        Expect(Math.Abs(trail.GetCurrentLength() - 60.0) < 0.5, "a trail limited by length does not shrink with time");
        mover.Free();
    }

    private async Task TestEmitting()
    {
        var (mover, trail) = MakeTrail();
        trail.Lifetime = 0.3f;
        await Move(mover, 0.5);
        trail.Emitting = false;
        await Move(mover, 0.1);
        Expect(!trail.GetPointPosition(0).IsEqualApprox(Vector2.Zero), "the head stays behind when emitting is off");
        await ToSignal(GetTree().CreateTimer(0.6), SceneTreeTimer.SignalName.Timeout);
        ExpectEqual(trail.GetPointCount(), 0, "the trail runs out when emitting is off");
        trail.Emitting = true;
        ExpectEqual(trail.GetPointCount(), 0, "emitting on starts a fresh trail");
        mover.Free();
    }

    private async Task TestLocalCoords()
    {
        var holder = new Node2D();
        var mover = new Node2D();
        var globalTrail = new Trail2D();
        var localTrail = new Trail2D();
        localTrail.LocalCoords = true;
        globalTrail.Lifetime = 5.0f;
        localTrail.Lifetime = 5.0f;
        mover.AddChild(globalTrail);
        mover.AddChild(localTrail);
        holder.AddChild(mover);
        AddChild(holder);
        await Move(holder, 0.5);
        Expect(globalTrail.GetCurrentLength() > Speed * 0.2, "global points record the movement of the parent's parent");
        ExpectEqual((float)localTrail.GetCurrentLength(), 0.0f, "local points ignore it");
        holder.Free();
    }

    private async Task TestClearAndLineLook()
    {
        var (mover, trail) = MakeTrail();
        trail.Width = 12.0f;
        trail.DefaultColor = Colors.Red;
        var curve = new Curve();
        curve.AddPoint(new Vector2(0, 1));
        curve.AddPoint(new Vector2(1, 0));
        trail.WidthCurve = curve;
        var gradient = new Gradient();
        trail.Gradient = gradient;
        ExpectEqual(trail.Width, 12.0f, "width comes from Line2D");
        ExpectEqual(trail.DefaultColor, Colors.Red, "default_color comes from Line2D");
        Expect(trail.WidthCurve == curve, "width_curve comes from Line2D");
        Expect(trail.Gradient == gradient, "gradient comes from Line2D");
        await Move(mover, 0.3);
        Expect(trail.GetPointCount() >= 2, "the trail has points before clear");
        trail.Clear();
        ExpectEqual(trail.GetPointCount(), 0, "clear() removes the points");
        ExpectEqual((float)trail.GetCurrentLength(), 0.0f, "clear() resets the length");
        mover.Free();
    }
}
