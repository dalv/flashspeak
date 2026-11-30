import SwiftUI

/// Equally natural translations above the result card: listen to each and
/// pick one. The picked one fills the card and is what gets saved.
struct ResultOptionsPicker: View {
    let options: [PhraseContent]
    let selected: Int
    let onSelect: (Int) -> Void
    let onPlay: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.xs) {
            Text("\(options.count) ways to say it")
                .appTextStyle(.sectionLabel)
                .foregroundStyle(DS.Color.inkSecondary)
            ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                ResultOptionRow(
                    number: index + 1,
                    option: option,
                    isSelected: index == selected,
                    onSelect: { onSelect(index) },
                    onPlay: { onPlay(index) }
                )
            }
        }
    }
}

private struct ResultOptionRow: View {
    let number: Int
    let option: PhraseContent
    let isSelected: Bool
    let onSelect: () -> Void
    let onPlay: () -> Void

    @Environment(\.languageTheme) private var theme

    var body: some View {
        HStack(spacing: DS.Spacing.s) {
            Button(action: onSelect) {
                HStack(spacing: DS.Spacing.s) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? theme.accent : DS.Color.controlBorderStrong)
                        .appTextStyle(.title)
                        .contentTransition(.symbolEffect(.replace))
                    VStack(alignment: .leading, spacing: DS.Spacing.xxs / 2) {
                        Text("Option \(number)")
                            .appTextStyle(.captionEmphasized)
                            .foregroundStyle(DS.Color.inkSecondary)
                        Text(option.native)
                            .nativeTextStyle(.row, script: theme.script)
                            .foregroundStyle(DS.Color.ink)
                        if let romanization = option.romanization {
                            Text(romanization)
                                .appTextStyle(.secondary)
                                .foregroundStyle(DS.Color.inkSecondary)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityHint("Uses this translation")

            PlayButton(size: .compact, action: onPlay)
                .accessibilityLabel("Play option \(number)")
        }
        .padding(.vertical, DS.Spacing.rowPaddingVertical)
        .padding(.horizontal, DS.Spacing.rowPaddingHorizontal)
        .background(
            isSelected ? theme.accentTint : DS.Color.surface,
            in: .rect(cornerRadius: DS.Radius.list, style: .continuous)
        )
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: DS.Radius.list, style: .continuous)
                    .strokeBorder(theme.accent, lineWidth: DS.Size.selectedBorderWidth)
            }
        }
    }
}

#Preview(traits: .modifier(DesignSystemPreview())) {
    @Previewable @State var selected = 0

    ScrollView {
        VStack(spacing: DS.Spacing.xl) {
            ForEach(SampleContent.languages) { language in
                ResultOptionsPicker(
                    options: Array(language.phrases.prefix(2)),
                    selected: selected,
                    onSelect: { selected = $0 },
                    onPlay: { _ in }
                )
                .languageTheme(language.theme)
            }
        }
        .padding(DS.Spacing.screenPadding)
    }
    .background(DS.Color.ground)
}
