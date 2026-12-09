using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.UserClassRowsCsharp;

/// <summary>Full API test of C# DataTableRows&lt;T&gt;: every format, pages, keys, enums, renamed columns, Resource rows.</summary>
public abstract partial class TestCsharp : FeatureTest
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

    protected Task RunCsharpTests()
    {
        foreach (string format in Formats)
        {
            TestFormat(format);
        }
        TestPages();
        TestKey();
        TestRenamedColumn();
        TestMissingColumn();
        TestAbsentCell();
        TestEmpty();
        TestInheritance();
        TestNoKey();
        TestDisposed();
        TestTypeMismatch();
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
        ExpectEqual(DataTableRows.SaveAll<Item>(items, path), Error.Ok, format + ": save");
        List<Item> loaded = DataTableRows.LoadAll<Item>(path);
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
        Item[] array = DataTableRows.LoadArray<Item>(path);
        ExpectEqual(array?.Length ?? -1, 25, format + ": array");
        Remove(path);
    }

    private void TestPages()
    {
        string path = TempPath("pages.csv");
        DataTableRows.SaveAll<Item>(MakeItems(), path);
        using DataTableRows<Item> rows = DataTableRows.Open<Item>(path);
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
        rows.Position = -5;
        ExpectEqual(rows.Position, 0, "position below 0 clamps to 0");
        rows.Position = 999;
        ExpectEqual(rows.Position, 25, "position above the row count clamps to the row count");
        Expect(rows.IsEof, "at the end after the clamp");
        Remove(path);
    }

    private void TestKey()
    {
        string path = TempPath("key.json");
        DataTableRows.SaveAll<Item>(MakeItems(), path);
        using DataTableRows<Item> rows = DataTableRows.Open<Item>(path);
        Item item = rows.GetByKey(12);
        ExpectEqual(item?.Name, "Item 12", "row by key");
        Expect(rows.GetByKey(999) == null, "no row for an unknown key");
        Remove(path);
    }

    private void TestRenamedColumn()
    {
        string path = TempPath("renamed.csv");
        using (FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("ID,ITEM_NAME,itemtype,rarity\n7,Spear,potion,RARE\n8,Cloak,2,1\n");
        }
        List<Item> loaded = DataTableRows.LoadAll<Item>(path);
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
        List<Item> loaded = DataTableRows.LoadAll<Item>(path);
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
        ExpectEqual(DataTableRows.SaveAll<ItemResource>(items, path), Error.Ok, "save Resource rows");
        List<ItemResource> loaded = DataTableRows.LoadAll<ItemResource>(path);
        ExpectEqual(loaded.Count, 2, "Resource rows load");
        ExpectEqual(loaded[0].Rarity, Rarity.Epic, "enum of a Resource");
        ExpectEqual(loaded[1].Name, "B", "string of a Resource");
        Remove(path);
    }

    private void TestAbsentCell()
    {
        string path = TempPath("absent.json");
        using (FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("[{\"Id\":1,\"item_name\":\"A\",\"MaxStackSize\":5},{\"Id\":2}]");
        }
        List<Item> loaded = DataTableRows.LoadAll<Item>(path);
        ExpectEqual(loaded.Count, 2, "rows with absent cells load");
        ExpectEqual(loaded[1].Name, "", "an absent text cell gives the default of the type");
        ExpectEqual(loaded[1].MaxStackSize, 0, "an absent cell gives the default of its type, not the constructor value");
        ExpectEqual(loaded[0].MaxStackSize, 5, "a present cell keeps its value");
        Remove(path);
    }

    private void TestEmpty()
    {
        string path = TempPath("empty.csv");
        ExpectEqual(DataTableRows.SaveAll<Item>(new List<Item>(), path), Error.Ok, "save an empty list");
        List<Item> loaded = DataTableRows.LoadAll<Item>(path);
        ExpectEqual(loaded?.Count ?? -1, 0, "an empty list loads as no rows");
        using DataTableRows<Item> rows = DataTableRows.Open<Item>(path);
        ExpectEqual(rows.RowCount, 0, "row count of an empty file");
        Expect(rows.IsEof, "an empty file is at the end");
        ExpectEqual(rows.ReadPage(10).Count, 0, "no page of an empty file");
        using (FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("Id,item_name\n");
        }
        ExpectEqual(DataTableRows.LoadAll<Item>(path)?.Count ?? -1, 0, "a file with only a header has no rows");
        Remove(path);
    }

    private void TestInheritance()
    {
        string path = TempPath("weapons.json");
        var weapons = new List<Weapon>
        {
            new() { Id = 1, Name = "Sword", Damage = 7, Speed = 1.5 },
            new() { Id = 2, Name = "Axe", Damage = 9 },
        };
        ExpectEqual(DataTableRows.SaveAll<Weapon>(weapons, path), Error.Ok, "save rows with a base class");
        using DataTableRows<Weapon> rows = DataTableRows.Open<Weapon>(path);
        Weapon axe = rows.GetByKey(2);
        ExpectEqual(axe?.Name, "Axe", "a member of the base class is a column");
        ExpectEqual(axe?.Damage ?? -1, 9, "a member of the derived class is a column");
        ExpectEqual(axe?.Speed ?? -1.0, 1.0, "a double of the derived class");
        Remove(path);
    }

    private void TestNoKey()
    {
        string path = TempPath("nokey.csv");
        DataTableRows.SaveAll<NoKeyRow>(new List<NoKeyRow> { new() { Id = 1 } }, path);
        using DataTableRows<NoKeyRow> rows = DataTableRows.Open<NoKeyRow>(path);
        bool thrown = false;
        try
        {
            rows.GetByKey(1);
        }
        catch (System.InvalidOperationException)
        {
            thrown = true;
        }
        Expect(thrown, "GetByKey of a class without KeyColumn throws InvalidOperationException");
        Remove(path);
    }

    private void TestDisposed()
    {
        string path = TempPath("disposed.csv");
        DataTableRows.SaveAll<Item>(MakeItems(), path);
        DataTableRows<Item> rows = DataTableRows.Open<Item>(path);
        rows.Dispose();
        bool thrown = false;
        try
        {
            rows.GetByKey(1);
        }
        catch (System.ObjectDisposedException)
        {
            thrown = true;
        }
        Expect(thrown, "GetByKey after Dispose throws ObjectDisposedException");
        Remove(path);
    }

    private void TestTypeMismatch()
    {
        string path = TempPath("mismatch.json");
        using (FileAccess file = FileAccess.Open(path, FileAccess.ModeFlags.Write))
        {
            file.StoreString("[{\"Id\":1,\"BuyPrice\":2.75,\"SellPrice\":4},{\"Id\":2,\"BuyPrice\":3.0,\"SellPrice\":\"abc\"}]");
        }
        using DataTableRows<Item> rows = DataTableRows.Open<Item>(path);
        List<Item> loaded = rows.ReadPage(10);
        ExpectEqual(loaded[0].BuyPrice, 0, "a float with a fraction does not convert to an integer member and gives the default");
        ExpectEqual(loaded[1].BuyPrice, 3, "a whole float converts to an integer member");
        ExpectEqual(loaded[1].SellPrice, 0, "a cell that does not convert gives the default of the type");
        ExpectEqual(loaded[0].SellPrice, 4, "a valid cell of the same column converts");
        ExpectEqual(rows.Warnings.Count, 2, "one warning per column with cells that do not convert");
        Remove(path);
    }
}
