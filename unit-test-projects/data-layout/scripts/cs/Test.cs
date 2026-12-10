using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DataLayout;

/// <summary>Full API test of Data Layout: DataLayout, DataLayoutColumn and Command.parameters. Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private GDScript _itemScript;

    protected override Task RunTests()
    {
        _itemScript = GD.Load<GDScript>("res://scripts/gd/Item.gd");
        TestCreateFromClass();
        TestCreateFromRecord();
        TestFindAndGetColumn();
        TestConvertValues();
        TestColumn();
        TestResourcePathKind();
        TestCommandParameters();
        return Task.CompletedTask;
    }

    private void TestCreateFromClass()
    {
        var layout = Godot.DataLayout.CreateFromClass(_itemScript);
        ExpectEqual(layout.Columns.Count, 3, "CreateFromClass has one column per stored variable");
        ExpectEqual((string)layout.Columns[0].Name, "id", "the first column is id");
        ExpectEqual(layout.Columns[0].ValueType, Variant.Type.Int, "id is an int");
        var options = new DataMapperOptions { Selection = new PropertySelection { Properties = ["id"] } };
        ExpectEqual(Godot.DataLayout.CreateFromClass(_itemScript, options).Columns.Count, 1, "the selection picks the columns");
        ExpectEqual(Godot.DataLayout.CreateFromArray([]).Columns.Count, 0, "an empty untyped array gives an empty layout");
        var records = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["a"] = 1 } };
        ExpectEqual(Godot.DataLayout.CreateFromArray(records).Columns.Count, 1, "CreateFromArray takes the first element");
    }

    private void TestCreateFromRecord()
    {
        var record = new Godot.Collections.Dictionary { ["a"] = "12", ["b"] = "1.5", ["c"] = "true", ["d"] = "007", ["e"] = "text" };
        var layout = Godot.DataLayout.CreateFromRecord(record);
        ExpectEqual(layout.GetColumn("a").ValueType, Variant.Type.Int, "12 is an int");
        ExpectEqual(layout.GetColumn("b").ValueType, Variant.Type.Float, "1.5 is a float");
        ExpectEqual(layout.GetColumn("c").ValueType, Variant.Type.Bool, "true is a bool");
        ExpectEqual(layout.GetColumn("d").ValueType, Variant.Type.String, "a leading zero stays a String");
        ExpectEqual(layout.GetColumn("e").ValueType, Variant.Type.String, "text is a String");
    }

    private void TestFindAndGetColumn()
    {
        var layout = Godot.DataLayout.CreateFromClass(_itemScript);
        ExpectEqual(layout.FindColumn("label"), 1, "FindColumn by name");
        ExpectEqual(layout.FindColumn("Label"), 1, "FindColumn in another name case");
        ExpectEqual(layout.FindColumn("missing"), -1, "FindColumn returns -1");
        Expect(layout.GetColumn("missing") == null, "GetColumn returns null");
        ExpectEqual((string)layout.GetColumn("id").Name, "id", "GetColumn returns the column");
    }

    private void TestConvertValues()
    {
        var layout = Godot.DataLayout.CreateFromClass(_itemScript);
        var record = new Godot.Collections.Dictionary { ["id"] = "5", ["label"] = "axe" };
        var result = layout.ConvertValues(record);
        Expect(result.IsOk(), "ConvertValues is ok");
        ExpectEqual((long)result.GetValue().AsGodotDictionary()["id"], 5L, "the text is typed to int");
        var rows = new Godot.Collections.Array { new Godot.Collections.Dictionary { ["id"] = "1" }, new Godot.Collections.Dictionary { ["id"] = "x" } };
        var converted = layout.ConvertValues(rows);
        Expect(converted.IsOk(), "a cell that does not convert is not an error");
        ExpectEqual(converted.GetWarnings().Length, 1, "a bad cell adds a warning");
        Expect(!layout.ConvertValues(5).IsOk(), "ConvertValues fails on a non record");
    }

    private void TestColumn()
    {
        var column = new DataLayoutColumn
        {
            Name = "rarity",
            ValueType = Variant.Type.Int,
            Kind = DataLayoutColumn.ColumnKind.Enum,
            EnumNames = ["COMMON", "RARE"],
            ObjectClass = "Texture2D",
        };
        ExpectEqual(column.Kind, DataLayoutColumn.ColumnKind.Enum, "Kind getter");
        ExpectEqual(column.EnumNames.Length, 2, "EnumNames getter");
        ExpectEqual((string)column.ObjectClass, "Texture2D", "ObjectClass getter");
        var info = column.GetPropertyInfo();
        ExpectEqual((string)info["name"], "rarity", "property info name");
        ExpectEqual((int)info["hint"], (int)PropertyHint.Enum, "property info hint");
        ExpectEqual((int)DataLayoutColumn.ColumnKind.None, 0, "Kind None");
        ExpectEqual((int)DataLayoutColumn.ColumnKind.Flags, 2, "Kind Flags");
        ExpectEqual((int)DataLayoutColumn.ColumnKind.ResourcePath, 3, "Kind ResourcePath");
        ExpectEqual((int)DataLayoutColumn.ColumnKind.NodePath, 4, "Kind NodePath");
    }

    private void TestResourcePathKind()
    {
        var layout = Godot.DataLayout.CreateFromClass(GD.Load<GDScript>("res://scripts/gd/PathItem.gd"));
        ExpectEqual(layout.Columns.Count, 4, "CreateFromClass reads the four variables of DlPaths");
        var icon = layout.GetColumn("icon");
        ExpectEqual(icon.Kind, DataLayoutColumn.ColumnKind.ResourcePath, "an engine resource class is stored as its path");
        ExpectEqual(icon.ValueType, Variant.Type.Object, "the value type of a resource column is Object");
        ExpectEqual((string)icon.ObjectClass, "Texture2D", "the class of the resource column");
        ExpectEqual(layout.GetColumn("icon_file").Kind, DataLayoutColumn.ColumnKind.ResourcePath, "a String with a file hint is a resource path");
        ExpectEqual(layout.GetColumn("plain").Kind, DataLayoutColumn.ColumnKind.None, "a plain Resource has no path kind");
        ExpectEqual(layout.GetColumn("inner").Kind, DataLayoutColumn.ColumnKind.None, "a script class is a record inside the record");
        var info = icon.GetPropertyInfo();
        ExpectEqual((int)info["hint"], (int)PropertyHint.ResourceType, "the property info of a resource path has the resource hint");
        ExpectEqual((string)info["hint_string"], "Texture2D", "the hint string is the class");
        ExpectEqual((int)layout.GetColumn("icon_file").GetPropertyInfo()["hint"], (int)PropertyHint.File, "a String path has the file hint");
        var column = new DataLayoutColumn { Name = "any", ValueType = Variant.Type.Object, Kind = DataLayoutColumn.ColumnKind.ResourcePath };
        ExpectEqual((string)column.GetPropertyInfo()["hint_string"], "Resource", "no class means Resource");
    }

    private void TestCommandParameters()
    {
        var amount = new DataLayoutColumn { Name = "ItemAmount", ValueType = Variant.Type.Int };
        var layout = new Godot.DataLayout { Columns = [amount] };
        var command = new Command { Domain = "item", Name = "add", Parameters = layout };
        ExpectEqual(command.GetUsage(), "/item add <ItemAmount: int>", "a parameter without a default is required");
        command.DefaultValues = [1];
        ExpectEqual(command.DefaultValues.Count, 1, "DefaultValues getter");
        ExpectEqual(command.GetUsage(), "/item add [ItemAmount: int = 1]", "a parameter with a default is optional");
    }
}
