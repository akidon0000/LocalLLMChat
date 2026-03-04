import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 60) }

            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 4) {
                Text(message.role == .user ? "You" : "AI")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(message.content)
                    .padding(12)
                    .background(
                        message.role == .user
                            ? Color.accentColor
                            : Color(.systemGray5)
                    )
                    .foregroundStyle(
                        message.role == .user ? .white : .primary
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .textSelection(.enabled)
            }

            if message.role == .assistant { Spacer(minLength: 60) }
        }
    }
}
