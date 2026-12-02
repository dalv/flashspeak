# 0024. Translation options to pick from, and Play alternates Slow and Natural

- Status: Accepted
- Date: 2026-11-30

## Context

The result card offered three playback speeds (Natural, Slow, Word by word) as a segmented control, and showed a second common phrasing only as an "Also:" line that couldn't be chosen or saved.

## Decision

**Playback.** The speed control and the "Word by word" button are removed from the result card, the full card in Manage cards and the flashcard back. Auto-play (after translating, picking an option, or flipping a flashcard) plays at Natural. Taps on Play alternate Slow, Natural, Slow…, starting again from Slow whenever the shown translation or card changes. A small "Slow" / "Natural" label shows next to the button while it plays. Tapping a word or a character still plays it slowly.

**Options.** `/v2/translate` (prompt version 2026-12.1) returns 1 to 3 equally natural options, most common first, instead of one translation plus `alternative`. The prompt asks for more than one only when natives genuinely use the phrasings about equally, with no near-duplicates. With two or more, the result screen lists them above the card; picking one fills the card, auto-plays it, and is what gets saved. "Retry" replaces the set; "Previous" restores the whole set and the pick; a clarification candidate replaces the set with itself. Only the picked option is saved. Clarify and suggest are unchanged.

## Consequences

- `Phrase.alternative` stays in the schema (CloudKit is additive only) and older phrases still show their "Also:" line; new phrases leave it empty.
- The default playback speed setting no longer affects the result card or flashcard back (it still applies to the listening-first flashcard front).
- `PlaybackSpeed.wordByWord` and its synthesizer support remain, unused by these screens.
- The app needs the new Worker (deployed 2026-12-02). Overhaul builds made before this change can no longer translate.

Source: Vlad's review of the result screen, 2026-11-30.
