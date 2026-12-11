import Foundation

/// Returns formatted Markdown together with the selection that should remain active afterward.
struct MarkdownFormattingResult: Equatable {
    let text: String
    let selection: Range<String.Index>
}

/// Implements selection-aware Markdown transformations without depending on a text-view framework.
enum MarkdownFormatting {
    /// Applies a toolbar command and returns only text for callers that do not own selection state.
    static func apply(_ command: NoteFormattingCommand, to text: String, selection: Range<String.Index>?) -> String {
        let selectedRange = selection ?? text.endIndex..<text.endIndex

        switch command {
        case .bold:
            return applyBoldResult(to: text, selection: selectedRange).text
        case .italic:
            return applyItalicResult(to: text, selection: selectedRange).text
        case .strikethrough:
            return applyStrikethroughResult(to: text, selection: selectedRange).text
        case .heading:
            return applyHeading(level: .h1, to: text, selection: selection)
        case .unorderedList, .orderedList, .quote, .todo:
            return applyLineFormatting(command, to: text, selection: selectedRange)
        case .code:
            return applyCodeResult(to: text, selection: selectedRange).text
        case .link:
            return applyLinkResult(to: text, selection: selectedRange).text
        case .table:
            return applyTableResult(to: text, selection: selectedRange).text
        case .mermaid:
            return applyMermaidResult(to: text, selection: selectedRange).text
        case .image:
            return text
        }
    }

    private static func applyLineFormatting(
        _ command: NoteFormattingCommand,
        to text: String,
        selection: Range<String.Index>
    ) -> String {
        switch command {
        case .unorderedList:
            applyUnorderedListResult(to: text, selection: selection).text
        case .orderedList:
            applyOrderedListResult(to: text, selection: selection).text
        case .quote:
            applyQuoteResult(to: text, selection: selection).text
        case .todo:
            applyTodoResult(to: text, selection: selection).text
        case .bold, .italic, .strikethrough, .heading, .code, .mermaid, .link, .table, .image:
            text
        }
    }

