using System.Linq;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;
using TruelyInteractive.Checks;

namespace TruelyInteractive.DataSchemas;

/// <summary>
/// Full API test of Data Schemas: every method, property and constant of DataTableSchema, DataTableColumn, DataTableValidation and
/// DataTableValidationOptions, Validate() of every text format, line numbers and big data. Same tests as scripts/gd/Test.gd.
/// items.csv has a header, valid rows, invalid rows and one quoted cell over two lines. Rows are 0-based data rows
/// (header excluded), lines are 1-based.
/// </summary>
public partial class Test : FeatureTest
{
    private const string Res = "res://data-schemas/resources/";
    private const string Units = "res://data-schemas/resources/units.csv";
    private const string UnitsSchema = "res://data-schemas/resources/units_schema.tres";
    private const int ManyRows = 100000;
    private const int JsonRecords = 3000;
    private const int JsonMs = 2000;
    private const int IssueCap = 200;

    protected override Task RunTests()
    {
        TestDefaults();
        TestConstants();
        TestFieldSetters();
        TestEnumValues();
        TestSchemaResource();
        TestCsvFile();
        TestCsvPositions();
        TestCsvColumns();
        TestDictionary();
        TestOptions();
        TestJson();
        TestIni();
        TestXml();
        TestNestedAndYaml();
        TestAddIssue();
        TestFilePatterns();
        TestIssueCap();
        TestJsonLines();
        TestManyRows();
        TestCreateFromResource();
        return Task.CompletedTask;
    }

    /// <summary>id (int, unique, required), name (not empty), rarity (enum), hp (0..100, default 10), code (pattern): items_schema.tres in code.</summary>
    private static DataTableSchema ItemSchema()
    {
        var shape = new Dictionary
        {
            ["id"] = (int)Variant.Type.Int, ["name"] = (int)Variant.Type.String, ["rarity"] = (int)Variant.Type.String,
            ["hp"] = (int)Variant.Type.Int, ["code"] = (int)Variant.Type.String,
        };
        DataTableSchema schema = DataTableSchema.CreateFromData(shape);
        foreach (DataTableColumn field in schema.Columns)
        {
            field.Required = field.Name == "id";
        }
        schema.GetColumn("id").Unique = true;
        schema.GetColumn("name").AllowEmpty = false;
        schema.GetColumn("rarity").SetEnumValues(["common", "rare"]);
        schema.GetColumn("hp").SetRange(0, 100);
        schema.GetColumn("hp").DefaultValue = 10;
        schema.GetColumn("code").Pattern = "[A-Z]{2}[0-9]+";
        return schema;
    }

    private static Dictionary Shape(params (string Name, Variant Value)[] fields)
    {
        var shape = new Dictionary();
        foreach ((string name, Variant value) in fields)
        {
            shape[name] = value;
        }
        return shape;
    }

    private static bool HasIssue(DataTableValidation result, DataTableValidation.IssueKind kind, string field, int row = -1)
    {
        return Enumerable.Range(0, result.GetIssueCount())
            .Any(i => result.GetIssueKind(i) == kind && result.GetIssueColumnName(i) == field && result.GetIssueRow(i) == row);
    }

    private static string[] Paths(DataTableValidation result)
    {
        return Enumerable.Range(0, result.GetIssueCount()).Select(result.GetIssuePath).ToArray();
    }

