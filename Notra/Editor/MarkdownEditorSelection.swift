import Foundation

/// Stores the editor selection as UTF-16 offsets so UIKit and AppKit can share it.
struct MarkdownEditorSelectionSnapshot: Equatable {
    var lowerOffset = 0
    var upperOffset = 0

    var isEmpty: Bool {
        lowerOffset == upperOffset
    }

    func offsetDescription(in text: String) -> String {
        """
        offsets=\(lowerOffset)..<\(upperOffset); \
        isEmpty=\(isEmpty); textUTF16Length=\(text.utf16.count)
        """
    }

    func range(in text: String) -> Range<String.Index> {
        let lower = min(max(lowerOffset, 0), text.utf16.count)
        let upper = min(max(upperOffset, lower), text.utf16.count)
        let lowerUTF16 = text.utf16.index(text.utf16.startIndex, offsetBy: lower)
        let upperUTF16 = text.utf16.index(text.utf16.startIndex, offsetBy: upper)
        guard let lowerIndex = String.Index(lowerUTF16, within: text),
              let upperIndex = String.Index(upperUTF16, within: text)
        else {
            return text.endIndex..<text.endIndex
        }
        return lowerIndex..<upperIndex
    }
}

/// Tracks only the native editor's current selection, including deliberate caret movement.
final class MarkdownEditorSelectionStore {
    var snapshot = MarkdownEditorSelectionSnapshot()

    func record(_ newSnapshot: MarkdownEditorSelectionSnapshot) {
        snapshot = newSnapshot
    }
}