    /// Wraps the selection in strong-emphasis markers, or inserts an empty pair at the cursor.
    static func applyBoldResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        applyEmphasisResult(to: text, selection: selection, marker: "**")
    }

    /// Wraps the selection in emphasis markers that also work inside words.
    static func applyItalicResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        applyEmphasisResult(to: text, selection: selection, marker: "_")
    }

    /// Wraps the selection in strikethrough markers while preserving the resulting selection.
    static func applyStrikethroughResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        applyEmphasisResult(to: text, selection: selection, marker: "~~")
    }

    /// Applies inline code to one line, or a fenced code block to a multiline selection.
    static func applyCodeResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        let selectedText = text[selection]
        guard selectedText.contains(where: isLineBreak) else {
            let delimiter = String(repeating: "`", count: longestBacktickRun(in: selectedText) + 1)
            let needsPadding = selectedText.first == "`" || selectedText.last == "`"
                || (selectedText.first == " " && selectedText.last == " " && selectedText.contains { $0 != " " })
            let padding = needsPadding ? " " : ""
            return applyWrappedResult(
                to: text,
                selection: selection,
                prefix: delimiter + padding,
                suffix: padding + delimiter
            )
        }

        let lineRange = expandedSelectedLineRange(in: text, for: selection)
        let body = text[lineRange]
        let fence = String(repeating: "`", count: max(3, longestBacktickRun(in: body) + 1))
        let newline = lineBreak(in: text, near: lineRange.lowerBound)
        let replacement = "\(fence)\(newline)\(body)\(newline)\(fence)"

        return resultReplacingLineRange(lineRange, in: text, with: replacement)
    }

    /// Inserts a Markdown link and places the cursor in the label or URL editing position.
    static func applyLinkResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        let selectedText = escapedLabel(text[selection])
        let replacement = "[\(selectedText)](https://)"
        var result = text

        result.replaceSubrange(selection, with: replacement)

        let replacementStartOffset = text.distance(from: text.startIndex, to: selection.lowerBound)
        let cursorOffset: Int = if selectedText.isEmpty {
            replacementStartOffset + 1
        } else {
            replacementStartOffset + 1 + selectedText.count + 2 + "https://".count
        }
        let cursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: cursor..<cursor)
    }

    /// Inserts the app's starter table at the cursor and keeps the cursor after the table.
    static func applyTableResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        let insertionPoint = selection.lowerBound
        let suffix = text[insertionPoint...]
        let newline = lineBreak(in: text, near: insertionPoint)
        let leadingBreak = needsLeadingLineBreak(in: text, at: insertionPoint) ? newline : ""
        let trailingBreak = suffix.isEmpty || suffix.first.map(isLineBreak) == true ? "" : newline
        let table = tableMarkdown.replacingOccurrences(of: "\n", with: newline)
        let replacement = "\(leadingBreak)\(table)\(trailingBreak)"
        var result = text

        result.replaceSubrange(insertionPoint..<insertionPoint, with: replacement)

        let insertionOffset = text.distance(from: text.startIndex, to: insertionPoint)
        let cursorOffset = insertionOffset + leadingBreak.count + table.count
        let cursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: cursor..<cursor)
    }

    /// Inserts an image link as a block when needed, preserving selected alt text.
    static func applyImageResult(
        to text: String,
        selection: Range<String.Index>,
        source: String
    ) -> MarkdownFormattingResult {
        let selectedText = singleLineImageAltText(from: text[selection])
        let imageMarkdown = "![\(escapedLabel(selectedText))](\(source))"
        return applyBlockResult(to: text, selection: selection, content: imageMarkdown)
    }

    /// Inserts a local attachment link as a block while retaining its display label.
    static func applyAttachmentLinkResult(
        to text: String,
        selection: Range<String.Index>,
        label: String,
        source: String
    ) -> MarkdownFormattingResult {
        let attachmentMarkdown = "[\(escapedLabel(label))](\(source))"
        return applyBlockResult(to: text, selection: selection, content: attachmentMarkdown)
    }

    /// Appends an attachment reference as a block at the end of the document.
    static func appendAttachmentReferenceResult(
        to text: String,
        kind: TextBundleAssetKind,
        source: String,
        label: String
    ) -> MarkdownFormattingResult {
        let insertionRange = text.endIndex..<text.endIndex

        switch kind {
        case .image:
            return applyImageResult(to: text, selection: insertionRange, source: source)
        case .attachment:
            return applyAttachmentLinkResult(
                to: text,
                selection: insertionRange,
                label: label,
                source: source
            )
        }
    }

    /// Inserts one block at the active selection and isolates it from surrounding Markdown.
    private static func applyBlockResult(
        to text: String,
        selection: Range<String.Index>,
        content: String
    ) -> MarkdownFormattingResult {
        let insertionPoint = selection.lowerBound
        let suffix = text[selection.upperBound...]
        let newline = lineBreak(in: text, near: insertionPoint)
        let leadingBreak = needsLeadingLineBreak(in: text, at: insertionPoint) ? newline : ""
        let suffixStartsOnNewLine = suffix.first.map(isLineBreak) == true
        let trailingBreak = suffixStartsOnNewLine ? "" : newline
        let replacement = "\(leadingBreak)\(content)\(trailingBreak)"
        var result = text

        result.replaceSubrange(selection, with: replacement)

        let insertionOffset = text.distance(from: text.startIndex, to: insertionPoint)
        // Move past either the new separator or the existing line break so typing continues below the block.
        let trailingBreakCount = suffixStartsOnNewLine ? 1 : trailingBreak.count
        let cursorOffset = insertionOffset + leadingBreak.count + content.count + trailingBreakCount
        let cursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: cursor..<cursor)
    }

    /// Keeps image syntax on one line when a multiline editor selection becomes alt text.
    private static func singleLineImageAltText(from selectedText: Substring) -> String {
        String(selectedText)
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }

    /// Prefixes every selected line with an unordered-list marker.
    static func applyUnorderedListResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        applyLinePrefixResult(to: text, selection: selection, prefix: "- ")
    }

    /// Prefixes selected lines with sequential ordered-list markers.
    static func applyOrderedListResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        applyOrderedLinePrefixResult(to: text, selection: selection)
    }

    /// Prefixes selected lines with blockquote markers.
    static func applyQuoteResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        applyLinePrefixResult(to: text, selection: selection, prefix: "> ")
    }

    /// Prefixes selected lines with unchecked task-list markers.
    static func applyTodoResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        if selection.isEmpty {
            return resultPrefixingTodoContainingLine(
                in: text,
                cursor: selection.lowerBound
            )
        }

        let lineRange = expandedSelectedLineRange(in: text, for: selection)
        let replacement = transformingLines(text[lineRange]) { line, _ in
            todoLineTransformation(for: line).text
        }

        return resultReplacingLineRange(lineRange, in: text, with: replacement)
    }

    /// Toggles one rendered task marker while preserving every other source byte in the note.
    static func togglingTask(
        in text: String,
        marker: MarkdownTaskMarker,
        to state: MarkdownTaskState
    ) -> String? {
        guard marker.state != state else {
            return nil
        }

        var bytes = Array(text.utf8)
        guard let offset = taskMarkerOffset(in: bytes, marker: marker),
              bytes[offset] == 91,
              bytes[offset + 2] == 93,
              taskState(for: bytes[offset + 1]) == marker.state
        else {
            return nil
        }

        bytes[offset + 1] = switch state {
        case .checked:
            120
        case .unchecked:
            32
        }
        return String(bytes: bytes, encoding: .utf8)
    }

    /// Replaces heading syntax on the line where the selection starts.
    static func applyHeadingResult(
        level: MarkdownHeadingLevel,
        to text: String,
        selection: Range<String.Index>
    ) -> MarkdownFormattingResult {
        let lineRange = lineRange(in: text, containing: selection.lowerBound)
        let selectedText = String(text[lineRange])
        let strippedText = selectedText.removingMarkdownHeadingPrefix()
        let replacement = "\(level.markdownPrefix)\(strippedText)"
        var result = text

        result.replaceSubrange(lineRange, with: replacement)

        let lineStartOffset = text.distance(from: text.startIndex, to: lineRange.lowerBound)
        let cursorOffset = selection.isEmpty
            ? lineStartOffset + level.markdownPrefix.count
            : lineStartOffset + replacement.count
        let cursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: cursor..<cursor)
    }

    /// Convenience heading API used when only the transformed text is needed.
    static func applyHeading(level: MarkdownHeadingLevel, to text: String, selection: Range<String.Index>?) -> String {
        let selectedRange = selection ?? text.endIndex..<text.endIndex
        return applyHeadingResult(level: level, to: text, selection: selectedRange).text
    }

    private static let tableMarkdown = """
    | Header 1 | Header 2 |
    | --- | --- |
    |  |  |
    |  |  |
    """

    /// Adds a prefix to a line range while returning offsets in the new string.
    private static func prefixLines(_ text: String, range: Range<String.Index>, prefix: String) -> String {
        applyLinePrefixResult(to: text, selection: range, prefix: prefix).text
    }

    /// Adds numbered prefixes, restarting numbering at one for the selected range.
    private static func prefixOrderedLines(_ text: String, range: Range<String.Index>) -> String {
        applyOrderedLinePrefixResult(to: text, selection: range).text
    }

    /// Builds a selection result for line-based replacements and accounts for inserted newlines.
    private static func applyLinePrefixResult(
        to text: String,
        selection: Range<String.Index>,
        prefix: String
    ) -> MarkdownFormattingResult {
        if selection.isEmpty {
            return resultPrefixingContainingLine(
                in: text,
                cursor: selection.lowerBound,
                prefix: prefix
            ) { !$0.hasPrefix(prefix) }
        }

        let lineRange = expandedSelectedLineRange(in: text, for: selection)
        let replacement = transformingLines(text[lineRange]) { line, _ in
            line.hasPrefix(prefix) ? String(line) : "\(prefix)\(line)"
        }

        return resultReplacingLineRange(lineRange, in: text, with: replacement)
    }

    /// Builds the ordered-list variant of the line-prefix result.
    private static func applyOrderedLinePrefixResult(
        to text: String,
        selection: Range<String.Index>
    ) -> MarkdownFormattingResult {
        if selection.isEmpty {
            return resultPrefixingContainingLine(
                in: text,
                cursor: selection.lowerBound,
                prefix: "1. "
            ) { _ in true }
        }

        let lineRange = expandedSelectedLineRange(in: text, for: selection)
        let replacement = transformingLines(text[lineRange]) { line, index in
            "\(index + 1). \(line)"
        }

        return resultReplacingLineRange(lineRange, in: text, with: replacement)
    }

    /// Replaces a source line range and maps the cursor to the end of the replacement.
    private static func resultReplacingLineRange(
        _ lineRange: Range<String.Index>,
        in text: String,
        with replacement: String
    ) -> MarkdownFormattingResult {
        var result = text
        result.replaceSubrange(lineRange, with: replacement)
        let cursorOffset = text.distance(from: text.startIndex, to: lineRange.lowerBound) + replacement.count
        let cursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: cursor..<cursor)
    }

    /// Prefixes the containing line when the cursor selection is empty.
    private static func resultPrefixingContainingLine(
        in text: String,
        cursor: String.Index,
        prefix: String,
        shouldPrefixLine: (Substring) -> Bool
    ) -> MarkdownFormattingResult {
        let lineRange = lineRange(in: text, containing: cursor)
        let line = text[lineRange]

        guard shouldPrefixLine(line) else {
            return MarkdownFormattingResult(text: text, selection: cursor..<cursor)
        }

        var result = text
        result.replaceSubrange(lineRange.lowerBound..<lineRange.lowerBound, with: prefix)

        let cursorOffset = text.distance(from: text.startIndex, to: cursor) + prefix.count
        let adjustedCursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: adjustedCursor..<adjustedCursor)
    }

    /// Expands a character selection to whole lines while avoiding an accidental extra blank line.
    private static func expandedSelectedLineRange(
        in text: String,
        for range: Range<String.Index>
    ) -> Range<String.Index> {
        let lower = text[..<range.lowerBound].lastIndex(where: isLineBreak).map { text.index(after: $0) } ?? text.startIndex
        let upperBound = trimmedTrailingLineBreakUpperBound(for: range, in: text)
        let upper = text[upperBound...].firstIndex(where: isLineBreak) ?? text.endIndex

        return lower..<upper
    }

    /// Keeps a trailing newline outside the editable line range when it is only a boundary.
    private static func trimmedTrailingLineBreakUpperBound(
        for range: Range<String.Index>,
        in text: String
    ) -> String.Index {
        guard !range.isEmpty,
              range.upperBound > text.startIndex
        else {
            return range.upperBound
        }

        let previousIndex = text.index(before: range.upperBound)
        guard isLineBreak(text[previousIndex]) else {
            return range.upperBound
        }

        return previousIndex
    }

    /// Returns the full logical line containing a source index.
    private static func lineRange(in text: String, containing index: String.Index) -> Range<String.Index> {
        let lower = text[..<index].lastIndex(where: isLineBreak).map { text.index(after: $0) } ?? text.startIndex
        let upper = text[index...].firstIndex(where: isLineBreak) ?? text.endIndex
        return lower..<upper
    }

    /// Determines whether a block insertion needs a separator before the current cursor.
    private static func needsLeadingLineBreak(in text: String, at index: String.Index) -> Bool {
        guard index > text.startIndex else {
            return false
        }

        return !isLineBreak(text[text.index(before: index)])
    }
}

