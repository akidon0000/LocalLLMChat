# LocalLLMChat

An iOS app for chatting with local LLMs on-device. Supports MLX models (auto-downloaded from Hugging Face) and Apple Intelligence (Foundation Models).

## Features

- On-device inference via [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm)
- Apple Intelligence (Foundation Models) support
- Model auto-download from Hugging Face
- Model switching
- Streaming responses
- Real-time memory usage display
- Stop generation mid-stream
- Clear conversation history

## Requirements

- iOS 26.0+
- Xcode 26.0+

> Apple Intelligence requires a device with iOS 26.0+ and Apple Intelligence enabled in Settings.

## Setup

### 1. Clone the repository

```bash
git clone https://github.com/akidon0000/LocalLLMChat.git
cd LocalLLMChat
```

### 2. Build and run

Open `LocalLLMChat.xcodeproj` in Xcode and run on a real device.

MLX models are automatically downloaded from Hugging Face on first use. No manual model placement is needed.

### Adding a model

Add an entry to `availableModels` in `LocalLLMChat/ViewModels/ChatViewModel.swift`:

```swift
LLMModelInfo(
    id: "your-model-id",
    name: "Display Name",
    sizeDescription: "~X.X GB",
    backend: .mlx(huggingFaceId: "org/model-id")
)
```

## Project Structure

```
LocalLLMChat/
├── LocalLLMChat/
│   ├── LocalLLMChatApp.swift
│   ├── Clients/
│   │   ├── FoundationModelClient.swift  # Apple Intelligence backend
│   │   └── MLXModelClient.swift         # MLX backend
│   ├── Models/
│   │   ├── ChatMessage.swift
│   │   └── LLMModelInfo.swift
│   ├── ViewModels/
│   │   └── ChatViewModel.swift
│   ├── Views/
│   │   ├── ContentView.swift
│   │   └── MessageBubble.swift
│   └── Assets.xcassets/
└── LocalLLMChat.xcodeproj/
```

## License

MIT

## Acknowledgments

- [mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm) — Swift library for MLX-based on-device LLM inference.
