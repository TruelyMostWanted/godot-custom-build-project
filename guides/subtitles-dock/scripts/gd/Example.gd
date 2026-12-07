extends Node
## Minimal example of Subtitles Dock: the "From scripts" snippet of the section "Dialogue lines and video cutscenes",
## on a graph built here (the guide runs it as an EditorScript on res:// files).
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Subtitles-Dock


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("user://subtitles-dock-example")
	var voice := AudioStreamWAV.new()
	voice.data = PackedByteArray([0, 0, 0, 0])
	ResourceSaver.save(voice, "user://subtitles-dock-example/anna_ready.tres")
	var graph := FlowGraph.new()
	var ready_line := DialogueLineNode.new()
	ready_line.speaker = &"anna"
	ready_line.text = "Ready?"
	ready_line.voice_path = "user://subtitles-dock-example/anna_ready.tres"
	graph.add_node(ready_line)

	for id in graph.get_node_ids():
		var line := graph.get_node(id) as DialogueLineNode
		if line == null or line.voice_path.is_empty():
			continue
		var sidecar := line.voice_path.get_basename() + ".srt"
		if not ResourceLoader.exists(sidecar):
			ResourceSaver.save(line.to_subtitle(), sidecar) # One segment over the voice length.
		print("Subtitle of the line: ", sidecar)
	get_tree().quit()
