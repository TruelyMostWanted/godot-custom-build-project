using Godot;

[GlobalClass]
public partial class ItemText : Resource
{
    [Export] public int Id { get; set; } = 0;
    [Export] public string T0 { get; set; } = "";
    [Export] public string T1 { get; set; } = "";
    [Export] public string T2 { get; set; } = "";
    [Export] public string T3 { get; set; } = "";
    [Export] public string T4 { get; set; } = "";

    // Columns of the table as managed arrays, one engine call per column (variant D).
    public static long FetchColumns(DataTable table)
    {
        long check = 0;
        var c0 = table.GetColumnValues(table.FindColumn("Id")).AsInt64Array(); check += c0.Length;
        var c1 = table.GetColumnValues(table.FindColumn("T0")).AsStringArray(); check += c1.Length;
        var c2 = table.GetColumnValues(table.FindColumn("T1")).AsStringArray(); check += c2.Length;
        var c3 = table.GetColumnValues(table.FindColumn("T2")).AsStringArray(); check += c3.Length;
        var c4 = table.GetColumnValues(table.FindColumn("T3")).AsStringArray(); check += c4.Length;
        var c5 = table.GetColumnValues(table.FindColumn("T4")).AsStringArray(); check += c5.Length;
        return check;
    }

    // Objects built in C# from the typed column arrays (variant F).
    public static ItemText[] FromColumns(DataTable table)
    {
        int rows = table.GetRowCount();
        var c0 = table.GetColumnValues(table.FindColumn("Id")).AsInt64Array();
        var c1 = table.GetColumnValues(table.FindColumn("T0")).AsStringArray();
        var c2 = table.GetColumnValues(table.FindColumn("T1")).AsStringArray();
        var c3 = table.GetColumnValues(table.FindColumn("T2")).AsStringArray();
        var c4 = table.GetColumnValues(table.FindColumn("T3")).AsStringArray();
        var c5 = table.GetColumnValues(table.FindColumn("T4")).AsStringArray();
        var result = new ItemText[rows];
        for (int i = 0; i < rows; i++)
        {
            var o = new ItemText();
            o.Id = (int)c0[i];
            o.T0 = c1[i];
            o.T1 = c2[i];
            o.T2 = c3[i];
            o.T3 = c4[i];
            o.T4 = c5[i];
            result[i] = o;
        }
        return result;
    }
}
