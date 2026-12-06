import SwiftUI
import UIKit

// MARK: - Orientation Controller (Portrait Default + True Landscape Fullscreen Video)

@MainActor
final class OrientationController {
    static var allowedMask: UIInterfaceOrientationMask = .portrait

    static func lockLandscape() {
        allowedMask = .landscape
        requestGeometryUpdate(.landscapeRight)
    }

    static func lockPortrait() {
        allowedMask = .portrait
        requestGeometryUpdate(.portrait)
    }

    private static func requestGeometryUpdate(_ mask: UIInterfaceOrientationMask) {
        guard let windowScene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first else { return }

        if var topVC = windowScene.windows.first(where: \.isKeyWindow)?.rootViewController {
            topVC.setNeedsUpdateOfSupportedInterfaceOrientations()
            while let presented = topVC.presentedViewController {
                presented.setNeedsUpdateOfSupportedInterfaceOrientations()
                topVC = presented
            }
        }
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
