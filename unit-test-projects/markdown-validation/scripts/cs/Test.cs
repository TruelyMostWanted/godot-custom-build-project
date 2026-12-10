using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.MarkdownValidation;

/// <summary>Full API test of Markdown Validation: Markdown.Validate, Markdown.IssueKind, MarkdownEdit.GetIssues. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    protected override Task RunTests()
    {
        TestKinds();
        TestIssueFields();
        TestDisabledKinds();
        TestEditIssues();
        return Task.CompletedTask;
    }

    private static Markdown Doc(string text)
    {
        var doc = new Markdown();
        doc.SetText(text);
        return doc;
    }

    private static List<long> Kinds(Array<Dictionary> issues)
    {
        var kinds = new List<long>();
        foreach (var issue in issues)
        {
            kinds.Add((long)issue["kind"]);
        }
        return kinds;
    }

    private static int CountKind(Array<Dictionary> issues, Markdown.IssueKind kind)
    {
        int count = 0;
        foreach (var issue in issues)
        {
            if ((long)issue["kind"] == (long)kind)
            {
                count++;
            }
        }
        return count;
    }

    private void TestKinds()
    {
        ExpectEqual(Doc("# A\n## B\n").Validate().Count, 0, "a clean file has no issue");
        ExpectEqual(CountKind(Doc("# A\n### Deep\n").Validate(), Markdown.IssueKind.HeadingLevelSkipped), 1, "a heading level is skipped");
        ExpectEqual(CountKind(Doc("# A\n## B\n## B\n").Validate(), Markdown.IssueKind.HeadingDuplicate), 1, "the same title twice under one parent");
        ExpectEqual(CountKind(Doc("# A\n```\ncode\n").Validate(), Markdown.IssueKind.CodeFenceUnclosed), 1, "a code fence is never closed");
        ExpectEqual(CountKind(Doc("# A\n\n| a | b |\n|---|---|\n| 1 |\n").Validate(), Markdown.IssueKind.TableColumnCount), 1, "a row with another cell count than the header");
        var anchor = Kinds(Doc("# Real\n\n[ok](#real) [bad](#missing) [web](https://example.com/x.md)\n").Validate());
        ExpectEqual(anchor.Count, 1, "only the missing anchor is reported, a web link is never checked");
        ExpectEqual(anchor[0], (long)Markdown.IssueKind.LinkBroken, "the missing anchor is a broken link");
    }

    private void TestIssueFields()
    {
        var issues = Doc("# A\n\ntext   \nfine  \nnext\n").Validate();
        ExpectEqual(CountKind(issues, Markdown.IssueKind.TrailingSpaces), 1, "three trailing spaces are an issue, exactly two are a hard line break");
        foreach (var issue in issues)
        {
            if ((long)issue["kind"] == (long)Markdown.IssueKind.TrailingSpaces)
            {
                ExpectEqual((long)issue["line"], 3L, "line counts from 1");
                Expect(((string)issue["message"]).Length > 0, "an issue has a message");
            }
        }
    }

    private void TestDisabledKinds()
    {
        var anchor = Doc("# Real\n\n[bad](#missing)\n");
        ExpectEqual(anchor.Validate(new Array<int> { (int)Markdown.IssueKind.LinkBroken }).Count, 0, "disabledKinds leaves the kind out");
        ExpectEqual(anchor.Validate().Count, 1, "the kind is back without disabledKinds");
    }

    private void TestEditIssues()
    {
        var edit = new MarkdownEdit();
        AddChild(edit);
        ExpectEqual(edit.GetIssues().Count, 0, "GetIssues is empty before the first check");
        edit.Text = "# A\n### Deep\n";
        edit.CheckNow();
        var kinds = Kinds(edit.GetIssues());
        ExpectEqual(kinds.Count, 1, "GetIssues returns the issues of the last check");
        ExpectEqual(kinds.Count > 0 ? kinds[0] : -1L, (long)Markdown.IssueKind.HeadingLevelSkipped, "the issue of the last check is the skipped level");
        edit.QueueFree();
    }
}
