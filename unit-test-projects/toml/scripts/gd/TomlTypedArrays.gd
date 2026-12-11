extends RefCounted
## Empty typed arrays for the C# check (C# cannot build an array typed by a script).


func make(kind: String) -> Array:
	match kind:
		"TomlItem":
			var items: Array[TomlItem] = []
			return items
		"TomlQuest":
			var quests: Array[TomlQuest] = []
			return quests
		"TomlObjective":
			var objectives: Array[TomlObjective] = []
			return objectives
	return []
