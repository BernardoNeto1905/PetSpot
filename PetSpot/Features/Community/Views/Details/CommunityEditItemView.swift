import SwiftUI

struct CommunityEditItemView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var moderation: CommunityModeration

    let item: CommunityItem
    @State private var content: String
    @State private var title: String
    @State private var location: String
    @State private var contact: String
    @State private var shareLocation: Bool
    @State private var shareContact: Bool
    @State private var isSaving = false
    @State private var error: String?

    init(item: CommunityItem) {
        self.item = item
        _content = State(initialValue: item.type == .alert ? (item.petDescription ?? "") : item.content)
        _title = State(initialValue: item.title ?? "")
        _location = State(initialValue: item.location ?? "")
        _contact = State(initialValue: item.contact ?? "")
        _shareLocation = State(initialValue: item.location != nil || item.latitude != nil || item.longitude != nil)
        _shareContact = State(initialValue: item.contact != nil)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Conteúdo") {
                    if item.type == .meetup {
                        TextField("Título", text: $title)
                    }
                    TextField("Descrição", text: $content, axis: .vertical)
                        .lineLimit(3...8)
                }
                if item.type != .post {
                    Section {
                        Toggle("Partilhar localização", isOn: $shareLocation)
                        if shareLocation {
                            TextField("Zona aproximada ou espaço público", text: $location)
                        }
                        if item.type == .alert {
                            Toggle("Partilhar contacto", isOn: $shareContact)
                            if shareContact { TextField("Contacto", text: $contact) }
                        }
                    } footer: {
                        Text("Estes dados ficam visíveis na Comunidade. Evita moradas privadas ou contactos de outras pessoas.")
                    }
                }
                if let error {
                    Text(error).foregroundStyle(.red)
                }
            }
            .disabled(isSaving)
            .navigationTitle("Editar \(item.type.title.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }.disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Guardar") { Task { await save() } }
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
    }

    private func save() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        var edited = item
        if item.type == .alert {
            if content != (item.petDescription ?? "") { edited.petDescription = cleaned(content) }
            if shareContact != (item.contact != nil) || contact != (item.contact ?? "") {
                edited.contact = shareContact ? cleaned(contact) : nil
            }
        } else if content != item.content {
            edited.content = cleaned(content) ?? ""
        }
        if item.type == .meetup && title != (item.title ?? "") {
            edited.title = cleaned(title)
        }
        let previouslySharedLocation = item.location != nil || item.latitude != nil || item.longitude != nil
        if item.type != .post && (shareLocation != previouslySharedLocation || location != (item.location ?? "")) {
            edited.location = shareLocation ? cleaned(location) : nil
            edited.latitude = nil
            edited.longitude = nil
        }
        do {
            try await CommunityService.updateItem(edited, comparedTo: item)
            moderation.refreshFeed()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func cleaned(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
