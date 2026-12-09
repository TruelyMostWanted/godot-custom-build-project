extends Node
## Minimal example of Array Capacity: the snippets of the wiki guide, in order. Same as scripts/cs/Example.cs.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Array-Capacity


func _ready() -> void:
	# Create an untyped array with 1000 items of capacity reserved.
	var items: Array = Array.with_capacity(1000)
	print("Untyped capacity: ", items.get_capacity())
	# Create a typed Array[int] with capacity reserved.
	var numbers: Array[int] = Array.with_capacity_typed(1000, TYPE_INT, &"", null)
	print("Typed capacity: ", numbers.get_capacity())
	# Reserve before a fill loop, so the appends do not grow the array.
	var filled: Array = []
	filled.reserve(1000)
	for i in 1000:
		filled.append(i)
	print("Capacity after fill: ", filled.get_capacity())
	# Release the unused capacity after the fill.
	filled.trim_excess()
	print("Capacity after trim_excess: ", filled.get_capacity())
	# Copy an array with room to grow: the capacity is the next power of two of the size.
	var copy: Array = Array.copy_of(filled)
	print("Capacity of copy_of: ", copy.get_capacity())
	# Packed arrays have the same API: reserve before filling, trim after.
	var coordinates := PackedVector2Array()
	coordinates.reserve(1000)
	for i in 1000:
		coordinates.append(Vector2(i, i))
	print("Packed capacity after fill: ", coordinates.get_capacity())
	coordinates.trim_excess()
	print("Packed capacity after trim_excess: ", coordinates.get_capacity())
	get_tree().quit()
