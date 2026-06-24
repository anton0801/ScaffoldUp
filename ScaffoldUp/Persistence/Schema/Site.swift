import Foundation

enum SiteKey {
    static let hoistURL = "su_hoist_url"
    static let hoistMode = "su_hoist_mode"
    static let primed = "su_primed"

    static let permitStamped = "su_permit_stamped"
    static let permitRefused = "su_permit_refused"
    static let permitAt = "su_permit_at"

    static let pushURL = "temp_url"
    static let fcm = "fcm_token"
    static let push = "push_token"
}

extension Notification.Name {
    static let briefArrived = Notification.Name("ConversionDataReceived")
    static let tiesArrived = Notification.Name("deeplink_values")
    static let hatchWake = Notification.Name("LoadTempURL")
}
