import SwiftUI

/// The back of a flashcard: the translation with audio (taps alternate
/// Slow and Natural), the tappable gloss and the character breakdown.
struct FlashcardBack: View {
    let content: PhraseContent
    let gloss: [GlossPair]
    let usageNote: String?
    let isPlaying: Bool
    var playingSpeed: PlaybackSpeed?
    let highlightedWord: Int?
    var breakdown: CharacterBreakdownModel?
    let onPlay: () -> Void
    let onWord: (Int) -> Void
    var onCharacter: (String) -> Void = { _ in }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.Spacing.m) {
                PhraseCard(
                    content,
                    showsEnglish: true,
                    alignment: .center,
                    isPlaying: isPlaying,
                    onPlay: onPlay,
                    controls: {
                        PlayingSpeedLabel(speed: playingSpeed)
                    }
                )
                .shadow(.card)

                if !gloss.isEmpty {
                    ResultWordGrid(gloss: gloss, highlighted: highlightedWord, onTap: onWord)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let usageNote, !usageNote.isEmpty {
                    Text(usageNote)
                        .appTextStyle(.secondary)
                        .foregroundStyle(DS.Color.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let breakdown {
                    CharacterBreakdownSection(model: breakdown, onPlayCharacter: onCharacter)
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

#Preview(traits: .modifier(DesignSystemPreview())) {
    TabView {
        ForEach(SampleContent.languages) { language in
            let code = language.theme.id
            FlashcardBack(
                content: language.phrases[1],
                gloss: [],
                usageNote: "Natural with friends and staff.",
                isPlaying: true,
                playingSpeed: .slow,
                highlightedWord: nil,
                breakdown: CharacterBreakdownModel(
                    text: language.phrases[1].native, languageCode: code, saved: nil, client: FakeTranslationClient()
                ),
                onPlay: {},
                onWord: { _ in }
            )
            .languageTheme(language.theme)
            .padding(DS.Spacing.screenPadding)
        }
    }
    .tabViewStyle(.page)
    .background(DS.Color.ground)
}
