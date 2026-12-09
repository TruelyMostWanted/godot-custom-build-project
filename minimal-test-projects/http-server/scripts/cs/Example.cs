using System.Threading.Tasks;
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
        GD.Print("response: ", await Ask("/callback?code=abc", null));
        _server.Stop();

        // HTTPS: the game makes its own key and self-signed certificate
        var crypto = new Crypto();
        CryptoKey key = crypto.GenerateRsa(2048);
        X509Certificate certificate = crypto.GenerateSelfSignedCertificate(key, "CN=localhost");
        error = _server.Listen(0, "127.0.0.1", TlsOptions.Server(key, certificate));
        GD.Print("listen with TLS: ", error);
        // A client that trusts this certificate; ClientUnsafe() skips the check for this example only
        GD.Print("response over HTTPS: ", await Ask("/callback?code=abc", TlsOptions.ClientUnsafe()));
        _server.Stop();
        GetTree().Quit();
    }

    private void OnCallback(HttpServerRequest request, HttpServerResponse response)
    {
        string code = request.Query.TryGetValue("code", out var value) ? (string)value : "";
        response.SendText(200, $"Signed in as {code} (secure: {(request.Secure ? "true" : "false")})");
    }

    private async Task<string> Ask(string path, TlsOptions tlsOptions)
    {
        var client = new HttpClient();
        client.ConnectToHost("127.0.0.1", _server.GetLocalPort(), tlsOptions);
        while (client.GetStatus() is HttpClient.Status.Connecting or HttpClient.Status.Resolving)
        {
            client.Poll();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        client.Request(HttpClient.Method.Get, path, new[] { "Host: localhost" });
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
        return $"{client.GetResponseCode()} {System.Text.Encoding.UTF8.GetString(body.ToArray())}";
    }
}
