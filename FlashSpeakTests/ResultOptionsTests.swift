@testable import FlashSpeak
import Foundation
import Testing

struct PlaybackAlternationTests {
    @Test func tapsStartSlowThenAlternate() {
        var alternation = PlaybackAlternation()
        #expect(alternation.takeTap() == .slow)
        #expect(alternation.takeTap() == .natural)
        #expect(alternation.takeTap() == .slow)
    }

    @Test func resetStartsAgainWithSlow() {
        var alternation = PlaybackAlternation()
        _ = alternation.takeTap()
        alternation.reset()
        #expect(alternation.nextTapSpeed == .slow)
    }
}

@MainActor
struct ResultOptionsTests {
    let dependencies = AppDependencies.test()

    /// Has two options in the fake client, in each language.
    private func result(_ english: String = "Can you say that one more time, slowly?", in language: String = "zh-CN") async throws -> ResultModel {
        dependencies.settings.currentLanguageCode = language
        let model = NewPhraseModel(dependencies: dependencies)
        await model.translate(english, source: .typed)
        return try #require(model.result)
    }

    private var speech: FakeSpeechSynthesizer {
        dependencies.speech as! FakeSpeechSynthesizer
    }

    private func settle() async {
        for _ in 0 ..< 5 {
            await Task.yield()
        }
    }

    @Test func autoPlayIsNaturalAndTapsAlternateStartingSlow() async throws {
        let result = try await result()
        result.playIfAutoPlay()
        await settle()
        result.play()
        await settle()
        result.play()
        await settle()
        #expect(speech.spoken.map(\.speed) == [.natural, .slow, .natural])
    }

    @Test func pickingAnOptionSavesThatOneAndRestartsTheCycle() async throws {
        let result = try await result()
        #expect(result.options.count == 2)
        result.play()
        await settle()

        result.select(option: 1)
        await settle()
        #expect(result.current == result.options[1])
        result.play()
        await settle()
        #expect(speech.spoken.map(\.speed) == [.slow, .natural, .slow], "auto-play on pick, then the cycle from Slow")

        result.save()
        let saved = try #require(try dependencies.phrases.phrases(in: "zh-CN", section: .all, sort: .newest).first)
        #expect(saved.targetText == result.options[1].targetText)
    }

    @Test func previousRestoresTheWholeOptionSet() async throws {
        let result = try await result()
        let options = result.options
        result.select(option: 1)

        await result.retry()
        #expect(result.canGoBack)
        result.backToPreviousVersion()

        #expect(result.options == options)
        #expect(result.selectedOption == 1)
    }

    @Test func aClarificationCandidateReplacesTheOptions() async throws {
        let result = try await result()
        let candidate = result.options[1]
        result.apply(candidate, clarification: "more relaxed")
        #expect(result.options == [candidate])
    }

    @Test func breakdownIsSavedWithThePhrase() async throws {
        let result = try await result("Could I get the check, please?", in: "ja")
        #expect(result.breakdown.isAvailable)
        await result.breakdown.load()
        #expect(result.breakdown.entries?.map(\.character) == ["会", "計", "願"])

        result.save()
        let saved = try #require(try dependencies.phrases.phrases(in: "ja", section: .all, sort: .newest).first)
        #expect(saved.characterBreakdown?.map(\.character) == ["会", "計", "願"])
    }

    @Test func breakdownIsKeptPerOption() async throws {
        let result = try await result("Could I get the check, please?", in: "ja")
        await result.breakdown.load()
        result.select(option: 1)
        #expect(result.breakdown.entries == nil, "the other option has its own breakdown")
        result.select(option: 0)
        #expect(result.breakdown.entries != nil, "switching back doesn't fetch again")
    }

    @Test func noBreakdownForKoreanOrIndonesian() async throws {
        #expect(try await result("An iced Americano, please", in: "ko").breakdown.isAvailable == false)
        #expect(try await result("I'm already on my way.", in: "id").breakdown.isAvailable == false)
        #expect(CharacterBreakdown.isAvailable(for: "ありがとう", languageCode: "ja") == false, "kana only")
    }

    @Test func editingASavedPhraseKeepsItsBreakdownUntilTheTextChanges() async throws {
        let first = try await result("Could I get the check, please?", in: "ja")
        await first.breakdown.load()
        first.save()
        let phrase = try #require(try dependencies.phrases.phrases(in: "ja", section: .all, sort: .newest).first)

        let editing = ResultModel(editing: phrase, dependencies: dependencies)
        #expect(editing.breakdown.entries != nil, "loaded from the phrase, no fetch")

        editing.apply(first.options[1], clarification: "izakaya")
        #expect(phrase.targetText == first.options[1].targetText)
        #expect(phrase.characterBreakdown == nil)
    }
}
