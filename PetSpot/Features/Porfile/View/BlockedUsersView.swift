import SwiftUI

struct BlockedUsersView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var moderation: CommunityModeration
    @State private var workingID: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                if let loadError = moderation.loadError {
                    Text(loadError)
                    Button("Tentar novamente") { moderation.startListening() }
                } else if !moderation.blocksLoaded {
                    ProgressView("A carregar bloqueios…")
                } else if moderation.blockedUsers.isEmpty {
                    ContentUnavailableView("Sem utilizadores bloqueados", systemImage: "person.slash")
                }
                ForEach(moderation.blockedUsers) { user in
                    HStack {
                        Text(user.name)
                        Spacer()
                        if workingID == user.id {
                            ProgressView()
                        } else {
                            Button("Desbloquear") {
                                Task { await unblock(user) }
                            }
                            .disabled(workingID != nil)
                        }
                    }
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Utilizadores bloqueados")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }

    private func unblock(_ user: CommunityModeration.BlockedUser) async {
        guard workingID == nil else { return }
        workingID = user.id
        defer { workingID = nil }
        error = nil
        do { try await moderation.unblock(user) }
        catch { self.error = error.localizedDescription }
    }
}
