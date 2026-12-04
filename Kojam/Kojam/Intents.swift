import AppIntents

struct WhereAmIIntent: AppIntent {
    static var title: LocalizedStringResource = "کشور VPN من"
    static var description = IntentDescription("نشان می‌دهد الان با کدام کشور به اینترنت وصل هستی.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let g = try await IPService.fetchGeo()
        let text = "\(g.flag) \(g.countryFa) — \(g.ip)"
        return .result(value: text, dialog: "\(text)")
    }
}

struct KojamShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: WhereAmIIntent(),
                    phrases: ["Where am I in \(.applicationName)", "\(.applicationName) country"],
                    shortTitle: "کشور VPN",
                    systemImageName: "globe")
    }
}
