//
//  PetDocument.swift
//  PetSpot
//
//  Created by Bernardo Neto on 05/12/2026.
//



import Foundation
import FirebaseAuth
import FirebaseFirestore

struct PetDocument: Identifiable {
    let id: String
    let name: String
    let data: Data
    let createdAt: Date
}

enum PetDocumentError: LocalizedError {
    case notAuthenticated
    case fileTooLarge
    case invalidPDF

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Não existe nenhum utilizador autenticado."
        case .fileTooLarge:
            return "O PDF não pode ultrapassar os 700 KB."
        case .invalidPDF:
            return "O ficheiro selecionado não é um PDF válido."
        }
    }
}

enum PetDocumentService {
    private static let db = Firestore.firestore()
    private static let maximumSize = 700 * 1024

    private static func documentsCollection(
        userID: String,
        petID: String
    ) -> CollectionReference {
        db.collection("users")
            .document(userID)
            .collection("pets")
            .document(petID)
            .collection("documents")
    }

    static func fetchDocuments(for pet: Pet) async throws -> [PetDocument] {
        guard let userID = Auth.auth().currentUser?.uid else {
            throw PetDocumentError.notAuthenticated
        }

        let snapshot = try await documentsCollection(
            userID: userID,
            petID: pet.id
        ).getDocuments()

        return snapshot.documents.compactMap { document in
            guard
                let name = document.data()["name"] as? String,
                let data = document.data()["pdfData"] as? Data
            else {
                return nil
            }

            let timestamp = document.data()["createdAt"] as? Timestamp

            return PetDocument(
                id: document.documentID,
                name: name,
                data: data,
                createdAt: timestamp?.dateValue() ?? .now
            )
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    static func addDocument(
        data: Data,
        name: String,
        pet: Pet
    ) async throws {
        guard let userID = Auth.auth().currentUser?.uid else {
            throw PetDocumentError.notAuthenticated
        }

        guard data.count <= maximumSize else {
            throw PetDocumentError.fileTooLarge
        }

        guard data.starts(with: Data("%PDF".utf8)) else {
            throw PetDocumentError.invalidPDF
        }

        let document = documentsCollection(
            userID: userID,
            petID: pet.id
        ).document()

        let fields: [String: Any] = [
            "name": name,
            "pdfData": data,
            "createdAt": FieldValue.serverTimestamp()
        ]
        let petReference = db.collection("users").document(userID).collection("pets").document(pet.id)
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(petReference)
                guard snapshot.exists, snapshot.get("isDeleting") as? Bool != true else {
                    throw PetServiceError.unavailable
                }
                transaction.setData(fields, forDocument: document)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    static func deleteDocument(
        _ document: PetDocument,
        pet: Pet
    ) async throws {
        guard let userID = Auth.auth().currentUser?.uid else {
            throw PetDocumentError.notAuthenticated
        }

        try await documentsCollection(
            userID: userID,
            petID: pet.id
        ).document(document.id).delete()
    }
}
