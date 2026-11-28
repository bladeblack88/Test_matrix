import UIKit

final class MainSplitViewController: UISplitViewController {
    private let channelList = ChannelListViewController()
    private let detail = ChannelPlayerViewController()

    override func viewDidLoad() {
        super.viewDidLoad()
        preferredDisplayMode = .allVisible
        presentsWithGesture = false
        delegate = self

        let master = UINavigationController(rootViewController: channelList)
        let player = UINavigationController(rootViewController: detail)
        viewControllers = [master, player]
        channelList.onSelectChannel = { [weak self] channel in
            self?.detail.show(channel: channel)
        }
    }
}

extension MainSplitViewController: UISplitViewControllerDelegate {
    func splitViewController(_ splitViewController: UISplitViewController,
                             collapseSecondary secondaryViewController: UIViewController,
                             onto primaryViewController: UIViewController) -> Bool {
        return false
    }
}
