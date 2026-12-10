class_name DmItem
extends Resource
## Test class of the data-mapper checks.

enum Rarity { COMMON, RARE }

@export var id: int = 0
@export var label: String = "torch"
@export var rarity: Rarity = Rarity.COMMON
@export var tint: Color = Color(1, 0.5, 0)
@export var tags: PackedStringArray = PackedStringArray()
