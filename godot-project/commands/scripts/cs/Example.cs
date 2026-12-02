using Godot;

namespace TruelyInteractive.CommandsGuide;

/// <summary>
/// Minimal example of the command server: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.
/// Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Commands
/// </summary>
public partial class Example : Node
{
    private const int PlayerId = 17;

    public override void _Ready()
    {
        var commands = GD.Load<Commands>("res://commands/resources/example_commands.tres");
        CallableServer.RegisterCallable("commands_example/reload", new Callable(this, MethodName.Reload));
        CallableServer.RegisterCallable("commands_example/emote", new Callable(this, MethodName.Emote));
        CallableServer.RegisterCallable("commands_example/item_add", new Callable(this, MethodName.AddItem));
        CallableServer.RegisterCallable("commands_example/item_slot_set", new Callable(this, MethodName.SetSlot));
        TextInsertionServer.RegisterProvider("self", new Callable(this, MethodName.GetPlayerId));
        CommandServer.AddCommands(commands);

        CommandResult result = CommandServer.Run("/reload");
        GD.Print("/reload: ", result.Value);
        result = CommandServer.Run("/emote dance");
        GD.Print("/emote dance: ", result.Value);
        result = CommandServer.Run("/dance");
        GD.Print("/dance: ", result.Value);
        result = CommandServer.Run("/item add torch 20 {self}");
        GD.Print("/item add: ", result.Value);
        result = CommandServer.Run("/item slot set 1 torch 20 {self}");
        GD.Print("/item slot set: ", result.Value);
        result = CommandServer.Run("/item add torch 500");
        GD.Print("failed: ", result.Error, ", ", result.Message);
        GD.Print("usage: ", CommandServer.Resolve("/item add").GetUsage());
        GD.Print("completion of '/item ': ", string.Join(", ", CommandServer.Complete("/item ")));
        GD.Print("help:\n", CommandServer.Run("/help item").Value);

        var line = new CommandLine();
        line.Executed += commandResult => GD.Print("line ran: ", commandResult.Value);
        line.TextSubmittedPlain += text => GD.Print("chat: ", text);
        AddChild(line);
        line.Submit("/item add torch 20 {self}");
        line.Submit("hello everyone");

        var console = new CommandConsole();
        console.OpenAction = "ui_text_completion_query";
        console.TouchOpenEnabled = true;
        AddChild(console);
        console.Open();
        console.Submit("/help item");
        GD.Print("console open: ", console.IsOpen());

        CommandServer.RemoveCommands(commands);
        TextInsertionServer.UnregisterProvider("self");
        CallableServer.UnregisterAll(this);
        GetTree().Quit();
    }

    private int GetPlayerId()
    {
        return PlayerId;
    }

    private string Reload(Godot.Collections.Dictionary args)
    {
        return "renderer reloaded";
    }

    private string Emote(Godot.Collections.Dictionary args)
    {
        return $"you {((string)args["Emote"]).ToLower()}";
    }

    private string AddItem(Godot.Collections.Dictionary args)
    {
        return $"{(int)args["ItemAmount"]} x {(string)args["ItemName"]} into inventory {(int)args["TargetInventory"]}";
    }

    private string SetSlot(Godot.Collections.Dictionary args)
    {
        return $"slot {(int)args["Slot"]}: {(int)args["ItemAmount"]} x {(string)args["ItemName"]} of inventory {(int)args["TargetInventory"]}";
    }
}
