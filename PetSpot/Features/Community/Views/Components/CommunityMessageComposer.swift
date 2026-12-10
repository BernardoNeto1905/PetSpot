import SwiftUI

struct CommunityMessageComposer: View {
    @Binding var text: String
    let placeholder: String
    let sendLabel: String
    let isSending: Bool
    var limit: Int? = nil
    let onSend: () -> Void

    @FocusState private var isFocused: Bool

    private var exceedsLimit: Bool {
        guard let limit else { return false }
        return text.unicodeScalars.count > limit
    }

    private var canSend: Bool {
        !isSending && !exceedsLimit && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .bottom, spacing: 4) {
                TextField(placeholder, text: $text, axis: .vertical)
                    .focused($isFocused)
                    .textFieldStyle(.plain)
                    .lineLimit(1...5)
                    .padding(.leading, 14)
                    .padding(.vertical, 11)
                    .frame(minHeight: 44)
                    .disabled(isSending)

                Button(action: onSend) {
                    ZStack {
                        Circle()
                            .fill(canSend ? Color.accentColor : Color(uiColor: .tertiarySystemFill))
                            .frame(width: 34, height: 34)
                        if isSending {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.up")
                                .font(.body.weight(.bold))
                                .foregroundStyle(canSend ? Color.white : Color.secondary)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSending ? "A enviar" : sendLabel)
                .disabled(!canSend)
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 23))
            .overlay {
                RoundedRectangle(cornerRadius: 23)
                    .strokeBorder(isFocused ? Color.accentColor.opacity(0.65) : Color.secondary.opacity(0.25))
                    .allowsHitTesting(false)
            }
            if exceedsLimit, let limit {
                Text("O limite é de \(limit) caracteres.")
                    .font(.caption).foregroundStyle(.red).padding(.leading, 14)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
