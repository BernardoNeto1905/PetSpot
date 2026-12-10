//
//  AuthView.swift
//  PetSpot
//
//  Created by Bernardo on 20/10/2026.
//

import SwiftUI

struct AuthView: View {
    @Binding var isLoading: Bool

    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isPasswordVisible = false
    @State private var isSignUp = false
    
    @State private var showAlert = false
    @State private var alertMessage = ""
    
    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.68,
        blue: 0.42
    )
    
    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    
                    // Logótipo
                    HStack(spacing: 8) {
                        Image(systemName: "pawprint.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(petSpotGreen)
                        
                        Text("PetSpot")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(petSpotGreen)
                    }
                    .padding(.top, 20)
                    
                    VStack(spacing: 6) {
                        Text(
                            isSignUp
                            ? "Cria a tua conta"
                            : "Bem-vindo ao PetSpot"
                        )
                        .font(.title2.bold())
                        
                        Text(
                            "Cuidar do teu melhor amigo nunca foi tão fácil."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    }
                    
                    VStack(spacing: 12) {
                        
                        if isSignUp {
                            inputField(
                                icon: "person",
                                placeholder: "Nome Completo",
                                text: $name,
                                contentType: .name,
                                keyboardType: .default,
                                capitalization: .words
                            )
                        }
                        
                        inputField(
                            icon: "envelope",
                            placeholder: "E-mail",
                            text: $email,
                            contentType: .username,
                            keyboardType: .emailAddress,
                            capitalization: .never
                        )
                        
                        HStack(spacing: 12) {
                            Image(systemName: "lock")
                                .foregroundStyle(.gray)
                                .frame(width: 20)
                            
                            Group {
                                if isPasswordVisible {
                                    TextField(
                                        "Palavra-passe",
                                        text: $password
                                    )
                                } else {
                                    SecureField(
                                        "Palavra-passe",
                                        text: $password
                                    )
                                }
                            }
                            .textContentType(
                                isSignUp ? .newPassword : .password
                            )
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            
                            Button {
                                isPasswordVisible.toggle()
                            } label: {
                                Image(
                                    systemName: isPasswordVisible
                                    ? "eye"
                                    : "eye.slash"
                                )
                                .foregroundStyle(.gray)
                            }
                            .accessibilityLabel(isPasswordVisible ? "Ocultar palavra-passe" : "Mostrar palavra-passe")
                        }
                        .padding()
                        .background(fieldBorder)
                        
                    }
                    
                    Button {
                        Task {
                            await handleAuthentication()
                        }
                    } label: {
                        Text(
                            isLoading
                            ? "Aguarda..."
                            : (isSignUp ? "Criar Conta" : "Iniciar Sessão")
                        )
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(petSpotGreen)
                        .clipShape(Capsule())
                    }
                    .disabled(isLoading)
                    
                    if !isSignUp {
                        Button("Esqueci-me da palavra-passe") {
                            Task { await resetPassword() }
                        }
                        .disabled(isLoading)
                    }

                    HStack(spacing: 4) {
                        Text(
                            isSignUp
                            ? "Já tens conta no PetSpot?"
                            : "Ainda não tens conta no PetSpot?"
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        
                        Button(
                            isSignUp
                            ? "Inicia Sessão"
                            : "Regista-te"
                        ) {
                            withAnimation {
                                isSignUp.toggle()
                                password = ""
                            }
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(petSpotGreen)
                    }
                    .disabled(isLoading)
                    
                    // Assinatura adicionada no final
                    /*Text("Obrigado Vitória Khorun pelas ideias!")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .padding(.top, 10)
                     */
                }
                .padding(.horizontal, 24)
            }
            .alert("PetSpot", isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }
    
    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 14)
            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
    }
    
    private func inputField(
        icon: String,
        placeholder: String,
        text: Binding<String>,
        contentType: UITextContentType,
        keyboardType: UIKeyboardType,
        capitalization: TextInputAutocapitalization
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(.gray)
                .frame(width: 20)
            
            TextField(placeholder, text: text)
                .textContentType(contentType)
                .keyboardType(keyboardType)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
        }
        .padding()
        .background(fieldBorder)
    }
    
    // MARK: - Autenticação
    
    @MainActor
    private func handleAuthentication() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        
        do {
            if isSignUp {
                _ = try await FirebaseAuthService.register(
                    name: name,
                    email: email,
                    password: password
                )
            } else {
                _ = try await FirebaseAuthService.login(
                    email: email,
                    password: password
                )
            }
            
            password = ""
        } catch {
            alertMessage = error.localizedDescription
            showAlert = true
        }
    }

    @MainActor
    private func resetPassword() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            try await FirebaseAuthService.sendPasswordReset(email: email)
            alertMessage = "Se existir uma conta para este email, receberás uma ligação para repor a palavra-passe."
        } catch {
            alertMessage = error.localizedDescription
        }
        showAlert = true
    }

}
