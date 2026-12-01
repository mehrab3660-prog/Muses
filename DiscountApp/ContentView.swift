import SwiftUI
import UIKit

// MARK: - Theme (matches the coral → orange price-tag app icon)
enum Theme {
    static let coral = Color(red: 1.0, green: 90.0 / 255.0, blue: 78.0 / 255.0)      // #FF5A4E
    static let orange = Color(red: 1.0, green: 138.0 / 255.0, blue: 42.0 / 255.0)    // #FF8A2A
    static let gradient = LinearGradient(colors: [coral, orange], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let softGradient = LinearGradient(colors: [coral.opacity(0.16), orange.opacity(0.10), Color.clear],
                                             startPoint: .topLeading, endPoint: .bottomTrailing)
    static let priceGreen = Color(red: 0.10, green: 0.62, blue: 0.36)
}

// MARK: - Vazirmatn font (bundled, OFL)
extension Font {
    static func vz(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(bold ? "Vazirmatn-Bold" : "Vazirmatn-Regular", size: size, relativeTo: style)
    }
    static let vzLargeTitle = vz(32, bold: true, relativeTo: .largeTitle)
    static let vzTitle3 = vz(20, bold: true, relativeTo: .title3)
    static let vzHeadline = vz(16, bold: true, relativeTo: .headline)
    static let vzBody = vz(16, relativeTo: .body)
    static let vzSubheadline = vz(14, relativeTo: .subheadline)
    static let vzSubheadlineBold = vz(14, bold: true, relativeTo: .subheadline)
    static let vzCaption = vz(12, relativeTo: .caption)
    static let vzCaptionBold = vz(12, bold: true, relativeTo: .caption)
    static let vzCaption2 = vz(11, relativeTo: .caption2)
}

// MARK: - Helpers
struct GradientBackground: View {
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            Theme.softGradient
        }
        .ignoresSafeArea()
    }
}

func timeUntilMidnight() -> String {
    let cal = Calendar.current
    let now = Date()
    guard let end = cal.date(bySettingHour: 23, minute: 59, second: 59, of: now) else { return "--:--:--" }
    let diff = Int(end.timeIntervalSince(now))
    let h = diff / 3600, m = (diff % 3600) / 60, s = diff % 60
    return String(format: "%02d:%02d:%02d", h, m, s)
}

// MARK: - Product image (photo, or large category icon as fallback)
struct ProductImageView: View {
    let deal: Deal
    var body: some View {
        ZStack {
            Theme.gradient.opacity(0.85)
            Color.white.opacity(0.55)
            if let url = deal.productImageURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit().padding(10)
                    case .failure:
                        Image(systemName: deal.category.icon).font(.system(size: 64)).foregroundColor(Theme.coral.opacity(0.9))
                    case .empty:
                        ProgressView().tint(Theme.coral)
                    @unknown default:
                        Image(systemName: deal.category.icon).font(.system(size: 64)).foregroundColor(Theme.coral.opacity(0.9))
                    }
                }
            } else {
                Image(systemName: deal.category.icon).font(.system(size: 64)).foregroundColor(Theme.coral.opacity(0.9))
            }
            VStack {
                Spacer()
                HStack {
                    Text(deal.storeName).font(.vzCaptionBold).padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Color.black.opacity(0.55)).foregroundColor(.white).clipShape(Capsule())
                    if deal.isSample {
                        Text("نمونه").font(.vzCaptionBold).padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.gray.opacity(0.8)).foregroundColor(.white).clipShape(Capsule())
                    }
                    Spacer()
                }.padding(8)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Deal card
