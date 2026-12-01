extends Node
## Minimal example of Callable Server: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Callable-Server

const RES := "res://callable-server/resources/"


func _ready() -> void:
	# Register a callable under a name. Lower priority runs first.
	var id: int = CallableServer.register_callable(&"shop/buy", _buy, 10)
	print("Registered id: ", id)

	# Call the first live callable under the name.
	var first: Variant = CallableServer.call_named(&"shop/buy", [1001, 2])
	print("call_named: ", first)

	# Call all callables under the name; the results come in call order.
	var results: Array = CallableServer.call_all_named(&"shop/buy", [1001, 2])
	print("call_all_named: ", results)

	# Unregister by id.
	var removed: bool = CallableServer.unregister_callable(&"shop/buy", id)
	print("unregister: ", removed)

	# A NamedCall resource, run from code.
	CallableServer.register_callable(&"shop/buy", _buy)
	var buy: NamedCall = NamedCall.new()
	buy.call_name = &"shop/buy"
	buy.arguments = [1001, 2]
	print("NamedCall.run: ", buy.run(self))

	# A shared NamedCalls resource from the project.
	var calls: NamedCalls = load(RES + "buy_calls.tres")
	print("NamedCalls.run: ", calls.run())

	# A CallableButton created in code: pressing it runs its calls.
	var button: CallableButton = CallableButton.new()
	button.calls = calls
	add_child(button)
	button.press()

	CallableServer.unregister_all(self)
	get_tree().quit()


func _buy(item: int, amount: int) -> int:
	return item * amount
