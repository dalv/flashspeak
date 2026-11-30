import assert from "node:assert/strict";
import { test } from "node:test";
import { BadRequest, breakdown, clarify, hanCharacters, suggest, translate } from "../src/v2/handlers.js";
import { UpstreamError } from "../src/anthropic.js";
import { LANGUAGES } from "../src/languages.js";

const zhResult = {
  targetText: " 多少钱？ ",
  romanization: "Duōshao qián?",
  reading: "ignored",
  gloss: [{ target: "多少", romanization: "duōshao", english: "how much" }],
  literal: "how much money?",
  alternative: "",
  usageNote: null,
  level: 9,
};

test("translate rejects unsupported languages and empty text", async () => {
  await assert.rejects(translate({ english: "hi", language: "es" }, async () => ({})), BadRequest);
  await assert.rejects(translate({ english: "  ", language: "ja" }, async () => ({})), BadRequest);
});

test("translate normalizes the model result", async () => {
  let seen;
  const result = await translate({ english: "How much?", language: "zh-CN", register: "bogus" }, async (o) => {
    seen = o;
    return { options: [zhResult] };
  });
  const [option] = result.options;
  assert.equal(option.targetText, "多少钱？");
  assert.equal(option.reading, null, "Mandarin has no kana reading");
  assert.equal(option.alternative, null, "no alternative line in v2");
  assert.equal(option.level, 6, "level is clamped to 1–6");
  assert.equal(option.promptVersion, "2026-12.1");
  assert.match(seen.system, /Everyday spoken Mainland Mandarin/, "unknown register falls back to casual");
  assert.equal(seen.user, "English: How much?");
});

test("Indonesian never gets romanization", async () => {
  const result = await translate({ english: "How much?", language: "id" }, async () => ({
    options: [{ ...zhResult, targetText: "Berapa?" }],
  }));
  assert.equal(result.options[0].romanization, null);
  assert.equal(result.options[0].gloss[0].romanization, null);
});

test("clarify sends history and keeps at most three candidates", async () => {
  let seen;
  const result = await clarify(
    {
      english: "Let's take a taxi",
      language: "zh-CN",
      currentTargetText: "我们坐出租车吧",
      history: [{ clarification: "shorter", targetText: "坐车吧" }],
      clarification: "it was something like dai cha",
    },
    async (o) => {
      seen = o;
      return { explanation: "You may mean 打车.", keepsCurrent: false, candidates: [zhResult, zhResult, zhResult, zhResult] };
    },
  );
  assert.equal(result.candidates.length, 3);
  assert.equal(result.keepsCurrent, false);
  assert.match(seen.user, /Earlier clarification: shorter/);
  assert.match(seen.user, /Clarification: it was something like dai cha/);
  assert.match(seen.system, /rough phonetic spelling/);
});

test("clarify with no usable candidates keeps the current translation", async () => {
  const result = await clarify(
    { english: "Hi", language: "ko", currentTargetText: "안녕하세요", clarification: "is this right?" },
    async () => ({ explanation: "That's already right.", keepsCurrent: false, candidates: [] }),
  );
  assert.equal(result.keepsCurrent, true);
});

test("suggest clamps count and passes existing phrases", async () => {
  let seen;
  const result = await suggest(
    { language: "ja", category: "At a café", level: 2, existing: ["Coffee, please"], count: 2 },
    async (o) => {
      seen = o;
      return { phrases: [1, 2, 3].map((i) => ({ english: `Phrase ${i}`, ...zhResult })) };
    },
  );
  assert.equal(result.phrases.length, 2);
  assert.equal(result.phrases[0].translation.reading, "ignored", "Japanese keeps its reading");
  assert.match(seen.user, /- Coffee, please/);
});

test("the Worker's languages match the app's supported codes", () => {
  assert.deepEqual(Object.keys(LANGUAGES).sort(), ["id", "ja", "ko", "zh-CN"]);
});

test("translate keeps at most three distinct, non-empty options", async () => {
  const option = (targetText) => ({ ...zhResult, targetText });
  const result = await translate({ english: "If you", language: "zh-CN" }, async () => ({
    options: [option("如果你"), option(" "), option("如果你"), option("要是你"), option("假如你"), option("倘若你")],
  }));
  assert.deepEqual(result.options.map((o) => o.targetText), ["如果你", "要是你", "假如你"]);
});

test("translate with no usable option is an upstream error", async () => {
  await assert.rejects(
    translate({ english: "Hi", language: "ko" }, async () => ({ options: [{ ...zhResult, targetText: "" }] })),
    UpstreamError,
  );
});

test("hanCharacters keeps unique Han characters in order", () => {
  assert.deepEqual(hanCharacters("如果你，如果他？"), ["如", "果", "你", "他"]);
  assert.deepEqual(hanCharacters("お会計お願いします。時々"), ["会", "計", "願", "時"], "kana and 々 are skipped");
  assert.deepEqual(hanCharacters("Berapa?"), []);
});

test("breakdown is only for Mandarin and Japanese", async () => {
  await assert.rejects(breakdown({ text: "안녕하세요", language: "ko" }, async () => ({})), BadRequest);
  await assert.rejects(breakdown({ text: "halo", language: "id" }, async () => ({})), BadRequest);
});

test("breakdown asks about the Han characters and drops unknown ones", async () => {
  let seen;
  const result = await breakdown({ text: "如果你", language: "zh-CN" }, async (o) => {
    seen = o;
    return {
      characters: [
        { character: "如", romanization: "rú", meaning: "as, as if", mnemonic: "A wife 女 following her husband's words 口",
          components: [{ component: "女", romanization: "nǚ", meaning: "woman" }, { component: " ", romanization: "", meaning: "" }] },
        { character: "X", romanization: "", meaning: "", components: [], mnemonic: "" },
      ],
    };
  });
  assert.equal(seen.user, "Phrase: 如果你\nCharacters: 如 果 你");
  assert.match(seen.system, /Pinyin/);
  assert.equal(result.characters.length, 1);
  assert.equal(result.characters[0].components.length, 1, "empty components are dropped");
});

test("breakdown of a phrase with no characters skips the model", async () => {
  const result = await breakdown({ text: "ありがとう", language: "ja" }, async () => {
    throw new Error("should not be called");
  });
  assert.deepEqual(result.characters, []);
});
