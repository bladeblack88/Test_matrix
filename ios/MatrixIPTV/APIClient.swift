import Foundation
import Security

struct ActivationCodeResponse: Decodable {
    let activationCode: String
    let expiresIn: Int64
}

struct AppLoginResponse: Decodable {
    let accessToken: String
    let refreshToken: String
}

struct AppRefreshResponse: Decodable {
    let accessToken: String
    let refreshToken: String
}

/// Minimal Keychain-backed storage for the Matrix app session.
enum SessionTokenStore {
    private static let service = Bundle.main.bundleIdentifier ?? "online.matrix.ios"

    static var hasAccessToken: Bool {
        return read(account: "access_token") != nil
    }

    static func save(accessToken: String, refreshToken: String) {
        save(value: accessToken, account: "access_token")
        save(value: refreshToken, account: "refresh_token")
    }

    static func token(account: String) -> String? {
        return read(account: account)
    }

    private static func save(value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    private static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

/// Matrix service transport. The activation endpoints and JSON field names
/// below are mapped from the Android Retrofit interface and DTOs.
final class APIClient {
    static let shared = APIClient()

    let baseURL = URL(string: "https://iptv.matrix.online/server/load.php")!
    private let authBaseURL = URL(string: "https://tvapp.matrix.online")!
    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 45
        self.session = URLSession(configuration: configuration)
    }

    enum APIError: Error {
        case invalidResponse
        case httpStatus(Int)
        case transport(Error)
        case decoding(Error)
        case invalidURL
    }

    func requestActivation(appGUID: String,
                           completion: @escaping (Result<ActivationCodeResponse, APIError>) -> Void) {
        postJSON(path: "/api/v1/auth/app/activate",
                 body: ["app_guid": appGUID],
                 completion: completion)
    }

    func checkActivation(code: String,
                         completion: @escaping (Result<AppLoginResponse, APIError>) -> Void) {
        postJSON(path: "/api/v1/auth/app/activate/check",
                 body: ["activation_code": code],
                 completion: completion)
    }

    func refreshSession(completion: @escaping (Result<AppRefreshResponse, APIError>) -> Void) {
        guard let refresh = SessionTokenStore.token(account: "refresh_token"), !refresh.isEmpty else {
            completion(.failure(.invalidResponse))
            return
        }
        postJSON(path: "/api/v1/auth/app/refresh",
                 body: ["refresh_token": refresh]) { (result: Result<AppRefreshResponse, APIError>) in
            if case .success(let tokens) = result {
                SessionTokenStore.save(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken)
            }
            completion(result)
        }
    }

    /// The Android client requests archive links with these exact portal parameters.
    func fetchArchiveLink(channelID: String,
                          completion: @escaping (Result<URL, APIError>) -> Void) {
        let command = "auto /media/" + channelID + ".mpg"
        get(parameters: [
            "type": "tv_archive",
            "action": "create_link",
            "cmd": command,
            "JsHttpRequest": "1-xml"
        ]) { result in
            switch result {
            case .success(let data):
                do {
                    let root = try JSONSerialization.jsonObject(with: data, options: [])
                    let dictionary = root as? [String: Any]
                    let js = dictionary?["js"] as? [String: Any]
                    if let message = js?["error"] as? String, !message.isEmpty {
                        completion(.failure(.decoding(NSError(domain: "MatrixArchive", code: 2,
                            userInfo: [NSLocalizedDescriptionKey: message]))))
                        return
                    }
                    guard let link = js?["cmd"] as? String, !link.isEmpty,
                          let url = URL(string: link), let scheme = url.scheme,
                          ["http", "https"].contains(scheme.lowercased()) else {
                        completion(.failure(.decoding(NSError(domain: "MatrixArchive", code: 1,
                            userInfo: [NSLocalizedDescriptionKey: "Сервер не вернул корректную ссылку архива."]))))
                        return
                    }
                    completion(.success(url))
                } catch {
                    completion(.failure(.decoding(error)))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func postJSON<T: Decodable>(path: String,
                                        body: [String: String],
                                        completion: @escaping (Result<T, APIError>) -> Void) {
        guard let url = URL(string: path, relativeTo: authBaseURL)?.absoluteURL else {
            completion(.failure(.invalidURL))
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = SessionTokenStore.token(account: "access_token"), !token.isEmpty {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        }
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        } catch {
            completion(.failure(.decoding(error)))
            return
        }
        session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.transport(error)))
                return
            }
            guard let http = response as? HTTPURLResponse, let data = data else {
                completion(.failure(.invalidResponse))
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                completion(.failure(.httpStatus(http.statusCode)))
                return
            }
            do {
                let decoder = JSONDecoder()
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                completion(.success(try decoder.decode(T.self, from: data)))
            } catch {
                completion(.failure(.decoding(error)))
            }
        }.resume()
    }


    func fetchAllChannels(completion: @escaping (Result<[TVChannel], APIError>) -> Void) {
        get(parameters: ["type": "itv", "action": "get_all_channels"]) { result in
            switch result {
            case .success(let data):
                do {
                    let root = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
                    let js = root?["js"] as? [String: Any]
                    let rows = js?["data"] as? [[String: Any]] ?? []
                    let channels = rows.compactMap { self.makeChannel(from: $0) }
                    completion(.success(channels))
                } catch {
                    completion(.failure(.decoding(error)))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    func fetchGenres(completion: @escaping (Result<[Genre], APIError>) -> Void) {
        get(parameters: ["type": "itv", "action": "get_genres", "JsHttpRequest": "1-xml"]) { result in
            switch result {
            case .success(let data):
                do {
                    let root = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
                    let rows = root?["js"] as? [[String: Any]] ?? []
                    let genres = rows.compactMap { row -> Genre? in
                        guard let id = self.stringValue(row["id"]),
                              let title = self.stringValue(row["title"]) else { return nil }
                        return Genre(id: id, title: title,
                                     order: self.stringValue(row["number"]),
                                     alias: self.stringValue(row["alias"]))
                    }
                    completion(.success(genres))
                } catch {
                    completion(.failure(.decoding(error)))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }

    private func get(parameters: [String: String], allowRefresh: Bool = true,
                     completion: @escaping (Result<Data, APIError>) -> Void) {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            completion(.failure(.invalidURL))
            return
        }
        components.queryItems = parameters.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else {
            completion(.failure(.invalidURL))
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = SessionTokenStore.token(account: "access_token"), !token.isEmpty {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        }
        session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.transport(error)))
                return
            }
            guard let http = response as? HTTPURLResponse, let data = data else {
                completion(.failure(.invalidResponse))
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                if http.statusCode == 401 && allowRefresh {
                    self.refreshSession { refreshResult in
                        switch refreshResult {
                        case .success:
                            self.get(parameters: parameters, allowRefresh: false, completion: completion)
                        case .failure:
                            completion(.failure(.httpStatus(401)))
                        }
                    }
                } else {
                    completion(.failure(.httpStatus(http.statusCode)))
                }
                return
            }
            completion(.success(data))
        }.resume()
    }

    private func makeChannel(from row: [String: Any]) -> TVChannel? {
        guard let id = stringValue(row["id"]),
              let title = stringValue(row["name"]) else { return nil }
        let rawCommand = stringValue(row["cmd"]) ?? ""
        let command: String
        if rawCommand.hasPrefix("udp://@") {
            command = "http://unitv.matrix.online/udp/" + rawCommand.replacingOccurrences(of: "udp://@", with: "")
        } else if rawCommand.hasPrefix("udp://") {
            command = "http://unitv.matrix.online/udp/" + rawCommand.replacingOccurrences(of: "udp://", with: "")
        } else if rawCommand.hasPrefix("//") {
            command = String(rawCommand.dropFirst(2))
        } else {
            command = rawCommand
        }
        let streamURL = URL(string: command)
        return TVChannel(
            id: id,
            title: title,
            streamURL: streamURL,
            genreID: stringValue(row["tv_genre_id"]),
            number: Int(stringValue(row["number"]) ?? "") ?? 0,
            isHD: boolValue(row["hd"]),
            archiveEnabled: boolValue(row["enable_tv_archive"]),
            description: stringValue(row["descr"]),
            currentProgram: stringValue(row["cur_playing"])
        )
    }

    private func stringValue(_ value: Any?) -> String? {
        guard let value = value, !(value is NSNull) else { return nil }
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    private func boolValue(_ value: Any?) -> Bool {
        guard let value = value, !(value is NSNull) else { return false }
        if let number = value as? NSNumber { return number.intValue != 0 }
        if let string = value as? String {
            return ["1", "true", "yes"].contains(string.lowercased())
        }
        return false
    }

    /// IPTV form transport is retained for the portal API; operation names and
    /// request parameters are added only after the Android calls are verified.
    func post(parameters: [String: String],
              completion: @escaping (Result<Data, APIError>) -> Void) {
        var request = URLRequest(url: baseURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8",
                         forHTTPHeaderField: "Content-Type")
        if let token = SessionTokenStore.token(account: "access_token"), !token.isEmpty {
            request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        }
        var components = URLComponents()
        components.queryItems = parameters.map {
            URLQueryItem(name: $0.key, value: $0.value)
        }
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)

        session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.transport(error)))
                return
            }
            guard let http = response as? HTTPURLResponse, let data = data else {
                completion(.failure(.invalidResponse))
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                completion(.failure(.httpStatus(http.statusCode)))
                return
            }
            completion(.success(data))
        }.resume()
    }
}
