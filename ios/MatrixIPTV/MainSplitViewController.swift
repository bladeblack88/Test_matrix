import UIKit

/// A single-column navigation flow is easier to use on the 7.9-inch iPad mini 2
/// than a permanently visible split view.
final class MainSplitViewController: UINavigationController {
    private let channelList = ChannelListViewController()

    init() {
        super.init(rootViewController: channelList)
        channelList.onSelectChannel = { [weak self] channel in
            let player = ChannelPlayerViewController()
            player.show(channel: channel)
            self?.pushViewController(player, animated: true)
        }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
