import Foundation

struct ScaffoldPlan: Codable {
    let brief: [String: String]
    let ties: [String: String]
    let hoistURL: String?
    let hoistMode: String?
    let grounded: Bool
    let permitStamped: Bool
    let permitRefused: Bool
    let permitAt: Date?
}

struct Scaffold {
    var brief: [String: String] = [:]
    var ties: [String: String] = [:]
    var hoistURL: String? = nil
    var hoistMode: String? = nil
    var grounded: Bool = true
    var braced: Bool = false
    var permitStamped: Bool = false
    var permitRefused: Bool = false
    var permitAt: Date? = nil

    var briefFiled: Bool { !brief.isEmpty }
    var organicGround: Bool { brief["af_status"] == "Organic" }

    var permitDue: Bool {
        guard !permitStamped && !permitRefused else { return false }
        if let date = permitAt {
            return Date().timeIntervalSince(date) / 86400 >= 3
        }
        return true
    }

    static func rebuild(from plan: ScaffoldPlan) -> Scaffold {
        var s = Scaffold()
        s.brief = plan.brief
        s.ties = plan.ties
        s.hoistURL = plan.hoistURL
        s.hoistMode = plan.hoistMode
        s.grounded = plan.grounded
        s.permitStamped = plan.permitStamped
        s.permitRefused = plan.permitRefused
        s.permitAt = plan.permitAt
        return s
    }

    func plan() -> ScaffoldPlan {
        ScaffoldPlan(
            brief: brief,
            ties: ties,
            hoistURL: hoistURL,
            hoistMode: hoistMode,
            grounded: grounded,
            permitStamped: permitStamped,
            permitRefused: permitRefused,
            permitAt: permitAt
        )
    }
}

enum Verdict: Equatable {
    case surveying
    case askPermit
    case topOut
    case collapsed
}
