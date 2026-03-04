import Foundation

struct LLMModelInfo: Identifiable, Sendable {
    let id: String
    let name: String
    let sizeDescription: String
    let backend: Backend

    enum Backend: Sendable {
        case mlx(huggingFaceId: String)
        case foundationModel
    }
}

extension LLMModelInfo: Hashable {
    static func == (lhs: LLMModelInfo, rhs: LLMModelInfo) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
