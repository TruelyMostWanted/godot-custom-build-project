extends FeatureTest
## Full API test of Array Capacity: constructors, capacity, reserve, trim_excess, duplicate, equality, typed arrays.
## Same tests as scripts/cs/Test.cs. No engine errors on purpose: the error cases are C# only (exceptions).


func _run_tests() -> void:
	_test_constructors()
	_test_reserve()
	_test_capacity_setter()
	_test_trim_excess()
	_test_duplicate_and_equality()
	_test_typed()


func _test_constructors() -> void:
	var untyped: Array = Array(100)
	expect_equal(untyped.size(), 0, "Array(capacity) is empty")
	expect_equal(untyped.capacity, 100, "Array(capacity) reserves 100")
	var typed: Array[int] = Array([], TYPE_INT, &"", null, 1000)
	expect_equal(typed.size(), 0, "typed Array(base, type, class, script, capacity) is empty")
	expect_equal(typed.capacity, 1000, "typed Array(...) reserves 1000")
	expect(typed.is_typed(), "typed constructor keeps the type")
	expect_equal(typed.get_typed_builtin(), TYPE_INT, "typed constructor keeps TYPE_INT")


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
	var items: Array = Array(500)
	var copy: Array = items.duplicate()
	expect_equal(copy.capacity, items.capacity, "duplicate keeps capacity")
	var one: Array = Array(500)
	one.append(1)
	var other: Array = [1]
	expect(one == other, "equality ignores capacity")
	expect_equal(one.hash(), other.hash(), "hash ignores capacity")


func _test_typed() -> void:
	var numbers: Array[int] = Array([], TYPE_INT, &"", null, 1000)
	expect_equal(numbers.reserve(2000), OK, "typed reserve(2000) returns OK")
	expect(numbers.is_typed(), "typed reserve keeps the type")
	numbers.append(1)
	expect_equal(numbers.trim_excess(), OK, "typed trim_excess returns OK")
	expect_equal(numbers.capacity, 1, "typed trim_excess gives capacity 1")
	expect(numbers.is_typed(), "typed trim_excess keeps the type")
