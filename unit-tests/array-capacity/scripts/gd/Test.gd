extends FeatureTest

var _values: Array = [1, 2]
## Full API test of Array Capacity: with_capacity, capacity, reserve, trim_excess, duplicate, equality, typed arrays.
## Same tests as scripts/cs/Test.cs, except the packed arrays (C# marshals them to T[]). No engine errors on purpose: the error cases are C# only (exceptions).


func _run_tests() -> void:
	_test_with_capacity()
	_test_reserve()
	_test_capacity_setter()
	_test_trim_excess()
	_test_duplicate_and_equality()
	_test_typed()
	_test_copy_of()
	_test_number_stays_no_array()
	_test_packed_arrays()


func _test_with_capacity() -> void:
	var untyped: Array = Array.with_capacity(100)
	expect_equal(untyped.size(), 0, "Array.with_capacity(100) is empty")
	expect_equal(untyped.capacity, 100, "Array.with_capacity(100) reserves 100")
	var typed: Array[int] = Array.with_capacity_typed(1000, TYPE_INT, &"", null)
	expect_equal(typed.size(), 0, "with_capacity_typed is empty")
	expect_equal(typed.capacity, 1000, "with_capacity_typed reserves 1000")
	expect(typed.is_typed(), "with_capacity_typed sets the type")
	expect_equal(typed.get_typed_builtin(), TYPE_INT, "with_capacity_typed sets TYPE_INT")


func _test_reserve() -> void:
	var items: Array = Array()
	expect_equal(items.reserve(100), OK, "reserve(100) on empty returns OK")
	expect_equal(items.capacity, 100, "reserve(100) on empty gives capacity 100")
	expect_equal(items.reserve(10), OK, "reserve(10) returns OK")
	expect_equal(items.capacity, 100, "reserve(10) after 100 keeps capacity 100")


func _test_capacity_setter() -> void:
	var items: Array = Array()
	items.capacity = 150
	expect_equal(items.capacity, 150, "capacity = 150 sets exactly 150")
	items.capacity = 120
	expect_equal(items.capacity, 150, "capacity = 120 after 150 stays 150")


func _test_trim_excess() -> void:
	var items: Array = [1, 2, 3]
	items.reserve(100)
	expect_equal(items.trim_excess(), OK, "trim_excess returns OK")
	expect_equal(items.capacity, items.size(), "trim_excess makes capacity equal to size")
	expect_equal(items.capacity, 3, "trim_excess of 3 items gives capacity 3")


func _test_duplicate_and_equality() -> void:
	var items: Array = Array.with_capacity(500)
	var copy: Array = items.duplicate()
	expect_equal(copy.capacity, items.capacity, "duplicate keeps capacity")
	var one: Array = Array.with_capacity(500)
	one.append(1)
	var other: Array = [1]
	expect(one == other, "equality ignores capacity")
	expect_equal(one.hash(), other.hash(), "hash ignores capacity")


func _test_typed() -> void:
	var numbers: Array[int] = Array.with_capacity_typed(1000, TYPE_INT, &"", null)
	expect_equal(numbers.reserve(2000), OK, "typed reserve(2000) returns OK")
	expect(numbers.is_typed(), "typed reserve keeps the type")
	numbers.append(1)
	expect_equal(numbers.trim_excess(), OK, "typed trim_excess returns OK")
	expect_equal(numbers.capacity, 1, "typed trim_excess gives capacity 1")
	expect(numbers.is_typed(), "typed trim_excess keeps the type")


func _test_copy_of() -> void:
	var items: Array = [1, 2, 3]
	var copy: Array = Array.copy_of(items)
	expect(copy == items, "copy_of copies the items")
	expect(not is_same(copy, items), "copy_of returns a new array")
	expect_equal(copy.capacity, 4, "copy_of of 3 items reserves 4")
	copy.append(4)
	expect_equal(items.size(), 3, "appending to the copy keeps the source")
	var typed: Array[int] = [1, 2, 3, 4, 5]
	var typed_copy: Array = Array.copy_of(typed)
	expect(typed_copy.is_typed(), "copy_of keeps the type")
	expect_equal(typed_copy.get_typed_builtin(), TYPE_INT, "copy_of keeps TYPE_INT")
	expect_equal(typed_copy.capacity, 8, "copy_of of 5 items reserves 8")
	expect_equal(Array.copy_of([]).capacity, 0, "copy_of of an empty array reserves 0")


func _test_number_stays_no_array() -> void:
	set("_values", 5)
	expect_equal(_values, [1, 2], "the Array property keeps its items")


func _test_packed_arrays() -> void:
	var arrays: Array = [
		PackedByteArray(),
		PackedInt32Array(),
		PackedInt64Array(),
		PackedFloat32Array(),
		PackedFloat64Array(),
		PackedStringArray(),
		PackedVector2Array(),
		PackedVector3Array(),
		PackedColorArray(),
		PackedVector4Array(),
	]
	for packed in arrays:
		var type_name: String = type_string(typeof(packed))
		expect_equal(packed.capacity, 0, type_name + " starts with capacity 0")
		expect_equal(packed.reserve(100), OK, type_name + " reserve(100) returns OK")
		expect(packed.capacity >= 100, type_name + " reserve(100) gives capacity >= 100")
		expect_equal(packed.size(), 0, type_name + " reserve keeps the size")
		packed.resize(3)
		packed.capacity = 200
		expect_equal(packed.capacity, 200, type_name + " capacity = 200 sets exactly 200")
		expect_equal(packed.size(), 3, type_name + " capacity setter keeps the size")
		packed.capacity = 150
		expect_equal(packed.capacity, 200, type_name + " capacity = 150 after 200 stays 200")
		expect_equal(packed.trim_excess(), OK, type_name + " trim_excess returns OK")
		expect_equal(packed.capacity, 3, type_name + " trim_excess makes capacity equal to size")
	# Values survive reserve and trim_excess.
	var values := PackedInt64Array([1, 2, 3])
	values.reserve(50)
	values.append(4)
	values.trim_excess()
	expect_equal(values, PackedInt64Array([1, 2, 3, 4]), "values survive reserve and trim_excess")
	# A duplicate keeps its own capacity, the source is not changed (a plain assignment shares the packed array).
	var source := PackedInt32Array([1, 2])
	source.reserve(10)
	var other := source.duplicate()
	other.capacity = 64
	expect_equal(source.capacity, 10, "capacity of the source stays 10 after changing the copy")
	expect_equal(other.capacity, 64, "capacity of the copy is 64")
