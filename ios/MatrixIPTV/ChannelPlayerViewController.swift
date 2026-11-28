import UIKit
import AVKit
import AVFoundation

final class ChannelPlayerViewController: UIViewController {
    private let placeholder = UILabel()
    private var playerController: AVPlayerViewController?
    private var currentChannel: TVChannel?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Просмотр"
        view.backgroundColor = UIColor(red: 0.055, green: 0.063, blue: 0.082, alpha: 1)
        placeholder.text = "Выберите телеканал"
        placeholder.textColor = UIColor(white: 1, alpha: 0.7)
        placeholder.textAlignment = .center
        placeholder.font = UIFont.systemFont(ofSize: 22, weight: .medium)
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(placeholder)
        NSLayoutConstraint.activate([
            placeholder.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    func show(channel: TVChannel) {
        currentChannel = channel
        title = channel.title
        guard let url = channel.streamURL else {
            placeholder.text = channel.title + "\nСсылка потока пока не загружена"
            return
        }
        let controller = AVPlayerViewController()
        controller.player = AVPlayer(url: url)
        addChild(controller)
        controller.view.frame = view.bounds
        controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(controller.view)
        controller.didMove(toParent: self)
        playerController?.willMove(toParent: nil)
        playerController?.view.removeFromSuperview()
        playerController?.removeFromParent()
        playerController = controller
        placeholder.isHidden = true
        controller.player?.play()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        playerController?.view.frame = view.bounds
    }
}
