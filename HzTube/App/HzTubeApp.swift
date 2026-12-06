import SwiftUI
import UIKit

// MARK: - Orientation Controller (Portrait Default + Auto-Landscape Fullscreen Video)

@MainActor
final class OrientationController {
    static var allowedMask: UIInterfaceOrientationMask = .portrait

    static func allowAllVideoOrientations() {
        allowedMask = .allButUpsideDown
        notifySupportedOrientationsChanged()
    }

    static func rotateToLandscapeIfNeeded() {
        allowedMask = .allButUpsideDown
        notifySupportedOrientationsChanged()

        guard let windowScene = activeWindowScene() else { return }
        if !windowScene.effectiveGeometry.interfaceOrientation.isLandscape {
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
        }
    }

    static func lockPortrait() {
        allowedMask = .portrait
        notifySupportedOrientationsChanged()
        requestGeometryUpdate(.portrait)
    }

    private static func activeWindowScene() -> UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    private static func notifySupportedOrientationsChanged() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if var vc = window.rootViewController {
                    vc.setNeedsUpdateOfSupportedInterfaceOrientations()
                    while let presented = vc.presentedViewController {
                        presented.setNeedsUpdateOfSupportedInterfaceOrientations()
                        vc = presented
                    }
                }
            }
        }
    }

    private static func requestGeometryUpdate(_ mask: UIInterfaceOrientationMask) {
        guard let windowScene = activeWindowScene() else { return }
        windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        OrientationController.allowedMask
    }
}

// MARK: - Main App Entry Point

@main
struct HzTubeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(store)
        }
    }
}
