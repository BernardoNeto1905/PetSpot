//
//  CommunityPostFormView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI
import PhotosUI
import FirebaseAuth

struct CommunityPostFormView: View {

    @AppStorage("currentUserName")
    private var currentUserName = "Utilizador"

    let onSubmit: (CommunityItem, [UIImage]) -> Void

    @State private var content = ""
    @State private var selectedCategory: CommunityCategory = .general

    @State private var photoSelections: [PhotosPickerItem] = []
    @State private var images: [UIImage] = []

    private let categories: [CommunityCategory] = [
        .general,
        .tips
    ]

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.65,
        blue: 0.45
    )

    var body: some View {

        VStack(alignment: .leading, spacing: 20) {

            // MARK: Texto

            VStack(alignment: .leading, spacing: 10) {

                Text("A tua publicação")
                    .font(.headline)

                TextField(
                    "O que queres partilhar com a comunidade?",
                    text: $content,
                    axis: .vertical
                )
                .lineLimit(5...10)
                .padding(14)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }

            // MARK: Categoria

            VStack(alignment: .leading, spacing: 10) {

                Text("Categoria")
                    .font(.headline)

                ForEach(categories) { category in

                    Button {

                        selectedCategory = category

                    } label: {

                        HStack {

                            Text(category.rawValue)

                            Spacer()

                            if selectedCategory == category {

                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(petSpotGreen)
                            }
                        }
                        .padding(14)
                        .background(
                            Color(uiColor: .secondarySystemGroupedBackground)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.primary)
                }
            }

            // MARK: Fotografias

            photoSection

            // MARK: Botão

            Button {

                createItem()

            } label: {

                Label(
                    "Publicar",
                    systemImage: "paperplane.fill"
                )
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(
                    content.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                    ? Color.gray
                    : petSpotGreen
                )
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .disabled(
                content.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty
            )
        }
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
                .font(.subheadline.weight(.medium))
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

    // MARK: - Carregar fotografias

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

    // MARK: - Criar item

    private func createItem() {

        guard let user = Auth.auth().currentUser else {
            return
        }

        let item = CommunityItem(
            id: UUID().uuidString,
            type: .post,
            category: selectedCategory,
            authorId: user.uid,
            authorName: currentUserName,
            content: content.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            imageURLs: []
        )

        onSubmit(item, images)
    }
}

