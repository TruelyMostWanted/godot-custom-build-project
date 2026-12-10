extends FeatureTest
## Full API test of Markdown Validation: Markdown.validate, Markdown.IssueKind, MarkdownEdit.get_issues. Same tests as scripts/cs/Test.cs.


func _run_tests() -> void:
	_test_kinds()
	_test_issue_fields()
	_test_disabled_kinds()
	_test_edit_issues()


func _doc(text: String) -> Markdown:
	var doc := Markdown.new()
	doc.set_text(text)
	return doc


func _kinds(issues: Array) -> Array:
	var kinds := []
	for issue in issues:
		kinds.append(issue["kind"])
	return kinds


func _test_kinds() -> void:
	expect_equal(_doc("# A\n## B\n").validate().size(), 0, "a clean file has no issue")
	expect_equal(_kinds(_doc("# A\n### Deep\n").validate()), [Markdown.ISSUE_HEADING_LEVEL_SKIPPED], "a heading level is skipped")
	expect_equal(_kinds(_doc("# A\n## B\n## B\n").validate()), [Markdown.ISSUE_HEADING_DUPLICATE], "the same title twice under one parent")
	expect(_kinds(_doc("# A\n```\ncode\n").validate()).has(Markdown.ISSUE_CODE_FENCE_UNCLOSED), "a code fence is never closed")
	expect(_kinds(_doc("# A\n\n| a | b |\n|---|---|\n| 1 |\n").validate()).has(Markdown.ISSUE_TABLE_COLUMN_COUNT), "a row with another cell count than the header")
	var anchor := _doc("# Real\n\n[ok](#real) [bad](#missing) [web](https://example.com/x.md)\n")
	expect_equal(_kinds(anchor.validate()), [Markdown.ISSUE_LINK_BROKEN], "only the missing anchor is broken, a web link is never checked")


func _test_issue_fields() -> void:
	var issues := _doc("# A\n\ntext   \nfine  \nnext\n").validate()
	var trailing := issues.filter(func(issue): return issue["kind"] == Markdown.ISSUE_TRAILING_SPACES)
	expect_equal(trailing.size(), 1, "three trailing spaces are an issue, exactly two are a hard line break")
	expect_equal(trailing[0]["line"], 3, "line counts from 1")
	expect(String(trailing[0]["message"]).length() > 0, "an issue has a message")


func _test_disabled_kinds() -> void:
	var anchor := _doc("# Real\n\n[bad](#missing)\n")
	expect_equal(anchor.validate([Markdown.ISSUE_LINK_BROKEN]).size(), 0, "disabled_kinds leaves the kind out")
	expect_equal(anchor.validate().size(), 1, "the kind is back without disabled_kinds")


func _test_edit_issues() -> void:
	var edit := MarkdownEdit.new()
	add_child(edit)
	expect_equal(edit.get_issues().size(), 0, "get_issues is empty before the first check")
	edit.text = "# A\n### Deep\n"
	edit.check_now()
	expect_equal(_kinds(edit.get_issues()), [Markdown.ISSUE_HEADING_LEVEL_SKIPPED], "get_issues returns the issues of the last check")
	edit.queue_free()
