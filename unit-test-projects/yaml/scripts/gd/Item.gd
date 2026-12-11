class_name YamlItem
extends Resource
## Test class of the yaml checks.

enum Rarity { COMMON, RARE }

@export var id: int = 0
@export var label: String = "torch"
@export var rarity: Rarity = Rarity.COMMON
@export var tint: Color = Color(1, 0.5, 0)
@export var tags: PackedStringArray = PackedStringArray()
@export var child: YamlItem


func make_items() -> Array[YamlItem]:
	var first := YamlItem.new()
	first.id = 1
	first.rarity = Rarity.RARE
	first.tags = PackedStringArray(["melee", "metal"])
	first.child = YamlItem.new()
	first.child.id = 10
	var second := YamlItem.new()
	second.id = 2
	second.label = "bow"
	var items: Array[YamlItem] = [first, second]
	return items


func make_typed_array() -> Array[YamlItem]:
	var items: Array[YamlItem] = []
	return items
