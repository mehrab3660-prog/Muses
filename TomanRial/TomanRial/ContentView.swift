import SwiftUI
import UIKit

// MARK: - Theme (dark, mint accent — matches the reference design)

enum Theme {
    static let background = Color(red: 0x16 / 255.0, green: 0x19 / 255.0, blue: 0x1C / 255.0) // #16191C
    static let card = Color(red: 0x1E / 255.0, green: 0x22 / 255.0, blue: 0x26 / 255.0)       // #1E2226
    static let field = Color(red: 0x1A / 255.0, green: 0x1D / 255.0, blue: 0x21 / 255.0)
    static let border = Color.white.opacity(0.09)
    static let mint = Color(red: 0x5C / 255.0, green: 0xC4 / 255.0, blue: 0x9B / 255.0)       // #5CC49B
    static let darkGreen = Color(red: 0x1C / 255.0, green: 0x3A / 255.0, blue: 0x2E / 255.0)
    static let secondary = Color.white.opacity(0.55)
}

extension Font {
    static func vazir(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "Vazirmatn-Bold" : "Vazirmatn-Regular", size: size, relativeTo: style)
    }
}

struct DashedDivider: View {
    var body: some View {
        Line()
            .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .foregroundStyle(Theme.border)
            .frame(height: 1)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

extension View {
    func cardStyle(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }

    func plainRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .buttonStyle(.borderless)
    }
}

// MARK: - Main screen

struct ContentView: View {
    @State private var input = ""
    @State private var isToman = true
    @State private var detected: PersianNumber.DetectedUnit?
    @State private var toast: String?
    @StateObject private var speaker = Speaker()
    @StateObject private var history = HistoryStore()
    @FocusState private var focused: Bool

