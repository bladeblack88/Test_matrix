import UIKit

/// A compact navigation flow is easier to use on the 7.9-inch iPad mini 2.
final class MainSplitViewController: UINavigationController {
    private let channelList = ChannelListViewController()
    private let activationController = ActivationViewController()

    init() {
        let isAuthenticated = SessionTokenStore.hasAccessToken
        super.init(rootViewController: isAuthenticated ? channelList : activationController)

        channelList.onSelectChannel = { [weak self] channel in
            let player = ChannelPlayerViewController()
            player.show(channel: channel)
            self?.pushViewController(player, animated: true)
        }

        activationController.onAuthenticated = { [weak self] in
            guard let self = self else { return }
            self.setViewControllers([self.channelList], animated: true)
        }
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