extension MarkdownFormatting {
    /// Inserts a Mermaid fence and selects its editable diagram source.
    static func applyMermaidResult(to text: String, selection: Range<String.Index>) -> MarkdownFormattingResult {
        let newline = lineBreak(in: text, near: selection.lowerBound)
        let body = selection.isEmpty ? "flowchart TD\(newline)    A --> B" : String(text[selection])
        let fenceLength = max(3, longestBacktickRun(in: body[...]) + 1)
        let fence = String(repeating: "`", count: fenceLength)
        let terminatedBody = body.last.map(isLineBreak) == true ? body : body + newline
        let content = "\(fence)mermaid\(newline)\(terminatedBody)\(fence)"
        let result = applyBlockResult(to: text, selection: selection, content: content)
        let insertionOffset = text.distance(from: text.startIndex, to: selection.lowerBound)
        let leadingBreak = needsLeadingLineBreak(in: text, at: selection.lowerBound) ? 1 : 0
        let bodyStartOffset = insertionOffset + leadingBreak + fenceLength + "mermaid\n".count
        let lower = result.text.index(result.text.startIndex, offsetBy: bodyStartOffset)
        let upper = result.text.index(result.text.startIndex, offsetBy: bodyStartOffset + body.count)
        return MarkdownFormattingResult(text: result.text, selection: lower..<upper)
    }
}

