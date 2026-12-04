extends Node
## Benchmark for #689: work on the calling thread before threaded saving. Not a check; quits itself.
## Per size (1, 8, 64 MiB of packed data, 10000 built-in subresources: a third plain, a third GDScript, a third C#):
## duplicate_deep(), save() uncompressed, save() with FLAG_COMPRESS, FileAccess.store_buffer() of the saved bytes.
## Prints: BENCH <lang> <size>MiB <case> median_usec=<n> worst_usec=<n>

const SUBS: int = 10000
const WARMUP: int = 2
const RUNS: int = 9
const MEDIAN: int = 4 # RUNS / 2
const SIZES_MIB: Array[int] = [1, 8, 64]
const PATH: String = "user://bench_gd.res"
const PATH_Z: String = "user://bench_gd_z.res"
const PATH_RAW: String = "user://bench_gd_raw.bin"


func _ready() -> void:
	var cs_script: Script = load("res://threaded-save-bench/scripts/cs/ThreadedSaveSubCs.cs")
	for mib in SIZES_MIB:
		var root: Resource = _build(mib, cs_script)
		if ResourceSaver.save(root, PATH) != OK or ResourceSaver.save(root, PATH_Z, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("save failed, case aborted")
			get_tree().quit(1)
			return
		_bench(mib, "duplicate_deep", func() -> void: root.duplicate_deep())
		_bench(mib, "save_uncompressed", func() -> void: ResourceSaver.save(root, PATH))
		_bench(mib, "save_compress", func() -> void: ResourceSaver.save(root, PATH_Z, ResourceSaver.FLAG_COMPRESS))
		ResourceSaver.save(root, PATH)
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(PATH)
		print("INFO gd %dMiB saved_bytes=%d" % [mib, bytes.size()])
		_bench(mib, "disk_store_buffer", func() -> void: _store(bytes))
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH_Z)
	DirAccess.remove_absolute(PATH_RAW)
	get_tree().quit()


func _store(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(PATH_RAW, FileAccess.WRITE)
	if file == null:
		push_error("open failed, case aborted")
		return
	file.store_buffer(bytes)
	file.close()


func _build(mib: int, cs_script: Script) -> Resource:
	var root: Resource = Resource.new()
	root.set_meta("data", Crypto.new().generate_random_bytes(mib * 1024 * 1024))
	var subs: Array = []
	for i in SUBS:
		var sub: Resource
		match i % 3:
			0:
				sub = Resource.new()
			1:
				sub = ThreadedSaveSubGd.new()
			_:
				sub = cs_script.new()
		if sub.get_script() == null:
			sub.set_meta("id", i)
		else:
			sub.set("id", i + 1)
			sub.set("label", "sub" + str(i))
		subs.append(sub)
	root.set_meta("subs", subs)
	return root


func _bench(mib: int, case_name: String, body: Callable) -> void:
	var times: Array[int] = []
	for run in WARMUP + RUNS:
		var start: int = Time.get_ticks_usec()
		body.call()
		var elapsed: int = Time.get_ticks_usec() - start
		if run >= WARMUP:
			times.append(elapsed)
	times.sort()
	print("BENCH gd %dMiB %s median_usec=%d worst_usec=%d" % [mib, case_name, times[MEDIAN], times[RUNS - 1]])
