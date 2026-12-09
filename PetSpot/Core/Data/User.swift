//
//  User.swift
//  PetSpot
//
//  Created by Calvin Calvo on 21/10/2026.
//

import Foundation
import FirebaseFirestore

struct FirestoreUser: Codable, Identifiable {
    @DocumentID var id: String?

    var name: String
    var email: String
    var phoneNumber: String?
    var profilePhotoBase64: String?
    var createdAt: Date?

    static func document(for uid: String) -> DocumentReference {
        Firestore.firestore().collection("users").document(uid)
    }

    static func ensureProfile(uid: String, name: String, email: String) async throws {
        let document = document(for: uid)
        _ = try await Firestore.firestore().runTransaction { transaction, errorPointer -> Any? in
            do {
                let existing = try transaction.getDocument(document).data() ?? [:]
                var fields: [String: Any] = [:]
                let existingName = existing["name"] as? String ?? ""

                if existingName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    fields["name"] = name
                }
                if existing["email"] as? String != email {
                    fields["email"] = email
                }
                if !(existing["createdAt"] is Timestamp) {
                    fields["createdAt"] = FieldValue.serverTimestamp()
                }
                if !fields.isEmpty {
                    transaction.setData(fields, forDocument: document, merge: true)
                }
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }
}
