import FirebaseFirestore
import SwiftUI

struct CommunityItemDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var moderation: CommunityModeration
    @State private var item: CommunityItem
    @State private var listener: ListenerRegistration?
    @State private var edit = false
    @State private var confirmDelete = false
    @State private var confirmBlock = false
    @State private var chooseReason = false
    @State private var isWorking = false
    @State private var message: String?

    init(item: CommunityItem) {
        _item = State(initialValue: item)
    }

    private var isAuthor: Bool { moderation.uid == item.authorId }

    var body: some View {
        Group {
            if item.isDeleting {
                ContentUnavailableView(
                    "Eliminação em curso",
                    systemImage: "trash",
                    description: Text(isAuthor ? "Usa o menu para concluir a eliminação." : "A publicação está a ser eliminada.")
                )
            } else if moderation.isBlocked(item.authorId) {
                ContentUnavailableView("Autor bloqueado", systemImage: "person.slash")
            } else {
                switch item.type {
                case .post: CommunityPostDetailView(item: item)
                case .alert: CommunityAlertDetailView(item: item)
                case .meetup: CommunityMeetupDetailView(item: item)
                }
            }
        }
        .navigationTitle(item.type.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if isAuthor {
                        if !item.isDeleting {
                            Button("Editar", systemImage: "pencil") { edit = true }
                        }
                        Button(item.isDeleting ? "Concluir eliminação" : "Apagar", systemImage: "trash", role: .destructive) {
                            confirmDelete = true
                        }
                    } else if !item.isDeleting && !moderation.isBlocked(item.authorId) {
                        Button("Denunciar publicação", systemImage: "flag") { chooseReason = true }
                        Button("Bloquear autor", systemImage: "person.slash", role: .destructive) { confirmBlock = true }
                    }
                } label: {
                    if isWorking { ProgressView() } else { Label("Opções", systemImage: "ellipsis.circle") }
                }
                .disabled(isWorking || (!isAuthor && (item.isDeleting || moderation.isBlocked(item.authorId))))
            }
        }
        .sheet(isPresented: $edit) {
            CommunityEditItemView(item: item)
        }
        .confirmationDialog("Apagar publicação?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Apagar", role: .destructive) {
                Task {
                    await perform {
                        try await CommunityService.deleteItem(item)
                        moderation.refreshFeed()
                        dismiss()
                    }
                }
            }
        } message: {
            Text("Esta ação apaga também as fotografias e as interações associadas.")
        }
        .confirmationDialog("Bloquear \(item.authorName)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Bloquear", role: .destructive) {
                Task {
                    await perform {
                        try await moderation.block(item)
                        dismiss()
                    }
                }
            }
        } message: {
            Text("As publicações e interações desta pessoa deixam de aparecer na tua app. Podes desbloqueá-la no Perfil.")
        }
        .confirmationDialog("Motivo da denúncia", isPresented: $chooseReason, titleVisibility: .visible) {
            ForEach(CommunityModeration.Reason.allCases, id: \.self) { reason in
                Button(reason.rawValue) {
                    Task {
                        await perform {
                            try await moderation.report(item, reason: reason)
                            message = "A denúncia ficou registada."
                        }
                    }
                }
            }
        }
        .alert("Comunidade", isPresented: Binding(
            get: { message != nil }, set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
        .onAppear {
            guard listener == nil else { return }
            listener = CommunityService.listenToItem(id: item.id) { updated in
                if let updated {
                    item = updated
                } else {
                    moderation.refreshFeed()
                    dismiss()
                }
            }
        }
        .onDisappear {
            listener?.remove()
            listener = nil
        }
    }

    private func perform(_ action: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do { try await action() }
        catch { message = error.localizedDescription }
    }
}
