import SwiftUI

/// "Character breakdown": each hanzi or kanji with its reading, meaning,
/// the components it's built from, and a memory hint. Collapsed until
/// opened; the first open fetches it. Mandarin and Japanese only.
struct CharacterBreakdownSection: View {
    let model: CharacterBreakdownModel
    let onPlayCharacter: (String) -> Void

    @State private var isExpanded: Bool
    @Environment(\.languageTheme) private var theme

    init(model: CharacterBreakdownModel, isExpanded: Bool = false, onPlayCharacter: @escaping (String) -> Void) {
        self.model = model
        self.onPlayCharacter = onPlayCharacter
        _isExpanded = State(initialValue: isExpanded)
    }

    var body: some View {
        if model.isAvailable {
            DisclosureGroup(isExpanded: $isExpanded) {
                content
                    .padding(.top, DS.Spacing.s)
            } label: {
                Text("Character breakdown")
                    .appTextStyle(.subheadlineEmphasized)
                    .foregroundStyle(DS.Color.ink)
            }
            .tint(theme.accentText)
            .task(id: LoadKey(isExpanded: isExpanded, model: ObjectIdentifier(model))) {
                if isExpanded {
                    await model.load()
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            HStack(spacing: DS.Spacing.xs) {
                ProgressView()
                Text("Breaking down the characters…")
                    .appTextStyle(.secondary)
                    .foregroundStyle(DS.Color.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case let .failed(message):
            VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                Text(message)
                    .appTextStyle(.secondary)
                    .foregroundStyle(DS.Color.inkSecondary)
                Button("Try again") {
                    Task { await model.load() }
                }
                .buttonStyle(.inline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case let .loaded(entries):
            VStack(spacing: DS.Spacing.s) {
                ForEach(entries, id: \.character) { entry in
                    CharacterEntryCard(entry: entry, onPlay: { onPlayCharacter(entry.character) })
                }
            }
        }
    }

    private struct LoadKey: Hashable {
        let isExpanded: Bool
        let model: ObjectIdentifier
    }
}

/// One character: 如 rú as, as if / 女 nǚ woman + 口 kǒu mouth / hint.
private struct CharacterEntryCard: View {
    let entry: CharacterEntry
    let onPlay: () -> Void

    @Environment(\.languageTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.s) {
            Button(action: onPlay) {
                HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.s) {
                    Text(entry.character)
                        .nativeTextStyle(.hero, script: theme.script)
                        .foregroundStyle(DS.Color.ink)
                    Text(entry.romanization)
                        .appTextStyle(.romanization)
                        .foregroundStyle(theme.accentText)
                    Text(entry.meaning)
                        .appTextStyle(.body)
                        .foregroundStyle(DS.Color.inkSecondary)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Plays this character")

            if !entry.components.isEmpty {
                FlowLayout(spacing: DS.Spacing.xs) {
                    ForEach(Array(entry.components.enumerated()), id: \.offset) { index, part in
                        HStack(alignment: .firstTextBaseline, spacing: DS.Spacing.xxs) {
                            if index > 0 {
                                Text("+")
                                    .appTextStyle(.callout)
                                    .foregroundStyle(DS.Color.inkSecondary)
                                    .padding(.trailing, DS.Spacing.xxs)
                                    .accessibilityHidden(true)
                            }
                            Text(part.component)
                                .nativeTextStyle(.tile, script: theme.script)
                                .foregroundStyle(DS.Color.ink)
                            Text(part.romanization)
                                .appTextStyle(.callout)
                                .foregroundStyle(theme.accentText)
                            Text(part.meaning)
                                .appTextStyle(.callout)
                                .foregroundStyle(DS.Color.ink)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }

            if !entry.mnemonic.isEmpty {
                Text(entry.mnemonic)
                    .appTextStyle(.secondary)
                    .italic()
                    .foregroundStyle(DS.Color.inkSecondary)
                    .typesettingLanguage(theme.script.language)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.Spacing.m)
        .background(DS.Color.surfaceSunken, in: .rect(cornerRadius: DS.Radius.small, style: .continuous))
    }
}

#Preview(traits: .modifier(DesignSystemPreview())) {
    let samples: [(String, String, String)] = [
        ("zh-CN", "如果你", "Mandarin"),
        ("id", "Aku udah di jalan.", "Indonesian: no section"),
        ("ko", "아이스 아메리카노 주세요", "Korean: no section"),
        ("ja", "お会計お願いします", "Japanese"),
    ]
    ScrollView {
        VStack(alignment: .leading, spacing: DS.Spacing.l) {
            ForEach(samples, id: \.0) { code, text, title in
                VStack(alignment: .leading, spacing: DS.Spacing.xs) {
                    Text(title)
                        .appTextStyle(.sectionLabel)
                        .foregroundStyle(DS.Color.inkSecondary)
                    CharacterBreakdownSection(
                        model: CharacterBreakdownModel(text: text, languageCode: code, saved: nil, client: FakeTranslationClient()),
                        isExpanded: true,
                        onPlayCharacter: { _ in }
                    )
                }
                .padding(DS.Spacing.cardPadding)
                .background(DS.Color.surface, in: .rect(cornerRadius: DS.Radius.card))
                .languageTheme(LanguageTheme.forCode(code) ?? .mandarin)
            }
        }
        .padding(DS.Spacing.screenPadding)
    }
    .background(DS.Color.ground)
}
