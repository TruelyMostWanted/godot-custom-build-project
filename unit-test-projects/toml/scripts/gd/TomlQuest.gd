class_name TomlQuest
extends Resource
## A record with a nested object and a list of objects.

@export var id: String = ""
@export var reward: TomlReward
@export var objectives: Array[TomlObjective] = []
