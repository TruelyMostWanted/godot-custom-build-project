using Godot;

namespace TruelyInteractive.LoadRequests;

/// <summary>Minimal example of Load Requests: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string UnitPath = "res://load-requests/resources/unit.tscn";

    public override async void _Ready()
    {
        // A bar and a label for the progress.
        var bar = new ProgressBar();
        bar.CustomMinimumSize = new Vector2(400.0f, 24.0f);
        AddChild(bar);
        var label = new Label();
        label.Position = new Vector2(0.0f, 40.0f);
        AddChild(label);

        // Observers show a request on the bar and the label; they update them on every change.
        var barObserver = new LoadRequestObserver();
        barObserver.Smoothing = 0.3;
        bar.AddChild(barObserver);
        var labelObserver = new LoadRequestObserver();
        labelObserver.TextFormat = "{status} ({percent} %)";
        label.AddChild(labelObserver);

        // One request for everything that loads: a manifest, a resource and a custom step.
        var request = new LoadRequest();
        var manifest = new FilesManifest();
        manifest.FolderPaths = ["res://load-requests/scenes"];
        manifest.Extensions = ["tscn"];
        LoadRequest scenes = request.AddManifest(manifest, "scenes");
        scenes.StatusText = "Loading scenes";
        request.AddResource("res://icon.svg", "Texture2D", "icon");
        LoadRequest server = request.AddCustom("server");
        server.StatusText = "Asking the server";

        // Give the server the largest part of the bar.
        request.WeightMode = LoadRequest.WeightModeEnum.Custom;
        server.Weight = 2.0f;

        // Show the request on the bar and the label.
        barObserver.Progress = request;
        labelObserver.Progress = request;
        request.Failed += error => GD.Print("Loading failed: ", error);

        // Start, and complete the custom step when the server answered (here: after half a second).
        request.Start();
        GetTree().CreateTimer(0.5).Timeout += () => server.CompleteUnit();

        // Wait for the end and take the results.
        await ToSignal(request, LoadRequest.SignalName.Finished);
        GD.Print("State finished: ", request.IsFinished());
        GD.Print("Ratio: ", request.GetRatio());
        GD.Print("Label: ", label.Text);
        GD.Print("Loaded files: ", request.GetResources().Count);
        var icon = (Texture2D)request.GetResource("res://icon.svg");
        GD.Print("Icon size: ", icon.GetSize());

        // Look at the steps.
        foreach (LoadRequest step in request.GetSteps())
        {
            GD.Print(step.GetName(), ": ", step.GetCompletedCount(), " / ", step.GetTotalCount());
        }

        // Build a scene and spawn many instances of it in slices: the frames keep coming while the nodes are created.
        var world = new Node2D();
        AddChild(world);
        var building = new LoadRequest();
        LoadRequest unitStep = building.AddScene(UnitPath, world, "unit");
        var unit = GD.Load<PackedScene>(UnitPath);
        LoadRequest units = building.AddSpawn(unit, 500, world, Callable.From<Node2D, int>(PlaceUnit), "units");
        units.StatusText = "Deploying units";
        building.Start();
        await ToSignal(building, LoadRequest.SignalName.Finished);
        GD.Print("Built: ", unitStep.GetNode().Name);
        GD.Print("Spawned: ", units.GetCompletedCount(), " / ", units.GetTotalCount());
        GD.Print("Children of the world: ", world.GetChildCount());

        // Cancel a request that is not needed anymore.
        var unused = new LoadRequest();
        unused.AddCustom("never", 10);
        unused.Start();
        unused.Cancel();
        GD.Print("Canceled: ", unused.GetState() == LoadRequest.State.Canceled);
        GetTree().Quit();
    }

    private static void PlaceUnit(Node2D node, int index)
    {
        node.Position = new Vector2(index % 25, Mathf.Floor(index / 25.0f)) * 16.0f;
    }
}
