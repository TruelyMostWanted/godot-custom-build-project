using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using Godot;
using TruelyInteractive.Checks;

namespace TruelyInteractive.HttpServer;

/// <summary>
/// Full API test of Http Server. Every input is sent as raw bytes over StreamPeerTcp (HttpClient cannot send malformed requests).
/// Timeouts are shortened on the server (1 to 2 s instead of 10 s, 40 s await shortened to 3 s); the behaviour is the same.
/// Same tests as scripts/gd/Test.gd.
/// </summary>
public partial class Test : FeatureTest
{
    private const string Good = "GET /hello HTTP/1.1\r\nHost: localhost\r\n\r\n";

    private Godot.HttpServer _server;
    private int _port;
    private int _calls;
    private List<long> _codes = new();
    private List<HttpServerResponse> _held = new();
    private List<int> _order = new();
    private List<string> _unmatched = new();
    private HttpServerRequest _lastRequest;
    private HttpServerResponse _kept;
    private double _elapsed;

    protected override async Task RunTests()
    {
        TestStaticAndProperties();
        await TestParserRows();
        await TestRoutesAndRequest();
        await TestResponse();
        await TestTimeouts();
        await TestConnectionLimits();
        await TestSameFrameOrder();
        await TestStalledReader();
        await TestStopAndFreeInHandler();
        await TestAllowedHostsWarning();
        await TestBacklog();
        await TestTls();
        await TestKeepAlive();
        await TestLimitPerAddress();
        await TestSendFile();
    }

    private static string[] Local => new[] { "localhost", "127.0.0.1" };

    private async Task Frame() => await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

