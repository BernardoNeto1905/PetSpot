//
//  FirebaseAuthService.swift
//  PetSpot
//
//  Created by Calvin Calvo on 22/10/2026.
//


import Foundation
import FirebaseAuth

@MainActor
enum FirebaseAuthService {

    static func register(
        name: String,
        email: String,
        password: String
    ) async throws -> FirebaseAuth.User {

        let cleanName = name.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let cleanEmail = email.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).lowercased()

        guard !cleanName.isEmpty else {
            throw AuthValidationError.emptyName
        }

        guard password.count >= 8 else {
            throw AuthValidationError.weakPassword
        }

        let result = try await Auth.auth().createUser(
            withEmail: cleanEmail,
            password: password
        )

        let user = result.user

        let changeRequest = user.createProfileChangeRequest()
        changeRequest.displayName = cleanName

        // A sessão fica disponível mesmo que o perfil precise de ser recuperado.
        // O observador em Perfil mostra o erro e permite repetir a operação.
        try? await changeRequest.commitChanges()
        try? await FirestoreUser.ensureProfile(uid: user.uid, name: cleanName, email: cleanEmail)
        return user
    }

    static func login(
        email: String,
        password: String
    ) async throws -> FirebaseAuth.User {

        let result = try await Auth.auth().signIn(
            withEmail: email.trimmingCharacters(
                in: .whitespacesAndNewlines
            ),
            password: password
        )
        return result.user
    }

    static func sendPasswordReset(email: String) async throws {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !address.isEmpty else { throw AuthValidationError.emptyEmail }

        do {
            try await Auth.auth().sendPasswordReset(withEmail: address)
        } catch let error as NSError where error.domain == AuthErrorDomain &&
            error.code == AuthErrorCode.userNotFound.rawValue {
            // A mensagem apresentada é a mesma para qualquer endereço válido.
        }
    }

    static func logout() throws {
        try Auth.auth().signOut()
    }
}

enum AuthValidationError: LocalizedError {
    case emptyName
    case emptyEmail
    case weakPassword

    var errorDescription: String? {
        switch self {
        case .emptyName:
            return "Introduz o teu nome."
        case .emptyEmail:
            return "Introduz o teu endereço de email."
        case .weakPassword:
            return "A palavra-passe deve ter pelo menos 8 caracteres."
        }
    }
}
