import UIKit

final class ChannelListViewController: UITableViewController, UISearchResultsUpdating {
    var onSelectChannel: ((TVChannel) -> Void)?

    private let categories = ["Все", "Избранное", "Недавно", "Популярные", "HD"]
    private var selectedCategory = 0
    private var selectedGenreID: String?
    private var genres: [Genre] = []
    private var channels: [TVChannel] = []
    private var filteredChannels: [TVChannel] = []
    private var favoriteIDs = Set<String>()
    private var recentIDs: [String] = []
    private var openCounts: [String: Int] = [:]
    private let favoritesKey = "matrix.favoriteChannelIDs"
    private let recentKey = "matrix.recentChannelIDs"
    private let countsKey = "matrix.channelOpenCounts"
    private let searchController = UISearchController(searchResultsController: nil)
    private let emptyLabel = UILabel()
    private var categoryControl: UISegmentedControl!
    private let genreScrollView = UIScrollView()
    private var genreControl: UISegmentedControl!

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Matrix IPTV"
        view.backgroundColor = UIColor(red: 0.055, green: 0.063, blue: 0.082, alpha: 1)
        tableView.backgroundColor = view.backgroundColor
        tableView.separatorColor = UIColor(white: 1, alpha: 0.09)
        tableView.rowHeight = 62
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "ChannelCell")
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.largeTitleDisplayMode = .always

        let defaults = UserDefaults.standard
        favoriteIDs = Set(defaults.stringArray(forKey: favoritesKey) ?? [])
        recentIDs = defaults.stringArray(forKey: recentKey) ?? []
        openCounts = defaults.dictionary(forKey: countsKey) as? [String: Int] ?? [:]

        configureSearch()
        configureEmptyState()
        tableView.tableHeaderView = makeCategoryHeader()
        tableView.refreshControl = UIRefreshControl()
        tableView.refreshControl?.addTarget(self, action: #selector(refreshRequested), for: .valueChanged)
        updateVisibleChannels()
        loadChannels()
        loadGenres()
    }

    private func configureSearch() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Поиск телеканала"
        searchController.searchBar.tintColor = .white
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    private func configureEmptyState() {
        emptyLabel.text = "Загружаем список телеканалов…"
        emptyLabel.textColor = UIColor(white: 1, alpha: 0.62)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = UIFont.systemFont(ofSize: 16)
        emptyLabel.isHidden = true
        tableView.backgroundView = emptyLabel
    }

    private func makeCategoryHeader() -> UIView {
        let container = UIView(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 100))
        categoryControl = UISegmentedControl(items: categories)
        categoryControl.selectedSegmentIndex = selectedCategory
        categoryControl.addTarget(self, action: #selector(categoryChanged(_:)), for: .valueChanged)
        categoryControl.frame = CGRect(x: 12, y: 8, width: max(0, container.bounds.width - 24), height: 36)
        container.addSubview(categoryControl)

        genreScrollView.frame = CGRect(x: 12, y: 52, width: max(0, container.bounds.width - 24), height: 36)
        genreScrollView.showsHorizontalScrollIndicator = false
        genreControl = UISegmentedControl(items: ["Все жанры"])
        genreControl.selectedSegmentIndex = 0
        genreControl.addTarget(self, action: #selector(genreChanged(_:)), for: .valueChanged)
        genreControl.sizeToFit()
        genreControl.frame = CGRect(x: 0, y: 0, width: max(genreScrollView.bounds.width, genreControl.bounds.width), height: 36)
        genreScrollView.addSubview(genreControl)
        genreScrollView.contentSize = genreControl.bounds.size
        container.addSubview(genreScrollView)
        return container
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = tableView.tableHeaderView else { return }
        header.frame.size.width = tableView.bounds.width
        categoryControl.frame.size.width = max(0, header.bounds.width - 24)
        genreScrollView.frame.size.width = max(0, header.bounds.width - 24)
        if header.frame != tableView.tableHeaderView?.frame {
            tableView.tableHeaderView = header
        }
        emptyLabel.frame = tableView.bounds.insetBy(dx: 28, dy: 28)
    }

    func updateSearchResults(for searchController: UISearchController) {
        updateVisibleChannels()
    }

    @objc private func categoryChanged(_ sender: UISegmentedControl) {
        selectedCategory = sender.selectedSegmentIndex
        updateVisibleChannels()
    }

    @objc private func genreChanged(_ sender: UISegmentedControl) {
        if sender.selectedSegmentIndex == 0 {
            selectedGenreID = nil
        } else {
            let index = sender.selectedSegmentIndex - 1
            selectedGenreID = index < genres.count ? genres[index].id : nil
        }
        updateVisibleChannels()
    }

    private func loadGenres() {
        APIClient.shared.fetchGenres { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                guard case .success(let loaded) = result else { return }
                self.genres = loaded.sorted {
                    (Int($0.order ?? "") ?? Int.max) < (Int($1.order ?? "") ?? Int.max)
                }
                self.genreControl.removeAllSegments()
                self.genreControl.insertSegment(withTitle: "Все жанры", at: 0, animated: false)
                for (index, genre) in self.genres.enumerated() {
                    self.genreControl.insertSegment(withTitle: genre.title, at: index + 1, animated: false)
                }
                self.genreControl.selectedSegmentIndex = 0
                self.genreControl.sizeToFit()
                self.genreControl.frame = CGRect(x: 0, y: 0,
                                                  width: max(self.genreScrollView.bounds.width, self.genreControl.bounds.width),
                                                  height: 36)
                self.genreScrollView.contentSize = self.genreControl.bounds.size
                self.genreScrollView.setContentOffset(.zero, animated: false)
                self.updateVisibleChannels()
            }
        }
    }

    @objc private func refreshRequested() {
        loadChannels()
    }

    private func loadChannels() {
        emptyLabel.text = "Загружаем список телеканалов…"
        if channels.isEmpty { emptyLabel.isHidden = false }
        APIClient.shared.fetchAllChannels { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.tableView.refreshControl?.endRefreshing()
                switch result {
                case .success(let loaded):
                    self.channels = loaded.sorted { $0.number < $1.number }
                    self.emptyLabel.text = loaded.isEmpty
                        ? "Сервер не вернул телеканалы."
                        : "В этой категории пока нет телеканалов."
                    self.updateVisibleChannels()
                case .failure(let error):
                    self.emptyLabel.text = "Не удалось загрузить каналы.\n" + self.message(for: error)
                    self.updateVisibleChannels()
                }
            }
        }
    }

    private func message(for error: APIClient.APIError) -> String {
        switch error {
        case .invalidResponse: return "Некорректный ответ сервера."
        case .httpStatus(let code): return "HTTP \(code)."
        case .transport(let underlying): return underlying.localizedDescription
        case .decoding: return "Формат ответа сервера не распознан."
        case .invalidURL: return "Неверный адрес API."
        }
    }

    /// The verified service adapter will supply channels through this method.
    func setChannels(_ newChannels: [TVChannel]) {
        channels = newChannels.sorted { $0.number < $1.number }
        updateVisibleChannels()
    }

    private func updateVisibleChannels() {
        var result = channels
        switch selectedCategory {
        case 1:
            result = result.filter { favoriteIDs.contains($0.id) }
        case 2:
            var positions: [String: Int] = [:]
            for (index, identifier) in recentIDs.enumerated() where positions[identifier] == nil {
                positions[identifier] = index
            }
            result = result.filter { positions[$0.id] != nil }
                .sorted { (positions[$0.id] ?? Int.max) < (positions[$1.id] ?? Int.max) }
        case 3:
            result = result.sorted {
                (openCounts[$0.id] ?? 0) > (openCounts[$1.id] ?? 0)
            }
        case 4:
            result = result.filter { $0.isHD }
        default:
            break
        }

        if let genreID = selectedGenreID { result = result.filter { $0.genreID == genreID } }

        let query = searchController.searchBar.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !query.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(query) ||
                String($0.number).localizedCaseInsensitiveContains(query)
            }
        }
        filteredChannels = result
        emptyLabel.isHidden = !result.isEmpty
        tableView.reloadData()
    }

    private func persistLibraryState() {
        let defaults = UserDefaults.standard
        defaults.set(Array(favoriteIDs), forKey: favoritesKey)
        defaults.set(recentIDs, forKey: recentKey)
        defaults.set(openCounts, forKey: countsKey)
    }

    private func toggleFavorite(for channel: TVChannel) {
        if favoriteIDs.contains(channel.id) {
            favoriteIDs.remove(channel.id)
        } else {
            favoriteIDs.insert(channel.id)
        }
        persistLibraryState()
        updateVisibleChannels()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return filteredChannels.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "ChannelCell", for: indexPath)
        let channel = filteredChannels[indexPath.row]
        var title = "\(channel.number).  \(channel.title)"
        if channel.isHD { title += "  HD" }
        cell.textLabel?.text = title
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        cell.backgroundColor = .clear
        cell.accessoryType = favoriteIDs.contains(channel.id) ? .detailButton : .disclosureIndicator
        cell.tintColor = UIColor(red: 0.35, green: 0.72, blue: 1, alpha: 1)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let channel = filteredChannels[indexPath.row]
        openCounts[channel.id] = (openCounts[channel.id] ?? 0) + 1
        recentIDs.removeAll { $0 == channel.id }
        recentIDs.insert(channel.id, at: 0)
        if recentIDs.count > 100 { recentIDs = Array(recentIDs.prefix(100)) }
        persistLibraryState()
        tableView.deselectRow(at: indexPath, animated: true)
        onSelectChannel?(channel)
    }

    override func tableView(_ tableView: UITableView,
                            trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let channel = filteredChannels[indexPath.row]
        let isFavorite = favoriteIDs.contains(channel.id)
        let action = UIContextualAction(style: .normal,
                                        title: isFavorite ? "Убрать" : "В избранное") { [weak self] _, _, completion in
            self?.toggleFavorite(for: channel)
            completion(true)
        }
        action.backgroundColor = UIColor(red: 0.18, green: 0.48, blue: 0.72, alpha: 1)
        return UISwipeActionsConfiguration(actions: [action])
    }

    override func tableView(_ tableView: UITableView, accessoryButtonTappedForRowWith indexPath: IndexPath) {
        toggleFavorite(for: filteredChannels[indexPath.row])
    }
}
