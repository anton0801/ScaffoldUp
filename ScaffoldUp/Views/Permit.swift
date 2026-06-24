import Foundation
import UIKit
import UserNotifications

protocol Permit {
    func apply() async -> Bool
    func postNotice()
}

final class CouncilPermit: Permit {

    func apply() async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let stamp = OneStamp()
            UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            ) { granted, error in
                if let error = error {
                    print("\(Site.logHook) Permit error: \(error)")
                }
                DispatchQueue.main.async {
                    guard stamp.press() else { return }
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    func postNotice() {
        DispatchQueue.main.async {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }
}

final class OneStamp {
    private var pressed = false
    private let lock = NSLock()

    func press() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !pressed else { return false }
        pressed = true
        return true
    }
}
