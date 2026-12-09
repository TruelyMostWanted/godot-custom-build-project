using Godot;

namespace TruelyInteractive.UserValuesGuide;

/// <summary>Minimal example of User Values: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Store and read a value
        if (!UserValuesServer.GetValue("tutorial_seen", false).AsBool())
        {
            UserValuesServer.SetValue("tutorial_seen", true);
        }
        GD.Print("Tutorial seen: ", UserValuesServer.GetValue("tutorial_seen"));

        // Values of every type
        UserValuesServer.SetValue("high_score", 1200);
        UserValuesServer.SetValue("last_character", new StringName("knight"));
        UserValuesServer.SetValue("unlocked_levels", new Godot.Collections.Array { 1, 2, 3 });
        GD.Print("Keys: ", string.Join(", ", UserValuesServer.GetKeys()));

        // React to changes
        UserValuesServer.ValueChanged += (key, value) => GD.Print(key, " changed to ", value);
        UserValuesServer.SetValue("last_slot", 2);

        // All values as a resource
        UserValues allValues = UserValuesServer.GetValues();
        GD.Print("All values: ", allValues.Values);

        // Save now
        Error result = UserValuesServer.Save();
        GD.Print("Saved: ", result == Error.Ok);

        // Remove values
        UserValuesServer.Erase("last_slot");
        GD.Print("Has last_slot: ", UserValuesServer.HasValue("last_slot"));
        UserValuesServer.Clear();
        GD.Print("Keys after clear: ", UserValuesServer.GetKeys().Length);

        GetTree().Quit();
    }
}
