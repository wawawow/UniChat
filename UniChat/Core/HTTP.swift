import Foundation

/// Ошибка чата с человекочитаемым русским описанием.
struct ChatError: LocalizedError {
    let message: String

    var errorDescription: String? { return message }

    static func http(status: Int, body: String) -> ChatError {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let snippet = trimmed.count > 500 ? String(trimmed.prefix(500)) + "…" : trimmed

        let hint: String
        switch status {
        case 400:
            hint = "Penyedia menolak permintaan (400). Periksa nama model dan parameter."
        case 401:
            hint = "API key tidak valid atau belum diisi (401)."
        case 402:
            hint = "Saldo pada akun penyedia habis (402)."
        case 403:
            hint = "Akses ditolak (403). Periksa API key dan ketersediaan model."
        case 404:
            hint = "Tidak ditemukan (404). Periksa Base URL dan nama model."
        case 429:
            hint = "Terlalu banyak permintaan atau batas limit tercapai (429). Coba lagi nanti."
        case 500...599:
            hint = "Kesalahan di sisi penyedia (HTTP \(status))."
        default:
            hint = "HTTP \(status)."
        }

        return ChatError(message: snippet.isEmpty ? hint : hint + "\n\n" + snippet)
    }

    static func network(_ error: Error) -> ChatError {
        let nsError = error as NSError
        guard nsError.domain == NSURLErrorDomain else {
            return ChatError(message: "Kesalahan: \(nsError.localizedDescription)")
        }

        switch nsError.code {
        case NSURLErrorNotConnectedToInternet:
            return ChatError(message: "Tidak ada koneksi internet.")
        case NSURLErrorTimedOut:
            return ChatError(message: "Waktu koneksi habis. Periksa jaringan atau relay.")
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
            return ChatError(message: "Server tidak ditemukan. Domain mungkin diblokir — atur relay (lihat Pengaturan).")
        case NSURLErrorCannotConnectToHost:
            return ChatError(message: "Gagal terhubung ke server. Mungkin diblokir atau tidak tersedia. Gunakan relay.")
        case NSURLErrorNetworkConnectionLost:
            return ChatError(message: "Koneksi terputus. Silakan coba lagi.")
        case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted:
            return ChatError(message: "Kesalahan TLS/sertifikat. Periksa alamat relay.")
        case NSURLErrorCancelled:
            return ChatError(message: "Permintaan dibatalkan.")
        default:
            return ChatError(message: "Kesalahan jaringan: \(nsError.localizedDescription)")
        }
    }
}

/// Запрос, который можно отменить.
protocol CancellableTask: AnyObject {
    func cancel()
}

/// Разбирает SSE-поток (text/event-stream) и обычный JSON-ответ.
final class StreamingSession: NSObject, URLSessionDataDelegate, CancellableTask {

    private var session: URLSession?
    private var task: URLSessionDataTask?

    private var onEvent: ((String) -> Void)?
    private var onFinish: ((Error?) -> Void)?
    /// Заголовки ответа — используются для баланса/квоты AnyModel.
    var onResponseHeaders: ((HTTPURLResponse) -> Void)?

    private var buffer = Data()
    private var rawBody = Data()
    private var eventLines: [String] = []

    private var isSSE = false
    private var statusCode = 0
    private var finished = false
    private var dispatchDataPerLine = false

    func start(request: URLRequest,
               dispatchDataPerLine: Bool = false,
               onEvent: @escaping (String) -> Void,
               onFinish: @escaping (Error?) -> Void) {

        self.onEvent = onEvent
        self.onFinish = onFinish
        self.dispatchDataPerLine = dispatchDataPerLine

        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 120
        configuration.timeoutIntervalForResource = 900
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData

        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .userInitiated

        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
        self.session = session

        let task = session.dataTask(with: request)
        self.task = task
        task.resume()
    }

    func cancel() {
        finish(ChatError(message: "Permintaan dibatalkan."))
    }

    private func finish(_ error: Error?) {
        guard !finished else { return }
        finished = true

        task?.cancel()
        task = nil
        session?.invalidateAndCancel()
        session = nil

        let callback = onFinish
        onFinish = nil
        onEvent = nil

        callback?(error)
    }

    // MARK: - URLSessionDataDelegate

    func urlSession(_ session: URLSession,
                    dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {

        if let http = response as? HTTPURLResponse {
            statusCode = http.statusCode
            var contentType = ""
            for (key, value) in http.allHeaderFields {
                if let name = key as? String,
                   name.caseInsensitiveCompare("Content-Type") == .orderedSame,
                   let text = value as? String {
                    contentType = text.lowercased()
                    break
                }
            }
            isSSE = contentType.contains("text/event-stream")
            onResponseHeaders?(http)
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard !finished else { return }

        if statusCode >= 400 {
            rawBody.append(data)
            return
        }

        if isSSE {
            buffer.append(data)
            processBuffer()
        } else {
            rawBody.append(data)
        }
    }

    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    didCompleteWithError error: Error?) {

        guard !finished else { return }

        if let error = error {
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                finish(nil)
            } else {
                finish(ChatError.network(error))
            }
            return
        }

        if statusCode >= 400 {
            let body = String(data: rawBody, encoding: .utf8) ?? ""
            finish(ChatError.http(status: statusCode, body: body))
            return
        }

        if isSSE {
            flushRemainingBuffer()
            dispatchEvent()
            finish(nil)
        } else {
            if let text = String(data: rawBody, encoding: .utf8), !text.isEmpty {
                onEvent?(text)
            }
            finish(nil)
        }
    }

    // MARK: - SSE parsing

    private func processBuffer() {
        while let newline = buffer.firstIndex(of: 0x0A) {
            var lineData = buffer[buffer.startIndex..<newline]
            if lineData.last == 0x0D {
                lineData = lineData.dropLast()
            }
            let line = String(decoding: lineData, as: UTF8.self)
            let end = buffer.index(after: newline)
            buffer.removeSubrange(buffer.startIndex..<end)
            handle(line: line)
        }
    }

    private func flushRemainingBuffer() {
        guard !buffer.isEmpty else { return }
        let text = String(decoding: buffer, as: UTF8.self)
        buffer.removeAll()
        for line in text.components(separatedBy: "\n") {
            handle(line: line.replacingOccurrences(of: "\r", with: ""))
        }
    }

    private func handle(line: String) {
        if line.isEmpty {
            dispatchEvent()
            return
        }
        if line.hasPrefix(":") {
            return
        }
        if line.hasPrefix("data:") {
            var value = String(line.dropFirst(5))
            if value.hasPrefix(" ") { value.removeFirst() }
            eventLines.append(value)
            if dispatchDataPerLine {
                dispatchEvent()
            }
            return
        }
        // event:, id:, retry: — игнорируем
    }

    private func dispatchEvent() {
        guard !eventLines.isEmpty else { return }
        let payload = eventLines.joined(separator: "\n")
        eventLines.removeAll()
        guard !payload.isEmpty else { return }
        onEvent?(payload)
    }
}
