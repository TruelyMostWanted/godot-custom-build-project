extends Node
## Minimal example of Locale Picker: the snippets of the wiki guide, in order.
## Wiki: https://github.com/TruelyMostWanted/truelymostwanted-godot-engine/wiki/Locale-Picker


func _ready() -> void:
	# Show the picker and read the choice
	var picker := LocalePicker.new()
	picker.locale = "de_AT"
	picker.locale_selected.connect(func(locale: String) -> void: print("Selected: ", locale))
	picker.locale_activated.connect(func(locale: String) -> void: print("Activated: ", locale))
	add_child(picker)
	print("Picked: ", picker.locale)
	print("Language: ", picker.get_language(), ", country: ", picker.get_country())

	# Limit the picker to the locales of the project
	var translation := Translation.new()
	translation.locale = "fr"
	TranslationServer.add_translation(translation)
	picker.project_locales_only = true
	print("Languages of the project: ", picker.get_language_codes())

	# Filter the lists
	picker.project_locales_only = false
	picker.filter_text = "ger"
	print("Filtered languages: ", picker.get_language_codes())
	picker.filter_text = ""

	# Pick a locale in a dialog
	var dialog := LocaleDialog.new()
	dialog.project_locales_only = true
	dialog.locale_selected.connect(func(locale: String) -> void: TranslationServer.set_locale(locale))
	add_child(dialog)
	dialog.locale = TranslationServer.get_locale()
	dialog.popup_locale_dialog()
	dialog.get_picker().locale = "fr"
	dialog.get_ok_button().pressed.emit()
	print("Language of the game: ", TranslationServer.get_locale())

	# Give the picker the focus (keyboard and gamepad)
	picker.focus_language_list()
	print("Focus is on the language list: ", picker.find_children("*", "ItemList", true, false)[0].has_focus())
	TranslationServer.remove_translation(translation)
	get_tree().quit()
