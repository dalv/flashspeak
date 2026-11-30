import Foundation
import Observation

/// One translated phrase on the result card, before it is saved: the
/// options to pick from, playback, another version, clarifications with a
/// way back, the character breakdown, flagging and saving.
///
/// With `editing`, it works on a saved phrase (the full card in Manage
/// cards): each new version is written to that phrase straight away, and
/// its schedule and review history are kept.
@MainActor
@Observable
final class ResultModel: Identifiable, Hashable {
    nonisolated static func == (lhs: ResultModel, rhs: ResultModel) -> Bool {
        lhs === rhs
    }

    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    enum SaveState: Equatable {
        case unsaved
        case saving
        case saved
        case failed(String)
    }

    let english: String
    let source: PhraseSource
    let languageCode: String
    let register: Register
    /// Identifies this phrase for the per-phrase clarification limit.
    let sessionKey: String
    /// The saved phrase being changed, if any.
    let editing: Phrase?

    /// A set of equally natural translations and the one picked.
    struct Version: Hashable {
        var options: [TranslationResult]
        var selected: Int
    }

    /// One to three options, most common first.
    private(set) var options: [TranslationResult]
    private(set) var selectedOption = 0
    /// Earlier versions, most recent last; "Back to previous version" pops one.
    private(set) var previousVersions: [Version] = []
    private(set) var clarifications: [Clarification] = []
    private(set) var breakdown: CharacterBreakdownModel

    /// The selected option: what plays and what is saved.
    var current: TranslationResult {
        options[selectedOption]
    }

    private(set) var isPlaying = false
    /// The speed of the play in progress, shown next to the play button.
    private(set) var playingSpeed: PlaybackSpeed?
    private(set) var alternation = PlaybackAlternation()
    /// Index into `current.gloss` of the word being spoken.
    private(set) var highlightedWord: Int?
    private(set) var isRetrying = false
    private(set) var retryError: String?
    private(set) var saveState: SaveState = .unsaved
    private(set) var flagged = false
    /// Whether this phrase, as translated now, is already in the set.
    private(set) var duplicate: DuplicateCheck = .none

    @ObservationIgnored private let dependencies: AppDependencies
    /// Breakdowns already fetched this session, by target text, so
    /// switching options doesn't fetch again.
    @ObservationIgnored private var playbackID: UUID?
    @ObservationIgnored private var loadedBreakdowns: [String: [CharacterEntry]] = [:]

    /// `options` must not be empty.
    init(english: String, source: PhraseSource, options: [TranslationResult], dependencies: AppDependencies) {
        precondition(!options.isEmpty, "A result needs at least one option")
        self.english = english
        self.source = source
        self.options = options
        self.dependencies = dependencies
        languageCode = dependencies.settings.currentLanguageCode
        register = dependencies.settings.settings(for: languageCode).register
        sessionKey = UUID().uuidString
        editing = nil
        breakdown = CharacterBreakdownModel(
            text: options[0].targetText, languageCode: languageCode, saved: nil, client: dependencies.translation
        )
        refreshBreakdown()
        refreshDuplicateCheck()
    }

    convenience init(english: String, source: PhraseSource, translation: TranslationResult, dependencies: AppDependencies) {
        self.init(english: english, source: source, options: [translation], dependencies: dependencies)
    }

    /// Works on a saved phrase.
    init(editing phrase: Phrase, dependencies: AppDependencies) {
        english = phrase.englishText
        source = phrase.phraseSource
        languageCode = phrase.languageCode
        register = dependencies.settings.settings(for: phrase.languageCode).register
        sessionKey = phrase.stableID?.uuidString ?? UUID().uuidString
        editing = phrase
        options = [TranslationResult(
            targetText: phrase.targetText,
            romanization: phrase.pronunciation.isEmpty ? nil : phrase.pronunciation,
            reading: phrase.reading,
            gloss: phrase.gloss,
            literal: phrase.literalTranslation,
            alternative: phrase.alternative,
            usageNote: phrase.usageNote,
            level: phrase.level,
            promptVersion: phrase.promptVersion ?? ""
        )]
        clarifications = phrase.clarifications
        saveState = .saved
        self.dependencies = dependencies
        if let saved = phrase.characterBreakdown {
            loadedBreakdowns[phrase.targetText] = saved
        }
        breakdown = CharacterBreakdownModel(
            text: phrase.targetText, languageCode: phrase.languageCode, saved: nil, client: dependencies.translation
        )
        refreshBreakdown()
        refreshDuplicateCheck()
    }

