using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.NodeTables;

/// <summary>Full API test of Node Tables (Node.CreateNodeTable, DataTable.CreateFromNodes). Same tests as scripts/gd/Test.gd.</summary>
public partial class Test : FeatureTest
{
    private const string CsvPath = "user://node_tables_test_cs.csv";

    protected override Task RunTests()
    {
        TestModes();
        TestPaths();
        TestFilters();
        TestExclude();
        TestScriptClass();
        TestApply();
        TestFileRoundTrip();
        return Task.CompletedTask;
    }

    // Level (Node) with Player (Node2D), Hud (Control) and Turret (NodeTableTurret) with Turret/Shadow (Node2D).
    private Node MakeLevel()
    {
        var level = new Node();
        level.Name = "Level";
        var player = new Node2D();
        player.Name = "Player";
        player.Position = new Vector2(10, 20);
        level.AddChild(player);
        var hud = new Control();
        hud.Name = "Hud";
        hud.Visible = false;
        level.AddChild(hud);
        var turret = new NodeTableTurret();
        turret.Name = "Turret";
        level.AddChild(turret);
        var shadow = new Node2D();
        shadow.Name = "Shadow";
        turret.AddChild(shadow);
        AddChild(level);
        return level;
    }

    private static string Paths(DataTable table)
    {
        var paths = new string[table.GetRowCount()];
        for (int row = 0; row < paths.Length; row++)
        {
            paths[row] = table.GetCell(row, 0).AsString();
        }
        return string.Join(",", paths);
    }

    private void TestModes()
    {
        var level = MakeLevel();
        var children = level.CreateNodeTable(Node.NodeTableMode.Children);
        ExpectEqual(Paths(children), "Player,Hud,Turret", "Children has one row per child");
        var descendants = level.CreateNodeTable(Node.NodeTableMode.Descendants);
        ExpectEqual(Paths(descendants), "Player,Hud,Turret,Turret/Shadow", "Descendants is in tree order");
        var selfAndChildren = level.CreateNodeTable(Node.NodeTableMode.SelfAndChildren);
        ExpectEqual(Paths(selfAndChildren), ".,Player,Hud,Turret", "SelfAndChildren starts with the node itself");
        var all = level.CreateNodeTable(Node.NodeTableMode.SelfAndDescendants);
        ExpectEqual(all.GetRowCount(), 5, "SelfAndDescendants has every node");
        ExpectEqual(all.GetColumnName(0), (StringName)"node_path", "node_path is the first column");
        ExpectEqual(all.KeyColumn, (StringName)"node_path", "node_path is the key column");
        ExpectEqual(all.GetValue("Player", "position").AsVector2(), new Vector2(10, 20), "a cell holds the property value");
        level.Free();
    }

    private void TestPaths()
    {
        var level = MakeLevel();
        var absolute = level.CreateNodeTable(Node.NodeTableMode.Children, new string[] { "p:visible" }, false);
        var prefix = level.GetPath().ToString();
        ExpectEqual(absolute.GetCell(0, 0).AsString(), prefix + "/Player", "useRelativePaths false gives absolute paths");
        var turret = level.GetNode("Turret");
        var relative = turret.CreateNodeTable(Node.NodeTableMode.SelfAndChildren);
        ExpectEqual(Paths(relative), ".,Shadow", "relative paths start at the calling node");
        level.Free();
    }

    private void TestFilters()
    {
        var level = MakeLevel();
        var table = level.CreateNodeTable(Node.NodeTableMode.Children, new string[] { "p:visible", "c:Node2D", "t:Color" });
        ExpectEqual(table.GetColumnName(1), (StringName)"visible", "p: comes first in filter order");
        ExpectEqual(table.GetColumnName(2), (StringName)"position", "c:Node2D follows with its own properties");
        Expect(table.FindColumn("modulate") > 2, "t:Color adds the Color properties");
        Expect(table.FindColumn("process_mode") == -1, "properties outside the filter are no columns");
        var hudRow = table.FindRow("Hud");
        Expect(!table.HasCell(hudRow, table.FindColumn("skew")), "a node without the property has an absent cell");
        ExpectEqual(table.GetValue("Hud", "visible").AsBool(), false, "a Control has the visible cell");
        ExpectEqual(table.GetColumnType(table.FindColumn("position")), Variant.Type.Vector2, "the column type comes from the first present value");
        var options = new SerializerOptions { PropertyFilter = ["position", "c:Node2D"] };
        var same = DataTable.CreateFromNodes(level, Node.NodeTableMode.Children, options);
        ExpectEqual(same.GetColumnCount(), 5, "an entry without prefix is p: and duplicates appear once");
        level.Free();
    }

