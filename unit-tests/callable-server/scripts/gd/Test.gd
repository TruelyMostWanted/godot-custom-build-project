extends FeatureTest
## Full API test of Callable Server (CallableServer, NamedCall, NamedCalls, CallableButton and the project setting).
## Same tests as scripts/cs/Test.cs. The error check prints the expected WARNING and ERRORs (also empty name, null and duplicate callables) by design.

var _executed: Array[String] = []
var _last_source: Object = null


func _run_tests() -> void:
	_test_register_and_priority()
	_test_names_and_callables()
	_test_unregister()
	_test_freed_objects()
	_test_named_call_modes()
	_test_append_source()
	_test_named_calls()
	_test_callable_button()
	_test_project_setting()
	_test_expected_errors()
	CallableServer.unregister_all(self)


func _tag(tag: String) -> String:
	return tag


func _record(tag: String) -> void:
	_executed.append(tag)


func _take_source(source: Object) -> void:
	_last_source = source


func _add(a: int, b: int) -> int:
	return a + b


func _test_register_and_priority() -> void:
	CallableServer.register_callable(&"test/order", (func() -> String: return _tag("p5")), 5)
	CallableServer.register_callable(&"test/order", (func() -> String: return _tag("p0a")))
	CallableServer.register_callable(&"test/order", (func() -> String: return _tag("p0b")), 0)
	CallableServer.register_callable(&"test/order", (func() -> String: return _tag("p-1")), -1)
	var all: Array = CallableServer.call_all_named(&"test/order")
	expect_equal(all, ["p-1", "p0a", "p0b", "p5"], "call_all_named runs by priority, ties in registration order")
	expect_equal(CallableServer.call_named(&"test/order"), "p-1", "call_named runs only the first callable")
	expect(CallableServer.register_callable(&"test/ok", _tag.bind("x")) > 0, "register returns an id above 0")


func _test_names_and_callables() -> void:
	var names: PackedStringArray = CallableServer.get_names()
	var sorted_names: PackedStringArray = names.duplicate()
	sorted_names.sort()
	expect_equal(names, sorted_names, "get_names is sorted")
	expect(CallableServer.has(&"test/order"), "has is true for a registered name")
	expect(not CallableServer.has(&"test/none"), "has is false for an unknown name")
	var callables: Array[Callable] = CallableServer.get_callables(&"test/order")
	expect_equal(callables.size(), 4, "get_callables returns four callables")
	expect_equal(callables[0].call(), "p-1", "get_callables is in call order")


func _test_unregister() -> void:
	var lambda_id: int = CallableServer.register_callable(&"test/lambda", func() -> String: return "lambda")
	expect(CallableServer.unregister_callable(&"test/lambda", lambda_id), "unregister by id removes a lambda")
	expect(not CallableServer.unregister_callable(&"test/lambda", lambda_id), "unregister returns false for a removed id")
	var other: Callable = _tag.bind("other")
	CallableServer.register_callable(&"test/by_callable", other)
	expect(CallableServer.unregister_callable(&"test/by_callable", other), "unregister by callable removes it")
	expect_equal(CallableServer.get_callables(&"test/by_callable").size(), 0, "no callable left after unregister by callable")
	var helper: Node = Node.new()
	CallableServer.register_callable(&"test/all", Callable(helper, "get_class"))
	CallableServer.register_callable(&"test/all", Callable(helper, "get_instance_id"))
	CallableServer.register_callable(&"test/all_other", _tag.bind("kept"))
	expect_equal(CallableServer.unregister_all(helper), 2, "unregister_all removes the entries of one object")
	expect_equal(CallableServer.get_callables(&"test/all_other").size(), 1, "unregister_all keeps other objects")
	helper.free()


func _test_freed_objects() -> void:
	var doomed: Node = Node.new()
	CallableServer.register_callable(&"test/freed", Callable(doomed, "get_class"))
	expect(CallableServer.has(&"test/freed"), "has is true while the object lives")
	doomed.free()
	expect(not CallableServer.has(&"test/freed"), "has is false after the object was freed")