    /// Exact duplicates can't be saved; near ones ask "Save anyway".
    var canSave: Bool {
        if case .exact = duplicate { return false }
        return true
    }

    func refreshDuplicateCheck() {
        let existing = ((try? dependencies.phrases.phrases(in: languageCode, section: .all, sort: .newest)) ?? [])
            .filter { $0 !== editing }
        duplicate = DuplicateDetector(embeddings: dependencies.embeddings)
            .check(english: english, target: current.targetText, among: existing)
    }

    var levelLabel: String? {
        current.level.map { LevelScale.label(for: $0, languageCode: languageCode) }
    }

    var canGoBack: Bool {
        !previousVersions.isEmpty
    }

    var clarificationsRemaining: Int? {
        dependencies.usage.clarificationsRemaining(forPhrase: sessionKey)
    }

    // MARK: - Playback

    /// Auto-play is always at natural speed.
    func playIfAutoPlay() {
        guard dependencies.settings.autoPlay else { return }
        speak(at: .natural)
    }

    /// Taps alternate Slow, Natural, Slow…; a tap while playing stops.
    func play() {
        if isPlaying {
            dependencies.speech.stop()
            return
        }
        speak(at: alternation.takeTap())
    }

    private func speak(at speed: PlaybackSpeed) {
        let speech = dependencies.speech
        speech.stop()
        let text = current.targetText
        let id = UUID()
        playbackID = id
        isPlaying = true
        playingSpeed = speed
        Task {
            await speech.speak(text, role: .target(languageCode), speed: speed) { [weak self] range in
                self?.highlight(range, in: text)
            }
            // A stopped play finishes after the next one has started.
            guard playbackID == id else { return }
            isPlaying = false
            playingSpeed = nil
            highlightedWord = nil
        }
    }

    /// Plays one option from the picker, at natural speed.
    func playOption(at index: Int) {
        guard options.indices.contains(index) else { return }
        dependencies.speech.stop()
        Task {
            await dependencies.speech.speak(options[index].targetText, role: .target(languageCode), speed: .natural)
        }
    }

    /// Plays one character from the breakdown, slowly.
    func playCharacter(_ character: String) {
        Task {
            await dependencies.speech.speak(character, role: .target(languageCode), speed: .slow)
        }
    }

    func playWord(at index: Int) {
        guard current.gloss.indices.contains(index) else { return }
        let word = current.gloss[index].target
        highlightedWord = index
        Task {
            await dependencies.speech.speak(word, role: .target(languageCode), speed: .slow)
            if highlightedWord == index {
                highlightedWord = nil
            }
        }
    }

    private func highlight(_ range: Range<String.Index>, in text: String) {
        if let index = GlossHighlighter.index(of: range, in: text, gloss: current.gloss) {
            highlightedWord = index
        }
    }

    // MARK: - Options and versions

    /// Picks another option; it plays like a new translation.
    func select(option index: Int) {
        guard options.indices.contains(index), index != selectedOption else { return }
        dependencies.speech.stop()
        selectedOption = index
        currentDidChange()
        playIfAutoPlay()
    }

    /// "Try another version": translates again; the current one stays reachable.
    func retry() async {
        guard !isRetrying else { return }
        isRetrying = true
        retryError = nil
        defer { isRetrying = false }
        do {
            let next = try await dependencies.translation.translate(
                TranslationRequest(english: english, language: languageCode, register: register)
            )
            replaceVersion(with: next)
        } catch {
            retryError = error.userMessage
        }
    }

    /// Uses a candidate from a clarification.
    func apply(_ candidate: TranslationResult, clarification: String) {
        clarifications.append(Clarification(text: clarification, previousTargetText: current.targetText, date: .now))
        replaceVersion(with: [candidate])
    }

