extends FeatureTest
## Full API test of LocalePicker and LocaleDialog: every method, property, signal and theme item. Same tests as scripts/cs/Test.cs.

var _translations: Array[Translation] = []


func _run_tests() -> void:
	_add_project_locales()
	_test_lists()
	_test_locale()
	_test_signals()
	_test_filter()
	_test_project_locales_only()
	_test_native_names()
	_test_names_follow_translation()
	_test_focus()
	_test_theme()
	_test_dialog()
	_remove_project_locales()


func _add_project_locales() -> void:
	for locale: String in ["fr", "ja", "de_DE", "de_AT"]:
		var translation := Translation.new()
		translation.locale = locale
		TranslationServer.add_translation(translation)
		_translations.append(translation)


func _remove_project_locales() -> void:
	for translation: Translation in _translations:
		TranslationServer.remove_translation(translation)


func _lists(picker: LocalePicker) -> Array[ItemList]:
	var lists: Array[ItemList] = []
	for node: Node in picker.find_children("*", "ItemList", true, false):
		lists.append(node as ItemList)
	return lists


func _new_picker() -> LocalePicker:
	var picker := LocalePicker.new()
	add_child(picker)
	return picker


func _test_lists() -> void:
	var picker := _new_picker()
	expect_equal(picker.project_locales_only, false, "project_locales_only is off by default")
	expect_equal(picker.locale, "", "nothing is picked at first")
	expect(picker.get_language_codes().has("de"), "the language list has de")
	expect(picker.get_language_codes().has("fr"), "the language list has fr")
	expect_equal(picker.get_country_codes()[0], "", "the first country entry is the language alone")
	expect(picker.get_country_codes().has("AT"), "the country list has AT")
	picker.refresh()
	expect(picker.get_language_codes().has("de"), "refresh keeps the lists")
	picker.queue_free()


func _test_locale() -> void:
	var picker := _new_picker()
	picker.locale = "de-AT"
	expect_equal(picker.get_language(), "de", "get_language")
	expect_equal(picker.get_country(), "AT", "get_country")
	expect_equal(picker.locale, "de_AT", "locale is standardized")
	picker.locale = "fr"
	expect_equal(picker.get_country(), "", "a locale without country picks the language alone")
	picker.locale = ""
	expect_equal(picker.get_language(), "", "an empty locale picks nothing")
	picker.queue_free()


func _test_signals() -> void:
	var picker := _new_picker()
	var selected: Array[String] = []
	var activated: Array[String] = []
	picker.locale_selected.connect(func(locale: String) -> void: selected.append(locale))
	picker.locale_activated.connect(func(locale: String) -> void: activated.append(locale))
	picker.locale = "ja"
	expect_equal(selected.size(), 0, "setting locale from code emits nothing")
	var lists := _lists(picker)
	lists[0].item_selected.emit(picker.get_language_codes().find("fr"))
	expect_equal(selected, ["fr"], "selecting a language emits locale_selected")
	lists[1].item_selected.emit(picker.get_country_codes().find("CA"))
	expect_equal(selected, ["fr", "fr_CA"], "selecting a country emits locale_selected")
	lists[0].item_activated.emit(0)
	expect_equal(activated, ["fr_CA"], "activating an entry emits locale_activated")
	expect_equal(picker.locale, "fr_CA", "locale holds the pick")
	picker.queue_free()


func _test_filter() -> void:
	var picker := _new_picker()
	picker.filter_text = "fren"
	expect_equal(picker.filter_text, "fren", "filter_text")
	expect(picker.get_language_codes().has("fr"), "the filter keeps French")
	expect(not picker.get_language_codes().has("de"), "the filter drops German")
	expect(not picker.get_country_codes().has("AT"), "the filter drops Austria")
	picker.filter_text = ""
	expect(picker.get_language_codes().has("de"), "an empty filter lists all")
	picker.queue_free()


