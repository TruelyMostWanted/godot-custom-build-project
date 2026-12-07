namespace TruelyInteractive.DataTables;

/// <summary>A plain C# class (no Godot type): the columns of DataTableExtensions are its public properties.</summary>
public class UnitPoco
{
    public long Id { get; set; }
    public string Name { get; set; } = "";
    public int Hp { get; set; }
}

/// <summary>A plain class with a nullable property, a default and a property that is no Variant type.</summary>
public class UnitExtra
{
    public long Id { get; set; } = 99;
    public int? Level { get; set; }
    public System.DateTime Created { get; set; }
}

/// <summary>A plain class without a usable property.</summary>
public class UnitNothing
{
    public System.DateTime Created { get; set; }
}