struct DealCardView: View {
    @EnvironmentObject var store: DealStore
    @Environment(\.openURL) private var openURL
    let deal: Deal
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProductImageView(deal: deal)
            HStack(spacing: 8) {
                Text("\(deal.discountPercent)٪ تخفیف")
                    .font(.vzCaptionBold)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Theme.gradient)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                Spacer()
                shareButton
                Button { store.toggleFavorite(deal) } label: {
                    Image(systemName: store.isFavorite(deal) ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundColor(Theme.coral)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.isFavorite(deal) ? "حذف از علاقه‌مندی‌ها" : "افزودن به علاقه‌مندی‌ها")
            }
            Text(deal.title)
                .font(.vzHeadline)
                .foregroundColor(.primary)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                Text(deal.priceText(deal.newPrice))
                    .font(.vzHeadline).foregroundColor(Theme.priceGreen)
                Text(deal.priceText(deal.oldPrice))
                    .font(.vzCaption)
                    .strikethrough()
                    .foregroundColor(.secondary)
                Spacer()
                Label(deal.timeLeftText, systemImage: "clock")
                    .font(.vzCaption).foregroundColor(deal.isExpired ? .secondary : Theme.orange)
            }
            HStack(spacing: 8) {
                if let code = deal.code {
                    Button { UIPasteboard.general.string = code; copied = true } label: {
                        Label(copied ? "کپی شد ✓" : "کد: \(code)", systemImage: "doc.on.doc")
                            .font(.vzCaptionBold)
                    }
                    .buttonStyle(.bordered)
                    .tint(Theme.coral)
                }
                Spacer()
                if let url = deal.productURL {
                    Link(destination: url) {
                        Label("خرید از \(deal.storeName)", systemImage: "bag.fill")
                            .font(.vzSubheadlineBold)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Theme.gradient)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 4)
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .onTapGesture {
            if let url = deal.productURL { openURL(url) }
        }
    }

    @ViewBuilder private var shareButton: some View {
        if let url = deal.productURL {
            ShareLink(item: url, subject: Text(deal.title), message: Text(deal.shareText)) {
                Image(systemName: "square.and.arrow.up").font(.title3).foregroundColor(Theme.coral)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("اشتراک‌گذاری")
        } else {
            ShareLink(item: deal.shareText) {
                Image(systemName: "square.and.arrow.up").font(.title3).foregroundColor(Theme.coral)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Home
struct HomeView: View {
    @EnvironmentObject var store: DealStore
    @State private var countdown = timeUntilMidnight()
    @State private var showAddDeal = false
    @State private var showWatch = false
    @State private var showSettings = false
    @State private var refreshMessage = false
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private func doRefresh() {
        Task {
            await store.refresh()
            refreshMessage = true
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            refreshMessage = false
        }
    }

    var body: some View {
        NavigationStack {
            ZStack { GradientBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        // Header
                        HStack(spacing: 12) {
                            Image(systemName: "tag.fill")
                                .font(.title2)
                                .foregroundColor(.white)
                                .frame(width: 48, height: 48)
                                .background(Theme.gradient)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("تخفیف‌یاب").font(.vzLargeTitle)
                                Text("همه تخفیف‌ها، یه جا — دیگه سایت‌به‌سایت نگرد")
                                    .font(.vzSubheadline).foregroundColor(.secondary)
                            }
                            Spacer()
                        }

                        // Search
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                            TextField("جستجو: گوشی، کرم، یخچال…", text: $store.searchText)
                                .font(.vzBody)
                                .submitLabel(.search)
                            if !store.searchText.isEmpty {
                                Button { store.searchText = "" } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                                }.buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                        // Refresh status
                        HStack(spacing: 8) {
                            if store.isRefreshing {
                                ProgressView().scaleEffect(0.8)
                                Text("در حال به‌روزرسانی…").font(.vzCaption).foregroundColor(.secondary)
                            } else if store.isOffline {
                                Label("اتصال برقرار نشد — آخرین تخفیف‌های ذخیره‌شده", systemImage: "wifi.slash")
                                    .font(.vzCaption).foregroundColor(.secondary)
                            } else if refreshMessage || store.justRefreshed {
                                Label("به‌روز شد ✓", systemImage: "checkmark.circle.fill")
                                    .font(.vzCaptionBold).foregroundColor(Theme.priceGreen)
                            }
                            Spacer()
                            Text(store.refreshText).font(.vzCaption).foregroundColor(.secondary)
                            Button(action: doRefresh) {
                                Label("به‌روزرسانی", systemImage: "arrow.clockwise").font(.vzCaptionBold)
                            }
                            .buttonStyle(.bordered)
                            .tint(Theme.coral)
                            .disabled(store.isRefreshing)
                        }

                        // Hero — Deal of the day
                        if let hero = store.dealOfTheDay, store.searchText.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("🔥 تخفیف روز").font(.vzHeadline)
                                    Spacer()
                                    Label(countdown, systemImage: "timer")
                                        .font(.vzCaptionBold).monospacedDigit()
                                        .padding(6).background(Color.black.opacity(0.2)).clipShape(Capsule())
                                }
                                Text("\(hero.discountPercent)٪ تخفیف در \(hero.storeName) — \(hero.priceText(hero.newPrice))")
                                    .font(.vzSubheadlineBold)
                                DealCardView(deal: hero).foregroundColor(.primary)
                            }
                            .padding(16)
                            .background(Theme.gradient)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 26))
                        }

                        // Categories — circular icons
                        Text("دسته‌بندی").font(.vzHeadline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(DealCategory.allCases) { cat in
                                    Button { store.selectedCategory = cat } label: {
                                        VStack(spacing: 6) {
                                            Image(systemName: cat.icon)
                                                .font(.title3)
                                                .frame(width: 56, height: 56)
                                                .background(store.selectedCategory == cat ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.secondary.opacity(0.15)))
                                                .foregroundColor(store.selectedCategory == cat ? .white : .primary)
                                                .clipShape(Circle())
                                            Text(cat.rawValue).font(.vzCaption2).lineLimit(1)
                                        }
                                    }.buttonStyle(.plain)
                                }
                            }
                        }

                        // Sort
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(DealSort.allCases) { opt in
                                    Button { store.sortOption = opt } label: {
                                        Label(opt.rawValue, systemImage: opt.icon)
                                            .font(.vzCaptionBold)
                                            .padding(.horizontal, 12).padding(.vertical, 8)
                                            .background(store.sortOption == opt ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)))
                                            .foregroundColor(store.sortOption == opt ? .white : .primary)
                                            .clipShape(Capsule())
                                    }.buttonStyle(.plain)
                                }
                            }
                        }

                        // Filters: store + discount %
                        VStack(spacing: 10) {
                            HStack {
                                Text("فروشگاه").font(.vzSubheadline)
                                Spacer()
                                Picker("فروشگاه", selection: $store.selectedStoreId) {
                                    Text("همه فروشگاه‌ها").tag("all")
                                    ForEach(Store.all, id: \.id) { s in Text(s.name).tag(s.id) }
                                }.pickerStyle(.menu).tint(Theme.coral)
                            }
                            Picker("حداقل تخفیف", selection: $store.minDiscount) {
                                Text("همه").tag(0)
                                Text("۲۰٪+").tag(20)
                                Text("۳۰٪+").tag(30)
                                Text("۵۰٪+").tag(50)
                            }.pickerStyle(.segmented)
                            Toggle("فقط علاقه‌مندی‌ها", isOn: $store.showFavoritesOnly)
                                .font(.vzSubheadline)
                                .tint(Theme.coral)
                        }
                        .padding(12).background(Color(.secondarySystemGroupedBackground)).clipShape(RoundedRectangle(cornerRadius: 18))

                        // Featured horizontal
                        if !store.featuredDeals.isEmpty && store.searchText.isEmpty {
                            Text("پیشنهادهای ویژه").font(.vzHeadline)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(store.featuredDeals) { deal in
                                        DealCardView(deal: deal).frame(width: 300)
                                    }
                                }
                            }
                        }

                        // Watched
                        if !store.watchedDeals.isEmpty && store.searchText.isEmpty {
                            Text("دیده‌بان شما").font(.vzHeadline)
                            ForEach(store.watchedDeals) { deal in DealCardView(deal: deal) }
                        }

                        // All deals
                        Text("همه تخفیف‌ها (\(Deal.faNumber(store.filteredDeals.count)))").font(.vzHeadline)
                        if store.filteredDeals.isEmpty {
                            Text("تخفیفی پیدا نشد. جستجو یا فیلترها را تغییر بدهید.")
                                .font(.vzBody).foregroundColor(.secondary).padding()
                        }
                        LazyVStack(spacing: 14) {
                            ForEach(store.filteredDeals) { deal in DealCardView(deal: deal) }
                        }
                    }
                    .padding()
                }
                .refreshable { await store.refresh() }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showWatch = true } label: { Image(systemName: "bell.badge") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { showAddDeal = true } label: { Label("افزودن تخفیف", systemImage: "plus") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: doRefresh) { Label("به‌روزرسانی", systemImage: "arrow.clockwise") }
                        .disabled(store.isRefreshing)
                }
            }
            .onReceive(timer) { _ in countdown = timeUntilMidnight() }
            .sheet(isPresented: $showAddDeal) { AddDealView() }
            .sheet(isPresented: $showWatch) { WatchView() }
            .sheet(isPresented: $showSettings) { SettingsView() }
        }
    }
}

