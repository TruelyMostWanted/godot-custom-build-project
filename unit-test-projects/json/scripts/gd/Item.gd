class_name JsItem
extends Resource
## Test class of the json checks.

enum Rarity { COMMON, RARE }

@export var id: int = 0
@export var label: String = "torch"
@export var rarity: Rarity = Rarity.COMMON
@export var tint: Color = Color(1, 0.5, 0)
@export var tags: PackedStringArray = PackedStringArray()
@export var child: JsItem


func make_items() -> Array[JsItem]:
	var first := JsItem.new()
	first.id = 1
	first.rarity = Rarity.RARE
	first.tags = PackedStringArray(["melee", "metal"])
	first.child = JsItem.new()
	first.child.id = 10
	var second := JsItem.new()
	second.id = 2
	second.label = "bow"
	var items: Array[JsItem] = [first, second]
	return items


func make_typed_array() -> Array[JsItem]:
	var items: Array[JsItem] = []
	return items
