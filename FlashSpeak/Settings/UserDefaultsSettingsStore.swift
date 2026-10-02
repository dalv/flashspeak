import Foundation
import Observation

/// `SettingsStore` on `UserDefaults`. Reuses the 1.x keys where they exist
/// (`currentLanguageCode`, `autoPlayAudio`, `formality`) so choices carry
/// over. Previews and tests pass their own `UserDefaults` suite.
@MainActor
@Observable
final class UserDefaultsSettingsStore: SettingsStore {
    @ObservationIgnored private let defaults: UserDefaults

    var currentLanguageCode: String {
        didSet { defaults.set(currentLanguageCode, forKey: Keys.currentLanguage) }
    }

    var autoPlay: Bool {
        didSet { defaults.set(autoPlay, forKey: Keys.autoPlay) }
    }

    var defaultSpeed: PlaybackSpeed {
        didSet { defaults.set(defaultSpeed.rawValue, forKey: Keys.defaultSpeed) }
    }

    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.onboarding) }
    }

    var reverseFlashcards: Bool {
        didSet { defaults.set(reverseFlashcards, forKey: Keys.reverseFlashcards) }
    }

    var thinkingGap: Int {
        didSet { defaults.set(thinkingGap, forKey: Keys.thinkingGap) }
    }

    var recallSpeed: PlaybackSpeed {
        didSet { defaults.set(recallSpeed.rawValue, forKey: Keys.recallSpeed) }
    }

    var translationPlays: Int {
        didSet { defaults.set(translationPlays, forKey: Keys.translationPlays) }
    }

    var pauseAfterTranslation: Int {
        didSet { defaults.set(pauseAfterTranslation, forKey: Keys.pauseAfterTranslation) }
    }

    var recallSessionLength: RecallSessionLength {
        didSet { defaults.set(recallSessionLength.rawValue, forKey: Keys.recallLength) }
    }

    var reminderEnabled: Bool {
        didSet { defaults.set(reminderEnabled, forKey: Keys.reminderEnabled) }
    }

    var reminderTime: ReminderTime {
        didSet {
            if let data = try? JSONEncoder().encode(reminderTime) {
                defaults.set(data, forKey: Keys.reminderTime)
            }
        }
    }

    private var perLanguage: [String: LanguageSettings] {
        didSet {
            if let data = try? JSONEncoder().encode(perLanguage) {
                defaults.set(data, forKey: Keys.perLanguage)
            }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedLanguage = defaults.string(forKey: Keys.currentLanguage) ?? ""
        currentLanguageCode = Language.supportedCodes.contains(storedLanguage)
            ? storedLanguage
            : Language.supportedCodes[0]
        autoPlay = defaults.object(forKey: Keys.autoPlay) as? Bool ?? true
        defaultSpeed = defaults.string(forKey: Keys.defaultSpeed).flatMap(PlaybackSpeed.init(rawValue:)) ?? .natural
        hasCompletedOnboarding = defaults.bool(forKey: Keys.onboarding)
        reverseFlashcards = defaults.bool(forKey: Keys.reverseFlashcards)
        thinkingGap = Self.stored(Keys.thinkingGap, in: Self.thinkingGapRange, default: 5, defaults)
        recallSpeed = defaults.string(forKey: Keys.recallSpeed).flatMap(PlaybackSpeed.init(rawValue:)) ?? .slow
        translationPlays = Self.stored(Keys.translationPlays, in: Self.translationPlaysRange, default: 2, defaults)
        pauseAfterTranslation = Self.stored(
            Keys.pauseAfterTranslation, in: Self.pauseAfterTranslationRange, default: 2, defaults
        )
        recallSessionLength = defaults.string(forKey: Keys.recallLength).flatMap(RecallSessionLength.init(rawValue:)) ?? .twenty
        reminderEnabled = defaults.bool(forKey: Keys.reminderEnabled)
        reminderTime = defaults.data(forKey: Keys.reminderTime)
            .flatMap { try? JSONDecoder().decode(ReminderTime.self, from: $0) } ?? .default
        perLanguage = defaults.data(forKey: Keys.perLanguage)
            .flatMap { try? JSONDecoder().decode([String: LanguageSettings].self, from: $0) } ?? [:]
    }

    func settings(for languageCode: String) -> LanguageSettings {
        if let stored = perLanguage[languageCode] {
            return stored
        }
        // 1.x had one global formality; "formal" becomes polite.
        var settings = LanguageSettings()
        if defaults.string(forKey: Keys.legacyFormality) == "formal" {
            settings.register = .polite
        }
        return settings
    }

    func update(_ settings: LanguageSettings, for languageCode: String) {
        perLanguage[languageCode] = settings
    }

    /// Audio recall timing offered in Settings: seconds, and times played.
    static let thinkingGapRange = 1 ... 15
    static let translationPlaysRange = 1 ... 5
    static let pauseAfterTranslationRange = 1 ... 10

    /// A stored number, or the default when it's missing or out of range.
    private static func stored(_ key: String, in range: ClosedRange<Int>, default value: Int, _ defaults: UserDefaults) -> Int {
        guard defaults.object(forKey: key) != nil else { return value }
        let stored = defaults.integer(forKey: key)
        return range.contains(stored) ? stored : value
    }

    private enum Keys {
        static let currentLanguage = "currentLanguageCode"
        static let autoPlay = "autoPlayAudio"
        static let legacyFormality = "formality"
        static let defaultSpeed = "settings.defaultSpeed"
        static let perLanguage = "settings.perLanguage"
        static let onboarding = "settings.onboardingCompleted"
        static let reverseFlashcards = "settings.reverseFlashcards"
        static let thinkingGap = "settings.thinkingGap"
        static let recallSpeed = "settings.recallSpeed"
        static let translationPlays = "settings.translationPlays"
        static let pauseAfterTranslation = "settings.pauseAfterTranslation"
        static let recallLength = "settings.recallSessionLength"
        static let reminderEnabled = "settings.reminderEnabled"
        static let reminderTime = "settings.reminderTime"
    }
}