    private void TestDefaults()
    {
        var field = new DataTableColumn();
        ExpectEqual((string)field.Name, "", "DataTableColumn.Name defaults to empty");
        ExpectEqual(field.Type, Variant.Type.String, "DataTableColumn.Type defaults to String");
        ExpectEqual(field.Hint, PropertyHint.None, "DataTableColumn.Hint defaults to none");
        ExpectEqual(field.HintString, "", "DataTableColumn.HintString defaults to empty");
        Expect(!field.Required, "DataTableColumn.Required defaults to false");
        Expect(!field.Unique, "DataTableColumn.Unique defaults to false");
        Expect(field.AllowEmpty, "DataTableColumn.AllowEmpty defaults to true");
        ExpectEqual(field.DefaultValue.VariantType, Variant.Type.Nil, "DataTableColumn.DefaultValue defaults to null");
        ExpectEqual(field.Description, "", "DataTableColumn.Description defaults to empty");
        ExpectEqual(field.Pattern, "", "DataTableColumn.Pattern defaults to empty");
        Expect(field.Schema == null, "DataTableColumn.Schema defaults to null");
        Expect(field.ElementSchema == null, "DataTableColumn.ElementSchema defaults to null");
        ExpectEqual(field.ElementType, Variant.Type.Nil, "DataTableColumn.ElementType defaults to Nil");
        var schema = new DataTableSchema();
        ExpectEqual(schema.Columns.Count, 0, "DataTableSchema.Columns defaults to empty");
        ExpectEqual(schema.ExtraColumns, DataTableSchema.ExtraColumnPolicy.Reject, "DataTableSchema.ExtraColumns defaults to Reject");
        Expect(schema.ExtraColumnTemplate == null, "DataTableSchema.ExtraColumnTemplate defaults to null");
        ExpectEqual(schema.FilePatterns.Length, 0, "DataTableSchema.FilePatterns defaults to empty");
        var options = new DataTableValidationOptions();
        ExpectEqual(options.MaxIssues, 1000, "DataTableValidationOptions.MaxIssues defaults to 1000");
        Expect(!options.StopOnFirst, "DataTableValidationOptions.StopOnFirst defaults to false");
        Expect(!options.KeepPositions, "DataTableValidationOptions.KeepPositions defaults to false");
        Expect(new DataTableValidation().IsValid(), "a new DataTableValidation is valid");
    }

    private void TestConstants()
    {
        ExpectEqual((int)DataTableSchema.ExtraColumnPolicy.Allow, 1, "ExtraColumnPolicy.Allow");
        ExpectEqual((int)DataTableSchema.ExtraColumnPolicy.MatchTemplate, 2, "ExtraColumnPolicy.MatchTemplate");
        ExpectEqual((int)DataTableSchema.ExtraColumnPolicy.Max, 3, "ExtraColumnPolicy.Max");
        DataTableValidation.IssueKind[] kinds =
        [
            DataTableValidation.IssueKind.MissingColumn, DataTableValidation.IssueKind.UnknownColumn, DataTableValidation.IssueKind.TypeMismatch,
            DataTableValidation.IssueKind.OutOfRange, DataTableValidation.IssueKind.NotInEnum, DataTableValidation.IssueKind.PatternMismatch,
            DataTableValidation.IssueKind.EmptyRequired, DataTableValidation.IssueKind.DuplicateKey, DataTableValidation.IssueKind.ParseError,
            DataTableValidation.IssueKind.InvalidLocale, DataTableValidation.IssueKind.Max,
        ];
        Expect(kinds.Select(kind => (int)kind).SequenceEqual(Enumerable.Range(0, 10).Append(17)), "IssueKind values of data tables are 0 to 9, Max is 17 (Markdown kinds follow)");
        ExpectEqual((int)DataTableValidation.PositionNone, -1, "PositionNone is -1");
    }

    private void TestFieldSetters()
    {
        var field = new DataTableColumn { Description = "Hit points." };
        ExpectEqual(field.Description, "Hit points.", "Description");
        field.SetRange(1, 200);
        ExpectEqual(field.Hint, PropertyHint.Range, "SetRange() sets the hint Range");
        ExpectEqual(field.HintString, "1.0,200.0,1.0", "SetRange() writes min, max and step");
        field.SetEnumValues(["warrior", "ranger"]);
        ExpectEqual(field.Hint, PropertyHint.Enum, "SetEnumValues() sets the hint Enum");
        ExpectEqual(field.HintString, "warrior,ranger", "SetEnumValues() writes the names");
    }

