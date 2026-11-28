using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.LoadRequests;

/// <summary>Full API test of Load Requests (LoadRequest): every method, property, signal and enum value. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Dir = "user://load_requests";
    private const string GradientPath = "user://load_requests/gradient.tres";
    private const string TexturePath = "user://load_requests/texture.tres";
    private const string CurvePath = "user://load_requests/curve.tres";
    private const string MissingPath = "user://load_requests/missing.tres";
    private const string TimingPath = "user://load_requests/timing.cfg";
    private const int MaxFrames = 600;

    private LoadRequest _watched;
    private readonly List<double> _ratios = [];
    private readonly List<long> _failedErrors = [];
    private int _startedCount;
    private int _changedCount;
    private int _finishedCount;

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
        ExpectCount((long)LoadRequest.Kind.Custom, 4, "Kind.Custom");
        ExpectCount((long)LoadRequest.Kind.Max, 5, "Kind.Max");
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
}
