using Godot;

namespace TruelyInteractive.LoadRequests;

/// <summary>Minimal example of Load Requests: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string UnitPath = "res://load-requests/resources/unit.tscn";
    private const string MenuPath = "res://load-requests/resources/menu.tscn";
    private const string LevelPath = "res://load-requests/resources/level.tscn";
    private const string ChunkPath = "res://load-requests/resources/chunk.tscn";
    private const string ArenaPath = "res://load-requests/resources/arena.tscn";
    private const string BootManifestPath = "res://load-requests/resources/boot.manifest.tres";
    private const string BattlePreloadsPath = "res://load-requests/resources/battle.preloads.tres";
    private const string TimingProfile = "user://load-requests/battle.timing";

    private LoadRequest _streaming;
    private Node2D _chunks;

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

        // Only for this example: a scene change frees the current scene, which would end the example.
        GetTree().CurrentScene = null;

        // Boot: load the assets and the main menu, then show the menu.
        var boot = new LoadRequest();
        LoadRequest assets = boot.AddManifest(GD.Load<FilesManifest>(BootManifestPath), "assets");
        assets.StatusText = "Loading assets";
        LoadRequest menuStep = boot.AddScene(MenuPath, null, "menu");
        menuStep.StatusText = "Building the menu";
        barObserver.Progress = boot;
        labelObserver.Progress = boot;
        boot.Start();
        await ToSignal(boot, LoadRequest.SignalName.Finished);
        Node menu = boot.GetStep("menu").GetNode();
        GD.Print("Menu built outside the tree: ", !menu.IsInsideTree());
        GetTree().ChangeSceneToNode(menu);
        await ToSignal(GetTree(), SceneTree.SignalName.SceneChanged);

        // Level change: a loading screen loads the level behind it.
        PackedScene loadingScreen = TransitionScreen.CreateTemplate(TransitionScreen.Template.Loading);
        GetTree().ChangeSceneWithTransition(LevelPath, loadingScreen);
        // Only for this example: wait until the screen is gone, as only one transition runs at a time.
        await ToSignal(GetTree(), SceneTree.SignalName.SceneChanged);
        var firstScreen = (TransitionScreen)GetTree().Root.FindChildren("*", "TransitionScreen", false, false)[0];
        await ToSignal(firstScreen, TransitionScreen.SignalName.Finished);

        // Level change with a step of your own: the scene changes when the server answered.
        var screen = loadingScreen.Instantiate<TransitionScreen>();
        screen.NextScene = LevelPath;
        LoadRequest serverStep = screen.GetLoadProgress().AddCustom("server");
        serverStep.StatusText = "Connecting";
        GetTree().Root.AddChild(screen);
        await ToSignal(serverStep, LoadRequest.SignalName.Started);
        await ToSignal(GetTree().CreateTimer(0.3), SceneTreeTimer.SignalName.Timeout);
        serverStep.CompleteUnit();
        await ToSignal(screen, TransitionScreen.SignalName.Finished);
        GD.Print("Level: ", GetTree().CurrentScene.Name);

        // Background streaming: a corner indicator is visible while chunks load.
        var corner = new Control();
        corner.Position = new Vector2(1000.0f, 8.0f);
        AddChild(corner);
        var spinner = new ProgressBar();
        spinner.Indeterminate = true;
        spinner.CustomMinimumSize = new Vector2(120.0f, 12.0f);
        corner.AddChild(spinner);
        var cornerObserver = new LoadRequestObserver();
        corner.AddChild(cornerObserver);
        _streaming = new LoadRequest();
        _streaming.KeepFinishedSteps = false;
        cornerObserver.Progress = _streaming;
        _chunks = new Node2D();
        AddChild(_chunks);
        OnChunkNeeded(new Vector2I(0, 0));
        OnChunkNeeded(new Vector2I(1, 0));
        await ToSignal(_streaming, LoadRequest.SignalName.Finished);
        GD.Print("Chunks: ", _chunks.GetChildCount());
        GD.Print("Steps left in the request: ", _streaming.GetSteps().Count);
        GD.Print("Indicator visible: ", corner.Visible);

        // Combined: assets, a scene, 5000 spawns and a step of your own, weighted by the last run.
        var battleWorld = new Node2D();
        AddChild(battleWorld);
        var unitsNode = new Node2D();
        battleWorld.AddChild(unitsNode);
        var battle = new LoadRequest();
        battle.TimingProfile = TimingProfile;
        battle.WeightMode = LoadRequest.WeightModeEnum.Profile;
        battle.AddPreloads(GD.Load<Preloads>(BattlePreloadsPath), "assets");
        LoadRequest arena = battle.AddScene(ArenaPath, battleWorld, "arena");
        LoadRequest soldiers = battle.AddSpawn(unit, 5000, unitsNode, Callable.From<Node2D, int>(PlaceUnit), "soldiers");
        soldiers.StatusText = "Deploying units";
        LoadRequest navigation = battle.AddCustom("navigation");
        navigation.StatusText = "Generating navigation";
        arena.Finished += () => navigation.CompleteUnit();
        barObserver.Progress = battle;
        labelObserver.Progress = battle;
        battle.Start();
        await ToSignal(battle, LoadRequest.SignalName.Finished);
        GD.Print("Soldiers: ", soldiers.GetCompletedCount(), " / ", soldiers.GetTotalCount());
        GD.Print("Timing profile saved: ", FileAccess.FileExists(TimingProfile));

        // Web: the same code. Without threads the request loads one file per frame.
        GD.Print("Threads: ", OS.HasFeature("threads"));
        GetTree().Quit();
    }

    private void OnChunkNeeded(Vector2I coord)
    {
        _streaming.AddScene(ChunkPath, _chunks, $"chunk_{coord.X}_{coord.Y}");
        _streaming.Start();
    }

    private static void PlaceUnit(Node2D node, int index)
    {
        node.Position = new Vector2(index % 25, Mathf.Floor(index / 25.0f)) * 16.0f;
    }
}
