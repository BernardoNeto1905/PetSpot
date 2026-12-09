//
//  CommunityCommentService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum CommunityCommentService {

    private static let db = Firestore.firestore()

    // MARK: - Coleções

    private static func itemDocument(itemID: String) -> DocumentReference {
        db.collection("communityItems").document(itemID)
    }

    private static func commentsCollection(itemID: String) -> CollectionReference {
        itemDocument(itemID: itemID).collection("comments")
    }

    // MARK: - Adicionar comentário

    @discardableResult
    static func addComment(
        itemID: String,
        content: String
    ) async throws -> CommunityComment {

        guard let user = Auth.auth().currentUser else {
            throw CommunityCommentServiceError.notAuthenticated
        }

        let cleanedContent = content.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanedContent.isEmpty else {
            throw CommunityCommentServiceError.emptyContent
        }

        // Confirmar que a publicação existe e é uma publicação normal.
        let parentDocument = itemDocument(itemID: itemID)
        let parentSnapshot = try await parentDocument.getDocument()

        guard let parentData = parentSnapshot.data(), parentData["isDeleting"] as? Bool != true else {
            throw CommunityCommentServiceError.itemNotFound
        }

        guard let type = parentData["type"] as? String,
              type == CommunityItemType.post.rawValue else {
            throw CommunityCommentServiceError.commentsNotAllowed
        }

        let commentDocument = commentsCollection(itemID: itemID).document()

        let comment = CommunityComment(
            id: commentDocument.documentID,
            authorId: user.uid,
            authorName: user.displayName ?? "Utilizador",
            content: cleanedContent
        )

        // Guardar o comentário e atualizar o contador
        // na mesma operação.
        let batch = db.batch()

        batch.setData(
            comment.firestoreData,
            forDocument: commentDocument
        )

        batch.updateData(
            ["commentsCount": FieldValue.increment(Int64(1)), "lastCommentMutation": commentDocument.documentID],
            forDocument: parentDocument
        )

        try await batch.commit()

        return comment
    }

    // MARK: - Carregar comentários

    static func fetchComments(
        itemID: String
    ) async throws -> [CommunityComment] {

        let snapshot = try await commentsCollection(itemID: itemID)
            .order(by: "createdAt", descending: false)
            .getDocuments()

        return snapshot.documents.compactMap { document in
            CommunityComment(
                id: document.documentID,
                data: document.data()
            )
        }
    }

    // MARK: - Atualizações em tempo real

    @discardableResult
    static func listenToComments(
        itemID: String,
        onUpdate: @escaping (Result<[CommunityComment], Error>) -> Void
    ) -> ListenerRegistration {

        commentsCollection(itemID: itemID)
            .order(by: "createdAt", descending: false)
            .addSnapshotListener { snapshot, error in

                if let error {
                    onUpdate(.failure(error))
                    return
                }

                let comments = snapshot?.documents.compactMap { document in
                    CommunityComment(
                        id: document.documentID,
                        data: document.data()
                    )
                } ?? []

                onUpdate(.success(comments))
            }
    }

    // MARK: - Apagar comentário

    static func deleteComment(
        itemID: String,
        commentID: String
    ) async throws {

        guard let user = Auth.auth().currentUser else {
            throw CommunityCommentServiceError.notAuthenticated
        }

        let parentDocument = itemDocument(itemID: itemID)
        let commentDocument = commentsCollection(itemID: itemID)
            .document(commentID)

        // Confirmar que a publicação existe.
        let parentSnapshot = try await parentDocument.getDocument()

        guard parentSnapshot.exists, parentSnapshot.get("isDeleting") as? Bool != true else {
            throw CommunityCommentServiceError.itemNotFound
        }

        // Confirmar que o comentário existe.
        let commentSnapshot = try await commentDocument.getDocument()

        guard
            let commentData = commentSnapshot.data(),
            let authorId = commentData["authorId"] as? String
        else {
            throw CommunityCommentServiceError.commentNotFound
        }

        // Só o autor pode apagar o próprio comentário.
        guard authorId == user.uid else {
            throw CommunityCommentServiceError.unauthorized
        }

        let batch = db.batch()

        batch.deleteDocument(commentDocument)

        batch.updateData(
            ["commentsCount": FieldValue.increment(Int64(-1)), "lastCommentMutation": commentID],
            forDocument: parentDocument
        )

        try await batch.commit()
    }
}

// MARK: - Erros

enum CommunityCommentServiceError: LocalizedError {

    case notAuthenticated
    case emptyContent
    case itemNotFound
    case commentNotFound
    case commentsNotAllowed
    case unauthorized

    var errorDescription: String? {

        switch self {

        case .notAuthenticated:
            return "Tens de iniciar sessão para realizar esta ação."

        case .emptyContent:
            return "Escreve um comentário antes de publicar."

        case .itemNotFound:
            return "A publicação não foi encontrada."

        case .commentNotFound:
            return "O comentário não foi encontrado."

        case .commentsNotAllowed:
            return "Só é possível comentar publicações normais."

        case .unauthorized:
            return "Só podes apagar os teus próprios comentários."
        }
    }
}
