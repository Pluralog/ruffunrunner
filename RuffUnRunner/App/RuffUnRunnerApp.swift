import SwiftData
import SwiftUI
import UIKit

@main
struct RuffUnRunnerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var settings = AppSettings()
    @State private var gameCenter = GameCenterManager()

    var body: some Scene {
        WindowGroup {
            StartView()
                .environment(settings)
                .environment(gameCenter)
                .preferredColorScheme(.dark)
                .tint(GemTable.accent)
        }
        // Mit iCloud-Entitlement synchronisiert SwiftData automatisch über CloudKit.
        .modelContainer(for: [SavedGame.self, RulePreset.self, GameRecord.self])
    }
}

/// Menüs sind auf Hochformat festgelegt, nur der Spieltisch darf frei gedreht werden.
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var allowedOrientations: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.allowedOrientations
    }
}

@MainActor
enum Orientation {
    /// Spieltisch: Drehen erlauben. Es wird nichts erzwungen – hält man das iPhone quer, dreht die Ansicht mit.
    static func allowRotation() {
        AppDelegate.allowedOrientations = .allButUpsideDown
        refresh()
    }

    /// Zurück in die Menüs: wieder Hochformat.
    static func lockPortrait() {
        AppDelegate.allowedOrientations = .portrait
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) { _ in }
        }
        refresh()
    }

    private static func refresh() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                window.rootViewController?.presentedViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
        }
    }
}

/// Die aktuell laufende Partie (als Vollbild präsentiert).
enum ActiveGame: Identifiable {
    case solo(SoloGameController)
    case online(OnlineMatchController)
    case block(BlockGameModel)

    var id: ObjectIdentifier {
        switch self {
        case let .solo(controller): ObjectIdentifier(controller)
        case let .online(controller): ObjectIdentifier(controller)
        case let .block(model): ObjectIdentifier(model)
        }
    }
}
