import UIKit

final class ChannelListViewController: UITableViewController {
    var onSelectChannel: ((TVChannel) -> Void)?
    private let categories = ["Все каналы", "Избранное", "Недавно смотрели", "Популярные", "HD"]
    private var selectedCategory = 0
    private var channels: [TVChannel] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Matrix IPTV"
        view.backgroundColor = UIColor(red: 0.055, green: 0.063, blue: 0.082, alpha: 1)
        tableView.backgroundColor = view.backgroundColor
        tableView.separatorColor = UIColor(white: 1, alpha: 0.09)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ChannelCell")
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always

        // Live channel data will be loaded after the service authentication
        // flow is mapped. Avoid inventing sample stream URLs.
        tableView.tableHeaderView = makeCategoryHeader()
        tableView.reloadData()
    }

    private func makeCategoryHeader() -> UIView {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: 360, height: 54))
        let segmented = UISegmentedControl(items: categories)
        segmented.selectedSegmentIndex = selectedCategory
        segmented.addTarget(self, action: #selector(categoryChanged(_:)), for: .valueChanged)
        segmented.frame = CGRect(x: 12, y: 8, width: 336, height: 36)
        container.addSubview(segmented)
        return container
    }

    @objc private func categoryChanged(_ sender: UISegmentedControl) {
        selectedCategory = sender.selectedSegmentIndex
        // Category-specific queries will be wired to the local repository.
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return channels.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ChannelCell", for: indexPath)
        let channel = channels[indexPath.row]
        cell.textLabel?.text = "\(channel.number).  \(channel.title)"
        cell.textLabel?.textColor = .white
        cell.backgroundColor = .clear
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        onSelectChannel?(channels[indexPath.row])
    }
}