    private void TestExclude()
    {
        var level = MakeLevel();
        var options = new SerializerOptions { PropertyFilter = ["c:Node", "c:CanvasItem", "c:Control"], FilterMode = SerializerOptions.FilterRule.Exclude };
        var table = DataTable.CreateFromNodes(level, Node.NodeTableMode.Children, options);
        Expect(table.FindColumn("visible") == -1, "FilterRule.Exclude removes the matches");
        Expect(table.FindColumn("position") != -1, "FilterRule.Exclude keeps the other stored properties");
        level.Free();
    }

    private void TestScriptClass()
    {
        var level = MakeLevel();
        var table = level.CreateNodeTable(Node.NodeTableMode.Children, new string[] { "c:NodeTableTurret" });
        ExpectEqual(table.GetColumnCount(), 3, "c: takes a C# global class");
        ExpectEqual(table.GetColumnName(1), (StringName)"Range", "the first C# property");
        ExpectEqual(table.GetValue("Turret", "Ammo").AsInt32(), 12, "the C# property value");
        Expect(!table.HasCell(table.FindRow("Player"), 2), "a node without the script has absent cells");
        level.Free();
    }

    private void TestApply()
    {
        var level = MakeLevel();
        var table = level.CreateNodeTable(Node.NodeTableMode.Descendants, new string[] { "p:visible", "p:position", "p:Ammo" });
        table.SetValue("Player", "position", new Vector2(5, 6));
        table.SetValue("Hud", "visible", true);
        table.SetValue("Turret", "Ammo", 9);
        var shadow = level.GetNode<Node2D>("Turret/Shadow");
        shadow.Position = new Vector2(1, 1);
        table.EraseCell(table.FindRow("Turret/Shadow"), table.FindColumn("position"));
        ExpectEqual(level.ApplyNodeTable(table), Error.Ok, "ApplyNodeTable returns Ok");
        ExpectEqual(level.GetNode<Node2D>("Player").Position, new Vector2(5, 6), "a changed cell is written back");
        ExpectEqual(level.GetNode<Control>("Hud").Visible, true, "a changed bool cell is written back");
        ExpectEqual(level.GetNode<NodeTableTurret>("Turret").Ammo, 9, "a C# property is written back");
        ExpectEqual(shadow.Position, new Vector2(1, 1), "an absent cell leaves the property unchanged");
        ExpectEqual(table.ApplyToNodes(level), Error.Ok, "ApplyToNodes is the same as ApplyNodeTable");
        level.Free();
    }

    private void TestFileRoundTrip()
    {
        var level = MakeLevel();
        var table = level.CreateNodeTable(Node.NodeTableMode.Children, new string[] { "p:visible", "p:Ammo" });
        table.SetValue("Hud", "visible", true);
        table.SetValue("Turret", "Ammo", 7);
        ExpectEqual(table.Save(CsvPath), Error.Ok, "a node table saves as CSV");
        var loaded = DataTable.LoadTable(CsvPath);
        Expect(loaded != null, "the CSV loads back");
        ExpectEqual(level.ApplyNodeTable(loaded), Error.Ok, "the loaded table applies");
        ExpectEqual(level.GetNode<Control>("Hud").Visible, true, "the loaded bool cell is written back");
        ExpectEqual(level.GetNode<NodeTableTurret>("Turret").Ammo, 7, "the loaded int cell is written back");
        DirAccess.RemoveAbsolute(CsvPath);
        level.Free();
    }
}
