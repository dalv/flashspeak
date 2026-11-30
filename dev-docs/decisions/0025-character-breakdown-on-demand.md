# 0025. Character breakdown, fetched on demand

- Status: Accepted
- Date: 2026-11-30

## Context

Learners remember hanzi and kanji better when they see what each character is built from, as in Vlad's Anki deck: the character with its reading and meaning, its components (each with reading and meaning, joined by +), and a one-line memory hint.

## Decision

- A collapsed "Character breakdown" section on the result card, the full card in Manage cards and the flashcard back, for **Mandarin and Japanese only**, and only when the text has a Han character. Korean and Indonesian show nothing.
- The content comes from Claude through a new Worker endpoint, `POST /v2/breakdown` `{ text, language }`, **only when the section is first opened**. The Worker sends only the phrase's unique Han characters (up to 30; 々 skipped). It doesn't slow down translation and doesn't count toward the free limit.
- Once loaded it is saved on the phrase (`Phrase.characterBreakdownData`, an additive optional field), so it shows offline afterwards. On the result card it is kept per option and saved with the picked one. It is cleared when the translation changes (another version, a clarification, or editing the text).
- Tapping a character plays it slowly.

## Consequences

- The first open needs a connection; offline it says so and offers Try again.
- Component splits and hints are generated, not taken from a dictionary, so they can be wrong. The prompt asks for traditional semantic and phonetic components and forbids invented etymology presented as fact. A bundled dataset (for example Make Me a Hanzi for components) remains an option if quality is a problem.

Source: Vlad's request, 2026-11-30, with the choices made in that session (on demand, Mandarin and Japanese, also on Manage cards and flashcards).
