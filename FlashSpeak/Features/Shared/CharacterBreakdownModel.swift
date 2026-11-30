import Foundation
import Observation

/// The character breakdown of one translation, fetched from the Worker the
/// first time it's opened. `onLoaded` lets the owner save it on the phrase.
@MainActor
@Observable
final class CharacterBreakdownModel {
    enum State: Equatable {
        case idle
        case loading
        case loaded([CharacterEntry])
        case failed(String)
    }

    let text: String
    let languageCode: String
    private(set) var state: State

    @ObservationIgnored var onLoaded: (([CharacterEntry]) -> Void)?
    @ObservationIgnored private let client: any TranslationClient

    init(text: String, languageCode: String, saved: [CharacterEntry]?, client: any TranslationClient) {
        self.text = text
        self.languageCode = languageCode
        self.client = client
        state = saved.map(State.loaded) ?? .idle
    }

    var isAvailable: Bool {
        CharacterBreakdown.isAvailable(for: text, languageCode: languageCode)
    }

    var entries: [CharacterEntry]? {
        if case let .loaded(entries) = state {
            entries
        } else {
            nil
        }
    }

    /// Fetches once; after a failure, tries again.
    func load() async {
        switch state {
        case .idle, .failed: break
        case .loading, .loaded: return
        }
        state = .loading
        do {
            let entries = try await client.breakdown(BreakdownRequest(text: text, language: languageCode))
            state = .loaded(entries)
            onLoaded?(entries)
        } catch .offline {
            state = .failed("The breakdown needs a connection the first time.")
        } catch {
            state = .failed("Couldn't load the breakdown. Try again.")
        }
    }
}
