using Godot;
using DataEditControl = Godot.DataEdit; // The namespace of this folder is also called DataEdit.

namespace TruelyInteractive.DataEdit;

/// <summary>Minimal example of Data Edit: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // A DataEdit colors a data format and checks it while you type.
        var edit = new DataEditControl();
        AddChild(edit);
        edit.Format = DataTable.Format.Json;
        edit.Text = "{ \"name\": \"Castle\", \"units\": [1, 2, }";
        edit.Check();
        GD.Print("State: ", edit.GetCheckState(), " line ", edit.GetErrorLine(), ": ", edit.GetErrorMessage());

        // React to the result, for example to switch a save button.
        edit.Checked += state => GD.Print("Checked: ", state);
        edit.Text = "{ \"name\": \"Castle\", \"units\": [1, 2] }";
        edit.Check();

        // A target resource receives the parsed data; the format follows the target.
        var mod = new Yaml();
        var yamlEdit = new DataEditControl();
        AddChild(yamlEdit);
        yamlEdit.Target = mod;
        yamlEdit.Text = "name: Castle # a comment\nunits:\n  - id: knight\n";
        yamlEdit.Check();
        GD.Print("Format: ", yamlEdit.Format, " name: ", mod.Data.AsGodotDictionary()["name"]);

        // A schema marks the lines of its issues.
        var hp = new DataTableColumn();
        hp.ColumnName = "hp";
        hp.ValueType = Variant.Type.Int;
        var schema = new DataTableSchema();
        schema.AddColumn(hp);
        var csvEdit = new DataEditControl();
        AddChild(csvEdit);
        csvEdit.Format = DataTable.Format.Csv;
        csvEdit.Schema = schema;
        csvEdit.Text = "hp\n5\nlots\n";
        csvEdit.Check();
        GD.Print("Issue lines: ", string.Join(", ", csvEdit.GetIssueLines()));

        // Patch a range of the text as one edit; the caret stays.
        edit.Splice(0, 1, "{\n");
        GD.Print("Patched: ", edit.Text.Substring(0, 4).CEscape());
        GetTree().Quit();
    }
}
