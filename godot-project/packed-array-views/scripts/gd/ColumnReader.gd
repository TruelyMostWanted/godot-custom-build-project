extends RefCounted
## Reads and writes a DataTable in GDScript. scripts/cs/Test.cs calls it while a C# view of the same column lives.


func sum_int_column(table: DataTable, column: int) -> int:
	var values: PackedInt64Array = table.get_column_values(column)
	var total: int = 0
	for value: int in values:
		total += value
	return total


func sum_float_column(table: DataTable, column: int) -> float:
	var values: PackedFloat64Array = table.get_column_values(column)
	var total: float = 0.0
	for value: float in values:
		total += value
	return total


func write_cell(table: DataTable, row: int, column: int, value: Variant) -> void:
	table.set_cell(row, column, value)


func make_floats() -> PackedFloat32Array:
	return PackedFloat32Array([0.5, 1.5, 2.5])


func make_reserved_empty() -> PackedInt64Array:
	var values := PackedInt64Array()
	values.reserve(16)
	return values