// MARK: - Settings (notifications)
struct SettingsView: View {
    @EnvironmentObject var store: DealStore
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("اعلان «تخفیف جدید رسید»", isOn: Binding(
                        get: { store.notifyNewDeals },
                        set: { v in
                            store.notifyNewDeals = v
                            if v { Task { await NotificationManager.requestPermission() } }
                        }))
                    Toggle("یادآور روزانه ساعت ۲۰:۰۰", isOn: Binding(
                        get: { store.dailyReminder },
                        set: { v in
                            Task {
                                if v { await NotificationManager.requestPermission() }
                                store.dailyReminder = v
                            }
                        }))
                } header: {
                    Text("اعلان‌ها").font(.vzCaption)
                } footer: {
                    Text("وقتی با به‌روزرسانی، تخفیف‌هایی بیاید که قبلاً ندیده‌اید، یک اعلان محلی دریافت می‌کنید.")
                        .font(.vzCaption)
                }
                .tint(Theme.coral)

                Section {
                    Text("تخفیف‌های زنده هر روز از «پیشنهادهای شگفت‌انگیز» دیجی‌کالا جمع‌آوری می‌شوند. قیمت‌ها به تومان است.")
                        .font(.vzSubheadline)
                    Text("فونت: وزیرمتن — Vazirmatn (SIL Open Font License)")
                        .font(.vzCaption).foregroundColor(.secondary)
                } header: {
                    Text("درباره").font(.vzCaption)
                }
            }
            .font(.vzBody)
            .navigationTitle("تنظیمات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } } }
        }
    }
}

