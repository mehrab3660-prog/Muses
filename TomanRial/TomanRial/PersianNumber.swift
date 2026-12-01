import Foundation

/// Persian number utilities: digits, grouping, words, short form, and parsing.
enum PersianNumber {
    /// Maximum number of digits accepted as input (up to ۹۹۹ هزار میلیارد).
    static let maxDigits = 15

    private static let ones = ["", "یک", "دو", "سه", "چهار", "پنج", "شش", "هفت", "هشت", "نه"]
    private static let teens = ["ده", "یازده", "دوازده", "سیزده", "چهارده", "پانزده", "شانزده", "هفده", "هجده", "نوزده"]
    private static let tens = ["", "", "بیست", "سی", "چهل", "پنجاه", "شصت", "هفتاد", "هشتاد", "نود"]
    private static let hundreds = ["", "صد", "دویست", "سیصد", "چهارصد", "پانصد", "ششصد", "هفتصد", "هشتصد", "نهصد"]
    private static let scales = ["", "هزار", "میلیون", "میلیارد"]
    private static let joiner = " و "

    static let thousandsSeparator = "\u{066C}" // ٬
    static let decimalSeparator = "\u{066B}"   // ٫

    // MARK: Words

    private static func threeDigits(_ n: UInt64) -> String {
        var parts: [String] = []
        let h = Int(n / 100)
        let r = Int(n % 100)
        if h > 0 { parts.append(hundreds[h]) }
        if r >= 10 && r < 20 {
            parts.append(teens[r - 10])
        } else {
            let t = r / 10, o = r % 10
            if t > 0 { parts.append(tens[t]) }
            if o > 0 { parts.append(ones[o]) }
        }
        return parts.joined(separator: joiner)
    }

    /// Full Persian words, e.g. 1250000 → «یک میلیون و دویست و پنجاه هزار».
    /// Amounts of 10^12 and above use the Iranian money style «هزار میلیارد».
    static func words(_ value: UInt64) -> String {
        if value == 0 { return "صفر" }
        let billions = value / 1_000_000_000
        let rest = value % 1_000_000_000
        if billions >= 1000 {
            var out = words(billions) + " میلیارد"
            if rest > 0 { out += joiner + words(rest) }
            return out
        }
        var groups: [String] = []
        var n = value
        var i = 0
        while n > 0 {
            let g = n % 1000
            n /= 1000
            if g > 0 {
                let w: String
                if i == 1 && g == 1 {
                    w = "هزار"
                } else {
                    w = threeDigits(g) + (i > 0 ? " " + scales[i] : "")
                }
                groups.append(w)
            }
            i += 1
        }
        return groups.reversed().joined(separator: joiner)
    }

    // MARK: Digits & grouping

    static func persianDigits(_ s: String) -> String {
        let map: [Character: Character] = ["0": "۰", "1": "۱", "2": "۲", "3": "۳", "4": "۴",
                                           "5": "۵", "6": "۶", "7": "۷", "8": "۸", "9": "۹"]
        return String(s.map { map[$0] ?? $0 })
    }

    /// 1250000 → «۱٬۲۵۰٬۰۰۰»
    static func grouped(_ value: UInt64) -> String {
        let digits = Array(String(value))
        var out = ""
        for (idx, ch) in digits.enumerated() {
            if idx > 0 && (digits.count - idx) % 3 == 0 { out += thousandsSeparator }
            out.append(ch)
        }
        return persianDigits(out)
    }

    // MARK: Short form

    /// 125000 → «۱۲۵ هزار», 1250000 → «۱٫۲۵ میلیون», 2345678901 → «حدود ۲٫۳۴ میلیارد».
    static func short(_ value: UInt64) -> String {
        let steps: [(UInt64, String)] = [
            (1_000_000_000_000, "هزار میلیارد"),
            (1_000_000_000, "میلیارد"),
            (1_000_000, "میلیون"),
            (1_000, "هزار"),
        ]
        for (d, name) in steps where value >= d {
            let whole = value / d
            let rem = value % d
            let frac = rem * 100 / d
            let approx = (rem * 100) % d != 0
            var s = grouped(whole)
            if frac > 0 {
                var f = String(format: "%02d", Int(frac))
                while f.hasSuffix("0") { f.removeLast() }
                s += "." + persianDigits(f)
            }
            return (approx ? "حدود " : "") + s + " " + name
        }
        return grouped(value)
    }

    // MARK: Parsing

