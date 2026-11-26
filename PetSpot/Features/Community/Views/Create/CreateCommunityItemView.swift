//
//  CreateCommunityItemView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 12/11/2026.
//
import SwiftUI
import FirebaseAuth
import PhotosUI

struct CreateCommunityItemView: View {

    @Environment(\.dismiss) private var dismiss

    @AppStorage("currentUserName")
    private var currentUserName = "Utilizador"

    let onSave: (CommunityItem) async throws -> Void

    @State private var selectedType: CommunityItemType = .post
    @State private var isPublishing = false
    @State private var errorMessage: String?

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.65,
        blue: 0.45
    )

    var body: some View {

        NavigationStack {

            VStack(spacing: 0) {

                typeSelector

                ScrollView {

                    Group {

                        switch selectedType {

                        case .post:

                            CommunityPostFormView { item, images in
                                publish(item, images: images)
                            }

                        case .alert:

                            CommunityAlertFormView { item, images in
                                publish(item, images: images)
                            }

                        case .meetup:

                            CommunityMeetupFormView { item, images in
                                publish(item, images: images)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 30)
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Criar conteúdo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {

                ToolbarItem(placement: .topBarLeading) {

                    Button("Cancelar") {
                        dismiss()
                    }
                    .disabled(isPublishing)
                }
            }
            .overlay {

                if isPublishing {

                    ZStack {

                        Color.black.opacity(0.15)
                            .ignoresSafeArea()

                        VStack(spacing: 12) {

                            ProgressView()
                                .tint(petSpotGreen)

                            Text("A publicar...")
                                .font(.subheadline.weight(.medium))
                        }
                        .padding(24)
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            .alert(
                "Erro ao publicar",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {

                Button("OK", role: .cancel) {
                    errorMessage = nil
                }

            } message: {

                Text(errorMessage ?? "Ocorreu um erro.")
            }
        }
    }

    // MARK: - Seleção do tipo

    private var typeSelector: some View {

        VStack(alignment: .leading, spacing: 12) {

            Text("O que queres partilhar?")
                .font(.headline)

            HStack(spacing: 10) {

                typeButton(
                    type: .post,
                    icon: "text.bubble"
                )

                typeButton(
                    type: .alert,
                    icon: "exclamationmark.triangle"
                )

                typeButton(
                    type: .meetup,
                    icon: "calendar"
                )
            }
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private func typeButton(
        type: CommunityItemType,
        icon: String
    ) -> some View {

        let isSelected = selectedType == type

        return Button {

            selectedType = type

        } label: {

            VStack(spacing: 8) {

                Image(systemName: icon)
                    .font(.title2)

                Text(type.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(
                isSelected
                ? petSpotGreen
                : Color(uiColor: .systemGroupedBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Publicar

    private func publish(
        _ item: CommunityItem,
        images: [UIImage]
    ) {

        guard !isPublishing else {
            return
        }

        guard let user = Auth.auth().currentUser else {

            errorMessage = "É necessário iniciar sessão para publicar."
            return
        }

        isPublishing = true

        Task {

            do {

                var finalItem = item

                // Upload das fotografias

                if !images.isEmpty {

                    let urls = try await CommunityStorageService.shared.uploadImages(
                        images,
                        userID: user.uid,
                        itemID: item.id
                    )

                    finalItem.imageURLs = urls

                    // Mantém compatibilidade com o campo antigo.
                    finalItem.imageURL = urls.first
                }

                try await onSave(finalItem)

                await MainActor.run {
                    isPublishing = false
                    dismiss()
                }

            } catch {

                await MainActor.run {

                    isPublishing = false
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
