using System.Threading.Tasks;
using Godot;

namespace TruelyInteractive.ThreadedSaving;

/// <summary>Minimal example of Threaded Saving: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        var world = new Gradient();
        SaveRequest request = ResourceSaver.SaveThreadedRequest(world, "user://threaded_saving_example.res", ResourceSaver.SaverFlags.Compress);
        request.Changed += () => GD.Print("Progress changed");
        request.Finished += OnWorldSaved;
        request.Failed += error => GD.PushError(error.ToString());
        await ToSignal(request, SaveRequest.SignalName.Finished);
        DirAccess.RemoveAbsolute("user://threaded_saving_example.res");
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        GetTree().Quit();
    }

    private static void OnWorldSaved()
    {
        GD.Print("World saved");
    }
}
