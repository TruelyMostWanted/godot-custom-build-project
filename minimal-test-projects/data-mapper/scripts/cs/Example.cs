using Godot;

namespace TruelyInteractive.DataMapper;

/// <summary>Minimal example of Data Mapper: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // DataMapper
        var itemScript = GD.Load<GDScript>("res://data-mapper/scripts/gd/Item.gd");
        var item = (GodotObject)itemScript.New();
        var values = Godot.DataMapper.ToValues(item);
        GD.Print(values);
        var result = Godot.DataMapper.TryFromValues(new Godot.Collections.Dictionary { ["id"] = 1 }, itemScript);
        if (!result.IsOk())
        {
            GD.Print(result.GetErrorMessage(), " at ", result.GetErrorVariable());
        }

        GetTree().Quit();
    }
}
