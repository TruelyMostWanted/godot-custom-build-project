# Writes the user classes of the #588 bench (GDScript and C#): Item (#471), ItemWide (50 fields), ItemText (5 long strings).
ITEM = [("Id","int"),("Name","string"),("Description","string"),("ItemLevel","int"),("BuyPrice","int"),("SellPrice","int"),("RequiredLevel","int"),("ItemType","enum"),("Rarity","enum"),("MaxStackSize","int")]
WIDE = []
for i in range(50):
    WIDE.append((f"W{i:02d}", "float" if i % 5 == 0 else "string" if i % 5 == 3 else "int"))
TEXT = [("Id","int")] + [(f"T{i}","string") for i in range(5)]
GD = {"int": ("int", "0"), "float": ("float", "0.0"), "string": ("String", '""'), "enum": None}
CS = {"int": ("int", "0"), "float": ("double", "0"), "string": ("string", '""')}
def gd(name, fields, enums):
    out = [f"class_name {name} extends Resource", ""]
    if enums:
        out += ["enum ItemKind { WEAPON, ARMOR, POTION }", "enum RarityKind { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }", ""]
    for n, t in fields:
        if t == "enum":
            out.append(f"@export var {n}: {'ItemKind' if n=='ItemType' else 'RarityKind'} = {'ItemKind.WEAPON' if n=='ItemType' else 'RarityKind.COMMON'}")
        else:
            out.append(f"@export var {n}: {GD[t][0]} = {GD[t][1]}")
    return "\n".join(out) + "\n"
ACC = {"int": "AsInt64Array", "enum": "AsInt64Array", "float": "AsFloat64Array", "string": "AsStringArray"}
def cs_columns(name, fields):
    L = ["", "    // Columns of the table as managed arrays, one engine call per column (variant D).",
         "    public static long FetchColumns(DataTable table)", "    {", "        long check = 0;"]
    for k, (n, t) in enumerate(fields):
        L.append(f"        var c{k} = table.GetColumnValues(table.FindColumn(\"{n}\")).{ACC[t]}(); check += c{k}.Length;")
    L += ["        return check;", "    }", "",
          f"    // Objects built in C# from the typed column arrays (variant F).",
          f"    public static {name}[] FromColumns(DataTable table)", "    {", "        int rows = table.GetRowCount();"]
    for k, (n, t) in enumerate(fields):
        L.append(f"        var c{k} = table.GetColumnValues(table.FindColumn(\"{n}\")).{ACC[t]}();")
    L += [f"        var result = new {name}[rows];", "        for (int i = 0; i < rows; i++)", "        {", f"            var o = new {name}();"]
    for k, (n, t) in enumerate(fields):
        cast = {"int": "(int)", "enum": f"({'ItemKind' if n=='ItemType' else 'RarityKind'})", "float": "", "string": ""}[t]
        L.append(f"            o.{n} = {cast}c{k}[i];")
    L += ["            result[i] = o;", "        }", "        return result;", "    }"]
    return chr(10).join(L)
def cs(name, fields, enums):
    out = ["using Godot;", "", "[GlobalClass]", f"public partial class {name} : Resource", "{"]
    if enums:
        out += ["    public enum ItemKind { Weapon, Armor, Potion }", "    public enum RarityKind { Common, Uncommon, Rare, Epic, Legendary }", ""]
    for n, t in fields:
        if t == "enum":
            out.append(f"    [Export] public {'ItemKind' if n=='ItemType' else 'RarityKind'} {n} {{ get; set; }}")
        else:
            out.append(f"    [Export] public {CS[t][0]} {n} {{ get; set; }} = {CS[t][1]};")
    out.append(cs_columns(name, fields))
    out.append("}")
    return "\n".join(out) + "\n"
for n, f, e, g in (("Item", ITEM, True, "item"), ("ItemWide", WIDE, False, "item_wide"), ("ItemText", TEXT, False, "item_text")):
    open(f"gd/{g}.gd", "w", newline="\n").write(gd(n, f, e))
    open(f"cs/{n}.cs", "w", newline="\n").write(cs(n, f, e))
