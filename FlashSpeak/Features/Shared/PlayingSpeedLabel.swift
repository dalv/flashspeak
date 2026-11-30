import SwiftUI

/// Next to the play button while it plays: "Slow" or "Natural", since taps
/// alternate between the two.
struct PlayingSpeedLabel: View {
    let speed: PlaybackSpeed?

    var body: some View {
        if let speed {
            Text(speed.title)
                .appTextStyle(.captionEmphasized)
                .foregroundStyle(DS.Color.inkSecondary)
                .transition(.opacity)
                .accessibilityLabel("Playing \(speed.title.lowercased())")
        }
    }
}

#Preview(traits: .modifier(DesignSystemPreview())) {
    VStack(spacing: DS.Spacing.l) {
        ForEach(Array(SampleContent.languages.enumerated()), id: \.offset) { index, language in
            PhraseCard(language.phrases[0], isPlaying: true, onPlay: {}, controls: {
                PlayingSpeedLabel(speed: index.isMultiple(of: 2) ? .slow : .natural)
            })
            .languageTheme(language.theme)
        }
    }
    .padding(DS.Spacing.screenPadding)
    .background(DS.Color.ground)
}
