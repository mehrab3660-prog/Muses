import SwiftUI
import WebKit

struct LeaksScreen: View {
    enum Page: String, CaseIterable, Identifiable {
        case webrtc = "WebRTC", ip = "IP", dns = "DNS"
        var id: String { rawValue }
        var url: URL {
            switch self {
            case .webrtc: return URL(string: "https://browserleaks.com/webrtc")!
            case .ip: return URL(string: "https://browserleaks.com/ip")!
            case .dns: return URL(string: "https://browserleaks.com/dns")!
            }
        }
    }
    @State private var page: Page = .webrtc
    @State private var reloadToken = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("صفحه", selection: $page) {
                    ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                Button { reloadToken += 1 } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .semibold))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color(red: 0.06, green: 0.12, blue: 0.22))
            WebPage(url: page.url, token: reloadToken)
        }
        .background(Color(red: 0.06, green: 0.12, blue: 0.22).ignoresSafeArea())
    }
}

struct WebPage: UIViewRepresentable {
    let url: URL
    let token: Int

    final class Coordinator { var url: URL?; var token = -1 }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let w = WKWebView(frame: .zero, configuration: config)
        w.allowsBackForwardNavigationGestures = true
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {
        if context.coordinator.url != url || context.coordinator.token != token {
            context.coordinator.url = url
            context.coordinator.token = token
            w.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData))
        }
    }
}
