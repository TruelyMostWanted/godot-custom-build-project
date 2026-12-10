extends FeatureTest
## Full API test of Markdown: every method and property of Markdown, MarkdownSection and MarkdownEdit, a GDScript subclass of Markdown, and save and load on user://.
## Same tests as scripts/cs/Test.cs.

const ROOT := "user://markdown/gd/"
const GUIDE := "res://resources/guide.md"

var _validation_hits := 0
var _outline_hits := 0


class CountingMarkdown extends Markdown:
	var writes := 0

	func write(code: String) -> void:
		writes += 1
		set_text(code)


func _run_tests() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	_test_load()
	_test_sections()
	_test_find_and_get()
	_test_edits()
	_test_validate()
	_test_bbcode()
	_test_subclass()
	_test_edit_control()
	_test_files()


func _fresh() -> Markdown:
	var doc := Markdown.new()
	doc.set_text(FileAccess.get_file_as_string(GUIDE))
	return doc


func _test_load() -> void:
	var guide := load(GUIDE) as Markdown
	expect(guide != null, "load() of a .md returns a Markdown")
	expect(guide is TextFile, "Markdown is a TextFile")
	expect(guide.has_text(), "has_text()")
	expect(guide.get_text().begins_with("---"), "get_text() is the text of the file")
	expect_equal(guide.get_section_count(), 4, "get_section_count() counts the headings")
	expect(guide.get_front_matter().contains("title: Markdown sample"), "get_front_matter()")


func _test_sections() -> void:
	var sections := (load(GUIDE) as Markdown).get_sections()
	expect_equal(sections.size(), 4, "get_sections() has one entry per heading")
	expect_equal(sections[0].title, "Guide", "title has no # marks")
	expect_equal(sections[0].level, 1, "level of a # heading")
	expect_equal(sections[0].parent, -1, "a top-level section has parent -1")
	expect_equal(sections[0].line_start, 5, "line_start counts from 1")
	expect_equal(sections[0].line_end, 25, "line_end includes the subsections")
	expect_equal(sections[1].parent, 0, "parent is the index of the section above")
	expect_equal(sections[2].level, 3, "level of a ### heading")
	expect_equal(sections[2].line_start, 13, "line_start of a heading inside a section")
	expect_equal(sections[2].line_end, 19, "line_end of a leaf section")
	expect(sections[1].text.contains("Copy the file."), "text is the body without the heading")
	expect(not sections[1].text.contains("Windows"), "text stops before a subsection")
	expect(sections[2].text.contains("# Not a heading"), "a # in a code block is not a heading")
	expect_equal(sections[3].title, "Table", "the last section is Table")


func _test_find_and_get() -> void:
	var guide := load(GUIDE) as Markdown
	expect_equal(guide.find_section_at_line(1), -1, "find_section_at_line() before the first heading is -1")
	expect_equal(guide.find_section_at_line(14), 2, "find_section_at_line() returns the innermost section")
	expect_equal(guide.find_section_at_line(21), 3, "find_section_at_line() in the table section")
	var windows := guide.get_section(PackedStringArray(["Guide", "Install", "Windows"]))
	expect(windows != null and windows.level == 3, "get_section() finds a section by its title path")
	expect(guide.get_section(PackedStringArray(["Guide", "Nope"])) == null, "get_section() is null for a missing title")
	expect(guide.get_section(PackedStringArray(["Install"])) == null, "get_section() needs the path from the top level")