    /// Converts Persian/Arabic digits to ASCII.
    static func asciiDigits(_ s: String) -> String {
        var out = ""
        for scalar in s.unicodeScalars {
            switch scalar.value {
            case 0x06F0...0x06F9: out.append(Character(UnicodeScalar(scalar.value - 0x06F0 + 48)!))
            case 0x0660...0x0669: out.append(Character(UnicodeScalar(scalar.value - 0x0660 + 48)!))
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    /// Extracts the integer digits from typed or pasted text («۱٬۲۵۰٬۰۰۰», "1,250,000 ریال", "12.5").
    /// A Persian decimal mark «٫», or a single "." not followed by exactly three digits, ends the integer part.
    /// Returns nil for text without digits. Keeps at most `maxDigits` digits.
    static func parseDigits(_ text: String) -> String? {
        var s = asciiDigits(text)
        if let r = s.range(of: decimalSeparator) { s = String(s[..<r.lowerBound]) }
        let dots = s.filter { $0 == "." }.count
        if dots == 1, let r = s.range(of: ".") {
            let after = s[r.upperBound...].prefix { $0.isASCII && $0.isNumber }
            if after.count != 3 { s = String(s[..<r.lowerBound]) }
        }
        var digits = s.filter { $0.isASCII && $0.isNumber }
        if digits.isEmpty { return nil }
        while digits.count > 1 && digits.hasPrefix("0") { digits.removeFirst() }
        if digits.count > maxDigits { digits = String(digits.prefix(maxDigits)) }
        return digits
    }

    static func parse(_ text: String) -> UInt64? {
        guard let d = parseDigits(text) else { return nil }
        return UInt64(d)
    }
}

// MARK: - Free-text parser (digits and Persian number words)

extension PersianNumber {
    private static let wordValues: [String: Decimal] = {
        var m: [String: Decimal] = [:]
        for (i, w) in ones.enumerated() where !w.isEmpty { m[w] = Decimal(i) }
        for (i, w) in teens.enumerated() { m[w] = Decimal(10 + i) }
        for (i, w) in tens.enumerated() where !w.isEmpty { m[w] = Decimal(10 * i) }
        for (i, w) in hundreds.enumerated() where !w.isEmpty { m[w] = Decimal(100 * i) }
        let extra: [String: Int] = ["یکصد": 100, "پونصد": 500, "شیش": 6, "شیشصد": 600, "هیجده": 18,
                                    "هژده": 18, "شونزده": 16, "پونزده": 15, "یه": 1, "صفر": 0]
        for (k, v) in extra { m[k] = Decimal(v) }
        return m
    }()

    private static let scaleValues: [String: Decimal] = [
        "هزار": 1_000, "میلیون": 1_000_000, "ملیون": 1_000_000,
        "میلیارد": 1_000_000_000, "ملیارد": 1_000_000_000, "تریلیون": 1_000_000_000_000,
    ]

    private static let separators: Set<Character> = [",", "٬", ".", "٫"]
    private static let punctuation: Set<UInt32> = [0x060C, 0x061B, 0x061F, 0x066A, 0x066B, 0x066C, 0x066D, 0x06D4]

    static func normalize(_ s: String) -> String {
        asciiDigits(s)
            .replacingOccurrences(of: "ي", with: "ی")
            .replacingOccurrences(of: "ك", with: "ک")
            .replacingOccurrences(of: "\u{200C}", with: "")
    }

    private static func tokens(_ s: String) -> [String] {
        var out: [String] = []
        var cur = ""
        var kind = 0 // 1 = number, 2 = word
        func flush() {
            if !cur.isEmpty { out.append(cur) }
            cur = ""
            kind = 0
        }
        for ch in s {
            let isDigit = ch.isASCII && ch.isNumber
            let isSep = separators.contains(ch)
            let isPersian = !isSep && ch.unicodeScalars.allSatisfy {
                (0x0600...0x06FF).contains($0.value) && !punctuation.contains($0.value)
            }
            if isDigit || (isSep && kind == 1) {
                if kind == 2 { flush() }
                kind = 1
                cur.append(ch)
            } else if isPersian {
                if kind == 1 { flush() }
                kind = 2
                cur.append(ch)
            } else {
                flush()
            }
        }
        flush()
        return out
    }

    /// Number token → value, and whether it was a plain 3-digit integer group.
    private static func numberToken(_ token: String) -> (Decimal, Bool)? {
        var t = token
        while let l = t.last, separators.contains(l) { t.removeLast() }
        var intPart = t
        var frac = ""
        if let r = t.firstIndex(of: "٫") {
            intPart = String(t[..<r])
            frac = String(t[t.index(after: r)...])
        } else if t.filter({ $0 == "." }).count == 1, let r = t.firstIndex(of: ".") {
            let after = String(t[t.index(after: r)...]).filter { $0.isASCII && $0.isNumber }
            if after.count != 3 {
                intPart = String(t[..<r])
                frac = after
            }
        }
        let i = intPart.filter { $0.isASCII && $0.isNumber }
        let f = frac.filter { $0.isASCII && $0.isNumber }
        if i.isEmpty && f.isEmpty { return nil }
        let str = (i.isEmpty ? "0" : i) + (f.isEmpty ? "" : "." + f)
        guard let d = Decimal(string: str, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return (d, f.isEmpty && i.count == 3)
    }

    /// Parses typed or pasted text such as «بیست و پنج میلیون و پانصد هزار تومان», «۲۵ میلیون»,
    /// «۲.۵ میلیون», "25,500,000 ریال" or «۲۵ ۵۰۰ ۰۰۰». Returns nil when the text holds no number.
    static func parseAmount(_ text: String) -> UInt64? {
        var total = Decimal(0)
        var cur = Decimal(0)
        var last: Decimal?
        var found = false
        var prevNum = false
        for t in tokens(normalize(text)) {
            if let first = t.first, first.isASCII, first.isNumber {
                guard let nt = numberToken(t) else { continue }
                let (v, isGroup) = nt
                if prevNum && isGroup { cur = cur * 1000 + v } else { cur += v }
                found = true
                prevNum = true
                continue
            }
            prevNum = false
            if let v = wordValues[t] {
                found = true
                if t == "صد" && cur > 0 && cur < 10 { cur *= 100 } else { cur += v }
            } else if let sc = scaleValues[t] {
                found = true
                if last == nil || sc > last! {
                    let add: Decimal = cur != 0 ? cur : (total != 0 ? 0 : 1)
                    total = (total + add) * sc
                } else {
                    total += (cur != 0 ? cur : 1) * sc
                }
                cur = 0
                last = sc
            }
        }
        guard found else { return nil }
        var sum = total + cur
        let cap = Decimal(999_999_999_999_999)
        if sum > cap { sum = cap }
        var rounded = Decimal()
        NSDecimalRound(&rounded, &sum, 0, .down)
        return NSDecimalNumber(decimal: rounded).uint64Value
    }

    enum DetectedUnit { case toman, rial }

    /// «تومان»/«تومن» or «ریال» in the text (whichever comes first).
    static func detectUnit(_ text: String) -> DetectedUnit? {
        let s = normalize(text)
        let t = [s.range(of: "تومان"), s.range(of: "تومن")].compactMap { $0?.lowerBound }.min()
        let r = s.range(of: "ریال")?.lowerBound
        switch (t, r) {
        case (nil, nil): return nil
        case (_, nil): return .toman
        case (nil, _): return .rial
        case let (t?, r?): return t < r ? .toman : .rial
        }
    }

    /// 25500000 → "25,500,000"
    static func groupedLatin(_ value: UInt64) -> String {
        let digits = Array(String(value))
        var out = ""
        for (idx, ch) in digits.enumerated() {
            if idx > 0 && (digits.count - idx) % 3 == 0 { out += "," }
            out.append(ch)
        }
        return out
    }
}

/// An amount held in rials, shown as both toman and rial.
struct MoneyAmount {
    let rial: UInt64

    init(value: UInt64, isToman: Bool) {
        rial = isToman ? value * 10 : value
    }

    var tomanWhole: UInt64 { rial / 10 }
    var rialRemainder: UInt64 { rial % 10 }

    /// "25,500,000" (Latin digits, like the reference design)
    var tomanFigure: String {
        PersianNumber.groupedLatin(tomanWhole) + (rialRemainder > 0 ? ".\(rialRemainder)" : "")
    }
    var rialFigure: String { PersianNumber.groupedLatin(rial) }

    var tomanNumber: String {
        var s = PersianNumber.grouped(tomanWhole)
        if rialRemainder > 0 {
            s += "." + PersianNumber.persianDigits(String(rialRemainder))
        }
        return s + " تومان"
    }

    var tomanWords: String {
        if tomanWhole == 0 && rialRemainder > 0 {
            return PersianNumber.words(rialRemainder) + " ریال"
        }
        var s = PersianNumber.words(tomanWhole) + " تومان"
        if rialRemainder > 0 { s += " و " + PersianNumber.words(rialRemainder) + " ریال" }
        return s
    }

    var tomanShort: String {
        if tomanWhole == 0 && rialRemainder > 0 { return "کمتر از ۱ تومان" }
        var s = PersianNumber.short(tomanWhole)
        if rialRemainder > 0 && !s.hasPrefix("حدود") { s = "حدود " + s }
        return s + " تومان"
    }

    var rialNumber: String { PersianNumber.grouped(rial) + " ریال" }
    var rialWords: String { PersianNumber.words(rial) + " ریال" }
    var rialShort: String { PersianNumber.short(rial) + " ریال" }

    /// Cheque text (Iranian cheques are written in rial).
    var chequeText: String { PersianNumber.words(rial) + " ریال تمام" }

    var shareText: String {
        """
        \(tomanFigure) تومان — \(tomanWords)
        \(rialFigure) ریال — \(rialWords)
        """
    }
}
