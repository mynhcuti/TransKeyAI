import Foundation

/// Pure-Swift Vietnamese Telex input processor.
/// Transforms an active word as the user types ASCII keys into standard
/// precomposed Vietnamese Unicode characters, with standard Telex undo-on-repeat
/// for English/gaming words (e.g., `i-s-s` -> `is`, `b-o-s-s-s` -> `boss`, `b-u-f-f-f` -> `buff`).
public struct VietnameseTelexEngine: Sendable {
    public enum Tone: Int, CaseIterable, Sendable {
        case none = 0
        case acute = 1      // s (sắc)
        case grave = 2      // f (huyền)
        case hook = 3       // r (hỏi)
        case tilde = 4      // x (ngã)
        case dotBelow = 5   // j (nặng)

        init?(telexKey lower: Character) {
            switch lower {
            case "s": self = .acute
            case "f": self = .grave
            case "r": self = .hook
            case "x": self = .tilde
            case "j": self = .dotBelow
            default: return nil
            }
        }
    }

    public enum VowelBase: Character, CaseIterable, Sendable {
        case a = "a"
        case aCircumflex = "â"
        case aBreve = "ă"
        case e = "e"
        case eCircumflex = "ê"
        case i = "i"
        case o = "o"
        case oCircumflex = "ô"
        case oHorn = "ơ"
        case u = "u"
        case uHorn = "ư"
        case y = "y"

        var hasDiacritic: Bool {
            switch self {
            case .aCircumflex, .aBreve, .eCircumflex, .oCircumflex, .oHorn, .uHorn:
                return true
            case .a, .e, .i, .o, .u, .y:
                return false
            }
        }
    }

    private static let vowelTable: [VowelBase: [Character]] = [
        .a:           ["a", "á", "à", "ả", "ã", "ạ"],
        .aCircumflex: ["â", "ấ", "ầ", "ẩ", "ẫ", "ậ"],
        .aBreve:      ["ă", "ắ", "ằ", "ẳ", "ẵ", "ặ"],
        .e:           ["e", "é", "è", "ẻ", "ẽ", "ẹ"],
        .eCircumflex: ["ê", "ế", "ề", "ể", "ễ", "ệ"],
        .i:           ["i", "í", "ì", "ỉ", "ĩ", "ị"],
        .o:           ["o", "ó", "ò", "ỏ", "õ", "ọ"],
        .oCircumflex: ["ô", "ố", "ồ", "ổ", "ỗ", "ộ"],
        .oHorn:       ["ơ", "ớ", "ờ", "ở", "ỡ", "ợ"],
        .u:           ["u", "ú", "ù", "ủ", "ũ", "ụ"],
        .uHorn:       ["ư", "ứ", "ừ", "ử", "ữ", "ự"],
        .y:           ["y", "ý", "ỳ", "ỷ", "ỹ", "ỵ"],
    ]

    private static let reverseLookup: [Character: (base: VowelBase, tone: Tone)] = {
        var map: [Character: (VowelBase, Tone)] = [:]
        for (base, variants) in vowelTable {
            for (idx, char) in variants.enumerated() {
                if let tone = Tone(rawValue: idx) {
                    map[char] = (base, tone)
                }
            }
        }
        return map
    }()

    public init() {}

    /// Processes a single typed character against the current active word.
    /// Returns the updated word (not including word separators).
    public func process(word: String, input: Character) -> String {
        guard input.isLetter, input.isASCII else {
            return word + String(input)
        }

        let lower = Character(input.lowercased())
        var chars = Array(word)

        // 1. Handle 'd' -> 'đ' (and undo 'đ' + 'd' -> 'dd')
        if lower == "d", !chars.isEmpty {
            if let transformed = applyDModifier(to: chars, input: input) {
                return String(transformed)
            }
        }

        // 2. Handle circumflex doubling: aa -> â, ee -> ê, oo -> ô (and undo)
        if lower == "a" || lower == "e" || lower == "o" {
            if let transformed = applyCircumflex(to: chars, key: lower, input: input) {
                return String(transformed)
            }
        }

        // 3. Handle horn/breve 'w': aw -> ă, ow -> ơ, uw -> ư, uow -> ươ (and undo)
        if lower == "w" {
            if let transformed = applyWModifier(to: chars, input: input) {
                return String(transformed)
            }
        }

        // 4. Handle tone removal 'z'
        if lower == "z" {
            if let stripped = removeTone(in: chars) {
                return String(stripped)
            }
            return word + String(input)
        }

        // 5. Handle tone marks: s, f, r, x, j (with undo-on-same-tone)
        if let tone = Tone(telexKey: lower) {
            if let transformed = applyTone(tone, to: chars, rawInput: input) {
                return String(transformed)
            }
        }

        // Default: append character and re-normalize tone placement if a vowel/consonant shifted it
        chars.append(input)
        if let existingTone = extractTone(from: chars), existingTone != .none {
            let rebalanced = placeTone(existingTone, in: stripAllTones(in: chars))
            return String(rebalanced)
        }
        return String(chars)
    }

