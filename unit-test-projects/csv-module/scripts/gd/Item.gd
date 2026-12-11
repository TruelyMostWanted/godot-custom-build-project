class_name CsvmItem
extends Resource
## Test class of the csv-module checks.

enum Rarity { COMMON, RARE }

@export var label: String = ""
@export var power: int = 1
@export var rarity: Rarity = Rarity.COMMON


## Returns an empty typed array of this class (C# cannot build one with a script type).
static func make_typed_array() -> Array[CsvmItem]:
	return []
