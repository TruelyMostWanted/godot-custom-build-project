class_name ItemHooks extends Resource
# #588 correctness: an @export setter and a dynamic property handled by _set()/_get().
@export var Id: int = 0
@export var ItemLevel: int = 0:
	set(value):
		ItemLevel = value * 2
		set_calls += 1
var set_calls := 0
var store := {}

func _get_property_list() -> Array[Dictionary]:
	return [{"name": "Dyn", "type": TYPE_INT, "usage": PROPERTY_USAGE_STORAGE}]

func _set(property: StringName, value: Variant) -> bool:
	if property == &"Dyn":
		store["Dyn"] = value * 10
		return true
	return false

func _get(property: StringName) -> Variant:
	if property == &"Dyn":
		return store.get("Dyn", 0)
	return null