    private void TestEnumValues()
    {
        var quality = new DataTableColumn { Name = "quality", Type = Variant.Type.Int, Hint = PropertyHint.Enum, HintString = "Low,High:5" };
        var schema = new DataTableSchema();
        schema.AddColumn(quality);
        Expect(schema.Validate(new Dictionary { ["quality"] = 0 }).IsValid(), "an int enum \"Low,High:5\": Low is 0");
        Expect(schema.Validate(new Dictionary { ["quality"] = 5 }).IsValid(), "an int enum \"Low,High:5\": High is 5");
        Expect(!schema.Validate(new Dictionary { ["quality"] = 1 }).IsValid(), "an int enum \"Low,High:5\": 1 is not a value");
    }

    private void TestSchemaResource()
    {
        var schema = GD.Load<DataTableSchema>(Res + "items_schema.tres");
        ExpectEqual(schema.Columns.Count, 5, "items_schema.tres has five fields");
        ExpectEqual(schema.FindColumn("hp"), 3, "FindColumn()");
        ExpectEqual(schema.FindColumn("missing"), -1, "FindColumn() of a missing field");
        Expect(schema.GetColumn("missing") == null, "GetColumn() of a missing field is null");
        DataTableColumn idField = schema.GetColumn("id");
        Expect(idField.Required, "id is required");
        Expect(idField.Unique, "id is unique");
        DataTableColumn hp = schema.GetColumn("hp");
        ExpectEqual(hp.HintString, "0,100,1", "hp has the range 0 to 100");
        ExpectEqual((int)hp.DefaultValue, 10, "hp has the default 10");
        ExpectEqual(schema.GetColumn("rarity").HintString, "common,rare", "rarity is an enum");
        Expect(!schema.GetColumn("name").AllowEmpty, "name must not be empty");
        ExpectEqual((int)schema.ConvertValue("hp", "42"), 42, "ConvertValue() to int");
        ExpectEqual((string)schema.ConvertValue("name", "abc"), "abc", "ConvertValue() to String");
    }

    private void TestCsvFile()
    {
        var schema = GD.Load<DataTableSchema>(Res + "items_schema.tres");
        var csv = new Csv();
        ExpectEqual(csv.Load(Res + "items.csv"), Error.Ok, "items.csv loads");
        ExpectEqual(csv.GetRowCount(), 4, "items.csv has four data rows");
        DataTableValidation result = csv.Validate(schema);
        Expect(!result.IsValid(), "items.csv is not valid");
        Expect(HasIssue(result, DataTableValidation.IssueKind.DuplicateKey, "id", 2), "duplicate id in row 2");
        Expect(HasIssue(result, DataTableValidation.IssueKind.EmptyRequired, "name", 2), "empty name in row 2");
        Expect(HasIssue(result, DataTableValidation.IssueKind.NotInEnum, "rarity", 2), "rarity epic in row 2");
        Expect(HasIssue(result, DataTableValidation.IssueKind.TypeMismatch, "hp", 2), "hp x in row 2");
        Expect(HasIssue(result, DataTableValidation.IssueKind.PatternMismatch, "code", 2), "code ab in row 2");
        Expect(HasIssue(result, DataTableValidation.IssueKind.OutOfRange, "hp", 3), "hp 500 in row 3");
        ExpectEqual(result.GetIssueCount(), 6, "six issues in items.csv");
        Expect(result.GetInvalidRows().SequenceEqual([2, 3]), "GetInvalidRows()");
        ExpectEqual(result.GetIssueMessage(0), "\"id\": the value \"2\" is already used by entry 1.", "GetIssueMessage()");
        ExpectEqual(result.GetIssueLine(0), (int)DataTableValidation.PositionNone, "no line without KeepPositions");
    }

