import Foundation

/// A `TranslationClient` for Previews and tests: answers from fixed sample
/// data in all four languages, after an optional delay.
struct FakeTranslationClient: TranslationClient {
    var delay: Duration = .zero
    var failure: TranslationError?

    func translate(_ request: TranslationRequest) async throws(TranslationError) -> [TranslationResult] {
        try await wait()
        let list = Self.samples[request.language] ?? Self.samples["zh-CN"]!
        if let match = list.first(where: { $0.english.lowercased() == request.english.lowercased() }) {
            return [match.result] + match.others
        }
        return [Self.sample(for: request.language, index: request.english.count % 4)]
    }

    /// Breaks down the characters it knows; others get no parts.
    func breakdown(_ request: BreakdownRequest) async throws(TranslationError) -> [CharacterEntry] {
        try await wait()
        var seen = Set<String>()
        return request.text.matches(of: #/\p{Script=Han}/#).compactMap { match in
            let character = String(match.output)
            guard seen.insert(character).inserted else { return nil }
            return Self.characters[character]
                ?? CharacterEntry(character: character, romanization: "", meaning: "", components: [], mnemonic: "")
        }
    }

    func clarify(_ request: ClarificationRequest) async throws(TranslationError) -> ClarificationResult {
        try await wait()
        let first = Self.sample(for: request.language, index: 2)
        let second = Self.sample(for: request.language, index: 3)
        return ClarificationResult(
            explanation: "You may be thinking of a shorter, more casual way to say it.",
            keepsCurrent: false,
            candidates: [first, second]
        )
    }

    func suggest(_ request: SuggestionRequest) async throws(TranslationError) -> [SuggestedPhrase] {
        try await wait()
        let samples = Self.samples[request.language] ?? Self.samples["zh-CN"]!
        return samples.prefix(request.count).map { SuggestedPhrase(english: $0.english, translation: $0.result) }
    }

    func flag(_: TranslationFlag) async throws(TranslationError) {
        try await wait()
    }

    private func wait() async throws(TranslationError) {
        if delay > .zero {
            try? await Task.sleep(for: delay)
        }
        if let failure {
            throw failure
        }
    }

    // MARK: - Sample data

    private struct Sample {
        let english: String
        let result: TranslationResult
        var others: [TranslationResult] = []
    }

    private static func sample(for language: String, index: Int) -> TranslationResult {
        let list = samples[language] ?? samples["zh-CN"]!
        return list[index % list.count].result
    }

    private static func result(
        _ target: String, _ romanization: String?, reading: String? = nil,
        gloss: [GlossPair], literal: String, level: Int, note: String? = nil
    ) -> TranslationResult {
        TranslationResult(
            targetText: target, romanization: romanization, reading: reading, gloss: gloss,
            literal: literal, alternative: nil, usageNote: note, level: level, promptVersion: "fake"
        )
    }

    private static let characters: [String: CharacterEntry] = {
        func entry(_ character: String, _ romanization: String, _ meaning: String, _ parts: [(String, String, String)], _ mnemonic: String) -> (String, CharacterEntry) {
            (character, CharacterEntry(
                character: character, romanization: romanization, meaning: meaning,
                components: parts.map { CharacterComponent(component: $0.0, romanization: $0.1, meaning: $0.2) },
                mnemonic: mnemonic
            ))
        }
        return Dictionary(uniqueKeysWithValues: [
            entry("如", "rú", "as, as if", [("女", "nǚ", "woman"), ("口", "kǒu", "mouth / opening")], "A wife 女 following her husband's words 口"),
            entry("果", "guǒ", "fruit, result", [("田", "tián", "field"), ("木", "mù", "tree / wood")], "Fruit 田 growing on a tree 木"),
            entry("你", "nǐ", "you", [("亻", "rén", "person"), ("尔", "ěr", "you")], "The pronoun 尔 for a person 亻"),
            entry("能", "néng", "can, able", [("厶", "sī", "private"), ("月", "ròu", "flesh"), ("匕", "bǐ", "spoon")], "Once a picture of a bear, an animal strong enough to do anything"),
            entry("再", "zài", "again", [("一", "yī", "one"), ("冉", "rǎn", "frame")], "One 一 more layer on the frame 冉: again"),
            entry("说", "shuō", "say, speak", [("讠", "yán", "speech"), ("兑", "duì", "exchange")], "Exchanging 兑 words 讠: to speak"),
            entry("一", "yī", "one", [], "A single stroke: one"),
            entry("遍", "biàn", "a time; all over", [("辶", "chuò", "walk"), ("扁", "biǎn", "flat")], "Walking 辶 all over; 扁 gives the sound biǎn"),
            entry("吗", "ma", "(question)", [("口", "kǒu", "mouth"), ("马", "mǎ", "horse")], "A mouth 口 asking; 马 gives the sound mǎ"),
            entry("慢", "màn", "slow", [("忄", "xīn", "heart"), ("曼", "màn", "long, drawn out")], "A heart 忄 drawn out long 曼: slow"),
            entry("点", "diǎn", "a little; dot", [("占", "zhàn", "occupy"), ("灬", "huǒ", "fire")], "Little dots of fire 灬; 占 gives the sound"),
            entry("会", "kai", "meet, gather", [("人", "hito", "person"), ("云", "un", "say")], "People 人 gathering to talk 云"),
            entry("計", "kei", "measure, count", [("言", "gen", "words"), ("十", "jū", "ten")], "Saying 言 the numbers up to ten 十: counting"),
            entry("願", "nega", "wish, request", [("原", "gen", "origin"), ("頁", "ketsu", "head")], "A wish from your head 頁; 原 gives the sound gen"),
            entry("勘", "kan", "intuition, check", [("甚", "jin", "very"), ("力", "ryoku", "power")], "Working very 甚 hard 力 to check the sum"),
            entry("定", "jō", "settle, fix", [("宀", "ben", "roof"), ("疋", "hiki", "foot")], "Feet 疋 settled under a roof 宀"),
        ])
    }()

