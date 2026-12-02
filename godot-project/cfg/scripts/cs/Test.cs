using System.Linq;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.CfgFormat;

/// <summary>Full API test of CFG: values, parse and parse errors, kept text, files, the extension rule, the class tree and TextFile. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Root = "user://cfg/cs/";
    private const string Sample = "; audio settings\nvolume=0.8\nmuted=true\nname=\"Forest\"\n";
    private const string Note = "[a]\n; kept\nx=1\n";

    protected override Task RunTests()
    {
        DirAccess.MakeDirRecursiveAbsolute(Root);
        TestValues();
        TestParse();
        TestParseErrors();
        TestKeptText();
        TestFiles();
        TestClasses();
        TestTextFile();
        Cleanup();
        return Task.CompletedTask;
    }

    private void TestValues()
    {
        var cfg = new Cfg();
        cfg.SetValue("volume", 0.8);
        cfg.SetValue("muted", true);
        cfg.SetValue("name", "Forest");
        ExpectEqual((double)cfg.GetValue("volume", 1.0), 0.8, "SetValue() and GetValue() of a float");
        ExpectEqual((string)cfg.GetValue("language", "en"), "en", "GetValue() returns the default of a missing key");
        Expect(cfg.HasKey("muted"), "HasKey() of a set key");
        Expect(!cfg.HasKey("language"), "HasKey() of a missing key");
        ExpectEqual(cfg.GetKeys().Length, 3, "GetKeys() has 3 keys");
        ExpectEqual((string)((Dictionary)cfg.Data)["name"], "Forest", "Data holds the values");
        Expect(cfg.EraseKey("muted"), "EraseKey() of a set key");
        Expect(!cfg.HasKey("muted"), "EraseKey() removes the key");
        ExpectEqual(cfg.GetKeys().Length, 2, "GetKeys() after EraseKey()");
    }

    private void TestParse()
    {
        var cfg = new Cfg();
        ExpectEqual(cfg.Parse(Sample, false), Error.Ok, "Parse() of a file with ; comments");
        ExpectEqual((double)cfg.GetValue("volume"), 0.8, "Parse(): a float");
        ExpectEqual((bool)cfg.GetValue("muted"), true, "Parse(): a bool");
        ExpectEqual((string)cfg.GetValue("name"), "Forest", "Parse(): a quoted String");
        ExpectEqual(cfg.GetKeys().Length, 3, "Parse(): 3 keys");
    }

    private void TestParseErrors()
    {
        var cfg = new Cfg();
        ExpectEqual(cfg.Parse("volume=0.8\n[audio]\nmuted=false\n", false), Error.ParseError, "a [section] line fails");
        ExpectEqual(cfg.GetErrorLine(), 2, "error line of the [section] line");
        Expect(cfg.GetErrorMessage() != "", "the error message is set");
    }

    private void TestKeptText()
    {
        var cfg = new Cfg();
        ExpectEqual(cfg.Parse(Sample, true), Error.Ok, "Parse() with keepText");
        ExpectEqual(cfg.GetText(), Sample, "GetText() keeps the ; comments until the data changes");
        cfg.SetValue("volume", 0.5);
        Expect(cfg.GetText() != Sample, "SetValue() changes the text");
        ExpectEqual(cfg.GetText(), cfg.EncodeToText(), "after SetValue() the text is encoded from the data");
    }

    private void TestFiles()
    {
        string path = Root + "settings.cfg";
        var cfg = new Cfg();
        cfg.SetValue("volume", 0.8);
        cfg.SetValue("name", "Forest");
        ExpectEqual(cfg.Save(path), Error.Ok, "Save() to .cfg");
        var loaded = new Cfg();
        ExpectEqual(loaded.Load(path), Error.Ok, "Load() of the .cfg");
        ExpectEqual((string)loaded.GetValue("name"), "Forest", "Load() reads the saved value");
        ExpectEqual(ResourceSaver.Save(cfg, Root + "settings.tres"), Error.FileUnrecognized, "ResourceSaver.Save() to .tres fails");
        ExpectEqual(ResourceSaver.Save(cfg, Root + "settings.txt"), Error.FileUnrecognized, "ResourceSaver.Save() to .txt fails");
        ExpectEqual(ResourceSaver.Save(cfg, path), Error.Ok, "ResourceSaver.Save() to .cfg");
    }

    private void TestClasses()
    {
        Expect(!ClassDB.CanInstantiate("TextDataFile"), "TextDataFile is abstract");
        Expect(ClassDB.IsParentClass("TextFile", "Resource"), "TextFile is a Resource");
        Expect(ClassDB.IsParentClass("TextDataFile", "TextFile"), "TextDataFile is a TextFile");
        Expect(ClassDB.IsParentClass("Cfg", "TextDataFile"), "CFG is a TextDataFile");
        Expect(ClassDB.IsParentClass("Cfg", "TextFile"), "CFG is a TextFile");
        Expect(ClassDB.IsParentClass("JSON", "TextFile"), "JSON is a TextFile");
        Expect(!ClassDB.IsParentClass("ConfigFile", "TextFile"), "ConfigFile is outside the tree");
        Expect(new Cfg().GetRecognizedExtensions().SequenceEqual(["cfg"]), "CFG extension is cfg");
    }

    private void TestTextFile()
    {
        var textFile = new TextFile();
        Expect(!textFile.HasText(), "HasText() of a new TextFile is false");
        ExpectEqual(textFile.GetErrorMessage(), "", "GetErrorMessage() of a new TextFile is empty");
        ExpectEqual(textFile.GetErrorLine(), 0, "GetErrorLine() of a new TextFile is 0");
        textFile.SetText(Note);
        Expect(textFile.HasText(), "HasText() after SetText()");
        ExpectEqual(textFile.GetText(), Note, "GetText() returns the set text");
        string path = Root + "note.txt";
        ExpectEqual(textFile.Save(path), Error.Ok, "TextFile Save() to .txt");
        var loaded = new TextFile();
        ExpectEqual(loaded.Load(path), Error.Ok, "TextFile Load() of the .txt");
        ExpectEqual(loaded.GetText(), Note, "Save() and Load() round trip the text");
    }

    private void Cleanup()
    {
        foreach (string fileName in new[] { "settings.cfg", "settings.txt", "settings.tres", "note.txt" })
        {
            DirAccess.RemoveAbsolute(Root + fileName);
        }
    }
}
