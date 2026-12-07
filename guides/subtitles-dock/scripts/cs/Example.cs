using Godot;

namespace TruelyInteractive.SubtitlesDock;

/// <summary>
/// Minimal example of Subtitles Dock: the "From scripts" snippet of the section "Dialogue lines and video cutscenes",
/// on a graph built here (the guide runs it as an EditorScript on res:// files). Same as scripts/gd/Example.gd.
/// </summary>
public partial class Example : Node
{
    public override void _Ready()
    {
        DirAccess.MakeDirRecursiveAbsolute("user://subtitles-dock-example-cs");
        var voice = new AudioStreamWav();
        voice.Data = new byte[4];
        ResourceSaver.Save(voice, "user://subtitles-dock-example-cs/anna_ready.tres");
        var graph = new FlowGraph();
        var readyLine = new DialogueLineNode();
        readyLine.Speaker = "anna";
        readyLine.Text = "Ready?";
        readyLine.VoicePath = "user://subtitles-dock-example-cs/anna_ready.tres";
        graph.AddNode(readyLine);

        foreach (int id in graph.GetNodeIds())
        {
            if (graph.GetNode(id) is not DialogueLineNode line || string.IsNullOrEmpty(line.VoicePath))
            {
                continue;
            }
            string sidecar = line.VoicePath.GetBaseName() + ".srt";
            if (!ResourceLoader.Exists(sidecar))
            {
                ResourceSaver.Save(line.ToSubtitle(), sidecar); // One segment over the voice length.
            }
            GD.Print("Subtitle of the line: ", sidecar);
        }
        GetTree().Quit();
    }
}
