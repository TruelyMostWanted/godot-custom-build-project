using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.CommandsGuide;

/// <summary>
/// Full API test of CommandConsole (CommandServer, CommandResult, the availability setting). Same tests as scripts/gd/Test.gd.
/// Prints no expected ERROR: duplicate names and bad parameter lists are covered by the unit tests.
/// </summary>
public partial class Test : FeatureTest
{
    private const string Setting = "application/commands/availability";
    private const int BenchCount = 2000;

    private readonly List<(string Text, CommandServer.OutputLevel Level)> _outputs = new();

    protected override async Task RunTests()
    {
        TestDefaults();
        TestMethodInfo();
        TestExecuteErrors();
        TestOverrideAndLambdas();
        TestCheatsAndHidden();
        TestFreedObject();
        TestHistory();
        TestOutputAdded();
        await TestConsoleControl();
        TestConsoleUnavailable();
        TestCommandLine();
        TestAvailability();
        TestMeasure();
    }

    private string GiveItem(string item, int count)
    {
        return $"{count} x {item}";
    }

    private string GiveOne(string item)
    {
        return GiveItem(item, 1);
    }

    private double Bench(int a, double b, bool c)
    {
        return c ? a + b : b;
    }

    private static List<string> CommandNames(Godot.Collections.Array<Command> commands)
    {
        return commands.Select(command => command.Name).ToList();
    }

    private void Record(string text, CommandServer.OutputLevel level)
    {
        _outputs.Add((text, level));
    }

    private void TestDefaults()
    {
        Expect(CommandServer.IsAvailable(), "available in a debug build by default");
        ExpectEqual((int)ProjectSettings.GetSetting(Setting), (int)CommandServer.Availability.DebugOnly, "availability defaults to DEBUG_ONLY");
        ExpectEqual(CommandServer.HistorySize, 100, "history_size defaults to 100");
        Expect(!CommandServer.CheatsEnabled, "cheats are disabled by default");
        ExpectEqual((long)Command.FlagsEnum.Cheat, 1L, "COMMAND_CHEAT is 1");
        ExpectEqual((long)Command.FlagsEnum.Hidden, 2L, "COMMAND_HIDDEN is 2");
    }

    private void TestMethodInfo()
    {
        Command command = CommandServer.AddCommand("give", new Callable(this, MethodName.GiveItem), "Give an item");
        Expect(command != null, "add_command returns the Command");
        ExpectEqual(command.Name, "give", "Command.Name");
        ExpectEqual(command.Flags, 0L, "Command.Flags is 0 by default");
        Expect(CommandServer.HasCommand("give"), "has_command is true after add_command");
        Expect(CommandServer.GetCommand("give") == command, "get_command returns the same Command");
        Expect(CommandServer.GetCommand("missing") == null, "get_command is null for an unknown name");
        ExpectEqual(command.Description, "Give an item", "Command.Description");
        var parameters = command.Parameters;
        ExpectEqual(parameters.Count, 2, "two parameters from the method info");
        var count = (Godot.Collections.Dictionary)parameters[1];
        ExpectEqual((int)count["type"], (int)Variant.Type.Int, "count is an int");
        Expect(!count.ContainsKey("default"), "C# exposes no default values");
        ExpectEqual(command.Usage, "give <item: String> <count: int>", "usage text");
        CommandResult result = CommandServer.Execute("give potion 5");
        Expect(result.Ok, "execute succeeds");
        ExpectEqual(result.Error, Error.Ok, "error is OK");
        ExpectEqual((string)result.Value, "5 x potion", "value is the return value");
        ExpectEqual(result.Message, "", "message is empty on success");
        ExpectEqual((string)CommandServer.Execute("give \"red potion\" 1").Value, "1 x red potion", "quoted token");
    }

