import Foundation

protocol Theodolite { func shoot(deviceID: String) async throws -> [String: Any] }

final class SiteTheodolite: NSObject, Theodolite {
    private final class Collector: NSObject, URLSessionDataDelegate {
        private var buffer = Data()
        private var statusCode: Int = 0
        private let finish: (Result<(Data, Int), Error>) -> Void
        private var settled = false

        init(finish: @escaping (Result<(Data, Int), Error>) -> Void) {
            self.finish = finish
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            if let http = response as? HTTPURLResponse {
                statusCode = http.statusCode
            }
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            buffer.append(data)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            guard !settled else { return }
            settled = true
            if let error = error {
                finish(.failure(error))
            } else {
                finish(.success((buffer, statusCode)))
            }
        }
    }

    private func escape(_ raw: String) -> String {
        raw.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? raw
    }

    private func makeRequest(deviceID: String) throws -> URLRequest {
        let stem = "https://gcdsdk.appsflyer.com/install_data/v4.0/id\(Site.appCode)"
        let key = escape(Site.theodoliteKey)
        let device = escape(deviceID)
        guard let url = URL(string: "\(stem)?devkey=\(key)&device_id=\(device)") else {
            throw Hazard.bentCoupler(at: "SiteTheodolite.url")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    func shoot(deviceID: String) async throws -> [String: Any] {
        let request = try makeRequest(deviceID: deviceID)

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 90
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil

        let (payload, status): (Data, Int) = try await withCheckedThrowingContinuation { continuation in
            var resumed = false
            let collector = Collector { result in
                guard !resumed else { return }
                resumed = true
                continuation.resume(with: result)
            }
            let session = URLSession(configuration: config, delegate: collector, delegateQueue: nil)
            let task = session.dataTask(with: request)
            task.resume()
            session.finishTasksAndInvalidate()
        }

        guard (200...299).contains(status) else {
            throw Hazard.dropout(stage: "SiteTheodolite.shoot")
        }

        guard let object = try? JSONSerialization.jsonObject(with: payload, options: []),
              let dictionary = object as? [String: Any] else {
            throw Hazard.debris(at: "SiteTheodolite.parse")
        }

        return dictionary
    }
}
