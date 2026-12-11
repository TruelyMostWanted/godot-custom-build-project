class_name XmlQuest
extends Resource
## A record with a nested object and a list of objects.

@export var id: String = ""
@export var reward: XmlReward
@export var objectives: Array[XmlObjective] = []
