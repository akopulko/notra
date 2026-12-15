import Foundation
@testable import Notra
import SwiftUI
import Testing

#if os(macOS)
import AppKit
#else
import UIKit
#endif

@MainActor
struct MarkdownEditorStateTests {
    @Test
    func `caret movement does not restore an old unicode selection`() {
        let selection = MarkdownEditorSelectionStore()
        selection.record(.init(lowerOffset: 1, upperOffset: 2))
        selection.record(.init(lowerOffset: 0, upperOffset: 0))
        selection.record(.init(lowerOffset: 2, upperOffset: 2))
        let text = "😀abc"
        let range = selection.snapshot.range(in: text)
        let result = MarkdownFormatting.applyBoldResult(to: text, selection: range)
        #expect(range.isEmpty)
        #expect(range.lowerBound.utf16Offset(in: text) == 2)
        #expect(result.text == "😀****abc")
    }

    @Test
    func `invalid surrogate selection cannot create A reversed range`() {
        let text = "😀abc"
        let range = MarkdownEditorSelectionSnapshot(lowerOffset: 1, upperOffset: 2).range(in: text)
        #expect(range == text.endIndex..<text.endIndex)
    }

    @Test
    func `coalesced edits remove obsolete heading colors`() async throws {
        let fixture = EditorFixture(text: "# a\nbody")
        fixture.update()
        fixture.replace(NSRange(location: 0, length: 1), with: "x")
        fixture.replace(NSRange(location: 8, length: 0), with: "!")
        let expectedColor = MarkdownTheme.light.editor.normalText.platformColor
        try await fixture.waitForColor(expectedColor, at: 0)
        #expect(fixture.text == "x a\nbody!")
        #expect(fixture.color(at: 0) == expectedColor)
    }

    @Test
    func `typing into an empty editor survives immediate refresh`() async throws {
        let fixture = EditorFixture(text: "")
        fixture.update()
        fixture.replace(NSRange(location: 0, length: 0), with: "# heading")
        fixture.update()
        let expectedColor = MarkdownTheme.light.color(for: .headingMarker).platformColor
        try await fixture.waitForColor(expectedColor, at: 0)
        #expect(fixture.color(at: 0) == expectedColor)
    }

    @Test
    func `theme refresh includes pending text edits`() {
        let fixture = EditorFixture(text: "# old\nbody")
        fixture.update()
        fixture.replace(NSRange(location: 0, length: 1), with: "x")
        fixture.coordinator.parent = fixture.editor(theme: .dark)
        fixture.update()
        #expect(fixture.color(at: 0) == MarkdownTheme.dark.editor.normalText.platformColor)
    }
}

@MainActor
private final class EditorFixture {
    var text: String
    let bridge = MarkdownTextEditorBridge()
    let selection = MarkdownEditorSelectionStore()
    lazy var coordinator = editor(theme: .light).makeCoordinator()

    init(text: String) {
        self.text = text
    }

    func editor(theme: MarkdownTheme) -> MarkdownNativeTextEditor {
        MarkdownNativeTextEditor(
            text: Binding(get: { self.text }, set: { self.text = $0 }),
            fontName: AppearanceFont.defaultName,
            fontSize: AppearanceFont.defaultSize,
            theme: theme,
            bridge: bridge,
            selectionStore: selection,
            focusEditorRequest: 0
        )
    }

    func update() {
        #if os(macOS)
        coordinator.update(scrollView: coordinator.scrollView)
        #else
        coordinator.update(textView: coordinator.textView)
        #endif
    }

    func replace(_ range: NSRange, with replacement: String) {
        let textView = coordinator.textView
        #if os(macOS)
        _ = coordinator.textView(textView, shouldChangeTextIn: range, replacementString: replacement)
        textView.textStorage?.replaceCharacters(in: range, with: replacement)
        coordinator.textDidChange(Notification(name: NSText.didChangeNotification, object: textView))
        #else
        _ = coordinator.textView(textView, shouldChangeTextIn: range, replacementText: replacement)
        textView.textStorage.replaceCharacters(in: range, with: replacement)
        coordinator.textViewDidChange(textView)
        #endif
    }

    func waitForColor(_ expectedColor: MarkdownPlatformColor, at offset: Int) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(5))
        while color(at: offset) != expectedColor, clock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    func color(at offset: Int) -> MarkdownPlatformColor? {
        #if os(macOS)
        coordinator.textView.layoutManager?.temporaryAttributes(
            atCharacterIndex: offset,
            effectiveRange: nil
        )[.foregroundColor] as? NSColor
        #else
        coordinator.textView.textStorage.attribute(.foregroundColor, at: offset, effectiveRange: nil) as? UIColor
        #endif
    }
}
