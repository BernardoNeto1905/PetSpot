//
//  EditProfileView.swift
//  PetSpot
//
//  Created by Calvin Calvo on 27/10/2026.
//

import SwiftUI
import FirebaseAuth

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss

    @EnvironmentObject private var profile: UserProfileStore

    @State private var name = ""
    @State private var email = ""
    @State private var phoneNumber = ""
    @State private var initialName = ""
    @State private var initialPhone = ""

    @State private var isLoading = false
    @State private var errorMessage: String?

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.68,
        blue: 0.42
    )

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 12) {
                        ProfileAvatar(image: profile.image, size: 90)

                        Text("Editar perfil")
                            .font(.title2.bold())

                        Text("Atualiza os teus dados pessoais.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .listRowBackground(Color.clear)
                }

                Section("Dados pessoais") {
                    TextField("Nome completo", text: $name)
                        .textContentType(.name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()

                    TextField("Telefone (opcional)", text: $phoneNumber)
                        .textContentType(.telephoneNumber)
                        .keyboardType(.phonePad)

                    if !email.isEmpty {
                        LabeledContent("Email da conta", value: email)
                    }
                }

                Section {
                    Button {
                        Task {
                            await saveProfile()
                        }
                    } label: {
                        HStack {
                            Spacer()

                            if isLoading {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Guardar alterações")
                                    .fontWeight(.semibold)
                            }

                            Spacer()
                        }
                        .foregroundStyle(.white)
                        .padding(.vertical, 8)
                        .background(petSpotGreen)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(isLoading)
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Editar perfil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") {
                        dismiss()
                    }
                    .disabled(isLoading)
                }
            }
            .task {
                loadCurrentProfile()
            }
            .interactiveDismissDisabled(isLoading)
            .alert(
                "Não foi possível guardar",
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

    // MARK: - Carregar dados atuais

    private func loadCurrentProfile() {
        guard let user = Auth.auth().currentUser, user.uid == profile.uid else {
            errorMessage = "Não existe uma sessão iniciada."
            return
        }

        initialName = profile.displayName
        name = initialName
        initialPhone = profile.phoneNumber ?? ""
        phoneNumber = initialPhone
        email = user.email ?? ""
    }

    // MARK: - Guardar alterações

    @MainActor
    private func saveProfile() async {
        guard let user = Auth.auth().currentUser, user.uid == profile.uid else {
            errorMessage = "Não existe uma sessão iniciada."
            return
        }

        let cleanName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanName.isEmpty else {
            errorMessage = "Introduz o teu nome."
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let phone = phoneNumber.trimmingCharacters(in: .whitespacesAndNewlines)
            let nameChanged = cleanName != initialName
            try await profile.updateDetails(
                name: nameChanged ? cleanName : nil,
                phoneNumber: phone != initialPhone ? phone : nil
            )
            initialName = cleanName
            initialPhone = phone

            if nameChanged && user.displayName != cleanName {
                let change = user.createProfileChangeRequest()
                change.displayName = cleanName
                try? await change.commitChanges()
            }

            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