func _test_edits() -> void:
	var doc := _fresh()
	expect_equal(doc.rename_section(1, "Setup"), OK, "rename_section()")
	expect_equal(doc.get_sections()[1].title, "Setup", "the heading has the new title")
	expect(doc.get_text().contains("| a | 1 |"), "the rest of the text stays as it is")
	expect_equal(doc.rename_section(1, ""), ERR_INVALID_PARAMETER, "rename_section() rejects an empty title")

	doc = _fresh()
	expect_equal(doc.add_section("Notes", 0), 4, "add_section() returns the index of the new section")
	expect_equal(doc.get_sections()[4].level, 2, "a child gets the level below its parent")
	expect_equal(doc.get_sections()[4].parent, 0, "parent of the new section")

	doc = _fresh()
	expect_equal(doc.move_section(2, 0, 1), OK, "move_section() moves the section with its text")
	expect_equal(doc.get_sections()[2].title, "Windows", "the moved section is now at index 2")
	expect_equal(doc.get_sections()[2].level, 2, "moved headings change level by the same amount")
	expect_equal(doc.get_sections()[2].parent, 0, "the moved section has the new parent")
	expect_equal(doc.move_section(0, 0, 0), ERR_INVALID_PARAMETER, "move_section() into itself fails")

	doc = _fresh()
	expect_equal(doc.remove_section(1), OK, "remove_section()")
	expect_equal(doc.get_section_count(), 2, "remove_section() removes the subsections too")

	doc = _fresh()
	expect_equal(doc.set_section_level(1, 3), OK, "set_section_level()")
	expect_equal(doc.get_sections()[2].level, 4, "the subsections move by the same amount")
	expect_equal(doc.set_section_level(3, 9), OK, "set_section_level() clamps to 6")
	expect_equal(doc.get_sections()[3].level, 6, "level 6 is the deepest")


func _kinds(issues: Array) -> Array:
	var kinds := []
	for issue in issues:
		kinds.append(issue["kind"])
	return kinds


func _test_validate() -> void:
	var issues := (load(GUIDE) as Markdown).validate()
	var broken := issues.filter(func(issue): return issue["kind"] == Markdown.ISSUE_LINK_BROKEN)
	expect_equal(broken.size(), 1, "validate() finds the one broken link")
	expect_equal(broken[0]["line"], 7, "line counts from 1")
	expect(String(broken[0]["message"]).length() > 0, "an issue has a message")
	var quiet := (load(GUIDE) as Markdown).validate([Markdown.ISSUE_LINK_BROKEN])
	expect(not _kinds(quiet).has(Markdown.ISSUE_LINK_BROKEN), "disabled_kinds leaves the kind out")
	var skipped := Markdown.new()
	skipped.set_text("# A\n### Deep\n")
	expect_equal(_kinds(skipped.validate()), [Markdown.ISSUE_HEADING_LEVEL_SKIPPED], "a heading level is skipped")
	var twins := Markdown.new()
	twins.set_text("# A\n## B\n## B\n")
	expect_equal(_kinds(twins.validate()), [Markdown.ISSUE_HEADING_DUPLICATE], "the same title twice under one parent")
	var fence := Markdown.new()
	fence.set_text("# A\n```\ncode\n")
	expect(_kinds(fence.validate()).has(Markdown.ISSUE_CODE_FENCE_UNCLOSED), "a code fence is never closed")
	var table := Markdown.new()
	table.set_text("# A\n\n| a | b |\n|---|---|\n| 1 |\n")
	expect(_kinds(table.validate()).has(Markdown.ISSUE_TABLE_COLUMN_COUNT), "a row with another cell count than the header")
	var spaces := Markdown.new()
	spaces.set_text("# A\n\ntext   \nfine  \nnext\n")
	var trailing := spaces.validate().filter(func(issue): return issue["kind"] == Markdown.ISSUE_TRAILING_SPACES)
	expect_equal(trailing.size(), 1, "three trailing spaces are an issue, exactly two are a hard line break")
	expect_equal(trailing[0]["line"], 3, "the line of the trailing spaces")
	var anchor := Markdown.new()
	anchor.set_text("# Real\n\n[ok](#real) [bad](#missing) [web](https://example.com/x.md)\n")
	expect_equal(_kinds(anchor.validate()), [Markdown.ISSUE_LINK_BROKEN], "only the missing anchor is broken, a web link is never checked")
	expect_equal(anchor.validate([Markdown.ISSUE_LINK_BROKEN]).size(), 0, "no issue is left")


