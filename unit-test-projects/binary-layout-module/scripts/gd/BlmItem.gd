class_name BlmItem
extends RefCounted
## Test class of the binary-layout-module checks. A RefCounted: a Resource inside a record would be stored as its path.

@export var label: String = ""
@export var score: int = 0
@export var position: Vector2 = Vector2.ZERO
@export var tint: Color = Color.WHITE


## Returns an empty typed array of this class (C# cannot build one with a script type).
static func make_typed_array() -> Array[BlmItem]:
	return []