func _test_project_locales_only() -> void:
	var picker := _new_picker()
	picker.project_locales_only = true
	expect(picker.get_language_codes().has("fr"), "the project has fr")
	expect(picker.get_language_codes().has("ja"), "the project has ja")
	expect(not picker.get_language_codes().has("zu"), "the project has no zu")
	picker.locale = "de_DE"
	expect(picker.get_country_codes().has("AT"), "German has Austria")
	expect(not picker.get_country_codes().has("FR"), "German has no France")
	expect(not picker.get_country_codes().has(""), "German has no entry without a country")
	picker.locale = "fr"
	expect_equal(picker.get_country_codes(), PackedStringArray([""]), "French has the language alone")
	picker.project_locales_only = false
	expect(picker.get_language_codes().has("zu"), "unlimited lists zu again")
	picker.queue_free()


func _test_native_names() -> void:
	var picker := _new_picker()
	var list := _lists(picker)[0]
	expect_equal(picker.show_native_names, true, "show_native_names is on by default")
	expect_equal(list.get_item_text(picker.get_language_codes().find("de")), LocaleOptionButton.get_native_name("de"), "languages show their native name")
	picker.filter_text = "german"
	expect(picker.get_language_codes().has("de"), "the filter finds a language by its English name")
	picker.filter_text = ""
	picker.show_native_names = false
	expect_equal(list.get_item_text(picker.get_language_codes().find("de")), TranslationServer.get_language_name("de"), "English names without show_native_names")
	picker.queue_free()


func _test_names_follow_translation() -> void:
	var picker := _new_picker()
	picker.show_native_names = false
	var before: String = _lists(picker)[0].get_item_text(picker.get_language_codes().find("fr"))
	var translation := Translation.new()
	translation.locale = "xx"
	translation.add_message(before, "Frenchish")
	TranslationServer.add_translation(translation)
	var original := TranslationServer.get_locale()
	TranslationServer.set_locale("xx")
	var after: String = _lists(picker)[0].get_item_text(picker.get_language_codes().find("fr"))
	expect_equal(after, "Frenchish", "names use the translations of the project")
	TranslationServer.set_locale(original)
	TranslationServer.remove_translation(translation)
	expect_equal(TranslationServer.get_locale(), original, "the picker does not change the language")
	picker.queue_free()


func _test_focus() -> void:
	var picker := _new_picker()
	var lists := _lists(picker)
	expect(lists[0].focus_mode != Control.FOCUS_NONE, "the language list takes focus")
	expect(lists[1].focus_mode != Control.FOCUS_NONE, "the country list takes focus")
	expect_equal(lists[0].get_node(lists[0].focus_neighbor_right), lists[1], "right of the languages is the countries")
	expect_equal(lists[1].get_node(lists[1].focus_neighbor_left), lists[0], "left of the countries is the languages")
	picker.focus_language_list()
	expect(lists[0].has_focus(), "focus_language_list focuses the language list")
	picker.queue_free()


func _test_theme() -> void:
	var picker := _new_picker()
	expect(picker.has_theme_constant("list_separation"), "theme constant list_separation exists")
	picker.add_theme_constant_override("list_separation", 20)
	expect_equal(picker.get_theme_constant("list_separation"), 20, "list_separation can be overridden")
	picker.queue_free()


func _test_dialog() -> void:
	var dialog := LocaleDialog.new()
	add_child(dialog)
	var picked: Array[String] = []
	dialog.locale_selected.connect(func(locale: String) -> void: picked.append(locale))
	expect(dialog.get_picker() is LocalePicker, "get_picker returns the picker")
	expect(dialog.get_ok_button().disabled, "OK is disabled without a pick")
	dialog.project_locales_only = true
	expect_equal(dialog.get_picker().project_locales_only, true, "project_locales_only is forwarded")
	expect_equal(dialog.show_native_names, true, "show_native_names is on by default")
	dialog.show_native_names = false
	expect_equal(dialog.get_picker().show_native_names, false, "show_native_names is forwarded")
	dialog.locale = "fr"
	expect_equal(dialog.locale, "fr", "locale is forwarded")
	expect(not dialog.get_ok_button().disabled, "OK is enabled with a pick")
	dialog.get_ok_button().pressed.emit()
	expect_equal(picked, ["fr"], "OK emits locale_selected")
	dialog.popup_locale_dialog()
	expect(dialog.visible, "popup_locale_dialog opens the dialog")
	dialog.hide()
	dialog.queue_free()
