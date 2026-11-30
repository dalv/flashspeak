// Prompt version 2: translate returns 1–3 equally natural options instead of
// one translation plus an "alternative" line; adds the character breakdown.
// Clarify and suggest are unchanged from v1.

import * as v1 from "./v1.js";

export const VERSION = "2026-12.1";

export const CLARIFY_SCHEMA = v1.CLARIFY_SCHEMA;
export const SUGGEST_SCHEMA = v1.SUGGEST_SCHEMA;
export const clarifySystem = v1.clarifySystem;
export const clarifyUser = v1.clarifyUser;
export const suggestSystem = v1.suggestSystem;
export const suggestUser = v1.suggestUser;
export const translateUser = v1.translateUser;

const nullableString = { anyOf: [{ type: "string" }, { type: "null" }] };

const optionProperties = {
  targetText: { type: "string", description: "The translation in native script." },
  romanization: nullableString,
  reading: nullableString,
  gloss: {
    type: "array",
    items: {
      type: "object",
      additionalProperties: false,
      required: ["target", "romanization", "english"],
      properties: {
        target: { type: "string" },
        romanization: nullableString,
        english: { type: "string" },
      },
    },
  },
  literal: { type: "string" },
  usageNote: nullableString,
  level: { type: "integer", enum: [1, 2, 3, 4, 5, 6] },
};

export const MAX_OPTIONS = 3;

export const TRANSLATE_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["options"],
  properties: {
    options: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: Object.keys(optionProperties),
        properties: optionProperties,
      },
    },
  },
};

function optionRules(lang) {
  return `For each option, fill every field:
- targetText: the phrase in ${lang.script}, with natural punctuation.
- romanization: ${lang.romanization ? lang.romanization : "null (this language uses Latin script)"}.
- reading: ${lang.reading ? lang.reading : "null"}.
- gloss: the targetText split into words or short chunks, in order, each with its ${lang.romanization ? "romanization" : "romanization set to null"} and a short English meaning. Particles get a bracketed role, e.g. "(question)". Joining all "target" values must reproduce targetText without punctuation.
- literal: a word-for-word English rendering that shows the structure.
- usageNote: one short sentence only when it matters (who you'd say it to, a nuance, how it differs from the other options), else null.
- level: the phrase's difficulty on the internal 1–6 scale, mapped from ${lang.levelScale} (1 is the easiest level of that scale).`;
}

export function translateSystem(lang, register) {
  return `You translate English phrases into ${lang.name} for an English-speaking adult who wants to talk with locals.

Translate the way a friendly native speaker would actually say it out loud in that situation, not a textbook or a literal rendering. Keep the meaning and intent; adapt idioms to what a native would naturally say.

Register: ${lang.registers[register] ?? lang.registers.casual}

If the English is a fragment ("one more time", "turn left"), translate it as the natural fragment. If it is ambiguous, pick the most likely everyday meaning.

Return 1 to ${MAX_OPTIONS} options. Most phrases have one clearly best way to say them: return just that one. Return more only when native speakers genuinely use different phrasings about equally often in this situation and register (for example 如果 and 要是 for "if"); each must be one the learner could use with confidence. Put the most common first. Never pad with near-identical variants (a different particle or punctuation only), and never include a more formal or slangy version that doesn't fit the register.

${optionRules(lang)}`;
}

export const BREAKDOWN_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["characters"],
  properties: {
    characters: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["character", "romanization", "meaning", "components", "mnemonic"],
        properties: {
          character: { type: "string" },
          romanization: { type: "string" },
          meaning: { type: "string" },
          components: {
            type: "array",
            items: {
              type: "object",
              additionalProperties: false,
              required: ["component", "romanization", "meaning"],
              properties: {
                component: { type: "string" },
                romanization: { type: "string" },
                meaning: { type: "string" },
              },
            },
          },
          mnemonic: { type: "string" },
        },
      },
    },
  },
};

export function breakdownSystem(lang) {
  const reading =
    lang.reading
      ? "romanization: the character's reading as used in this phrase, in modified Hepburn romaji (lowercase, macrons for long vowels)."
      : "romanization: the character's Hanyu Pinyin with tone mark, as pronounced in this phrase.";
  return `You explain the building blocks of ${lang.name} characters to an English-speaking learner, so each character is easier to remember.

You get a phrase and a list of characters from it. Return one entry per listed character, in the same order.

For each character:
- character: the character itself, exactly as listed.
- ${reading}
- meaning: its core meaning in a few English words (e.g. "as, as if"), not the meaning of the whole phrase.
- components: its 2 or 3 main visual components, left to right or top to bottom, using the standard forms and their usual radical variants (亻 for 人, 氵 for 水). Each with its romanization (the same romanization system as above; for a component with no reading of its own, the reading of the character it comes from) and a short English meaning ("person", "water", "mouth / opening"). Use the traditional semantic and phonetic components where they are visible. If the character is itself a basic radical with no meaningful parts (人, 口, 木), return an empty list.
- mnemonic: one short sentence linking the components to the meaning, mentioning each component character, e.g. "Fruit 田 growing on a tree 木". When a component only gives the sound, say so ("马 gives the sound mǎ"). Prefer the traditional explanation when it is memorable; otherwise a simple, vivid image. Never invent false etymology presented as fact.`;
}

export function breakdownUser(text, characters) {
  return `Phrase: ${text}\nCharacters: ${characters.join(" ")}`;
}
