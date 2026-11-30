import Foundation

/// One character of a Mandarin or Japanese phrase, broken into the parts
/// it's built from, with a memory hint.
struct CharacterEntry: Codable, Hashable, Sendable {
    var character: String
    /// Pinyin, or the romaji reading used in this phrase.
    var romanization: String
    var meaning: String
    /// Empty when the character is a basic radical itself.
    var components: [CharacterComponent]
    var mnemonic: String
}

struct CharacterComponent: Codable, Hashable, Sendable {
    var component: String
    var romanization: String
    var meaning: String
}

enum CharacterBreakdown {
    static let languageCodes: Set<String> = ["zh-CN", "ja"]

    /// Whether a phrase gets the breakdown: Mandarin or Japanese text with
    /// at least one Han character (kanji, hanzi).
    static func isAvailable(for text: String, languageCode: String) -> Bool {
        languageCodes.contains(languageCode) && text.contains(#/\p{Script=Han}/#)
    }
}
