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
	print("response: ", await _ask("/callback?code=abc", null))
	server.stop()

	# HTTPS: the game makes its own key and self-signed certificate
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var certificate := crypto.generate_self_signed_certificate(key, "CN=localhost")
	error = server.listen(0, "127.0.0.1", TLSOptions.server(key, certificate))
	print("listen with TLS: ", error_string(error))
	# A client that trusts this certificate; client_unsafe() skips the check for this example only
	print("response over HTTPS: ", await _ask("/callback?code=abc", TLSOptions.client_unsafe()))
	server.stop()
	get_tree().quit()


func _on_callback(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	response.send_text(200, "Signed in as %s (secure: %s)" % [request.query.get("code", ""), request.secure])


func _ask(path: String, tls_options: TLSOptions) -> String:
	var client := HTTPClient.new()
	client.connect_to_host("127.0.0.1", server.get_local_port(), tls_options)
	while client.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		client.poll()
		await get_tree().process_frame
	client.request(HTTPClient.METHOD_GET, path, ["Host: localhost"])
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		await get_tree().process_frame
	var body := PackedByteArray()
	while client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		body.append_array(client.read_response_body_chunk())
		await get_tree().process_frame
	return "%d %s" % [client.get_response_code(), body.get_string_from_utf8()]
