extends Node
## Minimal example of User Values: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/User-Values


func _ready() -> void:
	# Store and read a value
	if not UserValuesServer.get_value("tutorial_seen", false):
		UserValuesServer.set_value("tutorial_seen", true)
	print("Tutorial seen: ", UserValuesServer.get_value("tutorial_seen"))

	# Values of every type
	UserValuesServer.set_value("high_score", 1200)
	UserValuesServer.set_value("last_character", &"knight")
	UserValuesServer.set_value("unlocked_levels", [1, 2, 3])
	print("Keys: ", UserValuesServer.get_keys())

	# React to changes
	UserValuesServer.value_changed.connect(func(key: String, value: Variant) -> void: print(key, " changed to ", value))
	UserValuesServer.set_value("last_slot", 2)

	# All values as a resource
	var all_values: UserValues = UserValuesServer.get_values()
	print("All values: ", all_values.values)

	# Save now
	var result: Error = UserValuesServer.save()
	print("Saved: ", result == OK)

	# Remove values
	UserValuesServer.erase("last_slot")
	print("Has last_slot: ", UserValuesServer.has_value("last_slot"))
	UserValuesServer.clear()
	print("Keys after clear: ", UserValuesServer.get_keys())

	get_tree().quit()
