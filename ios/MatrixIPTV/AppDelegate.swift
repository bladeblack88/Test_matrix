import UIKit

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = MainSplitViewController()
        window.backgroundColor = UIColor(red: 0.055, green: 0.063, blue: 0.082, alpha: 1)
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
