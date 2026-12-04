import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var model = StatusModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            StatusScreen(model: model)
                .tabItem { Label("وضعیت", systemImage: "globe") }
            LeaksScreen()
                .tabItem { Label("BrowserLeaks", systemImage: "safari") }
        }
        .tint(Theme.teal)
        .environment(\.layoutDirection, .rightToLeft)
        .background(ProbeHost(webView: model.probe.webView).frame(width: 2, height: 2).opacity(0.01))
        .onAppear { model.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
    }
}

struct StatusScreen: View {
    @ObservedObject var model: StatusModel

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if let banner = model.changedBanner {
                        Text(banner)
                            .font(.vazir(15, bold: true))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(Theme.teal, in: Capsule())
                            .onTapGesture { model.changedBanner = nil }
                    }
                    countryCard
                    detailsCard
                    webrtcCard
                    Button {
                        Task { await model.refresh() }
                    } label: {
                        HStack {
                            if model.loading { ProgressView().tint(.black) }
                            Text(model.loading ? "در حال بررسی…" : "بررسی دوباره")
                                .font(.vazir(17, bold: true))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Theme.teal, in: RoundedRectangle(cornerRadius: 16))
                        .foregroundStyle(.black)
                    }
                    .disabled(model.loading)
                    if let t = model.updatedAt {
                        Text("آخرین بررسی: \(Persian.digits(Persian.time(t)))")
                            .font(.vazir(12)).foregroundStyle(Theme.secondary)
                    }
                }
                .padding(18)
            }
            .refreshable { await model.refresh() }
        }
    }

    private var header: some View {
        HStack {
            Text("کجام؟").font(.vazir(28, bold: true)).foregroundStyle(.white)
            Spacer()
            vpnChip
        }
    }

    private var vpnChip: some View {
        let on = model.vpn.vpn
        let text = on ? "VPN روشن" : (model.vpn.proxy ? "پروکسی روشن" : "VPN خاموش")
        let color = on ? Theme.teal : (model.vpn.proxy ? Theme.amber : Theme.red)
        return HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text).font(.vazir(13, bold: true)).foregroundStyle(color)
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(color.opacity(0.15), in: Capsule())
    }

    private var countryCard: some View {
        VStack(spacing: 8) {
            if let g = model.geo {
                Text(g.flag).font(.system(size: 92))
                Text(g.countryFa).font(.vazir(34, bold: true)).foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                if !g.countryEn.isEmpty && g.countryEn != g.countryFa {
                    Text(g.countryEn).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.secondary)
                }
                let place = [g.city, g.region].filter { !$0.isEmpty }.joined(separator: "، ")
                if !place.isEmpty {
                    Text(place).font(.vazir(15)).foregroundStyle(Theme.secondary)
                }
            } else if model.loading {
                ProgressView().tint(.white).padding(40)
                Text("در حال پیدا کردن کشور…").font(.vazir(15)).foregroundStyle(Theme.secondary)
            } else {
                Image(systemName: "wifi.exclamationmark").font(.system(size: 54)).foregroundStyle(Theme.red)
                Text(model.error ?? "اطلاعاتی نیست").font(.vazir(15)).foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 26)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Theme.border))
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            row("IP پابلیک", model.geo?.ip ?? "—", copy: true)
            Divider().overlay(Theme.border)
            row("IPv6", model.ipv6 ?? "ندارد", copy: model.ipv6 != nil)
            Divider().overlay(Theme.border)
            row("اپراتور / ISP", model.geo?.isp.isEmpty == false ? model.geo!.isp : "—")
            if let asn = model.geo?.asn, !asn.isEmpty {
                Divider().overlay(Theme.border)
                row("ASN", "AS\(asn)")
            }
            if let tz = model.geo?.timezone, !tz.isEmpty {
                Divider().overlay(Theme.border)
                row("منطقه زمانی", tz)
            }
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.border))
    }

    private func row(_ title: String, _ value: String, copy: Bool = false) -> some View {
        HStack(spacing: 10) {
            Text(title).font(.vazir(14)).foregroundStyle(Theme.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.5)
                .environment(\.layoutDirection, .leftToRight)
            if copy {
                Button {
                    UIPasteboard.general.string = value
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "doc.on.doc").foregroundStyle(Theme.teal)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
    }

    private var webrtcCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "dot.radiowaves.left.and.right").foregroundStyle(Theme.teal)
                Text("تست نشتی WebRTC").font(.vazir(16, bold: true)).foregroundStyle(.white)
                Spacer()
                verdictBadge
            }
            if let r = model.rtc, !r.publicIPs.isEmpty {
                Text("IPهایی که سرور STUN دید:").font(.vazir(13)).foregroundStyle(Theme.secondary)
                ForEach(r.publicIPs, id: \.self) { ip in
                    let isLeak: Bool = {
                        if case .leak(let list) = model.verdict { return list.contains(ip) }
                        return false
                    }()
                    HStack {
                        Text(ip).font(.system(size: 14, design: .monospaced))
                            .foregroundStyle(isLeak ? Theme.red : .white)
                            .environment(\.layoutDirection, .leftToRight)
                        Spacer()
                        if isLeak { Text("IP واقعی؟").font(.vazir(12, bold: true)).foregroundStyle(Theme.red) }
                    }
                }
            }
            Text(verdictText).font(.vazir(13)).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.border))
    }

    private var verdictBadge: some View {
        let (t, c): (String, Color) = {
            switch model.verdict {
            case .safe: return ("بدون نشتی", Theme.teal)
            case .leak: return ("نشتی دارد", Theme.red)
            case .noStun: return ("نامشخص", Theme.amber)
            case .checking: return ("در حال تست", Theme.secondary)
            case .unknown: return ("—", Theme.secondary)
            }
        }()
        return Text(t).font(.vazir(12, bold: true)).foregroundStyle(c)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(c.opacity(0.15), in: Capsule())
    }

    private var verdictText: String {
        switch model.verdict {
        case .safe: return "WebRTC همان IP بالا را نشان می‌دهد؛ IP واقعی‌ات لو نمی‌رود."
        case .leak: return "WebRTC یک IP متفاوت نشان داد؛ ممکن است IP واقعی‌ات از کنار VPN لو برود. حالت Tunnel همه ترافیک (Global) را در VPN روشن کن."
        case .noStun: return "سرورهای STUN جواب ندادند، پس نشتی قابل تست نبود (معمولاً یعنی UDP بسته است، که نشتی هم ندارد)."
        case .checking: return "در حال پرسیدن از سرورهای STUN، مثل browserleaks…"
        case .unknown: return ""
        }
    }
}
