using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.LoadRequests;

/// <summary>Full API test of Load Requests (LoadRequest, LoadRequestObserver): every method, property, signal and enum value, and the loading cases of the guide. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Dir = "user://load_requests";
    private const string GradientPath = "user://load_requests/gradient.tres";
    private const string TexturePath = "user://load_requests/texture.tres";
    private const string CurvePath = "user://load_requests/curve.tres";
    private const string MissingPath = "user://load_requests/missing.tres";
    private const string TimingPath = "user://load_requests/timing.cfg";
    private const string ScenePath = "user://load_requests/scene.tscn";
    private const int SceneChildren = 40;
    private const string BudgetSetting = "application/run/load_request_frame_budget_msec";
    private const int MaxFrames = 600;
    private const string UnitPath = "res://load-requests/resources/unit.tscn";
    private const string MenuPath = "res://load-requests/resources/menu.tscn";
    private const string ChunkPath = "res://load-requests/resources/chunk.tscn";
    private const string ArenaPath = "res://load-requests/resources/arena.tscn";
    private const string BootManifestPath = "res://load-requests/resources/boot.manifest.tres";
    private const string BattlePreloadsPath = "res://load-requests/resources/battle.preloads.tres";
    private const string BattleTimingPath = "user://load_requests/battle.timing";

    private LoadRequest _watched;
    private readonly List<double> _ratios = [];
    private readonly List<long> _failedErrors = [];
    private int _startedCount;
    private int _changedCount;
    private int _finishedCount;
    private readonly List<int> _setupIndices = [];
    private bool _setupOutsideTree = true;

    protected override async Task RunTests()
    {
        WriteResources();
        // The first test that loads: the files are not cached yet, so the dependency counts as a file.
        await TestResourceStep();
        TestConstants();
        TestDefaults();
        await TestCountWeights();
        await TestCustomWeights();
        await TestProfileWeights();
        await TestCustomUnits();
        await TestStreaming();
        await TestCancel();
        await TestManifestStep();
        await TestPreloadsStep();
        await TestAddRequest();
        await TestMissingFile();
        await TestEmptyGroup();
        await TestSceneStep();
        await TestSceneWithoutParentAndCancel();
        await TestSpawnStep();
        TestObserverConstants();
        TestObserverDefaults();
        await TestObserverBar();
        await TestObserverText();
        await TestObserverVisibility();
        await TestObserverRoute();
        await TestObserverSmoothing();
        // The loading cases of the guide as a whole. The level change is checked in res://scene-transitions/
        // (live request, custom steps, observers of the template); the Web case needs a build without threads.
        await TestCaseBoot();
        await TestCaseStreaming();
        await TestCaseCombined();
    }

    private static void WriteResources()
    {
        DirAccess.MakeDirRecursiveAbsolute(Dir);
        var gradient = new Gradient();
        ResourceSaver.Save(gradient, GradientPath);
        gradient.TakeOverPath(GradientPath);
        var texture = new GradientTexture1D();
        texture.Gradient = gradient;
        ResourceSaver.Save(texture, TexturePath);
        var curve = new Curve();
        ResourceSaver.Save(curve, CurvePath);
        // A scene of a root and SceneChildren children, every child in a group.
        var sceneRoot = new Node();
        sceneRoot.Name = "Root";
        for (int index = 0; index < SceneChildren; index++)
        {
            var child = new Node();
            child.Name = $"Child{index}";
            child.AddToGroup("load_request_built", true);
            sceneRoot.AddChild(child);
            child.Owner = sceneRoot;
        }
        var packed = new PackedScene();
        packed.Pack(sceneRoot);
        ResourceSaver.Save(packed, ScenePath);
        sceneRoot.Free();
        packed.Dispose();
        // These wrappers are objects of this test (not returned by an engine getter): release them,
        // so nothing stays in the resource cache and the dependency counts as a file.
        texture.Dispose();
        gradient.Dispose();
        curve.Dispose();
    }

    private void Watch(LoadRequest request)
    {
        _watched = request;
        _ratios.Clear();
        _failedErrors.Clear();
        _startedCount = 0;
        _changedCount = 0;
        _finishedCount = 0;
        request.Started += OnStarted;
        request.Changed += OnChanged;
        request.Finished += OnFinished;
        request.Failed += OnFailed;
    }

    private void Unwatch()
    {
        _watched = null;
    }

    private void OnStarted()
    {
        _startedCount++;
    }

    private void OnChanged()
    {
        _changedCount++;
        _ratios.Add(_watched.GetRatio());
    }

    private void OnFinished()
    {
        _finishedCount++;
    }

    private void OnFailed(Error error)
    {
        _failedErrors.Add((long)error);
    }

    /// <summary>Waits for the request to leave the running state (with a frame limit).</summary>
    private async Task Wait(LoadRequest request)
    {
        int frames = 0;
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        while (request.GetState() == LoadRequest.State.Running && frames < MaxFrames)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            frames++;
        }
    }

    private async Task Frames(int count)
    {
        for (int frame = 0; frame < count; frame++)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private static bool Approx(double actual, double expected)
    {
        return Mathf.IsEqualApprox((float)actual, (float)expected);
    }

    private bool ExpectCount(long actual, long expected, string message)
    {
        return ExpectEqual(actual, expected, message);
    }

    private bool IsMonotonic(List<double> values)
    {
        double previous = 0.0;
        foreach (double value in values)
        {
            if (value < previous - 0.00001)
            {
                return false;
            }
            previous = value;
        }
        return true;
    }

    private void TestConstants()
    {
        ExpectCount((long)LoadRequest.Kind.Group, 0, "Kind.Group");
        ExpectCount((long)LoadRequest.Kind.Resource, 1, "Kind.Resource");
        ExpectCount((long)LoadRequest.Kind.Manifest, 2, "Kind.Manifest");
        ExpectCount((long)LoadRequest.Kind.Preloads, 3, "Kind.Preloads");
        ExpectCount((long)LoadRequest.Kind.Scene, 5, "Kind.Scene");
        ExpectCount((long)LoadRequest.Kind.Spawn, 6, "Kind.Spawn");
        ExpectCount((long)LoadRequest.Kind.Custom, 4, "Kind.Custom");
        ExpectCount((long)LoadRequest.Kind.Max, 7, "Kind.Max");
        ExpectCount((long)LoadRequest.State.Idle, 0, "State.Idle");
        ExpectCount((long)LoadRequest.State.Running, 1, "State.Running");
        ExpectCount((long)LoadRequest.State.Finished, 2, "State.Finished");
        ExpectCount((long)LoadRequest.State.Failed, 3, "State.Failed");
        ExpectCount((long)LoadRequest.State.Canceled, 4, "State.Canceled");
        ExpectCount((long)LoadRequest.State.Max, 5, "State.Max");
        ExpectCount((long)LoadRequest.WeightModeEnum.Count, 0, "WeightModeEnum.Count");
        ExpectCount((long)LoadRequest.WeightModeEnum.Profile, 1, "WeightModeEnum.Profile");
        ExpectCount((long)LoadRequest.WeightModeEnum.Custom, 2, "WeightModeEnum.Custom");
        ExpectCount((long)LoadRequest.WeightModeEnum.Max, 3, "WeightModeEnum.Max");
    }

    private void TestDefaults()
    {
        var request = new LoadRequest();
        ExpectEqual(request.GetState(), LoadRequest.State.Idle, "a new request is idle");
        ExpectEqual(request.GetKind(), LoadRequest.Kind.Group, "a new request is a group");
        Expect(!request.IsRunning(), "a new request is not running");
        Expect(!request.IsFinished(), "a new request is not finished");
        ExpectEqual(request.GetError(), Error.Ok, "a new request has no error");
        ExpectEqual(request.WeightMode, LoadRequest.WeightModeEnum.Count, "WeightMode defaults to Count");
        Expect(Approx(request.Weight, 1.0), "Weight defaults to 1.0");
        Expect(request.KeepFinishedSteps, "KeepFinishedSteps defaults to true");
        Expect(!request.Indeterminate, "Indeterminate defaults to false");
        Expect(!request.WeighFilesBySize, "WeighFilesBySize defaults to false");
        ExpectEqual(request.StatusText, "", "StatusText defaults to empty");
        ExpectEqual(request.TimingProfile, "", "TimingProfile defaults to empty");
        ExpectCount(request.GetCompletedCount(), 0, "CompletedCount defaults to 0");
        ExpectCount(request.GetTotalCount(), 0, "TotalCount defaults to 0");
        ExpectCount(request.GetSteps().Count, 0, "a new group has no steps");
        Expect(request.GetCurrentStep() == null, "GetCurrentStep is null without steps");
        Expect(request.GetStep("nothing") == null, "GetStep is null for an unknown name");
        Expect(request.GetResource("res://nothing.tres") == null, "GetResource is null for an unknown path");
        ExpectCount(request.GetResources().Count, 0, "GetResources is empty");
        Expect(Approx(request.GetRatio(), 0.0), "an idle group without units has ratio 0.0");
        request.StatusText = "Own text";
        ExpectEqual(request.GetCurrentStatusText(), "Own text", "GetCurrentStatusText falls back to StatusText");
        request.Indeterminate = true;
        Expect(request.Indeterminate, "Indeterminate can be set");
        request.WeighFilesBySize = true;
        Expect(request.WeighFilesBySize, "WeighFilesBySize can be set");
        request.Weight = 0.5f;
        Expect(Approx(request.Weight, 0.5), "Weight can be set");
        request.TimingProfile = TimingPath;
        ExpectEqual(request.TimingProfile, TimingPath, "TimingProfile can be set");
        request.WeightMode = LoadRequest.WeightModeEnum.Custom;
        ExpectEqual(request.WeightMode, LoadRequest.WeightModeEnum.Custom, "WeightMode can be set");
    }

    private async Task TestCountWeights()
    {
        var group = new LoadRequest();
        LoadRequest files = group.AddCustom("files", 80);
        LoadRequest extra = group.AddCustom("extra", 20);
        ExpectCount(group.GetSteps().Count, 2, "the group has two steps");
        ExpectCount(group.GetTotalCount(), 100, "TotalCount is the sum over the steps");
        Watch(group);
        group.Start();
        files.CompleteUnit(80);
        await Frames(2);
        ExpectCount(group.GetCompletedCount(), 80, "CompletedCount is the sum over the steps");
        Expect(Approx(group.GetRatio(), 0.8), "COUNT: 80 of 100 units give 0.8");
        Expect(Approx(files.GetRatio(), 1.0), "the finished step has ratio 1.0");
        extra.CompleteUnit(20);
        await Wait(group);
        ExpectEqual(group.GetState(), LoadRequest.State.Finished, "the group finished");
        Expect(Approx(group.GetRatio(), 1.0), "the finished group has ratio 1.0");
        Unwatch();
    }

    private async Task TestCustomWeights()
    {
        var group = new LoadRequest();
        group.WeightMode = LoadRequest.WeightModeEnum.Custom;
        LoadRequest light = group.AddCustom("light", 10);
        LoadRequest heavy = group.AddCustom("heavy", 10);
        light.Weight = 1.0f;
        heavy.Weight = 3.0f;
        Expect(Approx(heavy.Weight, 3.0), "Weight of a step is stored");
        group.Start();
        light.CompleteUnit(10);
        await Frames(2);
        Expect(Approx(group.GetRatio(), 0.25), "CUSTOM: weights 1 and 3 give 0.25 after the first step");
        heavy.CompleteUnit(10);
        await Wait(group);
        Expect(group.IsFinished(), "the CUSTOM group finished");
    }

    private async Task TestProfileWeights()
    {
        var profile = new ConfigFile();
        profile.SetValue("durations", "short", 100);
        profile.SetValue("durations", "long", 300);
        profile.Save(TimingPath);
        var group = new LoadRequest();
        group.WeightMode = LoadRequest.WeightModeEnum.Profile;
        group.TimingProfile = TimingPath;
        LoadRequest shortStep = group.AddCustom("short", 5);
        LoadRequest longStep = group.AddCustom("long", 5);
        group.Start();
        shortStep.CompleteUnit(5);
        await Frames(2);
        Expect(Approx(group.GetRatio(), 0.25), "PROFILE: durations 100 and 300 give 0.25 after the short step");
        longStep.CompleteUnit(5);
        await Wait(group);
        Expect(group.IsFinished(), "the PROFILE group finished");
        var saved = new ConfigFile();
        ExpectEqual(saved.Load(TimingPath), Error.Ok, "the timing profile can be loaded again");
        Expect(saved.HasSection("durations"), "the finished group saved the durations");
        Expect(saved.HasSectionKey("durations", "short"), "the duration of the short step is saved under its name");
        Expect(saved.HasSectionKey("durations", "long"), "the duration of the long step is saved under its name");
    }

    private async Task TestCustomUnits()
    {
        var group = new LoadRequest();
        LoadRequest first = group.AddCustom("first", 0);
        LoadRequest second = group.AddCustom("second");
        first.StatusText = "First";
        second.StatusText = "Second";
        ExpectEqual(first.GetKind(), LoadRequest.Kind.Custom, "AddCustom makes a custom step");
        ExpectEqual(first.GetName().ToString(), "first", "GetName returns the name of the step");
        ExpectCount(second.GetTotalCount(), 1, "the total of AddCustom defaults to 1");
        Expect(group.GetStep("second") == second, "GetStep finds a step by its name");
        Expect(group.GetSteps().Count == 2, "GetSteps lists both steps");
        Expect(group.GetSteps()[0] == first, "GetSteps keeps the order of adding");
        Watch(group);
        group.Start();
        await Frames(2);
        Expect(group.IsRunning(), "the group is running after Start");
        ExpectCount(_startedCount, 1, "Started was emitted once");
        Expect(!first.IsFinished(), "a custom step with a total of 0 does not finish");
        Expect(group.GetCurrentStep() == first, "GetCurrentStep is the first unfinished step");
        ExpectEqual(group.GetCurrentStatusText(), "First", "GetCurrentStatusText of the current step");
        first.SetTotalCount(4);
        first.SetCompletedCount(3);
        await Frames(2);
        Expect(Approx(first.GetRatio(), 0.75), "CompletedCount and TotalCount give the ratio 0.75");
        ExpectCount(group.GetCompletedCount(), 3, "the group sums CompletedCount");
        ExpectCount(group.GetTotalCount(), 5, "the group sums TotalCount");
        Expect(_changedCount > 0, "Changed was emitted");
        first.CompleteUnit();
        await Frames(2);
        Expect(first.IsFinished(), "the step finished when CompletedCount reached TotalCount");
        Expect(group.GetCurrentStep() == second, "GetCurrentStep moves to the next step");
        ExpectEqual(group.GetCurrentStatusText(), "Second", "GetCurrentStatusText moves to the next step");
        group.Indeterminate = true;
        Expect(group.Indeterminate, "Indeterminate of a running group");
        second.CompleteUnit();
        await Wait(group);
        Expect(group.IsFinished(), "the group finished");
        ExpectCount(_finishedCount, 1, "Finished was emitted once");
        ExpectCount(_failedErrors.Count, 0, "Failed was not emitted");
        Expect(group.GetCurrentStep() == null, "GetCurrentStep is null when everything is finished");
        Unwatch();
    }

    private async Task TestStreaming()
    {
        var group = new LoadRequest();
        group.KeepFinishedSteps = false;
        Expect(!group.KeepFinishedSteps, "KeepFinishedSteps can be set to false");
        LoadRequest burst = group.AddCustom("burst");
        Watch(group);
        group.Start();
        burst.CompleteUnit();
        await Wait(group);
        Expect(group.IsFinished(), "the streaming group finished");
        ExpectCount(group.GetSteps().Count, 0, "the finished step left the group");
        ExpectCount(_startedCount, 1, "Started was emitted for the first burst");
        ExpectCount(_finishedCount, 1, "Finished was emitted for the first burst");
        LoadRequest next = group.AddCustom("next");
        group.Start();
        next.CompleteUnit();
        await Wait(group);
        Expect(group.IsFinished(), "the streaming group finished again");
        ExpectCount(group.GetSteps().Count, 0, "the second step left the group too");
        ExpectCount(_startedCount, 2, "Started is emitted again for the second burst");
        ExpectCount(_finishedCount, 2, "Finished is emitted again for the second burst");
        ExpectCount(group.GetTotalCount(), 2, "the units of removed steps stay with the group");
        ExpectCount(group.GetCompletedCount(), 2, "the completed units of removed steps stay with the group");
        Expect(Approx(group.GetRatio(), 1.0), "the streaming group has ratio 1.0 when finished");
        Unwatch();
        var pair = new LoadRequest();
        pair.KeepFinishedSteps = false;
        LoadRequest one = pair.AddCustom("one");
        pair.AddCustom("two");
        pair.Start();
        one.CompleteUnit();
        await Frames(2);
        ExpectCount(pair.GetSteps().Count, 1, "the finished step left the running group");
        ExpectCount(pair.GetCompletedCount(), 1, "CompletedCount does not drop when a step leaves");
        ExpectCount(pair.GetTotalCount(), 2, "TotalCount does not drop when a step leaves");
        Expect(Approx(pair.GetRatio(), 0.5), "the ratio does not drop when a step leaves");
        Expect(pair.IsRunning(), "the group runs until the last step is done");
    }

    private async Task TestCancel()
    {
        var group = new LoadRequest();
        LoadRequest unit = group.AddCustom("unit", 5);
        Watch(group);
        group.Start();
        group.Cancel();
        ExpectEqual(group.GetState(), LoadRequest.State.Canceled, "Cancel sets State.Canceled");
        unit.CompleteUnit(5);
        await Frames(5);
        ExpectEqual(group.GetState(), LoadRequest.State.Canceled, "the canceled group stays canceled");
        ExpectCount(_finishedCount, 0, "Finished does not follow Cancel");
        ExpectCount(_failedErrors.Count, 0, "Failed does not follow Cancel");
        Expect(!group.IsRunning(), "a canceled group is not running");
        Unwatch();
    }

    private async Task TestResourceStep()
    {
        var request = new LoadRequest();
        request.WeighFilesBySize = true;
        LoadRequest textureStep = request.AddResource(TexturePath);
        LoadRequest curveStep = request.AddResource(CurvePath, "Curve", "curve");
        ExpectEqual(textureStep.GetKind(), LoadRequest.Kind.Resource, "AddResource makes a resource step");
        ExpectEqual(textureStep.GetName().ToString(), TexturePath, "the step is named after the path");
        ExpectEqual(curveStep.GetName().ToString(), "curve", "the step uses the given name");
        Watch(request);
        request.Start();
        await Wait(request);
        ExpectEqual(request.GetState(), LoadRequest.State.Finished, "the request finished");
        ExpectCount(textureStep.GetTotalCount(), 2, "the dependency counts as a file: TotalCount 2");
        ExpectCount(textureStep.GetCompletedCount(), 2, "the file and its dependency completed");
        ExpectCount(curveStep.GetTotalCount(), 1, "a file without dependencies: TotalCount 1");
        ExpectCount(request.GetTotalCount(), 3, "the group sums the files");
        ExpectCount(request.GetCompletedCount(), 3, "the group sums the completed files");
        Expect(_ratios.Count > 0, "Changed was emitted while loading");
        Expect(IsMonotonic(_ratios), "GetRatio is monotonic at every Changed");
        double last = _ratios.Count > 0 ? _ratios[_ratios.Count - 1] : 0.0;
        Expect(Approx(last, 1.0), "the last recorded ratio is 1.0");
        Expect(Approx(request.GetRatio(), 1.0), "the finished request has ratio 1.0");
        ExpectCount(_startedCount, 1, "Started was emitted once");
        ExpectCount(_finishedCount, 1, "Finished was emitted once");
        ExpectCount(_failedErrors.Count, 0, "Failed was not emitted");
        Expect(request.GetResource(TexturePath) is GradientTexture1D, "GetResource returns the loaded resource");
        Expect(request.GetResource(CurvePath) is Curve, "GetResource returns the second resource");
        Expect(request.GetResource(GradientPath) == null, "dependencies are not returned");
        Godot.Collections.Dictionary resources = request.GetResources();
        ExpectCount(resources.Count, 2, "GetResources has both resources");
        Expect(resources.ContainsKey(TexturePath), "GetResources is keyed by path");
        Expect(resources[CurvePath].As<Resource>() is Curve, "GetResources maps a path to its resource");
        Expect(request.GetStep("curve") == curveStep, "GetStep finds the resource step");
        Unwatch();
    }

    private async Task TestManifestStep()
    {
        var manifest = new FilesManifest();
        manifest.FilePaths = [GradientPath, CurvePath];
        var group = new LoadRequest();
        LoadRequest step = group.AddManifest(manifest, "files");
        ExpectEqual(step.GetKind(), LoadRequest.Kind.Manifest, "AddManifest makes a manifest step");
        Watch(group);
        group.Start();
        await Wait(group);
        Expect(group.IsFinished(), "the manifest group finished");
        ExpectCount(step.GetTotalCount(), 2, "every file of the manifest is one unit");
        ExpectCount(step.GetCompletedCount(), 2, "both files completed");
        Expect(Approx(group.GetRatio(), 1.0), "ratio 1.0 after the manifest loaded");
        Expect(group.GetResource(CurvePath) is Curve, "GetResource returns a file of the manifest");
        ExpectCount(group.GetResources().Count, 2, "GetResources has both files");
        Expect(IsMonotonic(_ratios), "GetRatio is monotonic during the manifest step");
        Unwatch();
    }

    private async Task TestPreloadsStep()
    {
        var preloads = new Preloads();
        preloads.Paths = [CurvePath];
        preloads.Keys = new Godot.Collections.Dictionary<string, string> { { "curve_key", CurvePath } };
        var group = new LoadRequest();
        LoadRequest step = group.AddPreloads(preloads, "preloads");
        ExpectEqual(step.GetKind(), LoadRequest.Kind.Preloads, "AddPreloads makes a preloads step");
        Watch(group);
        group.Start();
        await Wait(group);
        Expect(group.IsFinished(), "the preloads group finished");
        ExpectCount(step.GetTotalCount(), 1, "each file of the paths is one unit");
        Expect(Godot.ResourceDatabase.HasResource(CurvePath), "the ResourceDatabase has the preloaded path");
        Expect(Godot.ResourceDatabase.HasResource("curve_key"), "the ResourceDatabase has the key");
        Godot.ResourceDatabase.Clear();
        Unwatch();
    }

    private async Task TestAddRequest()
    {
        var inner = new LoadRequest();
        LoadRequest unit = inner.AddCustom("unit", 2);
        var group = new LoadRequest();
        LoadRequest added = group.AddRequest(inner, "inner_request");
        Expect(added == inner, "AddRequest returns the added request");
        ExpectEqual(inner.GetName().ToString(), "inner_request", "AddRequest renames the step");
        Expect(group.GetStep("inner_request") == inner, "the added request is a step of the group");
        Watch(group);
        group.Start();
        unit.CompleteUnit(2);
        await Wait(group);
        Expect(group.IsFinished(), "the group with an added request finished");
        Expect(inner.IsFinished(), "the added request finished");
        Expect(Approx(group.GetRatio(), 1.0), "ratio 1.0 after the added request finished");
        Unwatch();
    }

    private async Task TestMissingFile()
    {
        var group = new LoadRequest();
        LoadRequest missing = group.AddResource(MissingPath);
        LoadRequest good = group.AddResource(CurvePath, "", "good");
        Watch(group);
        group.Start();
        await Wait(group);
        ExpectEqual(group.GetState(), LoadRequest.State.Failed, "a missing file fails the request");
        ExpectCount(_failedErrors.Count, 1, "Failed was emitted once");
        Expect(_failedErrors.Count > 0 && _failedErrors[0] != (long)Error.Ok, "Failed carries an error");
        Expect(group.GetError() != Error.Ok, "GetError returns the first error");
        ExpectCount(_finishedCount, 0, "Finished is not emitted after a failure");
        Expect(missing.GetError() != Error.Ok, "the failed step has the error");
        Expect(good.GetError() == Error.Ok, "the other step has no error");
        await Frames(5);
        Expect(group.GetResource(CurvePath) is Curve, "the other step keeps loading");
        Expect(group.GetResource(MissingPath) == null, "GetResource is null for the failed file");
        Expect(!group.GetResources().ContainsKey(MissingPath), "GetResources leaves out failed files");
        Unwatch();
    }

    private async Task TestEmptyGroup()
    {
        var group = new LoadRequest();
        Watch(group);
        group.Start();
        Expect(group.IsRunning(), "the state is running when Start returns");
        await Wait(group);
        Expect(group.IsFinished(), "a group without steps finishes after Start");
        ExpectCount(_finishedCount, 1, "Finished is emitted when there is nothing to load");
        Expect(Approx(group.GetRatio(), 1.0), "a finished group without units has ratio 1.0");
        Unwatch();
    }

    private void SetupUnit(Node node, int index)
    {
        _setupOutsideTree = _setupOutsideTree && !node.IsInsideTree();
        node.Name = $"Unit{index}";
        _setupIndices.Add(index);
    }

    private async Task TestSceneStep()
    {
        ExpectCount((long)ProjectSettings.GetSetting(BudgetSetting), 8, "the frame budget defaults to 8 ms");
        ProjectSettings.SetSetting(BudgetSetting, 0);
        var parent = new Node();
        AddChild(parent);
        var request = new LoadRequest();
        LoadRequest arena = request.AddScene(ScenePath, parent, "arena");
        ExpectEqual(arena.GetKind(), LoadRequest.Kind.Scene, "AddScene makes a scene step");
        ExpectEqual(arena.GetName(), (StringName)"arena", "the scene step uses the given name");
        Expect(arena.GetNode() == null, "GetNode is null before the scene is built");
        Watch(request);
        request.Start();
        int slices = 0;
        int previous = 0;
        int frames = 0;
        while (request.IsRunning() && frames < MaxFrames)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            int count = arena.GetCompletedCount();
            if (count > previous)
            {
                slices++;
            }
            previous = count;
            frames++;
        }
        Expect(request.IsFinished(), "the scene step finished");
        ExpectCount(_finishedCount, 1, "Finished was emitted once");
        Expect(slices >= SceneChildren + 1, "budget 0: one node per frame");
        ExpectCount(arena.GetTotalCount(), 1 + SceneChildren + 1, "GetTotalCount: the file and the nodes");
        ExpectCount(arena.GetCompletedCount(), 1 + SceneChildren + 1, "GetCompletedCount: the file and the nodes");
        Expect(IsMonotonic(_ratios), "GetRatio is monotonic while the scene is built");
        Expect(Approx(request.GetRatio(), 1.0), "the finished scene step has ratio 1.0");
        Node built = arena.GetNode();
        Expect(built != null, "GetNode returns the built root");
        if (built != null)
        {
            Expect(built.GetParent() == parent, "the root was added to the parent");
            ExpectCount(built.GetChildCount(), SceneChildren, "every child was built");
            ExpectEqual(built.SceneFilePath, ScenePath, "the root has the scene file path");
            Expect(built.GetNode("Child0").Owner == built, "the children are owned by the root");
        }
        ExpectCount(GetTree().GetNodesInGroup("load_request_built").Count, SceneChildren, "the groups of the scene are set");
        Expect(request.GetResource(ScenePath) is PackedScene, "GetResource returns the PackedScene");
        ProjectSettings.SetSetting(BudgetSetting, 8);
        parent.Free();
        Unwatch();
    }

    private async Task TestSceneWithoutParentAndCancel()
    {
        var orphan = new LoadRequest();
        LoadRequest step = orphan.AddScene(ScenePath);
        orphan.Start();
        await Wait(orphan);
        Expect(orphan.IsFinished(), "a scene step without a parent finished");
        Node root = step.GetNode();
        Expect(root != null && root.GetParent() == null, "without a parent the root stays outside the tree");
        root?.Free();
        Expect(step.GetNode() == null, "GetNode is null after the root was freed");

        ProjectSettings.SetSetting(BudgetSetting, 0);
        var parent = new Node();
        AddChild(parent);
        var canceled = new LoadRequest();
        LoadRequest canceledStep = canceled.AddScene(ScenePath, parent);
        canceled.Start();
        int frames = 0;
        while (canceledStep.GetCompletedCount() < 3 && frames < MaxFrames)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            frames++;
        }
        canceled.Cancel();
        await Frames(3);
        ExpectEqual(canceled.GetState(), LoadRequest.State.Canceled, "Cancel while building");
        ExpectCount(parent.GetChildCount(), 0, "a canceled scene is not added");
        Expect(canceledStep.GetNode() == null, "a canceled scene step has no node");
        ProjectSettings.SetSetting(BudgetSetting, 8);
        parent.Free();
    }

    private async Task TestSpawnStep()
    {
        ProjectSettings.SetSetting(BudgetSetting, 0);
        var unit = new PackedScene();
        var unitRoot = new Node();
        unit.Pack(unitRoot);
        unitRoot.Free();
        var parent = new Node();
        AddChild(parent);
        _setupIndices.Clear();
        _setupOutsideTree = true;
        var request = new LoadRequest();
        LoadRequest spawn = request.AddSpawn(unit, 20, parent, Callable.From<Node, int>(SetupUnit), "units");
        ExpectEqual(spawn.GetKind(), LoadRequest.Kind.Spawn, "AddSpawn makes a spawn step");
        ExpectCount(spawn.GetTotalCount(), 20, "GetTotalCount of a spawn step is the count");
        Watch(request);
        request.Start();
        int frames = 0;
        bool inStep = true;
        while (spawn.IsRunning() && frames < MaxFrames)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            inStep = inStep && parent.GetChildCount() == spawn.GetCompletedCount();
            frames++;
        }
        Expect(request.IsFinished(), "the spawn step finished");
        Expect(inStep, "each instance is added as it is built");
        Expect(frames >= 20, "budget 0: one instance per frame");
        ExpectCount(spawn.GetCompletedCount(), 20, "GetCompletedCount counts the instances");
        ExpectCount(_setupIndices.Count, 20, "setup was called for every instance");
        Expect(_setupIndices.Count == 20 && _setupIndices[19] == 19, "setup gets the index");
        Expect(_setupOutsideTree, "setup runs before AddChild");
        Expect(parent.GetNodeOrNull("Unit19") != null, "setup can name the instance");
        Expect(spawn.GetNode() == null, "GetNode is null for a spawn step");
        Expect(IsMonotonic(_ratios), "GetRatio is monotonic while spawning");
        Unwatch();

        var canceled = new LoadRequest();
        canceled.AddSpawn(unit, 1000, parent);
        canceled.Start();
        await Frames(3);
        canceled.Cancel();
        await Frames(1);
        int after = parent.GetChildCount();
        await Frames(3);
        ExpectCount(parent.GetChildCount(), after, "Cancel stops the spawning");
        Expect(after < 1020, "the canceled spawn stopped early");

        var empty = new LoadRequest();
        empty.AddSpawn(unit, 0, parent);
        empty.Start();
        await Wait(empty);
        Expect(empty.IsFinished(), "a spawn of 0 instances finishes at once");
        ProjectSettings.SetSetting(BudgetSetting, 8);
        parent.Free();
    }

    // LoadRequestObserver

    private void TestObserverConstants()
    {
        ExpectEqual((long)LoadRequestObserver.SourceEnum.Property, 0L, "SourceEnum.Property is 0");
        ExpectEqual((long)LoadRequestObserver.SourceEnum.RunningTransition, 1L, "SourceEnum.RunningTransition is 1");
        ExpectEqual((long)LoadRequestObserver.SourceEnum.Max, 2L, "SourceEnum.Max is 2");
        ExpectEqual((long)LoadRequestObserver.DisplayEnum.Auto, 0L, "DisplayEnum.Auto is 0");
        ExpectEqual((long)LoadRequestObserver.DisplayEnum.Ratio, 1L, "DisplayEnum.Ratio is 1");
        ExpectEqual((long)LoadRequestObserver.DisplayEnum.Text, 2L, "DisplayEnum.Text is 2");
        ExpectEqual((long)LoadRequestObserver.DisplayEnum.VisibleWhileRunning, 3L, "DisplayEnum.VisibleWhileRunning is 3");
        ExpectEqual((long)LoadRequestObserver.DisplayEnum.Max, 4L, "DisplayEnum.Max is 4");
    }

    private void TestObserverDefaults()
    {
        var observer = new LoadRequestObserver();
        ExpectEqual(observer.Source, LoadRequestObserver.SourceEnum.Property, "Source defaults to Property");
        Expect(observer.Progress == null, "Progress defaults to null");
        ExpectEqual(observer.Step.ToString(), "", "Step defaults to empty");
        Expect(observer.Target.IsEmpty, "Target defaults to empty (the parent)");
        ExpectEqual(observer.Display, LoadRequestObserver.DisplayEnum.Auto, "Display defaults to Auto");
        ExpectEqual(observer.TextFormat, "{completed} / {total}", "TextFormat defaults to {completed} / {total}");
        Expect(Approx(observer.Smoothing, 0.0), "Smoothing defaults to 0");
        Expect(Approx(observer.PreviewRatio, 0.6), "PreviewRatio defaults to 0.6");
        ExpectEqual(observer.PreviewStatusText, "Loading", "PreviewStatusText defaults to Loading");
        observer.PreviewRatio = 2.0f;
        Expect(Approx(observer.PreviewRatio, 1.0), "PreviewRatio is clamped to 1");
        observer.Smoothing = -1.0;
        Expect(Approx(observer.Smoothing, 0.0), "Smoothing is not negative");
        observer.Free();
    }

    private async Task TestObserverBar()
    {
        var bar = new ProgressBar();
        AddChild(bar);
        bar.Value = 30.0;
        var observer = new LoadRequestObserver();
        bar.AddChild(observer);
        var request = new LoadRequest();
        LoadRequest server = request.AddCustom("server");
        LoadRequest files = request.AddCustom("files", 3);
        server.Indeterminate = true;
        var updates = new List<LoadRequest>();
        observer.Updated += shown => updates.Add(shown);
        observer.Progress = request;
        Expect(observer.Progress == request, "Progress is set");
        Expect(Approx(bar.Value, 0.0), "an idle request shows an empty bar");
        request.Start();
        Expect(bar.Indeterminate, "the bar is indeterminate while the current step is");
        server.CompleteUnit();
        files.CompleteUnit();
        Expect(Approx(bar.Value, 0.0), "nothing changes before the events arrive");
        await Frames(2);
        Expect(Approx(bar.Value, 50.0), "the bar shows the ratio after the event");
        Expect(!bar.Indeterminate, "the bar is determinate once the server answered");
        Expect(updates.Count >= 2, "Updated is emitted on started and changed");
        Expect(updates.Count > 0 && updates[^1] == request, "Updated passes the shown request");
        files.CompleteUnit(2);
        await Wait(request);
        Expect(Approx(bar.Value, 100.0), "a finished request fills the bar");
        var other = new LoadRequest();
        other.AddCustom("only", 2);
        observer.Progress = other;
        Expect(Approx(bar.Value, 0.0), "another request is shown at once");
        await Frames(2);
        int count = updates.Count;
        request.StatusText = "Done";
        await Frames(2);
        ExpectEqual(updates.Count, count, "the previous request is not observed any more");
        bar.Free();
    }

    private async Task TestObserverText()
    {
        var label = new Label();
        AddChild(label);
        var observer = new LoadRequestObserver();
        AddChild(observer);
        observer.Target = observer.GetPathTo(label);
        Expect(observer.Target == observer.GetPathTo(label), "Target is set");
        var request = new LoadRequest();
        observer.Progress = request;
        ExpectEqual(label.Text, "", "no 0 / 0 while the total is not known");
        LoadRequest files = request.AddCustom("files", 4);
        files.StatusText = "Streaming assets";
        request.Start();
        files.CompleteUnit();
        await Frames(2);
        ExpectEqual(label.Text, "1 / 4", "TextFormat shows the counts");
        observer.TextFormat = "{status}: {percent} %";
        ExpectEqual(label.Text, "Streaming assets: 25 %", "status and percent");
        observer.Step = "world";
        Expect(observer.Progress == request, "Step does not change Progress");
        ExpectEqual(label.Text, "", "a step that does not exist yet shows as idle");
        LoadRequest world = request.AddCustom("world", 2);
        world.StatusText = "Building the world";
        world.CompleteUnit();
        await Frames(2);
        ExpectEqual(label.Text, "Building the world: 50 %", "a step added later is found on the next change");
        files.CompleteUnit(3);
        world.CompleteUnit();
        await Wait(request);
        ExpectEqual(label.Text, "Building the world: 100 %", "100 % only when finished");
        var queue = new LoadRequest();
        queue.Indeterminate = true;
        queue.StatusText = "Place in queue: 642";
        observer.Step = "";
        observer.TextFormat = "{status}";
        observer.Progress = queue;
        ExpectEqual(label.Text, "Place in queue: 642", "a status-only format shows without a total");
        observer.Display = LoadRequestObserver.DisplayEnum.Text;
        ExpectEqual(observer.Display, LoadRequestObserver.DisplayEnum.Text, "Display is set");
        observer.Free();
        label.Free();
    }

    private async Task TestObserverVisibility()
    {
        var spinner = new Control();
        AddChild(spinner);
        var observer = new LoadRequestObserver();
        spinner.AddChild(observer);
        var streaming = new LoadRequest();
        streaming.KeepFinishedSteps = false;
        observer.Progress = streaming;
        Expect(!spinner.Visible, "an idle request hides the spinner");
        LoadRequest chunk = streaming.AddCustom("chunk");
        streaming.Start();
        Expect(spinner.Visible, "started shows the spinner at once");
        chunk.CompleteUnit();
        await Wait(streaming);
        Expect(!spinner.Visible, "finished hides the spinner");
        LoadRequest next = streaming.AddCustom("chunk");
        streaming.Start();
        Expect(spinner.Visible, "the spinner shows again on the next start");
        next.CompleteUnit();
        await Wait(streaming);
        Expect(!spinner.Visible, "and hides again");
        spinner.Free();
    }

    private async Task TestObserverRoute()
    {
        var route = new Line2D();
        route.Points = [new Vector2(0, 0), new Vector2(10, 0), new Vector2(10, 10)];
        AddChild(route);
        var path = new Path2D();
        path.Curve = new Curve2D();
        path.Curve.AddPoint(new Vector2(0, 0));
        path.Curve.AddPoint(new Vector2(100, 0));
        AddChild(path);
        var ship = new PathFollow2D();
        Expect(ship.Loop, "the ship loops by default");
        path.AddChild(ship);
        var request = new LoadRequest();
        LoadRequest files = request.AddCustom("files", 4);
        var lineObserver = new LoadRequestObserver();
        lineObserver.Progress = request;
        route.AddChild(lineObserver);
        var shipObserver = new LoadRequestObserver();
        shipObserver.Progress = request;
        ship.AddChild(shipObserver);
        ExpectEqual(route.GetPointCount(), 1, "nothing loaded: the route is only its start point");
        request.Start();
        files.CompleteUnit(3);
        await Frames(2);
        ExpectEqual(route.GetPointCount(), 3, "three quarters of the route");
        Expect(route.GetPointCount() == 3 && route.GetPointPosition(2).IsEqualApprox(new Vector2(10, 5)), "the last point is interpolated");
        Expect(Approx(ship.ProgressRatio, 0.75), "the ship follows the ratio");
        lineObserver.Display = LoadRequestObserver.DisplayEnum.VisibleWhileRunning;
        Expect(route.GetPointCount() == 3 && route.GetPointPosition(2) == new Vector2(10, 10), "another display gives the line its points back");
        lineObserver.Display = LoadRequestObserver.DisplayEnum.Auto;
        Expect(route.GetPointCount() == 3 && route.GetPointPosition(2).IsEqualApprox(new Vector2(10, 5)), "the ratio cuts the line again");
        route.RemoveChild(lineObserver);
        Expect(route.GetPointCount() == 3 && route.GetPointPosition(2) == new Vector2(10, 10), "the line gets its points back when the observer leaves");
        lineObserver.Free();
        files.CompleteUnit();
        await Wait(request);
        Expect(Approx(ship.ProgressRatio, 1.0), "the ship arrives when the request is finished");
        Expect(Approx(ship.Progress, 100.0), "a looping ship stays at the end");
        route.Free();
        path.Free();
    }

    private async Task TestObserverSmoothing()
    {
        var bar = new ProgressBar();
        AddChild(bar);
        var observer = new LoadRequestObserver();
        observer.Smoothing = 0.5;
        bar.AddChild(observer);
        var request = new LoadRequest();
        LoadRequest files = request.AddCustom("files", 2);
        observer.Progress = request;
        request.Start();
        files.CompleteUnit();
        await Frames(2);
        Expect(bar.Value < 50.0, "smoothing: the bar glides instead of jumping");
        Expect(observer.IsProcessingInternal(), "smoothing processes while the bar moves");
        await ToSignal(GetTree().CreateTimer(0.7), SceneTreeTimer.SignalName.Timeout);
        Expect(Approx(bar.Value, 50.0), "smoothing reaches the ratio");
        Expect(!observer.IsProcessingInternal(), "no processing once the ratio is reached");
        request.Cancel();
        bar.Free();
    }

    // Loading cases

    /// <summary>Boot: a manifest and the main menu in one request; the menu is built outside the tree for ChangeSceneToNode().</summary>
    private async Task TestCaseBoot()
    {
        var bar = new ProgressBar();
        AddChild(bar);
        var observer = new LoadRequestObserver();
        bar.AddChild(observer);
        var boot = new LoadRequest();
        LoadRequest assets = boot.AddManifest(GD.Load<FilesManifest>(BootManifestPath), "assets");
        LoadRequest menuStep = boot.AddScene(MenuPath, null, "menu");
        observer.Progress = boot;
        Watch(boot);
        boot.Start();
        await Wait(boot);
        Expect(boot.IsFinished(), "boot: the request finished");
        ExpectCount(assets.GetCompletedCount(), 2, "boot: both files of the manifest are loaded");
        Node menu = menuStep.GetNode();
        Expect(menu != null && !menu.IsInsideTree(), "boot: the menu is built outside the tree");
        Expect(menu != null && menu.GetNodeOrNull("Title") != null, "boot: the menu is built with its children");
        Expect(boot.GetStep("menu") == menuStep, "boot: GetStep() finds the menu step by name");
        Expect(IsMonotonic(_ratios), "boot: the ratio never goes back");
        Expect(Approx(bar.Value, 100.0), "boot: the observer filled the bar");
        Unwatch();
        menu?.Free();
        bar.Free();
    }

    /// <summary>Background streaming: chunk scenes are built into their parent and leave the request; a corner indicator follows the bursts.</summary>
    private async Task TestCaseStreaming()
    {
        var corner = new Control();
        AddChild(corner);
        var observer = new LoadRequestObserver();
        corner.AddChild(observer);
        var chunks = new Node2D();
        AddChild(chunks);
        var streaming = new LoadRequest();
        streaming.KeepFinishedSteps = false;
        observer.Progress = streaming;
        streaming.AddScene(ChunkPath, chunks, "chunk_0_0");
        streaming.AddScene(ChunkPath, chunks, "chunk_1_0");
        streaming.Start();
        Expect(corner.Visible, "streaming: the indicator is visible while chunks load");
        await Wait(streaming);
        Expect(streaming.IsFinished(), "streaming: the first burst finished");
        ExpectEqual(chunks.GetChildCount(), 2, "streaming: both chunks are in their parent");
        ExpectEqual(streaming.GetSteps().Count, 0, "streaming: finished chunks left the request");
        Expect(!corner.Visible, "streaming: the indicator hides when the burst finished");
        streaming.AddScene(ChunkPath, chunks, "chunk_0_1");
        streaming.Start();
        Expect(corner.Visible, "streaming: the indicator shows again for the next chunk");
        await Wait(streaming);
        ExpectEqual(chunks.GetChildCount(), 3, "streaming: the next chunk is in its parent");
        Expect(!corner.Visible, "streaming: the indicator hides again");
        corner.Free();
        chunks.Free();
    }

    /// <summary>Combined: preloads, a scene, 5000 spawns and a custom step completed by the scene step, weighted by a timing profile.</summary>
    private async Task TestCaseCombined()
    {
        DirAccess.RemoveAbsolute(BattleTimingPath);
        var world = new Node2D();
        AddChild(world);
        var units = new Node2D();
        world.AddChild(units);
        var unit = GD.Load<PackedScene>(UnitPath);
        for (int run = 0; run < 2; run++)
        {
            var battle = new LoadRequest();
            battle.TimingProfile = BattleTimingPath;
            battle.WeightMode = LoadRequest.WeightModeEnum.Profile;
            battle.AddPreloads(GD.Load<Preloads>(BattlePreloadsPath), "assets");
            LoadRequest arena = battle.AddScene(ArenaPath, world, "arena");
            LoadRequest soldiers = battle.AddSpawn(unit, 5000, units, new Callable(), "soldiers");
            LoadRequest navigation = battle.AddCustom("navigation");
            arena.Finished += () => navigation.CompleteUnit();
            Watch(battle);
            battle.Start();
            int frames = 0;
            while (battle.IsRunning() && frames < MaxFrames)
            {
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                frames++;
            }
            string label = $"combined run {run + 1}: ";
            Expect(battle.IsFinished(), label + "the request finished");
            Expect(frames > 1, label + "the request ran over several frames");
            Expect(arena.GetNode() != null && arena.GetNode().GetParent() == world, label + "the arena is in its parent");
            ExpectCount(soldiers.GetCompletedCount(), 5000, label + "every soldier is spawned");
            ExpectEqual(units.GetChildCount(), 5000 * (run + 1), label + "the soldiers are in their parent");
            Expect(navigation.IsFinished(), label + "the custom step finished after the arena");
            Expect(FileAccess.FileExists(BattleTimingPath), label + "the timing profile is saved");
            Expect(IsMonotonic(_ratios), label + "the ratio never goes back");
            Expect(Approx(battle.GetRatio(), 1.0), label + "the ratio is 1.0 when finished");
            Unwatch();
        }
        world.Free();
        DirAccess.RemoveAbsolute(BattleTimingPath);
    }
}
