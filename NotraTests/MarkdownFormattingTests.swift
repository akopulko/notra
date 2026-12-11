import Foundation
@testable import Notra
import Testing

/// Exercises selection-preserving Markdown transformations for editor commands.
struct MarkdownFormattingTests {
    @Test
    func `applies every heading level`() {
        for level in MarkdownHeadingLevel.allCases {
            let markdown = MarkdownFormatting.applyHeading(
                level: level,
                to: "Heading",
                selection: nil
            )

            #expect(markdown == "\(level.markdownPrefix)Heading")
        }
    }

    @Test
    func `replaces existing heading level`() {
        let markdown = MarkdownFormatting.applyHeading(level: .h3, to: "# Title", selection: nil)

        #expect(markdown == "### Title")
    }

    @Test
    func `applies heading at start of line containing cursor`() {
        let markdown = "Hello world"
        let cursor = markdown.firstIndex(of: " ") ?? markdown.endIndex

        let result = MarkdownFormatting.applyHeadingResult(
            level: .h2,
            to: markdown,
            selection: cursor..<cursor
        )

        #expect(result.text == "## Hello world")
        #expect(cursorOffset(in: result) == 3)
    }

    @Test
    func `applies heading only to selection start line`() {
        let markdown = "One\n## Two\nThree"
        let selection = markdown.startIndex..<markdown.endIndex

        let result = MarkdownFormatting.applyHeadingResult(
            level: .h4,
            to: markdown,
            selection: selection
        )

        #expect(result.text == "#### One\n## Two\nThree")
        #expect(cursorOffset(in: result) == 8)
    }

    @Test
    func `applies heading at beginning of document`() {
        let markdown = "Title"

        let result = MarkdownFormatting.applyHeadingResult(
            level: .h1,
            to: markdown,
            selection: markdown.startIndex..<markdown.startIndex
        )

        #expect(result.text == "# Title")
        #expect(cursorOffset(in: result) == 2)
    }

    @Test
    func `applies heading at end of document`() {
        let markdown = "First\nTitle"

        let result = MarkdownFormatting.applyHeadingResult(
            level: .h3,
            to: markdown,
            selection: markdown.endIndex..<markdown.endIndex
        )

        #expect(result.text == "First\n### Title")
        #expect(cursorOffset(in: result) == 10)
    }

    @Test
    func `heading with unicode line preserves text and cursor offset`() {
        let markdown = "A 😀 note"
        let cursor = markdown.firstIndex(of: "n") ?? markdown.endIndex

        let result = MarkdownFormatting.applyHeadingResult(
            level: .h2,
            to: markdown,
            selection: cursor..<cursor
        )

        #expect(result.text == "## A 😀 note")
        #expect(cursorOffset(in: result) == 3)
    }

    @Test
    func `legacy heading command applies H 1`() {
        let markdown = MarkdownFormatting.apply(.heading, to: "Title", selection: nil)

        #expect(markdown == "# Title")
    }

    @Test
    func `existing inline commands still work`() {
        let text = "value"
        let markdown = MarkdownFormatting.apply(
            .bold,
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(markdown == "**value**")
    }

    @Test
    func `bold without selection in empty document places cursor inside markup`() {
        let text = ""
        let result = MarkdownFormatting.applyBoldResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "****")
        #expect(cursorOffset(in: result) == 2)
    }

