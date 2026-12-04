import SwiftUI

enum Theme {
    static let background = LinearGradient(
        colors: [Color(red: 0.06, green: 0.16, blue: 0.28), Color(red: 0.03, green: 0.05, blue: 0.11)],
        startPoint: .top, endPoint: .bottom)
    static let card = Color.white.opacity(0.07)
    static let border = Color.white.opacity(0.12)
    static let teal = Color(red: 0.25, green: 0.88, blue: 0.75)
    static let red = Color(red: 1.0, green: 0.38, blue: 0.40)
    static let amber = Color(red: 1.0, green: 0.76, blue: 0.29)
    static let secondary = Color.white.opacity(0.62)
}

extension Font {
    static func vazir(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "Vazirmatn-Bold" : "Vazirmatn-Regular", size: size)
    }
}

enum Persian {
    private static let map: [Character] = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]
    static func digits(_ text: String) -> String {
        String(text.map { ch -> Character in
            if ch.isASCII, let v = ch.wholeNumberValue { return map[v] }
            return ch
        })
    }
    static func time(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }
}

enum Country {
    static func flag(_ code: String) -> String {
        let base: UInt32 = 127397
        var s = ""
        for u in code.uppercased().unicodeScalars {
            if let sc = UnicodeScalar(base + u.value) { s.unicodeScalars.append(sc) }
        }
        return s.isEmpty ? "🌐" : s
    }
    static func persianName(_ code: String, fallback: String) -> String {
        Locale(identifier: "fa_IR").localizedString(forRegionCode: code.uppercased()) ?? fallback
    }
    static func englishName(_ code: String, fallback: String) -> String {
        Locale(identifier: "en_US").localizedString(forRegionCode: code.uppercased()) ?? fallback
    }
}
