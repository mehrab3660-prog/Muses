import Foundation

// MARK: - App configuration
enum AppConfig {
    /// Live deals feed (regenerated daily from Digikala by scripts/update_deals.py).
    static let dealsFeedURL = URL(string: "https://raw.githubusercontent.com/mehrab3660-prog/Muses/main/deals.json")!

    /// Optional affiliate / tracking query string appended to every store link,
    /// written exactly as the store's affiliate program gives it, in the form "key=value"
    /// (several pairs joined with "&"). Empty = links are opened unchanged.
    static let affiliateTag: String = ""
}

// MARK: - Category
enum DealCategory: String, CaseIterable, Identifiable, Codable {
    case all = "همه"
    case general = "عمومی"
    case digital = "موبایل و دیجیتال"
    case homeAppliance = "لوازم خانگی و برقی"
    case fashion = "پوشاک"
    case supermarket = "سوپرمارکتی"
    case beauty = "آرایشی و بهداشتی"
    case gold = "طلا و زیورآلات"

    var id: String { rawValue }

    /// Key used in deals.json ("digital", "homeAppliance", …); the Persian raw value is accepted too.
    static func from(key: String) -> DealCategory {
        switch key {
        case "general": return .general
        case "digital": return .digital
        case "homeAppliance": return .homeAppliance
        case "fashion": return .fashion
        case "supermarket": return .supermarket
        case "beauty": return .beauty
        case "gold": return .gold
        default: return DealCategory(rawValue: key) ?? .general
        }
    }

    var icon: String {
        switch self {
        case .all: return "square.grid.2x2.fill"
        case .general: return "tag.fill"
        case .digital: return "iphone"
        case .homeAppliance: return "refrigerator.fill"
        case .fashion: return "tshirt.fill"
        case .supermarket: return "cart.fill"
        case .beauty: return "sparkles"
        case .gold: return "crown.fill"
        }
    }
}

// MARK: - Sort
enum DealSort: String, CaseIterable, Identifiable {
    case discount = "بیشترین تخفیف"
    case priceLow = "ارزان‌ترین"
    case endingSoon = "زودتر تمام می‌شود"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .discount: return "percent"
        case .priceLow: return "arrow.down.circle"
        case .endingSoon: return "hourglass"
        }
    }
}

// MARK: - Store
struct Store: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let url: String
    let colorHex: String

    static let all: [Store] = [
        Store(id: "digikala", name: "دیجی‌کالا", url: "https://www.digikala.com", colorHex: "#EF4056"),
        Store(id: "snappmarket", name: "اسنپ‌مارکت", url: "https://snapp.market", colorHex: "#FF00A8"),
        Store(id: "snappshop", name: "اسنپ‌شاپ", url: "https://shop.snapp.ir", colorHex: "#FF6B00"),
        Store(id: "basalam", name: "باسلام", url: "https://basalam.com", colorHex: "#00A693"),
        Store(id: "okala", name: "اکالا", url: "https://okala.com", colorHex: "#00B140"),
        Store(id: "khanumi", name: "خانومی", url: "https://www.khanumi.com", colorHex: "#C2185B"),
        Store(id: "technolife", name: "تکنولایف", url: "https://www.technolife.ir", colorHex: "#2563EB"),
        Store(id: "entekhab", name: "انتخاب سنتر", url: "https://www.entekhabcenter.com", colorHex: "#7C3AED"),
        Store(id: "snowa", name: "اسنوا", url: "https://www.snowa.ir", colorHex: "#0EA5E9"),
        Store(id: "daewoo", name: "دوو", url: "https://www.daewoo.ir", colorHex: "#DC2626")
    ]

    static func name(for id: String) -> String {
        all.first { $0.id == id }?.name ?? id
    }
}

// MARK: - Feed (deals.json)
struct DealsFeed: Decodable {
    let updatedAt: String?
    let source: String?
    let deals: [Deal]
}

// MARK: - Deal
struct Deal: Identifiable, Hashable, Decodable {
    let id: String
    let title: String
    let storeId: String
    let category: DealCategory
    let oldPrice: Int          // Toman
    let newPrice: Int          // Toman
    let code: String?
    let expiryDays: Int
    let expiry: Date?
    let url: String
    var imageURL: String? = nil
    let isFeatured: Bool
    /// true for the built-in sample deals (illustrative, not live prices)
    var isSample: Bool = false

