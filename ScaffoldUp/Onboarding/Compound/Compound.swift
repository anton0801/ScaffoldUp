import Foundation

final class Gear {
    let office: SiteOffice
    let theodolite: Theodolite
    let crane: Crane
    let permit: Permit

    init(office: SiteOffice, theodolite: Theodolite, crane: Crane, permit: Permit) {
        self.office = office
        self.theodolite = theodolite
        self.crane = crane
        self.permit = permit
    }

    static func onSite() -> Gear {
        Gear(
            office: CabinOffice(),
            theodolite: SiteTheodolite(),
            crane: TowerCrane(),
            permit: CouncilPermit()
        )
    }
}

@MainActor
final class Compound {

    static let shared = Compound()

    private var stores: [String: Any] = [:]

    private init() {}

    func stock<T>(_ instance: T, as type: T.Type) {
        stores[String(describing: type)] = instance
    }

    func draw<T>(_ type: T.Type) -> T {
        let key = String(describing: type)
        if let instance = stores[key] as? T {
            return instance
        }
        let built = erect(type)
        stores[key] = built
        return built
    }

    private func erect<T>(_ type: T.Type) -> T {
        switch String(describing: type) {
        case String(describing: Gear.self):
            return Gear.onSite() as! T
        case String(describing: Foreman.self):
            return Foreman(gear: draw(Gear.self)) as! T
        default:
            fatalError("Compound: no builder for \(type)")
        }
    }
}