    /// Records a clarification that kept the current translation.
    func recordKept(clarification: String) {
        clarifications.append(Clarification(text: clarification, previousTargetText: current.targetText, date: .now))
        persistEdit()
    }

    func backToPreviousVersion() {
        guard let previous = previousVersions.popLast() else { return }
        dependencies.speech.stop()
        options = previous.options
        selectedOption = previous.selected
        currentDidChange()
        persistEdit()
    }

    private func replaceVersion(with next: [TranslationResult]) {
        guard !next.isEmpty else { return }
        dependencies.speech.stop()
        previousVersions.append(Version(options: options, selected: selectedOption))
        options = next
        selectedOption = 0
        currentDidChange()
        persistEdit()
        playIfAutoPlay()
    }

    private func currentDidChange() {
        refreshDuplicateCheck()
        refreshBreakdown()
        highlightedWord = nil
        alternation.reset()
    }

    /// A breakdown model for the current text, reusing one fetched earlier.
    private func refreshBreakdown() {
        let text = current.targetText
        breakdown = CharacterBreakdownModel(
            text: text, languageCode: languageCode, saved: loadedBreakdowns[text], client: dependencies.translation
        )
        breakdown.onLoaded = { [weak self] entries in
            guard let self else { return }
            loadedBreakdowns[text] = entries
            if editing != nil, current.targetText == text {
                persistEdit()
            }
        }
    }

    /// Writes the current version to the saved phrase being edited. The
    /// FSRS fields and reviews are left alone.
    private func persistEdit(now: Date = .now) {
        guard let phrase = editing else { return }
        phrase.targetText = current.targetText
        phrase.pronunciation = current.romanization ?? ""
        phrase.reading = current.reading
        phrase.gloss = current.gloss
        phrase.literalTranslation = current.literal
        phrase.alternative = current.alternative
        phrase.usageNote = current.usageNote
        phrase.level = current.level
        phrase.promptVersion = current.promptVersion
        phrase.clarifications = clarifications
        phrase.characterBreakdown = loadedBreakdowns[current.targetText]
        phrase.updatedAt = now
        do {
            try dependencies.phrases.save()
        } catch {
            saveState = .failed("Couldn't save the change. Try again.")
        }
    }

    /// The history sent with the next clarification, oldest first.
    var clarificationHistory: [ClarificationTurn] {
        clarifications.map { ClarificationTurn(clarification: $0.text, targetText: $0.previousTargetText) }
    }

    // MARK: - Flag and save

    func flag(note: String? = nil) async {
        let report = TranslationFlag(
            english: english, language: languageCode, targetText: current.targetText,
            promptVersion: current.promptVersion, clarifications: clarifications.map(\.text), note: note
        )
        try? await dependencies.translation.flag(report)
        flagged = true
    }

    func save() {
        guard editing == nil, saveState != .saved, canSave else { return }
        saveState = .saving
        dependencies.speech.stop()
        do {
            try dependencies.phrases.insert(makePhrase())
            saveState = .saved
        } catch {
            saveState = .failed("Couldn't save the phrase. Try again.")
        }
    }

    func makePhrase(now: Date = .now) -> Phrase {
        let phrase = Phrase(
            englishText: english,
            targetText: current.targetText,
            pronunciation: current.romanization ?? "",
            literalTranslation: current.literal,
            languageCode: languageCode
        )
        phrase.stableID = UUID()
        phrase.phraseSource = source
        phrase.reading = current.reading
        phrase.gloss = current.gloss
        phrase.alternative = current.alternative
        phrase.usageNote = current.usageNote
        phrase.level = current.level
        phrase.promptVersion = current.promptVersion
        phrase.embedding = dependencies.embeddings.embedding(for: english).map(EmbeddingCoding.encode)
        phrase.clarifications = clarifications
        phrase.characterBreakdown = loadedBreakdowns[current.targetText]
        phrase.createdAt = now
        phrase.updatedAt = now
        phrase.cardState = .new(due: now)
        return phrase
    }
}

extension Error {
    /// A message to show; translation errors have their own.
    var userMessage: String {
        (self as? TranslationError)?.userMessage ?? "Something went wrong. Try again."
    }
}
