using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.CallableServerGuide;

/// <summary>
/// Full API test of Callable Server (CallableServer, NamedCall, NamedCalls, CallableButton and the project setting).
/// Same tests as scripts/gd/Test.gd. The error check prints the expected WARNING and ERROR by design.
/// </summary>
public partial class Test : FeatureTest
{
    private readonly List<string> _executed = new();
    private GodotObject _lastSource;

    protected override Task RunTests()
    {
        TestRegisterAndPriority();
        TestNamesAndCallables();
        TestUnregister();
        TestFreedObjects();
        TestNamedCallModes();
        TestAppendSource();
        TestNamedCalls();
        TestCallableButton();
        TestProjectSetting();
        TestExpectedErrors();
        CallableServer.UnregisterAll(this);
        return Task.CompletedTask;
    }

    private void Record(string tag) => _executed.Add(tag);

    private void TakeSource(GodotObject source) => _lastSource = source;

    private int Add(int a, int b) => a + b;

    private void TestRegisterAndPriority()
    {
        CallableServer.RegisterCallable("test/order", Callable.From(() => "p5"), 5);
        CallableServer.RegisterCallable("test/order", Callable.From(() => "p0a"));
        CallableServer.RegisterCallable("test/order", Callable.From(() => "p0b"), 0);
        CallableServer.RegisterCallable("test/order", Callable.From(() => "p-1"), -1);
        var all = CallableServer.CallAllNamed("test/order", new Godot.Collections.Array());
        ExpectEqual(all.Count, 4, "call_all_named runs all four callables");
        ExpectEqual((string)all[0], "p-1", "lower priority runs first");
        ExpectEqual((string)all[1], "p0a", "ties keep registration order (first)");
        ExpectEqual((string)all[2], "p0b", "ties keep registration order (second)");
        ExpectEqual((string)all[3], "p5", "higher priority runs last");
        ExpectEqual((string)CallableServer.CallNamed("test/order", new Godot.Collections.Array()), "p-1", "call_named runs only the first callable");
        Expect(CallableServer.RegisterCallable("test/ok", Callable.From(() => "x")) > 0, "register returns an id above 0");
    }

    private void TestNamesAndCallables()
    {
        var names = CallableServer.GetNames();
        var sorted = names.OrderBy(name => name, StringComparer.Ordinal).ToArray();
        ExpectEqual(string.Join(",", names), string.Join(",", sorted), "get_names is sorted");
        Expect(CallableServer.Has("test/order"), "has is true for a registered name");
        Expect(!CallableServer.Has("test/none"), "has is false for an unknown name");
        var callables = CallableServer.GetCallables("test/order");
        ExpectEqual(callables.Count, 4, "get_callables returns four callables");
        ExpectEqual((string)callables[0].Call(), "p-1", "get_callables is in call order");
    }

    private void TestUnregister()
    {
        var lambdaId = CallableServer.RegisterCallable("test/lambda", Callable.From(() => "lambda"));
        Expect(CallableServer.UnregisterCallable("test/lambda", lambdaId), "unregister by id removes a lambda");
        Expect(!CallableServer.UnregisterCallable("test/lambda", lambdaId), "unregister returns false for a removed id");
        var other = Callable.From(() => "other");
        CallableServer.RegisterCallable("test/by_callable", other);
        Expect(CallableServer.UnregisterCallable("test/by_callable", other), "unregister by callable removes it");
        ExpectEqual(CallableServer.GetCallables("test/by_callable").Count, 0, "no callable left after unregister by callable");
        var helper = new Node();
        CallableServer.RegisterCallable("test/all", new Callable(helper, "get_class"));
        CallableServer.RegisterCallable("test/all", new Callable(helper, "get_instance_id"));
        CallableServer.RegisterCallable("test/all_other", Callable.From(() => "kept"));
        ExpectEqual(CallableServer.UnregisterAll(helper), 2, "unregister_all removes the entries of one object");
        ExpectEqual(CallableServer.GetCallables("test/all_other").Count, 1, "unregister_all keeps other objects");
        helper.Free();
    }

    private void TestFreedObjects()
    {
        var doomed = new Node();
        CallableServer.RegisterCallable("test/freed", new Callable(doomed, "get_class"));
        Expect(CallableServer.Has("test/freed"), "has is true while the object lives");
        doomed.Free();
        Expect(!CallableServer.Has("test/freed"), "has is false after the object was freed");
    }

