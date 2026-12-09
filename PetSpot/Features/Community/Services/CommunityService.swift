//
//  CommunityService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 12/11/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore
import UIKit

enum CommunityService {

    private static let db = Firestore.firestore()
    private static let pageSize = 20

    private static var itemsCollection: CollectionReference {
        db.collection("communityItems")
    }

    struct Page {
        let items: [CommunityItem]
        let nextCursor: DocumentSnapshot?
    }

    @MainActor
    static func addItem(_ newItem: CommunityItem, images: [UIImage]) async throws {
        guard let user = Auth.auth().currentUser else { throw CommunityServiceError.notAuthenticated }
        try validateItem(newItem)

        let document = itemsCollection.document()
        let batch = db.batch()
        var item = newItem
        item.id = document.documentID
        item.authorId = user.uid
        item.createdAt = Date()
        item.likesCount = 0
        item.commentsCount = 0
        item.participantsCount = 0
        item.imageURLs = try CommunityStorageService.shared.stageImages(images, for: document, uid: user.uid, in: batch)
        item.imageURL = item.imageURLs.first

        if item.type == .meetup {
            let host = CommunityParticipant(
                id: user.uid, authorId: user.uid, authorName: item.authorName, status: .confirmed
            )
            item.participantsCount = 1
            item.meetupStatus = item.maxParticipants == 1 ? .full : .open
            batch.setData(host.firestoreData, forDocument: document.collection("participants").document(user.uid))
        }

        batch.setData(item.firestoreData, forDocument: document)
        try await batch.commit()
    }

    private static var orderedItems: Query {
        itemsCollection
            .order(by: "createdAt", descending: true)
            .order(by: FieldPath.documentID(), descending: true)
    }

    static func fetchPage(after cursor: DocumentSnapshot? = nil) async throws -> Page {
        var query = orderedItems.limit(to: pageSize)
        if let cursor { query = query.start(afterDocument: cursor) }
        let snapshot = try await query.getDocuments()
        return Page(
            items: snapshot.documents.compactMap { CommunityItem(id: $0.documentID, data: $0.data()) },
            nextCursor: snapshot.documents.count == pageSize ? snapshot.documents.last : nil
        )
    }

    static func listenToLoadedItems(
        through cursor: DocumentSnapshot?,
        loadedCount: Int,
        receive: @escaping (Page) -> Void
    ) -> ListenerRegistration {
        let limit = max(pageSize, ((loadedCount + pageSize - 1) / pageSize) * pageSize)
        let query = cursor.map { orderedItems.end(atDocument: $0) } ?? orderedItems.limit(to: limit)
        return query.addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
            guard error == nil, let snapshot, !snapshot.metadata.isFromCache else { return }
            receive(Page(
                items: snapshot.documents.compactMap { CommunityItem(id: $0.documentID, data: $0.data()) },
                nextCursor: cursor ?? (snapshot.documents.count == limit ? snapshot.documents.last : nil)
            ))
        }
    }

    static func listenToItem(id: String, receive: @escaping (CommunityItem?) -> Void) -> ListenerRegistration {
        itemsCollection.document(id).addSnapshotListener { snapshot, error in
            guard error == nil, let snapshot, snapshot.exists || !snapshot.metadata.isFromCache else { return }
            receive(snapshot.data().flatMap { CommunityItem(id: id, data: $0) })
        }
    }

    static func updateItem(_ item: CommunityItem, comparedTo original: CommunityItem) async throws {
        guard let user = Auth.auth().currentUser else { throw CommunityServiceError.notAuthenticated }
        guard user.uid == item.authorId, item.id == original.id else { throw CommunityServiceError.unauthorized }
        try validateItem(item)

        var changes: [String: Any] = [:]
        if item.content != original.content { changes["content"] = item.content }
        if item.petDescription != original.petDescription { changes["petDescription"] = item.petDescription as Any? ?? NSNull() }
        if item.title != original.title { changes["title"] = item.title as Any? ?? NSNull() }
        if item.contact != original.contact { changes["contact"] = item.contact as Any? ?? NSNull() }
        if item.location != original.location { changes["location"] = item.location as Any? ?? NSNull() }
        if item.latitude != original.latitude { changes["latitude"] = item.latitude as Any? ?? NSNull() }
        if item.longitude != original.longitude { changes["longitude"] = item.longitude as Any? ?? NSNull() }
        guard !changes.isEmpty else { return }
        let fields = changes
        let document = itemsCollection.document(item.id)
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(document)
                guard snapshot.exists, snapshot.get("isDeleting") as? Bool != true else {
                    throw CommunityServiceError.itemNotFound
                }
                guard snapshot.get("authorId") as? String == user.uid else {
                    throw CommunityServiceError.unauthorized
                }
                transaction.updateData(fields, forDocument: document)
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    static func deleteItem(_ item: CommunityItem) async throws {
        guard let user = Auth.auth().currentUser else { throw CommunityServiceError.notAuthenticated }
        let document = itemsCollection.document(item.id)
        let snapshot = try await document.getDocument(source: .server)
        guard snapshot.exists else { return }
        guard snapshot.get("authorId") as? String == user.uid else { throw CommunityServiceError.unauthorized }

        try await document.updateData(["isDeleting": true])
        let collections = item.type == .meetup ? ["messages", "participants"] : (item.type == .post ? ["comments", "likes"] : [])
        for collection in collections {
            try await FirestoreDeletion.removeDocuments(matching: document.collection(collection))
        }
        let legacyIDs = (snapshot.get("imageURLs") as? [String] ?? []) + [snapshot.get("imageURL") as? String].compactMap { $0 }
        try await CommunityStorageService.shared.deleteImages(for: item.id, uid: user.uid, legacyIDs: legacyIDs)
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
                item.petDescription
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

            guard
                !title.isEmpty,
                !item.content.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty,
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
            return "Preenche o título, descrição, data e animais aceites."

        case .invalidParticipantLimit:
            return "O limite de participantes tem de ser superior a zero."
        }
    }
}
