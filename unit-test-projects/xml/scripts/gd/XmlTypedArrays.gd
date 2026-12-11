extends RefCounted
## Empty typed arrays for the C# check (C# cannot build an array typed by a script).


func make(kind: String) -> Array:
	match kind:
		"XmlItem":
			var items: Array[XmlItem] = []
			return items
		"XmlQuest":
			var quests: Array[XmlQuest] = []
			return quests
		"XmlObjective":
			var objectives: Array[XmlObjective] = []
			return objectives
	return []
