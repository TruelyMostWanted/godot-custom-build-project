extends FeatureTest
## Full API test of the XML module: XMLOptions, XMLReader, XMLWriter, XMLSerializer, XMLDeserializer. Same tests as scripts/cs/Test.cs.

const PATH := "user://xml_checks.xml"
const LAYOUT_PATH := "user://xml_checks_data_layout.xml"
const DECLARATION := "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"


func _run_tests() -> void:
	_test_format_rules()
	_test_typed_round_trip()
	_test_nested_and_lists()
	_test_one_object_alone()
	_test_enums_colors_empty_values()
	_test_name_and_options()
	_test_foreign_files()
	_test_errors()
	_test_files_and_layout()
	_test_reader_writer()
	await _test_requests()
	_cleanup()


func _make_item(id: int) -> XmlItem:
	var item := XmlItem.new()
	item.id = id
	item.rarity = XmlItem.Rarity.RARE
	item.tags = PackedStringArray(["melee", "metal"])
	return item


func _item_type() -> Array[XmlItem]:
	var proto: Array[XmlItem] = []
	return proto


func _named(name: String) -> XMLOptions:
	var options := XMLOptions.new()
	options.name = name
	return options


func _test_format_rules() -> void:
	var records: Array = [{"id": "first_blood", "tags": ["melee", "metal"], "reward": {"gold": 50}}, {"id": "survivor"}]
	var text := XMLSerializer.serialize(records)
	expect_equal(text, DECLARATION + "<records>\n\t<record id=\"first_blood\" tags=\"melee,metal\">\n\t\t<reward gold=\"50\"/>\n\t</record>\n\t<record id=\"survivor\"/>\n</records>\n", "values are attributes, a nested object is a child element")
	expect(not text.contains("$type"), "no type marker is written")
	var back: Array = XMLDeserializer.deserialize(text, null)
	expect_equal(back.size(), 2, "the file reads as two records")
	expect_equal(back[0].tags, "melee,metal", "without a type every value is text")
	expect_equal(back[0].reward.gold, "50", "a nested object reads as a dictionary")
	var alone := XMLSerializer.serialize({"name": "Ada", "position": {"x": 4, "y": 2}})
	expect_equal(alone, DECLARATION + "<records name=\"Ada\">\n\t<position x=\"4\" y=\"2\"/>\n</records>\n", "one record alone is the top element with its attributes")
	var escaped := XMLSerializer.serialize([{"a": "x & <y>\n\"q\"", "b": ["a,b", "c"]}])
	expect(escaped.contains("a=\"x &amp; &lt;y>&#10;&quot;q&quot;\""), "an attribute escapes & < quotes and line breaks")
	expect(escaped.contains("b=\"&quot;a,b&quot;,c\""), "a list of simple values is one text, an element with a comma is quoted")
	var both: Array = XMLDeserializer.deserialize("<items><record><id>a</id></record><record id=\"b\"/></items>", null)
	expect_equal(both[0].id, "a", "a child element with only text reads as a value")
	expect_equal(both[1].id, "b", "an attribute reads as a value")
	var compact := XMLOptions.new()
	compact.indent = ""
	expect_equal(XMLSerializer.serialize([{"id": "a"}], compact), DECLARATION + "<records><record id=\"a\"/></records>\n", "an empty indent writes one line")
	expect_equal(XMLSerializer.serialize([]), DECLARATION + "<records/>\n", "an empty list is an empty top element")


