//
//  PetService.swift
//  PetSpot
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum PetService {

    private static let db = Firestore.firestore()

    private static func petsCollection(for userId: String) -> CollectionReference {
        db.collection("users")
            .document(userId)
            .collection("pets")
    }

    // MARK: - Adicionar animal

    static func addPet(
        name: String,
        species: String,
        breed: String,
        birthDate: Date,
        gender: String,
        microchipNumber: String,
        nextVaccineDate: Date?,
        medicationNotes: String?,
        weight: Double?
    ) async throws -> Pet {

        guard let userId = Auth.auth().currentUser?.uid else {
            throw PetServiceError.notAuthenticated
        }

        let pet = Pet(
            name: name,
            species: species,
            breed: breed,
            birthDate: birthDate,
            gender: gender,
            microchipNumber: microchipNumber,
            nextVaccineDate: nextVaccineDate,
            medicationNotes: medicationNotes,
            weight: weight,
            userId: userId
        )

        let fields = try Firestore.Encoder().encode(pet)
        try await petsCollection(for: userId).document(pet.id).setData(fields)

        return pet
    }

    // MARK: - Obter animais

    static func fetchPets() async throws -> [Pet] {

        guard let userId = Auth.auth().currentUser?.uid else {
            throw PetServiceError.notAuthenticated
        }

        let snapshot = try await petsCollection(for: userId).getDocuments()

        return try snapshot.documents.map { document in
            try document.data(as: Pet.self)
        }
    }

    // MARK: - Editar animal

    static func updatePet(_ pet: Pet) async throws {

        guard let userId = Auth.auth().currentUser?.uid else {
            throw PetServiceError.notAuthenticated
        }

        guard pet.userId == userId else {
            throw PetServiceError.unauthorized
        }

        let reference = petsCollection(for: userId).document(pet.id)
        let fields = try Firestore.Encoder().encode(pet)
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(reference)
                guard snapshot.exists, snapshot.get("isDeleting") as? Bool != true else {
                    throw PetServiceError.unavailable
                }
                transaction.setData(fields, forDocument: reference)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    // MARK: - Eliminar animal

    static func deletePet(_ pet: Pet) async throws {

        guard let userId = Auth.auth().currentUser?.uid else {
            throw PetServiceError.notAuthenticated
        }

        guard pet.userId == userId else {
            throw PetServiceError.unauthorized
        }

        let reference = petsCollection(for: userId).document(pet.id)
        try await reference.updateData(["isDeleting": true])
        try await FirestoreDeletion.removeDocuments(matching: reference.collection("documents"))
        try await reference.delete()
    }
}

// MARK: - Erros

enum PetServiceError: LocalizedError {

    case notAuthenticated
    case unauthorized
    case unavailable

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Não existe nenhum utilizador autenticado."
        case .unavailable:
            return "Este animal já foi apagado ou está a ser eliminado."
        case .unauthorized:
            return "Não tens autorização para alterar este animal."
        }
    }
}
