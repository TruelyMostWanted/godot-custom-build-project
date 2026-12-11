extends RefCounted
## Empty typed arrays for the C# check (C# cannot build an array typed by a script).


func make(kind: String) -> Array:
	match kind:
		"IniItem":
			var items: Array[IniItem] = []
			return items
		"IniQuest":
			var quests: Array[IniQuest] = []
			return quests
		"IniObjective":
			var objectives: Array[IniObjective] = []
			return objectives
	return []
