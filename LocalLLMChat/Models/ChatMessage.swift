import Foundation

struct ChatMessage: Identifiable, Sendable {
    let id = UUID()
    let role: Role
    var content: String

    enum Role: Sendable {
        case user
        case assistant
    }
}
