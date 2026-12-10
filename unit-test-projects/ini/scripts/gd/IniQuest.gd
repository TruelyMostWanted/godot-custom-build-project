class_name IniQuest
extends Resource
## A record with a nested object and a list of objects.

@export var id: String = ""
@export var reward: IniReward
@export var objectives: Array[IniObjective] = []
