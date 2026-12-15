import Foundation
@testable import Notra
import Testing

/// Covers link cursor placement and table formatting around selections and Unicode text.
struct MarkdownLinkAndTableFormattingTests {
    @Test
    func `link without selection in empty document places cursor inside label`() {
        let text = ""
        let result = MarkdownFormatting.applyLinkResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == "[](https://)")
        #expect(cursorOffset(in: result) == 1)
    }

    @Test
    func `link without selection in middle of text places cursor inside inserted label`() {
        let text = "Hello world"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyLinkResult(to: text, selection: cursor..<cursor)

        #expect(result.text == "Hello[](https://) world")
        #expect(cursorOffset(in: result) == 6)
    }

    @Test
    func `link with selection uses selection as label and places cursor in URL`() {
        let text = "Selected text"
        let result = MarkdownFormatting.applyLinkResult(
            to: text,
            selection: text.startIndex..<text.endIndex
        )

        #expect(result.text == "[Selected text](https://)")
        #expect(cursorOffset(in: result) == 24)
    }

    @Test
    func `link with unicode selection preserves selected text and places cursor in URL`() {
        let text = "A 😀 note"
        let lowerBound = text.firstIndex(of: "😀") ?? text.startIndex
        let upperBound = text.firstIndex(of: "n") ?? text.endIndex
        let result = MarkdownFormatting.applyLinkResult(to: text, selection: lowerBound..<upperBound)

        #expect(result.text == "A [😀 ](https://)note")
        #expect(cursorOffset(in: result) == 15)
    }

    @Test
    func `legacy link command without selection does not insert placeholder`() {
        let markdown = MarkdownFormatting.apply(.link, to: "", selection: nil)

        #expect(markdown == "[](https://)")
    }

    @Test
    func `image at beginning of document uses spec asset reference`() {
        let text = ""
        let result = MarkdownFormatting.applyImageResult(
            to: text,
            selection: text.startIndex..<text.startIndex,
            source: "assets/image.jpg"
        )

        #expect(result.text == "![](assets/image.jpg)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `image at cursor mid line uses block line breaks`() {
        let text = "Some text"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyImageResult(
            to: text,
            selection: cursor..<cursor,
            source: "assets/image.jpg"
        )

        #expect(result.text == "Some\n![](assets/image.jpg)\n text")
        #expect(cursorOffset(in: result) == "Some\n![](assets/image.jpg)\n".count)
    }

    @Test
    func `image selection becomes alt text`() {
        let text = "Selected text"
        let result = MarkdownFormatting.applyImageResult(
            to: text,
            selection: text.startIndex..<text.endIndex,
            source: "assets/image.jpg"
        )

        #expect(result.text == "![Selected text](assets/image.jpg)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `image unicode alt text preserves cursor offset`() {
        let text = "A 😀 note"
        let lowerBound = text.firstIndex(of: "😀") ?? text.startIndex
        let upperBound = text.index(after: lowerBound)
        let result = MarkdownFormatting.applyImageResult(
            to: text,
            selection: lowerBound..<upperBound,
            source: "assets/image.jpg"
        )

        #expect(result.text == "A \n![😀](assets/image.jpg)\n note")
        #expect(cursorOffset(in: result) == "A \n![😀](assets/image.jpg)\n".count)
    }

    @Test
    func `image at cursor after list marker starts on next line`() {
        let text = "-"
        let result = MarkdownFormatting.applyImageResult(
            to: text,
            selection: text.endIndex..<text.endIndex,
            source: "assets/paris-france.jpg"
        )

        #expect(result.text == "-\n![](assets/paris-france.jpg)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `image multiline selection cannot break image syntax`() {
        let text = "Before\n-\nAfter"
        let selection = text.range(of: "\n-\n") ?? text.startIndex..<text.startIndex
        let result = MarkdownFormatting.applyImageResult(
            to: text,
            selection: selection,
            source: "assets/image.jpg"
        )

        #expect(result.text == "Before\n![ - ](assets/image.jpg)\nAfter")
    }

    @Test
    func `attachment link at cursor mid line uses block line breaks`() {
        let text = "Some text"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyAttachmentLinkResult(
            to: text,
            selection: cursor..<cursor,
            label: "report.pdf",
            source: "assets/report.pdf"
        )

        #expect(result.text == "Some\n[report.pdf](assets/report.pdf)\n text")
        #expect(cursorOffset(in: result) == "Some\n[report.pdf](assets/report.pdf)\n".count)
    }

    @Test
    func `attachment at cursor after list marker starts on next line`() {
        let text = "-"
        let result = MarkdownFormatting.applyAttachmentLinkResult(
            to: text,
            selection: text.endIndex..<text.endIndex,
            label: "report.pdf",
            source: "assets/report.pdf"
        )

        #expect(result.text == "-\n[report.pdf](assets/report.pdf)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `appending image reference to empty document uses block formatting`() {
        let result = MarkdownFormatting.appendAttachmentReferenceResult(
            to: "",
            kind: .image,
            source: "assets/image.jpg",
            label: "image.jpg"
        )

        #expect(result.text == "![](assets/image.jpg)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `appending attachment reference to text without trailing newline uses block separator`() {
        let result = MarkdownFormatting.appendAttachmentReferenceResult(
            to: "Body",
            kind: .attachment,
            source: "assets/report.pdf",
            label: "report.pdf"
        )

        #expect(result.text == "Body\n[report.pdf](assets/report.pdf)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `appending image reference to text with trailing newline appends directly`() {
        let result = MarkdownFormatting.appendAttachmentReferenceResult(
            to: "Body\n",
            kind: .image,
            source: "assets/photo.jpg",
            label: "photo.jpg"
        )

        #expect(result.text == "Body\n![](assets/photo.jpg)\n")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `table at beginning of document places cursor after template`() {
        let text = ""
        let result = MarkdownFormatting.applyTableResult(
            to: text,
            selection: text.startIndex..<text.startIndex
        )

        #expect(result.text == tableTemplate)
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `table after existing text starts on next line`() {
        let text = "Some text"
        let result = MarkdownFormatting.applyTableResult(
            to: text,
            selection: text.endIndex..<text.endIndex
        )

        #expect(result.text == "Some text\n\(tableTemplate)")
        #expect(cursorOffset(in: result) == result.text.count)
    }

    @Test
    func `table when cursor is mid line starts on new line and keeps trailing text`() {
        let text = "Some text"
        let cursor = text.firstIndex(of: " ") ?? text.endIndex
        let result = MarkdownFormatting.applyTableResult(to: text, selection: cursor..<cursor)
        let tableEnd = result.text.range(of: "\n text")?.lowerBound ?? result.text.endIndex

        #expect(result.text == "Some\n\(tableTemplate)\n text")
        #expect(result.text.distance(from: result.text.startIndex, to: tableEnd) == cursorOffset(in: result))
    }

    @Test(arguments: ["a]b", "draft].pdf", "😀 [draft] *raw* _text_ `code` \\ &amp; <tag> !"])
    func `generated labels remain literal when parsed`(label: String) throws {
        let selection = label.startIndex..<label.endIndex
        let link = MarkdownFormatting.applyLinkResult(to: label, selection: selection)
        let linkInlines = try paragraphInlines(in: link.text)
        #expect(linkInlines == [.link(destination: "https://", title: nil, children: [.text(label)])])
        #expect(String(link.text[link.selection.lowerBound...]) == ")")
        #expect(link.selection.isEmpty)

        let image = MarkdownFormatting.applyImageResult(to: label, selection: selection, source: "assets/image.jpg")
        #expect(try paragraphInlines(in: image.text) == [.image(source: "assets/image.jpg", title: nil, alt: label)])
        #expect(image.selection.lowerBound == image.text.endIndex)

        let attachment = MarkdownFormatting.applyAttachmentLinkResult(
            to: "",
            selection: "".startIndex..<"".endIndex,
            label: label,
            source: "assets/draft%5D.pdf"
        )
        #expect(try paragraphInlines(in: attachment.text) == [
            .link(destination: "assets/draft%5D.pdf", title: nil, children: [.text(label)])
        ])
        #expect(attachment.selection.lowerBound == attachment.text.endIndex)
    }

    @Test
    func `link escapes closing bracket and maps unicode cursor into URL`() throws {
        let text = "Before 😀]é After"
        let selection = try #require(text.range(of: "😀]é"))
        let result = MarkdownFormatting.applyLinkResult(to: text, selection: selection)
        #expect(result.text == "Before [😀\\]é](https://) After")
        #expect(String(result.text[result.selection.lowerBound...]) == ") After")
    }

    @Test
    func `attachment filename cannot terminate its generated link label`() {
        let result = MarkdownFormatting.appendAttachmentReferenceResult(
            to: "Body",
            kind: .attachment,
            source: "assets/draft%5D.pdf",
            label: "draft].pdf"
        )
        #expect(result.text == "Body\n[draft\\].pdf](assets/draft%5D.pdf)\n")
        #expect(result.selection.lowerBound == result.text.endIndex)
    }

    @Test(arguments: ["\n", "\r\n", "\r"])
    func `image insertion uses existing line boundaries without extra breaks`(newline: String) throws {
        let text = "Before\(newline)chosen\(newline)After"
        let selection = try #require(text.range(of: "chosen"))
        let result = MarkdownFormatting.applyImageResult(to: text, selection: selection, source: "assets/image.jpg")
        #expect(result.text == "Before\(newline)![chosen](assets/image.jpg)\(newline)After")
        #expect(String(result.text[result.selection.lowerBound...]) == "After")
    }

    @Test
    func `attachment insertion preserves existing mixed line endings`() throws {
        let text = "Before\r\nchosen\nAfter"
        let selection = try #require(text.range(of: "chosen"))
        let result = MarkdownFormatting.applyAttachmentLinkResult(
            to: text,
            selection: selection,
            label: "draft].pdf",
            source: "assets/draft%5D.pdf"
        )
        #expect(result.text == "Before\r\n[draft\\].pdf](assets/draft%5D.pdf)\nAfter")
        #expect(String(result.text[result.selection.lowerBound...]) == "After")
    }

    @Test
    func `image CRLF selection becomes one line of alt text`() throws {
        let text = "Before\r\n😀]\r\nAfter"
        let selection = try #require(text.range(of: "\r\n😀]\r\n"))
        let result = MarkdownFormatting.applyImageResult(to: text, selection: selection, source: "assets/image.jpg")
        #expect(result.text == "Before\r\n![ 😀\\] ](assets/image.jpg)\r\nAfter")
        let blocks = SwiftMarkdownParser().parse(result.text).blocks
        let paragraph = try #require(blocks.first)
        guard case let .paragraph(_, inlines) = paragraph else {
            Issue.record("Expected image inside a paragraph")
            return
        }
        #expect(inlines.contains(.image(source: "assets/image.jpg", title: nil, alt: " 😀] ")))
        #expect(String(result.text[result.selection.lowerBound...]) == "After")
    }

    @Test
    func `table insertion uses CRLF without changing other source lines`() throws {
        let text = "Before\r\nAfter\nLast"
        let cursor = try #require(text.range(of: "After")?.lowerBound)
        let result = MarkdownFormatting.applyTableResult(to: text, selection: cursor..<cursor)
        let template = tableTemplate.replacingOccurrences(of: "\n", with: "\r\n")
        #expect(result.text == "Before\r\n\(template)\r\nAfter\nLast")
        #expect(String(result.text[result.selection.lowerBound...]) == "\r\nAfter\nLast")
    }

    private func paragraphInlines(in markdown: String) throws -> [MarkdownInline] {
        let document = SwiftMarkdownParser().parse(markdown)
        let block = try #require(document.blocks.first)
        guard case let .paragraph(_, inlines) = block else {
            Issue.record("Expected a paragraph")
            return []
        }
        return inlines
    }

    private var tableTemplate: String {
        """
        | Header 1 | Header 2 |
        | --- | --- |
        |  |  |
        |  |  |
        """
    }

    private func cursorOffset(in result: MarkdownFormattingResult) -> Int {
        result.text.distance(from: result.text.startIndex, to: result.selection.lowerBound)
    }
}
