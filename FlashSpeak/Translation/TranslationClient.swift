/// Translation, clarification and suggestions, through the Worker.
protocol TranslationClient: Sendable {
    /// One to three equally natural options, most common first.
    func translate(_ request: TranslationRequest) async throws(TranslationError) -> [TranslationResult]
    func clarify(_ request: ClarificationRequest) async throws(TranslationError) -> ClarificationResult
    func suggest(_ request: SuggestionRequest) async throws(TranslationError) -> [SuggestedPhrase]
    /// The characters of a Mandarin or Japanese phrase, broken down.
    func breakdown(_ request: BreakdownRequest) async throws(TranslationError) -> [CharacterEntry]
    func flag(_ report: TranslationFlag) async throws(TranslationError)
}
