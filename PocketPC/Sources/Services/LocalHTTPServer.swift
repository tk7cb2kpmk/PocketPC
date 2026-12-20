import Foundation
import Network

final class LocalHTTPServer {
    private let queue = DispatchQueue(label: "com.pocketpc.localhttp")
    private var listener: NWListener?
    private let rootDirectory: URL
    private(set) var port: UInt16 = 0

    init(rootDirectory: URL) {
        self.rootDirectory = rootDirectory.standardizedFileURL
    }

    deinit {
        stop()
    }

    func start(completion: @escaping (Result<URL, Error>) -> Void) {
        stop()

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let nwListener = try NWListener(using: params, on: .any)
            self.listener = nwListener

            var didComplete = false
            let finish: (Result<URL, Error>) -> Void = { result in
                guard !didComplete else { return }
                didComplete = true
                DispatchQueue.main.async {
                    completion(result)
                }
            }

            nwListener.stateUpdateHandler = { [weak self] state in
                guard let self = self else { return }
                switch state {
                case .ready:
                    if let assignedPort = nwListener.port?.rawValue {
                        self.port = assignedPort
                        if let url = URL(string: "http://127.0.0.1:\(assignedPort)/") {
                            finish(.success(url))
                        } else {
                            finish(.failure(LocalServerError.invalidURL))
                        }
                    } else {
                        finish(.failure(LocalServerError.portUnavailable))
                    }
                case .failed(let error):
                    finish(.failure(error))
                default:
                    break
                }
            }

            nwListener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection: connection)
            }

            nwListener.start(queue: queue)
        } catch {
            DispatchQueue.main.async {
                completion(.failure(error))
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        port = 0
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, _, error in
            guard let self = self, error == nil, let data = data, !data.isEmpty else {
                connection.cancel()
                return
            }

            guard let requestString = String(data: data, encoding: .utf8),
                  let firstLine = requestString.split(separator: "\r\n").first else {
                self.sendResponse(connection: connection, status: "400 Bad Request", mimeType: "text/plain", body: Data("Bad Request".utf8), headOnly: false, contentEncoding: nil)
                return
            }

            let parts = firstLine.split(separator: " ")
            guard parts.count >= 2 else {
                self.sendResponse(connection: connection, status: "400 Bad Request", mimeType: "text/plain", body: Data("Bad Request".utf8), headOnly: false, contentEncoding: nil)
                return
            }

            let method = String(parts[0]).uppercased()
            guard method == "GET" || method == "HEAD" else {
                self.sendResponse(connection: connection, status: "405 Method Not Allowed", mimeType: "text/plain", body: Data("Method Not Allowed".utf8), headOnly: false, contentEncoding: nil)
                return
            }

            let rawTarget = String(parts[1])
            let pathWithoutQuery = rawTarget.split(separator: "?", maxSplits: 1).first.map(String.init) ?? "/"
            let decodedPath = pathWithoutQuery.removingPercentEncoding ?? pathWithoutQuery
            let sanitized = decodedPath == "/" ? "index.html" : decodedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

            let fileURL = self.rootDirectory.appendingPathComponent(sanitized).standardizedFileURL
            let rootPath = self.rootDirectory.path
            guard fileURL.path == rootPath || fileURL.path.hasPrefix(rootPath + "/") else {
                self.sendResponse(connection: connection, status: "403 Forbidden", mimeType: "text/plain", body: Data("Forbidden".utf8), headOnly: method == "HEAD", contentEncoding: nil)
                return
            }

            var targetURL = fileURL
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: targetURL.path, isDirectory: &isDir), isDir.boolValue {
                targetURL = targetURL.appendingPathComponent("index.html")
            }

            guard FileManager.default.fileExists(atPath: targetURL.path),
                  let fileData = try? Data(contentsOf: targetURL, options: [.mappedIfSafe]) else {
                self.sendResponse(connection: connection, status: "404 Not Found", mimeType: "text/plain", body: Data("Not Found".utf8), headOnly: method == "HEAD", contentEncoding: nil)
                return
            }

            let (mime, encoding) = Self.mimeTypeAndEncoding(for: targetURL)
            self.sendResponse(
                connection: connection,
                status: "200 OK",
                mimeType: mime,
                body: fileData,
                headOnly: method == "HEAD",
                contentEncoding: encoding
            )
        }
    }

    private func sendResponse(
        connection: NWConnection,
        status: String,
        mimeType: String,
        body: Data,
        headOnly: Bool,
        contentEncoding: String?
    ) {
        var headers = [
            "HTTP/1.1 \(status)",
            "Content-Type: \(mimeType)",
            "Content-Length: \(body.count)",
            "Cache-Control: no-store",
            "Cross-Origin-Opener-Policy: same-origin",
            "Cross-Origin-Embedder-Policy: require-corp",
            "Access-Control-Allow-Origin: *",
            "Connection: close"
        ]
        if let contentEncoding = contentEncoding {
            headers.append("Content-Encoding: \(contentEncoding)")
        }

        let headerString = headers.joined(separator: "\r\n") + "\r\n\r\n"
        var response = Data(headerString.utf8)
        if !headOnly {
            response.append(body)
        }

        connection.send(content: response, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private static func mimeTypeAndEncoding(for url: URL) -> (String, String?) {
        let lower = url.lastPathComponent.lowercased()
        var encoding: String?
        var effectiveName = lower

        if lower.hasSuffix(".gz") {
            encoding = "gzip"
            effectiveName = String(lower.dropLast(3))
        } else if lower.hasSuffix(".br") {
            encoding = "br"
            effectiveName = String(lower.dropLast(3))
        }

        let ext = (effectiveName as NSString).pathExtension
        let mime: String
        switch ext {
        case "html", "htm": mime = "text/html; charset=utf-8"
        case "js", "mjs": mime = "application/javascript; charset=utf-8"
        case "css": mime = "text/css; charset=utf-8"
        case "json": mime = "application/json; charset=utf-8"
        case "wasm": mime = "application/wasm"
        case "png": mime = "image/png"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "gif": mime = "image/gif"
        case "svg": mime = "image/svg+xml"
        case "ico": mime = "image/x-icon"
        case "webp": mime = "image/webp"
        case "mp3": mime = "audio/mpeg"
        case "ogg": mime = "audio/ogg"
        case "wav": mime = "audio/wav"
        case "mp4": mime = "video/mp4"
        case "woff": mime = "font/woff"
        case "woff2": mime = "font/woff2"
        case "ttf": mime = "font/ttf"
        case "data", "unityweb", "bin": mime = "application/octet-stream"
        case "txt", "xml": mime = "text/plain; charset=utf-8"
        default: mime = "application/octet-stream"
        }

        return (mime, encoding)
    }
}

enum LocalServerError: LocalizedError {
    case invalidURL
    case portUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Failed to construct loopback URL."
        case .portUnavailable: return "Failed to assign a local loopback port."
        }
    }
}
