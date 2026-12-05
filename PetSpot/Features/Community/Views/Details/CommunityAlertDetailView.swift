//
//  CommunityAlertDetailView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI
import FirebaseAuth

struct CommunityAlertDetailView: View {

    let item: CommunityItem
    
    @Environment(\.dismiss) private var dismiss

    @State private var showingDeleteConfirmation = false
    @State private var deleteError: String?
    @State private var isDeleting = false

    private var isAuthor: Bool {
        Auth.auth().currentUser?.uid == item.authorId
    }

    private var photos: [String] {
        if !item.imageURLs.isEmpty {
            return item.imageURLs
        }

        if let imageURL = item.imageURL, !imageURL.isEmpty {
            return [imageURL]
        }

        return []
    }

    private var alertColor: Color {
        item.alertType == .lost ? .red : .green
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {

                alertHeader

                authorSection

                petInformationSection

                locationSection

                contactSection

                if !photos.isEmpty {
                    imageSection
                }

                statusSection
            }
            .padding()
        }
        .navigationTitle("Aviso")
        .navigationBarTitleDisplayMode(.inline)
        
        .toolbar {
            if isAuthor {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingDeleteConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                    .disabled(isDeleting)
                }
            }
        }
        
        .confirmationDialog(
            "Apagar aviso?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Apagar aviso", role: .destructive) {
                deletePublication()
            }

            Button("Cancelar", role: .cancel) { }
        } message: {
            Text("Esta ação é permanente e o aviso será removido da comunidade.")
        }
        .alert(
            "Erro ao apagar",
            isPresented: Binding(
                get: { deleteError != nil },
                set: { if !$0 { deleteError = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                deleteError = nil
            }
        } message: {
            Text(deleteError ?? "Não foi possível apagar o aviso.")
        }
    }

    // MARK: - Cabeçalho

    private var alertHeader: some View {
        HStack {

            Image(systemName: item.alertType == .lost
                  ? "exclamationmark.circle.fill"
                  : "checkmark.circle.fill")
                .font(.title2)

            Text(item.alertType?.title ?? "Aviso")
                .font(.title3)
                .bold()

            Spacer()
        }
        .foregroundStyle(alertColor)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alertColor.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Autor

    private var authorSection: some View {
        HStack(spacing: 12) {

            Image(systemName: "person.circle.fill")
                .font(.system(size: 42))
                .foregroundStyle(alertColor)

            VStack(alignment: .leading, spacing: 4) {

                Text(item.authorName)
                    .font(.headline)

                Text(item.createdAt.formatted(
                    date: .abbreviated,
                    time: .shortened
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    // MARK: - Informação do animal

    private var petInformationSection: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("Informação do animal")
                .font(.headline)

            informationRow(
                title: "Nome",
                value: item.petName
            )

            informationRow(
                title: "Espécie",
                value: item.petType
            )

            VStack(alignment: .leading, spacing: 6) {

                Text("Descrição")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(item.petDescription ?? "Sem descrição.")
                    .font(.body)
                    .lineSpacing(4)
            }
        }
    }

    // MARK: - Localização

    private var locationSection: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("Localização")
                .font(.headline)

            informationRow(
                title: "Local",
                value: item.location
            )

            if let date = item.lastSeenDate {

                informationRow(
                    title: item.alertType == .lost
                    ? "Última vez visto"
                    : "Data em que foi encontrado",
                    value: date.formatted(
                        date: .long,
                        time: .shortened
                    )
                )
            }
        }
    }

    // MARK: - Contacto

    private var contactSection: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("Contacto")
                .font(.headline)

            if let contact = item.contact,
               !contact.trimmingCharacters(
                    in: .whitespacesAndNewlines
               ).isEmpty {

                let cleanPhone = contact.filter {
                    $0.isNumber || $0 == "+"
                }

                let digitCount = cleanPhone.filter {
                    $0.isNumber
                }.count

                if digitCount >= 9,
                   let phoneURL = URL(string: "tel:\(cleanPhone)") {

                    Link(destination: phoneURL) {

                        HStack(spacing: 12) {

                            Image(systemName: "phone.fill")
                                .foregroundStyle(.green)

                            VStack(alignment: .leading, spacing: 4) {

                                Text("Ligar ao contacto")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)

                                Text(contact)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.green)
                            }

                            Spacer()

                            Image(systemName: "phone.arrow.up.right")
                                .foregroundStyle(.green)
                        }
                        .padding()
                        .background(Color.green.opacity(0.10))
                        .clipShape(
                            RoundedRectangle(cornerRadius: 12)
                        )
                    }

                } else {

                    informationRow(
                        title: "Contacto disponibilizado",
                        value: contact
                    )
                }

            } else {

                informationRow(
                    title: "Contacto disponibilizado",
                    value: nil
                )
            }
        }
    }

    // MARK: - Imagens

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text("Fotografias")
                .font(.headline)

            ForEach(Array(photos.enumerated()), id: \.offset) { index, imageID in

                FirestoreImageView(imageID: imageID)
                    .frame(maxWidth: .infinity)
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private var imagePlaceholder: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color.gray.opacity(0.12))
            .frame(height: 220)
            .overlay {
                ProgressView()
            }
    }

    // MARK: - Estado

    private var statusSection: some View {
        HStack {

            Image(systemName: item.isResolved
                  ? "checkmark.circle.fill"
                  : "clock")

            Text(item.isResolved
                 ? "Aviso resolvido"
                 : "Aviso ativo")
        }
        .font(.subheadline.bold())
        .foregroundStyle(item.isResolved ? .green : alertColor)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (item.isResolved ? Color.green : alertColor)
                .opacity(0.12)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Componentes

    private func informationRow(
        title: String,
        value: String?
    ) -> some View {

        VStack(alignment: .leading, spacing: 4) {

            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(value?.isEmpty == false ? value! : "Não indicado")
                .font(.body)
        }
    }
    
    // MARK: - Apagar aviso

    private func deletePublication() {

        guard isAuthor else {
            deleteError = "Não tens autorização para apagar este aviso."
            return
        }

        isDeleting = true

        Task {
            do {
                try await CommunityService.deleteItem(item)
                dismiss()
            } catch {
                deleteError = error.localizedDescription
            }

            isDeleting = false
        }
    }
}
