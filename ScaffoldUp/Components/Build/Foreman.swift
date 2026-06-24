import Foundation
import Combine

@MainActor
final class Foreman {

    private var scaffold = Scaffold()
    private var pitched = false
    private var sealed = false
    private var raising = false

    private let gear: Gear
    private let erectors: [Erector]

    private let verdictSubject = PassthroughSubject<Verdict, Never>()
    var verdictPublisher: AnyPublisher<Verdict, Never> {
        verdictSubject.eraseToAnyPublisher()
    }

    private var permitTask: Task<Void, Never>?

    init(gear: Gear) {
        self.gear = gear
        self.erectors = [
            BaseplateErector(),
            MastErector(),
            BraceErector(),
            PlatformErector()
        ]
    }

    private func ensurePitched() {
        guard !pitched else { return }
        scaffold = Scaffold.rebuild(from: gear.office.unroll())
        pitched = true
    }

    private func seal() -> Bool {
        guard !sealed else { return false }
        sealed = true
        return true
    }

    func warmUp() {
        ensurePitched()
    }

    func fileBrief(_ raw: [String: Any]) {
        ensurePitched()
        scaffold.brief = raw.mapValues { "\($0)" }
        gear.office.lodge(scaffold.plan())
    }

    func fileTies(_ raw: [String: Any]) {
        ensurePitched()
        scaffold.ties = raw.mapValues { "\($0)" }
        gear.office.lodge(scaffold.plan())
    }

    func raiseUp() async {
        ensurePitched()
        guard !sealed, !raising else { return }
        raising = true
        defer { raising = false }

        let lift = Lift(board: scaffold, gear: gear)
        var cycles = 0

        while !lift.topped && cycles < 8 {
            cycles += 1
            guard let erector = erectors.first(where: { $0.canRaise(lift.board) }) else { break }
            await erector.raise(lift)
        }

        scaffold = lift.board

        guard let verdict = lift.verdict else {
            verdictSubject.send(.surveying)
            return
        }

        if case .surveying = verdict {
            verdictSubject.send(.surveying)
            return
        }

        if seal() {
            verdictSubject.send(verdict)
        }
    }

    func grantPermit(then ack: @escaping () -> Void) {
        ensurePitched()
        permitTask = Task { [weak self] in
            guard let self = self else { return }

            let granted = await self.gear.permit.apply()

            self.scaffold.permitStamped = granted
            self.scaffold.permitRefused = !granted
            self.scaffold.permitAt = Date()
            self.gear.office.lodge(self.scaffold.plan())

            if granted {
                self.gear.permit.postNotice()
            }

            self.verdictSubject.send(.topOut)
            ack()
        }
    }

    func skipPermit() {
        ensurePitched()
        scaffold.permitAt = Date()
        gear.office.lodge(scaffold.plan())
        verdictSubject.send(.topOut)
    }

    func reportTimeout() -> Bool {
        return seal()
    }
}
