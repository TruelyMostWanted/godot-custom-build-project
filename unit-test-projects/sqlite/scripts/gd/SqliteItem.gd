class_name SqliteItem
extends Resource
## Test class of the sqlite checks: text key, int, float, bool, enum, color, value with parts, bytes, list and inner list.

enum Kind { COMMON, RARE }

@export var id: String = ""
@export var price: int = 0
@export var ratio: float = 0.5
@export var active: bool = true
@export var kind: Kind = Kind.COMMON
@export var tint: Color = Color(1, 0, 0)
@export var grid_size: Vector2i = Vector2i(2, 1)
@export var tags: PackedStringArray = PackedStringArray()
@export var data: PackedByteArray = PackedByteArray()
@export var objectives: Array[SqliteObjective] = []
