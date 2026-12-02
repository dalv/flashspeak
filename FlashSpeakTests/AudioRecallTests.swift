@testable import FlashSpeak
import Foundation
import SwiftData
import Testing

@MainActor
struct AudioRecallTests {
    let dependencies = AppDependencies.test()
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @discardableResult
    private func add(
        _ english: String,
        phase: CardState.Phase = .new,
        due: TimeInterval = 86400,
        created: TimeInterval = -30 * 86400,
        hidden: Bool = false
    ) throws -> Phrase {
        let phrase = Phrase(englishText: english, targetText: "[\(english)]", languageCode: "zh-CN")
        phrase.fsrsState = phase.rawValue
        phrase.nextReviewAt = now.addingTimeInterval(due)
        phrase.createdAt = now.addingTimeInterval(created)
        phrase.hiddenFromReview = hidden
        try dependencies.phrases.insert(phrase)
        return phrase
    }

    private var speech: FakeSpeechSynthesizer {
        dependencies.speech as! FakeSpeechSynthesizer
    }

    private var controls: FakeRecallSystemControls {
        dependencies.recallControls as! FakeRecallSystemControls
    }

    /// Lets the session's task run until `condition` holds.
    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0 ..< 1000 where !condition() {
            await Task.yield()
        }
    }

    private func session(sleep: @escaping RecallSession.Sleep = { _ in }) -> RecallSession {
        dependencies.settings.currentLanguageCode = "zh-CN"
        let model = AudioRecallModel(dependencies: dependencies)
        model.refresh()
        model.start(sleep: sleep)
        return model.session!
    }

    // MARK: Queue

    @Test func queueIsShuffledAndSkipsHiddenAndExcluded() throws {
        let older = try add("older")
        let newest = try add("newest", created: -60)
        let due = try add("due", phase: .review, due: -60)
        let hidden = try add("hidden", phase: .review, due: -9000, hidden: true)
        let excluded = try add("excluded")
        excluded.excludedFromRecall = true

        let queue = RecallQueue.make(
            from: [older, newest, due, hidden, excluded],
            length: .all,
            shuffle: { $0.reversed() }
        )
        #expect(queue.map(\.englishText) == ["due", "newest", "older"])
    }

    @Test func queueOrderVariesBetweenSessions() throws {
        let phrases = try (0 ..< 20).map { try add("p\($0)") }
        let orders = Set((0 ..< 5).map { _ in RecallQueue.make(from: phrases, length: .all).map(\.englishText) })
        #expect(orders.count > 1)
    }

    @Test func queueRespectsTheSessionLength() throws {
        let phrases = try (0 ..< 25).map { try add("p\($0)") }
        #expect(RecallQueue.make(from: phrases, length: .ten).count == 10)
        #expect(RecallQueue.make(from: phrases, length: .twenty).count == 20)
        #expect(RecallQueue.make(from: phrases, length: .all).count == 25)
    }

    // MARK: Session

    @Test func aSessionPlaysEnglishThenTheAnswerAndNeverSchedules() async throws {
        let first = try add("Turn left")
        try add("No spicy, please")
        let dueBefore = first.nextReviewAt
        dependencies.settings.translationPlays = 1

        let session = session()
        await waitUntil { session.isFinished }

        #expect(session.isFinished)
        #expect(session.practisedCount == 2)
        // Older phrases play in random order; each English is followed by its answer.
        let texts = speech.spoken.map(\.text)
        #expect(texts.count == 4)
        #expect(texts[1] == "[\(texts[0])]")
        #expect(texts[3] == "[\(texts[2])]")
        #expect(speech.spoken.filter { $0.role == .english }.count == 2)
        #expect(speech.spoken.filter { $0.role != .english }.allSatisfy { $0.speed == .slow })
        #expect(first.reviews?.isEmpty ?? true)
        #expect(first.nextReviewAt == dueBefore)
        #expect(controls.isActive == false)
    }

    @Test func theTranslationRepeatsWithTheSetPauses() async throws {
        try add("Turn left")
        dependencies.settings.thinkingGap = 6
        dependencies.settings.translationPlays = 3
        dependencies.settings.pauseAfterTranslation = 4
        var sleeps: [Duration] = []
        let session = session(sleep: { sleeps.append($0) })
        await waitUntil { session.isFinished }

        #expect(speech.spoken.map(\.text) == ["Turn left", "[Turn left]", "[Turn left]", "[Turn left]"])
        // The thinking gap in three dots, then a pause after each of the three plays.
        #expect(sleeps == [.seconds(2), .seconds(2), .seconds(2), .seconds(4), .seconds(4), .seconds(4)])
    }

    @Test func recallTimingSettingsPersistAndStayInRange() {
        let defaults = UserDefaults(suiteName: "recall-timing-\(UUID().uuidString)")!
        let settings = UserDefaultsSettingsStore(defaults: defaults)
        settings.thinkingGap = 12
        settings.translationPlays = 4
        settings.pauseAfterTranslation = 7
        let reloaded = UserDefaultsSettingsStore(defaults: defaults)
        #expect(reloaded.thinkingGap == 12)
        #expect(reloaded.translationPlays == 4)
        #expect(reloaded.pauseAfterTranslation == 7)

        defaults.set(99, forKey: "settings.translationPlays")
        #expect(UserDefaultsSettingsStore(defaults: defaults).translationPlays == 2)
    }

    @Test func pauseStopsAndSkipMovesOn() async throws {
        try add("first")
        try add("second")
        // Sleeps never end on their own, so the session waits in the thinking gap.
        let session = session(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        await waitUntil { session.phase == .thinking(dots: 1) }
        // The queue is shuffled, so either can come first.
        let first = try #require(session.current?.englishText)
        let second = first == "first" ? "second" : "first"

        session.pause()
        #expect(session.isPaused)
        #expect(controls.lastUpdate?.isPlaying == false)

        session.skip()
        #expect(session.current?.englishText == second)
        #expect(session.phase == .english)
        #expect(session.isPaused)
        #expect(session.practisedCount == 0)

        session.skip()
        #expect(session.isFinished)
    }

    @Test func previousGoesBackAndStopsAtTheFirst() async throws {
        try add("first")
        try add("second")
        let session = session(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        let first = session.phrases[0]
        session.skip()
        await waitUntil { session.phase == .thinking(dots: 1) }
        #expect(session.position == 2)

        session.previous()
        #expect(session.current === first)
        await waitUntil { session.phase == .thinking(dots: 1) && speech.spoken.last?.text == first.englishText }
        #expect(speech.spoken.last?.text == first.englishText)

        session.pause()
        session.previous()
        #expect(session.current === first)
        #expect(session.phase == .english)
        #expect(session.isPaused)
    }

    @Test func aPhraseHeardAgainCountsOnce() async throws {
        try add("first")
        try add("second")
        dependencies.settings.translationPlays = 1
        dependencies.settings.pauseAfterTranslation = 9
        let session = session(sleep: { if $0 == .seconds(9) { try await Task.sleep(for: .seconds(3600)) } })
        await waitUntil { session.phase == .hold }
        session.previous()
        await waitUntil { session.phase != .hold }
        await waitUntil { session.phase == .hold }
        #expect(speech.spoken.count == 4)
        #expect(session.practisedCount == 1)
    }

    @Test func tappingTheSpeedSwitchesItAndReplaysTheAnswer() async throws {
        try add("first")
        dependencies.settings.pauseAfterTranslation = 9
        let session = session(sleep: { if $0 == .seconds(9) { try await Task.sleep(for: .seconds(3600)) } })
        // Waiting between the two plays of the answer.
        await waitUntil { speech.spoken.count == 2 }
        #expect(speech.spoken.last?.speed == .slow)

        session.toggleSpeed()
        #expect(session.speed == .natural)
        await waitUntil { speech.spoken.count == 3 }
        #expect(speech.spoken.last?.speed == .natural)
        #expect(speech.spoken.last?.role != .english)

        session.toggleSpeed()
        #expect(session.speed == .slow)
    }

    @Test func interruptionsPauseAndResume() async throws {
        try add("first")
        let session = session(sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        await waitUntil { session.phase == .thinking(dots: 1) }

        controls.send(.interruptionBegan)
        #expect(session.isPaused)
        controls.send(.interruptionEnded(shouldResume: true))
        #expect(!session.isPaused)

        controls.send(.outputDisconnected)
        #expect(session.isPaused)
        // Unplugging headphones doesn't resume on its own.
        controls.send(.interruptionEnded(shouldResume: true))
        #expect(session.isPaused)

        controls.send(.next)
        #expect(session.isFinished)
    }

    @Test func anEmptySectionFinishesAtOnce() {
        let session = session()
        #expect(session.isFinished)
        #expect(session.practisedCount == 0)
    }
}