    private void TestCsvPositions()
    {
        string text = FileAccess.GetFileAsString(Res + "items.csv");
        var csv = new Csv();
        ExpectEqual(csv.Parse(text, true), Error.Ok, "Parse() with keepText");
        var options = new DataTableValidationOptions { KeepPositions = true };
        DataTableValidation result = csv.Validate(ItemSchema(), options);
        ExpectEqual(result.GetIssueCount(), 6, "six issues with positions");
        // Row 1 spans lines 3 and 4, so row 2 is on line 5 and row 3 on line 6.
        for (int i = 0; i < result.GetIssueCount(); i++)
        {
            int row = result.GetIssueRow(i);
            int line = result.GetIssueLine(i);
            ExpectEqual(line, row + 3, $"the issue of row {row} is on line {row + 3}");
        }
        ExpectEqual(result.GetIssueColumn(5), 3, "hp is column 3");

        var extra = new Csv();
        extra.Parse("id,name,colour\n1,Sword,red\n");
        DataTableValidation extraResult = extra.Validate(ItemSchema());
        ExpectEqual(extraResult.GetIssueCount(), 1, "an unknown column is the only issue");
        Expect(HasIssue(extraResult, DataTableValidation.IssueKind.UnknownColumn, "colour"), "unknown column colour");
        var missing = new Csv();
        missing.Parse("name\nSword\n");
        Expect(HasIssue(missing.Validate(ItemSchema()), DataTableValidation.IssueKind.MissingColumn, "id"), "missing required column id");
        var broken = new Csv();
        broken.Parse("id\n\"open\n");
        DataTableValidation brokenResult = broken.Validate(ItemSchema());
        ExpectEqual(brokenResult.GetIssueCount(), 1, "a parse error is the only issue");
        ExpectEqual(brokenResult.GetIssueKind(0), DataTableValidation.IssueKind.ParseError, "IssueKind.ParseError");
        var valid = new Csv();
        valid.Parse("id,name,rarity,hp,code\n1,Sword,common,10,AB1\n2,Axe,rare,,CD2\n");
        Expect(valid.Validate(ItemSchema()).IsValid(), "a valid CSV is valid (an empty hp is fine)");
    }

    private void TestCsvColumns()
    {
        var units = new Csv();
        units.Load(Units);
        var schema = GD.Load<DataTableSchema>(UnitsSchema);
        DataTableValidation result = units.Validate(schema);
        Expect(result.GetInvalidRows().SequenceEqual([3]), "units.csv: only the ghost row is invalid");
        ExpectEqual(result.GetIssueColumn(0), 1, "class is column 1");
        ExpectEqual(result.GetIssueColumn(1), 2, "hp is column 2");
        ExpectEqual(result.GetIssueColumn(2), 3, "ranged is column 3");
        var reordered = new Csv();
        reordered.Parse("ranged,hp,class,name\nmaybe,60,ranger,archer\n");
        DataTableValidation reorderedResult = reordered.Validate(schema);
        ExpectEqual(reorderedResult.GetIssueColumn(0), 0, "columns map to fields by header name, not order");
    }

    private void TestDictionary()
    {
        DataTableSchema schema = ItemSchema();
        var data = new Dictionary { ["name"] = "", ["rarity"] = "epic", ["hp"] = 150, ["code"] = "x1", ["colour"] = "red" };
        DataTableValidation result = schema.Validate(data);
        Expect(HasIssue(result, DataTableValidation.IssueKind.MissingColumn, "id"), "missing field id");
        Expect(HasIssue(result, DataTableValidation.IssueKind.EmptyRequired, "name"), "empty name");
        Expect(HasIssue(result, DataTableValidation.IssueKind.NotInEnum, "rarity"), "rarity not in enum");
        Expect(HasIssue(result, DataTableValidation.IssueKind.OutOfRange, "hp"), "hp out of range");
        Expect(HasIssue(result, DataTableValidation.IssueKind.PatternMismatch, "code"), "code pattern mismatch");
        Expect(HasIssue(result, DataTableValidation.IssueKind.UnknownColumn, "colour"), "unknown field colour");
        ExpectEqual(result.GetIssueCount(), 6, "six issues for the Dictionary");
        data["id"] = "abc";
        DataTableValidation typed = schema.Validate(data);
        Expect(HasIssue(typed, DataTableValidation.IssueKind.TypeMismatch, "id"), "id is not an int");
        schema.ExtraColumns = DataTableSchema.ExtraColumnPolicy.Allow;
        DataTableValidation allowed = schema.Validate(data);
        Expect(!HasIssue(allowed, DataTableValidation.IssueKind.UnknownColumn, "colour"), "ExtraColumns.Allow accepts unknown fields");
    }

