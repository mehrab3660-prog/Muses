import Foundation
import CFNetwork

enum VPNDetector {
    struct State: Equatable {
        var vpn: Bool
        var proxy: Bool
        var interfaces: [String]
    }

    static func current() -> State {
        guard let cf = CFNetworkCopySystemProxySettings()?.takeRetainedValue(),
              let settings = cf as? [String: Any] else {
            return State(vpn: false, proxy: false, interfaces: [])
        }
        let scoped = settings["__SCOPED__"] as? [String: Any] ?? [:]
        let prefixes = ["tap", "tun", "ppp", "ipsec", "utun"]
        let vpnIfs = scoped.keys.filter { key in prefixes.contains { key.hasPrefix($0) } }.sorted()
        let httpOn = (settings["HTTPEnable"] as? NSNumber)?.boolValue ?? false
        let httpsOn = (settings["HTTPSEnable"] as? NSNumber)?.boolValue ?? false
        let pac = (settings["ProxyAutoConfigEnable"] as? NSNumber)?.boolValue ?? false
        return State(vpn: !vpnIfs.isEmpty, proxy: httpOn || httpsOn || pac, interfaces: vpnIfs)
    }
}