func _test_typed_round_trip() -> void:
	var items: Array[XmlItem] = [_make_item(1), _make_item(2)]
	var text := XMLSerializer.serialize(items)
	expect(text.contains("<record id=\"1\"") and text.contains("<record id=\"2\""), "typed objects are record elements")
	expect(not text.contains("$type") and not text.contains("$script") and not text.contains("XmlItem"), "no type marker and no class name")
	var back: Array = XMLDeserializer.deserialize(text, _item_type())
	expect_equal(back.size(), 2, "the typed array reads back")
	expect_equal(back[1].id, 2, "an int variable reads from text")
	expect_equal(back[1].label, "torch", "a String variable reads back")
	expect_equal(back[1].grid_size, Vector2i(2, 3), "a value with parts reads back from a child element")
	expect_equal(back[1].tags, PackedStringArray(["melee", "metal"]), "a list of simple values reads back from one text")
	var target: Array[XmlItem] = []
	expect_equal(XMLDeserializer.deserialize_into(text, target), OK, "deserialize_into fills a typed array")
	expect_equal(target.size(), 2, "the target holds both records")
	var numbers: Array[int] = [3, 5]
	var numbers_text := XMLSerializer.serialize(numbers)
	expect_equal(numbers_text, DECLARATION + "<records>\n\t<record value=\"3\"/>\n\t<record value=\"5\"/>\n</records>\n", "a simple value is the attribute value")
	var proto: Array[int] = []
	expect_equal(XMLDeserializer.deserialize(numbers_text, proto), numbers, "a typed array of simple values reads back")
	var prices: Dictionary[String, int] = {"sword": 12, "shield": 3}
	var prices_text := XMLSerializer.serialize(prices)
	expect_equal(prices_text, DECLARATION + "<records>\n\t<record key=\"sword\" value=\"12\"/>\n\t<record key=\"shield\" value=\"3\"/>\n</records>\n", "a dictionary is entries with the attribute key")
	var prices_proto: Dictionary[String, int] = {}
	expect_equal(XMLDeserializer.deserialize(prices_text, prices_proto), prices, "a typed dictionary reads back")


func _test_nested_and_lists() -> void:
	var quest := XmlQuest.new()
	quest.id = "first_blood"
	quest.reward = XmlReward.new()
	quest.reward.gold = 50
	for i in 2:
		var objective := XmlObjective.new()
		objective.text = "kill %d" % i
		objective.count = i + 1
		quest.objectives.append(objective)
	var quests: Array[XmlQuest] = [quest]
	var text := XMLSerializer.serialize(quests)
	expect(text.contains("<reward gold=\"50\""), "a nested object is a child element")
	expect(text.contains("<objectives>") and text.contains("<record text=\"kill 1\" count=\"2\"/>"), "a list inside an object is record elements below the variable")
	var proto: Array[XmlQuest] = []
	var back: Array = XMLDeserializer.deserialize(text, proto)
	expect_equal(back.size(), 1, "the quest reads back")
	expect_equal(back[0].reward.gold, 50, "the nested object reads back")
	expect_equal(back[0].objectives.size(), 2, "the list reads back")
	expect_equal(back[0].objectives[1].count, 2, "an element of the list reads back")


func _test_one_object_alone() -> void:
	var text := XMLSerializer.serialize(_make_item(5))
	expect(text.contains("<records id=\"5\""), "one object alone is the top element with its attributes")
	expect(text.contains("<grid_size x=\"2\" y=\"3\"/>"), "its value with parts is a child element")
	var item: XmlItem = XMLDeserializer.deserialize(text, XmlItem)
	expect_equal(item.id, 5, "one object alone reads back")
	var target := XmlItem.new()
	expect_equal(XMLDeserializer.deserialize_into(text, target), OK, "deserialize_into fills an object")
	expect_equal(target.id, 5, "the object is filled")


func _test_enums_colors_empty_values() -> void:
	var text := XMLSerializer.serialize(_make_item(1))
	expect(text.contains("rarity=\"rare\""), "an enum is written by name")
	expect(text.contains("tint=\"#ff8000ff\""), "a color is written as #rrggbbaa")
	var item: XmlItem = XMLDeserializer.deserialize(text, XmlItem)
	expect_equal(item.rarity, XmlItem.Rarity.RARE, "the enum name reads back")
	expect(item.tint.is_equal_approx(Color(1, 128.0 / 255.0, 0)), "the color reads back")
	var empty: XmlItem = XMLDeserializer.deserialize("<records id=\"3\" label=\"\" tags=\"\"/>", XmlItem)
	expect_equal(empty.id, 3, "a value beside empty values reads")
	expect_equal(empty.label, "", "an empty text reads as an empty String")
	expect_equal(empty.tags.size(), 0, "an empty list reads as an empty list")
	var clash: XmlItem = XMLDeserializer.deserialize("<records value=\"9\"/>", XmlItem)
	expect_equal(clash.value, 9, "a variable called value is a normal attribute")


