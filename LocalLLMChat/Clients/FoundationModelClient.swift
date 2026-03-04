import Foundation
import FoundationModels

// MARK: - FoundationModelClient

/// Apple Intelligence（FoundationModels フレームワーク）を直接利用するクライアント。
/// tattn/LocalLLMClient の LocalLLMClientFoundationModels 実装を参考に独自実装。
/// ダウンロード不要・完全 on-device で動作する。
@available(iOS 26.0, *)
final actor FoundationModelClient {

    private let model: SystemLanguageModel = .default

    // MARK: - Availability

    var isAvailable: Bool {
        if case .available = model.availability { return true }
        return false
    }

    func checkAvailability() throws {
        if case .unavailable(let reason) = model.availability {
            throw FoundationModelError.unavailable(reason)
        }
    }

    // MARK: - Generation

    /// チャット履歴を受け取り、ストリーミングで応答テキストを返す。
    /// 会話履歴は Transcript に変換してセッションへ渡す。
    func streamResponse(to messages: [ChatMessage]) async throws -> AsyncStream<String> {
        if case .unavailable(let reason) = model.availability {
            throw FoundationModelError.unavailable(reason)
        }

        guard let lastMessage = messages.last else {
            return AsyncStream { $0.finish() }
        }

        // 最後以外を Transcript（会話履歴）に変換
        let entries: [Transcript.Entry] = messages.dropLast().compactMap { makeEntry(from: $0) }
        let transcript = Transcript(entries: entries)

        // 最後のメッセージを Prompt として渡す
        let prompt = Prompt { lastMessage.content }
        let session = LanguageModelSession(model: model, transcript: transcript)

        return AsyncStream { continuation in
            let task = Task {
                do {
                    // content は累積テキストなので差分だけ yield する
                    var position: String.Index?
                    for try await partial in session.streamResponse(to: prompt, options: GenerationOptions()) {
                        let start = position ?? partial.content.startIndex
                        let chunk = String(partial.content[start...])
                        if !chunk.isEmpty {
                            continuation.yield(chunk)
                        }
                        position = partial.content.endIndex
                    }
                } catch {
                    // 生成中のエラーは無視して終了
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - Private

    private func makeEntry(from message: ChatMessage) -> Transcript.Entry? {
        let content = message.content
        switch message.role {
        case .user:
            return .prompt(.init(
                segments: [.text(.init(content: content))],
                options: GenerationOptions()
            ))
        case .assistant:
            return .response(.init(
                assetIDs: [],
                segments: [.text(.init(content: content))]
            ))
        }
    }
}

// MARK: - Error

@available(iOS 26.0, *)
enum FoundationModelError: LocalizedError {
    case unavailable(SystemLanguageModel.Availability.UnavailableReason)

    var errorDescription: String? {
        "Apple Intelligence が利用できません（設定 > Apple Intelligence を確認してください）"
    }
}