    private void TestOptions()
    {
        DataTableSchema schema = ItemSchema();
        var data = new Dictionary { ["hp"] = 500, ["code"] = "?" };
        var options = new DataTableValidationOptions { StopOnFirst = true };
        ExpectEqual(schema.Validate(data, options).GetIssueCount(), 1, "StopOnFirst gives one issue");
        options.StopOnFirst = false;
        options.MaxIssues = 2;
        ExpectEqual(schema.Validate(data, options).GetIssueCount(), 2, "MaxIssues caps the issues");
        ExpectEqual(schema.Validate(data).GetIssueCount(), 3, "without options all three issues");
        var records = new Array();
        for (int i = 0; i < 1500; i++)
        {
            records.Add(new Dictionary { ["id"] = "x" });
        }
        DataTableSchema ids = DataTableSchema.CreateFromData(Shape(("id", (int)Variant.Type.Int)));
        ExpectEqual(ids.Validate(records).GetIssueCount(), 1000, "the default MaxIssues is 1000");
        options.MaxIssues = -1;
        ExpectEqual(ids.Validate(records, options).GetIssueCount(), 1500, "MaxIssues = -1 keeps all issues");
    }

    private void TestJson()
    {
        string text = FileAccess.GetFileAsString(Res + "items.json");
        Array data = Json.ParseString(text).AsGodotArray();
        Dictionary stats = Shape(("atk", (int)Variant.Type.Int));
        Dictionary drop = Shape(("item", (int)Variant.Type.String), ("count", (int)Variant.Type.Int));
        Dictionary shape = Shape(("id", (int)Variant.Type.Int), ("name", (int)Variant.Type.String), ("stats", stats),
            ("tags", new Array { (int)Variant.Type.String }), ("drops", new Array { drop }));
        DataTableSchema schema = DataTableSchema.CreateFromData(shape);
        ExpectEqual(schema.Columns.Count, 5, "CreateFromData() makes five fields");
        Expect(schema.GetColumn("id").Required, "CreateFromData() fields are required");
        ExpectEqual(schema.GetColumn("stats").Type, Variant.Type.Dictionary, "a Dictionary value is a nested schema");
        ExpectEqual(schema.GetColumn("tags").ElementType, Variant.Type.String, "an Array of a type is a list");
        Expect(schema.GetColumn("drops").ElementSchema != null, "an Array of a Dictionary is a list of records");
        schema.GetColumn("id").Unique = true;
        DataTableValidation result = schema.Validate(data);
        Expect(HasIssue(result, DataTableValidation.IssueKind.DuplicateKey, "id", 1), "duplicate id in record 1");
        Expect(HasIssue(result, DataTableValidation.IssueKind.TypeMismatch, "atk", 1), "the nested atk is not an int");
        Expect(HasIssue(result, DataTableValidation.IssueKind.TypeMismatch, "tags", 1), "a tags element is not a String");
        Expect(HasIssue(result, DataTableValidation.IssueKind.TypeMismatch, "count", 1), "count in drops is not an int");
        ExpectEqual(result.GetIssueCount(), 4, "four issues in items.json");
        Expect(result.GetInvalidRows().SequenceEqual([1]), "the index of a JSON array is the row");
        Expect(Paths(result).Contains("1/drops/0/count"), "GetIssuePath() of the nested count");
        result.ResolveLines(text);
        for (int i = 0; i < result.GetIssueCount(); i++)
        {
            ExpectEqual(result.GetIssueLine(i), 3, $"ResolveLines(): issue {i} is on line 3");
        }
        Expect(schema.Validate(data.Slice(0, 1)).IsValid(), "the first record alone is valid");
    }

