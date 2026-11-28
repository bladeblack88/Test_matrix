import Foundation

/// Transport layer only. Typed Matrix API operations must be added after
/// the Android activation/authentication sequence has been fully mapped.
final class APIClient {
    static let shared = APIClient()

    let baseURL = URL(string: "https://iptv.matrix.online/server/load.php")!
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
    }

    func post(parameters: [String: String],
              completion: @escaping (Result<Data, APIError>) -> Void) {
        var request = URLRequest(url: baseURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8",
                         forHTTPHeaderField: "Content-Type")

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
