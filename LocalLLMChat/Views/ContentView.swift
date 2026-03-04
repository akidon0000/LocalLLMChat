import SwiftUI

struct ContentView: View {
    @State private var viewModel = ChatViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                modelPicker
                memoryBar
                if viewModel.isDownloading {
                    downloadProgressBar
                }
                Divider()
                messageList
                Divider()
                inputBar
            }
            .navigationTitle("LocalLLM Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear") {
                        viewModel.clearMessages()
                    }
                    .disabled(viewModel.messages.isEmpty)
                }
            }
            .onTapGesture {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            .task {
                await viewModel.loadModel()
            }
        }
    }

    // MARK: - Download Progress Bar

    private var downloadProgressBar: some View {
        VStack(spacing: 4) {
            HStack {
                Image(systemName: "icloud.and.arrow.down")
                    .font(.caption)
                Text("\(viewModel.selectedModel.name) をダウンロード中...")
                    .font(.caption)
                Spacer()
                Text(String(format: "%.0f%%", viewModel.downloadProgress * 100))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: viewModel.downloadProgress)
                .progressViewStyle(.linear)
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(Color(.systemBlue).opacity(0.08))
    }

    // MARK: - Memory Bar

    private var memoryBar: some View {
        HStack {
            Image(systemName: "memorychip")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(viewModel.memoryUsageText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 4)
        .background(Color(.systemGray6))
    }

    // MARK: - Model Picker

    private var modelPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.availableModels) { model in
                    Button {
                        Task { await viewModel.switchModel(to: model) }
                    } label: {
                        VStack(spacing: 1) {
                            Text(model.name)
                                .font(.subheadline.weight(.medium))
                            Text(model.sizeDescription)
                                .font(.caption2)
                                .opacity(0.8)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            viewModel.selectedModel == model
                                ? Color.accentColor
                                : Color(.systemGray5)
                        )
                        .foregroundStyle(
                            viewModel.selectedModel == model
                                ? .white
                                : .primary
                        )
                        .clipShape(Capsule())
                    }
                    .disabled(viewModel.isGenerating)
                }

                if !viewModel.statusText.isEmpty {
                    Text(viewModel.statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Message List

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }
                }
                .padding()
            }
            .onChange(of: viewModel.messages.count) {
                if let last = viewModel.messages.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
            .onChange(of: viewModel.messages.last?.content) {
                if let last = viewModel.messages.last {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }

    // MARK: - Input Bar

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("メッセージを入力...", text: $viewModel.inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...5)
                .padding(10)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .onSubmit {
                    viewModel.sendMessage()
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }

            if viewModel.isGenerating {
                Button {
                    viewModel.stopGenerating()
                } label: {
                    Image(systemName: "stop.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.red)
                }
            } else {
                Button {
                    viewModel.sendMessage()
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(
                            viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? .gray
                                : .accentColor
                        )
                }
                .disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}

#Preview {
    ContentView()
}
