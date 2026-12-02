using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.Mask2d;

/// <summary>Full API test of Mask2D: Mask, MaskMode, MaskTransform, null mask and the rendered result. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override async Task RunTests()
    {
        TestDefaults();
        TestProperties();
        TestHiddenMaterial();
        TestSceneRoundTrip();
        if (DisplayServer.GetName() == "headless")
        {
            GD.Print("  SKIP  rendered checks need a renderer");
            return;
        }
        await TestRenderedModes();
        await TestRenderedTransformAndNull();
    }

    private void TestDefaults()
    {
        var mask = new Mask2D();
        Expect(mask is CanvasGroup, "Mask2D is a CanvasGroup");
        Expect(mask.Mask == null, "mask is null by default");
        ExpectEqual(mask.MaskMode, Mask2D.MaskModeEnum.Alpha, "MaskMode is alpha by default");
        ExpectEqual(mask.MaskTransform, Transform2D.Identity, "MaskTransform is the identity by default");
        ExpectEqual(mask.FitMargin, 10.0f, "FitMargin is inherited");
        mask.Free();
    }

    private void TestProperties()
    {
        var mask = new Mask2D();
        var texture = MakeMaskTexture(false);
        mask.Mask = texture;
        Expect(mask.Mask == texture, "mask can be set");
        foreach (var mode in new[] { Mask2D.MaskModeEnum.InvertedAlpha, Mask2D.MaskModeEnum.Luminance, Mask2D.MaskModeEnum.InvertedLuminance })
        {
            mask.MaskMode = mode;
            ExpectEqual(mask.MaskMode, mode, $"MaskMode {mode} can be set");
        }
        var xform = new Transform2D(0.5f, new Vector2(8, 4));
        mask.MaskTransform = xform;
        ExpectEqual(mask.MaskTransform, xform, "MaskTransform can be set");
        mask.Mask = null;
        Expect(mask.Mask == null, "mask can be cleared");
        mask.Free();
    }

    private void TestHiddenMaterial()
    {
        var mask = new Mask2D();
        bool shown = false;
        foreach (var info in mask.GetPropertyList())
        {
            if ((string)info["name"] == "material" && (((long)info["usage"]) & (long)PropertyUsageFlags.Editor) != 0)
            {
                shown = true;
            }
        }
        Expect(!shown, "the material is hidden from the inspector");
        mask.Free();
    }

    private void TestSceneRoundTrip()
    {
        var mask = new Mask2D();
        mask.Name = "Mask";
        mask.MaskMode = Mask2D.MaskModeEnum.Luminance;
        mask.MaskTransform = new Transform2D(0.0f, new Vector2(3, 5));
        var packed = new PackedScene();
        packed.Pack(mask);
        var copy = packed.Instantiate<Mask2D>();
        ExpectEqual(copy.MaskMode, Mask2D.MaskModeEnum.Luminance, "the scene keeps MaskMode");
        ExpectEqual(copy.MaskTransform.Origin, new Vector2(3, 5), "the scene keeps MaskTransform");
        copy.Free();
        mask.Free();
    }

    private async Task TestRenderedModes()
    {
        var (viewport, mask) = MakeViewport(Mask2D.MaskModeEnum.Alpha, false);
        foreach (var (mode, left, right) in new[] { (Mask2D.MaskModeEnum.Alpha, 1.0f, 0.0f), (Mask2D.MaskModeEnum.InvertedAlpha, 0.0f, 1.0f) })
        {
            mask.MaskMode = mode;
            var img = await Render(viewport);
            ExpectEqual(img.GetPixel(4, 8).A, left, $"alpha mode {mode}: left half");
            ExpectEqual(img.GetPixel(12, 8).A, right, $"alpha mode {mode}: right half");
        }
        viewport.QueueFree();

        (viewport, mask) = MakeViewport(Mask2D.MaskModeEnum.Luminance, true);
        foreach (var (mode, left, right) in new[] { (Mask2D.MaskModeEnum.Luminance, 1.0f, 0.0f), (Mask2D.MaskModeEnum.InvertedLuminance, 0.0f, 1.0f) })
        {
            mask.MaskMode = mode;
            var img = await Render(viewport);
            ExpectEqual(img.GetPixel(4, 8).A, left, $"luminance mode {mode}: white half");
            ExpectEqual(img.GetPixel(12, 8).A, right, $"luminance mode {mode}: black half");
        }
        viewport.QueueFree();
    }

    private async Task TestRenderedTransformAndNull()
    {
        var (viewport, mask) = MakeViewport(Mask2D.MaskModeEnum.Alpha, false);
        mask.MaskTransform = new Transform2D(0.0f, new Vector2(8, 0));
        var img = await Render(viewport);
        ExpectEqual(img.GetPixel(4, 8).A, 0.0f, "a moved mask hides the left half");
        ExpectEqual(img.GetPixel(12, 8).A, 1.0f, "a moved mask shows the right half");
        mask.MaskTransform = new Transform2D(0.0f, new Vector2(100, 0));
        img = await Render(viewport);
        ExpectEqual(img.GetPixel(4, 8).A, 0.0f, "outside the texture hides (alpha)");
        mask.MaskMode = Mask2D.MaskModeEnum.InvertedAlpha;
        img = await Render(viewport);
        ExpectEqual(img.GetPixel(4, 8).A, 1.0f, "outside the texture shows (inverted alpha)");
        mask.Mask = null;
        img = await Render(viewport);
        ExpectEqual(img.GetPixel(12, 8).A, 1.0f, "a null mask draws unmasked");
        viewport.QueueFree();
    }

    // 16x16: the left half is white and opaque, the right half is transparent (alpha) or black and opaque (luminance).
    private static ImageTexture MakeMaskTexture(bool luminance)
    {
        var image = Image.CreateEmpty(16, 16, false, Image.Format.Rgba8);
        image.Fill(luminance ? new Color(0, 0, 0, 1) : new Color(0, 0, 0, 0));
        image.FillRect(new Rect2I(0, 0, 8, 16), Colors.White);
        return ImageTexture.CreateFromImage(image);
    }

    private (SubViewport, Mask2D) MakeViewport(Mask2D.MaskModeEnum mode, bool luminance)
    {
        var viewport = new SubViewport();
        viewport.Size = new Vector2I(16, 16);
        viewport.TransparentBg = true;
        viewport.RenderTargetUpdateMode = SubViewport.UpdateMode.Always;
        AddChild(viewport);
        var mask = new Mask2D();
        mask.Mask = MakeMaskTexture(luminance);
        mask.MaskMode = mode;
        viewport.AddChild(mask);
        var content = new ColorRect();
        content.Size = new Vector2(16, 16);
        content.Color = Colors.Red;
        mask.AddChild(content);
        return (viewport, mask);
    }

    private async Task<Image> Render(SubViewport viewport)
    {
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        await ToSignal(RenderingServer.Singleton, RenderingServer.SignalName.FramePostDraw);
        return viewport.GetTexture().GetImage();
    }
}
