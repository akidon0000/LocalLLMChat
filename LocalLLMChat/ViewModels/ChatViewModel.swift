import SwiftUI
import Darwin
import FoundationModels

// MARK: - ViewModel

@MainActor
@Observable
final class ChatViewModel {
    var messages: [ChatMessage] = []
    var inputText = ""
    var selectedModel: LLMModelInfo
    var isGenerating = false
    var isDownloading = false
    var downloadProgress: Double = 0
    var statusText = ""
    var memoryUsageText = ""

    // https://huggingface.co/models?p=1&sort=created&search=mlx-community
    let availableModels: [LLMModelInfo] = [
        LLMModelInfo(
            id: "apple-intelligence",
            name: "Apple Intelligence",
            sizeDescription: "on-device",
            backend: .foundationModel
        ),
        LLMModelInfo(
            id: "qwen3.5-0.8b-4bit",
            name: "Qwen3.5 0.8B 4bit",
            sizeDescription: "625 MB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-0.8B-4bit")
        ),
        LLMModelInfo(
            id: "qwen3.5-0.8b-6bit",
            name: "Qwen3.5 0.8B 6bit",
            sizeDescription: "813 MB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-0.8B-6bit")
        ),
        LLMModelInfo(
            id: "qwen3.5-0.8b-8bit",
            name: "Qwen3.5 0.8B 8bit",
            sizeDescription: "1 GB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-0.8B-8bit")
        ),
        LLMModelInfo(
            id: "qwen3.5-2b-4bit",
            name: "Qwen3.5 2B 4bit",
            sizeDescription: "1.72 GB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-2B-4bit")
        ),
        LLMModelInfo(
            id: "qwen3.5-2b-6bit",
            name: "Qwen3.5 2B 6bit",
            sizeDescription: "2.19 GB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-2B-6bit")
        ),
        LLMModelInfo(
            id: "qwen3.5-2b-8bit",
            name: "Qwen3.5 2B 8bit",
            sizeDescription: "2.66 GB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-2B-8bit")
        ),
        LLMModelInfo(
            id: "Qwen3.5-4B-MLX-4bit",
            name: "Qwen3.5 4B MLX 4bit",
            sizeDescription: "3.03 GB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-4B-MLX-4bit")
        ),
        LLMModelInfo(
            id: "Qwen3.5-4B-MLX-2bit",
            name: "Qwen3.5 4B MLX 2bit",
            sizeDescription: "1.72 GB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-2B-MLX-4bit")
        ),
        LLMModelInfo(
            id: "Qwen3.5-0.B-MLX-4bit",
            name: "Qwen3.5 0.8B MLX 4bit",
            sizeDescription: "625 MB",
            backend: .mlx(huggingFaceId: "mlx-community/Qwen3.5-0.8B-MLX-4bit")
        ),
        
        
    ]

    private var mlxClient: MLXModelClient?
    @available(iOS 26.0, *)
    private var _foundationClient: FoundationModelClient?
    @available(iOS 26.0, *)
    private var foundationClient: FoundationModelClient {
        if _foundationClient == nil { _foundationClient = FoundationModelClient() }
        return _foundationClient!
    }

    private var modelLoaded = false
    private var generateTask: Task<Void, Never>?
    nonisolated(unsafe) private var memoryTimer: Timer?

    init() {
        selectedModel = availableModels[0]
        startMemoryMonitoring()
    }

    deinit {
        memoryTimer?.invalidate()
    }

    // MARK: - Memory Monitoring

    private func startMemoryMonitoring() {
        memoryTimer?.invalidate()
        updateMemoryUsage()
        memoryTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.updateMemoryUsage() }
        }
    }

    private func updateMemoryUsage() {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size) / 4
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }
        let usedMB = Double(info.resident_size) / 1_048_576
        let percent = Double(info.resident_size) / Double(ProcessInfo.processInfo.physicalMemory) * 100
        memoryUsageText = String(format: "%.0f MB / %.1f%%", usedMB, percent)
    }

    // MARK: - Model Loading

    func loadModel() async {
        modelLoaded = false
        isDownloading = false
        downloadProgress = 0
        statusText = "\(selectedModel.name) を読み込み中..."
        isGenerating = true

        do {
            switch selectedModel.backend {
            case .mlx(let huggingFaceId):
                let newClient = MLXModelClient(temperature: 0.6, topP: 1.0)
                isDownloading = true
                try await newClient.load(id: huggingFaceId) { [weak self] progress in
                    Task { @MainActor [weak self] in
                        self?.downloadProgress = progress
                    }
                }
                mlxClient = newClient

            case .foundationModel:
                if #available(iOS 26.0, *) {
                    try await foundationClient.checkAvailability()
                }
            }

            modelLoaded = true
            isDownloading = false
            statusText = "\(selectedModel.name) 準備完了"
        } catch {
            modelLoaded = false
            isDownloading = false
            statusText = "読み込みエラー: \(error.localizedDescription)"
        }

        isGenerating = false
    }

    func switchModel(to model: LLMModelInfo) async {
        generateTask?.cancel()
        generateTask = nil
        modelLoaded = false
        selectedModel = model
        await mlxClient?.unload()
        mlxClient = nil
        messages = []
        await loadModel()
    }

    // MARK: - Chat

    func sendMessage() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isGenerating else { return }

        inputText = ""
        isGenerating = true
        messages.append(ChatMessage(role: .user, content: text))

        generateTask = Task {
            await generate()
        }
    }

    func stopGenerating() {
        generateTask?.cancel()
        generateTask = nil
        isGenerating = false
    }

    func clearMessages() {
        messages = []
    }

    // MARK: - Generation

    private func generate() async {
        // モデル未ロード時はロードを試みる
        if !modelLoaded {
            await loadModel()
        }
        guard modelLoaded else {
            isGenerating = false
            return
        }

        isGenerating = true

        let assistantMessage = ChatMessage(role: .assistant, content: "")
        messages.append(assistantMessage)
        let idx = messages.count - 1

        do {
            let history = Array(messages.dropLast())

            switch selectedModel.backend {
            case .mlx:
                guard let mlxClient else { throw GenerateError.clientNotReady }
                try await mlxClient.generateResponse(to: history) { [weak self] text in
                    guard let self, !Task.isCancelled else { return }
                    self.messages[idx].content += text
                }

            case .foundationModel:
                if #available(iOS 26.0, *) {
                    let stream = try await foundationClient.streamResponse(to: history)
                    for await chunk in stream {
                        if Task.isCancelled { break }
                        messages[idx].content += chunk
                    }
                } else {
                    throw GenerateError.clientNotReady
                }
            }
        } catch {
            if !Task.isCancelled {
                messages[idx].content += "\n[Error: \(error.localizedDescription)]"
            }
        }

        isGenerating = false
        statusText = selectedModel.name
    }
}

// MARK: - Error

private enum GenerateError: LocalizedError {
    case clientNotReady
    var errorDescription: String? { "クライアントが準備できていません" }
}
