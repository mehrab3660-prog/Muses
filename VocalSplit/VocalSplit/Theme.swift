import SwiftUI

enum Theme {
    static let background = LinearGradient(
        colors: [Color(red: 0.14, green: 0.09, blue: 0.29), Color(red: 0.05, green: 0.04, blue: 0.12)],
        startPoint: .top,
        endPoint: .bottom
    )
    static let card = Color.white.opacity(0.07)
    static let border = Color.white.opacity(0.12)
    static let pink = Color(red: 1.0, green: 0.37, blue: 0.63)
    static let teal = Color(red: 0.25, green: 0.88, blue: 0.75)
    static let amber = Color(red: 1.0, green: 0.76, blue: 0.29)
    static let violet = Color(red: 0.62, green: 0.52, blue: 1.0)
    static let secondary = Color.white.opacity(0.62)
}

extension Font {
    static func vazir(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "Vazirmatn-Bold" : "Vazirmatn-Regular", size: size, relativeTo: style)
    }
}

enum Persian {
    private static let digits: [Character] = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"]

    static func digits(_ text: String) -> String {
        String(text.map { ch -> Character in
            if let v = ch.wholeNumberValue, ch.isASCII { return digits[v] }
            return ch
        })
    }

    static func number(_ n: Int) -> String { digits(String(n)) }

    static func duration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "—" }
        let total = Int(seconds.rounded())
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        let text = h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
        return digits(text)
    }

    static func size(_ bytes: Int64) -> String {
        let mb = Double(bytes) / 1_048_576
        if mb >= 1 { return digits(String(format: "%.1f", mb)) + " مگابایت" }
        return digits(String(format: "%.0f", Double(bytes) / 1024)) + " کیلوبایت"
    }

    static func date(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .persian)
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "d MMMM، HH:mm"
        return f.string(from: date)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }
}