    private async Task Wait(double seconds) => await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);

    private void Start()
    {
        _server = new Godot.HttpServer();
        // These cases read until the server closes; TestKeepAlive() covers kept connections.
        _server.KeepAlive = false;
        // The connection-limit cases open up to 50 clients from 127.0.0.1; TestLimitPerAddress() covers the limit.
        _server.MaxConnectionsPerAddress = 0;
        _calls = 0;
        _codes = new();
        _held = new();
        _unmatched = new();
        _server.RequestFailed += (address, status) => _codes.Add(status);
        _server.RequestReceived += OnUnmatched;
        _server.AddRoute(HttpClient.Method.Get, "/hello", Callable.From<HttpServerRequest, HttpServerResponse>(OnHello));
        _server.AddRoute(HttpClient.Method.Post, "/echo", Callable.From<HttpServerRequest, HttpServerResponse>(OnHello));
        _server.AddRoute(HttpClient.Method.Get, "/slow", Callable.From<HttpServerRequest, HttpServerResponse>(OnSlow));
        _server.AddRoute(HttpClient.Method.Get, "/order", Callable.From<HttpServerRequest, HttpServerResponse>(OnOrder));
        _server.AddRoute(HttpClient.Method.Get, "/stop", Callable.From<HttpServerRequest, HttpServerResponse>(OnStop));
        _server.AddRoute(HttpClient.Method.Get, "/free", Callable.From<HttpServerRequest, HttpServerResponse>(OnFree));
        _server.AddRoute(HttpClient.Method.Post, "/items/{id}", Callable.From<HttpServerRequest, HttpServerResponse>(OnItem));
        ExpectEqual(_server.Listen(0), Error.Ok, "listen(0) returns OK");
        _port = _server.GetLocalPort();
    }

    private void OnHello(HttpServerRequest request, HttpServerResponse response)
    {
        _calls++;
        response.SendText(200, "hi");
    }

    private void OnSlow(HttpServerRequest request, HttpServerResponse response)
    {
        _calls++;
        _held.Add(response);
    }

    private void OnOrder(HttpServerRequest request, HttpServerResponse response)
    {
        _order.Add(int.Parse((string)request.Query["i"]));
        response.SendText(200, "ok");
    }

    private void OnStop(HttpServerRequest request, HttpServerResponse response)
    {
        _kept = response;
        _server.Stop();
    }

    private void OnFree(HttpServerRequest request, HttpServerResponse response)
    {
        _kept = response;
        _server.Dispose();
    }

    private void OnItem(HttpServerRequest request, HttpServerResponse response)
    {
        _lastRequest = request;
        response.SetHeader("X-Test", "1");
        response.SendJson(201, new Godot.Collections.Dictionary { { "id", request.Parameters["id"] }, { "text", request.GetText() } });
    }

    private void OnUnmatched(HttpServerRequest request, HttpServerResponse response)
    {
        _unmatched.Add(request.Path);
        response.SendText(202, "unmatched");
    }

    /// <summary>Opens a client and sends raw text.</summary>
    private async Task<StreamPeerTcp> Open(string raw)
    {
        var client = new StreamPeerTcp();
        client.ConnectToHost("127.0.0.1", _port);
        while (client.GetStatus() == StreamPeerTcp.Status.Connecting)
        {
            await Frame();
            client.Poll();
        }
        if (raw != "")
        {
            client.PutData(Encoding.UTF8.GetBytes(raw));
        }
        return client;
    }

    /// <summary>Reads until the server closes or the time is over; sets _elapsed.</summary>
    private async Task<string> Read(StreamPeerTcp client, double seconds = 3.0)
    {
        var text = new StringBuilder();
        ulong start = Time.GetTicksMsec();
        while ((Time.GetTicksMsec() - start) / 1000.0 < seconds)
        {
            await Frame();
            client.Poll();
            if (client.GetStatus() != StreamPeerTcp.Status.Connected)
            {
                break;
            }
            int count = client.GetAvailableBytes();
            if (count > 0)
            {
                text.Append(Encoding.UTF8.GetString((byte[])client.GetData(count)[1]));
            }
        }
        _elapsed = (Time.GetTicksMsec() - start) / 1000.0;
        return text.ToString();
    }

    private async Task<string> Ask(string raw)
    {
        StreamPeerTcp client = await Open(raw);
        string text = await Read(client);
        client.DisconnectFromHost();
        return text;
    }

    private static int Status(string text) => int.TryParse(text.Split(' ').ElementAtOrDefault(1), out int status) ? status : 0;

    private void TestStaticAndProperties()
    {
        Expect(Godot.HttpServer.IsAvailable(), "is_available() is true on desktop");
        var server = new Godot.HttpServer();
        Expect(server.AllowedHosts.SequenceEqual(Local), "allowed_hosts default");
        ExpectEqual(server.MaxConnections, 32, "max_connections default");
        ExpectEqual(server.MaxHeaderSize, 8192, "max_header_size default");
        ExpectEqual(server.MaxBodySize, 1048576, "max_body_size default");
        ExpectEqual(server.RequestTimeout, 10.0, "request_timeout default");
        ExpectEqual(server.ResponseTimeout, 30.0, "response_timeout default");
        server.MaxConnections = 5;
        ExpectEqual(server.MaxConnections, 5, "max_connections setter");
        ExpectEqual(server.GetLocalPort(), 0, "get_local_port() is 0 before listen()");
        ExpectEqual(server.Listen(0), Error.Ok, "listen(0)");
        Expect(server.GetLocalPort() > 0, $"port 0 gives a free port, get_local_port() is {server.GetLocalPort()} (this platform)");
        server.Poll();
        server.Stop();
        ExpectEqual(server.GetLocalPort(), 0, "get_local_port() is 0 after stop()");
    }

    private async Task TestParserRows()
    {
        Start();
        string text = await Ask(Good);
        ExpectEqual(Status(text), 200, "valid GET: 200");
        Expect(text.EndsWith("hi"), "valid GET: body");
        Expect(text.Contains("Connection: close"), "valid GET: Connection: close");
        int calls = _calls;
        text = await Ask("GET /hello HTTP/1.1\r\nHost: localhost\r\nX: " + new string('a', 9000) + "\r\n\r\n");
        ExpectEqual(Status(text), 431, "9000 bytes of headers: 431");
        text = await Ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 2000000\r\n\r\n");
        ExpectEqual(Status(text), 413, "Content-Length 2000000: 413 before any body byte");
        ExpectEqual(Status(await Ask("GET /hello HTTP/1.1\nHost: localhost\n\n")), 400, "bare LF line end: 400");
        ExpectEqual(Status(await Ask("GET hello HTTP/1.1\r\nHost: localhost\r\n\r\n")), 400, "target without /: 400");
        ExpectEqual(Status(await Ask("GET /hello HTTP/1.1\r\n\r\n")), 400, "missing Host: 400");
        ExpectEqual(Status(await Ask("GET /hello HTTP/1.0\r\n\r\n")), 400, "missing Host on 1.0: 400");
        ExpectEqual(Status(await Ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: x\r\n\r\n")), 400, "non-numeric Content-Length: 400");
        ExpectEqual(Status(await Ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 1\r\nContent-Length: 1\r\n\r\nx")), 400, "duplicate Content-Length: 400");
        ExpectEqual(Status(await Ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nContent-Length: 1\r\nTransfer-Encoding: chunked\r\n\r\nx")), 400, "Content-Length with Transfer-Encoding: 400");
        ExpectEqual(Status(await Ask("GET /a/../hello HTTP/1.1\r\nHost: localhost\r\n\r\n")), 400, "path segment '..': 400");
        ExpectEqual(Status(await Ask("GET /a%2Fb HTTP/1.1\r\nHost: localhost\r\n\r\n")), 400, "path segment decoding to '/': 400");
        ExpectEqual(Status(await Ask("GET /hello HTTP/2.0\r\nHost: localhost\r\n\r\n")), 505, "HTTP/2.0: 505");
        ExpectEqual(Status(await Ask("BREW /hello HTTP/1.1\r\nHost: localhost\r\n\r\n")), 501, "unknown method: 501");
        ExpectEqual(Status(await Ask("POST /echo HTTP/1.1\r\nHost: localhost\r\nTransfer-Encoding: chunked\r\n\r\n")), 411, "Transfer-Encoding alone: 411");
        ExpectEqual(_calls, calls, "no handler was called by any rejected request");
        text = await Ask("GET /hello HTTP/1.1\r\nHost: evil.example\r\n\r\n");
        ExpectEqual(Status(text), 403, "Host evil.example: 403");
        ExpectEqual(Status(await Ask("GET /hello HTTP/1.1\r\nHost: LOCALHOST:8080\r\n\r\n")), 200, "Host LOCALHOST:8080 is served");
        _server.AllowedHosts = System.Array.Empty<string>();
        ExpectEqual(Status(await Ask("GET /hello HTTP/1.1\r\nHost: evil.example\r\n\r\n")), 200, "empty allowed_hosts: evil.example is served");
        _server.AllowedHosts = Local;
        text = await Ask("GET /missing HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(text), 202, "unmatched path: request_received answered");
        Expect(_unmatched.SequenceEqual(new[] { "/missing" }), "request_received got the path");
        text = await Ask("OPTIONS /hello HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(text), 202, "OPTIONS without a route: request_received, no 405");
        text = await Ask("POST /hello HTTP/1.1\r\nHost: localhost\r\nContent-Length: 0\r\n\r\n");
        ExpectEqual(Status(text), 405, "path matches with another method: 405");
        Expect(text.Contains("Allow: GET"), "405 carries Allow: GET");
        text = await Ask("HEAD /hello HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(text), 200, "HEAD uses the GET route");
        Expect(!text.EndsWith("hi"), "HEAD drops the body");
        foreach (int status in new[] { 400, 403, 411, 413, 431, 501, 505 })
        {
            Expect(_codes.Contains(status), $"request_failed fired for {status}");
        }
        Expect(!_codes.Contains(404) && !_codes.Contains(405), "request_failed did not fire for 404 and 405");
        _server.RequestReceived -= OnUnmatched;
        ExpectEqual(Status(await Ask("GET /missing HTTP/1.1\r\nHost: localhost\r\n\r\n")), 404, "nothing connected: 404");
        StreamPeerTcp client = await Open("POST /echo HTTP/1.1\r\nHost: localhost\r\nExpect: 100-continue\r\nContent-Length: 2\r\n\r\n");
        text = await Read(client, 0.5);
        Expect(text.StartsWith("HTTP/1.1 100"), "Expect: 100-continue gets 100 Continue");
        client.PutData(Encoding.UTF8.GetBytes("ok"));
        text = await Read(client);
        ExpectEqual(Status(text), 200, "after the body: 200");
        _server.Stop();
    }

    private async Task TestRoutesAndRequest()
    {
        Start();
        string body = "{\"a\":1}";
        string raw = "POST /items/a%20b?code=x%20y&flag&plus=a+b HTTP/1.1\r\nHost: localhost\r\nX-Dup: 1\r\nX-Dup: 2\r\nContent-Length: " + body.Length + "\r\n\r\n" + body;
        string text = await Ask(raw);
        ExpectEqual(Status(text), 201, "route with {id}: 201");
        Expect(text.Contains("X-Test: 1"), "set_header() is sent");
        Expect(text.Contains("application/json"), "send_json() sets the content type");
        HttpServerRequest request = _lastRequest;
        ExpectEqual(request.Method, HttpClient.Method.Post, "request.method");
        ExpectEqual(request.Path, "/items/a b", "request.path is decoded");
        ExpectEqual((string)request.Parameters["id"], "a b", "request.parameters decodes the segment");
        ExpectEqual((string)request.Query["code"], "x y", "request.query decodes");
        ExpectEqual((string)request.Query["plus"], "a b", "request.query: + is a space");
        ExpectEqual(request.QueryString, "code=x%20y&flag&plus=a+b", "request.query_string");
        ExpectEqual(request.GetText(), body, "get_text()");
        Expect(request.Body.SequenceEqual(Encoding.UTF8.GetBytes(body)), "request.body");
        ExpectEqual((double)request.GetJson().AsGodotDictionary()["a"], 1.0, "get_json()");
        ExpectEqual(request.GetHeader("HOST"), "localhost", "get_header() is case-insensitive");
        ExpectEqual(request.GetHeader("x-none", "dflt"), "dflt", "get_header() default");
        ExpectEqual((string)request.Headers["x-dup"], "1, 2", "repeated headers are joined");
        Expect(request.RawHeaders.Contains("Host: localhost"), "raw_headers keeps the line as received");
        ExpectEqual(request.RemoteAddress, "127.0.0.1", "request.remote_address");
        Expect(request.RemotePort > 0, "request.remote_port");
        text = await Ask("POST /items/1 HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/x-www-form-urlencoded\r\nContent-Length: 7\r\n\r\na=1&b=2");
        Godot.Collections.Dictionary form = _lastRequest.GetForm();
        Expect((string)form["a"] == "1" && (string)form["b"] == "2", "get_form()");
        _server.AddRoute(HttpClient.Method.Get, "/hello", Callable.From<HttpServerRequest, HttpServerResponse>((r, s) => s.SendText(200, "replaced")));
        Expect((await Ask(Good)).EndsWith("replaced"), "add_route() with the same method and pattern replaces");
        _server.RemoveRoute(HttpClient.Method.Get, "/hello");
        _server.RequestReceived -= OnUnmatched;
        ExpectEqual(Status(await Ask(Good)), 404, "remove_route(): 404");
        _server.Stop();
    }

    private async Task TestResponse()
    {
        Start();
        var holder = new List<Error>();
        var flags = new List<bool>();
        _server.AddRoute(HttpClient.Method.Get, "/resp", Callable.From<HttpServerRequest, HttpServerResponse>((r, s) =>
        {
            holder.Add(s.SetHeader("X-Good", "a"));
            holder.Add(s.AddHeader("Set-Cookie", "a=1"));
            holder.Add(s.AddHeader("Set-Cookie", "b=2"));
            flags.Add(s.IsSent());
            holder.Add(s.Send(200, Encoding.UTF8.GetBytes("raw"), "text/x-raw"));
            flags.Add(s.IsSent());
            holder.Add(s.Send(200));
        }));
        string text = await Ask("GET /resp HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(holder[0], Error.Ok, "set_header() returns OK");
        ExpectEqual(holder[1], Error.Ok, "add_header() returns OK");
        ExpectEqual(flags[0], false, "is_sent() before send()");
        ExpectEqual(holder[3], Error.Ok, "send() returns OK");
        ExpectEqual(flags[1], true, "is_sent() after send()");
        Expect(holder[4] != Error.Ok, "second send() fails");
        Expect(text.Contains("Set-Cookie: a=1") && text.Contains("Set-Cookie: b=2"), "add_header() keeps both headers");
        Expect(text.Contains("text/x-raw") && text.EndsWith("raw"), "send() content type and body");
        Expect(text.Contains("X-Good: a"), "set_header() is sent");
        _server.Stop();
    }

    private async Task TestTimeouts()
    {
        Start();
        _server.RequestTimeout = 1.0;
        StreamPeerTcp client = await Open("G");
        ulong start = Time.GetTicksMsec();
        ulong lastByte = start;
        var text = new StringBuilder();
        while (Time.GetTicksMsec() - start < 3000)
        {
            await Frame();
            client.Poll();
            if (client.GetStatus() != StreamPeerTcp.Status.Connected)
            {
                break;
            }
            int count = client.GetAvailableBytes();
            if (count > 0)
            {
                text.Append(Encoding.UTF8.GetString((byte[])client.GetData(count)[1]));
            }
            if (Time.GetTicksMsec() - lastByte >= 400)
            {
                client.PutData(Encoding.UTF8.GetBytes("E"));
                lastByte = Time.GetTicksMsec();
            }
        }
        double seconds = (Time.GetTicksMsec() - start) / 1000.0;
        ExpectEqual(Status(text.ToString()), 408, "a client sending a byte every 0.4 s gets 408");
        Expect(seconds > 0.9 && seconds < 1.3, $"408 about request_timeout (1 s) after connecting. Expected | Measured: 1.0 s | {seconds:F2} s");
        Expect(_codes.Contains(408), "request_failed fired for 408");
        _server.MaxConnections = 1;
        StreamPeerTcp first = await Open("G");
        StreamPeerTcp second = await Open(Good);
        await Wait(0.5);
        second.Poll();
        ExpectEqual(second.GetAvailableBytes(), 0, "max_connections = 1: the second client waits");
        string answer = await Read(first);
        ExpectEqual(Status(answer), 408, "max_connections = 1: the first gets 408");
        answer = await Read(second, 1.0);
        ExpectEqual(Status(answer), 200, "max_connections = 1: the second is answered right after the 408");
        _server.MaxConnections = 32;
        _server.ResponseTimeout = 1.0;
        _codes = new();
        answer = await Ask("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(answer), 500, "a handler that never sends: 500");
        Expect(_elapsed > 0.9 && _elapsed < 1.8, $"500 after response_timeout. Expected | Measured: 1.0 s | {_elapsed:F2} s");
        Expect(_codes.SequenceEqual(new long[] { 500 }), "request_failed(address, 500)");
        _server.ResponseTimeout = 0.0;
        _codes = new();
        _held = new();
        client = await Open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n");
        await Wait(3.0);
        Expect(_codes.Count == 0, "response_timeout = 0: no 500 (3 s stand in for 40 s)");
        _held[0].SendText(200, "late");
        answer = await Read(client);
        Expect(answer.EndsWith("late"), "send() after an await arrives");
        _server.Stop();
    }

    private async Task TestConnectionLimits()
    {
        Start();
        _server.ResponseTimeout = 0.0;
        var clients = new List<StreamPeerTcp>();
        for (int index = 0; index < 33; index++)
        {
            clients.Add(await Open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n"));
        }
        await Wait(0.5);
        ExpectEqual(_held.Count, 32, "32 connections held: 32 handlers called");
        clients[32].Poll();
        ExpectEqual(clients[32].GetAvailableBytes(), 0, "client 33 gets no answer and no 503");
        _held[0].SendText(200, "first");
        await Wait(0.5);
        ExpectEqual(_held.Count, 33, "client 33 is served once one of the 32 is sent");
        _held[32].SendText(200, "last");
        string text = await Read(clients[32], 1.0);
        Expect(text.EndsWith("last"), "client 33 is answered");
        foreach (HttpServerResponse response in _held)
        {
            response.SendText(200, "x");
        }
        _server.Stop();
    }

    private async Task TestSameFrameOrder()
    {
        Start();
        _order = new();
        var clients = new List<StreamPeerTcp>();
        for (int index = 0; index < 32; index++)
        {
            clients.Add(await Open(""));
        }
        for (int index = 0; index < 32; index++)
        {
            clients[index].PutData(Encoding.UTF8.GetBytes($"GET /order?i={index} HTTP/1.1\r\nHost: localhost\r\n\r\n"));
        }
        int answered = 0;
        foreach (StreamPeerTcp client in clients)
        {
            if (Status(await Read(client, 2.0)) == 200)
            {
                answered++;
            }
        }
        ExpectEqual(answered, 32, "32 clients in the same frame: all answered");
        Expect(_order.SequenceEqual(Enumerable.Range(0, 32)), "answered in order of arrival");
        _server.Stop();
    }

    private async Task TestStalledReader()
    {
        Start();
        _server.RequestTimeout = 2.0;
        _server.AddRoute(HttpClient.Method.Get, "/big", Callable.From<HttpServerRequest, HttpServerResponse>((r, s) => s.Send(200, new byte[8 * 1024 * 1024])));
        StreamPeerTcp client = await Open("GET /big HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ulong start = Time.GetTicksMsec();
        ulong last = Time.GetTicksUsec();
        ulong longest = 0;
        while (!_codes.Contains(0) && Time.GetTicksMsec() - start < 6000)
        {
            await Frame();
            ulong now = Time.GetTicksUsec();
            longest = System.Math.Max(longest, now - last);
            last = now;
        }
        double seconds = (Time.GetTicksMsec() - start) / 1000.0;
        if (_codes.Contains(0))
        {
            Expect(seconds > 1.8 && seconds < 3.0, $"8 MiB never read: closed request_timeout (2 s) after send(), request_failed status 0. Expected | Measured: 2.0 s | {seconds:F2} s");
        }
        else
        {
            GD.Print($"  INFO  {OS.GetName()}: the kernel took the 8 MiB without a stall, the write timeout cannot be triggered here (not covered on this platform)");
        }
        Expect(longest < 100000, $"longest frame while sending 8 MiB. Expected | Measured: below 100 ms | {longest / 1000.0:F2} ms");
        client.DisconnectFromHost();
        _server.Stop();
    }

    private async Task TestStopAndFreeInHandler()
    {
        Start();
        int port = _port;
        StreamPeerTcp client = await Open("GET /stop HTTP/1.1\r\nHost: localhost\r\n\r\n");
        await Read(client, 1.0);
        ExpectEqual(_server.GetLocalPort(), 0, "stop() inside a handler: no crash, stopped");
        ExpectEqual(_kept.SendText(200, "x"), Error.Unavailable, "send() after stop() returns ERR_UNAVAILABLE");
        var probe = new StreamPeerTcp();
        probe.ConnectToHost("127.0.0.1", port);
        await Wait(0.5);
        probe.Poll();
        Expect(probe.GetStatus() != StreamPeerTcp.Status.Connected, "stop() inside a handler: port closed");
        Start();
        port = _port;
        client = await Open("GET /free HTTP/1.1\r\nHost: localhost\r\n\r\n");
        await Read(client, 1.0);
        Expect(!GodotObject.IsInstanceValid(_server), "server freed inside its own handler: no crash");
        probe = new StreamPeerTcp();
        probe.ConnectToHost("127.0.0.1", port);
        await Wait(0.5);
        probe.Poll();
        Expect(probe.GetStatus() != StreamPeerTcp.Status.Connected, "freed server: port closed");
    }

    private async Task TestAllowedHostsWarning()
    {
        // Console check: exactly two warnings for the first two listen() calls, none after (R22 reads the output).
        var server = new Godot.HttpServer();
        GD.Print("-- warning check: expect 2 warnings (default allowed_hosts on '*'), then none");
        server.Listen(0, "*");
        server.Stop();
        server.Listen(0, "*");
        server.Stop();
        server.AllowedHosts = System.Array.Empty<string>();
        server.Listen(0, "*");
        server.Stop();
        server.AllowedHosts = new[] { "example" };
        server.Listen(0, "*");
        server.Stop();
        server.AllowedHosts = Local;
        server.Listen(0, "127.0.0.1");
        server.Stop();
        GD.Print("-- warning check done");
        Expect(true, "listen(0, '*') warning lines are checked in the console");
        await Frame();
    }

    private async Task TestBacklog()
    {
        Start();
        _server.ResponseTimeout = 0.0;
        var clients = new List<StreamPeerTcp>();
        for (int index = 0; index < 50; index++)
        {
            var client = new StreamPeerTcp();
            client.ConnectToHost("127.0.0.1", _port);
            clients.Add(client);
        }
        await Wait(1.0);
        int connected = 0;
        foreach (StreamPeerTcp client in clients)
        {
            client.Poll();
            if (client.GetStatus() == StreamPeerTcp.Status.Connected)
            {
                connected++;
            }
        }
        GD.Print($"  INFO  backlog on {OS.GetName()}: {connected} of 50 clients connected (client 41 and above beyond 32 + backlog 8)");
        Expect(connected > 0, "clients connect while 32 are held, no crash");
        foreach (HttpServerResponse response in _held)
        {
            response.SendText(200, "x");
        }
        _server.Stop();
    }

    /// <summary>HTTPS GET with HttpClient (certificate not checked); returns the status (0 on failure) and the body.</summary>
    private async Task<(int Code, string Body)> HttpsGet(string path)
    {
        var client = new HttpClient();
        client.ConnectToHost("127.0.0.1", _port, TlsOptions.ClientUnsafe());
        ulong start = Time.GetTicksMsec();
        bool sent = false;
        var body = new List<byte>();
        while (Time.GetTicksMsec() - start < 5000)
        {
            await Frame();
            client.Poll();
            HttpClient.Status status = client.GetStatus();
            if (status == HttpClient.Status.Connected && !sent)
            {
                client.Request(HttpClient.Method.Get, path, new[] { "Host: localhost" });
                sent = true;
            }
            else if (status == HttpClient.Status.Body)
            {
                body.AddRange(client.ReadResponseBodyChunk());
            }
            else if (sent && status == HttpClient.Status.Connected)
            {
                break;
            }
            else if (sent && (status == HttpClient.Status.CantConnect || status == HttpClient.Status.ConnectionError || status == HttpClient.Status.TlsHandshakeError || status == HttpClient.Status.Disconnected))
            {
                break;
            }
        }
        int code = client.GetResponseCode();
        client.Close();
        return (code, Encoding.UTF8.GetString(body.ToArray()));
    }

    private async Task TestTls()
    {
        var secureFlags = new List<bool>();
        void OnSecure(HttpServerRequest request, HttpServerResponse response)
        {
            secureFlags.Add(request.Secure);
            response.SendText(200, $"secure: {(request.Secure ? "true" : "false")}");
        }
        Start();
        _server.AddRoute(HttpClient.Method.Get, "/secure", Callable.From<HttpServerRequest, HttpServerResponse>(OnSecure));
        await Ask("GET /secure HTTP/1.1\r\nHost: localhost\r\n\r\n");
        Expect(secureFlags.SequenceEqual(new[] { false }), "plain HTTP: request.secure is false");
        _server.Stop();

        var crypto = new Crypto();
        CryptoKey key = crypto.GenerateRsa(2048);
        X509Certificate certificate = crypto.GenerateSelfSignedCertificate(key, "CN=localhost");
        _server = new Godot.HttpServer();
        _codes = new();
        _server.RequestFailed += (address, status) => _codes.Add(status);
        _server.AddRoute(HttpClient.Method.Get, "/secure", Callable.From<HttpServerRequest, HttpServerResponse>(OnSecure));
        ExpectEqual(_server.Listen(0, "127.0.0.1", TlsOptions.Server(key, certificate)), Error.Ok, "listen() with TLSOptions.server(): OK");
        _port = _server.GetLocalPort();
        ulong start = Time.GetTicksMsec();
        (int code, string body) = await HttpsGet("/secure");
        double seconds = (Time.GetTicksMsec() - start) / 1000.0;
        ExpectEqual(code, 200, "HTTPS GET with a self-signed certificate: 200");
        ExpectEqual(body, "secure: true", "HTTPS GET: body");
        Expect(secureFlags.SequenceEqual(new[] { false, true }), "HTTPS: request.secure is true");
        GD.Print($"  INFO  one HTTPS request (handshake, Connection: close) took {seconds:F3} s including frame waits");

        string text = await Ask("GET /secure HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(text, "", "plain HTTP on the TLS port: closed without an answer");
        Expect(_codes.Contains(0), "plain HTTP on the TLS port: request_failed passes 0");
        (code, _) = await HttpsGet("/secure");
        ExpectEqual(code, 200, "after plain HTTP the next HTTPS client is served");

        _server.RequestTimeout = 1.0;
        _codes = new();
        StreamPeerTcp client = await Open("");
        ulong last = Time.GetTicksUsec();
        ulong longest = 0;
        start = Time.GetTicksMsec();
        var received = new StringBuilder();
        while (Time.GetTicksMsec() - start < 3000)
        {
            await Frame();
            ulong now = Time.GetTicksUsec();
            longest = System.Math.Max(longest, now - last);
            last = now;
            client.Poll();
            if (client.GetStatus() != StreamPeerTcp.Status.Connected)
            {
                break;
            }
            if (client.GetAvailableBytes() > 0)
            {
                received.Append(Encoding.UTF8.GetString((byte[])client.GetData(client.GetAvailableBytes())[1]));
            }
        }
        seconds = (Time.GetTicksMsec() - start) / 1000.0;
        ExpectEqual(received.ToString(), "", "silent client on the TLS port: no status written");
        Expect(seconds > 0.9 && seconds < 1.5, $"silent client closed request_timeout (1 s stands in for 10 s) after accept. Expected | Measured: 1.0 s | {seconds:F2} s");
        Expect(_codes.SequenceEqual(new long[] { 0 }), "silent client: request_failed passes 0");
        Expect(longest < 100000, $"no frame blocks while the handshake waits. Expected | Measured: below 100 ms | {longest / 1000.0:F2} ms");
        _server.Stop();
    }

    private static int CountOf(string text, string part)
    {
        int count = 0;
        for (int from = text.IndexOf(part, System.StringComparison.Ordinal); from >= 0; from = text.IndexOf(part, from + part.Length, System.StringComparison.Ordinal))
        {
            count++;
        }
        return count;
    }

    /// <summary>Reads from a kept connection until part arrived count times or the server closed.</summary>
    private async Task<string> ReadUntil(StreamPeerTcp client, string part, int count, double seconds = 3.0)
    {
        var text = new StringBuilder();
        ulong start = Time.GetTicksMsec();
        while ((Time.GetTicksMsec() - start) / 1000.0 < seconds && CountOf(text.ToString(), part) < count)
        {
            await Frame();
            client.Poll();
            if (client.GetStatus() != StreamPeerTcp.Status.Connected)
            {
                break;
            }
            int available = client.GetAvailableBytes();
            if (available > 0)
            {
                text.Append(Encoding.UTF8.GetString((byte[])client.GetData(available)[1]));
            }
        }
        return text.ToString();
    }

    private async Task TestKeepAlive()
    {
        Start();
        _server.KeepAlive = true;
        ExpectEqual(_server.KeepAliveTimeout, 5.0, "keep_alive_timeout default");
        ExpectEqual(_server.MaxRequestsPerConnection, 100, "max_requests_per_connection default");
        StreamPeerTcp client = await Open(Good);
        string text = await ReadUntil(client, "hi", 1);
        Expect(text.Contains("Connection: keep-alive"), "keep-alive: the answer says Connection: keep-alive");
        client.PutData(Encoding.UTF8.GetBytes(Good));
        text += await ReadUntil(client, "hi", 1);
        ExpectEqual(CountOf(text, "HTTP/1.1 200"), 2, "keep-alive: two requests answered on one TCP connection");
        ExpectEqual(client.GetStatus(), StreamPeerTcp.Status.Connected, "keep-alive: the connection stays open");
        client.DisconnectFromHost();

        text = await Ask("GET /hello HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n");
        Expect(text.Contains("Connection: close") && text.EndsWith("hi"), "client Connection: close: answered and closed");
        text = await Ask("GET /hello HTTP/1.0\r\nHost: localhost\r\n\r\n");
        Expect(text.Contains("Connection: close") && text.EndsWith("hi"), "HTTP/1.0 without keep-alive: answered and closed");

        _server.MaxRequestsPerConnection = 2;
        client = await Open(Good + Good);
        text = await Read(client);
        ExpectEqual(CountOf(text, "HTTP/1.1 200"), 2, "max_requests_per_connection = 2: both pipelined requests answered");
        Expect(text.EndsWith("Connection: close\r\n\r\nhi"), "max_requests_per_connection = 2: the second answer closes");

        _server.KeepAliveTimeout = 0.5;
        _codes = new();
        client = await Open(Good);
        await ReadUntil(client, "hi", 1);
        ulong start = Time.GetTicksMsec();
        await Read(client);
        double seconds = (Time.GetTicksMsec() - start) / 1000.0;
        Expect(seconds > 0.3 && seconds < 1.0, $"idle kept connection closed after keep_alive_timeout. Expected | Measured: 0.5 s | {seconds:F2} s");
        ExpectEqual(_codes.Count, 0, "idle close: no request_failed");
        _server.Stop();
    }

    private async Task TestLimitPerAddress()
    {
        Start();
        ExpectEqual(new Godot.HttpServer().MaxConnectionsPerAddress, 8, "max_connections_per_address default");
        _server.ResponseTimeout = 0.0;
        _server.MaxConnectionsPerAddress = 2;
        StreamPeerTcp first = await Open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n");
        StreamPeerTcp second = await Open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n");
        await Wait(0.3);
        ExpectEqual(_held.Count, 2, "two connections of 127.0.0.1 held");
        _codes = new();
        StreamPeerTcp third = await Open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n");
        StreamPeerTcp fourth = await Open("GET /slow HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(await Read(third, 1.0), "", "third connection above the limit: closed without a status");
        ExpectEqual(await Read(fourth, 1.0), "", "fourth connection above the limit: closed without a status");
        ExpectEqual(_held.Count, 2, "no handler called for the refused connections");
        Expect(_codes.SequenceEqual(new long[] { 0 }), "request_failed passes 0 once per address and second");
        _held[0].SendText(200, "held");
        Expect((await Read(first, 1.0)).EndsWith("held"), "the held connections of the same address keep working");
        string text = await Ask(Good);
        ExpectEqual(Status(text), 200, "after one closed, the address may connect again");
        _held[1].SendText(200, "x");
        await Read(second, 1.0);
        _server.Stop();
    }

    private async Task TestSendFile()
    {
        // Test data: res://resources/served.txt comes with the project; the user:// files are made here and deleted at the end.
        const string root = "user://http_server_files";
        DirAccess.MakeDirRecursiveAbsolute(root);
        var big = new byte[1048576];
        for (int index = 0; index < big.Length; index++)
        {
            big[index] = (byte)(index % 251);
        }
        using (FileAccess file = FileAccess.Open(root + "/big.bin", FileAccess.ModeFlags.Write))
        {
            file.StoreBuffer(big);
        }
        using (FileAccess file = FileAccess.Open(root + "/page.html", FileAccess.ModeFlags.Write))
        {
            file.StoreString("<p>page</p>");
        }
        using (FileAccess file = FileAccess.Open("user://http_server_secret.txt", FileAccess.ModeFlags.Write))
        {
            file.StoreString("top secret");
        }
        var errors = new List<Error>();
        Start();
        ExpectEqual(_server.FileRoot, "", "file_root default is empty");
        _server.FileRoot = root;
        _server.AddRoute(HttpClient.Method.Get, "/q", Callable.From((HttpServerRequest request, HttpServerResponse response) =>
        {
            string path = request.Query.TryGetValue("p", out Variant value) ? value.AsString() : "";
            errors.Add(response.SendFile(200, path));
        }));
        string text = await Ask("GET /q?p=page.html HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(text), 200, "send_file() from user://: 200");
        Expect(text.Contains("Content-Type: text/html; charset=utf-8"), "send_file(): Content-Type from the extension");
        Expect(text.Contains("Content-Length: 11") && text.EndsWith("<p>page</p>"), "send_file(): Content-Length and body");
        StreamPeerTcp client = await Open("GET /q?p=big.bin HTTP/1.1\r\nHost: localhost\r\n\r\n");
        var received = new List<byte>();
        ulong start = Time.GetTicksMsec();
        while (Time.GetTicksMsec() - start < 5000)
        {
            await Frame();
            client.Poll();
            if (client.GetStatus() != StreamPeerTcp.Status.Connected)
            {
                break;
            }
            if (client.GetAvailableBytes() > 0)
            {
                received.AddRange((byte[])client.GetData(client.GetAvailableBytes())[1]);
            }
        }
        byte[] all = received.ToArray();
        string head = Encoding.ASCII.GetString(all, 0, System.Math.Min(512, all.Length));
        int headEnd = head.IndexOf("\r\n\r\n", System.StringComparison.Ordinal) + 4;
        Expect(head.Substring(0, headEnd).Contains("Content-Length: 1048576"), "1 MiB file: Content-Length");
        Expect(all.Skip(headEnd).SequenceEqual(big), "1 MiB file: the same bytes arrive (written in 64 KiB chunks)");

        errors.Clear();
        string[] escapes = { "..%2Fhttp_server_secret.txt", "%2e%2e/http_server_secret.txt", "%2Fetc%2Fhosts", "user://http_server_secret.txt", "res://project.godot", "C:/Windows/win.ini", "a%5C..%5C..%5Chttp_server_secret.txt" };
        foreach (string escape in escapes)
        {
            text = await Ask($"GET /q?p={escape} HTTP/1.1\r\nHost: localhost\r\n\r\n");
            Expect(Status(text) == 404 && !text.Contains("secret"), $"escape '{escape}': 404 and no file data");
        }
        Expect(errors.Count == escapes.Length && errors.All(error => error == Error.FileBadPath), "every escape returns ERR_FILE_BAD_PATH");
        text = await Ask("GET /q?p=missing.txt HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(text), 404, "missing file: 404");

        _server.FileRoot = "res://resources";
        text = await Ask("GET /q?p=served.txt HTTP/1.1\r\nHost: localhost\r\n\r\n");
        ExpectEqual(Status(text), 200, "send_file() from res://: 200");
        Expect(text.Contains("text/plain; charset=utf-8") && text.EndsWith("served from res\n"), "send_file() from res://: type and body");
        _server.Stop();
        DirAccess.RemoveAbsolute(root + "/big.bin");
        DirAccess.RemoveAbsolute(root + "/page.html");
        DirAccess.RemoveAbsolute(root);
        DirAccess.RemoveAbsolute("user://http_server_secret.txt");
    }
}
