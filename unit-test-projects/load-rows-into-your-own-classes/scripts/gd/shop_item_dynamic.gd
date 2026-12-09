class_name ShopItemDynamic
extends Resource
## A user class with a property that only _set() and _get() know. Same as scripts/cs/ShopItemDynamicCs.cs.

var stats := {}


func _get_property_list() -> Array[Dictionary]:
	return [{"name": "stat_hp", "type": TYPE_INT, "usage": PROPERTY_USAGE_STORAGE | PROPERTY_USAGE_EDITOR}]


func _set(property: StringName, value: Variant) -> bool:
	if property == &"stat_hp":
		stats["hp"] = value
		return true
	return false


func _get(property: StringName) -> Variant:
	if property == &"stat_hp":
		return stats.get("hp", 0)
	return null
