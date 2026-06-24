import Foundation
import AppsFlyerLib
import FirebaseCore
import FirebaseMessaging
import WebKit

protocol Crane {
    func lift(load: [String: Any]) async throws -> String
}

final class TowerCrane: Crane {
    private let rig: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 90
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        cfg.urlCache = nil
        return URLSession(configuration: cfg)
    }()

    private let spans: [Double] = [87.0, 174.0, 348.0]

    private var rigging = WKWebView().value(forKey: "userAgent") as? String ?? ""

    func lift(load: [String: Any]) async throws -> String {
        guard let target = URL(string: Site.craneEndpoint) else {
            throw Hazard.bentCoupler(at: "endpoint")
        }

        let harness = rigging

        let outpost: [String: Any] = [
            "os": "iOS",
            "af_id": AppsFlyerLib.shared().getAppsFlyerUID(),
            "bundle_id": Bundle.main.bundleIdentifier ?? "",
            "firebase_project_id": FirebaseApp.app()?.options.gcmSenderID ?? "",
            "store_id": "id\(Site.appCode)",
            "push_token": UserDefaults.standard.string(forKey: SiteKey.push) ?? Messaging.messaging().fcmToken ?? "",
            "locale": Locale.preferredLanguages.first?.prefix(2).uppercased() ?? "EN"
        ]
        let manifest = load.merging(outpost) { _, fixed in fixed }

        var request = URLRequest(url: target)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(harness, forHTTPHeaderField: "User-Agent")
        request.httpBody = try JSONSerialization.data(withJSONObject: manifest, options: [])

        let cap = spans.count
        var attempt = 0
        var ledger: Error = Hazard.dropout(stage: "lift")

        while attempt < cap {
            do {
                return try await hoist(request)
            } catch let hazard as Hazard {
                if hazard.isSealed {
                    throw hazard
                }
                ledger = hazard
                let isLast = attempt == cap - 1
                if case .overloaded(let cooldown) = hazard {
                    if isLast {
                        throw hazard
                    }
                    try await Task.sleep(nanoseconds: UInt64(cooldown * 1_000_000_000))
                } else if !isLast {
                    try await Task.sleep(nanoseconds: UInt64(spans[attempt] * 1_000_000_000))
                }
            } catch {
                ledger = error
                if attempt < cap - 1 {
                    try await Task.sleep(nanoseconds: UInt64(spans[attempt] * 1_000_000_000))
                }
            }
            attempt += 1
        }

        throw ledger
    }

    private func hoist(_ request: URLRequest) async throws -> String {
        let (payload, response) = try await rig.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw Hazard.bentCoupler(at: "response")
        }

        if http.statusCode == 404 {
            throw Hazard.cordoned(httpCode: 404)
        }
        if http.statusCode == 429 {
            let header = http.value(forHTTPHeaderField: "Retry-After")
            let cooldown = TimeInterval(header ?? "60") ?? 60
            throw Hazard.overloaded(cooldown: cooldown)
        }
        guard (200...299).contains(http.statusCode) else {
            throw Hazard.dropout(stage: "http\(http.statusCode)")
        }

        guard let root = try? JSONSerialization.jsonObject(with: payload),
              let slab = root as? [String: Any] else {
            throw Hazard.debris(at: "json")
        }
        guard let cleared = slab["ok"] as? Bool else {
            throw Hazard.debris(at: "ok")
        }
        if cleared == false {
            throw Hazard.siteShut(reason: "okFalse")
        }
        guard let beam = slab["url"] as? String, beam.isEmpty == false else {
            throw Hazard.debris(at: "url")
        }
        return beam
    }
}