    // MARK: - Modifiers

    private func applyDModifier(to chars: [Character], input: Character) -> [Character]? {
        var result = chars
        for idx in result.indices.reversed() {
            let ch = result[idx]
            let isUpper = ch.isUppercase
            let low = ch.lowercased()
            if low == "d" {
                result[idx] = isUpper ? "Đ" : "đ"
                return result
            }
            if low == "đ" {
                // Undo đ + d -> dd
                result[idx] = isUpper ? "D" : "d"
                result.append(input)
                return result
            }
            // Stop scanning past the initial consonant cluster
            if idx == 0 { break }
        }
        return nil
    }

    private func applyCircumflex(to chars: [Character], key: Character, input: Character) -> [Character]? {
        let targetPlain: VowelBase
        let targetMod: VowelBase
        switch key {
        case "a": (targetPlain, targetMod) = (.a, .aCircumflex)
        case "e": (targetPlain, targetMod) = (.e, .eCircumflex)
        case "o": (targetPlain, targetMod) = (.o, .oCircumflex)
        default: return nil
        }

        var result = chars
        for idx in result.indices.reversed() {
            guard let info = decompose(result[idx]) else { continue }
            if info.base == targetPlain {
                result[idx] = compose(base: targetMod, tone: info.tone, uppercase: info.uppercase)
                return rebalanceToneIfPresent(in: result)
            }
            if info.base == targetMod {
                // Undo circumflex (e.g. â + a -> aa)
                result[idx] = compose(base: targetPlain, tone: info.tone, uppercase: info.uppercase)
                result.append(input)
                return result
            }
        }
        return nil
    }

    private func applyWModifier(to chars: [Character], input: Character) -> [Character]? {
        guard !chars.isEmpty else {
            return [input.isUppercase ? "Ư" : "ư"]
        }

        var result = chars

        // Check for "uo" pair -> "ươ" (e.g., nguoi + w -> ngươi, duoc + w -> được)
        if result.count >= 2 {
            for idx in (0..<(result.count - 1)).reversed() {
                if let first = decompose(result[idx]),
                   let second = decompose(result[idx + 1]),
                   (first.base == .u || first.base == .uHorn),
                   (second.base == .o || second.base == .oHorn) {
                    if first.base == .uHorn && second.base == .oHorn {
                        // Undo ươ + w -> uow
                        result[idx] = compose(base: .u, tone: first.tone, uppercase: first.uppercase)
                        result[idx + 1] = compose(base: .o, tone: second.tone, uppercase: second.uppercase)
                        result.append(input)
                        return result
                    } else {
                        result[idx] = compose(base: .uHorn, tone: first.tone, uppercase: first.uppercase)
                        result[idx + 1] = compose(base: .oHorn, tone: second.tone, uppercase: second.uppercase)
                        return rebalanceToneIfPresent(in: result)
                    }
                }
            }
        }

        // Single vowel transform: a -> ă, o -> ơ, u -> ư (or undo)
        for idx in result.indices.reversed() {
            guard let info = decompose(result[idx]) else { continue }
            switch info.base {
            case .a:
                result[idx] = compose(base: .aBreve, tone: info.tone, uppercase: info.uppercase)
                return rebalanceToneIfPresent(in: result)
            case .aBreve:
                result[idx] = compose(base: .a, tone: info.tone, uppercase: info.uppercase)
                result.append(input)
                return result
            case .o:
                result[idx] = compose(base: .oHorn, tone: info.tone, uppercase: info.uppercase)
                return rebalanceToneIfPresent(in: result)
            case .oHorn:
                result[idx] = compose(base: .o, tone: info.tone, uppercase: info.uppercase)
                result.append(input)
                return result
            case .u:
                result[idx] = compose(base: .uHorn, tone: info.tone, uppercase: info.uppercase)
                return rebalanceToneIfPresent(in: result)
            case .uHorn:
                result[idx] = compose(base: .u, tone: info.tone, uppercase: info.uppercase)
                result.append(input)
                return result
            default:
                continue
            }
        }

        return nil
    }

    // MARK: - Tones

    private func applyTone(_ tone: Tone, to chars: [Character], rawInput: Character) -> [Character]? {
        let vowelIndices = effectiveVowelIndices(in: chars)
        guard let firstVowelIdx = vowelIndices.first else { return nil }

        // In Vietnamese spelling, s/f/r/x/j never appear after a vowel.
        // If one already exists post-vowel, the user escaped a tone key to type a
        // non-Vietnamese word (e.g., "bos" + "s" -> "boss"), so keep appending literally.
        if hasEscapedPostVowelToneKey(in: chars, after: firstVowelIdx) {
            return nil
        }

        // Standard Telex undo: repeating the active tone key removes the tone and
        // emits the literal character (e.g., i-s-s -> "is", b-o-s-s -> "bos", then + s -> "boss").
        if let existingTone = extractTone(from: chars), existingTone == tone {
            var stripped = stripAllTones(in: chars)
            stripped.append(rawInput)
            return stripped
        }

        let stripped = stripAllTones(in: chars)
        return placeTone(tone, in: stripped)
    }