    private var value: UInt64? { PersianNumber.parseAmount(input) }
    private var amount: MoneyAmount? { value.map { MoneyAmount(value: $0, isToman: isToman) } }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                Theme.background.ignoresSafeArea()
                list
                if let t = toast {
                    Text(t)
                        .font(.vazir(14, bold: true))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18).padding(.vertical, 9)
                        .background(Capsule().fill(Theme.mint))
                        .padding(.top, 6)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("تمام") { focused = false }
                }
            }
        }
        .tint(Theme.mint)
        .onChange(of: input) { _, newValue in
            let d = PersianNumber.detectUnit(newValue)
            if d != detected {
                detected = d
                if let d { isToman = (d == .toman) }
            }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { saveToHistory() }
        }
        .alert("صدای فارسی نصب نیست", isPresented: $speaker.showVoiceNotice) {
            Button("باشه", role: .cancel) {}
        } message: {
            Text("برای خواندن بهتر، از تنظیمات › دسترس‌پذیری › محتوای گفتاری › صداها، صدای فارسی را (اگر موجود است) دانلود کنید. فعلاً با صدای عربی خوانده می‌شود.")
        }
    }

    private var list: some View {
        List {
            mainCard.plainRow()

            if let a = amount {
                ResultCard(title: "تومان", figure: a.tomanFigure, unit: "تومان",
                           words: a.tomanWords, short: a.tomanShort, speakID: "toman",
                           speaker: speaker, onCopy: copy)
                    .plainRow()
                ResultCard(title: "ریال", figure: a.rialFigure, unit: "ریال",
                           words: a.rialWords, short: a.rialShort, speakID: "rial",
                           speaker: speaker, onCopy: copy)
                    .plainRow()
                chequeCard(a).plainRow()
                shareRow(a).plainRow()
            }

            if !history.items.isEmpty {
                historyHeader.plainRow()
                ForEach(history.items) { item in
                    historyRow(item)
                        .plainRow()
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                withAnimation { history.delete(item) }
                            } label: {
                                Label("حذف", systemImage: "trash")
                            }
                        }
                }
            }

            footer.plainRow()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: Main card (header + input + unit + chips)

    private var mainCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image("ReceiptGlyph")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.darkGreen))
                VStack(alignment: .leading, spacing: 2) {
                    Text("پول‌نویس")
                        .font(.vazir(24, bold: true, relativeTo: .title))
                        .foregroundStyle(.white)
                    Text("تبدیل عدد به تومان و ریال — رقمی و با حروف")
                        .font(.vazir(13, relativeTo: .subheadline))
                        .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
            }

            DashedDivider()

            Text("عدد رو بنویس (رقمی یا با حروف فارسی)")
                .font(.vazir(14, bold: true))
                .foregroundStyle(.white.opacity(0.85))

            ZStack(alignment: .topLeading) {
                TextField("مثلاً بیست و پنج میلیون و پانصد هزار تومان", text: $input, axis: .vertical)
                    .font(.vazir(19, relativeTo: .title3))
                    .foregroundStyle(.white)
                    .lineLimit(2...5)
                    .focused($focused)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                    .padding(.trailing, input.isEmpty ? 0 : 26)
                    .frame(minHeight: 84, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.field))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(focused ? Theme.mint.opacity(0.7) : Theme.border, lineWidth: 1))
                if !input.isEmpty {
                    HStack {
                        Spacer()
                        Button {
                            input = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(Theme.secondary)
                        }
                        .accessibilityLabel("پاک کردن")
                        .padding(10)
                    }
                }
            }

            chips

            HStack(spacing: 10) {
                unitSegment
                Spacer(minLength: 6)
                if let d = detected {
                    Text("شناسایی‌شده از متن: \(d == .toman ? "تومان" : "ریال")")
                        .font(.vazir(13, bold: true))
                        .foregroundStyle(Theme.mint)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Capsule().fill(Theme.mint.opacity(0.14)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            if !input.isEmpty && value == nil {
                Text("عددی در متن پیدا نشد.")
                    .font(.vazir(13))
                    .foregroundStyle(.orange)
            }
        }
        .cardStyle(padding: 18)
    }

    private var unitSegment: some View {
        HStack(spacing: 4) {
            segmentButton("تومان", selected: isToman) { isToman = true }
            segmentButton("ریال", selected: !isToman) { isToman = false }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.field))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }

    private func segmentButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) { action() }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(title)
                .font(.vazir(16, bold: true))
                .foregroundStyle(selected ? Color.black.opacity(0.85) : .white.opacity(0.8))
                .frame(width: 70, height: 38)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? Theme.mint : .clear))
        }
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("+ هزار") { multiply(by: 1_000) }
                chip("+ میلیون") { multiply(by: 1_000_000) }
                chip("+ میلیارد") { multiply(by: 1_000_000_000) }
                chip("×۱۰") { multiply(by: 10) }
                chip("÷۱۰") { divideByTen() }
                chip("چسباندن", systemImage: "doc.on.clipboard") {
                    if let s = UIPasteboard.general.string { input = s }
                }
            }
            .padding(.vertical, 1)
        }
    }

    private func chip(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let systemImage { Image(systemName: systemImage).font(.system(size: 12)) }
                Text(title).font(.vazir(13, bold: true))
            }
            .foregroundStyle(.white.opacity(0.88))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(Theme.field))
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))
        }
    }

    // MARK: Extras

    private func chequeCard(_ a: MoneyAmount) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("متن چک", systemImage: "signature")
                    .font(.vazir(14, bold: true))
                    .foregroundStyle(Theme.secondary)
                Spacer()
                CopyButton { copy(a.chequeText) }
            }
            Text(a.chequeText)
                .font(.vazir(17, bold: true))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Text("چک‌ها در ایران به ریال نوشته می‌شوند.")
                .font(.vazir(11))
                .foregroundStyle(Theme.secondary)
        }
        .cardStyle()
    }

    private func shareRow(_ a: MoneyAmount) -> some View {
        ShareLink(item: a.shareText) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up")
                Text("اشتراک‌گذاری تومان و ریال")
                    .font(.vazir(15, bold: true))
            }
            .foregroundStyle(Theme.mint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.mint.opacity(0.12)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.mint.opacity(0.35), lineWidth: 1))
        }
        .simultaneousGesture(TapGesture().onEnded { saveToHistory() })
    }

    private var historyHeader: some View {
        HStack {
            Text("اخیر")
                .font(.vazir(15, bold: true))
                .foregroundStyle(.white.opacity(0.85))
            Spacer()
            Button("پاک کردن همه") { withAnimation { history.clear() } }
                .font(.vazir(12))
                .foregroundStyle(Theme.secondary)
        }
        .padding(.top, 8)
    }

    private func historyRow(_ item: HistoryItem) -> some View {
        let a = MoneyAmount(value: item.isToman ? item.rial / 10 : item.rial, isToman: item.isToman)
        return Button {
            input = item.text
            isToman = item.isToman
            focused = false
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(Theme.mint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(a.tomanFigure) تومان")
                        .font(.vazir(15, bold: true))
                        .foregroundStyle(.white)
                    Text(item.text)
                        .font(.vazir(12))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.left")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
            }
            .cardStyle(padding: 12)
        }
    }

    private var footer: some View {
        Text("تشخیص متن فارسی حدسیه؛ همیشه عدد نمایش داده‌شده رو قبل از استفاده چک کن. برای حذف از «اخیر»، ردیف را به کنار بکشید.")
            .font(.vazir(12))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 6)
            .padding(.bottom, 24)
    }

    // MARK: Actions

    private func unitWord() -> String {
        guard let d = detected else { return "" }
        return d == .toman ? " تومان" : " ریال"
    }

    private func multiply(by factor: UInt64) {
        let v = value ?? 0
        let base = v == 0 ? 1 : v
        let (r, overflow) = base.multipliedReportingOverflow(by: factor)
        let capped = (overflow || r > 999_999_999_999_999) ? 999_999_999_999_999 : r
        input = PersianNumber.grouped(capped) + unitWord()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func divideByTen() {
        guard let v = value else { return }
        input = PersianNumber.grouped(v / 10) + unitWord()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func saveToHistory() {
        guard let v = value else { return }
        let a = MoneyAmount(value: v, isToman: isToman)
        history.add(text: input, rial: a.rial, isToman: isToman)
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        saveToHistory()
        withAnimation(.spring(duration: 0.3)) { toast = "کپی شد" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            withAnimation(.easeOut(duration: 0.3)) { toast = nil }
        }
    }
}

// MARK: - Components

struct CopyButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text("کپی")
                .font(.vazir(14, bold: true))
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.field))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
        }
        .accessibilityLabel("کپی")
    }
}

