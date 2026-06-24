import UIKit
import FirebaseCore
import FirebaseMessaging
import AppTrackingTransparency
import UserNotifications
import AppsFlyerLib

final class AppDelegate: UIResponder, UIApplicationDelegate {

    private let rigger = Rigger()
    private let tie = Tie()
    private let chute = Chute()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        rigger.raise {
            BootStep { FirebaseApp.configure() }
            BootStep { [weak self] in self?.fitTracker() }
            BootStep { [weak self] in self?.fitMessaging() }
            BootStep { [weak self] in self?.fitAlarms() }
        }

        if let remote = launchOptions?[.remoteNotification] as? [AnyHashable: Any] {
            chute.drop(remote)
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onActivation),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        Messaging.messaging().apnsToken = deviceToken
    }

    @objc private func onActivation() {
        if #available(iOS 14, *) {
            AppsFlyerLib.shared().waitForATTUserAuthorization(timeoutInterval: 60)
            ATTrackingManager.requestTrackingAuthorization { status in
                DispatchQueue.main.async {
                    AppsFlyerLib.shared().start()
                    UserDefaults.standard.set(status.rawValue, forKey: "att_status")
                }
            }
        } else {
            AppsFlyerLib.shared().start()
        }
    }

    private func fitTracker() {
        let sdk = AppsFlyerLib.shared()
        sdk.appsFlyerDevKey = Site.theodoliteKey
        sdk.appleAppID = Site.appCode
        sdk.delegate = self
        sdk.deepLinkDelegate = self
        sdk.isDebug = false
    }

    private func fitMessaging() {
        Messaging.messaging().delegate = self
        UIApplication.shared.registerForRemoteNotifications()
    }

    private func fitAlarms() {
        UNUserNotificationCenter.current().delegate = self
    }
}

extension AppDelegate: MessagingDelegate {
    func messaging(
        _ messaging: Messaging,
        didReceiveRegistrationToken fcmToken: String?
    ) {
        messaging.token { token, err in
            guard err == nil, let t = token else { return }
            UserDefaults.standard.set(t, forKey: SiteKey.fcm)
            UserDefaults.standard.set(t, forKey: SiteKey.push)
            UserDefaults(suiteName: Site.suiteSite)?.set(t, forKey: "shared_fcm")
        }
    }
}

extension AppDelegate: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        chute.drop(notification.request.content.userInfo)
        completionHandler([.banner, .sound, .badge])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        chute.drop(response.notification.request.content.userInfo)
        completionHandler()
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        chute.drop(userInfo)
        completionHandler(.newData)
    }
}

extension AppDelegate: AppsFlyerLibDelegate, DeepLinkDelegate {
    func onConversionDataSuccess(_ data: [AnyHashable: Any]) {
        tie.takeBrief(data)
    }

    func onConversionDataFail(_ error: Error) {
        tie.takeBrief([
            "error": true,
            "error_desc": error.localizedDescription
        ])
    }

    func didResolveDeepLink(_ result: DeepLinkResult) {
        guard case .found = result.status, let link = result.deepLink else { return }
        tie.takeTies(link.clickEvent)
    }
}

struct BootStep {
    let run: () -> Void
    init(_ run: @escaping () -> Void) {
        self.run = run
    }
}

@resultBuilder
enum Erection {
    static func buildBlock(_ steps: BootStep...) -> [BootStep] {
        steps
    }
}

final class Rigger {
    func raise(@Erection _ plan: () -> [BootStep]) {
        for step in plan() {
            step.run()
        }
    }
}

final class Tie {
    private var briefBuffer: [AnyHashable: Any] = [:]
    private var tiesBuffer: [AnyHashable: Any] = [:]
    private let fuseQueue: OperationQueue = {
        let q = OperationQueue()
        q.maxConcurrentOperationCount = 1
        q.qualityOfService = .userInitiated
        return q
    }()
    private weak var pendingFuse: Operation?

    func takeBrief(_ data: [AnyHashable: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.briefBuffer = data
            self.armFuse()
            if !self.tiesBuffer.isEmpty {
                self.disarmFuse()
                self.fuse()
            }
        }
    }

    func takeTies(_ data: [AnyHashable: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            guard !UserDefaults.standard.bool(forKey: SiteKey.primed) else { return }
            self.tiesBuffer = data
            self.postOnMain(.tiesArrived, userInfo: ["deeplinksData": data])
            self.disarmFuse()
            if !self.briefBuffer.isEmpty {
                self.fuse()
            }
        }
    }

    private func armFuse() {
        disarmFuse()
        let op = DelayedFuseOperation(seconds: 2.5) { [weak self] op in
            guard !op.isCancelled else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self = self, !op.isCancelled else { return }
                self.fuse()
            }
        }
        pendingFuse = op
        fuseQueue.addOperation(op)
    }

    private func disarmFuse() {
        pendingFuse?.cancel()
        pendingFuse = nil
    }

    private func fuse() {
        disarmFuse()
        var merged = briefBuffer
        for (k, v) in tiesBuffer {
            let key = "deep_\(k)"
            if merged[key] == nil {
                merged[key] = v
            }
        }
        postOnMain(.briefArrived, userInfo: ["conversionData": merged])
    }

    private func postOnMain(_ name: Notification.Name, userInfo: [AnyHashable: Any]) {
        if Thread.isMainThread {
            NotificationCenter.default.post(name: name, object: nil, userInfo: userInfo)
        } else {
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: name, object: nil, userInfo: userInfo)
            }
        }
    }
}

private final class DelayedFuseOperation: Operation {
    private let seconds: TimeInterval
    private let work: (DelayedFuseOperation) -> Void

    init(seconds: TimeInterval, work: @escaping (DelayedFuseOperation) -> Void) {
        self.seconds = seconds
        self.work = work
        super.init()
    }

    override func main() {
        let deadline = Date().addingTimeInterval(seconds)
        while !isCancelled && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        guard !isCancelled else { return }
        work(self)
    }
}

private extension Dictionary where Key == AnyHashable, Value == Any {
    func den(_ key: AnyHashable) -> [AnyHashable: Any]? {
        self[key] as? [AnyHashable: Any]
    }
    func sprout(_ key: AnyHashable) -> String? {
        self[key] as? String
    }
}

private func firstSettled(_ probes: String?...) -> String? {
    probes.lazy.compactMap { $0 }.first
}

final class Chute {
    func drop(_ payload: [AnyHashable: Any]) {
        guard let url = firstSettled(
            payload.sprout("url"),
            payload.den("data")?.sprout("url"),
            payload.den("aps")?.den("data")?.sprout("url"),
            payload.den("custom")?.sprout("url")
        ) else { return }

        UserDefaults.standard.set(url, forKey: SiteKey.pushURL)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            NotificationCenter.default.post(
                name: .hatchWake,
                object: nil,
                userInfo: ["temp_url": url]
            )
        }
    }
}
