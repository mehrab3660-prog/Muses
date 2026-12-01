import Foundation
import Combine
import UserNotifications

// MARK: - Local notifications (no push / APNs)
enum NotificationManager {
    static let dailyReminderId = "takhfifyab.daily-reminder"

    @discardableResult
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func notifyNewDeals(count: Int, sample: String?) {
        let content = UNMutableNotificationContent()
        content.title = "تخفیف جدید رسید"
        let n = Deal.faNumber(count)
        content.body = sample.map { "\(n) تخفیف تازه — از جمله: \($0)" } ?? "\(n) تخفیف تازه در تخفیف‌یاب"
        content.sound = .default
        let req = UNNotificationRequest(identifier: "takhfifyab.new-\(UUID().uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    static func setDailyReminder(_ enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [dailyReminderId])
        guard enabled else { return }
        let content = UNMutableNotificationContent()
        content.title = "تخفیف‌یاب"
        content.body = "تخفیف‌های امروز را دیدی؟ یه سر بزن 🔥"
        content.sound = .default
        var comps = DateComponents()
        comps.hour = 20
        comps.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        center.add(UNNotificationRequest(identifier: dailyReminderId, content: content, trigger: trigger))
    }
}

@MainActor
final class DealStore: ObservableObject {
    @Published var deals: [Deal] = []
    @Published var favoriteIds: Set<String> = []
    @Published var customSites: [CustomSite] = []
    @Published var watchKeywords: [String] = []
    @Published var searchText: String = ""
    @Published var selectedCategory: DealCategory = .all
    @Published var selectedStoreId: String = "all"
    @Published var minDiscount: Int = 0
    @Published var showFavoritesOnly: Bool = false
    @Published var sortOption: DealSort = .discount
    @Published var lastUpdated: Date? = nil
    @Published var isRefreshing: Bool = false
    @Published var justRefreshed: Bool = false
    @Published var isOffline: Bool = false
    @Published var notifyNewDeals: Bool {
        didSet { UserDefaults.standard.set(notifyNewDeals, forKey: notifyKey) }
    }
    @Published var dailyReminder: Bool {
        didSet {
            UserDefaults.standard.set(dailyReminder, forKey: reminderKey)
            NotificationManager.setDailyReminder(dailyReminder)
        }
    }

    private var remoteDeals: [Deal] = []
    private var userDeals: [Deal] = []

    private let favoritesKey = "takhfifyab.favorites.v2"
    private let sitesKey = "takhfifyab.customSites"
    private let watchKey = "takhfifyab.watchKeywords"
    private let seenKey = "takhfifyab.seenDealIds"
    private let notifyKey = "takhfifyab.notifyNewDeals"
    private let reminderKey = "takhfifyab.dailyReminder"
    private let updatedKey = "takhfifyab.lastUpdated"

    private var cacheURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("deals_cache.json")
    }

    var refreshText: String {
        guard let lastUpdated else { return isOffline ? "آفلاین" : "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "fa_IR")
        f.dateFormat = "HH:mm"
        return (isOffline ? "آفلاین · " : "") + "به‌روزرسانی: " + f.string(from: lastUpdated)
    }

    init() {
        notifyNewDeals = UserDefaults.standard.object(forKey: "takhfifyab.notifyNewDeals") as? Bool ?? true
        dailyReminder = UserDefaults.standard.bool(forKey: "takhfifyab.dailyReminder")
        loadPersisted()
        if let data = try? Data(contentsOf: cacheURL),
           let feed = try? JSONDecoder().decode(DealsFeed.self, from: data), !feed.deals.isEmpty {
            remoteDeals = feed.deals
            lastUpdated = UserDefaults.standard.object(forKey: updatedKey) as? Date
        } else {
            remoteDeals = Self.sampleDeals
        }
        rebuild()
    }

    private func rebuild() { deals = userDeals + remoteDeals }

    /// Fetch deals.json (launch, pull-to-refresh, refresh button). Falls back to the
    /// on-disk cache, then to the built-in samples, when offline.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        justRefreshed = false
        defer { isRefreshing = false }
        var req = URLRequest(url: AppConfig.dealsFeedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let feed = try JSONDecoder().decode(DealsFeed.self, from: data)
            guard !feed.deals.isEmpty else { throw URLError(.cannotParseResponse) }
            try? data.write(to: cacheURL, options: .atomic)
            handleNewDeals(feed.deals)
            remoteDeals = feed.deals
            lastUpdated = Date()
            UserDefaults.standard.set(lastUpdated, forKey: updatedKey)
            isOffline = false
            justRefreshed = true
        } catch {
            isOffline = true
        }
        rebuild()
    }

