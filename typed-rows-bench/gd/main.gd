extends Node
# #588 bench (GDScript user classes). One process per variant/class/format/size:
#   godot --headless --path . -- v=<variant> cls=<item|wide|text> fmt=<csv|json|...> n=<rows> dir=<data dir> [runs=5]
# Variants: noop, P parse only, D columns, A Dictionary loop, G read_records loop, L load_array, B object sink,
# C flyweight, NL/NB/NC the same with the native BenchRow, gen (writes data), correct (setter/_set/hot reload checks).

const SCRIPTS := {"item": "res://item.gd", "wide": "res://item_wide.gd", "text": "res://item_text.gd"}
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1]
	var v: String = args.get("v", "noop")
	if v == "gen":
		_gen()
	elif v == "correct":
		_correct()
	else:
		_bench(v)
	print("BENCH_DONE")
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()

func _typed_array(script: Variant) -> Array:
	if script is Script:
		return Array([], TYPE_OBJECT, script.get_instance_base_type(), script)
	return Array([], TYPE_OBJECT, script, null)

func _dict_loop(path: String, script: Script, records: bool) -> Variant:
	var out := _typed_array(script)
	if records:
		var reader := CSVReader.open(path)
		while not reader.is_eof():
			for d: Dictionary in reader.read_records(100):
				var item = script.new()
				for k in d:
					item.set(k, d[k])
				out.append(item)
	else:
		var reader := DataTableReader.new()
		reader.open(path, null, DataTableSchema.create_from_class(script))
		while not reader.is_eof():
			var d := reader.read_row()
			if d.is_empty():
				break
			var item = script.new()
			for k in d:
				item.set(k, d[k])
			out.append(item)
	return out

func _run(v: String, path: String, script: Variant) -> Variant:
	match v:
		"noop":
			return 0
		"P":
			return DataRowsBench.parse_only(path, script)
		"D":
			return DataTable.load_table(path)
		"A":
			return _dict_loop(path, script, false)
		"G":
			return _dict_loop(path, script, true)
		"L":
			var arr := _typed_array(script)
			DataTable.load_array(path, arr)
			return arr
		"B":
			return DataRowsBench.load_objects(path, script)
		"C":
			return DataRowsBench.iterate(path, script)
		"NL":
			var arr := _typed_array(&"BenchRow")
			DataTable.load_array(path, arr)
			return arr
		"NB":
			return DataRowsBench.load_objects(path, &"BenchRow")
		"NC":
			return DataRowsBench.iterate(path, &"BenchRow")
	push_error("unknown variant " + v)
	return null

func _size(res: Variant) -> int:
	if res is Array:
		return res.size()
	if res is DataTable:
		return res.get_row_count()
	return int(res) if res != null else -1

func _bench(v: String) -> void:
	var cls: String = args.get("cls", "item")
	var fmt: String = args.get("fmt", "csv")
	var n: int = int(args.get("n", "1000"))
	var runs: int = int(args.get("runs", "5"))
	var path := "%s/%s_%d.%s" % [args.get("dir", "."), cls, n, fmt]
	var script: Variant = load(SCRIPTS[cls])
	var reps := mini(1000, maxi(1, int(20000.0 / n)))
	var times := []
	var size := 0
	for run in runs + 1:
		var total := 0
		for r in reps:
			var t0 := Time.get_ticks_usec()
			var res = _run(v, path, script)
			total += Time.get_ticks_usec() - t0
			size = _size(res)
			res = null
		if run > 0:
			times.append(total / 1000.0 / reps)
	times.sort()
	print("BENCH v=%s lang=gd cls=%s fmt=%s n=%d reps=%d median_ms=%.3f min_ms=%.3f max_ms=%.3f result=%d" % [v, cls, fmt, n, reps, times[int(times.size() * 0.5)], times[0], times[-1], size])

func _gen() -> void:
	var dir: String = args.get("dir", ".")
	var csv := "%s/item_10000.csv" % dir
	for fmt in ["json", "ini", "xml", "yaml", "toml", "gdtable"]:
		var table := DataTable.load_table(csv)
		var err := table.save("%s/item_10000.%s" % [dir, fmt])
		print("gen %s: %s (rows %d)" % [fmt, error_string(err), table.get_row_count()])

func _check(name: String, ok: bool) -> void:
	print("CHECK %s %s" % [name, "PASS" if ok else "FAIL"])

func _correct() -> void:
	var path := "user://typed_rows_correct.csv"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("Id,ItemLevel,Dyn,Name\n0,1,5,a\n1,2,6,b\n2,3,7,c\n")
	f.close()
	var hooks: Script = load("res://item_hooks.gd")
	var objects: Array = DataRowsBench.load_objects(path, hooks)
	_check("sink_rows", objects.size() == 3)
	_check("sink_setter_runs", objects.size() == 3 and objects[2].ItemLevel == 6 and objects[2].set_calls == 1)
	_check("sink_set_override_runs", objects.size() == 3 and objects[2].store.get("Dyn", 0) == 70)
	var arr := _typed_array(hooks)
	DataTable.load_array(path, arr)
	_check("load_array_setter_runs", arr.size() == 3 and arr[1].ItemLevel == 4)
	_check("load_array_set_override_runs", arr.size() == 3 and arr[1].store.get("Dyn", 0) == 60)
	# Hot reload: the same script object gets a new property between two loads.
	var script := GDScript.new()
	script.source_code = "extends Resource
@export var Id: int = 0
"
	script.reload()
	var first: Array = DataRowsBench.load_objects(path, script)
	_check("reload_first_load", first.size() == 3 and first[2].Id == 2 and not ("Name" in first[2]))
	first.clear()
	script.source_code = "extends Resource
@export var Id: int = 0
@export var Name: String = \"\"
"
	script.reload()
	var second: Array = DataRowsBench.load_objects(path, script)
	_check("reload_second_load_sees_new_property", second.size() == 3 and second[2].Name == "c")
	var arr2 := _typed_array(script)
	DataTable.load_array(path, arr2)
	_check("reload_load_array_sees_new_property", arr2.size() == 3 and arr2[0].Name == "a")
	DirAccess.remove_absolute(path)