// MARK: - Add deal form
struct AddDealView: View {
    @EnvironmentObject var store: DealStore
    @Environment(\.dismiss) var dismiss
    @State private var title = ""
    @State private var storeId = "digikala"
    @State private var category: DealCategory = .general
    @State private var oldPrice = ""
    @State private var newPrice = ""
    @State private var code = ""
    @State private var url = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("نام کالا / تخفیف", text: $title)
                Picker("فروشگاه", selection: $storeId) {
                    ForEach(Store.all, id: \.id) { s in Text(s.name).tag(s.id) }
                    ForEach(store.customSites) { s in Text(s.name).tag(s.name) }
                }
                Picker("دسته", selection: $category) {
                    ForEach(DealCategory.allCases.filter { $0 != .all }) { c in Text(c.rawValue).tag(c) }
                }
                TextField("قیمت قبل (تومان)", text: $oldPrice).keyboardType(.numberPad)
                TextField("قیمت بعد (تومان)", text: $newPrice).keyboardType(.numberPad)
                TextField("کد تخفیف (اختیاری)", text: $code)
                TextField("لینک", text: $url).keyboardType(.URL).autocapitalization(.none)
            }
            .navigationTitle("افزودن دستی تخفیف")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("ذخیره") {
                        store.addDeal(title: title, storeId: storeId, category: category,
                                      oldPrice: Int(oldPrice) ?? 0, newPrice: Int(newPrice) ?? 0,
                                      code: code, url: url)
                        dismiss()
                    }.disabled(title.isEmpty)
                }
            }
        }
    }
}

// MARK: - Watch keywords
struct WatchView: View {
    @EnvironmentObject var store: DealStore
    @Environment(\.dismiss) var dismiss
    @State private var word = ""

