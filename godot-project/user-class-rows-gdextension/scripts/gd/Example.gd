extends Node
## Example of rows in a native C++ class: ShopItemNative from the GDExtension in src/ (build steps: README.md).
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/User-Class-Rows


func _ready() -> void:
	var file := FileAccess.open("user://native_items.csv", FileAccess.WRITE)
	file.store_string("id,item_name,item_type,rarity,weight\n1,Sword,WEAPON,common,2.5\n2,Plate,Armor,Rare,9.0\n")
	file.close()
	var items := Array([], TYPE_OBJECT, &"ShopItemNative", null)
	var error := DataTable.load_array("user://native_items.csv", items)
	print("Loaded ", items.size(), " items, error ", error)
	for item in items:
		print(item.id, " ", item.item_name, " ", item.item_type)
	var reader := DataTableReader.new()
	reader.open("user://native_items.csv", null, DataTable.create_from_array(items).schema)
	var flyweight: Object = ClassDB.instantiate(&"ShopItemNative")
	reader.read_each_into(flyweight, func(item: Object) -> bool:
		print("Row: ", item.item_name)
		return false)
	DirAccess.remove_absolute("user://native_items.csv")
	get_tree().quit()
