//
//  CommunityLikeService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 05/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum CommunityLikeService {

    private static let db = Firestore.firestore()

    private static func itemDocument(itemID: String) -> DocumentReference {
        db.collection("communityItems").document(itemID)
    }

    private static func likesCollection(itemID: String) -> CollectionReference {
        itemDocument(itemID: itemID).collection("likes")
    }

    // MARK: - Dar ou retirar gosto

    @discardableResult
    static func toggleLike(itemID: String) async throws -> Bool {

        guard let user = Auth.auth().currentUser else {
            throw CommunityLikeError.notAuthenticated
        }

        let parentDocument = itemDocument(itemID: itemID)
        let likeDocument = likesCollection(itemID: itemID)
            .document(user.uid)

        return try await withCheckedThrowingContinuation { continuation in

            db.runTransaction({ transaction, errorPointer -> Any? in

                do {
                    let parentSnapshot = try transaction.getDocument(parentDocument)

                    guard
                        let data = parentSnapshot.data(),
                        data["isDeleting"] as? Bool != true,
                        let type = data["type"] as? String,
                        type == CommunityItemType.post.rawValue
                    else {
                        throw CommunityLikeError.likesNotAllowed
                    }

                    let likeSnapshot = try transaction.getDocument(likeDocument)

                    if likeSnapshot.exists {

                        transaction.deleteDocument(likeDocument)

                        transaction.updateData(
                            ["likesCount": FieldValue.increment(Int64(-1))],
                            forDocument: parentDocument
                        )

                        return false

                    } else {

                        transaction.setData([
                            "userId": user.uid,
                            "createdAt": Timestamp(date: Date())
                        ], forDocument: likeDocument)

                        transaction.updateData(
                            ["likesCount": FieldValue.increment(Int64(1))],
                            forDocument: parentDocument
                        )

                        return true
                    }

                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }

            }, completion: { result, error in

                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: result as? Bool ?? false)
                }
            })
        }
    }

    // MARK: - Ouvir estado do gosto

    @discardableResult
    static func listenToLike(
        itemID: String,
        onUpdate: @escaping (Bool) -> Void
    ) -> ListenerRegistration? {

        guard let user = Auth.auth().currentUser else {
            onUpdate(false)
            return nil
        }

        return likesCollection(itemID: itemID)
            .document(user.uid)
            .addSnapshotListener { snapshot, _ in
                onUpdate(snapshot?.exists ?? false)
            }
    }
}

enum CommunityLikeError: LocalizedError {

    case notAuthenticated
    case likesNotAllowed

    var errorDescription: String? {

        switch self {

        case .notAuthenticated:
            return "Tens de iniciar sessão para dar gosto."

        case .likesNotAllowed:
            return "Só podes dar gosto em publicações normais."
        }
    }
}
