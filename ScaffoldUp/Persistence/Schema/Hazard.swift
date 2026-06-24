import Foundation

enum Hazard: Error, CustomStringConvertible {
    case barePlot(at: String)
    case bentCoupler(at: String)
    case dropout(stage: String)
    case overloaded(cooldown: TimeInterval)
    case cordoned(httpCode: Int)
    case siteShut(reason: String)
    case debris(at: String)

    var description: String {
        switch self {
        case .barePlot(let at): return "barePlot(\(at))"
        case .bentCoupler(let at): return "bentCoupler(\(at))"
        case .dropout(let stage): return "dropout(\(stage))"
        case .overloaded(let cd): return "overloaded(cd=\(cd))"
        case .cordoned(let code): return "cordoned(\(code))"
        case .siteShut(let reason): return "siteShut(\(reason))"
        case .debris(let at): return "debris(\(at))"
        }
    }

    var isSealed: Bool {
        switch self {
        case .cordoned, .siteShut: return true
        default: return false
        }
    }
}