    private func handleNewDeals(_ fresh: [Deal]) {
        let stored = Set(UserDefaults.standard.stringArray(forKey: seenKey) ?? [])
        let newOnes = fresh.filter { !stored.contains($0.id) }
        if !stored.isEmpty, !newOnes.isEmpty, notifyNewDeals {
            NotificationManager.notifyNewDeals(count: newOnes.count, sample: newOnes.first?.title)
        }
        // keep the seen-set bounded
        let all = Array(stored.union(fresh.map(\.id)).suffix(2000))
        UserDefaults.standard.set(all, forKey: seenKey)
    }

    // MARK: - Persistence (UserDefaults)
    private func loadPersisted() {
        if let ids = UserDefaults.standard.stringArray(forKey: favoritesKey) {
            favoriteIds = Set(ids)
        }
        if let data = UserDefaults.standard.data(forKey: sitesKey),
           let sites = try? JSONDecoder().decode([CustomSite].self, from: data) {
            customSites = sites
        }
        if let data = UserDefaults.standard.data(forKey: watchKey),
           let words = try? JSONDecoder().decode([String].self, from: data) {
            watchKeywords = words
        }
    }

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favoriteIds), forKey: favoritesKey)
    }

    private func saveSites() {
        if let data = try? JSONEncoder().encode(customSites) {
            UserDefaults.standard.set(data, forKey: sitesKey)
        }
    }

    private func saveWatch() {
        if let data = try? JSONEncoder().encode(watchKeywords) {
            UserDefaults.standard.set(data, forKey: watchKey)
        }
    }

    // MARK: - Favorites
    func toggleFavorite(_ deal: Deal) {
        if favoriteIds.contains(deal.id) { favoriteIds.remove(deal.id) }
        else { favoriteIds.insert(deal.id) }
        saveFavorites()
    }

    func isFavorite(_ deal: Deal) -> Bool { favoriteIds.contains(deal.id) }
    var favoriteDeals: [Deal] { deals.filter { favoriteIds.contains($0.id) } }

    // MARK: - Custom sites ("سایت‌های من")
    func addCustomSite(name: String, url: String) {
        let site = CustomSite(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                              url: url.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !site.name.isEmpty, !site.url.isEmpty else { return }
        customSites.append(site)
        saveSites()
    }

    func deleteCustomSite(at offsets: IndexSet) {
        customSites.remove(atOffsets: offsets)
        saveSites()
    }

    func deleteCustomSite(_ site: CustomSite) {
        customSites.removeAll { $0.id == site.id }
        saveSites()
    }

    // MARK: - Watch keywords
    func addWatchKeyword(_ word: String) {
        let w = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !w.isEmpty, !watchKeywords.contains(w) else { return }
        watchKeywords.append(w)
        saveWatch()
    }

    func removeWatchKeyword(_ word: String) {
        watchKeywords.removeAll { $0 == word }
        saveWatch()
    }

    // MARK: - Manual deal
    func addDeal(title: String, storeId: String, category: DealCategory,
                 oldPrice: Int, newPrice: Int, code: String?, url: String) {
        let deal = Deal(id: "user-" + UUID().uuidString, title: title, storeId: storeId, category: category,
                        oldPrice: oldPrice, newPrice: newPrice,
                        code: code?.isEmpty == true ? nil : code,
                        expiryDays: 3, url: url.isEmpty ? "https://www.digikala.com/search/?q=" + (title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "") : url,
                        isFeatured: false)
        userDeals.insert(deal, at: 0)
        rebuild()
    }

    // MARK: - Filtering & sorting
    func sorted(_ list: [Deal]) -> [Deal] {
        switch sortOption {
        case .discount:
            return list.sorted { $0.discountPercent > $1.discountPercent }
        case .priceLow:
            return list.sorted { $0.newPrice < $1.newPrice }
        case .endingSoon:
            return list.sorted { a, b in
                if a.isExpired != b.isExpired { return !a.isExpired }
                return a.endDate < b.endDate
            }
        }
    }

    var filteredDeals: [Deal] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = deals.filter { deal in
            if showFavoritesOnly && !favoriteIds.contains(deal.id) { return false }
            if selectedCategory != .all && deal.category != selectedCategory { return false }
            if selectedStoreId != "all" && deal.storeId != selectedStoreId { return false }
            if deal.discountPercent < minDiscount { return false }
            if !q.isEmpty {
                if !deal.title.localizedCaseInsensitiveContains(q)
                    && !deal.storeName.contains(q)
                    && !deal.category.rawValue.contains(q)
                    && !(deal.code?.localizedCaseInsensitiveContains(q) ?? false) {
                    return false
                }
            }
            return true
        }
        return sorted(list)
    }

    var featuredDeals: [Deal] { deals.filter { $0.isFeatured } }
    var dealOfTheDay: Deal? { deals.filter { !$0.isExpired }.max(by: { $0.discountPercent < $1.discountPercent }) }
    var watchedDeals: [Deal] {
        guard !watchKeywords.isEmpty else { return [] }
        return deals.filter { deal in watchKeywords.contains { deal.title.contains($0) } }
    }

    // MARK: - Built-in sample deals (illustrative; used only when offline with no cache)
    static let sampleDeals: [Deal] = [
        Deal(id: "sample-1", title: "گوشی موبایل سامسونگ Galaxy A55 ظرفیت ۲۵۶ گیگابایت", storeId: "digikala", category: .digital, oldPrice: 24900000, newPrice: 19900000, code: nil, expiryDays: 2, url: "https://www.digikala.com/search/?q=Galaxy%20A55", imageURL: "https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-2", title: "هدفون بی‌سیم انکر Soundcore Life P3", storeId: "digikala", category: .digital, oldPrice: 4200000, newPrice: 2890000, code: "ANKER30", expiryDays: 1, url: "https://www.digikala.com/search/?q=Soundcore%20Life%20P3", imageURL: "https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-3", title: "یخچال فریزر اسنوا ۲۷ فوت مدل S8-2275", storeId: "snowa", category: .homeAppliance, oldPrice: 68500000, newPrice: 54900000, code: nil, expiryDays: 4, url: "https://www.snowa.ir/search?q=%DB%8C%D8%AE%DA%86%D8%A7%D9%84%20%D9%81%D8%B1%DB%8C%D8%B2%D8%B1", imageURL: "https://images.unsplash.com/photo-1571175443880-49e1d25b2bc5?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-4", title: "تلویزیون ال‌ای‌دی دوو ۵۵ اینچ هوشمند 4K", storeId: "daewoo", category: .homeAppliance, oldPrice: 32500000, newPrice: 24900000, code: "DAEWOO10", expiryDays: 3, url: "https://www.daewoo.ir/search?q=%D8%AA%D9%84%D9%88%DB%8C%D8%B2%DB%8C%D9%88%D9%86%2055", imageURL: "https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-5", title: "ماشین لباسشویی اسنوا ۸ کیلوگرم مدل SWM-845", storeId: "technolife", category: .homeAppliance, oldPrice: 29800000, newPrice: 22900000, code: nil, expiryDays: 5, url: "https://www.technolife.ir/search?q=%D9%85%D8%A7%D8%B4%DB%8C%D9%86%20%D9%84%D8%A8%D8%A7%D8%B3%D8%B4%D9%88%DB%8C%DB%8C", imageURL: "https://images.unsplash.com/photo-1626806787461-102c1bfaaea1?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-6", title: "جاروبرقی دوو ۲۰۰۰ وات مدل DVC-2000", storeId: "entekhab", category: .homeAppliance, oldPrice: 8900000, newPrice: 6400000, code: nil, expiryDays: 2, url: "https://www.entekhabcenter.com/search?q=%D8%AC%D8%A7%D8%B1%D9%88%D8%A8%D8%B1%D9%82%DB%8C", imageURL: "https://images.unsplash.com/photo-1558317374-067fb5f30001?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-7", title: "سرخ‌کن بدون روغن فیلیپس ۴٫۱ لیتر", storeId: "technolife", category: .homeAppliance, oldPrice: 12500000, newPrice: 8900000, code: "TECH15", expiryDays: 6, url: "https://www.technolife.ir/search?q=%D8%B3%D8%B1%D8%AE%20%DA%A9%D9%86%20%D9%81%DB%8C%D9%84%DB%8C%D9%BE%D8%B3", imageURL: "https://images.unsplash.com/photo-1630384060421-cb20d0e0649d?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-8", title: "کفش رانینگ نایک Air Zoom مردانه", storeId: "digikala", category: .fashion, oldPrice: 6800000, newPrice: 4200000, code: nil, expiryDays: 3, url: "https://www.digikala.com/search/?q=Nike%20Air%20Zoom", imageURL: "https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-9", title: "کت تک مردانه بهاره", storeId: "basalam", category: .fashion, oldPrice: 2950000, newPrice: 1790000, code: "BSL40", expiryDays: 4, url: "https://basalam.com/search?q=%DA%A9%D8%AA%20%D9%85%D8%B1%D8%AF%D8%A7%D9%86%D9%87", imageURL: "https://images.unsplash.com/photo-1591047139829-d91aecb6caea?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-10", title: "ست ۳ تکه لباس بچگانه نخی", storeId: "snappshop", category: .fashion, oldPrice: 1450000, newPrice: 890000, code: nil, expiryDays: 2, url: "https://shop.snapp.ir/search?q=%D9%84%D8%A8%D8%A7%D8%B3%20%D8%A8%DA%86%DA%AF%D8%A7%D9%86%D9%87", imageURL: "https://images.unsplash.com/photo-1519238263530-99bdd11df2ea?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-11", title: "ساعت هوشمند شیائومی Watch S1", storeId: "digikala", category: .digital, oldPrice: 5900000, newPrice: 3900000, code: nil, expiryDays: 1, url: "https://www.digikala.com/search/?q=Xiaomi%20Watch%20S1", imageURL: "https://images.unsplash.com/photo-1546868871-7041f2a55e12?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-12", title: "لپ‌تاپ لنوو IdeaPad 1 پردازنده Ryzen 5", storeId: "technolife", category: .digital, oldPrice: 38900000, newPrice: 31900000, code: nil, expiryDays: 7, url: "https://www.technolife.ir/search?q=%D9%84%D9%BE%20%D8%AA%D8%A7%D9%BE%20%D9%84%D9%86%D9%88%D9%88%20IdeaPad", imageURL: "https://images.unsplash.com/photo-1496181133206-80ce9b88a853?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-13", title: "پاوربانک انکر ۲۰۰۰۰ میلی‌آمپر", storeId: "entekhab", category: .digital, oldPrice: 2450000, newPrice: 1690000, code: "POWER20", expiryDays: 3, url: "https://www.entekhabcenter.com/search?q=%D9%BE%D8%A7%D9%88%D8%B1%D8%A8%D8%A7%D9%86%DA%A9%20%D8%A7%D9%86%DA%A9%D8%B1", imageURL: "https://images.unsplash.com/photo-1609091839311-d5365f9ff1c5?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-14", title: "سبد خرید سوپرمارکتی هفته — تا ۳۰٪ تخفیف", storeId: "snappmarket", category: .supermarket, oldPrice: 1200000, newPrice: 840000, code: "MARKET30", expiryDays: 1, url: "https://snapp.market/search?q=%D8%AA%D8%AE%D9%81%DB%8C%D9%81", imageURL: "https://images.unsplash.com/photo-1542838132-92c53300491e?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-15", title: "برنج طارم هاشمی ۱۰ کیلویی", storeId: "okala", category: .supermarket, oldPrice: 1450000, newPrice: 1090000, code: nil, expiryDays: 2, url: "https://okala.com/search?q=%D8%A8%D8%B1%D9%86%D8%AC%20%D8%B7%D8%A7%D8%B1%D9%85", imageURL: "https://images.unsplash.com/photo-1586201375761-83865001e31c?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-16", title: "روغن آفتابگردان ۳ لیتری", storeId: "okala", category: .supermarket, oldPrice: 420000, newPrice: 299000, code: nil, expiryDays: 5, url: "https://okala.com/search?q=%D8%B1%D9%88%D8%BA%D9%86%20%D8%A2%D9%81%D8%AA%D8%A7%D8%A8%DA%AF%D8%B1%D8%AF%D8%A7%D9%86", imageURL: "https://images.unsplash.com/photo-1474979266404-7eaacbcd87c5?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-17", title: "کرم مرطوب‌کننده لاروش پوزای ۵۰ میل", storeId: "khanumi", category: .beauty, oldPrice: 1850000, newPrice: 1190000, code: "KHANUMI25", expiryDays: 3, url: "https://www.khanumi.com/search?q=La%20Roche%20Posay", imageURL: "https://images.unsplash.com/photo-1556228720-195a672e8a03?w=600&q=80&auto=format&fit=crop", isFeatured: true, isSample: true),
        Deal(id: "sample-18", title: "سرم ویتامین C گارنیر ۳۰ میل", storeId: "khanumi", category: .beauty, oldPrice: 980000, newPrice: 590000, code: nil, expiryDays: 2, url: "https://www.khanumi.com/search?q=Garnier%20Vitamin%20C", imageURL: "https://images.unsplash.com/photo-1617897903246-719242758050?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-19", title: "عطر ادکلن لانکوم La Vie Est Belle", storeId: "khanumi", category: .beauty, oldPrice: 7900000, newPrice: 5490000, code: nil, expiryDays: 6, url: "https://www.khanumi.com/search?q=Lancome%20La%20Vie%20Est%20Belle", imageURL: "https://images.unsplash.com/photo-1541643600914-78b084683601?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-20", title: "گردنبند طلا ۱۸ عیار با آویز قلب", storeId: "digikala", category: .gold, oldPrice: 18500000, newPrice: 14900000, code: nil, expiryDays: 4, url: "https://www.digikala.com/search/?q=%DA%AF%D8%B1%D8%AF%D9%86%D8%A8%D9%86%D8%AF%20%D8%B7%D9%84%D8%A7", imageURL: "https://images.unsplash.com/photo-1515562141207-7a88fb7ce338?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-21", title: "مایکروویو دوو ۲۸ لیتر", storeId: "daewoo", category: .homeAppliance, oldPrice: 11500000, newPrice: 8900000, code: nil, expiryDays: 3, url: "https://www.daewoo.ir/search?q=%D9%85%D8%A7%DB%8C%DA%A9%D8%B1%D9%88%D9%88%DB%8C%D9%88", imageURL: "https://images.unsplash.com/photo-1556911220-bff31c812dba?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-22", title: "قهوه‌ساز نسپرسو مدل Essenza Mini", storeId: "snowa", category: .homeAppliance, oldPrice: 9800000, newPrice: 7200000, code: "SNOWA15", expiryDays: 5, url: "https://www.snowa.ir/search?q=%D9%82%D9%87%D9%88%D9%87%20%D8%B3%D8%A7%D8%B2", imageURL: "https://images.unsplash.com/photo-1511920170033-f8396924c348?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-23", title: "اسپیکر بلوتوثی JBL Flip 6", storeId: "digikala", category: .digital, oldPrice: 6900000, newPrice: 4900000, code: nil, expiryDays: 2, url: "https://www.digikala.com/search/?q=JBL%20Flip%206", imageURL: "https://images.unsplash.com/photo-1608043152269-423dbba4e7e1?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true),
        Deal(id: "sample-24", title: "پک ۶ عددی شامپو و نرم‌کننده", storeId: "snappmarket", category: .supermarket, oldPrice: 890000, newPrice: 540000, code: "SNAPP20", expiryDays: 1, url: "https://snapp.market/search?q=%D8%B4%D8%A7%D9%85%D9%BE%D9%88", imageURL: "https://images.unsplash.com/photo-1526947425960-945c6e72858f?w=600&q=80&auto=format&fit=crop", isFeatured: false, isSample: true)
    ]
}