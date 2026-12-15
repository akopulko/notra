import Foundation
import Observation

/// Parses preview text off the view update path and rejects stale asynchronous results.
@MainActor
@Observable
final class MarkdownPreviewModel {
    enum State: Equatable {
        case idle
        case parsed(NotraMarkdownDocument)
    }

    private enum DocumentInput {
        case parsed(NotraMarkdownDocument)
        case pending(Task<NotraMarkdownDocument, Never>)
    }

    private let parser: @Sendable (String) -> NotraMarkdownDocument
    private var parsedMarkdown: String?
    private var requestGeneration = 0
    @ObservationIgnored private var parseTask: Task<Void, Never>?
    @ObservationIgnored private var pendingParse: (markdown: String, task: Task<NotraMarkdownDocument, Never>)?

    var state: State = .idle
    var htmlDocument: MarkdownHTMLDocument?

    init(
        parser: @escaping @Sendable (String) -> NotraMarkdownDocument = { markdown in
            SwiftMarkdownParser().parse(markdown)
        }
    ) {
        self.parser = parser
    }

    deinit {
        parseTask?.cancel()
        pendingParse?.task.cancel()
    }

    /// Parses and prepares HTML away from SwiftUI view evaluation.
    @discardableResult
    func update(
        markdown: String,
        context: MarkdownRenderContext = .empty,
        style: MarkdownStyle = .notra(previewFontName: AppearanceFont.defaultName)
    ) -> Task<Void, Never> {
        requestGeneration += 1
        let generation = requestGeneration
        let inputBytes = markdown.utf8.count
        let startedAt = Date.now
        parseTask?.cancel()

        let input: DocumentInput
        if markdown == parsedMarkdown, case let .parsed(document) = state {
            input = .parsed(document)
        } else if let pendingParse, pendingParse.markdown == markdown {
            input = .pending(pendingParse.task)
        } else {
            pendingParse?.task.cancel()
            let task = Task.detached(priority: .userInitiated) { [parser] in
                parser(markdown)
            }
            pendingParse = (markdown, task)
            input = .pending(task)
        }

        let task = Task {
            let document = switch input {
            case let .parsed(document):
                document
            case let .pending(task):
                await task.value
            }

            guard !Task.isCancelled,
                  generation == requestGeneration
            else {
                return
            }

            var renderer = MarkdownHTMLRenderer(style: style, mode: .preview, context: context)
            let preparedHTML = renderer.render(document, sourceMarkdown: markdown)

            let durationMilliseconds = Int(Date.now.timeIntervalSince(startedAt) * 1000)
            AppLog.debug(
                "Parsed markdown preview; bytes=\(inputBytes); blocks=\(document.blocks.count); "
                    + "durationMs=\(durationMilliseconds)"
            )

            guard !Task.isCancelled,
                  generation == requestGeneration
            else {
                return
            }

            parsedMarkdown = markdown
            pendingParse = nil
            state = .parsed(document)
            htmlDocument = preparedHTML
        }
        parseTask = task
        return task
    }
}
