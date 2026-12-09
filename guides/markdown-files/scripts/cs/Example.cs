using Godot;

namespace TruelyInteractive.MarkdownFormat;

/// <summary>Minimal example of Markdown: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Load a Markdown file and list its sections
        var guide = GD.Load<Markdown>("res://markdown-files/resources/guide.md");
        foreach (MarkdownSection section in guide.GetSections())
            GD.Print(section.Level, " ", section.Title);

        // Rename, add and move a section
        guide.RenameSection(1, "Setup");
        guide.AddSection("Notes", 0);
        guide.MoveSection(2, 0, 1);

        // Check the file
        DataTableValidation issues = guide.Validate();
        for (int i = 0; i < issues.GetIssueCount(); i++)
            GD.Print(issues.GetIssueKind(i), " at line ", issues.GetIssueLine(i), ": ", issues.GetIssueMessage(i));

        // Show it in a RichTextLabel
        var label = new RichTextLabel();
        label.BbcodeEnabled = true;
        label.Text = guide.ToBbcode();
        AddChild(label);

        // Edit it with live checks
        var edit = new MarkdownEdit();
        edit.Markdown = new Markdown();
        edit.OutlineChanged += () => GD.Print(edit.GetSections().Count, " sections");
        AddChild(edit);
        edit.Text = "# Title\n\n### Skipped\n";
        edit.CheckNow();
        GD.Print(edit.GetValidation().GetIssueCount(), " issues");
        GetTree().Quit();
    }
}
