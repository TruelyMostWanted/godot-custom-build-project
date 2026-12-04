extends FeatureTest
## Compat test of Packed Array Views. The views exist only in C# (scripts/cs/Test.cs);
## here the same methods must still return the same data in GDScript.


func _run_tests() -> void:
	_test_table_columns()
	_test_packed_arrays_in_variants()
	_test_write_keeps_earlier_copy()


func _create_table() -> DataTable:
	var table := DataTable.new()
	table.add_column(&"hp", TYPE_INT)
	table.add_column(&"speed", TYPE_FLOAT)
	table.add_row({&"hp": 40, &"speed": 1.5})
	table.add_row({&"hp": 55, &"speed": 2.0})
	table.add_row({&"hp": 30, &"speed": 0.25})
	return table


func _test_table_columns() -> void:
	var table: DataTable = _create_table()
	var hp: Variant = table.get_column_values(0)
	var speed: Variant = table.get_column_values(1)
	expect_equal(typeof(hp), TYPE_PACKED_INT64_ARRAY, "an int column is a PackedInt64Array")
	expect_equal(typeof(speed), TYPE_PACKED_FLOAT64_ARRAY, "a float column is a PackedFloat64Array")
	expect_equal(hp, PackedInt64Array([40, 55, 30]), "get_column_values() of the int column")
	expect_equal(speed, PackedFloat64Array([1.5, 2.0, 0.25]), "get_column_values() of the float column")
	var reader: RefCounted = preload("res://packed-array-views/scripts/gd/ColumnReader.gd").new()
	expect_equal(reader.sum_int_column(table, 0), 125, "ColumnReader.sum_int_column()")
	expect_equal(reader.sum_float_column(table, 1), 3.75, "ColumnReader.sum_float_column()")
	expect_equal(reader.make_floats(), PackedFloat32Array([0.5, 1.5, 2.5]), "ColumnReader.make_floats()")
	var reserved: PackedInt64Array = reader.make_reserved_empty()
	expect_equal(reserved.size(), 0, "ColumnReader.make_reserved_empty() is empty")
	expect(reserved.capacity >= 16, "ColumnReader.make_reserved_empty() reserved memory")


func _test_packed_arrays_in_variants() -> void:
	var arrays: Array = [
		PackedByteArray([1, 2, 255]),
		PackedInt32Array([-1, 0, 2147483647]),
		PackedInt64Array([-1, 0, 9223372036854775807]),
		PackedFloat32Array([0.5, -1.5]),
		PackedFloat64Array([0.1, -2.5]),
		PackedVector2Array([Vector2(1, 2), Vector2(3, 4)]),
		PackedVector3Array([Vector3(1, 2, 3)]),
		PackedVector4Array([Vector4(1, 2, 3, 4)]),
		PackedColorArray([Color(0.25, 0.5, 0.75, 1.0)]),
	]
	var holder := Node.new()
	for array: Variant in arrays:
		holder.set_meta(&"values", array)
		var read: Variant = holder.get_meta(&"values")
		expect_equal(typeof(read), typeof(array), "%s keeps its type through set_meta()/get_meta()" % type_string(typeof(array)))
		expect_equal(read, array, "%s keeps its values through set_meta()/get_meta()" % type_string(typeof(array)))
	holder.free()


func _test_write_keeps_earlier_copy() -> void:
	var table: DataTable = _create_table()
	var before: PackedInt64Array = table.get_column_values(0)
	table.set_cell(0, 0, 99)
	expect_equal(before[0], 40, "values read before a write keep the old value")
	expect_equal(table.get_column_values(0)[0], 99, "values read after a write have the new value")
