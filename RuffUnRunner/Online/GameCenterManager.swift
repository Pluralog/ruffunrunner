import GameKit
import Observation
import SwiftUI

/// Anmeldung bei Game Center und Empfang von Einladungen.
@Observable
@MainActor
final class GameCenterManager {
    private(set) var isAuthenticated = false
    private(set) var displayName = ""
    var authenticationController: UIViewController?
    var pendingInvite: GKInvite?
    private(set) var errorText: String?

    @ObservationIgnored private var listener: InviteListener?

    @ObservationIgnored private var didStartAuthentication = false

    func authenticate() {
        guard !didStartAuthentication || !isAuthenticated && authenticationController == nil && errorText != nil else { return }
        didStartAuthentication = true
        errorText = nil
        GKLocalPlayer.local.authenticateHandler = { [weak self] controller, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let controller {
                    self.authenticationController = controller
                    return
                }
                self.errorText = error?.localizedDescription
                self.isAuthenticated = GKLocalPlayer.local.isAuthenticated
                self.displayName = GKLocalPlayer.local.displayName
                if self.isAuthenticated { self.registerListener() }
            }
        }
    }

    private func registerListener() {
        let listener = InviteListener { [weak self] invite in
            self?.pendingInvite = invite
        }
        self.listener = listener
        GKLocalPlayer.local.register(listener)
    }
}

/// Nimmt angenommene Einladungen (Game Center / Nachrichten-Link) entgegen.
private final class InviteListener: NSObject, GKLocalPlayerListener {
    let onInvite: @MainActor (GKInvite) -> Void

    init(onInvite: @escaping @MainActor (GKInvite) -> Void) {
        self.onInvite = onInvite
    }

    func player(_ player: GKPlayer, didAccept invite: GKInvite) {
        nonisolated(unsafe) let invite = invite
        Task { @MainActor [onInvite] in onInvite(invite) }
    }
}

/// Game-Center-Matchmaking (Freunde einladen, per Link oder automatisch).
struct MatchmakerView: UIViewControllerRepresentable {
    enum Source {
        case request(playerCount: Int)
        case invite(GKInvite)
    }

    let source: Source
    let onMatch: (GKMatch) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onMatch: onMatch, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller: GKMatchmakerViewController? = switch source {
        case let .request(count):
            {
                let request = GKMatchRequest()
                request.minPlayers = count
                request.maxPlayers = count
                request.inviteMessage = String(localized: "Spielst du eine Runde Rauf und Runter mit?")
                return GKMatchmakerViewController(matchRequest: request)
            }()
        case let .invite(invite):
            GKMatchmakerViewController(invite: invite)
        }
        guard let controller else { return UIViewController() }
        controller.matchmakerDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, GKMatchmakerViewControllerDelegate {
        let onMatch: (GKMatch) -> Void
        let onCancel: () -> Void

        init(onMatch: @escaping (GKMatch) -> Void, onCancel: @escaping () -> Void) {
            self.onMatch = onMatch
            self.onCancel = onCancel
        }

        func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
            onCancel()
        }

        func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: any Error) {
            onCancel()
        }

        func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
            onMatch(match)
        }
    }
}

/// Zeigt den Game-Center-Anmeldedialog an.
struct GameCenterAuthView: UIViewControllerRepresentable {
    let controller: UIViewController
    func makeUIViewController(context: Context) -> UIViewController { controller }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
