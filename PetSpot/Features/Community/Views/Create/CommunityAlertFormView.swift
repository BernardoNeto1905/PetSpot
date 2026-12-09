//
//  CommunityAlertFormView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI
import PhotosUI
import FirebaseAuth

struct CommunityAlertFormView: View {

    @EnvironmentObject private var profile: UserProfileStore

    let onSubmit: (CommunityItem, [UIImage]) -> Void

    @State private var alertType: CommunityAlertType = .lost

    @State private var petName = ""
    @State private var petType = "Cão"
    @State private var petDescription = ""

    @State private var location = ""
    @State private var date = Date()
    @State private var contact = ""
    @State private var shareContact = false
    @State private var shareLocation = false

    @State private var photoSelections: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []

    private let animalTypes = [
        "Cão",
        "Gato",
        "Ave",
        "Coelho",
        "Outro"
    ]

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.65,
        blue: 0.45
    )

    var body: some View {

        VStack(alignment: .leading, spacing: 20) {

            // MARK: - Tipo de alerta

            VStack(alignment: .leading, spacing: 10) {

                Text("Tipo de aviso")
                    .font(.headline)

                Picker("Tipo de aviso", selection: $alertType) {

                    ForEach(CommunityAlertType.allCases) { type in

                        Text(type.title)
                            .tag(type)
                    }
                }
                .pickerStyle(.segmented)
            }

            // MARK: - Animal

            VStack(alignment: .leading, spacing: 12) {

                Text("Informações do animal")
                    .font(.headline)

                field(
                    "Nome do animal (opcional)",
                    text: $petName
                )

                VStack(alignment: .leading, spacing: 6) {

                    Text("Tipo de animal")
                        .font(.subheadline.weight(.medium))

                    Picker("Tipo de animal", selection: $petType) {

                        ForEach(animalTypes, id: \.self) { type in

                            Text(type)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        Color(uiColor: .secondarySystemGroupedBackground)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                TextField(
                    "Descrição, características, cor, porte...",
                    text: $petDescription,
                    axis: .vertical
                )
                .lineLimit(3...6)
                .padding(14)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            // MARK: - Localização e data

            VStack(alignment: .leading, spacing: 12) {

                Text("Localização e data")
                    .font(.headline)

                Toggle("Partilhar zona aproximada", isOn: $shareLocation)
                if shareLocation {
                    field("Bairro, freguesia ou espaço público", text: $location)
                }

                DatePicker(
                    alertType == .lost
                    ? "Última vez visto"
                    : "Data em que foi encontrado",
                    selection: $date,
                    in: ...Date(),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.compact)
                .padding(12)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            // MARK: - Contacto

            VStack(alignment: .leading, spacing: 10) {

                Toggle("Partilhar contacto", isOn: $shareContact)
                if shareContact {
                    field("Contacto visível na Comunidade", text: $contact)
                    Text("Partilha apenas um contacto que queiras tornar visível.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            // MARK: - Fotografias

            photoSection

            // MARK: - Publicar

            Button {

                createItem()

            } label: {

                Label(
                    alertType == .lost
                    ? "Publicar animal perdido"
                    : "Publicar animal encontrado",
                    systemImage: "paperplane.fill"
                )
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    isFormValid ? Color.red : Color.gray
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .disabled(!isFormValid)
        }
    }

    // MARK: - Validação

    private var isFormValid: Bool {
        !petDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            (!shareLocation || !location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) &&
            (!shareContact || !contact.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    // MARK: - Campo

    private func field(
        _ placeholder: String,
        text: Binding<String>
    ) -> some View {

        TextField(placeholder, text: text)
            .padding(14)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Fotografias

    private var photoSection: some View {

        VStack(alignment: .leading, spacing: 12) {

            HStack {

                Text("Fotografias")
                    .font(.headline)

                Spacer()

                Text("\(images.count)/5")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            PhotosPicker(
                selection: $photoSelections,
                maxSelectionCount: 5,
                matching: .images
            ) {

                Label(
                    "Adicionar fotografias",
                    systemImage: "photo.badge.plus"
                )
                .foregroundStyle(petSpotGreen)
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .onChange(of: photoSelections) { _, selections in

                Task {
                    await loadImages(from: selections)
                }
            }

            if !images.isEmpty {

                ScrollView(.horizontal, showsIndicators: false) {

                    HStack(spacing: 12) {

                        ForEach(images.indices, id: \.self) { index in

                            imagePreview(at: index)
                        }
                    }
                }
            }
        }
    }

    private func imagePreview(at index: Int) -> some View {

        ZStack(alignment: .topTrailing) {

            Image(uiImage: images[index])
                .resizable()
                .scaledToFill()
                .frame(width: 110, height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Button {

                images.remove(at: index)

                if index < photoSelections.count {
                    photoSelections.remove(at: index)
                }

            } label: {

                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.white, .black.opacity(0.6))
                    .font(.title3)
            }
            .padding(6)
        }
    }

    // MARK: - Carregar imagens

    @MainActor
    private func loadImages(
        from selections: [PhotosPickerItem]
    ) async {

        images = []

        for selection in selections.prefix(5) {

            do {

                if let data = try await selection.loadTransferable(
                    type: Data.self
                ), let image = UIImage(data: data) {

                    images.append(image)
                }

            } catch {

                print("Erro ao carregar fotografia: \(error)")
            }
        }
    }

    // MARK: - Criar aviso

    private func createItem() {

        guard let user = Auth.auth().currentUser else {
            return
        }

        let item = CommunityItem(
            id: UUID().uuidString,
            type: .alert,
            category: .lostPets,
            authorId: user.uid,
            authorName: profile.displayName,
            content: petDescription.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            imageURLs: [],
            petName: petName.isEmpty ? "Não identificado" : petName,
            petType: petType,
            petDescription: petDescription,
            alertType: alertType,
            location: shareLocation ? location.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            lastSeenDate: date,
            contact: shareContact ? contact.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        )

        onSubmit(item, images)
    }
}

