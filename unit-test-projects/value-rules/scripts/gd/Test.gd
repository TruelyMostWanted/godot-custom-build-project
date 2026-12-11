extends FeatureTest
## Full test of the value rules of DataMapper: flags, enums, colors, resources with a file. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_flags()
	_test_enum()
	_test_color()
	_test_resource_files()


func _make_item() -> RuleItem:
	var item := RuleItem.new()
	item.elements = 6
	return item


func _test_flags() -> void:
	var values: Variant = DataMapper.to_values(_make_item())
	expect_equal(values.elements, ["ice", "poison"], "flags are a list of names in lower case")
	var back: RuleItem = DataMapper.from_values({"elements": ["fire", "POISON"]}, RuleItem)
	expect_equal(back.elements, 5, "from_values reads the names of the flags in any case")
	expect_equal(DataMapper.to_values(RuleItem.new()).elements, [], "no flag set gives an empty list")


func _test_enum() -> void:
	var item := _make_item()
	item.category = RuleItem.Category.CATEGORY_ARMOR
	expect_equal(DataMapper.to_values(item).category, "armor", "an enum is written as its name in lower case")
	var back: RuleItem = DataMapper.from_values({"category": "WEAPON"}, RuleItem)
	expect_equal(back.category, RuleItem.Category.CATEGORY_WEAPON, "an enum name is read in any case")


func _test_color() -> void:
	expect_equal(DataMapper.to_values(_make_item()).tint, "#ff800080", "a translucent color is written as #rrggbbaa")
	var opaque: String = DataMapper.to_values(Color(1.0, 0.5, 0.0))
	expect_equal(opaque, "#ff8000ff", "an opaque color is written as #rrggbbaa too")
	var back: RuleItem = DataMapper.from_values({"tint": "#00ff00ff"}, RuleItem)
	expect_equal(back.tint, Color.GREEN, "a color is read from its hex code")


func _test_resource_files() -> void:
	var item := _make_item()
	item.icon = load("res://resources/icon.png")
	item.sound = load("res://resources/sound.wav")
	item.preset = load("res://resources/preset.tres")
	var values: Variant = DataMapper.to_values(item)
	expect_equal(values.icon, "res://resources/icon.png", "a png resource with a file is written as its path")
	expect_equal(values.sound, "res://resources/sound.wav", "a wav resource with a file is written as its path")
	expect_equal(values.preset, "res://resources/preset.tres", "a tres resource with a file is written as its path")
	var back: RuleItem = DataMapper.from_values(values, RuleItem)
	expect_equal(back.icon.resource_path, "res://resources/icon.png", "the png path is read back to the resource")
	expect(back.sound is AudioStream, "the wav path is read back to an audio stream")
	expect_equal(back.preset.resource_path, "res://resources/preset.tres", "the tres path is read back to the resource")
