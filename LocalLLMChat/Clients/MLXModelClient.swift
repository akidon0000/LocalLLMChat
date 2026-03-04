import Foundation
import MLX
import MLXLLM
import MLXLMCommon

// MARK: - MLXModelClient

/// MLX モデルとのやりとりを直接実装したクライアント。
/// tattn/LocalLLMClient の LocalLLMClientMLX 実装を参考に、mlx-swift-lm を独自で利用する。
final actor MLXModelClient {

    private var modelContainer: ModelContainer?
    private let generateParameters: GenerateParameters

    init(temperature: Float = 0.6, topP: Float = 1.0, maxTokens: Int? = nil) {
        self.generateParameters = GenerateParameters(
            maxTokens: maxTokens,
            temperature: temperature,
            topP: topP
        )
    }

    // MARK: - Model Loading

    /// HuggingFace ID を指定して MLX モデルをロードする。
    /// mlx-swift-lm の LLMModelFactory がダウンロード・キャッシュを自動管理する。
    func load(
        id: String,
        onProgress: @Sendable @escaping (Double) -> Void = { _ in }
    ) async throws {
        // GPU キャッシュを 20MB に制限（LocalLLMClientMLX と同設定）
        MLX.Memory.cacheLimit = 20 * 1024 * 1024
        // 乱数シードを現在時刻で初期化
        MLXRandom.seed(UInt64(Date.timeIntervalSinceReferenceDate * 1000))

        let configuration = ModelConfiguration(id: id)
        modelContainer = try await LLMModelFactory.shared.loadContainer(
            configuration: configuration
        ) { progress in
            onProgress(progress.fractionCompleted)
        }
    }

    /// ローカルディレクトリから MLX モデルをロードする。
    func load(
        from url: URL,
        onProgress: @Sendable @escaping (Double) -> Void = { _ in }
    ) async throws {
        MLX.Memory.cacheLimit = 20 * 1024 * 1024
        MLXRandom.seed(UInt64(Date.timeIntervalSinceReferenceDate * 1000))

        let configuration = ModelConfiguration(directory: url)
        modelContainer = try await LLMModelFactory.shared.loadContainer(
            configuration: configuration
        ) { progress in
            onProgress(progress.fractionCompleted)
        }
    }

    // MARK: - Generation

    /// チャット履歴を受け取り、ストリーミングで応答テキストを返す。
    func streamResponse(to messages: [ChatMessage]) async throws -> AsyncStream<String> {
        guard let modelContainer else {
            throw MLXModelError.modelNotLoaded
        }

        // ChatMessage → Chat.Message に変換（switch で Equatable を回避）
        let chatMessages = messages.map { msg -> Chat.Message in
            let chatRole: Chat.Message.Role
            switch msg.role {
            case .user:      chatRole = .user
            case .assistant: chatRole = .assistant
            }
            return Chat.Message(role: chatRole, content: msg.content)
        }

        // UserInput を組み立て（Qwen 系の thinking モードを無効化）
        let userInput = UserInput(
            chat: chatMessages,
            additionalContext: ["enable_thinking": false]
        )

        // トークナイズ
        let lmInput = try await modelContainer.prepare(input: userInput)

        // 生成ストリームを開始
        let generationStream = try await modelContainer.generate(
            input: lmInput,
            parameters: generateParameters
        )

        return AsyncStream { continuation in
            let task = Task {
                for await event in generationStream {
                    if case .chunk(let text) = event {
                        continuation.yield(text)
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func unload() {
        modelContainer = nil
    }
}

// MARK: - Error

enum MLXModelError: LocalizedError {
    case modelNotLoaded

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "MLX モデルが読み込まれていません"
        }
    }
}
