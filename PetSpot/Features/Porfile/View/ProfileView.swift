
//
//  ProfileView.swift
//  PetSpot
//
//  Created by Calvin Calvo on 20/10/2026.
//

import SwiftUI
import PhotosUI

struct ProfileView: View {
    @EnvironmentObject private var profile: UserProfileStore

    @State private var showPhotoOptions = false
    @State private var showCamera = false
    @State private var showPhotoLibrary = false
    @State private var selectedPhoto: PhotosPickerItem?

    @State private var showDeletePhotoConfirmation = false
    @State private var isSavingPhoto = false
    @State private var photoError: String?

    @State private var showLogoutConfirmation = false
    @State private var errorMessage: String?
    @State private var showEditProfile = false
    @State private var showBlockedUsers = false

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.68,
        blue: 0.42
    )

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {

                    // Cabeçalho
                    HStack {
                        Text("Perfil")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(.primary)

                        Spacer()

                        ZStack {
                            Circle()
                                .fill(petSpotGreen)
                                .frame(width: 38, height: 38)

                            Image(systemName: "pawprint.fill")
                                .font(.system(size: 18))
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.top, 10)

                    // Cartão do utilizador
                    HStack(spacing: 16) {
                        Button {
                            showPhotoOptions = true
                        } label: {
                            ZStack(alignment: .bottomTrailing) {

                                ProfileAvatar(image: profile.image, size: 76)

                                if isSavingPhoto {
                                    ProgressView()
                                        .tint(.white)
                                        .padding(5)
                                        .background(petSpotGreen, in: Circle())
                                } else {
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(7)
                                        .background(petSpotGreen, in: Circle())
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Alterar fotografia de perfil")
                        .disabled(isSavingPhoto || !profile.isReady)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(profile.displayName)
                                .font(.system(size: 22, weight: .bold))

                            Button("Editar perfil") {
                                showEditProfile = true
                            }
                            .disabled(!profile.isReady)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(petSpotGreen)
                            .padding(.top, 2)
                        }

                        Spacer()
                    }
                    .padding(16)
                    .background(Color(.systemBackground))
                    .cornerRadius(20)
                    .shadow(
                        color: .black.opacity(0.04),
                        radius: 8,
                        x: 0,
                        y: 3
                    )
                    .padding(.horizontal)

                    if let message = profile.loadError {
                        VStack {
                            Text(message)
                            Button("Tentar novamente") { profile.startListening() }
                        }
                        .padding(.horizontal)
                    } else if !profile.isReady {
                        ProgressView("A carregar perfil…")
                    }

                    // A minha conta
                    VStack(alignment: .leading, spacing: 12) {
                        Text("A minha conta")
                            .font(.system(size: 18, weight: .bold))

                        VStack(spacing: 0) {
                            ProfileMenuRow(
                                title: "Dados pessoais",
                                subtitle: "Nome e contactos",
                                icon: "person.fill",
                                iconBgColor: Color.green.opacity(0.15),
                                iconColor: .green,
                                action: { showEditProfile = true }
                            )
                            .disabled(!profile.isReady)

                            Divider().padding(.leading, 64)

                            ProfileMenuRow(
                                title: "Utilizadores bloqueados",
                                subtitle: "Gerir bloqueios da Comunidade",
                                icon: "person.slash",
                                iconBgColor: Color.teal.opacity(0.15),
                                iconColor: .teal,
                                action: { showBlockedUsers = true }
                            )
                        }
                        .background(Color(.systemBackground))
                        .cornerRadius(20)
                        .shadow(
                            color: .black.opacity(0.04),
                            radius: 8,
                            x: 0,
                            y: 3
                        )
                    }
                    .padding(.horizontal)

                    // Terminar sessão
                    Button {
                        showLogoutConfirmation = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(
                                systemName:
                                    "rectangle.portrait.and.arrow.right"
                            )

                            Text("Terminar sessão")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(.gray)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color(.systemBackground))
                        .cornerRadius(20)
                        .shadow(
                            color: .black.opacity(0.03),
                            radius: 6,
                            x: 0,
                            y: 2
                        )
                    }
                    .padding(.horizontal)
                    .padding(.top, 4)
                    .padding(.bottom, 20)
                }
            }
            .background(
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
            )
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(
                "Fotografia de perfil",
                isPresented: $showPhotoOptions,
                titleVisibility: .visible
            ) {

                Button("Tirar fotografia") {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        showCamera = true
                    } else {
                        photoError = "A câmara não está disponível neste dispositivo."
                    }
                }

                Button("Escolher da galeria") {
                    showPhotoLibrary = true
                }

                if profile.image != nil {
                    Button("Remover fotografia", role: .destructive) {
                        showDeletePhotoConfirmation = true
                    }
                }

                Button("Cancelar", role: .cancel) {}
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { image in
                    Task {
                        await saveProfilePhoto(image)
                    }
                }
            }
            .photosPicker(
                isPresented: $showPhotoLibrary,
                selection: $selectedPhoto,
                matching: .images
            )
            .onChange(of: selectedPhoto) { _, newValue in
                guard let newValue else { return }

                Task {
                    await loadSelectedPhoto(newValue)
                }
            }
            .confirmationDialog(
                "Remover fotografia?",
                isPresented: $showDeletePhotoConfirmation,
                titleVisibility: .visible
            ) {
                Button("Remover", role: .destructive) {
                    Task {
                        await deleteProfilePhoto()
                    }
                }

                Button("Cancelar", role: .cancel) {}
            }
            .alert(
                "Fotografia",
                isPresented: Binding(
                    get: { photoError != nil },
                    set: { if !$0 { photoError = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    photoError = nil
                }
            } message: {
                Text(photoError ?? "")
            }
            .sheet(isPresented: $showBlockedUsers) {
                BlockedUsersView()
            }
            .sheet(isPresented: $showEditProfile) {
                EditProfileView()
            }

            .alert(
                "Terminar sessão",
                isPresented: $showLogoutConfirmation
            ) {
                Button("Terminar sessão", role: .destructive) {
                    logout()
                }

                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Queres terminar sessão da tua conta no PetSpot?")
            }
            
            .alert(
                "Erro",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    errorMessage = nil
                }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: - Guardar fotografia

    @MainActor
    private func saveProfilePhoto(_ image: UIImage) async {

        isSavingPhoto = true
        defer { isSavingPhoto = false }

        do {
            try await profile.savePhoto(image)
        } catch {
            photoError = "Não foi possível guardar a fotografia: "
                + error.localizedDescription
        }
    }

    // MARK: - Escolher fotografia da galeria

    @MainActor
    private func loadSelectedPhoto(_ item: PhotosPickerItem) async {
        defer { selectedPhoto = nil }

        isSavingPhoto = true
        defer { isSavingPhoto = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                photoError = "Não foi possível carregar a fotografia."
                return
            }

            try await profile.savePhoto(image)
        } catch {
            photoError = "Não foi possível guardar a fotografia: "
                + error.localizedDescription
        }
    }

    // MARK: - Remover fotografia

    @MainActor
    private func deleteProfilePhoto() async {
        isSavingPhoto = true
        defer { isSavingPhoto = false }

        do {
            try await profile.deletePhoto()
        } catch {
            photoError = "Não foi possível remover a fotografia: "
                + error.localizedDescription
        }
    }

    // MARK: - Terminar sessão Firebase

    private func logout() {
        do {
            try FirebaseAuthService.logout()
        } catch {
            errorMessage =
                "Não foi possível terminar a sessão: "
                + error.localizedDescription
        }
    }
}

// MARK: - Componente auxiliar

struct ProfileMenuRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let iconBgColor: Color
    let iconColor: Color
    var action: (() -> Void)?

    var body: some View {
        Button(action: { action?() }) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(iconBgColor)
                        .frame(width: 38, height: 38)

                    Image(systemName: icon)
                        .font(.system(size: 16))
                        .foregroundColor(iconColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.gray)
            }
            .padding(14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
    }
}
