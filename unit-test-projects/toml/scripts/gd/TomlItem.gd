class_name TomlItem
extends Resource
## Test class of the toml checks: text, int, enum, color, value with parts and lists.

enum Rarity { COMMON, RARE }

@export var id: int = 0
@export var label: String = "torch"
@export var rarity: Rarity = Rarity.COMMON
@export var tint: Color = Color(1, 0.5, 0)
@export var grid_size: Vector2i = Vector2i(2, 3)
@export var tags: PackedStringArray = PackedStringArray()
## A name that equals the generated name of a list element in the file.
@export var value: int = 0