    private void TestIni()
    {
        var section = new DataTableColumn
        {
            Name = "section",
            Type = Variant.Type.Dictionary,
            Schema = DataTableSchema.CreateFromData(Shape(("hp", (int)Variant.Type.Int), ("name", (int)Variant.Type.String))),
        };
        var schema = new DataTableSchema { ExtraColumns = DataTableSchema.ExtraColumnPolicy.MatchTemplate, ExtraColumnTemplate = section };
        var monsters = GD.Load<Ini>(Res + "monsters.ini");
        DataTableValidation result = monsters.Validate(schema);
        ExpectEqual(result.GetIssueCount(), 2, "two issues in monsters.ini");
        Expect(Paths(result).SequenceEqual(["orc/hp", "orc"]), "the paths orc/hp (type) and orc (missing name)");

        string text = FileAccess.GetFileAsString(Res + "monsters.ini");
        var parsed = new Ini();
        parsed.Parse(text, true);
        var options = new DataTableValidationOptions { KeepPositions = true };
        DataTableValidation withLines = parsed.Validate(schema, options);
        ExpectEqual(withLines.GetIssueLine(0), 6, "the type mismatch of orc/hp is on line 6");
        ExpectEqual(withLines.GetIssueLine(1), 5, "the missing name of orc is on the header line 5");
        DataTableValidation unknown = parsed.Validate(new DataTableSchema());
        Expect(HasIssue(unknown, DataTableValidation.IssueKind.UnknownColumn, "goblin"), "without a template the sections are unknown fields");
    }

    private void TestXml()
    {
        var xml = new Xml();
        xml.Parse("<items><item id=\"1\"><name>Sword</name></item><item id=\"x\"/></items>");
        DataTableSchema item = DataTableSchema.CreateFromData(Shape(("id", (int)Variant.Type.Int)));
        item.AddColumn(new DataTableColumn { Name = "name" });
        var items = new DataTableColumn { Name = "item", Type = Variant.Type.Array, ElementSchema = item };
        var root = new DataTableSchema();
        root.AddColumn(items);
        DataTableValidation result = xml.Validate(root);
        ExpectEqual(result.GetIssueCount(), 1, "one XML issue");
        ExpectEqual(result.GetIssueKind(0), DataTableValidation.IssueKind.TypeMismatch, "an attribute that is not an int");
        ExpectEqual(result.GetIssuePath(0), "item/1/id", "repeated children are an Array: path item/1/id");
    }

    private void TestNestedAndYaml()
    {
        Dictionary shape = Shape(("name", (int)Variant.Type.String), ("pos", Shape(("x", (int)Variant.Type.Int))), ("tags", new Array { (int)Variant.Type.String }));
        DataTableSchema schema = DataTableSchema.CreateFromData(shape);
        ExpectEqual(schema.GetColumn("pos").Schema.GetColumn("x").Type, Variant.Type.Int, "a nested field type");
        var good = new Dictionary { ["name"] = "a", ["pos"] = new Dictionary { ["x"] = 1 }, ["tags"] = new Array { "t" } };
        Expect(schema.Validate(good).IsValid(), "a valid nested Dictionary");
        var badData = new Dictionary { ["name"] = "a", ["pos"] = new Dictionary { ["x"] = "no" }, ["tags"] = new Array { "t", 2 } };
        DataTableValidation bad = schema.Validate(badData);
        Expect(HasIssue(bad, DataTableValidation.IssueKind.TypeMismatch, "x"), "the nested x is not an int");
        Expect(HasIssue(bad, DataTableValidation.IssueKind.TypeMismatch, "tags"), "an array element is not a String");
        schema.RemoveColumn(0);
        ExpectEqual(schema.FindColumn("name"), -1, "RemoveColumn()");

        DataTableSchema full = DataTableSchema.CreateFromData(shape);
        var yaml = new Yaml();
        yaml.Parse("name: Hero\npos:\n  x: 1\ntags:\n  - a\n  - b\n");
        Expect(yaml.Validate(full).IsValid(), "a valid YAML document");
        yaml.Parse("name: Hero\npos:\n  x: nope\ntags:\n  - a\n");
        Expect(HasIssue(yaml.Validate(full), DataTableValidation.IssueKind.TypeMismatch, "x"), "YAML: the nested x is not an int");
        yaml.Parse("name: Hero\n");
        DataTableValidation missing = yaml.Validate(full);
        Expect(HasIssue(missing, DataTableValidation.IssueKind.MissingColumn, "pos"), "YAML: missing pos");
        Expect(HasIssue(missing, DataTableValidation.IssueKind.MissingColumn, "tags"), "YAML: missing tags");
        var toml = new Toml();
        toml.Parse("name = \"Hero\"\ntags = [\"a\"]\n[pos]\nx = 1\n");
        Expect(toml.Validate(full).IsValid(), "a valid TOML document");
    }

