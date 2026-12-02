import SwiftUI

/// The running session, on the dark recall ground: header, the current
/// step, progress and the hold/swipe hint. Touch and hold pauses; swipe
/// left skips, swipe right goes back.
struct RecallPlayerView: View {
    let session: RecallSession
    let onClose: () -> Void

    @State private var pausedByHold = false

    var body: some View {
        VStack(spacing: DS.Spacing.l) {
            RecallHeader(speed: session.speed, onSpeed: session.toggleSpeed, onClose: onClose)
            RecallStage(session: session, showsPausedBadge: !pausedByHold)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            RecallProgressFooter(position: session.position, total: session.phrases.count, setCount: session.setCount)
        }
        .padding(.horizontal, DS.Spacing.recallScreenPadding)
        .padding(.bottom, DS.Spacing.m)
        .background(DS.Color.recallGround.ignoresSafeArea())
        .contentShape(.rect)
        .onLongPressGesture(minimumDuration: .infinity, maximumDistance: 24, perform: {}, onPressingChanged: holdChanged)
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded(swipeEnded))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: session.isPaused ? "Resume" : "Pause") { session.togglePause() }
        .accessibilityAction(named: "Skip") { session.skip() }
        .accessibilityAction(named: "Previous") { session.previous() }
        .environment(\.colorScheme, .dark)
    }

    /// Left skips to the next phrase, right goes back to the previous one.
    private func swipeEnded(_ value: DragGesture.Value) {
        guard abs(value.translation.height) < 80 else { return }
        if value.translation.width < -60 {
            session.skip()
        } else if value.translation.width > 60 {
            session.previous()
        }
    }

    private func holdChanged(_ isPressing: Bool) {
        if isPressing, !session.isPaused {
            pausedByHold = true
            session.pause()
        } else if !isPressing, pausedByHold {
            pausedByHold = false
            session.resume()
        }
    }
}
