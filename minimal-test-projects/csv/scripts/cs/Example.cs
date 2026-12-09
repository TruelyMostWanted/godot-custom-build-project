using System.Collections.Generic;
using System.Linq;
using Godot;

namespace TruelyInteractive.CsvFormat;

/// <summary>Minimal example of CSV: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
/// <remarks>CsvItem and CsvItemTable are the GDScript classes of csv/scripts/gd (renamed copies of Item and ItemTable of text-serialization, so the class names stay unique in minimal-test-projects/).</remarks>
public partial class Example : Node
{
    public List<Godot.Collections.Dictionary> Units { get; } = [];

    public override void _Ready()
    {
        // Using the API (the guide calls this CSV "units"; here "table", as in the next snippet).
        // new Csv() and Load(path) instead of GD.Load(): the engine prints a false "Resource file not found" for a Keep File CSV.
        var table = new Csv();
        table.Load("res://csv/resources/units.csv");
        int hp = table.FindColumn("hp");
        for (int row = 0; row < table.GetRowCount(); row++)
            GD.Print(table.GetCell(row, 0), ": ", table.GetCell(row, hp).ToInt(), " hp");
        GD.Print(table.GetRowValues(1));
        var schema = GD.Load<DataTableSchema>("res://csv/resources/units_schema.tres");
        Godot.Collections.Dictionary archer = table.GetTypedRow(1, schema);
        GD.Print((int)archer["hp"] + 10);

        // Add and remove columns.
        var roster = new Csv();
        roster.Parse("name,hp\narcher,60\nknight,120\n");
        roster.InsertColumn(1, "class", "melee");
        roster.SetCell(0, 1, "ranger");
        GD.Print(roster.EncodeToText()); // Prints "name,class,hp\narcher,ranger,60\nknight,melee,120\n"
        roster.RemoveColumn(roster.FindColumn("hp"));
        GD.Print(string.Join(", ", roster.Header)); // Prints "name, class"
        var players = new Csv();
        players.InsertColumn(0, "id");
        players.InsertColumn(1, "name");
        players.AppendRow(new[] { "1", "Ann" });
        players.Save("user://players.csv");

        // A unit roster with checked data (print instead of PushWarning: the C# warning trace contains "error", which fails the runner)
        DataTableValidation check = table.Validate(schema);
        var badRows = check.GetInvalidRows();
        for (int i = 0; i < check.GetIssueCount(); i++)
            GD.Print($"units.csv row {check.GetIssueRow(i) + 1}: {check.GetIssueMessage(i)}");
        for (int row = 0; row < table.GetRowCount(); row++)
        {
            if (!badRows.Contains(row))
                Units.Add(table.GetTypedRow(row, schema));
        }
        GD.Print(Units.Count, " units");

        // Translation CSVs in the dock
        var ui = new Csv();
        ui.Load("res://csv/resources/ui.csv");
        DataTableValidation translationCheck = ui.ValidateTranslation();
        for (int i = 0; i < translationCheck.GetIssueCount(); i++)
        {
            if (translationCheck.GetIssueKind(i) == DataTableValidation.IssueKind.EmptyRequired)
                GD.Print("Missing ", translationCheck.GetIssueColumnName(i), " in row ", translationCheck.GetIssueRow(i));
        }

        // Save your own resource as CSV
        var itemScript = GD.Load<GDScript>("res://csv/scripts/gd/item.gd");
        var sword = (Resource)itemScript.New();
        sword.Set("name", "Sword");
        var tableScript = GD.Load<GDScript>("res://csv/scripts/gd/item_table.gd");
        var items = (Resource)tableScript.New();
        var entries = items.Get("entries").AsGodotArray();
        entries.Add(sword);
        if (ResourceTextSerializer.CanSerialize(items, ResourceTextSerializer.Format.Csv))
            ResourceSaver.Save(items, "user://items.csv");
        var loaded = ResourceLoader.Load("user://items.csv", "CsvItemTable");
        var loadedEntries = loaded.Get("entries").AsGodotArray();
        GD.Print(loadedEntries[0].As<Resource>().Get("name"));
        // Reading a big file row by row
        var file = FileAccess.Open("user://big.csv", FileAccess.ModeFlags.Write);
        file.StoreString("name,level\nplayer0,0\nplayer1,1\nplayer2,2\n");
        file.Close();
        var reader = CsvReader.Open("user://big.csv");
        GD.Print(reader.GetHeader());
        GD.Print(reader.ReadRow());
        GD.Print(reader.ReadRecord());
        GD.Print(reader.CountRecords());
        reader.SeekRecord(2);
        GD.Print(reader.ReadRows(1));
        reader.Close();
        GetTree().Quit();
    }
}