    private void TestAddIssue()
    {
        var result = new DataTableValidation();
        result.AddIssue(DataTableValidation.IssueKind.NotInEnum, "\"gem\" is no item.", "drop", "3/drop", 3);
        result.AddIssue(DataTableValidation.IssueKind.NotInEnum, "\"ore\" is no item.", "drop", "1/drop", 1, 2, 7);
        result.AddIssue(DataTableValidation.IssueKind.NotInEnum, "\"gem\" is no item.", "drop", "3/drop", 3);
        Expect(!result.IsValid(), "AddIssue() makes the result invalid");
        ExpectEqual(result.GetIssueCount(), 3, "AddIssue() adds an issue");
        ExpectEqual(result.GetIssueMessage(1), "\"ore\" is no item.", "AddIssue(): message");
        ExpectEqual((string)result.GetIssueColumnName(1), "drop", "AddIssue(): field");
        ExpectEqual(result.GetIssuePath(1), "1/drop", "AddIssue(): path");
        ExpectEqual(result.GetIssueRow(1), 1, "AddIssue(): row");
        ExpectEqual(result.GetIssueColumn(1), 2, "AddIssue(): column");
        ExpectEqual(result.GetIssueLine(1), 7, "AddIssue(): line");
        ExpectEqual(result.GetIssueColumn(0), (int)DataTableValidation.PositionNone, "AddIssue() without a column");
        Expect(result.GetInvalidRows().SequenceEqual([1, 3]), "GetInvalidRows() lists each row once, sorted");
    }

    private void TestFilePatterns()
    {
        var schema = GD.Load<DataTableSchema>(Res + "items_schema.tres");
        Expect(schema.FilePatterns.SequenceEqual(["res://data-schemas/resources/items.csv"]), "FilePatterns");
        var units = GD.Load<DataTableSchema>(UnitsSchema);
        Expect(Units.Match(units.FilePatterns[0]), "the pattern of units_schema.tres matches units.csv");
        Expect(!"res://other/units.csv".Match(units.FilePatterns[0]), "the pattern does not match another path");
        ExpectEqual(ProjectSettings.GetSetting("filesystem/data/schema_files").VariantType, Variant.Type.PackedStringArray, "the project setting filesystem/data/schema_files");
    }

    private void TestIssueCap()
    {
        var lines = new System.Collections.Generic.List<string> { "id,name,hp" };
        for (int i = 0; i < 500; i++)
        {
            lines.Add($"{i},Item {i},500");
        }
        var csv = new Csv();
        csv.Parse(string.Join("\n", lines) + "\n", true);
        var options = new DataTableValidationOptions { KeepPositions = true, MaxIssues = IssueCap };
        DataTableValidation result = csv.Validate(ItemSchema(), options);
        ExpectEqual(result.GetIssueCount(), IssueCap, "MaxIssues caps the issues of 500 rows at 200");
        ExpectEqual(result.GetIssueLine(IssueCap - 1), IssueCap + 1, "the capped issues have their lines");
    }

