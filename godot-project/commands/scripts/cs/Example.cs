using Godot;

namespace TruelyInteractive.CommandsGuide;

/// <summary>Minimal example of CommandConsole: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        CommandServer.OutputAdded += OnOutputAdded;
        CommandServer.AddCommand("give", new Callable(this, MethodName.GiveItem), "Give an item");
        CommandServer.AddCommand("god", new Callable(this, MethodName.SetGodMode), "Toggle god mode", Command.FlagsEnum.Cheat);
        CommandResult result = CommandServer.Execute("give potion 5");
        GD.Print("give returned: ", result.Value);
        result = CommandServer.Execute("give potion five");
        GD.Print("give failed: ", result.Error, ", ", result.Message);
        result = CommandServer.Execute("god on");
        GD.Print("god without cheats: ", result.Error);
        CommandServer.CheatsEnabled = true;
        CommandServer.Execute("god on");
        GD.Print("completion of 'g': ", string.Join(",", CommandServer.Complete("g")));
        GD.Print("usage: ", CommandServer.GetCommand("give").Usage);
        GD.Print("history: ", string.Join(" | ", CommandServer.History));
        var console = new CommandConsole { Size = new Vector2(480, 240) };
        AddChild(console);
        console.Opened += () => GD.Print("console opened");
        console.Open();
        console.Submit("give potion 7");
        console.Close();
        console.QueueFree();
        CommandServer.CheatsEnabled = false;
        CommandServer.RemoveCommand("give");
        CommandServer.RemoveCommand("god");
        CommandServer.OutputAdded -= OnOutputAdded;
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

    private void OnOutputAdded(string text, CommandServer.OutputLevel level)
    {
        GD.Print("  console [", level, "] ", text);
    }
}
