extends Node
## Example of typed rows: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/User-Class-Rows


func _ready() -> void:
	var file := FileAccess.open("user://items.csv", FileAccess.WRITE)
	file.store_string("id,item_name,item_type,rarity,weight\n1,Sword,WEAPON,common,2.5\n2,Plate,Armor,Rare,9.0\n")
	file.close()
	var items: Array[ShopItem] = []
	var error := DataTable.load_array("user://items.csv", items)
	print("Loaded ", items.size(), " items, error ", error)
	for item in items:
		print(item.id, " ", item.item_name, " ", ShopItem.ItemType.keys()[item.item_type])
	var validation := DataTableValidation.new()
	DataTable.load_array("user://items.csv", items, null, validation)
	print("Issues: ", validation.get_issue_count())
	var index := DataTableArrayIndex.create(items, &"id")
	var plate: ShopItem = index.get_by_key(2)
	print("Item 2: ", plate.item_name)
	DataTable.save_array(items, "user://items_saved.json")
	DirAccess.remove_absolute("user://items.csv")
	DirAccess.remove_absolute("user://items_saved.json")
	get_tree().quit()
