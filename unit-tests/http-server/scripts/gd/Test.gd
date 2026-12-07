extends FeatureTest
## Full API test of Http Server. Every input is sent as raw bytes over StreamPeerTCP (HTTPClient cannot send malformed requests).
## Timeouts are shortened on the server (1 to 2 s instead of 10 s, 40 s await shortened to 3 s); the behaviour is the same.
## Same tests as scripts/cs/Test.cs.

const GOOD := "GET /hello HTTP/1.1\r\nHost: localhost\r\n\r\n"

var _server: HTTPServer
var _port: int = 0
var _calls: int = 0
var _codes: Array = []
var _held: Array = []
var _order: Array = []
var _last_request: HTTPServerRequest
var _kept: HTTPServerResponse
var _unmatched: Array = []
var _elapsed: float = 0.0


func _run_tests() -> void:
	_test_static_and_properties()
	await _test_parser_rows()
	await _test_routes_and_request()
	await _test_response()
	await _test_timeouts()
	await _test_connection_limits()
	await _test_same_frame_order()
	await _test_stalled_reader()
	await _test_stop_and_free_in_handler()
	await _test_allowed_hosts_warning()
	await _test_backlog()
	await _test_tls()
	await _test_keep_alive()
	await _test_limit_per_address()
	await _test_send_file()


func _start() -> void:
	_server = HTTPServer.new()
	# These cases read until the server closes; _test_keep_alive() covers kept connections.
	_server.keep_alive = false
	# The connection-limit cases open up to 50 clients from 127.0.0.1; _test_limit_per_address() covers the limit.
	_server.max_connections_per_address = 0
	_calls = 0
	_codes = []
	_held = []
	_unmatched = []
	_server.request_failed.connect(func(_address: String, status: int) -> void: _codes.append(status))
	_server.request_received.connect(_on_unmatched)
	_server.add_route(HTTPClient.METHOD_GET, "/hello", _on_hello)
	_server.add_route(HTTPClient.METHOD_POST, "/echo", _on_hello)
	_server.add_route(HTTPClient.METHOD_GET, "/slow", _on_slow)
	_server.add_route(HTTPClient.METHOD_GET, "/order", _on_order)
	_server.add_route(HTTPClient.METHOD_GET, "/stop", _on_stop)
	_server.add_route(HTTPClient.METHOD_GET, "/free", _on_free)
	_server.add_route(HTTPClient.METHOD_POST, "/items/{id}", _on_item)
	expect_equal(_server.listen(0), OK, "listen(0) returns OK")
	_port = _server.get_local_port()


