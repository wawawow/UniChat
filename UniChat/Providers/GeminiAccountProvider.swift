import Foundation

/// Gemini через обычный веб-аккаунт gemini.google.com.
///
/// Запросы выполняются внутри залогиненного WKWebView: так WebKit сам
/// отправляет cookie Google, включая HttpOnly-сессии, которые недоступны
/// обычному URLSession.
final class GeminiAccountProvider: ChatProvider {

    let config: ProviderConfig

    init(config: ProviderConfig) {
        self.config = config
    }

    private var ready: Bool {
        return config.accountConnected
    }

    func streamChat(_ chat: ChatRequest,
                    onDelta: @escaping (String) -> Void,
                    onFinish: @escaping (Error?) -> Void) -> CancellableTask? {

        guard ready else {
            onFinish(ChatError(message: "Masuk ke akun Gemini di pengaturan penyedia."))
            return nil
        }

        if chat.usableMessages.contains(where: { !$0.attachments.isEmpty }) {
            onFinish(ChatError(message: "Foto dan berkas tidak tersedia di mode login akun. Gunakan penyedia API — OpenRouter, AnyModel, atau Gemini API."))
            return nil
        }

        let prompt = AccountPrompt.build(chat)
        guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            onFinish(ChatError(message: "Permintaan ke Gemini kosong."))
            return nil
        }

        let rawModel = chat.model.isEmpty ? config.model : chat.model
        let model = GeminiModelOption.from(rawModel)

        return GeminiWebSession.shared.stream(prompt: prompt,
                                              model: model,
                                              onDelta: onDelta,
                                              onFinish: onFinish)
    }

    func testConnection(completion: @escaping (Result<String, Error>) -> Void) {
        guard ready else {
            completion(.failure(ChatError(message: "Silakan login ke akun Gemini.")))
            return
        }

        GeminiWebSession.shared.testConnection { result in
            switch result {
            case .success(let message):
                DispatchQueue.main.async {
                    if var current = AppSettings.shared.provider(id: self.config.id) {
                        current.accountConnected = true
                        AppSettings.shared.upsert(current)
                    }
                    completion(.success(message))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
}