func _test_named_call_modes() -> void:
	CallableServer.register_callable(&"test/mode", (func() -> void: _record("m1")))
	CallableServer.register_callable(&"test/mode", (func() -> void: _record("m2")))
	var call_all: NamedCall = NamedCall.new()
	call_all.call_name = &"test/mode"
	expect_equal(call_all.mode, NamedCall.CALL_ALL, "mode defaults to CALL_ALL")
	expect_equal(call_all.run(), OK, "run returns OK")
	expect_equal(_executed.size(), 2, "CALL_ALL calls every callable")
	_executed.clear()
	var call_first: NamedCall = NamedCall.new()
	call_first.call_name = &"test/mode"
	call_first.mode = NamedCall.CALL_FIRST
	expect_equal(call_first.run(), OK, "run with CALL_FIRST returns OK")
	expect_equal(_executed, ["m1"], "CALL_FIRST calls only the first callable")
	_executed.clear()


func _test_append_source() -> void:
	CallableServer.register_callable(&"test/source", Callable(self, "_take_source"))
	var sourced: NamedCall = NamedCall.new()
	sourced.call_name = &"test/source"
	sourced.append_source = true
	expect_equal(sourced.run(self), OK, "run with append_source returns OK")
	expect(_last_source == self, "append_source passes the source as last argument")
	expect_equal(NamedCall.new().append_source, false, "append_source defaults to false")


func _test_named_calls() -> void:
	var first: NamedCall = NamedCall.new()
	first.call_name = &"test/mode"
	var list: Array[NamedCall] = [first]
	var calls: NamedCalls = NamedCalls.new()
	calls.calls = list
	expect_equal(calls.calls.size(), 1, "calls holds one NamedCall")
	expect_equal(calls.run(), OK, "NamedCalls.run returns OK")
	expect_equal(_executed.size(), 2, "NamedCalls.run runs the calls of the NamedCall")
	_executed.clear()


func _test_callable_button() -> void:
	CallableServer.register_callable(&"test/button", Callable(self, "_take_source"))
	var press: NamedCall = NamedCall.new()
	press.call_name = &"test/button"
	press.append_source = true
	var press_list: Array[NamedCall] = [press]
	var button_calls: NamedCalls = NamedCalls.new()
	button_calls.calls = press_list
	var button: CallableButton = CallableButton.new()
	button.calls = button_calls
	_last_source = null
	button.press()
	expect(_last_source == button, "pressing a CallableButton runs its calls with the button as source")
	button.free()


func _test_project_setting() -> void:
	expect(ProjectSettings.has_setting("application/callables/declared_names"), "declared names setting exists")
	expect_equal(ProjectSettings.get_setting("application/callables/declared_names"), PackedStringArray(), "no call name is declared by default")
	expect(not ProjectSettings.has_setting("application/callable_server/names"), "the old key is moved at load")
	expect(not ProjectSettings.has_setting("application/callable_server/declared_call_names"), "the 0.3.0 key is moved at load")


func _test_expected_errors() -> void:
	# EXPECTED ERRORS: the lines below print a WARNING (unknown name) and ERRORs (wrong argument count, empty name, null and duplicate callable) by design.
	# The console check classifies them as expected.
	expect_equal(CallableServer.call_named(&"test/missing"), null, "call_named returns null for an unknown name")
	expect_equal(CallableServer.call_all_named(&"test/missing").size(), 0, "call_all_named returns [] for an unknown name")
	var missing: NamedCall = NamedCall.new()
	missing.call_name = &"test/missing"
	expect_equal(missing.run(), ERR_UNAVAILABLE, "NamedCall.run returns ERR_UNAVAILABLE for an unknown name")
	CallableServer.register_callable(&"test/add", Callable(self, "_add"))
	expect_equal(CallableServer.call_named(&"test/add", [1]), null, "wrong argument count returns null")
	var wrong: NamedCall = NamedCall.new()
	wrong.call_name = &"test/add"
	wrong.arguments = [1]
	expect_equal(wrong.run(), ERR_INVALID_PARAMETER, "NamedCall.run returns ERR_INVALID_PARAMETER on a call error")
	var failing_list: Array[NamedCall] = [missing, wrong]
	var failing: NamedCalls = NamedCalls.new()
	failing.calls = failing_list
	expect_equal(failing.run(), ERR_UNAVAILABLE, "NamedCalls.run returns the first error")
	expect_equal(CallableServer.register_callable(&"", _tag.bind("x")), 0, "register returns 0 for an empty name")
	expect_equal(CallableServer.register_callable(&"test/null", Callable()), 0, "register returns 0 for a null callable")
	var twice := Callable(self, "_add")
	CallableServer.register_callable(&"test/twice", twice)
	expect_equal(CallableServer.register_callable(&"test/twice", twice), 0, "register returns 0 for a duplicate callable")
	CallableServer.unregister_callable(&"test/twice", twice)
