extends Node
## Minimal example of Packed Array Views. The views exist only in C# (scripts/cs/Example.cs):
## GDScript works on the packed array itself, so this reads the same data without a view.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Packed-Array-Views


func _ready() -> void:
	# Create a table with an int and a float column.
	var units := DataTable.new()
	units.add_column(&"hp", TYPE_INT)
	units.add_column(&"speed", TYPE_FLOAT)
	units.add_row({&"hp": 40, &"speed": 1.5})
	units.add_row({&"hp": 55, &"speed": 2.0})
	units.add_row({&"hp": 30, &"speed": 0.25})

	# Read a column. GDScript shares the buffer of the packed array until one side writes.
	var hp: PackedInt64Array = units.get_column_values(0)
	var total: int = 0
	for value: int in hp:
		total += value
	print("Rows: ", hp.size(), ", total hp: ", total)

	# Values read before a write keep the old data.
	units.set_cell(0, 0, 100)
	print("Read before the write: ", hp[0], ", table now has: ", units.get_cell(0, 0))
	get_tree().quit()
