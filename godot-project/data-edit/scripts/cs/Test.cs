using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;
using DataEditControl = Godot.DataEdit; // The namespace of this folder is also called DataEdit.

namespace TruelyInteractive.DataEdit;

/// <summary>Full API test of Data Edit. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override async Task RunTests()
    {
        TestDefaults();
        TestJsonCheck();
        TestCheckedSignal();
        TestSizeLimit();
        TestTarget();
        TestFormats();
        TestSchema();
        TestSplice();
        await TestCheckAfterPause();
    }

    private DataEditControl MakeEdit()
    {
        var edit = new DataEditControl();
        AddChild(edit);
        edit.CheckDelay = 0.0f;
        return edit;
    }

    private void TestDefaults()
    {
        var edit = new DataEditControl();
        AddChild(edit);
        ExpectEqual(edit.Format, DataTable.Format.Json, "default format is JSON");
        ExpectEqual(edit.CheckDelay, 0.5f, "default check_delay");
        ExpectEqual(edit.MaxCheckSize, -1, "default max_check_size");
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Unchecked, "unchecked at the start");
        Expect(edit.Target == null, "no target");
        Expect(edit.Schema == null, "no schema");
        Expect(edit.GetValidation() == null, "no validation");
        ExpectEqual(edit.GetErrorLine(), 0, "no error line");
        ExpectEqual(edit.GetErrorColumn(), 0, "no error column");
        ExpectEqual(edit.GetErrorMessage(), "", "no error message");
        Expect(edit.GetIssueLines().Length == 0, "no issue lines");
        Expect(edit is CodeEdit, "DataEdit is a CodeEdit");
        edit.QueueFree();
    }

    private void TestJsonCheck()
    {
        var edit = MakeEdit();
        edit.Text = "{\"a\": 1}";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid JSON");
        edit.Text = "{\n\"a\": 1,\n\"b\": ]\n}";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Invalid, "invalid JSON");
        Expect(edit.GetErrorLine() >= 1, "the error has a 1-based line");
        Expect(edit.GetErrorMessage() != "", "the error has a message");
        ExpectEqual(edit.GetIssueLines().Length, 1, "one marked line");
        Expect(edit.GetLineBackgroundColor(edit.GetErrorLine() - 1).A > 0.0f, "the error line is marked");
        edit.Text = "{}";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid again");
        Expect(edit.GetIssueLines().Length == 0, "the marks are cleared");
        ExpectEqual(edit.GetLineBackgroundColor(0).A, 0.0f, "the line is no longer marked");
        edit.QueueFree();
    }

    private void TestCheckedSignal()
    {
        var edit = MakeEdit();
        var states = new List<DataEditControl.CheckState>();
        edit.Checked += state => states.Add(state);
        edit.Text = "[1, 2]";
        edit.Check();
        edit.Check();
        edit.Text = "[1, 2";
        edit.Check();
        Expect(states.Count == 2 && states[0] == DataEditControl.CheckState.Valid && states[1] == DataEditControl.CheckState.Invalid, "checked only when the result changes");
        edit.QueueFree();
    }

    private void TestSizeLimit()
    {
        var edit = MakeEdit();
        edit.Text = "[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]";
        edit.MaxCheckSize = 8;
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Skipped, "a text above max_check_size is skipped");
        edit.MaxCheckSize = 1024;
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "check() runs within max_check_size");
        edit.QueueFree();
    }

    private void TestTarget()
    {
        var edit = MakeEdit();
        var csv = new Csv();
        edit.Target = csv;
        ExpectEqual(edit.Format, DataTable.Format.Csv, "the target sets the format");
        Expect(edit.Target == csv, "target getter");
        edit.Text = "id,name\n1,Sword\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "CSV text is valid");
        ExpectEqual(csv.GetParsedText(), "id,name\n1,Sword\n", "the target keeps the text");
        edit.Target = null;
        Expect(edit.Target == null, "target can be cleared");
        edit.QueueFree();
    }

    private void TestFormats()
    {
        var edit = MakeEdit();
        edit.Format = DataTable.Format.Ini;
        edit.Text = "[section]\nkey=1\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid INI");
        edit.Text = "[section\nkey=1\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Invalid, "invalid INI");
        edit.Format = DataTable.Format.Xml;
        edit.Text = "<a><b/></a>";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid XML");
        edit.Text = "<a><b></a>";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Invalid, "invalid XML");
        edit.Format = DataTable.Format.Yaml;
        edit.Text = "name: Castle # comment\nunits:\n  - id: knight\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid YAML");
        edit.Format = DataTable.Format.Toml;
        edit.Text = "[server]\nport = 80\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid TOML");
        edit.Text = "[server\nport = 80\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Invalid, "invalid TOML");
        Expect(edit.SyntaxHighlighter != null, "every text format has a highlighter");
        edit.QueueFree();
    }

    private void TestSchema()
    {
        var edit = MakeEdit();
        edit.Format = DataTable.Format.Csv;
        var hp = new DataTableColumn();
        hp.ColumnName = "hp";
        hp.ValueType = Variant.Type.Int;
        var schema = new DataTableSchema();
        schema.AddColumn(hp);
        edit.Schema = schema;
        Expect(edit.Schema == schema, "schema getter");
        edit.Text = "hp\n5\nlots\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Invalid, "the schema issue makes the text invalid");
        Expect(edit.GetValidation() != null, "the validation is available");
        ExpectEqual(edit.GetValidation().GetIssueCount(), 1, "one issue");
        Expect(edit.GetIssueLines().Length == 1 && edit.GetIssueLines()[0] == 3, "the issue is on line 3");
        Expect(edit.GetErrorMessage().StartsWith("Line 3"), "the message names the line");
        edit.Text = "hp\n5\n6\n";
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "valid against the schema");
        edit.QueueFree();
    }

    private void TestSplice()
    {
        var edit = MakeEdit();
        edit.Text = "{\n  \"a\": 1,\n  \"b\": 2\n}";
        edit.SetCaretLine(3);
        int at = edit.Text.IndexOf('1');
        edit.Splice(at, at + 1, "100");
        ExpectEqual(edit.Text, "{\n  \"a\": 100,\n  \"b\": 2\n}", "splice replaces a range");
        ExpectEqual(edit.GetCaretLine(), 3, "the caret line stays");
        edit.Splice(0, edit.Text.Length, "[]");
        ExpectEqual(edit.Text, "[]", "splice of the whole text");
        edit.Check();
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Valid, "the patched text is checked");
        edit.QueueFree();
    }

    private async Task TestCheckAfterPause()
    {
        var edit = new DataEditControl();
        AddChild(edit);
        edit.CheckDelay = 0.05f;
        var states = new List<DataEditControl.CheckState>();
        edit.Checked += state => states.Add(state);
        edit.Text = "[1, 2";
        await ToSignal(GetTree().CreateTimer(0.4), SceneTreeTimer.SignalName.Timeout);
        ExpectEqual(edit.GetCheckState(), DataEditControl.CheckState.Invalid, "the text is checked after the pause");
        Expect(states.Count == 1 && states[0] == DataEditControl.CheckState.Invalid, "checked was emitted once");
        edit.QueueFree();
    }
}
