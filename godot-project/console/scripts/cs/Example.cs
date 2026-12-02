using Godot;

namespace TruelyInteractive.ConsoleGuide;

/// <summary>Minimal example of Console: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        ConsoleServer.OutputAdded += OnOutputAdded;
        ConsoleServer.AddCommand("give", new Callable(this, MethodName.GiveItem), "Give an item");
        ConsoleServer.AddCommand("god", new Callable(this, MethodName.SetGodMode), "Toggle god mode", ConsoleServer.CommandFlags.Cheat);
        ConsoleResult result = ConsoleServer.Execute("give potion 5");
        GD.Print("give returned: ", result.Value);
        result = ConsoleServer.Execute("give potion five");
        GD.Print("give failed: ", result.Error, ", ", result.Message);
        result = ConsoleServer.Execute("god on");
        GD.Print("god without cheats: ", result.Error);
        ConsoleServer.CheatsEnabled = true;
        ConsoleServer.Execute("god on");
        GD.Print("completion of 'g': ", string.Join(",", ConsoleServer.Complete("g")));
        GD.Print("usage: ", ConsoleServer.GetCommandInfo("give")["usage"]);
        GD.Print("history: ", string.Join(" | ", ConsoleServer.History));
        var console = new Console { Size = new Vector2(480, 240) };
        AddChild(console);
        console.Opened += () => GD.Print("console opened");
        console.Open();
        console.Submit("give potion 7");
        console.Close();
        console.QueueFree();
        ConsoleServer.CheatsEnabled = false;
        ConsoleServer.RemoveCommand("give");
        ConsoleServer.RemoveCommand("god");
        ConsoleServer.OutputAdded -= OnOutputAdded;
        GetTree().Quit();
    }

    // C# methods expose their parameter types, not their default values: "give" needs both tokens.
    private string GiveItem(string item, int count)
    {
        return $"{count} x {item}";
    }

    private void SetGodMode(bool enabled)
    {
        GD.Print("god mode: ", enabled);
    }

    private void OnOutputAdded(string text, ConsoleServer.OutputLevel level)
    {
        GD.Print("  console [", level, "] ", text);
    }
}
