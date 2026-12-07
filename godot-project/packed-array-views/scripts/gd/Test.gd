extends FeatureTest
## Compat test of Packed Array Views. The views exist only in C# (scripts/cs/Test.cs);
## here the same methods must still return the same data in GDScript.


func _run_tests() -> void:
	_test_table_columns()
	_test_packed_arrays_in_variants()
	_test_write_keeps_earlier_copy()
	_test_packed_getters_unchanged()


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


func _test_packed_getters_unchanged() -> void:
	var image := Image.create_empty(2, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 0.0, 0.0, 1.0))
	expect_equal(image.get_data(), PackedByteArray([255, 0, 0, 255, 255, 0, 0, 255]), "Image.get_data()")
	var stream := StreamPeerBuffer.new()
	stream.data_array = PackedByteArray([1, 2, 3])
	expect_equal(stream.get_data_array(), PackedByteArray([1, 2, 3]), "StreamPeerBuffer.get_data_array()")
	var height_map := HeightMapShape3D.new()
	height_map.map_width = 2
	height_map.map_depth = 2
	height_map.map_data = PackedFloat32Array([0.5, 1.0, 1.5, 2.0])
	expect_equal(height_map.get_map_data(), PackedFloat32Array([0.5, 1.0, 1.5, 2.0]), "HeightMapShape3D.get_map_data()")
	var faces := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)])
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	expect_equal(concave.get_faces(), faces, "ConcavePolygonShape3D.get_faces()")
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.set_vertices(faces)
	expect_equal(navigation_mesh.get_vertices(), faces, "NavigationMesh.get_vertices()")
	var outline := PackedVector2Array([Vector2(0, 0), Vector2(8, 0), Vector2(0, 8)])
	var navigation_polygon := NavigationPolygon.new()
	navigation_polygon.set_vertices(outline)
	expect_equal(navigation_polygon.get_vertices(), outline, "NavigationPolygon.get_vertices()")
	var geometry := NavigationMeshSourceGeometryData3D.new()
	geometry.set_vertices(PackedFloat32Array([0, 0, 0, 1, 0, 0, 0, 0, 1]))
	geometry.set_indices(PackedInt32Array([0, 1, 2]))
	expect_equal(geometry.get_vertices(), PackedFloat32Array([0, 0, 0, 1, 0, 0, 0, 0, 1]), "NavigationMeshSourceGeometryData3D.get_vertices()")
	expect_equal(geometry.get_indices(), PackedInt32Array([0, 1, 2]), "NavigationMeshSourceGeometryData3D.get_indices()")
	var occluder := ArrayOccluder3D.new()
	occluder.set_arrays(faces, PackedInt32Array([0, 1, 2]))
	expect_equal(occluder.get_vertices(), faces, "Occluder3D.get_vertices()")
	expect_equal(occluder.get_indices(), PackedInt32Array([0, 1, 2]), "Occluder3D.get_indices()")
	var font := FontFile.new()
	var font_error: Error = font.load_dynamic_font("res://font-files/resources/fonts/JetBrainsMono_Subset.ttf")
	expect_equal(font_error, OK, "FontFile.load_dynamic_font()")
	expect_equal(font.get_data(), FileAccess.get_file_as_bytes("res://font-files/resources/fonts/JetBrainsMono_Subset.ttf"), "FontFile.get_data()")
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	var importer_mesh := ImporterMesh.new()
	importer_mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.5: PackedInt32Array([0, 1, 2])})
	expect_equal(importer_mesh.get_surface_lod_indices(0, 0), PackedInt32Array([0, 1, 2]), "ImporterMesh.get_surface_lod_indices()")
	expect(ClassDB.class_has_method(&"HTTPResponse", &"get_body"), "HTTPResponse.get_body() is still bound")
	expect(not ClassDB.class_has_method(&"Image", &"get_data_packed"), "no get_data_packed() in GDScript")
	expect(not image.has_method(&"get_data_packed"), "an Image has no get_data_packed()")
