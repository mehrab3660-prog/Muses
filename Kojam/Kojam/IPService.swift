import Foundation

struct GeoInfo: Equatable {
    var ip: String
    var countryCode: String
    var countryEn: String
    var region: String
    var city: String
    var isp: String
    var asn: String
    var timezone: String

    var flag: String { Country.flag(countryCode) }
    var countryFa: String { Country.persianName(countryCode, fallback: countryEn) }
}

enum IPError: LocalizedError {
    case offline
    var errorDescription: String? { "اینترنت در دسترس نیست یا سرویس‌ها جواب ندادند." }
}

enum IPService {
    static func freshSession(timeout: TimeInterval = 8) -> URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = timeout
        c.timeoutIntervalForResource = timeout + 4
        c.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        c.urlCache = nil
        c.httpShouldUsePipelining = false
        c.waitsForConnectivity = false
        c.httpAdditionalHeaders = ["User-Agent": "Kojam/1.0 (iPhone)"]
        return URLSession(configuration: c)
    }

    private static func json(_ session: URLSession, _ url: String) async throws -> [String: Any] {
        guard let u = URL(string: url) else { throw IPError.offline }
        let (data, _) = try await session.data(from: u)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw IPError.offline }
        return obj
    }

    private static func str(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }

    static func fetchGeo() async throws -> GeoInfo {
        let session = freshSession()
        defer { session.finishTasksAndInvalidate() }
        if let d = try? await json(session, "https://ipwho.is/"), (d["success"] as? Bool) ?? false {
            let conn = d["connection"] as? [String: Any] ?? [:]
            let tz = d["timezone"] as? [String: Any] ?? [:]
            return GeoInfo(ip: str(d["ip"]), countryCode: str(d["country_code"]), countryEn: str(d["country"]),
                           region: str(d["region"]), city: str(d["city"]),
                           isp: str(conn["isp"]).isEmpty ? str(conn["org"]) : str(conn["isp"]),
                           asn: str(conn["asn"]), timezone: str(tz["id"]))
        }
        if let d = try? await json(session, "https://ipinfo.io/json"), !str(d["ip"]).isEmpty {
            let org = str(d["org"])
            var asn = ""
            var isp = org
            if org.hasPrefix("AS"), let sp = org.firstIndex(of: " ") {
                asn = String(org[org.index(org.startIndex, offsetBy: 2)..<sp])
                isp = String(org[org.index(after: sp)...])
            }
            let cc = str(d["country"])
            return GeoInfo(ip: str(d["ip"]), countryCode: cc, countryEn: Country.englishName(cc, fallback: cc),
                           region: str(d["region"]), city: str(d["city"]), isp: isp, asn: asn,
                           timezone: str(d["timezone"]))
        }
        if let d = try? await json(session, "https://api.ipify.org?format=json"), !str(d["ip"]).isEmpty {
            return GeoInfo(ip: str(d["ip"]), countryCode: "", countryEn: "نامشخص", region: "", city: "",
                           isp: "", asn: "", timezone: "")
        }
        throw IPError.offline
    }

    static func fetchIPv6() async -> String? {
        let session = freshSession(timeout: 5)
        defer { session.finishTasksAndInvalidate() }
        guard let d = try? await json(session, "https://api6.ipify.org?format=json") else { return nil }
        let ip = str(d["ip"])
        return ip.contains(":") ? ip : nil
    }
}
