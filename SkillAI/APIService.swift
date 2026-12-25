import Foundation

@MainActor
final class APIService: ObservableObject {
    @Published var githubConfigURL: String {
        didSet {
            UserDefaults.standard.set(githubConfigURL, forKey: "skill_github_config_url")
        }
    }

    @Published var config: RemoteModelConfig?
    @Published var isOnline: Bool = false
    @Published var isConnecting: Bool = false
    @Published var isSending: Bool = false
    @Published var statusMessage: String = "Нажми «Подгрузить модель»"
    @Published var messages: [ChatMessage] = []

    private let session: URLSession

    init() {
        let saved = UserDefaults.standard.string(forKey: "skill_github_config_url")
        self.githubConfigURL = saved ?? "https://raw.githubusercontent.com/ТВОЙ_НИК/skill-ai-ios/main/model_config.json"

        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 180
        cfg.timeoutIntervalForResource = 180
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: cfg)
    }

    func loadModelFromGitHub() async {
        isConnecting = true
        isOnline = false
        statusMessage = "Читаю model_config.json с GitHub..."

        let separator = githubConfigURL.contains("?") ? "&" : "?"
        let nocacheURLString = "\(githubConfigURL)\(separator)t=\(Int(Date().timeIntervalSince1970))"

        guard let url = URL(string: nocacheURLString) else {
            statusMessage = "Неверная ссылка на GitHub конфиг"
            isConnecting = false
            return
        }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                statusMessage = "Не удалось скачать конфиг с GitHub"
                isConnecting = false
                return
            }

            let decoded = try JSONDecoder().decode(RemoteModelConfig.self, from: data)
            self.config = decoded
            statusMessage = "Подключаюсь к \(decoded.modelName)..."

            try await checkServerHealth(apiURL: decoded.apiURL)
        } catch {
            statusMessage = "Ошибка загрузки: \(error.localizedDescription)"
            isOnline = false
        }

        isConnecting = false
    }

    private func checkServerHealth(apiURL: String) async throws {
        let cleanBase = apiURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/health") else {
            statusMessage = "Кривой api_url в model_config.json"
            return
        }

        var req = URLRequest(url: url)
        req.timeoutInterval = 15

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            statusMessage = "Сервер модели оффлайн (запусти server_skill.py в Colab)"
            isOnline = false
            return
        }

        let health = try JSONDecoder().decode(HealthResponse.self, from: data)
        if health.status == "ready" {
            isOnline = true
            statusMessage = "\(health.model) • \(health.params) • Онлайн"
        } else {
            isOnline = false
            statusMessage = "Модель ещё загружается на сервере..."
        }
    }

    func sendMessage(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        guard let apiURL = config?.apiURL, isOnline else {
            messages.append(ChatMessage(role: "assistant", content: "Модель не подключена. Запусти server_skill.py в Colab и нажми кнопку обновления вверху."))
            return
        }

        messages.append(ChatMessage(role: "user", content: trimmed))
        isSending = true

        let cleanBase = apiURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: "\(cleanBase)/chat") else {
            isSending = false
            return
        }

        let recentHistory = messages.suffix(8).map {
            ChatPayloadMessage(role: $0.role, content: $0.content)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONEncoder().encode(ChatRequest(history: recentHistory))
            let (data, response) = try await session.data(for: request)

            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                messages.append(ChatMessage(role: "assistant", content: "Сервер вернул ошибку. Проверь вкладку Google Colab."))
                isSending = false
                return
            }

            let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
            messages.append(ChatMessage(role: "assistant", content: decoded.reply))
        } catch {
            messages.append(ChatMessage(role: "assistant", content: "Ошибка связи: \(error.localizedDescription)"))
            isOnline = false
            statusMessage = "Соединение потеряно — обнови конфиг"
        }

        isSending = false
    }

    func clearChat() {
        messages.removeAll()
    }
}