func _test_name_and_options() -> void:
	var options := _named("items")
	var stats: Array = [{"id": "kills", "value": 3}, {"id": "deaths", "value": 1}]
	var text := XMLSerializer.serialize(stats, options)
	expect_equal(text, DECLARATION + "<items>\n\t<record id=\"kills\" value=\"3\"/>\n\t<record id=\"deaths\" value=\"1\"/>\n</items>\n", "a name gives the top element")
	var back: Array = XMLDeserializer.deserialize(text, null, options)
	expect_equal(back.size(), 2, "a read with a name takes exactly that element")
	expect_equal(back[0].value, "3", "the value reads as text without a type")
	var entries := XMLOptions.new()
	entries.record_name = "stat"
	expect(XMLSerializer.serialize(stats, entries).contains("<stat id=\"kills\" value=\"3\"/>"), "record_name names the entries")
	expect_equal(XMLDeserializer.deserialize(XMLSerializer.serialize(stats, entries), null).size(), 2, "a read ignores the names of the entries")
	expect_equal(XMLOptions.create_from_project_settings().indent, "\t", "the project setting data_files/xml/indent defaults to a tab")
	expect_equal(XMLOptions.new().record_name, "record", "the entries are record elements by default")
	expect(XMLOptions.new().mapping != null, "mapping is never null")


func _test_foreign_files() -> void:
	var text := "<?xml version=\"1.0\"?>\n<!DOCTYPE root [<!ENTITY e \"x\">]>\n<!-- c -->\n<root xmlns:a=\"urn:a\">\n<a:item id=\"1\">hello<![CDATA[ <b> ]]></a:item>\n<a:item id=\"2\"/>\n</root>"
	var result := XMLDeserializer.try_deserialize(text, null)
	expect(result.is_ok(), "a foreign file reads")
	expect_equal(result.get_warnings().size(), 1, "a DOCTYPE is skipped with a warning")
	var root: Dictionary = result.get_value()
	expect_equal(root["xmlns:a"], "urn:a", "a top element with an attribute is one record")
	expect_equal(root["a:item"].size(), 2, "a name used twice is a list, a namespace prefix stays in the name")
	expect_equal(root["a:item"][0]["text"], "hello <b>", "text and CDATA are read as the value text")
	expect_equal(XMLDeserializer.deserialize("<l><record>a&amp;b&#65;</record></l>", null)[0], "a&bA", "entities and character numbers are decoded")


func _test_errors() -> void:
	var missing := XMLDeserializer.try_deserialize(XMLSerializer.serialize([{"id": "a"}], _named("items")), null, _named("quests"))
	expect_equal(missing.get_error(), ERR_DOES_NOT_EXIST, "a name that is not the top element fails with ERR_DOES_NOT_EXIST")
	var mismatch := XMLDeserializer.try_deserialize("<a>\n<b>\n</a>", null)
	expect_equal(mismatch.get_error(), ERR_PARSE_ERROR, "a wrong end tag fails with ERR_PARSE_ERROR")
	expect_equal(mismatch.get_error_line(), 3, "the error has its line")
	expect(mismatch.get_value() == null, "an error carries no value")
	expect_equal(XMLDeserializer.try_deserialize("", null).get_error(), ERR_PARSE_ERROR, "a text without an element fails")
	expect_equal(XMLDeserializer.try_deserialize("<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?><a/>", null).get_error(), ERR_INVALID_DATA, "another encoding than UTF-8 fails with ERR_INVALID_DATA")
	var wrong_file := XMLDeserializer.try_deserialize_from_file_into("user://xml_does_not_exist.xml", [])
	expect(not wrong_file.is_ok(), "a missing file fails")
	var bad_value := XMLDeserializer.try_deserialize("<records id=\"abc\"/>", XmlItem)
	expect(not bad_value.is_ok(), "a value that does not convert fails")
	expect_equal(bad_value.get_error_variable(), "id", "the error names the variable")
	var invalid := XMLSerializer.try_serialize([{"v": char(1)}])
	expect_equal(invalid.get_error(), ERR_INVALID_DATA, "a character XML cannot hold fails with ERR_INVALID_DATA")
	expect_equal(invalid.get_error_variable(), "v", "the error names the variable")
	var clash := XMLSerializer.try_serialize({"a": XmlKeyed.new()})
	expect_equal(clash.get_error(), ERR_DUPLICATE_SYMBOL, "a variable called key in a dictionary entry fails with ERR_DUPLICATE_SYMBOL")
	var keyed: Array[XmlKeyed] = [XmlKeyed.new()]
	expect(XMLSerializer.try_serialize(keyed).is_ok(), "the same class in an array is written")


