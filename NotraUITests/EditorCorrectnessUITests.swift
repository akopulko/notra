import AppIntents
import XCTest

#if os(macOS)
@MainActor
final class EditorCorrectnessUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testUnicodeCaretFormattingUndoRedoAndPreview() throws {
        let app = try launchVerificationApp()
        defer { app.terminate() }
        let editor = createNote(in: app, text: "abc")
        app.typeKey(.leftArrow, modifierFlags: [])
        app.typeKey(.leftArrow, modifierFlags: .shift)
        app.typeKey(.upArrow, modifierFlags: .command)
        typePlainText("😀", in: editor)
        app.typeKey("b", modifierFlags: .command)
        assertValue("😀****abc", in: editor)
        app.typeKey("z", modifierFlags: .command)
        assertValue("😀abc", in: editor)
        app.typeKey("z", modifierFlags: [.command, .shift])
        assertValue("😀****abc", in: editor)
        app.buttons["Done"].firstMatch.click()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        assertPreviewContains("😀****abc", in: app)
        app.buttons["Edit"].firstMatch.click()
        assertValue("😀****abc", in: app.textViews.firstMatch)
        attachScreenshot("Unicode formatting and history", in: app)
    }

    func testCreationAndRapidSelectionPreserveLatestTextAfterRelaunch() throws {
        let app = try launchVerificationApp()
        defer { app.terminate() }
        let suffix = UUID().uuidString.prefix(8)
        let titleA = "Editor A \(suffix)"
        let titleB = "Editor B \(suffix)"
        _ = createNote(in: app, text: titleA)
        _ = createNote(in: app, text: titleB + "\nunchanged")
        app.buttons["Done"].firstMatch.click()
        openNote(titleA, in: app)
        let editor = app.textViews.firstMatch
        assertValue(titleA, in: editor)
        app.typeKey(.downArrow, modifierFlags: .command)
        typePlainText("\nlatest", in: editor)
        openNote(titleB, in: app)
        assertValue(titleB + "\nunchanged", in: app.textViews.firstMatch)
        openNote(titleA, in: app)
        assertValue(titleA + "\nlatest", in: app.textViews.firstMatch)
        app.buttons["Done"].firstMatch.click()
        assertPreviewContains("latest", in: app)
        app.terminate()
        app.launch()
        app.activate()
        openNote(titleA, in: app)
        assertValue(titleA + "\nlatest", in: app.textViews.firstMatch)
        attachScreenshot("Saved note after relaunch", in: app)
    }

    func testCodeAndBracketLabelFormatting() throws {
        let app = try launchVerificationApp()
        defer { app.terminate() }
        let editor = createNote(in: app, text: "a`b")
        app.typeKey("a", modifierFlags: .command)
        app.typeKey("c", modifierFlags: [.command, .option])
        assertValue("``a`b``", in: editor)
        app.buttons["Done"].firstMatch.click()
        assertPreviewContains("a`b", in: app)
        app.buttons["Edit"].firstMatch.click()
        let reopenedEditor = app.textViews.firstMatch
        reopenedEditor.click()
        app.typeKey("a", modifierFlags: .command)
        typePlainText("a]b", in: reopenedEditor)
        app.typeKey("a", modifierFlags: .command)
        app.typeKey("k", modifierFlags: .command)
        assertValue("[a\\]b](https://)", in: reopenedEditor)
        attachScreenshot("Escaped link label", in: app)
    }

    private func launchVerificationApp() throws -> XCUIApplication {
        let identifier = try XCTUnwrap(ProcessInfo.processInfo.environment["NOTRA_VERIFICATION_BUNDLE_IDENTIFIER"])
        XCTAssertTrue(identifier.hasPrefix("org.notra.verification.editorfixes.v"))
        guard identifier.hasPrefix("org.notra.verification.editorfixes.v") else {
            throw XCTSkip("Requires a separately gated verification app")
        }
        let app = XCUIApplication(bundleIdentifier: identifier)
        app.launchArguments = [
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "-notes.startNewNoteWith", "emptyNote",
            "-notes.storageLocation", "localStore"
        ]
        app.launch()
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), app.debugDescription)
        return app
    }

    @discardableResult
    private func createNote(in app: XCUIApplication, text: String) -> XCUIElement {
        let create = app.buttons["New Note"].firstMatch
        XCTAssertTrue(create.waitForExistence(timeout: 10), app.debugDescription)
        create.click()
        let editor = app.textViews.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 10), app.debugDescription)
        editor.click()
        assertValue("", in: editor)
        typePlainText(text, in: editor)
        assertValue(text, in: editor)
        return editor
    }

    private func openNote(_ title: String, in app: XCUIApplication) {
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), app.debugDescription)
        row.click()
        let edit = app.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 10), app.debugDescription)
        edit.click()
        XCTAssertTrue(app.textViews.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        app.textViews.firstMatch.click()
    }

    private func assertPreviewContains(_ text: String, in app: XCUIApplication) {
        let matches = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        XCTAssertTrue(app.webViews.staticTexts.matching(matches).firstMatch.waitForExistence(timeout: 10), app.debugDescription)
    }

    private func typePlainText(_ text: String, in editor: XCUIElement) {
        XCUIElement.perform(withKeyModifiers: []) {
            editor.typeText(text)
        }
    }

    private func assertValue(_ expected: String, in editor: XCUIElement) {
        let matches = NSPredicate(format: "value == %@", expected)
        let expectation = XCTNSPredicateExpectation(predicate: matches, object: editor)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed, editor.debugDescription)
    }

    private func attachScreenshot(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
#endif