struct ResultCard: View {
    let title: String
    let figure: String
    let unit: String
    let words: String
    let short: String
    let speakID: String
    @ObservedObject var speaker: Speaker
    let onCopy: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.vazir(15, bold: true))
                    .foregroundStyle(Theme.secondary)
                Spacer()
                Button {
                    speaker.toggle(words, id: speakID)
                } label: {
                    Image(systemName: speaker.speakingID == speakID ? "stop.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.mint)
                        .frame(width: 34, height: 32)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.field))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.border, lineWidth: 1))
                }
                .accessibilityLabel(speaker.speakingID == speakID ? "توقف" : "خواندن با صدا")
                CopyButton { onCopy("\(figure) \(unit)") }
            }

            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text(figure)
                    .font(.system(size: 34, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                    .environment(\.layoutDirection, .leftToRight)
                Text(unit)
                    .font(.vazir(15))
                    .foregroundStyle(Theme.secondary)
            }

            HStack(alignment: .top, spacing: 8) {
                Text(words)
                    .font(.vazir(16))
                    .foregroundStyle(.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
                Button { onCopy(words) } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }
                .accessibilityLabel("کپی حروف")
            }

            HStack(spacing: 8) {
                Text(short)
                    .font(.vazir(13, bold: true))
                    .foregroundStyle(Theme.mint)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(Theme.mint.opacity(0.12)))
                Spacer(minLength: 0)
                Button { onCopy(short) } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.secondary)
                }
                .accessibilityLabel("کپی شکل کوتاه")
            }
        }
        .cardStyle()
    }
}
