import Foundation
import Combine

@MainActor
final class Gaffer: ObservableObject {

    @Published var navigateToMain = false {
        didSet {
            if navigateToMain {
                deadlineTask?.cancel()
                uiLocked = true
            }
        }
    }

    @Published var navigateToWeb = false {
        didSet {
            if navigateToWeb {
                deadlineTask?.cancel()
                uiLocked = true
            }
        }
    }

    @Published var showPermissionPrompt = false
    @Published var showOfflineView = false

    private let foreman: Foreman
    private var cancellables = Set<AnyCancellable>()
    private var deadlineTask: Task<Void, Never>?

    private var uiLocked: Bool = false

    init() {
        self.foreman = Compound.shared.draw(Foreman.self)
        bindVerdicts()
    }

    deinit {
        deadlineTask?.cancel()
    }

    private func bindVerdicts() {
        foreman.verdictPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] verdict in
                self?.handleVerdict(verdict)
            }
            .store(in: &cancellables)
    }

    func ignite() {
        foreman.warmUp()
        armDeadline()
    }

    func ingestBrief(_ data: [String: Any]) {
        Task {
            foreman.fileBrief(data)
            await foreman.raiseUp()
        }
    }

    func ingestTies(_ data: [String: Any]) {
        foreman.fileTies(data)
    }

    func acceptConsent() {
        foreman.grantPermit {
            self.showPermissionPrompt = false
        }
    }

    func skipConsent() {
        showPermissionPrompt = false
        foreman.skipPermit()
    }

    func networkConnectivityChanged(_ connected: Bool) {
        if !connected {
            showOfflineView = true
        }
    }

    private func handleVerdict(_ verdict: Verdict) {
        guard !uiLocked else { return }

        switch verdict {
        case .surveying:
            break
        case .askPermit:
            showPermissionPrompt = true
        case .topOut:
            navigateToWeb = true
        case .collapsed:
            navigateToMain = true
        }
    }

    private func armDeadline() {
        deadlineTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)

            guard let self = self else { return }

            if self.foreman.reportTimeout() {
                self.handleVerdict(.collapsed)
            }
        }
    }
}
