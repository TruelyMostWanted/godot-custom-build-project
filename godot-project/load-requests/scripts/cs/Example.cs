using Godot;

namespace TruelyInteractive.LoadRequests;

/// <summary>Minimal example of Load Requests: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override async void _Ready()
    {
        // A bar and a label for the progress.
        var bar = new ProgressBar();
        bar.CustomMinimumSize = new Vector2(400.0f, 24.0f);
        AddChild(bar);
        var label = new Label();
        label.Position = new Vector2(0.0f, 40.0f);
        AddChild(label);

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

        // Update the bar and the label when something changed.
        request.Changed += () =>
        {
            bar.Value = request.GetRatio() * 100.0;
            label.Text = request.GetCurrentStatusText();
        };
        request.Failed += error => GD.Print("Loading failed: ", error);

        // Start, and complete the custom step when the server answered (here: after half a second).
        request.Start();
        GetTree().CreateTimer(0.5).Timeout += () => server.CompleteUnit();

        // Wait for the end and take the results.
        await ToSignal(request, LoadRequest.SignalName.Finished);
        GD.Print("State finished: ", request.IsFinished());
        GD.Print("Ratio: ", request.GetRatio());
        GD.Print("Loaded files: ", request.GetResources().Count);
        var icon = (Texture2D)request.GetResource("res://icon.svg");
        GD.Print("Icon size: ", icon.GetSize());

        // Look at the steps.
        foreach (LoadRequest step in request.GetSteps())
        {
            GD.Print(step.GetName(), ": ", step.GetCompletedCount(), " / ", step.GetTotalCount());
        }

        // Cancel a request that is not needed anymore.
        var unused = new LoadRequest();
        unused.AddCustom("never", 10);
        unused.Start();
        unused.Cancel();
        GD.Print("Canceled: ", unused.GetState() == LoadRequest.State.Canceled);
        GetTree().Quit();
    }
}
