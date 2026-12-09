using Godot;

namespace TruelyInteractive.CfgFormat;

/// <summary>Minimal example of CFG: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        var cfg = new Cfg();
        cfg.SetValue("volume", 0.8);
        cfg.SetValue("muted", false);
        GD.Print("volume: ", cfg.GetValue("volume", 1.0));
        GD.Print("language: ", cfg.GetValue("language", "en"));
        GD.Print("save: ", cfg.Save("user://audio.cfg"));
        var loaded = new Cfg();
        GD.Print("load: ", loaded.Load("user://audio.cfg"));
        GD.Print("muted: ", loaded.GetValue("muted"));
        var bad = new Cfg();
        GD.Print("section: ", bad.Parse("volume=0.8\n[audio]\nmuted=false\n", false), " at line ", bad.GetErrorLine());
        DirAccess.RemoveAbsolute("user://audio.cfg");
        GetTree().Quit();
    }
}