private extension MarkdownFormatting {
    /// Applies a wrapper, placing the caret inside empty markers or after selected content.
    static func applyWrappedResult(
        to text: String,
        selection: Range<String.Index>,
        prefix: String,
        suffix: String
    ) -> MarkdownFormattingResult {
        let selectedText = String(text[selection])
        let replacement = "\(prefix)\(selectedText)\(suffix)"
        var result = text

        result.replaceSubrange(selection, with: replacement)

        let replacementOffset = selectedText.isEmpty ? prefix.count : replacement.count
        let cursorOffset = text.distance(from: text.startIndex, to: selection.lowerBound) + replacementOffset
        let cursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: cursor..<cursor)
    }

    /// Keeps selected boundary whitespace outside delimiters without moving the final caret before it.
    static func applyEmphasisResult(
        to text: String,
        selection: Range<String.Index>,
        marker: String
    ) -> MarkdownFormattingResult {
        guard !selection.isEmpty else {
            let delimiter = emphasisDelimiter(marker, in: text, selection: selection)
            return applyWrappedResult(to: text, selection: selection, prefix: delimiter, suffix: delimiter)
        }

        let selectedText = text[selection]
        guard let lower = selectedText.firstIndex(where: { !$0.isWhitespace }),
              let last = selectedText.lastIndex(where: { !$0.isWhitespace })
        else {
            return MarkdownFormattingResult(text: text, selection: selection.upperBound..<selection.upperBound)
        }

        let upper = text.index(after: last)
        let delimiter = emphasisDelimiter(marker, in: text, selection: lower..<upper)
        let wrapped = applyWrappedResult(to: text, selection: lower..<upper, prefix: delimiter, suffix: delimiter)
        let trailingCount = text.distance(from: upper, to: selection.upperBound)
        let cursor = wrapped.text.index(wrapped.selection.upperBound, offsetBy: trailingCount)
        return MarkdownFormattingResult(text: wrapped.text, selection: cursor..<cursor)
    }

    static func emphasisDelimiter(_ marker: String, in text: String, selection: Range<String.Index>) -> String {
        guard marker == "_" else {
            return marker
        }
        let lower = selection.lowerBound
        let upper = selection.upperBound
        let intraword = (lower > text.startIndex && !text[text.index(before: lower)].isWhitespace)
            || (upper < text.endIndex && !text[upper].isWhitespace)
        return intraword ? "*" : "_"
    }

    /// Escapes label syntax, including escapes and entities, so generated labels render literally.
    static func escapedLabel(_ label: some StringProtocol) -> String {
        var escaped = ""
        for character in label {
            if "\\[]`*_!<>&".contains(character) {
                escaped.append("\\")
            }
            escaped.append(character)
        }
        return escaped
    }

    static func longestBacktickRun(in text: Substring) -> Int {
        var longest = 0
        var current = 0
        for character in text {
            if character == "`" {
                current += 1
                longest = max(longest, current)
            } else {
                current = 0
            }
        }
        return longest
    }

    static func isLineBreak(_ character: Character) -> Bool {
        character == "\n" || character == "\r\n" || character == "\r"
    }

    /// Uses a nearby source separator only for newly inserted lines; existing separators stay untouched.
    static func lineBreak(in text: String, near index: String.Index) -> String {
        if let previous = text[..<index].lastIndex(where: isLineBreak) {
            return String(text[previous])
        }
        if let next = text[index...].firstIndex(where: isLineBreak) {
            return String(text[next])
        }
        return "\n"
    }

    /// Transforms line content without splitting CRLF graphemes or normalizing mixed line endings.
    static func transformingLines(
        _ text: Substring,
        transform: (Substring, Int) -> String
    ) -> String {
        var result = ""
        var start = text.startIndex
        var line = 0
        for index in text.indices where isLineBreak(text[index]) {
            result += transform(text[start..<index], line)
            result.append(text[index])
            start = text.index(after: index)
            line += 1
        }
        result += transform(text[start...], line)
        return result
    }

    /// Resolves a one-based UTF-8 task location without converting Unicode source to character offsets.
    static func taskMarkerOffset(in bytes: [UInt8], marker: MarkdownTaskMarker) -> Int? {
        guard marker.line > 0, marker.column > 0 else {
            return nil
        }

        var line = 1
        var lineStart = 0
        while line < marker.line {
            guard let newlineOffset = bytes[lineStart...].firstIndex(where: { $0 == 10 || $0 == 13 }) else {
                return nil
            }
            lineStart = newlineOffset + 1
            if bytes[newlineOffset] == 13, lineStart < bytes.count, bytes[lineStart] == 10 {
                lineStart += 1
            }
            line += 1
        }

        let offset = lineStart + marker.column - 1
        guard offset + 2 < bytes.count else {
            return nil
        }
        return offset
    }

    /// Converts the ASCII task-marker byte into the corresponding Markdown task state.
    static func taskState(for byte: UInt8) -> MarkdownTaskState? {
        switch byte {
        case 32:
            .unchecked
        case 88, 120:
            .checked
        default:
            nil
        }
    }

    /// Applies task syntax to one line while preserving existing task markers and bare list markers.
    static func resultPrefixingTodoContainingLine(
        in text: String,
        cursor: String.Index
    ) -> MarkdownFormattingResult {
        let lineRange = lineRange(in: text, containing: cursor)
        let line = text[lineRange]

        guard !hasTaskMarker(line) else {
            return MarkdownFormattingResult(text: text, selection: cursor..<cursor)
        }

        let transformation = todoLineTransformation(for: line)
        var result = text
        result.replaceSubrange(lineRange, with: transformation.text)

        let lineStartOffset = text.distance(from: text.startIndex, to: lineRange.lowerBound)
        let cursorOffsetInLine = text.distance(from: lineRange.lowerBound, to: cursor)
        let replacementCursorOffsetInLine = cursorOffsetInLine <= transformation.consumedPrefixLength
            ? todoPrefix.count
            : todoPrefix.count + cursorOffsetInLine - transformation.consumedPrefixLength
        let cursorOffset = lineStartOffset + replacementCursorOffsetInLine
        let adjustedCursor = result.index(result.startIndex, offsetBy: cursorOffset)

        return MarkdownFormattingResult(text: result, selection: adjustedCursor..<adjustedCursor)
    }

    /// Replaces a bare unindented list marker without treating it as task content.
    static func todoLineTransformation(for line: Substring) -> TodoLineTransformation {
        guard !hasTaskMarker(line) else {
            return TodoLineTransformation(text: String(line), consumedPrefixLength: 0)
        }

        guard let markerEnd = bareListMarkerEnd(in: line) else {
            return TodoLineTransformation(text: "\(todoPrefix)\(line)", consumedPrefixLength: 0)
        }

        return TodoLineTransformation(
            text: "\(todoPrefix)\(line[markerEnd...])",
            consumedPrefixLength: line.distance(from: line.startIndex, to: markerEnd)
        )
    }

    /// Finds a bare list marker at column zero, excluding thematic breaks.
    static func bareListMarkerEnd(in line: Substring) -> Substring.Index? {
        guard line.first == "-" else {
            return nil
        }

        let markerEnd = line.index(after: line.startIndex)
        guard markerEnd == line.endIndex || isHorizontalWhitespace(line[markerEnd]), !isThematicBreak(line) else {
            return nil
        }

        var contentStart = markerEnd
        while contentStart < line.endIndex, isHorizontalWhitespace(line[contentStart]) {
            contentStart = line.index(after: contentStart)
        }

        return contentStart
    }

    /// Keeps checkbox markers unchanged, including Markdown's optional three-space indentation.
    static func hasTaskMarker(_ line: Substring) -> Bool {
        var markerStart = line.startIndex
        var leadingSpaceCount = 0
        while leadingSpaceCount < 3 && markerStart < line.endIndex && line[markerStart] == " " {
            leadingSpaceCount += 1
            markerStart = line.index(after: markerStart)
        }

        let content = line[markerStart...]
        for marker in ["- [ ]", "- [x]", "- [X]"] {
            guard content.hasPrefix(marker) else {
                continue
            }

            let suffixStart = content.index(content.startIndex, offsetBy: marker.count)
            return suffixStart == content.endIndex || isHorizontalWhitespace(content[suffixStart])
        }

        return false
    }

    /// Distinguishes hyphen-only thematic breaks from a bare list marker.
    static func isThematicBreak(_ line: Substring) -> Bool {
        var hyphenCount = 0

        for character in line {
            if character == "-" {
                hyphenCount += 1
            } else if !isHorizontalWhitespace(character) {
                return false
            }
        }

        return hyphenCount >= 3
    }

    static func isHorizontalWhitespace(_ character: Character) -> Bool {
        character == " " || character == "\t"
    }

    static let todoPrefix = "- [ ] "

    struct TodoLineTransformation {
        let text: String
        let consumedPrefixLength: Int
    }
}

private extension Substring {
    func removingMarkdownHeadingPrefix() -> Substring {
        var currentIndex = startIndex
        var markerCount = 0

        while currentIndex < endIndex, self[currentIndex] == "#", markerCount < 6 {
            markerCount += 1
            currentIndex = index(after: currentIndex)
        }

        guard markerCount > 0, currentIndex < endIndex, self[currentIndex] == " " else {
            return self
        }

        return self[index(after: currentIndex)...]
    }
}

private extension String {
    func removingMarkdownHeadingPrefix() -> Substring {
        self[...].removingMarkdownHeadingPrefix()
    }
}