func _test_files_and_layout() -> void:
	var items: Array[XmlItem] = [_make_item(7)]
	expect_equal(XMLSerializer.serialize_to_file(PATH, items), OK, "serialize_to_file writes the file")
	expect(not FileAccess.file_exists(PATH + ".tmp"), "the temp file is renamed")
	expect(FileAccess.get_file_as_string(PATH).contains("<xml_checks>"), "the file name is the top element")
	expect(FileAccess.file_exists(LAYOUT_PATH), "the layout file is written next to the data")
	var layout_text := FileAccess.get_file_as_string(LAYOUT_PATH)
	expect(layout_text.contains("type=") and not layout_text.contains("value_type"), "the layout file keeps the column key type")
	var records: Array = XMLDeserializer.deserialize_from_file(PATH, null)
	expect_equal(records[0].id, 7, "a read without a type is typed by the layout file")
	var typed: Array = XMLDeserializer.deserialize_from_file(PATH, _item_type())
	expect_equal(typed[0].id, 7, "deserialize_from_file reads typed objects")
	var target: Array[XmlItem] = []
	expect_equal(XMLDeserializer.deserialize_from_file_into(PATH, target), OK, "deserialize_from_file_into fills the target")
	expect(XMLDeserializer.try_deserialize_from_file_into(PATH, target).is_ok(), "try_deserialize_from_file_into is ok")
	expect_equal(XMLSerializer.serialize_to_file(PATH, [{"id": "new"}], _named("other")), OK, "a write replaces the whole file")
	expect(FileAccess.get_file_as_string(PATH).contains("<other>") and not FileAccess.get_file_as_string(PATH).contains("xml_checks"), "the new top element replaces the old file")


func _test_reader_writer() -> void:
	var writer := XMLWriter.open(PATH)
	expect_equal(writer.write_records([{"id": "a"}, {"id": "b"}, {"id": "c"}]), OK, "write_records writes")
	expect_equal(writer.close(), OK, "close renames the temp file")
	var reader := XMLReader.open(PATH)
	expect(reader.is_open(), "the reader is open")
	expect(not reader.is_eof(), "is_eof is false before the last record")
	expect_equal(reader.read_record().id, "a", "read_record returns the first record")
	expect_equal(reader.read_records(5).size(), 2, "read_records returns the rest")
	expect(reader.is_eof(), "is_eof after the last record")
	expect(reader.read_record() == null, "read_record returns null at the end")
	expect(reader.get_result().is_ok(), "the result is ok")
	expect(reader.get_line() > 0, "get_line counts lines")
	reader.close()
	var missing := XMLReader.open("user://xml_does_not_exist.xml")
	expect(not missing.is_open(), "open of a missing file returns a reader that is not open")
	expect(missing.get_result().get_error() != OK, "and its result holds the error")


func _test_requests() -> void:
	var items: Array[XmlItem] = [_make_item(3)]
	var save := XMLSerializer.request_serialize_to_file(PATH, items)
	await save.finished
	expect(save.get_result().is_ok(), "request_serialize_to_file writes the file")
	var target: Array[XmlItem] = []
	var load_request := XMLDeserializer.request_deserialize_from_file_into(PATH, target)
	await load_request.finished
	expect(load_request.get_result().is_ok(), "request_deserialize_from_file_into reads the file")
	expect_equal(target.size(), 1, "the target is filled on the main thread")


func _cleanup() -> void:
	for path in [PATH, LAYOUT_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
