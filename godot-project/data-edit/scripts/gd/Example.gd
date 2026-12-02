extends Node
## Minimal example of Data Edit: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Data-Edit


func _ready() -> void:
	# A DataEdit colors a data format and checks it while you type.
	var edit := DataEdit.new()
	add_child(edit)
	edit.format = DataTable.FORMAT_JSON
	edit.text = '{ "name": "Castle", "units": [1, 2, }'
	edit.check()
	print("State: ", edit.get_check_state(), " line ", edit.get_error_line(), ": ", edit.get_error_message())

	# React to the result, for example to switch a save button.
	edit.checked.connect(func(state: DataEdit.CheckState) -> void: print("Checked: ", state))
	edit.text = '{ "name": "Castle", "units": [1, 2] }'
	edit.check()

	# A target resource receives the parsed data; the format follows the target.
	var mod := YAML.new()
	var yaml_edit := DataEdit.new()
	add_child(yaml_edit)
	yaml_edit.target = mod
	yaml_edit.text = "name: Castle # a comment\nunits:\n  - id: knight\n"
	yaml_edit.check()
	print("Format: ", yaml_edit.format, " name: ", mod.data["name"])

	# A schema marks the lines of its issues.
	var hp := DataTableColumn.new()
	hp.column_name = &"hp"
	hp.value_type = TYPE_INT
	var schema := DataTableSchema.new()
	schema.add_column(hp)
	var csv_edit := DataEdit.new()
	add_child(csv_edit)
	csv_edit.format = DataTable.FORMAT_CSV
	csv_edit.schema = schema
	csv_edit.text = "hp\n5\nlots\n"
	csv_edit.check()
	print("Issue lines: ", csv_edit.get_issue_lines())

	# Patch a range of the text as one edit; the caret stays.
	edit.splice(0, 1, "{\n")
	print("Patched: ", edit.text.left(4).c_escape())
	get_tree().quit()
