import SwiftUI

/// Auto-play, speeds, audio recall options and the better-voices tip.
struct PlaybackSettingsSection: View {
    @Bindable var model: SettingsModel
    let onShowVoices: () -> Void

    var body: some View {
        Section {
            Toggle(isOn: $model.autoPlay) {
                SettingsRow("Auto-play translations") { EmptyView() }
            }
            Picker(selection: $model.defaultSpeed) {
                ForEach(PlaybackSpeed.allCases, id: \.self) { Text($0.title).tag($0) }
            } label: {
                SettingsRow("Default speed") { EmptyView() }
            }
            Picker(selection: $model.recallSpeed) {
                ForEach(PlaybackSpeed.allCases, id: \.self) { Text($0.title).tag($0) }
            } label: {
                SettingsRow("Audio recall speed") { EmptyView() }
            }
            Stepper(value: $model.thinkingGap, in: UserDefaultsSettingsStore.thinkingGapRange) {
                SettingsRow("Thinking gap", subtitle: "Audio recall, before the translation") {
                    Text("\(model.thinkingGap) s")
                }
            }
            Stepper(value: $model.translationPlays, in: UserDefaultsSettingsStore.translationPlaysRange) {
                SettingsRow("Translation plays", subtitle: "Audio recall") {
                    Text(model.translationPlays == 1 ? "Once" : "\(model.translationPlays) times")
                }
            }
            Stepper(value: $model.pauseAfterTranslation, in: UserDefaultsSettingsStore.pauseAfterTranslationRange) {
                SettingsRow("Pause after translation", subtitle: "Audio recall, after each play") {
                    Text("\(model.pauseAfterTranslation) s")
                }
            }
            if !model.hasBetterVoice {
                Button(action: onShowVoices) {
                    SettingsRow("Better voices", subtitle: "Download a more natural \(model.theme.displayName) voice") {
                        Text("How to download")
                    }
                }
                .buttonStyle(.plain)
            }
        } header: {
            SettingsSectionHeader(title: "Playback")
        }
        .dsListRows()
    }
}