    private func hasEscapedPostVowelToneKey(in chars: [Character], after firstVowelIdx: Int) -> Bool {
        guard firstVowelIdx + 1 < chars.count else { return false }
        for idx in (firstVowelIdx + 1)..<chars.count {
            let lower = chars[idx].lowercased()
            if lower.count == 1, let ch = lower.first, Tone(telexKey: ch) != nil {
                return true
            }
        }
        return false
    }

    private func removeTone(in chars: [Character]) -> [Character]? {
        guard let existing = extractTone(from: chars), existing != .none else {
            return nil
        }
        return stripAllTones(in: chars)
    }

    private func rebalanceToneIfPresent(in chars: [Character]) -> [Character] {
        guard let existing = extractTone(from: chars), existing != .none else {
            return chars
        }
        return placeTone(existing, in: stripAllTones(in: chars))
    }

    private func placeTone(_ tone: Tone, in chars: [Character]) -> [Character] {
        let vowelIndices = effectiveVowelIndices(in: chars)
        guard !vowelIndices.isEmpty else { return chars }

        let targetIdx = selectToneTargetIndex(in: chars, vowelIndices: vowelIndices)
        guard let info = decompose(chars[targetIdx]) else { return chars }

        var result = chars
        result[targetIdx] = compose(base: info.base, tone: tone, uppercase: info.uppercase)
        return result
    }

    /// Standard Vietnamese tone placement (traditional/iOS default orthography):
    /// 1. If any vowel carries a diacritic (â, ă, ê, ô, ơ, ư), prefer the last diacritic vowel (e.g., `ươ` -> `ơ`, `uô` -> `ô`).
    /// 2. If 1 vowel -> that vowel.
    /// 3. If 2 vowels:
    ///    - If followed by a final consonant -> second vowel (e.g., `toán`, `hoặc`).
    ///    - Without a final consonant -> first vowel (e.g., `chào`, `hòa`, `khỏe`, `thúy`, `tôi`, `của`).
    /// 4. If 3+ vowels -> middle vowel (e.g., `người`, `khuya`, `oải`).
    private func selectToneTargetIndex(in chars: [Character], vowelIndices: [Int]) -> Int {
        if vowelIndices.count == 1 {
            return vowelIndices[0]
        }

        // Prefer diacritic vowels (specifically the last one for ươ / iê / uô)
        let diacriticIndices = vowelIndices.filter { idx in
            decompose(chars[idx])?.base.hasDiacritic == true
        }
        if let preferred = diacriticIndices.last {
            return preferred
        }

        if vowelIndices.count == 2 {
            let firstIdx = vowelIndices[0]
            let secondIdx = vowelIndices[1]
            let hasFinalConsonant = secondIdx < chars.count - 1
            return hasFinalConsonant ? secondIdx : firstIdx
        }

        // 3 or more vowels -> middle vowel
        return vowelIndices[1]
    }

    /// Returns indices of true vowels in the word, excluding glide `u` in `qu-` and `i` in `gi-` when followed by another vowel.
    private func effectiveVowelIndices(in chars: [Character]) -> [Int] {
        var indices: [Int] = []
        for idx in chars.indices {
            if decompose(chars[idx]) != nil {
                indices.append(idx)
            }
        }
        guard indices.count >= 2 else { return indices }

        // Exclude 'u' in 'qu' + vowel (e.g., quả, quen, quốc)
        if chars.count >= 3,
           chars[0].lowercased() == "q",
           indices.first == 1,
           decompose(chars[1])?.base == .u {
            indices.removeFirst()
        }
        // Exclude 'i' in 'gi' + vowel (e.g., giá, giỏi, giờ)
        else if chars.count >= 3,
                chars[0].lowercased() == "g",
                indices.first == 1,
                decompose(chars[1])?.base == .i {
            indices.removeFirst()
        }

        return indices
    }

    private func extractTone(from chars: [Character]) -> Tone? {
        for ch in chars {
            if let info = decompose(ch), info.tone != .none {
                return info.tone
            }
        }
        return nil
    }

    private func stripAllTones(in chars: [Character]) -> [Character] {
        chars.map { ch in
            guard let info = decompose(ch), info.tone != .none else { return ch }
            return compose(base: info.base, tone: .none, uppercase: info.uppercase)
        }
    }

    // MARK: - Character Composition

    private func decompose(_ char: Character) -> (base: VowelBase, tone: Tone, uppercase: Bool)? {
        let isUpper = char.isUppercase
        let lowerStr = char.lowercased()
        guard lowerStr.count == 1, let lowerChar = lowerStr.first,
              let entry = Self.reverseLookup[lowerChar] else {
            return nil
        }
        return (entry.base, entry.tone, isUpper)
    }

    private func compose(base: VowelBase, tone: Tone, uppercase: Bool) -> Character {
        let lowerChar = Self.vowelTable[base]?[tone.rawValue] ?? base.rawValue
        if uppercase {
            return Character(String(lowerChar).uppercased())
        }
        return lowerChar
    }
}