    private void TestExecuteErrors()
    {
        CommandResult result = CommandServer.Execute("give potion five");
        ExpectEqual(result.Error, Error.InvalidParameter, "a wrong type fails");
        Expect(result.Message.Contains("count"), "the message names the parameter");
        ExpectEqual(CommandServer.Execute("give").Error, Error.InvalidParameter, "a missing parameter fails");
        ExpectEqual(CommandServer.Execute("give a 1 extra").Error, Error.InvalidParameter, "an extra token fails");
        ExpectEqual(CommandServer.Execute("nothing").Error, Error.DoesNotExist, "an unknown command fails");
        ExpectEqual(CommandServer.Execute("give \"open").Error, Error.ParseError, "an open quote fails");
        CommandResult empty = CommandServer.Execute("   ");
        Expect(empty.Ok, "an empty line is OK");
        ExpectEqual(empty.Value.VariantType, Variant.Type.Nil, "an empty line has no value");
    }

    private void TestOverrideAndLambdas()
    {
        var parameters = new Godot.Collections.Array
        {
            new Godot.Collections.Dictionary { { "name", "to" }, { "type", (int)Variant.Type.Vector3 } },
            new Godot.Collections.Dictionary { { "name", "run" }, { "type", (int)Variant.Type.Bool }, { "default", false }, { "hint", "Run instead of walk" } },
        };
        var move = Callable.From((Vector3 to, bool run) => $"{to} {run}");
        Expect(CommandServer.AddCommand("move", move, "Move", 0, parameters) != null, "add_command with a parameters override");
        ExpectEqual((string)CommandServer.Execute("move 1,2,3 on").Value, $"{new Vector3(1, 2, 3)} True", "Vector3 and bool tokens");
        ExpectEqual((string)CommandServer.Execute("move 4,5,6").Value, $"{new Vector3(4, 5, 6)} False", "override default");
        var hint = (Godot.Collections.Dictionary)(CommandServer.GetCommand("move").Parameters)[1];
        ExpectEqual((string)hint["hint"], "Run instead of walk", "hint is kept");
        var join = Callable.From((string a, string b) => a + b);
        Expect(CommandServer.AddCommand("join", join) != null, "add_command with a lambda");
        ExpectEqual((string)CommandServer.Execute("join 1 2").Value, "12", "lambda tokens are Strings");
        // A Callable.From delegate reports no parameter types: typed parameters come from the parameters override.
        var add = Callable.From((int a, int b) => a + b);
        var addParameters = new Godot.Collections.Array
        {
            new Godot.Collections.Dictionary { { "name", "a" }, { "type", (int)Variant.Type.Int } },
            new Godot.Collections.Dictionary { { "name", "b" }, { "type", (int)Variant.Type.Int } },
        };
        Expect(CommandServer.AddCommand("add", add, "Add", 0, addParameters) != null, "add_command with a typed delegate and parameters");
        ExpectEqual((int)CommandServer.Execute("add 2 3").Value, 5, "a typed delegate gets ints through parameters");
        CommandServer.RemoveCommand("add");
        CommandServer.RemoveCommand("move");
        CommandServer.RemoveCommand("join");
    }

