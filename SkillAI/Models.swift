import Foundation

struct RemoteModelConfig: Codable {
    let modelName: String
    let version: String
    let params: String
    let apiURL: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case modelName = "model_name"
        case version
        case params
        case apiURL = "api_url"
        case status
    }
}

struct HealthResponse: Codable {
    let status: String
    let model: String
    let params: String
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let role: String
    let content: String

    init(id: UUID = UUID(), role: String, content: String) {
        self.id = id
        self.role = role
        self.content = content
    }
}

struct ChatPayloadMessage: Codable {
    let role: String
    let content: String
}

struct ChatRequest: Codable {
    let history: [ChatPayloadMessage]
}

struct ChatResponse: Codable {
    let reply: String
}

struct MessageBlock: Identifiable {
    let id = UUID()
    let isCode: Bool
    let language: String
    let text: String
}
