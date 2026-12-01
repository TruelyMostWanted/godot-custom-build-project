using Godot;

namespace TruelyInteractive.CallableServerGuide;

/// <summary>Minimal example of Callable Server: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private const string Res = "res://callable-server/resources/";

    public override void _Ready()
    {
        // Register a callable under a name. Lower priority runs first.
        var id = CallableServer.RegisterCallable("shop/buy", Callable.From<int, int, int>(Buy), 10);
        GD.Print("Registered id: ", id);

        // Call the first live callable under the name.
        var first = CallableServer.CallNamed("shop/buy", new Godot.Collections.Array { 1001, 2 });
        GD.Print("call_named: ", first);

        // Call all callables under the name; the results come in call order.
        var results = CallableServer.CallAllNamed("shop/buy", new Godot.Collections.Array { 1001, 2 });
        GD.Print("call_all_named: ", results);

        // Unregister by id.
        var removed = CallableServer.UnregisterCallable("shop/buy", id);
        GD.Print("unregister: ", removed);

        // A NamedCall resource, run from code.
        CallableServer.RegisterCallable("shop/buy", Callable.From<int, int, int>(Buy));
        var buy = new NamedCall { CallName = "shop/buy", Arguments = new Godot.Collections.Array { 1001, 2 } };
        GD.Print("NamedCall.run: ", buy.Run(this));

        // A shared NamedCalls resource from the project.
        var calls = ResourceLoader.Load<NamedCalls>(Res + "buy_calls.tres");
        GD.Print("NamedCalls.run: ", calls.Run(null));

        // A CallableButton created in code: pressing it runs its calls.
        var button = new CallableButton { Calls = calls };
        AddChild(button);
        button.Press();

        CallableServer.UnregisterAll(this);
        GetTree().Quit();
    }

    private int Buy(int item, int amount) => item * amount;
}
