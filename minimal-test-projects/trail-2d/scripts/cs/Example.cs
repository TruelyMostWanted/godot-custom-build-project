using Godot;

namespace TruelyInteractive.Trail2d;

/// <summary>Minimal example of Trail 2d: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node2D
{
    public override async void _Ready()
    {
        // A moving sprite
        var sprite = new Sprite2D();
        sprite.Texture = new PlaceholderTexture2D();
        AddChild(sprite);

        // Add a Trail2D as a child of the sprite
        var trail = new Trail2D();
        trail.Width = 16.0f;
        sprite.AddChild(trail);

        // Keep the last 0.6 seconds
        trail.LimitMode = Trail2D.LimitModeEnum.Lifetime;
        trail.Lifetime = 0.6f;

        // Width and color over the trail length (offset 0 is the head)
        var widthCurve = new Curve();
        widthCurve.AddPoint(new Vector2(0.0f, 1.0f));
        widthCurve.AddPoint(new Vector2(1.0f, 0.0f));
        trail.WidthCurve = widthCurve;
        var gradient = new Gradient();
        gradient.SetColor(0, new Color(1.0f, 0.8f, 0.2f, 1.0f));
        gradient.SetColor(1, new Color(1.0f, 0.2f, 0.0f, 0.0f));
        trail.Gradient = gradient;

        // Move the sprite, the trail follows
        Tween tween = CreateTween();
        tween.TweenProperty(sprite, "position", new Vector2(400.0f, 100.0f), 0.5);
        await ToSignal(tween, Tween.SignalName.Finished);
        GD.Print("Points: ", trail.GetPointCount(), ", length: ", trail.GetCurrentLength());

        // Keep the last 150 pixels instead
        trail.LimitMode = Trail2D.LimitModeEnum.MaxLength;
        trail.MaxLength = 150.0f;

        // Stop adding points, the trail runs out
        trail.Emitting = false;

        // Clear the trail at once
        trail.Clear();
        GD.Print("Points after clear: ", trail.GetPointCount());
        GetTree().Quit();
    }
}
