extends Node
## Benchmark of Callable Server: call_named against Callable.callv, 100000 calls each. Prints the ratio.
## Expected and measured values: the Measurements section of the wiki guide and issue #599.

const COUNT: int = 100000


func _ready() -> void:
	CallableServer.register_callable(&"bench/add", _add)
	var add: Callable = _add
	var server_start: int = Time.get_ticks_usec()
	for _i: int in COUNT:
		CallableServer.call_named(&"bench/add", [1, 2])
	var server_usec: int = Time.get_ticks_usec() - server_start
	var direct_start: int = Time.get_ticks_usec()
	for _i: int in COUNT:
		add.callv([1, 2])
	var direct_usec: int = Time.get_ticks_usec() - direct_start
	var ratio: float = float(server_usec) / float(direct_usec)
	print("call_named: ", server_usec, " us, Callable.callv: ", direct_usec, " us, ratio: ", snappedf(ratio, 0.01))
	CallableServer.unregister_all(self)
	get_tree().quit()


func _add(a: int, b: int) -> int:
	return a + b