func _on_hello(_request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_calls += 1
	response.send_text(200, "hi")


func _on_slow(_request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_calls += 1
	_held.append(response)


func _on_order(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_order.append(int(request.query["i"]))
	response.send_text(200, "ok")


func _on_stop(_request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_kept = response
	_server.stop()


func _on_free(_request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_kept = response
	_server = null


func _on_item(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_last_request = request
	response.set_header("X-Test", "1")
	response.send_json(201, {"id": request.parameters["id"], "text": request.get_text()})


func _on_unmatched(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
	_unmatched.append(request.path)
	response.send_text(202, "unmatched")


## Opens a client and sends raw text.
func _open(raw: String) -> StreamPeerTCP:
	var client := StreamPeerTCP.new()
	client.connect_to_host("127.0.0.1", _port)
	while client.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		await get_tree().process_frame
		client.poll()
	if raw != "":
		client.put_data(raw.to_utf8_buffer())
	return client


## Reads until the server closes or the time is over; sets _elapsed.
func _read(client: StreamPeerTCP, seconds: float = 3.0) -> String:
	var text := ""
	var start := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - start) / 1000.0 < seconds:
		await get_tree().process_frame
		client.poll()
		if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var count := client.get_available_bytes()
		if count > 0:
			text += client.get_data(count)[1].get_string_from_utf8()
	_elapsed = (Time.get_ticks_msec() - start) / 1000.0
	return text


func _ask(raw: String) -> String:
	var client: StreamPeerTCP = await _open(raw)
	var text: String = await _read(client)
	client.disconnect_from_host()
	return text


func _status(text: String) -> int:
	return text.get_slice(" ", 1).to_int()


func _test_static_and_properties() -> void:
	expect(HTTPServer.is_available(), "is_available() is true on desktop")
	var server := HTTPServer.new()
	expect_equal(server.allowed_hosts, PackedStringArray(["localhost", "127.0.0.1"]), "allowed_hosts default")
	expect_equal(server.max_connections, 32, "max_connections default")
	expect_equal(server.max_header_size, 8192, "max_header_size default")
	expect_equal(server.max_body_size, 1048576, "max_body_size default")
	expect_equal(server.request_timeout, 10.0, "request_timeout default")
	expect_equal(server.response_timeout, 30.0, "response_timeout default")
	server.max_connections = 5
	expect_equal(server.max_connections, 5, "max_connections setter")
	expect_equal(server.get_local_port(), 0, "get_local_port() is 0 before listen()")
	expect_equal(server.listen(0), OK, "listen(0)")
	expect(server.get_local_port() > 0, "port 0 gives a free port, get_local_port() is %d (this platform)" % server.get_local_port())
	server.poll()
	server.stop()
	expect_equal(server.get_local_port(), 0, "get_local_port() is 0 after stop()")


func _test_parser_rows() -> void:
	_start()
	var text: String = await _ask(GOOD)
	expect_equal(_status(text), 200, "valid GET: 200")
	expect(text.ends_with("hi"), "valid GET: body")
	expect(text.contains("Connection: close"), "valid GET: Connection: close")
	var calls := _calls
	text = await _ask("GET /hello HTTP/1.1\r\nHost: localhost\r\nX: " + "a".repeat(9000) + "\r\n\r\n")
	expect_equal(_status(text), 431, "9000 bytes of headers: 431")
	text = await _ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 2000000\r\n\r\n")
	expect_equal(_status(text), 413, "Content-Length 2000000: 413 before any body byte")
	expect_equal(_status(await _ask("GET /hello HTTP/1.1\nHost: localhost\n\n")), 400, "bare LF line end: 400")
	expect_equal(_status(await _ask("GET hello HTTP/1.1\r\nHost: localhost\r\n\r\n")), 400, "target without /: 400")
	expect_equal(_status(await _ask("GET /hello HTTP/1.1\r\n\r\n")), 400, "missing Host: 400")
	expect_equal(_status(await _ask("GET /hello HTTP/1.0\r\n\r\n")), 400, "missing Host on 1.0: 400")
	expect_equal(_status(await _ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: x\r\n\r\n")), 400, "non-numeric Content-Length: 400")
	expect_equal(_status(await _ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 1\r\nContent-Length: 1\r\n\r\nx")), 400, "duplicate Content-Length: 400")
	expect_equal(_status(await _ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 1\r\nTransfer-Encoding: chunked\r\n\r\nx")), 400, "Content-Length with Transfer-Encoding: 400")
	expect_equal(_status(await _ask("GET /a/../hello HTTP/1.1\r\nHost: localhost\r\n\r\n")), 400, "path segment '..': 400")
	expect_equal(_status(await _ask("GET /a%2Fb HTTP/1.1\r\nHost: localhost\r\n\r\n")), 400, "path segment decoding to '/': 400")
	expect_equal(_status(await _ask("GET /hello HTTP/2.0\r\nHost: localhost\r\n\r\n")), 505, "HTTP/2.0: 505")
	expect_equal(_status(await _ask("BREW /hello HTTP/1.1\r\nHost: localhost\r\n\r\n")), 501, "unknown method: 501")
	expect_equal(_status(await _ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nTransfer-Encoding: chunked\r\n\r\n")), 411, "Transfer-Encoding alone: 411")
	expect_equal(_calls, calls, "no handler was called by any rejected request")
	text = await _ask("GET /hello HTTP/1.1\r\nHost: evil.example\r\n\r\n")
	expect_equal(_status(text), 403, "Host evil.example: 403")
	expect_equal(_status(await _ask("GET /hello HTTP/1.1\r\nHost: LOCALHOST:8080\r\n\r\n")), 200, "Host LOCALHOST:8080 is served")
	_server.allowed_hosts = PackedStringArray()
	expect_equal(_status(await _ask("GET /hello HTTP/1.1\r\nHost: evil.example\r\n\r\n")), 200, "empty allowed_hosts: evil.example is served")
	_server.allowed_hosts = PackedStringArray(["localhost", "127.0.0.1"])
	text = await _ask("GET /missing HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 202, "unmatched path: request_received answered")
	expect_equal(_unmatched, ["/missing"], "request_received got the path")
	text = await _ask("OPTIONS /hello HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 202, "OPTIONS without a route: request_received, no 405")
	text = await _ask("POST /hello HTTP/1.1\r\nHost: localhost\r\nContent-Length: 0\r\n\r\n")
	expect_equal(_status(text), 405, "path matches with another method: 405")
	expect(text.contains("Allow: GET"), "405 carries Allow: GET")
	text = await _ask("HEAD /hello HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 200, "HEAD uses the GET route")
	expect(not text.ends_with("hi"), "HEAD drops the body")
	for status in [400, 403, 411, 413, 431, 501, 505]:
		expect(_codes.has(status), "request_failed fired for %d" % status)
	expect(not _codes.has(404) and not _codes.has(405), "request_failed did not fire for 404 and 405")
	_server.request_received.disconnect(_on_unmatched)
	expect_equal(_status(await _ask("GET /missing HTTP/1.1\r\nHost: localhost\r\n\r\n")), 404, "nothing connected: 404")
	var client: StreamPeerTCP = await _open("POST /echo HTTP/1.1\r\nHost: localhost\r\nExpect: 100-continue\r\nContent-Length: 2\r\n\r\n")
	text = await _read(client, 0.5)
	expect(text.begins_with("HTTP/1.1 100"), "Expect: 100-continue gets 100 Continue")
	client.put_data("ok".to_utf8_buffer())
	text = await _read(client)
	expect_equal(_status(text), 200, "after the body: 200")
	_server.stop()


func _test_routes_and_request() -> void:
	_start()
	var body := '{"a":1}'
	var raw := "POST /items/a%20b?code=x%20y&flag&plus=a+b HTTP/1.1\r\nHost: localhost\r\nX-Dup: 1\r\nX-Dup: 2\r\nContent-Length: " + str(body.length()) + "\r\n\r\n" + body
	var text: String = await _ask(raw)
	expect_equal(_status(text), 201, "route with {id}: 201")
	expect(text.contains("X-Test: 1"), "set_header() is sent")
	expect(text.contains("application/json"), "send_json() sets the content type")
	var request := _last_request
	expect_equal(request.method, HTTPClient.METHOD_POST, "request.method")
	expect_equal(request.path, "/items/a b", "request.path is decoded")
	expect_equal(request.parameters["id"], "a b", "request.parameters decodes the segment")
	expect_equal(request.query["code"], "x y", "request.query decodes")
	expect_equal(request.query["plus"], "a b", "request.query: + is a space")
	expect_equal(request.query_string, "code=x%20y&flag&plus=a+b", "request.query_string")
	expect_equal(request.get_text(), body, "get_text()")
	expect_equal(request.body, body.to_utf8_buffer(), "request.body")
	expect_equal(request.get_json(), {"a": 1.0}, "get_json()")
	expect_equal(request.get_header("HOST"), "localhost", "get_header() is case-insensitive")
	expect_equal(request.get_header("x-none", "dflt"), "dflt", "get_header() default")
	expect_equal(request.headers["x-dup"], "1, 2", "repeated headers are joined")
	expect(request.raw_headers.has("Host: localhost"), "raw_headers keeps the line as received")
	expect_equal(request.remote_address, "127.0.0.1", "request.remote_address")
	expect(request.remote_port > 0, "request.remote_port")
	text = await _ask("POST /items/1 HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 7\r\n\r\na=1&b=2")
	expect_equal(_last_request.get_form(), {"a": "1", "b": "2"}, "get_form()")
	_server.add_route(HTTPClient.METHOD_GET, "/hello", func(_r: HTTPServerRequest, s: HTTPServerResponse) -> void: s.send_text(200, "replaced"))
	expect((await _ask(GOOD)).ends_with("replaced"), "add_route() with the same method and pattern replaces")
	_server.remove_route(HTTPClient.METHOD_GET, "/hello")
	_server.request_received.disconnect(_on_unmatched)
	expect_equal(_status(await _ask(GOOD)), 404, "remove_route(): 404")
	_server.stop()


func _test_response() -> void:
	_start()
	var holder := []
	_server.add_route(HTTPClient.METHOD_GET, "/resp", func(_r: HTTPServerRequest, s: HTTPServerResponse) -> void:
		holder.append(s.set_header("X-Good", "a"))
		holder.append(s.add_header("Set-Cookie", "a=1"))
		holder.append(s.add_header("Set-Cookie", "b=2"))
		holder.append(s.is_sent())
		holder.append(s.send(200, "raw".to_utf8_buffer(), "text/x-raw"))
		holder.append(s.is_sent())
		holder.append(s.send(200))
	)
	var text: String = await _ask("GET /resp HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(holder[0], OK, "set_header() returns OK")
	expect_equal(holder[1], OK, "add_header() returns OK")
	expect_equal(holder[3], false, "is_sent() before send()")
	expect_equal(holder[4], OK, "send() returns OK")
	expect_equal(holder[5], true, "is_sent() after send()")
	expect(holder[6] != OK, "second send() fails")
	expect(text.contains("Set-Cookie: a=1") and text.contains("Set-Cookie: b=2"), "add_header() keeps both headers")
	expect(text.contains("text/x-raw") and text.ends_with("raw"), "send() content type and body")
	expect(text.contains("X-Good: a"), "set_header() is sent")
	_server.stop()


func _test_timeouts() -> void:
	_start()
	_server.request_timeout = 1.0
	var client: StreamPeerTCP = await _open("G")
	var start := Time.get_ticks_msec()
	var text := ""
	var last_byte := start
	while Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
		client.poll()
		if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var count := client.get_available_bytes()
		if count > 0:
			text += client.get_data(count)[1].get_string_from_utf8()
		if Time.get_ticks_msec() - last_byte >= 400:
			client.put_data("E".to_utf8_buffer())
			last_byte = Time.get_ticks_msec()
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	expect_equal(_status(text), 408, "a client sending a byte every 0.4 s gets 408")
	expect(seconds > 0.9 and seconds < 1.3, "408 about request_timeout (1 s) after connecting. Expected | Measured: 1.0 s | %.2f s" % seconds)
	expect(_codes.has(408), "request_failed fired for 408")
	_server.max_connections = 1
	var first: StreamPeerTCP = await _open("G")
	var second: StreamPeerTCP = await _open(GOOD)
	await get_tree().create_timer(0.5).timeout
	second.poll()
	expect_equal(second.get_available_bytes(), 0, "max_connections = 1: the second client waits")
	text = await _read(first)
	expect_equal(_status(text), 408, "max_connections = 1: the first gets 408")
	text = await _read(second, 1.0)
	expect_equal(_status(text), 200, "max_connections = 1: the second is answered right after the 408")
	_server.max_connections = 32
	_server.response_timeout = 1.0
	_codes = []
	text = await _ask("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 500, "a handler that never sends: 500")
	expect(_elapsed > 0.9 and _elapsed < 1.8, "500 after response_timeout. Expected | Measured: 1.0 s | %.2f s" % _elapsed)
	expect_equal(_codes, [500], "request_failed(address, 500)")
	_server.response_timeout = 0.0
	_codes = []
	_held = []
	client = await _open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n")
	await get_tree().create_timer(3.0).timeout
	expect_equal(_codes, [], "response_timeout = 0: no 500 (3 s stand in for 40 s)")
	_held[0].send_text(200, "late")
	text = await _read(client)
	expect(text.ends_with("late"), "send() after an await arrives")
	_server.stop()


func _test_connection_limits() -> void:
	_start()
	_server.response_timeout = 0.0
	var clients: Array = []
	for index in 33:
		clients.append(await _open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n"))
	await get_tree().create_timer(0.5).timeout
	expect_equal(_held.size(), 32, "32 connections held: 32 handlers called")
	clients[32].poll()
	expect_equal(clients[32].get_available_bytes(), 0, "client 33 gets no answer and no 503")
	_held[0].send_text(200, "first")
	await get_tree().create_timer(0.5).timeout
	expect_equal(_held.size(), 33, "client 33 is served once one of the 32 is sent")
	_held[32].send_text(200, "last")
	var text: String = await _read(clients[32], 1.0)
	expect(text.ends_with("last"), "client 33 is answered")
	for response in _held:
		response.send_text(200, "x")
	_server.stop()


func _test_same_frame_order() -> void:
	_start()
	_order = []
	var clients: Array = []
	for index in 32:
		clients.append(await _open(""))
	for index in 32:
		clients[index].put_data(("GET /order?i=%d HTTP/1.1\r\nHost: localhost\r\n\r\n" % index).to_utf8_buffer())
	var answered := 0
	for client: StreamPeerTCP in clients:
		if _status(await _read(client, 2.0)) == 200:
			answered += 1
	expect_equal(answered, 32, "32 clients in the same frame: all answered")
	var expected: Array = range(32)
	expect_equal(_order, expected, "answered in order of arrival")
	_server.stop()


func _test_stalled_reader() -> void:
	_start()
	_server.request_timeout = 2.0
	_server.add_route(HTTPClient.METHOD_GET, "/big", func(_r: HTTPServerRequest, s: HTTPServerResponse) -> void:
		var body := PackedByteArray()
		body.resize(8 * 1024 * 1024)
		s.send(200, body)
	)
	var client: StreamPeerTCP = await _open("GET /big HTTP/1.1\r\nHost: localhost\r\n\r\n")
	var start := Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	var longest := 0
	while not _codes.has(0) and Time.get_ticks_msec() - start < 6000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		longest = maxi(longest, now - last)
		last = now
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	if _codes.has(0):
		expect(seconds > 1.8 and seconds < 3.0, "8 MiB never read: closed request_timeout (2 s) after send(), request_failed status 0. Expected | Measured: 2.0 s | %.2f s" % seconds)
	else:
		print("  INFO  %s: the kernel took the 8 MiB without a stall, the write timeout cannot be triggered here (not covered on this platform)" % OS.get_name())
	expect(longest < 100000, "longest frame while sending 8 MiB. Expected | Measured: below 100 ms | %.2f ms" % (longest / 1000.0))
	client.disconnect_from_host()
	_server.stop()


func _test_stop_and_free_in_handler() -> void:
	_start()
	var port := _port
	var client: StreamPeerTCP = await _open("GET /stop HTTP/1.1\r\nHost: localhost\r\n\r\n")
	await _read(client, 1.0)
	expect_equal(_server.get_local_port(), 0, "stop() inside a handler: no crash, stopped")
	expect_equal(_kept.send_text(200, "x"), ERR_UNAVAILABLE, "send() after stop() returns ERR_UNAVAILABLE")
	var probe := StreamPeerTCP.new()
	probe.connect_to_host("127.0.0.1", port)
	await get_tree().create_timer(0.5).timeout
	probe.poll()
	expect(probe.get_status() != StreamPeerTCP.STATUS_CONNECTED, "stop() inside a handler: port closed")
	_start()
	port = _port
	client = await _open("GET /free HTTP/1.1\r\nHost: localhost\r\n\r\n")
	await _read(client, 1.0)
	expect_equal(_server, null, "last reference dropped inside the handler: no crash")
	probe = StreamPeerTCP.new()
	probe.connect_to_host("127.0.0.1", port)
	await get_tree().create_timer(0.5).timeout
	probe.poll()
	expect(probe.get_status() != StreamPeerTCP.STATUS_CONNECTED, "freed server: port closed")


func _test_allowed_hosts_warning() -> void:
	# Console check: exactly two warnings for the first two listen() calls, none after (R22 reads the output).
	var server := HTTPServer.new()
	print("-- warning check: expect 2 warnings (default allowed_hosts on '*'), then none")
	server.listen(0, "*")
	server.stop()
	server.listen(0, "*")
	server.stop()
	server.allowed_hosts = PackedStringArray()
	server.listen(0, "*")
	server.stop()
	server.allowed_hosts = PackedStringArray(["example"])
	server.listen(0, "*")
	server.stop()
	server.allowed_hosts = PackedStringArray(["localhost", "127.0.0.1"])
	server.listen(0, "127.0.0.1")
	server.stop()
	print("-- warning check done")
	expect(true, "listen(0, '*') warning lines are checked in the console")


func _test_backlog() -> void:
	_start()
	_server.response_timeout = 0.0
	var connected := 0
	var clients: Array = []
	for index in 50:
		var client := StreamPeerTCP.new()
		client.connect_to_host("127.0.0.1", _port)
		clients.append(client)
	await get_tree().create_timer(1.0).timeout
	for client: StreamPeerTCP in clients:
		client.poll()
		if client.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			connected += 1
	print("  INFO  backlog on %s: %d of 50 clients connected (client 41 and above beyond 32 + backlog 8)" % [OS.get_name(), connected])
	expect(connected > 0, "clients connect while 32 are held, no crash")
	for response in _held:
		response.send_text(200, "x")
	_server.stop()


## HTTPS GET with HTTPClient (certificate not checked); returns [status, body], status 0 on failure.
func _https_get(path: String) -> Array:
	var client := HTTPClient.new()
	client.connect_to_host("127.0.0.1", _port, TLSOptions.client_unsafe())
	var start := Time.get_ticks_msec()
	var sent := false
	var body := PackedByteArray()
	while Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
		client.poll()
		var status := client.get_status()
		if status == HTTPClient.STATUS_CONNECTED and not sent:
			client.request(HTTPClient.METHOD_GET, path, ["Host: localhost"])
			sent = true
		elif status == HTTPClient.STATUS_BODY:
			body.append_array(client.read_response_body_chunk())
		elif sent and status == HTTPClient.STATUS_CONNECTED:
			break
		elif status in [HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR, HTTPClient.STATUS_DISCONNECTED] and sent:
			break
	var code := client.get_response_code()
	client.close()
	return [code, body.get_string_from_utf8()]


func _test_tls() -> void:
	var secure_flags: Array = []
	var on_secure := func(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
		secure_flags.append(request.secure)
		response.send_text(200, "secure: %s" % request.secure)
	_start()
	_server.add_route(HTTPClient.METHOD_GET, "/secure", on_secure)
	await _ask("GET /secure HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(secure_flags, [false], "plain HTTP: request.secure is false")
	_server.stop()

	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var certificate := crypto.generate_self_signed_certificate(key, "CN=localhost")
	_server = HTTPServer.new()
	_codes = []
	_server.request_failed.connect(func(_address: String, status: int) -> void: _codes.append(status))
	_server.add_route(HTTPClient.METHOD_GET, "/secure", on_secure)
	expect_equal(_server.listen(0, "127.0.0.1", TLSOptions.server(key, certificate)), OK, "listen() with TLSOptions.server(): OK")
	_port = _server.get_local_port()
	var start := Time.get_ticks_msec()
	var answer: Array = await _https_get("/secure")
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	expect_equal(answer[0], 200, "HTTPS GET with a self-signed certificate: 200")
	expect_equal(answer[1], "secure: true", "HTTPS GET: body")
	expect_equal(secure_flags, [false, true], "HTTPS: request.secure is true")
	print("  INFO  one HTTPS request (handshake, Connection: close) took %.3f s including frame waits" % seconds)

	var text: String = await _ask("GET /secure HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(text, "", "plain HTTP on the TLS port: closed without an answer")
	expect(_codes.has(0), "plain HTTP on the TLS port: request_failed passes 0")
	answer = await _https_get("/secure")
	expect_equal(answer[0], 200, "after plain HTTP the next HTTPS client is served")

	_server.request_timeout = 1.0
	_codes = []
	var client: StreamPeerTCP = await _open("")
	var last := Time.get_ticks_usec()
	var longest := 0
	start = Time.get_ticks_msec()
	text = ""
	while Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		longest = maxi(longest, now - last)
		last = now
		client.poll()
		if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		if client.get_available_bytes() > 0:
			text += client.get_data(client.get_available_bytes())[1].get_string_from_utf8()
	seconds = (Time.get_ticks_msec() - start) / 1000.0
	expect_equal(text, "", "silent client on the TLS port: no status written")
	expect(seconds > 0.9 and seconds < 1.5, "silent client closed request_timeout (1 s stands in for 10 s) after accept. Expected | Measured: 1.0 s | %.2f s" % seconds)
	expect_equal(_codes, [0], "silent client: request_failed passes 0")
	expect(longest < 100000, "no frame blocks while the handshake waits. Expected | Measured: below 100 ms | %.2f ms" % (longest / 1000.0))
	_server.stop()


## Reads from a kept connection until `part` arrived `count` times or the server closed.
func _read_until(client: StreamPeerTCP, part: String, count: int, seconds: float = 3.0) -> String:
	var text := ""
	var start := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - start) / 1000.0 < seconds and text.count(part) < count:
		await get_tree().process_frame
		client.poll()
		if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		var available := client.get_available_bytes()
		if available > 0:
			text += client.get_data(available)[1].get_string_from_utf8()
	return text


func _test_keep_alive() -> void:
	_start()
	_server.keep_alive = true
	expect_equal(_server.keep_alive_timeout, 5.0, "keep_alive_timeout default")
	expect_equal(_server.max_requests_per_connection, 100, "max_requests_per_connection default")
	var client: StreamPeerTCP = await _open(GOOD)
	var text: String = await _read_until(client, "hi", 1)
	expect(text.contains("Connection: keep-alive"), "keep-alive: the answer says Connection: keep-alive")
	client.put_data(GOOD.to_utf8_buffer())
	text += await _read_until(client, "hi", 1)
	expect_equal(text.count("HTTP/1.1 200"), 2, "keep-alive: two requests answered on one TCP connection")
	expect_equal(client.get_status(), StreamPeerTCP.STATUS_CONNECTED, "keep-alive: the connection stays open")
	client.disconnect_from_host()

	text = await _ask("GET /hello HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
	expect(text.contains("Connection: close") and text.ends_with("hi"), "client Connection: close: answered and closed")
	text = await _ask("GET /hello HTTP/1.0\r\nHost: localhost\r\n\r\n")
	expect(text.contains("Connection: close") and text.ends_with("hi"), "HTTP/1.0 without keep-alive: answered and closed")

	_server.max_requests_per_connection = 2
	client = await _open(GOOD + GOOD)
	text = await _read(client)
	expect_equal(text.count("HTTP/1.1 200"), 2, "max_requests_per_connection = 2: both pipelined requests answered")
	expect(text.ends_with("Connection: close\r\n\r\nhi"), "max_requests_per_connection = 2: the second answer closes")

	_server.keep_alive_timeout = 0.5
	_codes = []
	client = await _open(GOOD)
	await _read_until(client, "hi", 1)
	var start := Time.get_ticks_msec()
	text = await _read(client)
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	expect(seconds > 0.3 and seconds < 1.0, "idle kept connection closed after keep_alive_timeout. Expected | Measured: 0.5 s | %.2f s" % seconds)
	expect_equal(_codes, [], "idle close: no request_failed")
	_server.stop()


func _test_limit_per_address() -> void:
	_start()
	expect_equal(HTTPServer.new().max_connections_per_address, 8, "max_connections_per_address default")
	_server.response_timeout = 0.0
	_server.max_connections_per_address = 2
	var first: StreamPeerTCP = await _open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n")
	var second: StreamPeerTCP = await _open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n")
	await get_tree().create_timer(0.3).timeout
	expect_equal(_held.size(), 2, "two connections of 127.0.0.1 held")
	_codes = []
	var third: StreamPeerTCP = await _open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n")
	var fourth: StreamPeerTCP = await _open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(await _read(third, 1.0), "", "third connection above the limit: closed without a status")
	expect_equal(await _read(fourth, 1.0), "", "fourth connection above the limit: closed without a status")
	expect_equal(_held.size(), 2, "no handler called for the refused connections")
	expect_equal(_codes, [0], "request_failed passes 0 once per address and second")
	_held[0].send_text(200, "held")
	expect((await _read(first, 1.0)).ends_with("held"), "the held connections of the same address keep working")
	var text: String = await _ask(GOOD)
	expect_equal(_status(text), 200, "after one closed, the address may connect again")
	_held[1].send_text(200, "x")
	await _read(second, 1.0)
	_server.stop()


func _test_send_file() -> void:
	# Test data: res://resources/served.txt comes with the project; the user:// files are made here and deleted at the end.
	var root := "user://http_server_files"
	DirAccess.make_dir_recursive_absolute(root)
	var big := PackedByteArray()
	big.resize(1048576)
	for index in big.size():
		big[index] = index % 251
	FileAccess.open(root + "/big.bin", FileAccess.WRITE).store_buffer(big)
	FileAccess.open(root + "/page.html", FileAccess.WRITE).store_string("<p>page</p>")
	FileAccess.open("user://http_server_secret.txt", FileAccess.WRITE).store_string("top secret")
	var errors: Array = []
	_start()
	expect_equal(_server.file_root, "", "file_root default is empty")
	_server.file_root = root
	_server.add_route(HTTPClient.METHOD_GET, "/q", func(request: HTTPServerRequest, response: HTTPServerResponse) -> void:
		errors.append(response.send_file(200, request.query.get("p", "")))
	)
	var text: String = await _ask("GET /q?p=page.html HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 200, "send_file() from user://: 200")
	expect(text.contains("Content-Type: text/html; charset=utf-8"), "send_file(): Content-Type from the extension")
	expect(text.contains("Content-Length: 11") and text.ends_with("<p>page</p>"), "send_file(): Content-Length and body")
	var client: StreamPeerTCP = await _open("GET /q?p=big.bin HTTP/1.1\r\nHost: localhost\r\n\r\n")
	var received := PackedByteArray()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 5000:
		await get_tree().process_frame
		client.poll()
		if client.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		if client.get_available_bytes() > 0:
			received.append_array(client.get_data(client.get_available_bytes())[1])
	var head_end := received.slice(0, 512).get_string_from_ascii().find("\r\n\r\n") + 4
	expect(received.slice(0, head_end).get_string_from_ascii().contains("Content-Length: 1048576"), "1 MiB file: Content-Length")
	expect_equal(received.slice(head_end), big, "1 MiB file: the same bytes arrive (written in 64 KiB chunks)")

	errors.clear()
	for escape in ["..%2Fhttp_server_secret.txt", "%2e%2e/http_server_secret.txt", "%2Fetc%2Fhosts", "user://http_server_secret.txt", "res://project.godot", "C:/Windows/win.ini", "a%5C..%5C..%5Chttp_server_secret.txt"]:
		text = await _ask("GET /q?p=%s HTTP/1.1\r\nHost: localhost\r\n\r\n" % escape)
		expect(_status(text) == 404 and not text.contains("secret"), "escape '%s': 404 and no file data" % escape)
	expect_equal(errors, [ERR_FILE_BAD_PATH, ERR_FILE_BAD_PATH, ERR_FILE_BAD_PATH, ERR_FILE_BAD_PATH, ERR_FILE_BAD_PATH, ERR_FILE_BAD_PATH, ERR_FILE_BAD_PATH], "every escape returns ERR_FILE_BAD_PATH")
	text = await _ask("GET /q?p=missing.txt HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 404, "missing file: 404")

	_server.file_root = "res://resources"
	text = await _ask("GET /q?p=served.txt HTTP/1.1\r\nHost: localhost\r\n\r\n")
	expect_equal(_status(text), 200, "send_file() from res://: 200")
	expect(text.contains("text/plain; charset=utf-8") and text.ends_with("served from res\n"), "send_file() from res://: type and body")
	_server.stop()
	DirAccess.remove_absolute(root + "/big.bin")
	DirAccess.remove_absolute(root + "/page.html")
	DirAccess.remove_absolute(root)
	DirAccess.remove_absolute("user://http_server_secret.txt")

