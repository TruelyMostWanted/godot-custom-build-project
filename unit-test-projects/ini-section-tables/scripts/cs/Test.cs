using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.IniSectionTables;

/// <summary>INI section tables (engine #728): every section prefix of an INI file is a table of its own. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string Root = "user://ini-section-tables/cs/";
    private const string Master = "[Audiobus.Master]\n; master volume\nvolume_db = 0.0\nmuted=false\n; end of master\n\n";
    private const string Commented = "; audio settings\n" + Master + "; the music bus\n[Audiobus.Music]\nvolume_db=-6.0\n; music is loud\nmuted=true\n\n; the window\n[Window]\n; size\nwidth=1280\n";
    private const string Audio = "; audio\n[Audiobus.Master]\nvolume_db=0.0\n\n[Audiobus.Music]\nvolume_db=-6.0\nmuted=true\n\n; the window\n[Window]\nwidth=1280\n";

    protected override Task RunTests()
    {
        DirAccess.MakeDirRecursiveAbsolute(Root);
        TestExample();
        TestTableNames();
        TestOneSection();
        TestList();
        TestWriteOneTable();
        TestSaveKeepsComments();
        DirAccess.RemoveAbsolute(Root + "audio.ini");
        DirAccess.RemoveAbsolute(Root + "items.ini");
        return Task.CompletedTask;
    }

    private static string WriteAudio()
    {
        string path = Root + "audio.ini";
        using var file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreString(Audio);
        return path;
    }

    private void TestExample()
    {
        string path = WriteAudio();
        var buses = new DataTable();
        buses.TableName = "Audiobus";
        ExpectEqual(buses.Load(path), Error.Ok, "Load() of the table Audiobus");
        ExpectEqual(buses.GetRowCount(), 2, "Audiobus has the rows Master and Music");
        ExpectEqual(buses.GetKeyColumn().ToString(), "Key", "the section names are the String key column");
        ExpectEqual(buses.GetValue("Music", "volume_db").AsDouble(), -6.0, "GetValue() by the section name");
        ExpectEqual(buses.GetValue("Music", "muted").AsBool(), true, "a bool cell");
    }

    private void TestTableNames()
    {
        string path = WriteAudio();
        string[] names = DataTable.GetFileTableNames(path);
        ExpectEqual(string.Join(",", names), "Audiobus,Window", "GetFileTableNames() in file order");
        var first = new DataTable();
        ExpectEqual(first.Load(path), Error.Ok, "Load() without TableName");
        ExpectEqual(first.TableName.ToString(), "Audiobus", "an empty TableName reads the first table");
        var unknown = new DataTable();
        unknown.TableName = "Nothing";
        ExpectEqual(unknown.Load(path), Error.Ok, "Load() of a name that is no table");
        ExpectEqual(unknown.TableName.ToString(), "Audiobus", "a name that is no table reads the first table, like SQLite");
    }

    private void TestOneSection()
    {
        string path = WriteAudio();
        var window = new DataTable();
        window.TableName = "Window";
        ExpectEqual(window.Load(path), Error.Ok, "Load() of the table Window");
        ExpectEqual(window.GetRowCount(), 1, "a section without a separator is one row");
        ExpectEqual(window.FindColumn("Key"), -1, "the one row has no key column");
        ExpectEqual(window.GetCell(0, window.FindColumn("width")).AsInt32(), 1280, "an int cell");
    }

    private void TestList()
    {
        string path = Root + "items.ini";
        using (var file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("[Items.0]\nname=\"Sword\"\n\n[Items.1]\nname=\"Shield\"\n");
        }
        DataTable items = DataTable.LoadTable(path);
        if (!Expect(items != null, "LoadTable() of a list"))
        {
            return;
        }
        ExpectEqual(items.TableName.ToString(), "Items", "the prefix is the table name");
        ExpectEqual(items.FindColumn("Key"), -1, "numbered sections have no key column");
        ExpectEqual(items.GetCell(1, items.FindColumn("name")).AsString(), "Shield", "the rows in their order");
    }

    private void TestWriteOneTable()
    {
        string path = WriteAudio();
        var buses = new DataTable();
        buses.TableName = "Audiobus";
        buses.Load(path);
        buses.SetCell(0, buses.FindColumn("volume_db"), -3.0);
        ExpectEqual(buses.Save(path), Error.Ok, "Save() of one table into the file");
        string text = FileAccess.GetFileAsString(path);
        Expect(text.StartsWith("; audio\n[Audiobus.Master]\n"), "the comment above the table stays");
        Expect(text.EndsWith("\n\n; the window\n[Window]\nwidth=1280\n"), "the other table and its comment stay");
        ExpectEqual(string.Join(",", DataTable.GetFileTableNames(path)), "Audiobus,Window", "both tables are still in the file");
        var again = new DataTable();
        again.TableName = "Audiobus";
        again.Load(path);
        ExpectEqual(again.GetValue("Master", "volume_db").AsDouble(), -3.0, "the written value reads back");
    }

    private void TestSaveKeepsComments()
    {
        string path = Root + "audio.ini";
        using (var file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString(Commented);
        }
        var buses = new DataTable();
        buses.TableName = "Audiobus";
        buses.Load(path);
        ExpectEqual(buses.Save(path), Error.Ok, "Save() without a change");
        ExpectEqual(FileAccess.GetFileAsString(path), Commented, "an unchanged table keeps the file byte for byte");
        buses.SetCell(1, buses.FindColumn("volume_db"), -3.0);
        buses.SetCell(1, buses.FindColumn("muted"), false);
        buses.Save(path);
        string expected = Commented.Replace("volume_db=-6.0", "volume_db=-3.0").Replace("muted=true", "muted=false");
        ExpectEqual(FileAccess.GetFileAsString(path), expected, "changed values change their lines only, the comments inside the table stay");
        buses.AddRow(new Godot.Collections.Dictionary { { "Key", "Sfx" }, { "volume_db", -1.0 } });
        buses.Save(path);
        expected = expected.Replace("muted=false\n\n; the window", "muted=false\n\n[Audiobus.Sfx]\nvolume_db=-1.0\n\n; the window");
        ExpectEqual(FileAccess.GetFileAsString(path), expected, "a new row adds its section only");
        buses.RemoveRows(0);
        buses.Save(path);
        expected = expected.Replace(Master, "");
        ExpectEqual(FileAccess.GetFileAsString(path), expected, "a removed row takes its section, the other comments stay");
    }
}