    private void TestCheatsAndHidden()
    {
        CommandServer.AddCommand("god", new Callable(this, MethodName.GiveOne), "God mode", Command.FlagsEnum.Cheat);
        CommandServer.AddCommand("secret", new Callable(this, MethodName.GiveItem), "", Command.FlagsEnum.Hidden);
        ExpectEqual(CommandServer.Execute("god x").Error, Error.Unauthorized, "a cheat fails while cheats are disabled");
        ExpectEqual(string.Join(",", CommandServer.Complete("g")), "give", "complete hides cheats while disabled");
        CommandServer.CheatsEnabled = true;
        ExpectEqual((string)CommandServer.Execute("god x").Value, "1 x x", "a cheat runs while cheats are enabled");
        ExpectEqual(string.Join(",", CommandServer.Complete("g")), "give,god", "complete lists cheats while enabled");
        CommandServer.CheatsEnabled = false;
        Expect(!CommandNames(CommandServer.GetCommands()).Contains("secret"), "get_commands hides hidden commands");
        Expect(CommandNames(CommandServer.GetCommands(true)).Contains("secret"), "get_commands(true) lists hidden commands");
        ExpectEqual(CommandServer.GetCommand("god").Flags, (long)Command.FlagsEnum.Cheat, "Command.Flags of a cheat");
        ExpectEqual(CommandServer.Complete("s").Length, 0, "complete hides hidden commands");
        Expect(CommandServer.Execute("secret a 2").Ok, "a hidden command runs");
        ExpectEqual(CommandServer.Complete("give ").Length, 0, "complete is empty after a space");
        Expect(CommandServer.RemoveCommand("god"), "remove_command returns true");
        Expect(!CommandServer.RemoveCommand("god"), "remove_command returns false for an unknown name");
        CommandServer.RemoveCommand("secret");
    }

    private void TestFreedObject()
    {
        var helper = new Node();
        CommandServer.AddCommand("rename", new Callable(helper, Node.MethodName.SetName));
        Expect(CommandServer.HasCommand("rename"), "command of a live object");
        helper.Free();
        Expect(!CommandServer.HasCommand("rename"), "command drops with its freed object");
        Expect(CommandServer.AddCommand("rename", new Callable(this, MethodName.GiveItem)) != null, "the name is free again");
        CommandServer.RemoveCommand("rename");
    }

    private void TestHistory()
    {
        CommandServer.ClearHistory();
        CommandServer.HistorySize = 2;
        CommandServer.Execute("give a 1");
        CommandServer.Execute("give b 1");
        CommandServer.Execute("give b 1");
        CommandServer.Execute("give c 1");
        ExpectEqual(string.Join("|", CommandServer.History), "give b 1|give c 1", "history keeps the last lines without repeats");
        ExpectEqual(CommandServer.GetHistory().Length, 2, "get_history matches history");
        CommandServer.HistorySize = 100;
        CommandServer.ClearHistory();
        ExpectEqual(CommandServer.History.Length, 0, "clear_history empties the history");
    }

    private void TestOutputAdded()
    {
        _outputs.Clear();
        CommandServer.OutputAdded += Record;
        CommandServer.Execute("give potion 2");
        ExpectEqual(_outputs.Count, 2, "line and result");
        ExpectEqual(_outputs.FirstOrDefault().Text, "give potion 2", "the line comes first");
        ExpectEqual(_outputs.FirstOrDefault().Level, CommandServer.OutputLevel.Command, "the line has OUTPUT_COMMAND");
        ExpectEqual(_outputs.LastOrDefault().Text, "2 x potion", "the result comes last");
        ExpectEqual(_outputs.LastOrDefault().Level, CommandServer.OutputLevel.Info, "the result has OUTPUT_INFO");
        _outputs.Clear();
        // The PASS lines printed since the last Execute() are log output and come first.
        CommandServer.Execute("nothing");
        int lineIndex = _outputs.IndexOf(("nothing", CommandServer.OutputLevel.Command));
        Expect(lineIndex >= 0, "the line is reported after the queued log");
        ExpectEqual(_outputs.Count - lineIndex, 2, "line and error come last");
        ExpectEqual(_outputs.LastOrDefault().Level, CommandServer.OutputLevel.Error, "the error has OUTPUT_ERROR");
        CommandServer.OutputAdded -= Record;
    }

