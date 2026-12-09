//
//  CommunityMeetupFormView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI
import PhotosUI
import FirebaseAuth

struct CommunityMeetupFormView: View {

    @EnvironmentObject private var profile: UserProfileStore

    let onSubmit: (CommunityItem, [UIImage]) -> Void

    @State private var title = ""
    @State private var content = ""
    @State private var location = ""
    @State private var shareLocation = false

    @State private var meetupDate = Calendar.current.date(
        byAdding: .day,
        value: 1,
        to: Date()
    ) ?? Date()

    @State private var acceptedSpecies: Set<String> = []
    @State private var participantLimit = ""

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

            // MARK: - Título

            VStack(alignment: .leading, spacing: 10) {

                Text("Nome do encontro")
                    .font(.headline)

                field(
                    "Ex.: Passeio de cães no parque",
                    text: $title
                )
            }

            // MARK: - Descrição

            VStack(alignment: .leading, spacing: 10) {

                Text("Descrição")
                    .font(.headline)

                TextField(
                    "Explica o que vai acontecer...",
                    text: $content,
                    axis: .vertical
                )
                .lineLimit(3...8)
                .padding(14)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            // MARK: - Localização

            VStack(alignment: .leading, spacing: 10) {

                Toggle("Partilhar local do encontro", isOn: $shareLocation)
                if shareLocation {
                    field("Parque, praça ou outro espaço público", text: $location)
                }
            }

            // MARK: - Data

            VStack(alignment: .leading, spacing: 10) {

                Text("Data e hora")
                    .font(.headline)

                DatePicker(
                    "Data do encontro",
                    selection: $meetupDate,
                    in: Date()...,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.compact)
                .padding(12)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            // MARK: - Animais aceites

            VStack(alignment: .leading, spacing: 12) {

                Text("Animais aceites")
                    .font(.headline)

                Text("Seleciona os animais que podem participar.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ],
                    spacing: 10
                ) {

                    ForEach(animalTypes, id: \.self) { type in

                        speciesButton(type)
                    }
                }
            }

            // MARK: - Limite

            VStack(alignment: .leading, spacing: 10) {

                Text("Limite de participantes")
                    .font(.headline)

                Text("Opcional")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField(
                    "Sem limite",
                    text: $participantLimit
                )
                .keyboardType(.numberPad)
                .padding(14)
                .background(
                    Color(uiColor: .secondarySystemGroupedBackground)
                )
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            // MARK: - Fotografias

            photoSection

            // MARK: - Publicar

            Button {

                createItem()

            } label: {

                Label(
                    "Criar encontro",
                    systemImage: "paperplane.fill"
                )
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    isFormValid ? petSpotGreen : Color.gray
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .disabled(!isFormValid)
        }
    }

    // MARK: - Validação

    private var isFormValid: Bool {

        !title.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
        &&
        !content.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty
        &&
        (!shareLocation || !location.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        &&
        !acceptedSpecies.isEmpty
        &&
        validParticipantLimit
    }

    private var validParticipantLimit: Bool {

        guard !participantLimit.isEmpty else {
            return true
        }

        guard let limit = Int(participantLimit) else {
            return false
        }

        return limit > 0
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

    // MARK: - Animais

    private func speciesButton(_ type: String) -> some View {

        let isSelected = acceptedSpecies.contains(type)

        return Button {

            if isSelected {

                acceptedSpecies.remove(type)

            } else {

                acceptedSpecies.insert(type)
            }

        } label: {

            HStack(spacing: 8) {

                Text(type)

                Spacer()

                Image(
                    systemName: isSelected
                    ? "checkmark.circle.fill"
                    : "circle"
                )
            }
            .font(.subheadline.weight(.medium))
            .padding(14)
            .foregroundStyle(isSelected ? petSpotGreen : .primary)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground)
            )
            .overlay {

                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        isSelected
                        ? petSpotGreen
                        : Color.clear,
                        lineWidth: 1.5
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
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

    // MARK: - Criar encontro

    private func createItem() {

        guard let user = Auth.auth().currentUser else {
            return
        }

        let limit = participantLimit.isEmpty
            ? nil
            : Int(participantLimit)

        let item = CommunityItem(
            id: UUID().uuidString,
            type: .meetup,
            category: .meetups,
            authorId: user.uid,
            authorName: profile.displayName,
            content: content.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            title: title.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            imageURLs: [],
            location: shareLocation ? location.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            meetupDate: meetupDate,
            acceptedSpecies: Array(acceptedSpecies),
            maxParticipants: limit
        )

        onSubmit(item, images)
    }
}

