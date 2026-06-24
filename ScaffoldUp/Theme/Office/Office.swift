import Foundation

protocol SiteOffice {
    func lodge(_ plan: ScaffoldPlan)
    func pinHoist(url: String, mode: String)
    func raisePrimedFlag()
    func unroll() -> ScaffoldPlan
}

final class CabinOffice: SiteOffice {

    private let fm = FileManager.default
    private let vaultDir: URL
    private let homeStore: UserDefaults
    private let suiteStore: UserDefaults

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.vaultDir = docs.appendingPathComponent(Site.siteVault, isDirectory: true)
        if !fm.fileExists(atPath: vaultDir.path) {
            try? fm.createDirectory(at: vaultDir, withIntermediateDirectories: true)
        }
        self.homeStore = UserDefaults.standard
        self.suiteStore = UserDefaults(suiteName: Site.suiteSite) ?? .standard
    }

    private var planURL: URL {
        vaultDir.appendingPathComponent(Site.planFile)
    }

    func lodge(_ plan: ScaffoldPlan) {
        let tarped = TarpedPlan(
            brief: tarpMap(plan.brief),
            ties: tarpMap(plan.ties),
            hoistURL: plan.hoistURL,
            hoistMode: plan.hoistMode,
            grounded: plan.grounded,
            permitStamped: plan.permitStamped,
            permitRefused: plan.permitRefused,
            permitAt: plan.permitAt
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970

        do {
            let data = try encoder.encode(tarped)
            try data.write(to: planURL, options: .atomic)
        } catch {
            print("\(Site.logHook) Office lodge failed: \(error)")
        }

        for store in [suiteStore, homeStore] {
            store.set(plan.permitStamped, forKey: SiteKey.permitStamped)
            store.set(plan.permitRefused, forKey: SiteKey.permitRefused)
            if let date = plan.permitAt {
                store.set(date.timeIntervalSince1970, forKey: SiteKey.permitAt)
            }
        }
    }

    func pinHoist(url: String, mode: String) {
        suiteStore.set(url, forKey: SiteKey.hoistURL)
        homeStore.set(url, forKey: SiteKey.hoistURL)
        suiteStore.set(mode, forKey: SiteKey.hoistMode)
    }

    func raisePrimedFlag() {
        suiteStore.set(true, forKey: SiteKey.primed)
        homeStore.set(true, forKey: SiteKey.primed)
    }

    func unroll() -> ScaffoldPlan {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970

        if fm.fileExists(atPath: planURL.path),
           let data = try? Data(contentsOf: planURL),
           let tarped = try? decoder.decode(TarpedPlan.self, from: data) {
            return ScaffoldPlan(
                brief: striptMap(tarped.brief),
                ties: striptMap(tarped.ties),
                hoistURL: tarped.hoistURL,
                hoistMode: tarped.hoistMode,
                grounded: tarped.grounded,
                permitStamped: tarped.permitStamped,
                permitRefused: tarped.permitRefused,
                permitAt: tarped.permitAt
            )
        }

        return unrollFromMirror()
    }

    private func unrollFromMirror() -> ScaffoldPlan {
        let hoistURL = homeStore.string(forKey: SiteKey.hoistURL)
            ?? suiteStore.string(forKey: SiteKey.hoistURL)
        let hoistMode = suiteStore.string(forKey: SiteKey.hoistMode)
        let primed = suiteStore.bool(forKey: SiteKey.primed)

        let stamped = suiteStore.bool(forKey: SiteKey.permitStamped)
            || homeStore.bool(forKey: SiteKey.permitStamped)
        let refused = suiteStore.bool(forKey: SiteKey.permitRefused)
            || homeStore.bool(forKey: SiteKey.permitRefused)
        let atTs = suiteStore.double(forKey: SiteKey.permitAt)
        let permitAt: Date? = atTs > 0 ? Date(timeIntervalSince1970: atTs) : nil

        return ScaffoldPlan(
            brief: [:],
            ties: [:],
            hoistURL: hoistURL,
            hoistMode: hoistMode,
            grounded: !primed,
            permitStamped: stamped,
            permitRefused: refused,
            permitAt: permitAt
        )
    }

    private func tarpMap(_ dict: [String: String]) -> [String: String] {
        dict.reduce(into: [:]) { acc, pair in acc[pair.key] = tarp(pair.value) }
    }

    private func striptMap(_ dict: [String: String]) -> [String: String] {
        dict.reduce(into: [:]) { acc, pair in acc[pair.key] = stript(pair.value) ?? pair.value }
    }

    private func tarp(_ input: String) -> String {
        Data(input.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "(")
    }

    private func stript(_ input: String) -> String? {
        let restored = input
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "(", with: "/")
        guard let data = Data(base64Encoded: restored),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }
}

struct TarpedPlan: Codable {
    let brief: [String: String]
    let ties: [String: String]
    let hoistURL: String?
    let hoistMode: String?
    let grounded: Bool
    let permitStamped: Bool
    let permitRefused: Bool
    let permitAt: Date?
}
