class_name CsvmItem
extends Resource
## Test class of the csv-module checks.

enum Rarity { COMMON, RARE }

@export var label: String = ""
@export var power: int = 1
@export var rarity: Rarity = Rarity.COMMON
