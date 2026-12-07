extends Node
## Minimal example of Http Server: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Http-Server

var server := HTTPServer.new()


func _ready() -> void:
	# Answer a route
	server.add_route(HTTPClient.METHOD_GET, "/callback", _on_callback)
	var error := server.listen(0)
	print("listen: ", error_string(error))

	# Ask it once from the same process (the engine polls the server every frame)
	var client := HTTPClient.new()
	client.connect_to_host("127.0.0.1", server.get_local_port())
	while client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		client.poll()
		await get_tree().process_frame
	client.request(HTTPClient.METHOD_GET, "/callback?code=abc", ["Host: localhost"])
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		await get_tree().process_frame
	var body := PackedByteArray()
	while client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		body.append_array(client.read_response_body_chunk())
		await get_tree().process_frame
	print("response: ", client.get_response_code(), " ", body.get_string_from_utf8())
	server.stop()
	get_tree().quit()


func _on_callback(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	response.send_text(200, "Signed in as %s" % request.query.get("code", ""))