    @Test
    func `bold without selection in middle of text places cursor inside inserted markup`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyBoldResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "Hello**** world")
        #expect(cursorOffset(in: result) == 7)
    }

    @Test
    func `bold with selection places cursor after closing markup`() {
        let text = "Selected text"
        let result = MarkdownFormatting.applyBoldResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "**Selected text**")
        #expect(cursorOffset(in: result) == 17)
    }

    @Test
    func `bold with unicode selection preserves selected text`() {
        let text = "A 😀 note"
        let lowerBound = text.firstIndex(of: "😀") ?? text.startIndex
        let upperBound = text.firstIndex(of: "n") ?? text.endIndex
        let result = MarkdownFormatting.applyBoldResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "A **😀** note")
        #expect(cursorOffset(in: result) == 8)
    }

    @Test
    func `italic without selection in empty document places cursor inside markup`() {
        let text = ""
        let result = MarkdownFormatting.applyItalicResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "__")
        #expect(cursorOffset(in: result) == 1)
    }

    @Test
    func `italic without selection in middle of text places cursor inside inserted markup`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyItalicResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "Hello** world")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `italic with selection places cursor after closing markup`() {
        let text = "Selected text"
        let result = MarkdownFormatting.applyItalicResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "_Selected text_")
        #expect(cursorOffset(in: result) == 15)
    }

    @Test
    func `italic with unicode selection preserves selected text`() {
        let text = "A 😀 note"
        let lowerBound = text.firstIndex(of: "😀") ?? text.startIndex
        let upperBound = text.firstIndex(of: "n") ?? text.endIndex
        let result = MarkdownFormatting.applyItalicResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "A _😀_ note")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `strikethrough with selection preserves selected text`() {
        let text = "Selected text"
        let result = MarkdownFormatting.applyStrikethroughResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "~~Selected text~~")
        #expect(cursorOffset(in: result) == 17)
    }

    @Test
    func `code without selection in empty document places cursor inside markup`() {
        let text = ""
        let result = MarkdownFormatting.applyCodeResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "``")
        #expect(cursorOffset(in: result) == 1)
    }

    @Test
    func `code without selection in middle of text places cursor inside inserted markup`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyCodeResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "Hello`` world")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `code with selection places cursor after closing markup`() {
        let text = "Selected text"
        let result = MarkdownFormatting.applyCodeResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "`Selected text`")
        #expect(cursorOffset(in: result) == 15)
    }

    @Test
    func `code with multiple selected lines creates fenced code block`() {
        let text = "first\nsecond"
        let result = MarkdownFormatting.applyCodeResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "```\nfirst\nsecond\n```")
        #expect(cursorOffset(in: result) == 20)
    }

    @Test
    func `code with partial multiline selection expands to whole lines`() {
        let text = "Before\nfirst line\nsecond line\nAfter"
        let lowerBound = text.range(of: "first")?.lowerBound ?? text.startIndex
        let upperBound = text.range(of: "second")?.upperBound ?? text.endIndex
        let result = MarkdownFormatting.applyCodeResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "Before\n```\nfirst line\nsecond line\n```\nAfter")
    }

    @Test
    func `code with unicode selection preserves selected text`() {
        let text = "A 😀 note"
        let lowerBound = text.firstIndex(of: "😀") ?? text.startIndex
        let upperBound = text.firstIndex(of: "n") ?? text.endIndex
        let result = MarkdownFormatting.applyCodeResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "A `😀 `note")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `legacy code command without selection does not insert placeholder`() {
        let markdown = MarkdownFormatting.apply(.code, to: "", selection: nil)

        #expect(markdown == "``")
    }

    @Test
    func `unordered list without selection prefixes containing line`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyUnorderedListResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "- Hello world")
        #expect(cursorOffset(in: result) == 7)
    }

    @Test
    func `unordered list without selection on empty line inserts marker at cursor`() {
        let text = ""
        let result = MarkdownFormatting.applyUnorderedListResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "- ")
        #expect(cursorOffset(in: result) == 2)
    }

    @Test
    func `ordered list without selection on empty line inserts marker at cursor`() {
        let text = ""
        let result = MarkdownFormatting.applyOrderedListResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "1. ")
        #expect(cursorOffset(in: result) == 3)
    }

    @Test
    func `ordered list without selection prefixes containing line`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyOrderedListResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "1. Hello world")
        #expect(cursorOffset(in: result) == 8)
    }

    @Test
    func `unordered list with single selected line prefixes line`() {
        let text = "Apple"
        let result = MarkdownFormatting.applyUnorderedListResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- Apple")
        #expect(cursorOffset(in: result) == 7)
    }

    @Test
    func `unordered list with multi line selection prefixes every line`() {
        let text = "Apple\nBanana\nOrange"
        let result = MarkdownFormatting.applyUnorderedListResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- Apple\n- Banana\n- Orange")
        #expect(cursorOffset(in: result) == 25)
    }

    @Test
    func `ordered list with multi line selection uses sequential numbers`() {
        let text = "Apple\nBanana\nOrange"
        let result = MarkdownFormatting.applyOrderedListResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "1. Apple\n2. Banana\n3. Orange")
        #expect(cursorOffset(in: result) == 28)
    }

    @Test
    func `unordered list with partial line selection prefixes whole line`() {
        let text = "Intro\nApple pie\nOutro"
        let lowerBound = text.range(of: "pie")?.lowerBound ?? text.startIndex
        let upperBound = text.range(of: "pie")?.upperBound ?? text.endIndex
        let result = MarkdownFormatting.applyUnorderedListResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "Intro\n- Apple pie\nOutro")
        #expect(cursorOffset(in: result) == 17)
    }

    @Test
    func `unordered list with selection ending at next line start does not prefix next line`() {
        let text = "Apple\nBanana\nOrange"
        let upperBound = text.range(of: "Orange")?.lowerBound ?? text.endIndex
        let result = MarkdownFormatting.applyUnorderedListResult(
            to: text,
            selection: text.startIndex..<upperBound
        )

        #expect(result.text == "- Apple\n- Banana\nOrange")
        #expect(cursorOffset(in: result) == 16)
    }

    @Test
    func `unordered list with selected empty middle line prefixes empty line`() {
        let text = "Apple\n\nBanana"
        let result = MarkdownFormatting.applyUnorderedListResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- Apple\n- \n- Banana")
        #expect(cursorOffset(in: result) == 19)
    }

    @Test
    func `unordered list with unicode selection preserves cursor offset`() {
        let text = "😀\nNote"
        let result = MarkdownFormatting.applyUnorderedListResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- 😀\n- Note")
        #expect(cursorOffset(in: result) == 10)
    }

    @Test
    func `quote without selection prefixes containing line`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyQuoteResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "> Hello world")
        #expect(cursorOffset(in: result) == 7)
    }

    @Test
    func `quote without selection on empty line inserts marker at cursor`() {
        let text = ""
        let result = MarkdownFormatting.applyQuoteResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "> ")
        #expect(cursorOffset(in: result) == 2)
    }

    @Test
    func `quote with single selected line prefixes line`() {
        let text = "Apple"
        let result = MarkdownFormatting.applyQuoteResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "> Apple")
        #expect(cursorOffset(in: result) == 7)
    }

    @Test
    func `quote with multi line selection prefixes every line`() {
        let text = "Apple\nBanana\nOrange"
        let result = MarkdownFormatting.applyQuoteResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "> Apple\n> Banana\n> Orange")
        #expect(cursorOffset(in: result) == 25)
    }

    @Test
    func `quote with partial line selection prefixes whole line`() {
        let text = "Intro\nApple pie\nOutro"
        let lowerBound = text.range(of: "pie")?.lowerBound ?? text.startIndex
        let upperBound = text.range(of: "pie")?.upperBound ?? text.endIndex
        let result = MarkdownFormatting.applyQuoteResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "Intro\n> Apple pie\nOutro")
        #expect(cursorOffset(in: result) == 17)
    }

    @Test
    func `quote with selection ending at next line start does not prefix next line`() {
        let text = "Apple\nBanana\nOrange"
        let upperBound = text.range(of: "Orange")?.lowerBound ?? text.endIndex
        let result = MarkdownFormatting.applyQuoteResult(
            to: text,
            selection: text.startIndex..<upperBound
        )

        #expect(result.text == "> Apple\n> Banana\nOrange")
        #expect(cursorOffset(in: result) == 16)
    }

    @Test
    func `todo without selection prefixes containing line`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "- [ ] Hello world")
        #expect(cursorOffset(in: result) == 11)
    }

    @Test
    func `todo without selection replaces bare dash`() {
        let text = "-"
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: text.endIndex..<text.endIndex)

        #expect(result.text == "- [ ] ")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `todo without selection replaces bare dash and separator`() {
        let text = "- Item"
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: text.endIndex..<text.endIndex)

        #expect(result.text == "- [ ] Item")
        #expect(cursorOffset(in: result) == 10)
    }

    @Test
    func `todo without selection maps caret after consumed marker`() {
        let text = "- Item"
        let cursor = text.index(text.startIndex, offsetBy: 2)
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "- [ ] Item")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `todo without selection on empty line inserts marker at cursor`() {
        let text = ""
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "- [ ] ")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `todo with single selected line prefixes line`() {
        let text = "Apple"
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- [ ] Apple")
        #expect(cursorOffset(in: result) == 11)
    }

    @Test
    func `todo with multi line selection prefixes every line`() {
        let text = "Apple\nBanana\nOrange"
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- [ ] Apple\n- [ ] Banana\n- [ ] Orange")
        #expect(cursorOffset(in: result) == 37)
    }

    @Test
    func `todo with mixed multiline selection preserves tasks and consumes bare markers`() {
        let text = "- Item\n- [x] Done\nPlain"
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- [ ] Item\n- [x] Done\n- [ ] Plain")
        #expect(cursorOffset(in: result) == 33)
    }

    @Test
    func `todo with partial line selection prefixes whole line`() {
        let text = "Intro\nApple pie\nOutro"
        let lowerBound = text.range(of: "pie")?.lowerBound ?? text.startIndex
        let upperBound = text.range(of: "pie")?.upperBound ?? text.endIndex
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "Intro\n- [ ] Apple pie\nOutro")
        #expect(cursorOffset(in: result) == 21)
    }

    @Test
    func `todo with selection ending at next line start does not prefix next line`() {
        let text = "Apple\nBanana\nOrange"
        let upperBound = text.range(of: "Orange")?.lowerBound ?? text.endIndex
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<upperBound
        )

        #expect(result.text == "- [ ] Apple\n- [ ] Banana\nOrange")
        #expect(cursorOffset(in: result) == 24)
    }

    @Test
    func `todo with unicode selection preserves cursor offset`() {
        let text = "😀\nNote"
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "- [ ] 😀\n- [ ] Note")
        #expect(cursorOffset(in: result) == 18)
    }

    @Test
    func `todo preserves existing task markers`() {
        for text in ["- [ ] Item", "- [x] Done", "- [X] Done"] {
            let result = MarkdownFormatting.applyTodoResult(
                to: text,
                selection: text.startIndex..<text.endIndex
            )

            #expect(result.text == text)
            #expect(cursorOffset(in: result) == text.count)
        }
    }

    @Test
    func `preview task toggle updates only the recorded marker`() {
        let text = "- [ ] First\n  - [x] 😀 Nested\r\n- [ ] First"
        let marker = MarkdownTaskMarker(line: 2, column: 5, state: .checked)

        let toggled = MarkdownFormatting.togglingTask(in: text, marker: marker, to: .unchecked)

        #expect(toggled == "- [ ] First\n  - [ ] 😀 Nested\r\n- [ ] First")
    }

    @Test
    func `preview task toggle rejects stale marker state`() {
        let text = "- [x] Done"
        let marker = MarkdownTaskMarker(line: 1, column: 3, state: .unchecked)

        let toggled = MarkdownFormatting.togglingTask(in: text, marker: marker, to: .checked)

        #expect(toggled == nil)
    }

    @Test
    func `todo preserves indented unchecked task with empty selection`() {
        let text = "  - [ ] Item"
        let cursor = text.endIndex
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: cursor..<cursor)

        #expect(result.text == text)
        #expect(cursorOffset(in: result) == text.count)
    }

    @Test
    func `todo preserves indented checked task with non empty selection`() {
        let text = "   - [x] Done"
        let result = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == text)
        #expect(cursorOffset(in: result) == text.count)
    }

    @Test
    func `todo does not consume non list hyphens or indented markers`() {
        let cases = [
            ("-1", "- [ ] -1"),
            ("A-B", "- [ ] A-B"),
            ("  - Item", "- [ ]   - Item"),
            ("- - -", "- [ ] - - -")
        ]

        for (text, expected) in cases {
            let result = MarkdownFormatting.applyTodoResult(
                to: text,
                selection: text.endIndex..<text.endIndex
            )

            #expect(result.text == expected)
        }
    }

    @Test
    func `todo formatting is idempotent for bare list items`() {
        let text = "- Item"
        let firstResult = MarkdownFormatting.applyTodoResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )
        let secondResult = MarkdownFormatting.applyTodoResult(
            to: firstResult.text,
            selection: firstResult.text.startIndex..<firstResult.text.endIndex
        )

        #expect(secondResult.text == firstResult.text)
        #expect(cursorOffset(in: secondResult) == cursorOffset(in: firstResult))
    }

    @Test
    func `inserts empty table with header`() {
        let markdown = MarkdownFormatting.apply(.table, to: "", selection: nil)

        #expect(markdown == """
        | Header 1 | Header 2 |
        | --- | --- |
        |  |  |
        |  |  |
        """)
    }

    @Test
    func `separates inserted table from existing markdown`() {
        let markdown = MarkdownFormatting.apply(.table, to: "# Title", selection: nil)

        #expect(markdown == """
        # Title
        | Header 1 | Header 2 |
        | --- | --- |
        |  |  |
        |  |  |
        """)
    }

    @Test
    func `mermaid insertion selects default flowchart body`() {
        let result = MarkdownFormatting.applyMermaidResult(
            to: "",
            selection: "".endIndex..<"".endIndex
        )

        #expect(result.text == "```mermaid\nflowchart TD\n    A --> B\n```\n")
        #expect(String(result.text[result.selection]) == "flowchart TD\n    A --> B")
    }

    @Test
    func `mermaid insertion wraps unicode selection and preserves surrounding text`() throws {
        let text = "préfixe café suffixe"
        let lower = try #require(text.range(of: "café")?.lowerBound)
        let upper = try #require(text.range(of: "café")?.upperBound)
        let result = MarkdownFormatting.applyMermaidResult(to: text, selection: lower..<upper)

        #expect(result.text == "préfixe \n```mermaid\ncafé\n```\n suffixe")
        #expect(String(result.text[result.selection]) == "café")
    }

    @Test
    func `mermaid fence exceeds embedded backtick run`() {
        let text = "```` label"
        let result = MarkdownFormatting.applyMermaidResult(to: text, selection: text.startIndex..<text.endIndex)

        #expect(result.text.hasPrefix("`````mermaid\n"))
        #expect(String(result.text[result.selection]) == text)
    }

    @Test
    func `mermaid insertion adds newlines around middle of line selection`() throws {
        let text = "left chosen right"
        let lower = try #require(text.range(of: "chosen")?.lowerBound)
        let upper = try #require(text.range(of: "chosen")?.upperBound)
        let result = MarkdownFormatting.applyMermaidResult(to: text, selection: lower..<upper)

        #expect(result.text == "left \n```mermaid\nchosen\n```\n right")
        #expect(String(result.text[result.selection]) == "chosen")
    }

    @Test(arguments: ["a`b", "`", "``", "`value", "value`", " `value` ", " value ", "  value  ", "value ", " value", " ", "  ", "😀`é "])
    func `inline code round trips literal content`(text: String) throws {
        let result = MarkdownFormatting.applyCodeResult(to: text, selection: text.startIndex..<text.endIndex)
        let document = SwiftMarkdownParser().parse(result.text)
        let block = try #require(document.blocks.first)
        guard case let .paragraph(_, inlines) = block else {
            Issue.record("Expected an inline-code paragraph")
            return
        }
        #expect(inlines == [.code(text)])
        #expect(result.selection.isEmpty)
        #expect(result.selection.lowerBound == result.text.endIndex)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func `code fence exceeds embedded runs and preserves source`(newline: String) throws {
        let text = "first\(newline)````\(newline)😀"
        let result = MarkdownFormatting.applyCodeResult(to: text, selection: text.startIndex..<text.endIndex)
        #expect(result.text == "`````\(newline)\(text)\(newline)`````")
        let document = SwiftMarkdownParser().parse(result.text)
        let block = try #require(document.blocks.first)
        guard case let .codeBlock(_, language, code) = block else {
            Issue.record("Expected a fenced code block")
            return
        }
        #expect(language == nil)
        #expect(code == "first\n````\n😀\n")
        #expect(document.blocks.count == 1)
        #expect(result.selection.lowerBound == result.text.endIndex)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func `code selection ending at next line start leaves that line outside fence`(newline: String) throws {
        let text = "Before\(newline)😀\(newline)After"
        let lower = try #require(text.range(of: "😀")?.lowerBound)
        let upper = try #require(text.range(of: "After")?.lowerBound)
        let result = MarkdownFormatting.applyCodeResult(to: text, selection: lower..<upper)
        #expect(result.text == "Before\(newline)```\(newline)😀\(newline)```\(newline)After")
        #expect(String(result.text[result.selection.lowerBound...]) == "\(newline)After")
    }

    @Test(arguments: [NoteFormattingCommand.bold, .italic, .strikethrough])
    func `emphasis moves whitespace outside markers and preserves caret`(command: NoteFormattingCommand) throws {
        let text = " 😀 word \t"
        let result: MarkdownFormattingResult = switch command {
        case .bold:
            MarkdownFormatting.applyBoldResult(to: text, selection: text.startIndex..<text.endIndex)
        case .italic:
            MarkdownFormatting.applyItalicResult(to: text, selection: text.startIndex..<text.endIndex)
        default:
            MarkdownFormatting.applyStrikethroughResult(to: text, selection: text.startIndex..<text.endIndex)
        }
        let marker = command == .bold ? "**" : command == .italic ? "_" : "~~"
        #expect(result.text == " \(marker)😀 word\(marker) \t")
        #expect(result.selection.isEmpty)
        #expect(result.selection.lowerBound == result.text.endIndex)
        let block = try #require(SwiftMarkdownParser().parse(result.text).blocks.first)
        guard case let .paragraph(_, inlines) = block else {
            Issue.record("Expected an emphasis paragraph")
            return
        }
        let content: [MarkdownInline] = [.text("😀 word")]
        let expected: MarkdownInline = switch command {
        case .bold: .strong(content)
        case .italic: .emphasis(content)
        default: .strikethrough(content)
        }
        #expect(inlines == [expected])
    }

    @Test
    func `italic inside A word parses as emphasis without changing adjacent text`() throws {
        let text = "abcde"
        let selection = try #require(text.range(of: "bcd"))
        let result = MarkdownFormatting.applyItalicResult(to: text, selection: selection)
        #expect(result.text == "a*bcd*e")
        #expect(cursorOffset(in: result) == 6)
        let block = try #require(SwiftMarkdownParser().parse(result.text).blocks.first)
        guard case let .paragraph(_, inlines) = block else {
            Issue.record("Expected an emphasis paragraph")
            return
        }
        #expect(inlines == [.text("a"), .emphasis([.text("bcd")]), .text("e")])
    }

    @Test
    func `whitespace only emphasis does not insert unrenderable markers`() {
        let text = " \t\r\n "
        for command in [NoteFormattingCommand.bold, .italic, .strikethrough] {
            let formatted = MarkdownFormatting.apply(command, to: text, selection: text.startIndex..<text.endIndex)
            #expect(formatted == text)
        }
        let result = MarkdownFormatting.applyBoldResult(to: text, selection: text.startIndex..<text.endIndex)
        #expect(result.selection.isEmpty)
        #expect(result.selection.lowerBound == result.text.endIndex)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func `line commands respect selected line boundaries and empty lines`(newline: String) throws {
        let text = "Before\(newline)😀\(newline)\(newline)Note\(newline)After"
        let lower = try #require(text.range(of: "😀")?.lowerBound)
        let upper = try #require(text.range(of: "After")?.lowerBound)
        let cases: [(NoteFormattingCommand, String)] = [
            (.unorderedList, "- 😀\(newline)- \(newline)- Note"),
            (.orderedList, "1. 😀\(newline)2. \(newline)3. Note"),
            (.quote, "> 😀\(newline)> \(newline)> Note"),
            (.todo, "- [ ] 😀\(newline)- [ ] \(newline)- [ ] Note")
        ]
        for (command, expected) in cases {
            let result = MarkdownFormatting.apply(command, to: text, selection: lower..<upper)
            #expect(result == "Before\(newline)\(expected)\(newline)After")
        }
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func `line commands at caret modify only the containing line`(newline: String) throws {
        let text = "Before\(newline)😀 Note\(newline)After"
        let cursor = try #require(text.range(of: "Note")?.lowerBound)
        let selection = cursor..<cursor
        let results = [
            (MarkdownFormatting.applyUnorderedListResult(to: text, selection: selection), "- "),
            (MarkdownFormatting.applyOrderedListResult(to: text, selection: selection), "1. "),
            (MarkdownFormatting.applyQuoteResult(to: text, selection: selection), "> "),
            (MarkdownFormatting.applyTodoResult(to: text, selection: selection), "- [ ] ")
        ]
        for (result, prefix) in results {
            #expect(result.text == "Before\(newline)\(prefix)😀 Note\(newline)After")
            #expect(String(result.text[result.selection.lowerBound...]) == "Note\(newline)After")
        }
        let heading = MarkdownFormatting.applyHeadingResult(level: .h2, to: text, selection: selection)
        #expect(heading.text == "Before\(newline)## 😀 Note\(newline)After")
        #expect(String(heading.text[heading.selection.lowerBound...]) == "😀 Note\(newline)After")
    }

    @Test
    func `line formatting preserves mixed separators and existing task markers`() {
        let text = "- First\r\n- [x] Done\nPlain\rTail"
        let result = MarkdownFormatting.applyTodoResult(to: text, selection: text.startIndex..<text.endIndex)
        #expect(result.text == "- [ ] First\r\n- [x] Done\n- [ ] Plain\r- [ ] Tail")
        #expect(result.selection.lowerBound == result.text.endIndex)
    }

    @Test
    func `heading replaces only the CRLF line containing the cursor`() throws {
        let text = "Before\r\n# Title\r\nAfter"
        let cursor = try #require(text.range(of: "Title")?.lowerBound)
        let result = MarkdownFormatting.applyHeadingResult(level: .h3, to: text, selection: cursor..<cursor)
        #expect(result.text == "Before\r\n### Title\r\nAfter")
        #expect(String(result.text[result.selection.lowerBound...]) == "Title\r\nAfter")
    }

    @Test
    func `mermaid insertion uses CRLF without duplicating existing boundary`() throws {
        let text = "Before\r\nchosen\r\nAfter"
        let selection = try #require(text.range(of: "chosen"))
        let result = MarkdownFormatting.applyMermaidResult(to: text, selection: selection)
        #expect(result.text == "Before\r\n```mermaid\r\nchosen\r\n```\r\nAfter")
        #expect(String(result.text[result.selection]) == "chosen")
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func `task toggle locates markers across supported line endings`(newline: String) {
        let text = "- [ ] First\(newline)- [ ] 😀"
        let result = MarkdownFormatting.togglingTask(
            in: text,
            marker: MarkdownTaskMarker(line: 2, column: 3, state: .unchecked),
            to: .checked
        )
        #expect(result == "- [ ] First\(newline)- [x] 😀")
    }

    private func cursorOffset(in result: MarkdownFormattingResult) -> Int {
        result.text.distance(from: result.text.startIndex, to: result.selection.lowerBound)
    }
}