    private void TestJsonLines()
    {
        DataTableSchema schema = ItemSchema();
        var records = new string[JsonRecords];
        for (int i = 0; i < JsonRecords; i++)
        {
            int hp = i % 3 == 0 ? 500 : 10;
            records[i] = $"{{\"id\": {i}, \"name\": \"Item {i}\", \"hp\": {hp}}}";
        }
        string text = "[\n" + string.Join(",\n", records) + "\n]\n";
        Variant data = Json.ParseString(text);
        var options = new DataTableValidationOptions { MaxIssues = -1 };
        ulong start = Time.GetTicksMsec();
        DataTableValidation result = schema.Validate(data, options);
        result.ResolveLines(text);
        ulong elapsed = Time.GetTicksMsec() - start;
        ExpectEqual(result.GetIssueCount(), JsonRecords / 3, "1000 issues in 3000 JSON records");
        ExpectEqual(result.GetIssueLine(999), result.GetIssueRow(999) + 2, "ResolveLines(): line = row + 2");
        Expect(elapsed < JsonMs, $"Validate() and ResolveLines() of 3000 records under {JsonMs} ms ({elapsed} ms)");
    }

    private void TestManyRows()
    {
        var lines = new string[ManyRows + 1];
        lines[0] = "id,name,hp";
        for (int i = 0; i < ManyRows; i++)
        {
            lines[i + 1] = $"{i},Item {i},{i % 100}";
        }
        var csv = new Csv();
        csv.Parse(string.Join("\n", lines) + "\n");
        ulong start = Time.GetTicksMsec();
        DataTableValidation result = csv.Validate(ItemSchema());
        GD.Print($"  INFO  {ManyRows} rows validated in {Time.GetTicksMsec() - start} ms");
        Expect(result.IsValid(), "100 000 valid rows validate");
    }

    /// <summary>The sample resource is a DataTableSchema: it has an enum, a typed array of resources, a nested resource and a packed array.</summary>
    private void TestCreateFromResource()
    {
        var sample = new DataTableSchema();
        sample.AddColumn(new DataTableColumn());
        DataTableSchema schema = DataTableSchema.CreateFromResource(sample);
        Expect(schema != null, "CreateFromResource returns a schema");
        ExpectEqual(schema.ExtraColumns, DataTableSchema.ExtraColumnPolicy.Allow, "CreateFromResource allows extra fields");
        string[] names = schema.Columns.Select(f => (string)f.Name).ToArray();
        Expect(names.Contains("columns") && names.Contains("extra_columns") && names.Contains("file_patterns"), "one field per stored property");
        ExpectEqual(schema.GetColumn("extra_columns").Type, Variant.Type.String, "an enum is a String field (names)");
        ExpectEqual(schema.GetColumn("extra_columns").Hint, PropertyHint.Enum, "the enum hint is kept");
        ExpectEqual(schema.GetColumn("columns").Type, Variant.Type.Array, "an array is an Array field");
        Expect(schema.GetColumn("columns").ElementSchema != null, "an array of resources has an element schema");
        Expect(schema.GetColumn("columns").ElementSchema.GetColumn("name") != null, "the element schema describes DataTableColumn");
        ExpectEqual(schema.GetColumn("extra_column_template").Type, Variant.Type.Nil, "an unset resource stays untyped");
        Expect(schema.GetColumn("resource_name") == null, "Resource base properties are left out");
        ExpectEqual(schema.GetColumn("file_patterns").Type, Variant.Type.PackedStringArray, "a packed array keeps its type");
        Expect(!schema.GetColumn("columns").Required, "generated fields are optional");
        var options = new SerializerOptions { EnumsAsNames = false };
        ExpectEqual(DataTableSchema.CreateFromResource(sample, options).GetColumn("extra_columns").Type, Variant.Type.Int, "an enum stays a number without EnumsAsNames");
        var data = new Godot.Collections.Dictionary { { "type", "DataTableSchema" }, { "extra_columns", "Allow" } };
        Expect(schema.Validate(data).IsValid(), "data as the text formats write it validates");
        data["extra_columns"] = "Maybe";
        Expect(!schema.Validate(data).IsValid(), "an unknown enum name is an issue");
    }
}
