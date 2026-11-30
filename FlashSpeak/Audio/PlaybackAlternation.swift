/// Which speed a tap on Play uses: Slow first, then Natural, Slow, and so on.
/// Auto-play is always Natural and doesn't move the cycle.
struct PlaybackAlternation: Sendable {
    private(set) var nextTapSpeed: PlaybackSpeed = .slow

    mutating func takeTap() -> PlaybackSpeed {
        let speed = nextTapSpeed
        nextTapSpeed = speed == .slow ? .natural : .slow
        return speed
    }

    /// For a new phrase or a different translation.
    mutating func reset() {
        nextTapSpeed = .slow
    }
}
