import Foundation
import Network
import SwiftUI
import UIKit

enum LeakVerdict: Equatable {
    case unknown, checking, safe, leak([String]), noStun
}

@MainActor
final class StatusModel: ObservableObject {
    @Published var geo: GeoInfo?
    @Published var ipv6: String?
    @Published var vpn = VPNDetector.State(vpn: false, proxy: false, interfaces: [])
    @Published var rtc: RTCResult?
    @Published var verdict: LeakVerdict = .unknown
    @Published var loading = false
    @Published var error: String?
    @Published var updatedAt: Date?
    @Published var changedBanner: String?

    let probe = WebRTCProbe()
    private let monitor = NWPathMonitor()
    private var debounce: Task<Void, Never>?
    private var started = false
    private var lastPathDesc = ""

    func start() {
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { [weak self] path in
            let desc = "\(path.status)-\(path.availableInterfaces.map { $0.name }.joined(separator: ","))"
            Task { @MainActor in self?.pathChanged(desc) }
        }
        monitor.start(queue: DispatchQueue(label: "kojam.path"))
        Task { await refresh() }
    }

    private func pathChanged(_ desc: String) {
        guard desc != lastPathDesc else { return }
        let first = lastPathDesc.isEmpty
        lastPathDesc = desc
        if first { return }
        debounce?.cancel()
        debounce = Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if Task.isCancelled { return }
            await refresh()
        }
    }

    func refresh() async {
        if loading { return }
        loading = true
        error = nil
        vpn = VPNDetector.current()
        verdict = .checking
        let previous = geo?.countryCode

        async let g = try? IPService.fetchGeo()
        async let v6 = IPService.fetchIPv6()
        let newGeo = await g
        ipv6 = await v6

        if let newGeo {
            geo = newGeo
            updatedAt = Date()
            if let previous, !previous.isEmpty, previous != newGeo.countryCode {
                changedBanner = "حالا به \(newGeo.flag) \(newGeo.countryFa) وصلی"
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } else {
            error = IPError.offline.errorDescription
        }
        loading = false

        let r = await probe.run()
        rtc = r
        verdict = Self.judge(rtc: r, httpIPs: [geo?.ip, ipv6].compactMap { $0 })
    }

    static func judge(rtc: RTCResult, httpIPs: [String]) -> LeakVerdict {
        guard rtc.stunReachable else { return .noStun }
        let extra = rtc.publicIPs.filter { !httpIPs.contains($0) }
        return extra.isEmpty ? .safe : .leak(extra)
    }
}
