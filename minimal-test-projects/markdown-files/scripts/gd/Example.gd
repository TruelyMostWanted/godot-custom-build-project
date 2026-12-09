extends Node
## Minimal example of Markdown: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Markdown-Files
## In the editor: select guide.md once for the Data Tree dock (no code).


func _ready() -> void:
	# Load a Markdown file and list its sections
	var guide := load("res://markdown-files/resources/guide.md") as Markdown
	for section in guide.get_sections():
		print(section.level, " ", section.title)

	# Rename, add and move a section
	guide.rename_section(1, "Setup")
	guide.add_section("Notes", 0)
	guide.move_section(2, 0, 1)

	# Check the file
	var issues := guide.validate()
	for i in issues.get_issue_count():
		print(issues.get_issue_kind(i), " at line ", issues.get_issue_line(i), ": ", issues.get_issue_message(i))

	# Show it in a RichTextLabel
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.text = guide.to_bbcode()
	add_child(label)

	# Edit it with live checks
	var edit := MarkdownEdit.new()
	edit.markdown = Markdown.new()
	edit.outline_changed.connect(func() -> void: print(edit.get_sections().size(), " sections"))
	add_child(edit)
	edit.text = "# Title\n\n### Skipped\n"
	edit.check_now()
	print(edit.get_validation().get_issue_count(), " issues")
	get_tree().quit()
