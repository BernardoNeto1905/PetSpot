//
//  CommunityService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 12/11/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum CommunityService {

    private static let db = Firestore.firestore()

    private static var itemsCollection: CollectionReference {
        db.collection("communityItems")
    }

    // MARK: - Criar publicação

    @discardableResult
    static func addItem(_ newItem: CommunityItem) async throws -> CommunityItem {

        guard let user = Auth.auth().currentUser else {
            throw CommunityServiceError.notAuthenticated
        }

        try validateItem(newItem)

        let document = itemsCollection.document()

        var item = newItem
        item.id = document.documentID
        item.authorId = user.uid
        item.createdAt = Date()
        item.likesCount = 0
        item.commentsCount = 0
        item.participantsCount = 0

        try await document.setData(item.firestoreData)
        
        if item.type == .meetup{
            do{
                try await CommunityParticipantService.setParticipation(
                    itemID: document.documentID,
                    status: .confirmed
                )
                
                item.participantsCount = 1
                
                if let limit = item.maxParticipants,
                   limit <= 1 {
                    item.meetupStatus = .full
                }
            } catch {
                try? await document.delete()
                
                throw error
            }
        }

        return item
    }

    // MARK: - Carregar publicações

    static func fetchItems() async throws -> [CommunityItem] {

        guard Auth.auth().currentUser != nil else {
            throw CommunityServiceError.notAuthenticated
        }

        let snapshot = try await itemsCollection
            .order(by: "createdAt", descending: true)
            .getDocuments()

        return snapshot.documents.compactMap {
            CommunityItem(id: $0.documentID, data: $0.data())
        }
    }

    // MARK: - Atualizações em tempo real

    @discardableResult
    static func listenToItems(
        onUpdate: @escaping (Result<[CommunityItem], Error>) -> Void
    ) -> ListenerRegistration {

        itemsCollection
            .order(by: "createdAt", descending: true)
            .addSnapshotListener { snapshot, error in

                if let error {
                    DispatchQueue.main.async {
                        onUpdate(.failure(error))
                    }
                    return
                }

                let items = snapshot?.documents.compactMap {
                    CommunityItem(id: $0.documentID, data: $0.data())
                } ?? []

                DispatchQueue.main.async {
                    onUpdate(.success(items))
                }
            }
    }

    // MARK: - Atualizar publicação

    static func updateItem(_ item: CommunityItem) async throws {

        guard let user = Auth.auth().currentUser else {
            throw CommunityServiceError.notAuthenticated
        }

        try validateItem(item)

        let document = itemsCollection.document(item.id)
        let snapshot = try await document.getDocument()

        guard
            let data = snapshot.data(),
            let authorId = data["authorId"] as? String
        else {
            throw CommunityServiceError.itemNotFound
        }

        guard authorId == user.uid else {
            throw CommunityServiceError.unauthorized
        }

        var updatedItem = item

        // Preservar contagens e dados controlados por outros serviços.
        updatedItem.likesCount = data["likesCount"] as? Int ?? 0
        updatedItem.commentsCount = data["commentsCount"] as? Int ?? 0
        updatedItem.participantsCount = data["participantsCount"] as? Int ?? 0

        try await document.setData(updatedItem.firestoreData)
    }

    // MARK: - Apagar publicação

    static func deleteItem(_ item: CommunityItem) async throws {

        guard let user = Auth.auth().currentUser else {
            throw CommunityServiceError.notAuthenticated
        }

        let document = itemsCollection.document(item.id)
        let snapshot = try await document.getDocument()

        guard
            let data = snapshot.data(),
            let authorId = data["authorId"] as? String
        else {
            throw CommunityServiceError.itemNotFound
        }

        guard authorId == user.uid else {
            throw CommunityServiceError.unauthorized
        }

        try await document.delete()
    }

    // MARK: - Validação

    private static func validateItem(_ item: CommunityItem) throws {

        switch item.type {

        case .post:

            guard !item.content.trimmingCharacters(
                in: .whitespacesAndNewlines
            ).isEmpty else {
                throw CommunityServiceError.emptyContent
            }

        case .alert:

            guard item.alertType != nil else {
                throw CommunityServiceError.invalidAlertType
            }

            let requiredFields = [
                item.petName,
                item.petDescription,
                item.location,
                item.contact
            ]

            guard requiredFields.allSatisfy({
                !($0 ?? "").trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty
            }) else {
                throw CommunityServiceError.missingAlertInformation
            }

        case .meetup:

            let title = item.title?.trimmingCharacters(
                in: .whitespacesAndNewlines
            ) ?? ""

            let location = item.location?.trimmingCharacters(
                in: .whitespacesAndNewlines
            ) ?? ""

            guard
                !title.isEmpty,
                !item.content.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty,
                !location.isEmpty,
                item.meetupDate != nil,
                !item.acceptedSpecies.isEmpty
            else {
                throw CommunityServiceError.missingMeetupInformation
            }

            if let limit = item.maxParticipants, limit < 1 {
                throw CommunityServiceError.invalidParticipantLimit
            }
        }
    }
}

// MARK: - Erros

enum CommunityServiceError: LocalizedError {

    case notAuthenticated
    case unauthorized
    case itemNotFound
    case emptyContent
    case invalidAlertType
    case missingAlertInformation
    case missingMeetupInformation
    case invalidParticipantLimit

    var errorDescription: String? {
        switch self {

        case .notAuthenticated:
            return "Não existe nenhum utilizador autenticado."

        case .unauthorized:
            return "Não tens autorização para alterar esta publicação."

        case .itemNotFound:
            return "A publicação não foi encontrada."

        case .emptyContent:
            return "Escreve uma mensagem antes de publicar."

        case .invalidAlertType:
            return "Seleciona se o animal está perdido ou foi encontrado."

        case .missingAlertInformation:
            return "Preenche as informações obrigatórias do aviso."

        case .missingMeetupInformation:
            return "Preenche o título, descrição, localização, data e animais aceites."

        case .invalidParticipantLimit:
            return "O limite de participantes tem de ser superior a zero."
        }
    }
}
