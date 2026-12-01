using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.UserClassRowsCsharp;

/// <summary>Full API test of C# DataTableRows&lt;T&gt;: every format, pages, keys, enums, renamed columns, Resource rows.</summary>
public partial class Test : FeatureTest
{
    private static readonly string[] Formats = ["csv", "tsv", "json", "ini", "xml", "yaml", "toml", "gdtable", "sqlite"];

    private static List<Item> MakeItems()
    {
        var items = new List<Item>();
        for (int i = 0; i < 25; i++)
        {
            items.Add(new Item
            {
                Id = i + 1,
                Name = $"Item {i + 1}",
                Description = "Text, with comma",
                ItemLevel = i,
                BuyPrice = 10 * i,
                SellPrice = 5 * i,
                RequiredLevel = i / 5,
                ItemType = (ItemType)(i % 3),
                Rarity = (Rarity)(i % 4),
                MaxStackSize = 1 + i,
                Weight = i + 0.5,
                Tradable = i % 2 == 0,
            });
        }
        return items;
    }

    protected override Task RunTests()
    {
        foreach (string format in Formats)
        {
            TestFormat(format);
        }
        TestPages();
        TestKey();
        TestMissingFile();
        TestRenamedColumn();
        TestMissingColumn();
        TestResourceRows();
        return Task.CompletedTask;
    }

    private static string TempPath(string name) => "user://rows_test_" + name;

    private static void Remove(string path)
    {
        DirAccess.RemoveAbsolute(ProjectSettings.GlobalizePath(path));
    }

    private void TestFormat(string format)
    {
        string path = TempPath("items." + format);
        List<Item> items = MakeItems();
        ExpectEqual(DataTableRows<Item>.SaveAll(items, path), Error.Ok, format + ": save");
        List<Item> loaded = DataTableRows<Item>.LoadAll(path);
        Expect(loaded != null, format + ": load");
        if (loaded != null)
        {
            ExpectEqual(loaded.Count, 25, format + ": row count");
            Item item = loaded[7];
            ExpectEqual(item.Id, 8L, format + ": Id");
            ExpectEqual(item.Name, "Item 8", format + ": renamed column item_name");
            ExpectEqual(item.ItemLevel, 7, format + ": property");
            ExpectEqual(item.BuyPrice, 70, format + ": BuyPrice");
            ExpectEqual(item.ItemType, ItemType.Armor, format + ": enum by name");
            ExpectEqual(item.Rarity, Rarity.Epic, format + ": second enum");
            ExpectEqual(item.MaxStackSize, 8, format + ": MaxStackSize");
            ExpectEqual(item.Weight, 7.5, format + ": double");
            ExpectEqual(item.Tradable, false, format + ": bool");
            ExpectEqual(loaded[0].Tradable, true, format + ": bool true");
        }
        Item[] array = DataTableRows<Item>.LoadArray(path);
        ExpectEqual(array?.Length ?? -1, 25, format + ": array");
        Remove(path);
    }

    private void TestPages()
    {
        string path = TempPath("pages.csv");
        DataTableRows<Item>.SaveAll(MakeItems(), path);
        using DataTableRows<Item> rows = DataTableRows<Item>.Open(path);
        ExpectEqual(rows.RowCount, 25, "row count of the file");
        ExpectEqual(rows.ReadPage(10).Count, 10, "first page");
        ExpectEqual(rows.Position, 10, "position after a page");
        ExpectEqual(rows.ReadPage(10)[0].Id, 11L, "second page starts at row 11");
        Expect(!rows.IsEof, "not at the end");
        ExpectEqual(rows.ReadPage(10).Count, 5, "last page is short");
        Expect(rows.IsEof, "at the end");
        ExpectEqual(rows.ReadPage(10).Count, 0, "no page after the end");
        rows.Position = 3;
        ExpectEqual(rows.ReadPage(1)[0].Id, 4L, "position can be set");
        Remove(path);
    }

    private void TestKey()
    {
        string path = TempPath("key.json");
        DataTableRows<Item>.SaveAll(MakeItems(), path);
        using DataTableRows<Item> rows = DataTableRows<Item>.Open(path);
        Item item = rows.GetByKey(12);
        ExpectEqual(item?.Name, "Item 12", "row by key");
        Expect(rows.GetByKey(999) == null, "no row for an unknown key");
        Remove(path);
    }

    private void TestMissingFile()
    {
        Expect(DataTableRows<Item>.Open("user://does_not_exist.csv") == null, "a missing file gives null");
    }

    private void TestRenamedColumn()
    {
        string path = TempPath("renamed.csv");
        using (FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("ID,ITEM_NAME,itemtype,rarity\n7,Spear,potion,RARE\n8,Cloak,2,1\n");
        }
        List<Item> loaded = DataTableRows<Item>.LoadAll(path);
        ExpectEqual(loaded[0].Id, 7L, "column names match ignoring case");
        ExpectEqual(loaded[0].Name, "Spear", "the renamed column matches ignoring case");
        ExpectEqual(loaded[0].ItemType, ItemType.Potion, "enum name matches ignoring case");
        ExpectEqual(loaded[0].Rarity, Rarity.Rare, "enum name in capitals");
        ExpectEqual(loaded[1].ItemType, ItemType.Potion, "enum as a number");
        ExpectEqual(loaded[1].Rarity, Rarity.Uncommon, "second enum as a number");
        Remove(path);
    }

    private void TestMissingColumn()
    {
        string path = TempPath("missing.csv");
        using (FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("Id,Extra\n1,x\n");
        }
        List<Item> loaded = DataTableRows<Item>.LoadAll(path);
        ExpectEqual(loaded.Count, 1, "a file with other columns loads");
        ExpectEqual(loaded[0].MaxStackSize, 1, "a missing column keeps the constructor value");
        Remove(path);
    }

    private void TestResourceRows()
    {
        string path = TempPath("resources.json");
        var items = new List<ItemResource>
        {
            new() { Id = 1, Name = "A", Rarity = Rarity.Epic },
            new() { Id = 2, Name = "B", Rarity = Rarity.Common },
        };
        ExpectEqual(DataTableRows<ItemResource>.SaveAll(items, path), Error.Ok, "save Resource rows");
        List<ItemResource> loaded = DataTableRows<ItemResource>.LoadAll(path);
        ExpectEqual(loaded.Count, 2, "Resource rows load");
        ExpectEqual(loaded[0].Rarity, Rarity.Epic, "enum of a Resource");
        ExpectEqual(loaded[1].Name, "B", "string of a Resource");
        Remove(path);
    }
}
