using Godot;

namespace TruelyInteractive.HttpServer;

/// <summary>Minimal example of Http Server: the snippets of the wiki guide, in order. Same as scripts/gd/Example.gd.</summary>
public partial class Example : Node
{
    private readonly Godot.HttpServer _server = new();

    public override async void _Ready()
    {
        // Answer a route
        _server.AddRoute(HttpClient.Method.Get, "/callback", Callable.From<HttpServerRequest, HttpServerResponse>(OnCallback));
        Error error = _server.Listen(0);
        GD.Print("listen: ", error);

        // Ask it once from the same process (the engine polls the server every frame)
        var client = new HttpClient();
        client.ConnectToHost("127.0.0.1", _server.GetLocalPort());
        while (client.GetStatus() is HttpClient.Status.Connecting or HttpClient.Status.Resolving)
        {
            client.Poll();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        client.Request(HttpClient.Method.Get, "/callback?code=abc", new[] { "Host: localhost" });
        while (client.GetStatus() == HttpClient.Status.Requesting)
        {
            client.Poll();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        var body = new System.Collections.Generic.List<byte>();
        while (client.GetStatus() == HttpClient.Status.Body)
        {
            client.Poll();
            body.AddRange(client.ReadResponseBodyChunk());
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        GD.Print("response: ", client.GetResponseCode(), " ", System.Text.Encoding.UTF8.GetString(body.ToArray()));
        _server.Stop();
        GetTree().Quit();
    }

    private void OnCallback(HttpServerRequest request, HttpServerResponse response)
    {
        string code = request.Query.TryGetValue("code", out var value) ? (string)value : "";
        response.SendText(200, "Signed in as " + code);
    }
}
