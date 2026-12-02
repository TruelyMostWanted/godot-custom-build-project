using Godot;

namespace TruelyInteractive.Mask2d;

/// <summary>Minimal example of Mask2D: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // A mask from a texture, built here from an image.
        var image = Image.CreateEmpty(64, 64, false, Image.Format.Rgba8);
        image.FillRect(new Rect2I(0, 0, 32, 64), Colors.White);
        var maskTexture = ImageTexture.CreateFromImage(image);

        // The children of a Mask2D are the masked content.
        var mask = new Mask2D();
        AddChild(mask);
        var content = new ColorRect();
        content.Size = new Vector2(64, 64);
        content.Color = Colors.Orange;
        mask.AddChild(content);
        mask.Mask = maskTexture;
        GD.Print("Mask: ", mask.Mask, ", mode: ", mask.MaskMode);

        // Invert the mask.
        mask.MaskMode = Mask2D.MaskModeEnum.InvertedAlpha;

        // Move the mask inside the node.
        mask.MaskTransform = new Transform2D(0.0f, new Vector2(16, 0));
        GD.Print("Transform: ", mask.MaskTransform);

        // No mask: the children are drawn unmasked.
        mask.Mask = null;
        GetTree().Quit();
    }
}
