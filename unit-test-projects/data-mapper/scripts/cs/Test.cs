using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DataMapper;

/// <summary>Full API test of Data Mapper: DataMapper, DataMapperOptions, DataResult, PropertySelection. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private GDScript _itemScript;

    protected override Task RunTests()
    {
        _itemScript = GD.Load<GDScript>("res://scripts/gd/Item.gd");
        TestToValues();
        TestFromValues();
        TestFromValuesInto();
        TestTryCalls();
        TestOptions();
        TestSelection();
        TestConverters();
        TestTables();
        TestParts();
        TestListText();
        TestDataResult();
        return Task.CompletedTask;
    }

    private GodotObject MakeItem(long id)
    {
        var item = (GodotObject)_itemScript.New();
        item.Set("id", id);
        item.Set("rarity", 1);
        return item;
    }

    private void TestToValues()
    {
        var values = Godot.DataMapper.ToValues(MakeItem(3)).AsGodotDictionary();
        ExpectEqual((long)values["id"], 3L, "ToValues writes id");
        ExpectEqual((string)values["label"], "torch", "ToValues writes default values too");
        ExpectEqual((string)values["rarity"], "rare", "ToValues writes the enum name (lower case, model #828)");
        ExpectEqual((string)values["tint"], "#ff8000ff", "ToValues writes the color as hex");
        Expect(!values.ContainsKey("resource_name"), "ToValues does not map resource_name");
        var list = new Godot.Collections.Array { MakeItem(1), MakeItem(2) };
        var listValues = Godot.DataMapper.ToValues(list).AsGodotArray();
        ExpectEqual(listValues.Count, 2, "ToValues maps an array");
    }

    private void TestFromValues()
    {
        var record = new Godot.Collections.Dictionary { ["id"] = 7, ["rarity"] = "RARE" };
        var item = Godot.DataMapper.FromValues(record, _itemScript).AsGodotObject();
        ExpectEqual((long)item.Get("id"), 7L, "FromValues sets id");
        ExpectEqual((long)item.Get("rarity"), 1L, "FromValues reads the enum name");
        var number = Godot.DataMapper.FromValues("120", (int)Variant.Type.Int);
        ExpectEqual((long)number, 120L, "FromValues reads text as int");
        var same = Godot.DataMapper.FromValues(record, default).AsGodotDictionary();
        ExpectEqual(same.Count, 2, "FromValues with null type returns the values");
    }

    private void TestFromValuesInto()
    {
        var entries = new Godot.Collections.Array();
        var records = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["id"] = 1 }, new Godot.Collections.Dictionary { ["id"] = 2 } };
        var err = Godot.DataMapper.FromValuesInto(records, entries);
        ExpectEqual(err, Error.Ok, "FromValuesInto returns OK");
        var result = Godot.DataMapper.TryFromValuesInto(records, entries);
        Expect(result.IsOk(), "TryFromValuesInto is ok");
    }

    private void TestTryCalls()
    {
        var ok = Godot.DataMapper.TryToValues(MakeItem(1));
        Expect(ok.IsOk(), "TryToValues is ok");
        ExpectEqual((long)ok.GetValue().AsGodotDictionary()["id"], 1L, "TryToValues carries the value");
        var bad = new Godot.Collections.Dictionary { ["id"] = "abc" };
        var failed = Godot.DataMapper.TryFromValues(bad, _itemScript);
        Expect(!failed.IsOk(), "TryFromValues fails on a bad value");
        ExpectEqual(failed.GetErrorVariable(), "id", "the error names the variable");
        Expect(failed.GetValue().VariantType == Variant.Type.Nil, "the value is null after an error");
    }

    private void TestOptions()
    {
        var options = new DataMapperOptions
        {
            EnumForm = DataMapperOptions.EnumStyle.Number,
            ColorForm = DataMapperOptions.ColorStyle.Parts,
            NameCase = DataMapperOptions.NameStyle.Pascal,
        };
        var values = Godot.DataMapper.ToValues(MakeItem(1), options).AsGodotDictionary();
        ExpectEqual((long)values["Rarity"], 1L, "EnumForm Number writes the number");
        ExpectEqual((double)((Godot.Collections.Dictionary)values["Tint"])["r"], 1.0, "ColorForm Parts writes r");
        options.NameCase = DataMapperOptions.NameStyle.Camel;
        Expect(Godot.DataMapper.ToValues(MakeItem(1), options).AsGodotDictionary().ContainsKey("id"), "NameCase Camel keeps id");
        options.NameCase = DataMapperOptions.NameStyle.AsDeclared;
        Expect(Godot.DataMapper.ToValues(MakeItem(1), options).AsGodotDictionary().ContainsKey("label"), "NameCase AsDeclared keeps label");
        options.NameCase = DataMapperOptions.NameStyle.Snake;
        ExpectEqual(options.NameCase, DataMapperOptions.NameStyle.Snake, "NameCase getter");
        Expect(DataMapperOptions.CreateFromProjectSettings() != null, "CreateFromProjectSettings returns options");
    }

    private void TestSelection()
    {
        var selection = new PropertySelection();
        Expect(selection.IsEmpty(), "a new selection is empty");
        selection.Properties = ["id"];
        Expect(!selection.IsEmpty(), "a selection with a property is not empty");
        selection.Classes = ["DmItem"];
        ExpectEqual(selection.Classes.Length, 1, "Classes getter");
        var options = new DataMapperOptions { Selection = selection };
        var values = Godot.DataMapper.ToValues(MakeItem(4), options).AsGodotDictionary();
        ExpectEqual(values.Count, 1, "only the selected variable is taken");
    }

    private Variant ConvertTo(GodotObject item) => "item:" + (long)item.Get("id");

    private GodotObject ConvertFrom(Variant values) => MakeItem(long.Parse(values.AsString().Split(':')[1]));

    private void TestConverters()
    {
        Expect(!Godot.DataMapper.HasConverter(_itemScript), "no converter at first");
        Godot.DataMapper.RegisterConverter(_itemScript, Callable.From<GodotObject, Variant>(ConvertTo), Callable.From<Variant, GodotObject>(ConvertFrom));
        Expect(Godot.DataMapper.HasConverter(_itemScript), "HasConverter after register");
        ExpectEqual((string)Godot.DataMapper.ToValues(MakeItem(9)), "item:9", "the converter writes");
        var item = Godot.DataMapper.FromValues("item:9", _itemScript).AsGodotObject();
        ExpectEqual((long)item.Get("id"), 9L, "the converter reads");
        Expect(Godot.DataMapper.UnregisterConverter(_itemScript), "UnregisterConverter returns true");
        Expect(!Godot.DataMapper.UnregisterConverter(_itemScript), "UnregisterConverter returns false the second time");
    }

    private void TestTables()
    {
        var tags = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["name"] = "a" }, new Godot.Collections.Dictionary { ["name"] = "b" } };
        var records = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["id"] = 1, ["tags"] = tags } };
        var tables = Godot.DataMapper.ValuesToTables(records, "items");
        Expect(tables.ContainsKey("items"), "ValuesToTables has the main table");
        Expect(tables.ContainsKey("items.tags"), "ValuesToTables has the inner table");
        ExpectEqual(((Godot.Collections.Array)tables["items.tags"]).Count, 2, "inner table has 2 rows");
        var back = Godot.DataMapper.TablesToValues(tables, "items").AsGodotArray();
        ExpectEqual(back.Count, 1, "TablesToValues restores the records");
    }

    private void TestParts()
    {
        var size = Godot.DataMapper.ToValues(new Vector2I(3, 4)).AsGodotDictionary();
        ExpectEqual(size.Count, 2, "a Vector2I is a record of 2 parts");
        ExpectEqual((long)size["x"], 3L, "the part x");
        ExpectEqual((long)size["y"], 4L, "the part y");
        var rect = Godot.DataMapper.ToValues(new Rect2(1, 2, 3, 4)).AsGodotDictionary();
        Expect(rect["position"].AsGodotDictionary().ContainsKey("x"), "a Rect2 has a position record");
        ExpectEqual((double)rect["size"].AsGodotDictionary()["y"], 4.0, "the size record has y");
        ExpectEqual(Godot.DataMapper.FromValues(rect, (int)Variant.Type.Rect2).AsRect2(), new Rect2(1, 2, 3, 4), "a Rect2 reads back from its record");
        var transform = new Transform3D(new Basis(new Vector3(1, 2, 3), new Vector3(4, 5, 6), new Vector3(7, 8, 9)), new Vector3(10, 11, 12));
        var back = Godot.DataMapper.FromValues(Godot.DataMapper.ToValues(transform), (int)Variant.Type.Transform3D).AsTransform3D();
        Expect(back.IsEqualApprox(transform), "a Transform3D reads back from its record");
        var list = new Godot.Collections.Array { 5, 6 };
        ExpectEqual(Godot.DataMapper.FromValues(list, (int)Variant.Type.Vector2I).AsVector2I(), new Vector2I(5, 6), "a Vector2I reads back from a list");
    }

    private void TestListText()
    {
        var item = Godot.DataMapper.FromValues(new Godot.Collections.Dictionary { ["tags"] = "x,\"y,z\"" }, _itemScript).AsGodotObject();
        var tags = (string[])item.Get("tags");
        ExpectEqual(tags.Length, 2, "a text with a quoted comma is split into a list");
        ExpectEqual(tags[1], "y,z", "the quoted element keeps its comma");
        var empty = Godot.DataMapper.FromValues(new Godot.Collections.Dictionary { ["tags"] = "" }, _itemScript).AsGodotObject();
        ExpectEqual(((string[])empty.Get("tags")).Length, 0, "an empty text is an empty list");
        var spaced = Godot.DataMapper.FromValues(new Godot.Collections.Dictionary { ["tags"] = "1, 2,3" }, _itemScript).AsGodotObject();
        ExpectEqual(((string[])spaced.Get("tags")).Length, 3, "three elements, spaces around a comma are dropped");
        var written = Godot.DataMapper.ToValues(item).AsGodotDictionary();
        ExpectEqual(written["tags"].AsGodotArray().Count, 2, "ToValues writes a list, not a text");
    }

    private void TestDataResult()
    {
        var warnings = new[] { "w1" };
        var result = DataResult.Create(5, Error.InvalidData, "bad", 3, 4, "id", warnings);
        Expect(!result.IsOk(), "IsOk is false");
        ExpectEqual(result.GetError(), Error.InvalidData, "GetError");
        ExpectEqual(result.GetErrorMessage(), "bad", "GetErrorMessage");
        ExpectEqual(result.GetErrorLine(), 3, "GetErrorLine");
        ExpectEqual(result.GetErrorColumn(), 4, "GetErrorColumn");
        ExpectEqual(result.GetErrorVariable(), "id", "GetErrorVariable");
        ExpectEqual(result.GetWarnings().Length, 1, "GetWarnings");
        var good = DataResult.Create(5, Error.Ok);
        Expect(good.IsOk(), "an OK result is ok");
        ExpectEqual((long)good.GetValue(), 5L, "GetValue of an OK result");
    }
}