    init(id: String, title: String, storeId: String, category: DealCategory,
         oldPrice: Int, newPrice: Int, code: String?, expiryDays: Int, expiry: Date? = nil,
         url: String, imageURL: String? = nil, isFeatured: Bool, isSample: Bool = false) {
        self.id = id; self.title = title; self.storeId = storeId; self.category = category
        self.oldPrice = oldPrice; self.newPrice = newPrice; self.code = code
        self.expiryDays = expiryDays; self.expiry = expiry; self.url = url
        self.imageURL = imageURL; self.isFeatured = isFeatured; self.isSample = isSample
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, storeId, category, oldPrice, newPrice, code, expiryDays, expiry, url, imageURL, isFeatured, isSample
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        url = try c.decode(String.self, forKey: .url)
        id = (try? c.decode(String.self, forKey: .id)) ?? url
        storeId = (try? c.decode(String.self, forKey: .storeId)) ?? "digikala"
        category = DealCategory.from(key: (try? c.decode(String.self, forKey: .category)) ?? "general")
        oldPrice = (try? c.decode(Int.self, forKey: .oldPrice)) ?? 0
        newPrice = (try? c.decode(Int.self, forKey: .newPrice)) ?? 0
        let rawCode = try? c.decodeIfPresent(String.self, forKey: .code)
        code = (rawCode?.isEmpty ?? true) ? nil : rawCode
        expiryDays = (try? c.decode(Int.self, forKey: .expiryDays)) ?? 1
        if let s = try? c.decodeIfPresent(String.self, forKey: .expiry) {
            expiry = ISO8601DateFormatter().date(from: s)
        } else {
            expiry = nil
        }
        imageURL = try? c.decodeIfPresent(String.self, forKey: .imageURL)
        isFeatured = (try? c.decode(Bool.self, forKey: .isFeatured)) ?? false
        isSample = (try? c.decode(Bool.self, forKey: .isSample)) ?? false
    }

    var storeName: String { Store.name(for: storeId) }

    /// The product page the card opens (with the optional affiliate tag appended).
    var productURL: URL? {
        var s = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        if !s.hasPrefix("http://") && !s.hasPrefix("https://") { s = "https://" + s }
        let tag = AppConfig.affiliateTag.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tag.isEmpty {
            s += (s.contains("?") ? "&" : "?") + tag
        }
        if let u = URL(string: s) { return u }
        return s.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap { URL(string: $0) }
    }
    var productImageURL: URL? { imageURL.flatMap { URL(string: $0) } }

    var discountPercent: Int {
        guard oldPrice > 0, newPrice < oldPrice else { return 0 }
        return Int(round(Double(oldPrice - newPrice) / Double(oldPrice) * 100))
    }

    /// When the offer ends (exact time if the feed gives it, otherwise end of the Nth day).
    var endDate: Date {
        if let expiry { return expiry }
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: expiryDays, to: Date()) ?? Date()
        return cal.date(bySettingHour: 23, minute: 59, second: 0, of: day) ?? day
    }

    var isExpired: Bool { endDate < Date() }

    var timeLeftText: String {
        let secs = Int(endDate.timeIntervalSinceNow)
        if secs <= 0 { return "ممکن است تمام شده باشد" }
        let days = secs / 86400
        if days >= 1 { return "\(Deal.faNumber(days)) روز مانده" }
        let h = secs / 3600, m = (secs % 3600) / 60
        if h >= 1 { return "\(Deal.faNumber(h)) ساعت مانده" }
        return "\(Deal.faNumber(max(m, 1))) دقیقه مانده"
    }

    static func faNumber(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "fa_IR")
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    func priceText(_ price: Int) -> String {
        Deal.faNumber(price) + " تومان"
    }

    /// Text shared through the share sheet.
    var shareText: String {
        "\(title)\n\(discountPercent)٪ تخفیف در \(storeName): \(priceText(newPrice)) (قبلاً \(priceText(oldPrice)))"
    }
}

// MARK: - Custom site added by the user ("سایت‌های من")
struct CustomSite: Identifiable, Hashable, Codable {
    let id: UUID
    var name: String
    var url: String

    init(id: UUID = UUID(), name: String, url: String) {
        self.id = id
        self.name = name
        self.url = url
    }

    var displayURL: URL? {
        var s = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.hasPrefix("http://") && !s.hasPrefix("https://") { s = "https://" + s }
        return URL(string: s)
    }
}