    private static let samples: [String: [Sample]] = [
        "zh-CN": [
            Sample(english: "Can you say that one more time, slowly?", result: result(
                "你能再说一遍吗？慢一点。", "Nǐ néng zài shuō yí biàn ma? Màn yìdiǎn.",
                gloss: [
                    GlossPair(target: "你", romanization: "nǐ", english: "you"),
                    GlossPair(target: "能", romanization: "néng", english: "can"),
                    GlossPair(target: "再", romanization: "zài", english: "again"),
                    GlossPair(target: "说", romanization: "shuō", english: "say"),
                    GlossPair(target: "一遍", romanization: "yí biàn", english: "one time"),
                    GlossPair(target: "吗", romanization: "ma", english: "(question)"),
                    GlossPair(target: "慢", romanization: "màn", english: "slow"),
                    GlossPair(target: "一点", romanization: "yìdiǎn", english: "a bit"),
                ],
                literal: "you can again say one time? slow a bit.", level: 2
            ), others: [result(
                "可以再说一次吗？慢点儿。", "Kěyǐ zài shuō yí cì ma? Màn diǎnr.",
                gloss: [
                    GlossPair(target: "可以", romanization: "kěyǐ", english: "can"),
                    GlossPair(target: "再", romanization: "zài", english: "again"),
                    GlossPair(target: "说", romanization: "shuō", english: "say"),
                    GlossPair(target: "一次", romanization: "yí cì", english: "one time"),
                    GlossPair(target: "吗", romanization: "ma", english: "(question)"),
                    GlossPair(target: "慢点儿", romanization: "màn diǎnr", english: "a bit slower"),
                ],
                literal: "can again say one time? slow a-bit.", level: 2, note: "慢点儿 sounds a little more northern and relaxed."
            )]),
            Sample(english: "Where's the bathroom?", result: result(
                "洗手间在哪儿？", "Xǐshǒujiān zài nǎr?",
                gloss: [
                    GlossPair(target: "洗手间", romanization: "xǐshǒujiān", english: "bathroom"),
                    GlossPair(target: "在", romanization: "zài", english: "is at"),
                    GlossPair(target: "哪儿", romanization: "nǎr", english: "where"),
                ],
                literal: "bathroom at where?", level: 2
            )),
            Sample(english: "Let's take a taxi", result: result(
                "我们打车吧", "Wǒmen dǎchē ba",
                gloss: [
                    GlossPair(target: "我们", romanization: "wǒmen", english: "we"),
                    GlossPair(target: "打车", romanization: "dǎchē", english: "take a taxi"),
                    GlossPair(target: "吧", romanization: "ba", english: "(suggestion)"),
                ],
                literal: "we hail-car (let's)", level: 2, note: "打车 is the everyday word for getting a taxi or ride-hail."
            )),
            Sample(english: "How much?", result: result(
                "多少钱？", "Duōshao qián?",
                gloss: [
                    GlossPair(target: "多少", romanization: "duōshao", english: "how much"),
                    GlossPair(target: "钱", romanization: "qián", english: "money"),
                ],
                literal: "how much money?", level: 1
            )),
        ],
        "id": [
            Sample(english: "I'm already on my way.", result: result(
                "Aku udah di jalan.", nil,
                gloss: [
                    GlossPair(target: "Aku", english: "I"), GlossPair(target: "udah", english: "already"),
                    GlossPair(target: "di", english: "on/at"), GlossPair(target: "jalan", english: "road"),
                ],
                literal: "I already at road.", level: 2, note: "udah is the spoken form of sudah."
            ), others: [result(
                "Aku lagi otw.", nil,
                gloss: [GlossPair(target: "Aku", english: "I"), GlossPair(target: "lagi", english: "(in progress)"), GlossPair(target: "otw", english: "on the way")],
                literal: "I currently on-the-way.", level: 2, note: "otw (from English \"on the way\") is common in chats and with friends."
            )]),
            Sample(english: "How much is this?", result: result(
                "Ini berapa?", nil,
                gloss: [GlossPair(target: "Ini", english: "this"), GlossPair(target: "berapa", english: "how much")],
                literal: "this how much?", level: 1
            )),
            Sample(english: "Not spicy, please", result: result(
                "Jangan pedas, ya", nil,
                gloss: [GlossPair(target: "Jangan", english: "don't"), GlossPair(target: "pedas", english: "spicy"), GlossPair(target: "ya", english: "(softener)")],
                literal: "don't spicy, yeah", level: 2
            )),
            Sample(english: "Can you say it again, slowly?", result: result(
                "Bisa diulang lagi, pelan-pelan?", nil,
                gloss: [GlossPair(target: "Bisa", english: "can"), GlossPair(target: "diulang", english: "be repeated"), GlossPair(target: "lagi", english: "again"), GlossPair(target: "pelan-pelan", english: "slowly")],
                literal: "can be-repeated again, slowly?", level: 2
            )),
        ],
        "ko": [
            Sample(english: "An iced Americano, please", result: result(
                "아이스 아메리카노 한 잔 주세요", "aiseu amerikano han jan juseyo",
                gloss: [
                    GlossPair(target: "아이스 아메리카노", romanization: "aiseu amerikano", english: "iced Americano"),
                    GlossPair(target: "한 잔", romanization: "han jan", english: "one cup"),
                    GlossPair(target: "주세요", romanization: "juseyo", english: "please give"),
                ],
                literal: "iced americano one cup please-give", level: 1
            ), others: [result(
                "아이스 아메리카노 하나요", "aiseu amerikano hanayo",
                gloss: [
                    GlossPair(target: "아이스 아메리카노", romanization: "aiseu amerikano", english: "iced Americano"),
                    GlossPair(target: "하나요", romanization: "hanayo", english: "one, please"),
                ],
                literal: "iced americano one (polite)", level: 1, note: "Shorter; what most people say at the counter."
            )]),
            Sample(english: "For here, please", result: result(
                "여기서 마시고 갈게요", "yeogiseo masigo galgeyo",
                gloss: [
                    GlossPair(target: "여기서", romanization: "yeogiseo", english: "here"),
                    GlossPair(target: "마시고", romanization: "masigo", english: "drink and"),
                    GlossPair(target: "갈게요", romanization: "galgeyo", english: "will go"),
                ],
                literal: "here drink-and will-go", level: 2
            )),
            Sample(english: "To go, please", result: result(
                "테이크아웃이요", "teikeuausiyo",
                gloss: [GlossPair(target: "테이크아웃이요", romanization: "teikeuausiyo", english: "takeout, please")],
                literal: "takeout (polite)", level: 1
            )),
            Sample(english: "Where's the restroom?", result: result(
                "화장실이 어디예요?", "hwajangsiri eodiyeyo?",
                gloss: [GlossPair(target: "화장실이", romanization: "hwajangsiri", english: "restroom"), GlossPair(target: "어디예요", romanization: "eodiyeyo", english: "where is")],
                literal: "restroom where-is?", level: 1
            )),
        ],
        "ja": [
            Sample(english: "Could I get the check, please?", result: result(
                "お会計お願いします", "okaikei onegaishimasu", reading: "おかいけい おねがいします",
                gloss: [
                    GlossPair(target: "お会計", romanization: "okaikei", english: "the bill"),
                    GlossPair(target: "お願いします", romanization: "onegaishimasu", english: "please"),
                ],
                literal: "bill please", level: 2
            ), others: [result(
                "お勘定お願いします", "okanjō onegaishimasu", reading: "おかんじょう おねがいします",
                gloss: [
                    GlossPair(target: "お勘定", romanization: "okanjō", english: "the bill"),
                    GlossPair(target: "お願いします", romanization: "onegaishimasu", english: "please"),
                ],
                literal: "bill please", level: 2, note: "お勘定 is common in izakaya and traditional restaurants."
            )]),
            Sample(english: "I'm already on my way.", result: result(
                "もう向かってるよ", "mō mukatteru yo", reading: "もう むかってるよ",
                gloss: [
                    GlossPair(target: "もう", romanization: "mō", english: "already"),
                    GlossPair(target: "向かってる", romanization: "mukatteru", english: "heading there"),
                    GlossPair(target: "よ", romanization: "yo", english: "(emphasis)"),
                ],
                literal: "already heading-there!", level: 2, note: "Plain form: for friends."
            )),
            Sample(english: "Where is the station?", result: result(
                "駅はどこですか？", "eki wa doko desu ka?", reading: "えきは どこですか？",
                gloss: [
                    GlossPair(target: "駅", romanization: "eki", english: "station"),
                    GlossPair(target: "は", romanization: "wa", english: "(topic)"),
                    GlossPair(target: "どこですか", romanization: "doko desu ka", english: "where is it"),
                ],
                literal: "station (topic) where is?", level: 1
            )),
            Sample(english: "Just a little, please", result: result(
                "少しだけお願いします", "sukoshi dake onegaishimasu", reading: "すこしだけ おねがいします",
                gloss: [
                    GlossPair(target: "少し", romanization: "sukoshi", english: "a little"),
                    GlossPair(target: "だけ", romanization: "dake", english: "only"),
                    GlossPair(target: "お願いします", romanization: "onegaishimasu", english: "please"),
                ],
                literal: "a little only please", level: 2
            )),
        ],
    ]
}
