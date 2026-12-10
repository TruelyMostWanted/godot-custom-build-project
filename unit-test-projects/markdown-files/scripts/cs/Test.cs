using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.MarkdownFormat;

/// <summary>Full API test of Markdown: every method and property of Markdown, MarkdownSection and MarkdownEdit, a C# subclass of MarkdownEdit, and save and load on user://. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Root = "user://markdown/cs/";
    private const string Guide = "res://resources/guide.md";
    private int _validationHits;
    private int _outlineHits;

    protected override Task RunTests()
    {
        DirAccess.MakeDirRecursiveAbsolute(Root);
        TestLoad();
        TestSections();
        TestFindAndGet();
        TestEdits();
        TestValidate();
        TestBbcode();
        TestEditControl();
        TestFiles();
        return Task.CompletedTask;
    }

    private static Markdown Fresh()
    {
        var doc = new Markdown();
        doc.SetText(FileAccess.GetFileAsString(Guide));
        return doc;
    }

    private void TestLoad()
    {
        var guide = GD.Load<Markdown>(Guide);
        Expect(guide != null, "Load() of a .md returns a Markdown");
        Expect(guide is TextFile, "Markdown is a TextFile");
        Expect(guide.HasText(), "HasText()");
        Expect(guide.GetText().StartsWith("---"), "GetText() is the text of the file");
        ExpectEqual(guide.GetSectionCount(), 4, "GetSectionCount() counts the headings");
        Expect(guide.GetFrontMatter().Contains("title: Markdown sample"), "GetFrontMatter()");
    }

    private void TestSections()
    {
        var sections = GD.Load<Markdown>(Guide).GetSections();
        ExpectEqual(sections.Count, 4, "GetSections() has one entry per heading");
        ExpectEqual(sections[0].Title, "Guide", "Title has no # marks");
        ExpectEqual(sections[0].Level, 1, "Level of a # heading");
        ExpectEqual(sections[0].Parent, -1, "a top-level section has Parent -1");
        ExpectEqual(sections[0].LineStart, 5, "LineStart counts from 1");
        ExpectEqual(sections[0].LineEnd, 25, "LineEnd includes the subsections");
        ExpectEqual(sections[1].Parent, 0, "Parent is the index of the section above");
        ExpectEqual(sections[2].Level, 3, "Level of a ### heading");
        ExpectEqual(sections[2].LineStart, 13, "LineStart of a heading inside a section");
        ExpectEqual(sections[2].LineEnd, 19, "LineEnd of a leaf section");
        Expect(sections[1].Text.Contains("Copy the file."), "Text is the body without the heading");
        Expect(!sections[1].Text.Contains("Windows"), "Text stops before a subsection");
        Expect(sections[2].Text.Contains("# Not a heading"), "a # in a code block is not a heading");
        ExpectEqual(sections[3].Title, "Table", "the last section is Table");
    }

    private void TestFindAndGet()
    {
        var guide = GD.Load<Markdown>(Guide);
        ExpectEqual(guide.FindSectionAtLine(1), -1, "FindSectionAtLine() before the first heading is -1");
        ExpectEqual(guide.FindSectionAtLine(14), 2, "FindSectionAtLine() returns the innermost section");
        ExpectEqual(guide.FindSectionAtLine(21), 3, "FindSectionAtLine() in the table section");
        var windows = guide.GetSection(new[] { "Guide", "Install", "Windows" });
        Expect(windows != null && windows.Level == 3, "GetSection() finds a section by its title path");
        Expect(guide.GetSection(new[] { "Guide", "Nope" }) == null, "GetSection() is null for a missing title");
        Expect(guide.GetSection(new[] { "Install" }) == null, "GetSection() needs the path from the top level");
    }

    private void TestEdits()
    {
        var doc = Fresh();
        ExpectEqual(doc.RenameSection(1, "Setup"), Error.Ok, "RenameSection()");
        ExpectEqual(doc.GetSections()[1].Title, "Setup", "the heading has the new title");
        Expect(doc.GetText().Contains("| a | 1 |"), "the rest of the text stays as it is");
        ExpectEqual(doc.RenameSection(1, ""), Error.InvalidParameter, "RenameSection() rejects an empty title");

        doc = Fresh();
        ExpectEqual(doc.AddSection("Notes", 0), 4, "AddSection() returns the index of the new section");
        ExpectEqual(doc.GetSections()[4].Level, 2, "a child gets the level below its parent");
        ExpectEqual(doc.GetSections()[4].Parent, 0, "Parent of the new section");

        doc = Fresh();
        ExpectEqual(doc.MoveSection(2, 0, 1), Error.Ok, "MoveSection() moves the section with its text");
        ExpectEqual(doc.GetSections()[2].Title, "Windows", "the moved section is now at index 2");
        ExpectEqual(doc.GetSections()[2].Level, 2, "moved headings change level by the same amount");
        ExpectEqual(doc.GetSections()[2].Parent, 0, "the moved section has the new parent");
        ExpectEqual(doc.MoveSection(0, 0, 0), Error.InvalidParameter, "MoveSection() into itself fails");

        doc = Fresh();
        ExpectEqual(doc.RemoveSection(1), Error.Ok, "RemoveSection()");
        ExpectEqual(doc.GetSectionCount(), 2, "RemoveSection() removes the subsections too");

        doc = Fresh();
        ExpectEqual(doc.SetSectionLevel(1, 3), Error.Ok, "SetSectionLevel()");
        ExpectEqual(doc.GetSections()[2].Level, 4, "the subsections move by the same amount");
        ExpectEqual(doc.SetSectionLevel(3, 9), Error.Ok, "SetSectionLevel() clamps to 6");
        ExpectEqual(doc.GetSections()[3].Level, 6, "level 6 is the deepest");
    }

    private static List<Markdown.IssueKind> Kinds(Godot.Collections.Array<Godot.Collections.Dictionary> issues)
    {
        var kinds = new List<Markdown.IssueKind>();
        foreach (var issue in issues)
        {
            kinds.Add((Markdown.IssueKind)(long)issue["kind"]);
        }
        return kinds;
    }

    private static int CountKind(Godot.Collections.Array<Godot.Collections.Dictionary> issues, Markdown.IssueKind kind)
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

    private static Markdown Doc(string text)
    {
        var doc = new Markdown();
        doc.SetText(text);
        return doc;
    }

    private void TestValidate()
    {
        var issues = GD.Load<Markdown>(Guide).Validate();
        ExpectEqual(CountKind(issues, Markdown.IssueKind.LinkBroken), 1, "Validate() finds the one broken link");
        foreach (var issue in issues)
        {
            if ((long)issue["kind"] == (long)Markdown.IssueKind.LinkBroken)
            {
                ExpectEqual((long)issue["line"], 7L, "line counts from 1");
                Expect(((string)issue["message"]).Length > 0, "an issue has a message");
            }
        }
        var quiet = GD.Load<Markdown>(Guide).Validate(new Array<int> { (int)Markdown.IssueKind.LinkBroken });
        ExpectEqual(CountKind(quiet, Markdown.IssueKind.LinkBroken), 0, "disabledKinds leaves the kind out");
        ExpectEqual(CountKind(Doc("# A\n### Deep\n").Validate(), Markdown.IssueKind.HeadingLevelSkipped), 1, "a heading level is skipped");
        ExpectEqual(CountKind(Doc("# A\n## B\n## B\n").Validate(), Markdown.IssueKind.HeadingDuplicate), 1, "the same title twice under one parent");
        ExpectEqual(CountKind(Doc("# A\n```\ncode\n").Validate(), Markdown.IssueKind.CodeFenceUnclosed), 1, "a code fence is never closed");
        ExpectEqual(CountKind(Doc("# A\n\n| a | b |\n|---|---|\n| 1 |\n").Validate(), Markdown.IssueKind.TableColumnCount), 1, "a row with another cell count than the header");
        var trailing = Doc("# A\n\ntext   \nfine  \nnext\n").Validate();
        ExpectEqual(CountKind(trailing, Markdown.IssueKind.TrailingSpaces), 1, "three trailing spaces are an issue, exactly two are a hard line break");
        var anchor = Doc("# Real\n\n[ok](#real) [bad](#missing) [web](https://example.com/x.md)\n");
        var kinds = Kinds(anchor.Validate());
        ExpectEqual(kinds.Count, 1, "only the missing anchor is reported, a web link is never checked");
        ExpectEqual(CountKind(anchor.Validate(new Array<int> { (int)Markdown.IssueKind.LinkBroken }), Markdown.IssueKind.LinkBroken), 0, "disabling the kind leaves no issue");
    }

    private void TestBbcode()
    {
        var guide = GD.Load<Markdown>(Guide);
        string bbcode = guide.ToBbcode();
        Expect(bbcode.Contains("[font_size"), "headings become [font_size]");
        Expect(bbcode.Contains("[table"), "a table becomes [table]");
        Expect(bbcode.Contains("[code]"), "a fenced block becomes [code]");
        Expect(bbcode.Contains("[url="), "a link becomes [url=]");
        Expect(!bbcode.Contains("title: Markdown sample"), "the front matter is dropped");
        Expect(guide.ToBbcode(32).Contains("[font_size=64]"), "base_font_size 32 makes level 1 64");
    }

    private void TestEditControl()
    {
        var freshEdit = new MarkdownEdit();
        Expect(freshEdit.GetValidation() == null, "GetValidation() is null before the first check");
        freshEdit.Free();
        var edit = new MarkdownEdit();
        Expect(edit is CodeEdit, "MarkdownEdit is a CodeEdit");
        ExpectEqual(edit.CheckDelay, 0.3, "CheckDelay defaults to 0.3 s");
        Expect(edit.LiveChecks, "LiveChecks defaults to true");
        edit.CheckDelay = 0.5;
        ExpectEqual(edit.GetCheckDelay(), 0.5, "set CheckDelay");
        edit.LiveChecks = false;
        Expect(!edit.IsLiveChecks(), "LiveChecks can be turned off");
        edit.LiveChecks = true;
        var bound = new Markdown();
        edit.Markdown = bound;
        Expect(edit.Markdown == bound, "Markdown is bound");
        edit.ValidationChanged += () => _validationHits++;
        edit.OutlineChanged += () => _outlineHits++;
        edit.Text = "# A\n# A\n";
        _validationHits = 0;
        edit.CheckNow();
        ExpectEqual(bound.GetText(), "# A\n# A\n", "CheckNow() writes the text into the Markdown");
        ExpectEqual(edit.GetValidation().GetIssueCount(), 1, "the duplicate heading is found");
        ExpectEqual(edit.GetSections().Count, 2, "GetSections() of the current text");
        ExpectEqual(_validationHits, 1, "ValidationChanged is emitted after a check");
        ExpectEqual(_outlineHits, 1, "OutlineChanged is emitted when a heading changed");
        var notes = new NotesEdit { Markdown = new Markdown() };
        notes.Text = "# Only\n";
        notes.CheckNow();
        ExpectEqual(notes.SectionCount(), 1, "a C# subclass of MarkdownEdit keeps the base behaviour");
        notes.Free();
        edit.Free();
    }

    private void TestFiles()
    {
        var notes = new Markdown();
        notes.SetText(FileAccess.GetFileAsString(Guide));
        string path = Root + "notes.md";
        ExpectEqual(ResourceSaver.Save(notes, path), Error.Ok, "ResourceSaver.Save() to .md");
        var back = (Markdown)ResourceLoader.Load(path, "Markdown", ResourceLoader.CacheMode.Ignore);
        ExpectEqual(back.GetSectionCount(), 4, "a saved .md loads with its sections");
        ExpectEqual(ResourceSaver.Save(notes, Root + "notes.txt"), Error.FileUnrecognized, "saving to another extension fails");
        string copyPath = Root + "guide.md";
        var file = FileAccess.Open(copyPath, FileAccess.ModeFlags.Write);
        file.StoreString(FileAccess.GetFileAsString(Guide));
        file.Close();
        var copy = (Markdown)ResourceLoader.Load(copyPath, "Markdown", ResourceLoader.CacheMode.Ignore);
        Expect(copy.GetSection(new[] { "Guide", "Table" }) != null, "a copy in user:// keeps the sections");
        DirAccess.RemoveAbsolute(copyPath);
        Expect(!FileAccess.FileExists(copyPath), "the copy is deleted");
        ExpectEqual(ResourceLoader.GetResourceType(Guide), "Markdown", "GetResourceType() of a .md");
        Expect(ClassDB.ClassExists("MarkdownEdit"), "the markdown module is built");
    }
}

/// <summary>A C# subclass of MarkdownEdit for the test of Test.cs.</summary>
public partial class NotesEdit : MarkdownEdit
{
    public long SectionCount() => GetSections().Count;
}
