using Godot;

namespace TruelyInteractive.RecordReadersAndWriters;

/// <summary>Minimal example of Record Readers And Writers: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        // Write a table record by record.
        var writer = JsonWriter.Open("user://items.json");
        for (int index = 0; index < 10000; index++)
        {
            var item = new Godot.Collections.Dictionary { { "Id", index }, { "Name", $"Item {index}" }, { "Level", index % 5 } };
            writer.WriteRecord(item);
        }
        writer.Close();
        // Read it record by record.
        var reader = JsonReader.Open("user://items.json");
        int cells = 0;
        while (!reader.IsEof())
        {
            var record = reader.ReadRecord();
            cells += record.Count;
        }
        GD.Print("Cells read: ", cells);
        // Stop early: the rest of the file is never read.
        reader.SeekRecord(0);
        while (!reader.IsEof())
        {
            var record = reader.ReadRecord();
            if (record["Name"].AsString() == "Item 9")
            {
                break;
            }
        }
        GD.Print("Stopped at record: ", reader.GetRecordIndex());
        // One page of 50 records, starting at record 5000.
        reader.SeekRecord(5000);
        var page = reader.ReadRecords(50);
        GD.Print("Page: ", page.Count, " records, first ", page[0].AsGodotDictionary()["Name"]);
        // Count the records (one scan of the file).
        GD.Print("Total: ", reader.CountRecords());
        // Close the reader: the file is free again.
        reader.Close();
        // Write to memory.
        var memory = CsvWriter.OpenBuffer();
        memory.WriteRecord(new Godot.Collections.Dictionary { { "Id", 1 }, { "Name", "Sword" } });
        memory.Close();
        GD.Print(memory.GetText());
        // Atomic save: an error keeps the old file.
        var keyed = JsonWriter.Open("user://items.json");
        keyed.SetKeyColumn("Id");
        keyed.WriteRecord(new Godot.Collections.Dictionary { { "Id", "a" }, { "Name", "New" } });
        var error = keyed.WriteRecord(new Godot.Collections.Dictionary { { "Id", "a" }, { "Name", "Again" } });
        GD.Print("Repeated key: ", error, ", old file kept: ", JsonReader.Open("user://items.json").CountRecords());
        // Clean up.
        DirAccess.RemoveAbsolute("user://items.json");
        GetTree().Quit();
    }
}