    var body: some View {
        NavigationStack {
            List {
                Section("کلیدواژه دیده‌بان — مثل گوشی، کرم") {
                    HStack {
                        TextField("مثلاً آیفون", text: $word)
                        Button("افزودن") { store.addWatchKeyword(word); word = "" }
                    }
                    ForEach(store.watchKeywords, id: \.self) { w in
                        HStack { Text(w); Spacer(); Button { store.removeWatchKeyword(w) } label: { Image(systemName: "trash") } }
                    }
                }
                Section("تخفیف‌های دیده‌بان") {
                    if store.watchedDeals.isEmpty { Text("هنوز موردی نیست.") }
                    ForEach(store.watchedDeals) { deal in Text(deal.title) }
                }
            }
            .navigationTitle("دیده‌بان کلیدواژه")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("بستن") { dismiss() } } }
        }
    }
}

// MARK: - Favorites
struct FavoritesView: View {
    @EnvironmentObject var store: DealStore
    var body: some View {
        NavigationStack {
            ZStack { GradientBackground()
                ScrollView {
                    VStack(spacing: 12) {
                        if store.favoriteDeals.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "heart").font(.system(size: 44)).foregroundColor(Theme.coral)
                                Text("هنوز چیزی را به علاقه‌مندی اضافه نکرده‌اید. روی قلب هر تخفیف بزنید.")
                                    .font(.vzBody).foregroundColor(.secondary).multilineTextAlignment(.center)
                            }.padding(.top, 60).padding()
                        }
                        ForEach(store.sorted(store.favoriteDeals)) { deal in
                            DealCardView(deal: deal)
                        }
                    }.padding()
                }
            }.navigationTitle("علاقه‌مندی‌ها")
        }
    }
}

// MARK: - My Sites
struct MySitesView: View {
    @EnvironmentObject var store: DealStore
    @State private var name = ""
    @State private var url = ""

    var body: some View {
        NavigationStack {
            ZStack { GradientBackground()
                List {
                    Section("افزودن سایت جدید") {
                        TextField("نام سایت — مثلاً تکنولایف", text: $name)
                        TextField("آدرس — مثلاً technolife.ir", text: $url)
                            .keyboardType(.URL).autocapitalization(.none)
                        Button("افزودن سایت") {
                            store.addCustomSite(name: name, url: url); name = ""; url = ""
                        }.disabled(name.isEmpty || url.isEmpty)
                        Text("از به‌روزرسانی بعدی، تخفیف‌های این سایت هم جستجو و با نام خودش نمایش داده می‌شود.")
                            .font(.vzCaption).foregroundColor(.secondary)
                    }
                    Section("سایت‌های پیش‌فرض") {
                        ForEach(Store.all, id: \.id) { s in
                            HStack { Text(s.name); Spacer(); Text(s.url).font(.vzCaption).foregroundColor(.secondary) }
                        }
                    }
                    Section("سایت‌های من (\(store.customSites.count))") {
                        if store.customSites.isEmpty { Text("هنوز سایتی اضافه نکرده‌اید.") }
                        ForEach(store.customSites) { site in
                            HStack {
                                VStack(alignment: .leading) { Text(site.name); Text(site.url).font(.vzCaption).foregroundColor(.secondary) }
                                Spacer()
                                if let u = site.displayURL { Link("باز کردن", destination: u) }
                                Button { store.deleteCustomSite(site) } label: { Image(systemName: "trash").foregroundColor(.red) }
                            }
                        }
                        .onDelete(perform: store.deleteCustomSite)
                    }
                }
                .scrollContentBackground(.hidden)
            }.navigationTitle("سایت‌های من")
        }
    }
}

// MARK: - ContentView (tabs)
struct ContentView: View {
    @EnvironmentObject var store: DealStore
    var body: some View {
        TabView {
            HomeView().tabItem { Label("خانه", systemImage: "house.fill") }
            FavoritesView()
                .tabItem { Label("علاقه‌مندی‌ها", systemImage: "heart.fill") }
                .badge(store.favoriteIds.isEmpty ? 0 : store.favoriteDeals.count)
            MySitesView().tabItem { Label("سایت‌های من", systemImage: "globe") }
        }
        .tint(Theme.coral)
        .font(.vzBody)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
