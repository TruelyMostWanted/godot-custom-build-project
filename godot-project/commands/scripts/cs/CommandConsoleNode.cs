using Godot;

namespace TruelyInteractive.CommandsGuide;

/// <summary>Example of the CommandConsole node placed in a scene: it starts closed, this script opens it and runs a few lines. Same as scripts/gd/CommandConsoleNode.gd.</summary>
public partial class CommandConsoleNode : Control
{
    public override void _Ready()
    {
        var console = GetNode<CommandConsole>("CommandConsole");
        CommandServer.AddCommand("give", new Callable(this, MethodName.GiveItem), "Give an item");
        console.Opened += () => GD.Print("console opened");
        console.Closed += () => GD.Print("console closed");
        console.Open();
        console.Submit("give potion 5");
        console.Submit("give potion five");
        console.Submit("unknown");
    }

    private string GiveItem(string item, int count)
    {
        return $"{count} x {item}";
    }
}