    private void TestNamedCallModes()
    {
        CallableServer.RegisterCallable("test/mode", Callable.From(() => Record("m1")));
        CallableServer.RegisterCallable("test/mode", Callable.From(() => Record("m2")));
        var callAll = new NamedCall { CallName = "test/mode" };
        ExpectEqual(callAll.Mode, NamedCall.CallMode.All, "mode defaults to CALL_ALL");
        ExpectEqual(callAll.Run(null), Error.Ok, "run returns OK");
        ExpectEqual(_executed.Count, 2, "CALL_ALL calls every callable");
        _executed.Clear();
        var callFirst = new NamedCall { CallName = "test/mode", Mode = NamedCall.CallMode.First };
        ExpectEqual(callFirst.Run(null), Error.Ok, "run with CALL_FIRST returns OK");
        ExpectEqual(_executed.Count, 1, "CALL_FIRST calls only the first callable");
        ExpectEqual(_executed[0], "m1", "CALL_FIRST calls the first registered callable");
        _executed.Clear();
    }

    private void TestAppendSource()
    {
        CallableServer.RegisterCallable("test/source", Callable.From<GodotObject>(TakeSource));
        var sourced = new NamedCall { CallName = "test/source", AppendSource = true };
        ExpectEqual(sourced.Run(this), Error.Ok, "run with append_source returns OK");
        Expect(_lastSource == this, "append_source passes the source as last argument");
        ExpectEqual(new NamedCall().AppendSource, false, "append_source defaults to false");
    }

    private void TestNamedCalls()
    {
        var first = new NamedCall { CallName = "test/mode" };
        var calls = new NamedCalls { Calls = new Godot.Collections.Array<NamedCall> { first } };
        ExpectEqual(calls.Calls.Count, 1, "calls holds one NamedCall");
        ExpectEqual(calls.Run(null), Error.Ok, "NamedCalls.run returns OK");
        ExpectEqual(_executed.Count, 2, "NamedCalls.run runs the calls of the NamedCall");
        _executed.Clear();
    }

    private void TestCallableButton()
    {
        CallableServer.RegisterCallable("test/button", Callable.From<GodotObject>(TakeSource));
        var press = new NamedCall { CallName = "test/button", AppendSource = true };
        var buttonCalls = new NamedCalls { Calls = new Godot.Collections.Array<NamedCall> { press } };
        var button = new CallableButton { Calls = buttonCalls };
        _lastSource = null;
        button.Press();
        Expect(_lastSource == button, "pressing a CallableButton runs its calls with the button as source");
        button.Free();
    }

    private void TestProjectSetting()
    {
        Expect(ProjectSettings.HasSetting("application/callables/declared_names"), "declared names setting exists");
        ExpectEqual(((string[])ProjectSettings.GetSetting("application/callables/declared_names")).Length, 0, "no call name is declared by default");
        Expect(!ProjectSettings.HasSetting("application/callable_server/names"), "the old key is moved at load");
        Expect(!ProjectSettings.HasSetting("application/callable_server/declared_call_names"), "the 0.3.0 key is moved at load");
    }

    private void TestExpectedErrors()
    {
        // EXPECTED ERRORS: the lines below print a WARNING (unknown name) and ERRORs (wrong argument count, empty name, null and duplicate callable) by design.
        // The console check classifies them as expected.
        ExpectEqual(CallableServer.CallNamed("test/missing", new Godot.Collections.Array()).VariantType, Variant.Type.Nil, "call_named returns null for an unknown name");
        ExpectEqual(CallableServer.CallAllNamed("test/missing", new Godot.Collections.Array()).Count, 0, "call_all_named returns [] for an unknown name");
        var missing = new NamedCall { CallName = "test/missing" };
        ExpectEqual(missing.Run(null), Error.Unavailable, "NamedCall.run returns ERR_UNAVAILABLE for an unknown name");
        CallableServer.RegisterCallable("test/add", new Callable(this, "Add"));
        ExpectEqual(CallableServer.CallNamed("test/add", new Godot.Collections.Array { 1 }).VariantType, Variant.Type.Nil, "wrong argument count returns null");
        var wrong = new NamedCall { CallName = "test/add", Arguments = new Godot.Collections.Array { 1 } };
        ExpectEqual(wrong.Run(null), Error.InvalidParameter, "NamedCall.run returns ERR_INVALID_PARAMETER on a call error");
        var failing = new NamedCalls { Calls = new Godot.Collections.Array<NamedCall> { missing, wrong } };
        ExpectEqual(failing.Run(null), Error.Unavailable, "NamedCalls.run returns the first error");
        ExpectEqual(CallableServer.RegisterCallable("", Callable.From(() => "x")), 0, "register returns 0 for an empty name");
        ExpectEqual(CallableServer.RegisterCallable("test/null", new Callable()), 0, "register returns 0 for a null callable");
        var twice = new Callable(this, "TakeSource");
        CallableServer.RegisterCallable("test/twice", twice);
        ExpectEqual(CallableServer.RegisterCallable("test/twice", twice), 0, "register returns 0 for a duplicate callable");
        CallableServer.UnregisterCallable("test/twice", twice);
    }
}