    private async Task TestConsoleControl()
    {
        var console = new CommandConsole { Size = new Vector2(400, 300) };
        AddChild(console);
        ExpectEqual(console.MaxLines, 500, "max_lines defaults to 500");
        Expect(console.TouchOpenEnabled, "touch_open_enabled defaults to true");
        ExpectEqual(console.OpenAction.ToString(), "", "open_action defaults to empty");
        Expect(!console.Visible && !console.IsOpen(), "a console starts closed");
        var events = new List<string>();
        console.Opened += () => events.Add("opened");
        console.Closed += () => events.Add("closed");
        console.Open();
        Expect(console.IsOpen() && console.Visible, "open() shows the console");
        console.Submit("give potion 3");
        ExpectEqual(CommandServer.History.LastOrDefault(), "give potion 3", "submit runs the line through CommandServer");
        console.Toggle();
        Expect(!console.IsOpen(), "toggle() closes an open console");
        console.Toggle();
        Expect(console.IsOpen(), "toggle() opens a closed console");
        console.Close();
        ExpectEqual(string.Join(",", events), "opened,closed,opened,closed", "opened and closed are emitted once per change");
        console.MaxLines = 0;
        ExpectEqual(console.MaxLines, 1, "max_lines is at least 1");
        console.Clear();
        InputMap.AddAction("check_console_toggle");
        console.OpenAction = "check_console_toggle";
        var press = new InputEventAction { Action = "check_console_toggle", Pressed = true };
        Input.ParseInputEvent(press);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(console.IsOpen(), "the open action opens the console");
        var pressAgain = new InputEventAction { Action = "check_console_toggle", Pressed = true };
        Input.ParseInputEvent(pressAgain);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Expect(!console.IsOpen(), "the open action closes the console");
        InputMap.EraseAction("check_console_toggle");
        console.Free();
        CommandServer.ClearHistory();
    }

    private void TestCommandLine()
    {
        var line = new CommandLine();
        AddChild(line);
        var values = new List<string>();
        line.Executed += result => values.Add((string)result.Value);
        CommandResult result = line.Submit("give potion 4");
        Expect(result.Ok, "CommandLine.Submit returns the CommandResult");
        ExpectEqual(string.Join("|", values), "4 x potion", "executed carries the result");
        Expect(line.Text.Length == 0, "submit clears the line");
        line.Free();
    }

    private void TestConsoleUnavailable()
    {
        ProjectSettings.SetSetting(Setting, (int)CommandServer.Availability.Never);
        var console = new CommandConsole();
        AddChild(console);
        console.Open();
        Expect(!console.IsOpen() && !console.Visible, "a console stays hidden while the server is unavailable");
        console.Show();
        Expect(!console.Visible, "showing it by hand is undone");
        console.Free();
        ProjectSettings.SetSetting(Setting, (int)CommandServer.Availability.DebugOnly);
    }

    private void TestAvailability()
    {
        ProjectSettings.SetSetting(Setting, (int)CommandServer.Availability.Never);
        Expect(!CommandServer.IsAvailable(), "NEVER makes the console unavailable");
        ExpectEqual(CommandServer.Execute("give a 1").Error, Error.Unavailable, "execute fails while unavailable");
        ProjectSettings.SetSetting(Setting, (int)CommandServer.Availability.Always);
        Expect(CommandServer.IsAvailable(), "ALWAYS makes the console available");
        ProjectSettings.SetSetting(Setting, (int)CommandServer.Availability.DebugOnly);
        CommandServer.ClearHistory();
    }

    private void TestMeasure()
    {
        CommandServer.AddCommand("bench", new Callable(this, MethodName.Bench));
        ulong start = Time.GetTicksUsec();
        for (int i = 0; i < BenchCount; i++)
        {
            CommandServer.Execute("bench 1 2.5 true");
        }
        double averageMs = (Time.GetTicksUsec() - start) / 1000.0 / BenchCount;
        GD.Print($"execute() with 3 parameters (C#): expected < 0.05 ms, measured {averageMs:F4} ms");
        Expect(averageMs < 0.05, "execute() with 3 parameters below 0.05 ms");
        ExpectEqual((double)CommandServer.Execute("bench 1 2.5 true").Value, 3.5, "bench result");
        CommandServer.RemoveCommand("bench");
        CommandServer.RemoveCommand("give");
        CommandServer.ClearHistory();
    }
}