func _test_bbcode() -> void:
	var guide := load(GUIDE) as Markdown
	var bbcode := guide.to_bbcode()
	expect(bbcode.contains("[font_size"), "headings become [font_size]")
	expect(bbcode.contains("[table"), "a table becomes [table]")
	expect(bbcode.contains("[code]"), "a fenced block becomes [code]")
	expect(bbcode.contains("[url="), "a link becomes [url=]")
	expect(not bbcode.contains("title: Markdown sample"), "the front matter is dropped")
	expect(guide.to_bbcode(32).contains("[font_size=64]"), "base_font_size 32 makes level 1 64")


func _test_subclass() -> void:
	var counting := CountingMarkdown.new()
	counting.write("# Hi\n")
	expect_equal(counting.writes, 1, "a GDScript subclass adds its own methods")
	expect_equal(counting.get_section_count(), 1, "the subclass keeps the base behaviour")
	expect(counting is Markdown, "a subclass is a Markdown")


func _test_edit_control() -> void:
	var fresh_edit := MarkdownEdit.new()
	expect(fresh_edit.get_validation() == null, "get_validation() is null before the first check")
	fresh_edit.free()
	var edit := MarkdownEdit.new()
	expect(edit is CodeEdit, "MarkdownEdit is a CodeEdit")
	expect_equal(edit.check_delay, 0.3, "check_delay defaults to 0.3 s")
	expect(edit.live_checks, "live_checks defaults to true")
	edit.check_delay = 0.5
	expect_equal(edit.get_check_delay(), 0.5, "set check_delay")
	edit.live_checks = false
	expect(not edit.is_live_checks(), "live_checks can be turned off")
	edit.live_checks = true
	var bound := Markdown.new()
	edit.markdown = bound
	expect(edit.markdown == bound, "markdown is bound")
	edit.validation_changed.connect(func() -> void: _validation_hits += 1)
	edit.outline_changed.connect(func() -> void: _outline_hits += 1)
	edit.text = "# A\n# A\n"
	_validation_hits = 0
	edit.check_now()
	expect_equal(bound.get_text(), "# A\n# A\n", "check_now() writes the text into the Markdown")
	expect_equal(edit.get_validation().get_issue_count(), 1, "the duplicate heading is found")
	expect_equal(edit.get_sections().size(), 2, "get_sections() of the current text")
	expect_equal(_validation_hits, 1, "validation_changed is emitted after a check")
	expect_equal(_outline_hits, 1, "outline_changed is emitted when a heading changed")
	edit.free()


func _test_files() -> void:
	var notes := Markdown.new()
	notes.set_text(FileAccess.get_file_as_string(GUIDE))
	var path := ROOT + "notes.md"
	expect_equal(ResourceSaver.save(notes, path), OK, "ResourceSaver.save() to .md")
	var back := ResourceLoader.load(path, "Markdown", ResourceLoader.CACHE_MODE_IGNORE) as Markdown
	expect_equal(back.get_section_count(), 4, "a saved .md loads with its sections")
	expect_equal(ResourceSaver.save(notes, ROOT + "notes.txt"), ERR_FILE_UNRECOGNIZED, "saving to another extension fails")
	var copy_path := ROOT + "guide.md"
	var file := FileAccess.open(copy_path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(GUIDE))
	file.close()
	var copy := ResourceLoader.load(copy_path, "Markdown", ResourceLoader.CACHE_MODE_IGNORE) as Markdown
	expect(copy.get_section(PackedStringArray(["Guide", "Table"])) != null, "a copy in user:// keeps the sections")
	DirAccess.remove_absolute(copy_path)
	expect(not FileAccess.file_exists(copy_path), "the copy is deleted")
	expect_equal(ResourceLoader.get_resource_type(GUIDE), "Markdown", "get_resource_type() of a .md")
	expect(ClassDB.class_exists("MarkdownEdit"), "the markdown module is built")
