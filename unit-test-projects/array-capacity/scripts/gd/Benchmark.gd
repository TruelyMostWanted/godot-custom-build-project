extends Node
## Benchmark of Array Capacity: median of 30 runs (after 5 warm-up runs) per case, 100000 int appends.
## Not a check. Prints one line per case: BENCH <case> median_usec=<n> capacity=<c>. Quits itself.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Array-Capacity

const N: int = 100000
const WARMUP: int = 5
const RUNS: int = 30

var _capacity: int = 0


func _ready() -> void:
	_bench("array_append", _array_append)
	_bench("array_reserve_append", _array_reserve_append)
	_bench("typed_append", _typed_append)
	_bench("typed_ctor_capacity_append", _typed_ctor_capacity_append)
	_bench("array_resize_index", _array_resize_index)
	_bench("array_trim_after_fill", _array_trim_after_fill)
	_bench("packed_int64_append", _packed_int64_append)
	_bench("packed_int64_reserve_append", _packed_int64_reserve_append)
	_bench("packed_int64_trim_after_fill", _packed_int64_trim_after_fill)
	get_tree().quit()


func _bench(case_name: String, body: Callable) -> void:
	var times: Array = []
	for run in WARMUP + RUNS:
		var elapsed: int = body.call()
		if run >= WARMUP:
			times.append(elapsed)
	times.sort()
	var median: int = (times[RUNS / 2 - 1] + times[RUNS / 2]) / 2
	print("BENCH %s median_usec=%d capacity=%d" % [case_name, median, _capacity])


func _array_append() -> int:
	var start: int = Time.get_ticks_usec()
	var items: Array = []
	for i in N:
		items.append(i)
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _array_reserve_append() -> int:
	var start: int = Time.get_ticks_usec()
	var items: Array = []
	items.reserve(N)
	for i in N:
		items.append(i)
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _typed_append() -> int:
	var start: int = Time.get_ticks_usec()
	var items: Array[int] = []
	for i in N:
		items.append(i)
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _typed_ctor_capacity_append() -> int:
	var start: int = Time.get_ticks_usec()
	var items: Array[int] = Array.with_capacity_typed(N, TYPE_INT, &"", null)
	for i in N:
		items.append(i)
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _array_resize_index() -> int:
	var start: int = Time.get_ticks_usec()
	var items: Array = []
	items.resize(N)
	for i in N:
		items[i] = i
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _array_trim_after_fill() -> int:
	var items: Array = []
	for i in N:
		items.append(i)
	var start: int = Time.get_ticks_usec()
	items.trim_excess()
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _packed_int64_append() -> int:
	var start: int = Time.get_ticks_usec()
	var items := PackedInt64Array()
	for i in N:
		items.append(i)
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _packed_int64_reserve_append() -> int:
	var start: int = Time.get_ticks_usec()
	var items := PackedInt64Array()
	items.reserve(N)
	for i in N:
		items.append(i)
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed


func _packed_int64_trim_after_fill() -> int:
	var items := PackedInt64Array()
	for i in N:
		items.append(i)
	var start: int = Time.get_ticks_usec()
	items.trim_excess()
	var elapsed: int = Time.get_ticks_usec() - start
	_capacity = items.get_capacity()
	return elapsed
