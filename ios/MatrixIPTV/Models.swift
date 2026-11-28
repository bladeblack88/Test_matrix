import Foundation

struct Genre: Codable, Equatable {
    let id: String
    let title: String
    let order: String?
    let alias: String?
}

struct TVChannel: Codable, Equatable {
    let id: String
    let title: String
    let streamURL: URL?
    let genreID: String?
    let number: Int
    let isHD: Bool
    let archiveEnabled: Bool
    let description: String?
    let currentProgram: String?

    enum CodingKeys: String, CodingKey {
        case id, title, genreID = "genre_id", number, description = "descr"
        case streamURL = "streamUrl", isHD = "isHd"
        case archiveEnabled = "enableTvArchive", currentProgram = "cur_playing"
    }
}

struct EPGProgram: Codable, Equatable {
    let channelID: String
    let day: String
    let startMilliseconds: Int64
    let stopMilliseconds: Int64
    let title: String
    let description: String?
    let archiveAvailable: Bool

    enum CodingKeys: String, CodingKey {
        case channelID = "channelId", day, title, description = "desc"
        case startMilliseconds = "startMs", stopMilliseconds = "stopMs"
        case archiveAvailable = "markArchive"
    }
}
