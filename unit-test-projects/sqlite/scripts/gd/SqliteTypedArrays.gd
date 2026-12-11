extends RefCounted
## Empty typed arrays for the C# check (C# cannot build an array typed by a script).


func make(kind: String) -> Array:
	match kind:
		"SqliteItem":
			var items: Array[SqliteItem] = []
			return items
		"SqliteObjective":
			var objectives: Array[SqliteObjective] = []
			return objectives
	return []
