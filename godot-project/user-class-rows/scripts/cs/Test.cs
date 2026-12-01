using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.UserClassRows;

/// <summary>Full API test of typed rows: DataTable.LoadArray() into your own classes and DataTableArrayIndex. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private static readonly string[] Formats = { "json", "csv", "ini", "xml", "yaml", "toml", "gdtable" };

    protected override Task RunTests()
    {
        TestFormats();
        TestEnumNames();
        TestSetter();
        TestSetOverride();
        TestColumns();
        TestKeys();
        TestErrors();
        return Task.CompletedTask;
    }

    private static Array<ShopItemCs> MakeItems()
    {
        var items = new Array<ShopItemCs>();
        string[] names = { "Sword", "Plate", "Elixir" };
        for (int number = 1; number <= 3; number++)
        {
            var item = new ShopItemCs();
            item.Id = number;
            item.ItemName = names[number - 1];
            item.Description = "A, \"quoted\" item";
            item.ItemLevel = number * 2;
            item.BuyPrice = 100 + number;
            item.SellPrice = 50 + number;
            item.RequiredLevel = number;
            item.ItemType = (ShopItemCs.ItemTypeKind)(number - 1);
            item.Rarity = (ShopItemCs.RarityKind)number;
            item.MaxStackSize = 99;
            item.Tradable = number % 2 == 1;
            item.Weight = 1.25 * number;
            items.Add(item);
        }
        return items;
    }

    private static void WriteText(string path, string text)
    {
        using var file = FileAccess.Open(path, FileAccess.ModeFlags.Write);
        file.StoreString(text);
    }

    private void TestFormats()
    {
        var items = MakeItems();
        foreach (string format in Formats)
        {
            string path = "user://user_class_rows_cs." + format;
            ExpectEqual(DataTable.SaveArray(items, path), Error.Ok, $"{format}: SaveArray");
            var loaded = new Array<ShopItemCs>();
            ExpectEqual(DataTable.LoadArray(path, loaded), Error.Ok, $"{format}: LoadArray");
            ExpectEqual(loaded.Count, 3, $"{format}: row count");
            for (int i = 0; i < loaded.Count; i++)
            {
                ExpectEqual(loaded[i].Id, items[i].Id, $"{format}: Id of row {i}");
                ExpectEqual(loaded[i].ItemName, items[i].ItemName, $"{format}: ItemName of row {i}");
                ExpectEqual(loaded[i].Description, items[i].Description, $"{format}: Description of row {i}");
                ExpectEqual(loaded[i].ItemLevel, items[i].ItemLevel, $"{format}: ItemLevel of row {i}");
                ExpectEqual(loaded[i].BuyPrice, items[i].BuyPrice, $"{format}: BuyPrice of row {i}");
                ExpectEqual(loaded[i].SellPrice, items[i].SellPrice, $"{format}: SellPrice of row {i}");
                ExpectEqual(loaded[i].RequiredLevel, items[i].RequiredLevel, $"{format}: RequiredLevel of row {i}");
                ExpectEqual(loaded[i].ItemType, items[i].ItemType, $"{format}: ItemType of row {i}");
                ExpectEqual(loaded[i].Rarity, items[i].Rarity, $"{format}: Rarity of row {i}");
                ExpectEqual(loaded[i].MaxStackSize, items[i].MaxStackSize, $"{format}: MaxStackSize of row {i}");
                ExpectEqual(loaded[i].Tradable, items[i].Tradable, $"{format}: Tradable of row {i}");
                ExpectEqual(loaded[i].Weight, items[i].Weight, $"{format}: Weight of row {i}");
            }
            DirAccess.RemoveAbsolute(path);
        }
    }

    private void TestEnumNames()
    {
        string path = "user://user_class_rows_cs_enums.csv";
        WriteText(path, "Id,ItemType,Rarity\n1,ARMOR,rare\n2,potion,Epic\n3,2,3\n");
        var loaded = new Array<ShopItemCs>();
        ExpectEqual(DataTable.LoadArray(path, loaded), Error.Ok, "enums: LoadArray");
        ExpectEqual(loaded[0].ItemType, ShopItemCs.ItemTypeKind.Armor, "enum by name in capitals");
        ExpectEqual(loaded[0].Rarity, ShopItemCs.RarityKind.Rare, "enum by name in lower case");
        ExpectEqual(loaded[1].ItemType, ShopItemCs.ItemTypeKind.Potion, "enum by name in lower case");
        ExpectEqual(loaded[1].Rarity, ShopItemCs.RarityKind.Epic, "enum by name in capitalized case");
        ExpectEqual(loaded[2].ItemType, ShopItemCs.ItemTypeKind.Potion, "enum by number");
        ExpectEqual(loaded[2].Rarity, ShopItemCs.RarityKind.Epic, "enum by number, second enum");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestSetter()
    {
        string path = "user://user_class_rows_cs_checked.csv";
        WriteText(path, "Level\n5\n500\n");
        var loaded = new Array<ShopItemCheckedCs>();
        var validation = new DataTableValidation();
        ExpectEqual(DataTable.LoadArray(path, loaded, null, validation), Error.Ok, "setter: LoadArray");
        ExpectEqual(loaded[0].Level, 5, "setter keeps a value in range");
        ExpectEqual(loaded[1].Level, 99, "setter limits the value");
        ExpectEqual(validation.GetIssueCount(), 0, "setter: an adjusted value is no issue");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestSetOverride()
    {
        string path = "user://user_class_rows_cs_dynamic.csv";
        WriteText(path, "stat_hp\n7\n9\n");
        var loaded = new Array<ShopItemDynamicCs>();
        ExpectEqual(DataTable.LoadArray(path, loaded), Error.Ok, "_Set: LoadArray");
        ExpectEqual(loaded.Count, 2, "_Set: row count");
        ExpectEqual((int)loaded[0].Stats["hp"], 7, "_Set() received the first cell");
        ExpectEqual((int)loaded[1].Stats["hp"], 9, "_Set() received the second cell");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestColumns()
    {
        string path = "user://user_class_rows_cs_columns.csv";
        WriteText(path, "Id,ItemName,Color\n7,Axe,red\n");
        var loaded = new Array<ShopItemCs>();
        var validation = new DataTableValidation();
        ExpectEqual(DataTable.LoadArray(path, loaded, null, validation), Error.Ok, "columns: LoadArray");
        ExpectEqual(loaded[0].Id, 7, "columns: Id");
        ExpectEqual(loaded[0].Weight, 0.5, "missing column keeps the default");
        int unknown = 0;
        int missing = 0;
        for (int i = 0; i < validation.GetIssueCount(); i++)
        {
            if (validation.GetIssueKind(i) == DataTableValidation.IssueKind.UnknownColumn)
            {
                unknown++;
            }
            if (validation.GetIssueKind(i) == DataTableValidation.IssueKind.MissingColumn)
            {
                missing++;
            }
        }
        ExpectEqual(unknown, 1, "one extra column in the validation");
        ExpectEqual(missing, 10, "ten missing columns in the validation");
        DirAccess.RemoveAbsolute(path);
    }

    private void TestKeys()
    {
        var items = MakeItems();
        var index = DataTableArrayIndex.Create(items, "Id");
        ExpectEqual(index.GetKeyColumn(), (StringName)"Id", "key column");
        ExpectEqual(((ShopItemCs)index.GetByKey(2)).ItemName, "Plate", "GetByKey with an int");
        ExpectEqual(((ShopItemCs)index.GetByKey("3")).ItemName, "Elixir", "GetByKey with text");
        Expect(index.GetByKey(9).Obj == null, "GetByKey of a missing key");
        ExpectEqual(index.HasKey(9), false, "HasKey of a missing key");
        items.Add(new ShopItemCs { Id = 9 });
        ExpectEqual(index.HasKey(9), true, "HasKey after the array grew");
        items[0].Id = 40;
        Expect(index.GetByKey(1).Obj == null, "GetByKey of the old key after the key changed");
        index.Rebuild();
        ExpectEqual(((ShopItemCs)index.GetByKey(40)).ItemName, "Sword", "GetByKey of the new key after Rebuild");
    }

    private void TestErrors()
    {
        var loaded = MakeItems();
        // Expected error: the file does not exist, the target stays as it is.
        Expect(DataTable.LoadArray("user://user_class_rows_cs_missing.csv", loaded) != Error.Ok, "missing file is an error");
        ExpectEqual(loaded.Count, 3, "target stays after an error");
    }
}
