using Godot;

namespace TruelyInteractive.IniFormat;

/// <summary>Minimal example of INI: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
/// <remarks>IniItem is the GDScript class of ini/scripts/gd/item.gd (a renamed copy of Item of text-serialization, so the class names stay unique in minimal-test-projects/).</remarks>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Using the API
        var settings = GD.Load<Ini>("res://ini/resources/settings.ini");
        GD.Print(settings.GetValue("video", "width", 1280));
        GD.Print(settings.GetSections());

        var mine = new Ini();
        mine.FromConfigFile(settings.ToConfigFile());
        mine.SetValue("audio", "music", 0.5);
        mine.Save("user://settings.ini");

        // Settings a launcher can edit
        ApplySettings();

        // Save your own resource as INI
        var itemScript = GD.Load<GDScript>("res://ini/scripts/gd/item.gd");
        var sword = (Resource)itemScript.New();
        sword.Set("name", "Sword");
        ResourceSaver.Save(sword, "user://sword.ini");
        var loaded = GD.Load<Resource>("user://sword.ini");
        string text = Ini.Serialize(sword);
        var copy = Ini.Deserialize(text, "IniItem");
        GD.Print(loaded.Get("name"), " ", copy.Get("name"));
        GD.Print(text);

        // Tables of an INI file
        ReadTables();
        GetTree().Quit();
    }

    private void ApplySettings()
    {
        var settings = new Ini();
        if (settings.Load("user://settings.ini") != Error.Ok)
            settings.Parse(FileAccess.GetFileAsString("res://ini/resources/settings.ini"));

        GetWindow().Size = new Vector2I((int)settings.GetValue("video", "width", 1280), (int)settings.GetValue("video", "height", 720));
        bool vsync = (bool)settings.GetValue("video", "vsync", true);
        DisplayServer.WindowSetVsyncMode(vsync ? DisplayServer.VSyncMode.Enabled : DisplayServer.VSyncMode.Disabled);

        settings.ValueStyle = Ini.ValueSyntax.Plain;
        settings.Save("user://settings.ini");
        GD.Print(FileAccess.GetFileAsString("user://settings.ini"));
    }

    private static void ReadTables()
    {
        using (var file = FileAccess.Open("user://audio.ini", FileAccess.ModeFlags.Write))
        {
            file.StoreString("[Audiobus.Master]\nvolume_db=0.0\n\n[Audiobus.Music]\nvolume_db=-6.0\n\n[Window]\nwidth=1280\n");
        }
        GD.Print(DataTable.GetFileTableNames("user://audio.ini"));
        var buses = new DataTable();
        buses.TableName = "Audiobus";
        buses.Load("user://audio.ini");
        GD.Print(buses.GetValue("Music", "volume_db"));
    }
}
