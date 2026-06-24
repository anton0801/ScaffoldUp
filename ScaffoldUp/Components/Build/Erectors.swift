import Foundation
import AppsFlyerLib

final class Lift {
    var board: Scaffold
    let gear: Gear
    var topped: Bool = false
    var verdict: Verdict?

    init(board: Scaffold, gear: Gear) {
        self.board = board
        self.gear = gear
    }

    func commission(_ url: String) {
        let needsPermit = board.permitDue

        board.hoistURL = url
        board.hoistMode = "Active"
        board.grounded = false

        gear.office.lodge(board.plan())
        gear.office.pinHoist(url: url, mode: "Active")
        gear.office.raisePrimedFlag()
        UserDefaults.standard.removeObject(forKey: SiteKey.pushURL)

        verdict = needsPermit ? .askPermit : .topOut
        topped = true
    }

    func stall(_ v: Verdict) {
        verdict = v
        topped = true
    }
}

protocol Erector: AnyObject {
    func canRaise(_ board: Scaffold) -> Bool
    func raise(_ lift: Lift) async
}

final class BaseplateErector: Erector {
    func canRaise(_ board: Scaffold) -> Bool {
        guard let pushURL = UserDefaults.standard.string(forKey: SiteKey.pushURL) else { return false }
        return !pushURL.isEmpty
    }

    func raise(_ lift: Lift) async {
        let pushURL = UserDefaults.standard.string(forKey: SiteKey.pushURL) ?? ""
        lift.commission(pushURL)
    }
}

final class MastErector: Erector {
    func canRaise(_ board: Scaffold) -> Bool {
        !board.briefFiled
    }

    func raise(_ lift: Lift) async {
        lift.stall(.surveying)
    }
}

final class BraceErector: Erector {
    func canRaise(_ board: Scaffold) -> Bool {
        board.organicGround && board.grounded && !board.braced
    }

    func raise(_ lift: Lift) async {
        lift.board.braced = true
        lift.gear.office.lodge(lift.board.plan())

        try? await Task.sleep(nanoseconds: 5_000_000_000)

        guard !lift.topped else { return }

        let id = AppsFlyerLib.shared().getAppsFlyerUID()

        do {
            let surveyed = try await lift.gear.theodolite.shoot(deviceID: id)
            let reinforced = surveyed.merging(lift.board.ties) { keep, _ in keep }
            lift.board.brief = reinforced.mapValues { "\($0)" }
            lift.gear.office.lodge(lift.board.plan())
        } catch {
            print("\(Site.logHook) BraceErector organic re-shoot soft fail: \(error)")
        }
    }
}

final class PlatformErector: Erector {
    func canRaise(_ board: Scaffold) -> Bool {
        board.briefFiled
    }

    func raise(_ lift: Lift) async {
        let load = lift.board.brief.mapValues { $0 as Any }
        do {
            let url = try await lift.gear.crane.lift(load: load)
            lift.commission(url)
        } catch {
            lift.stall(.collapsed)
        }
    }
}
