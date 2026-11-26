//
//  CommunityComment.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import Foundation
import FirebaseFirestore

struct CommunityComment: Identifiable, Equatable {

    let id: String
    let authorId: String
    let authorName: String
    let content: String
    let createdAt: Date

    // MARK: - Inicializador

    init(
        id: String,
        authorId: String,
        authorName: String,
        content: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.content = content
        self.createdAt = createdAt
    }

    // MARK: - Inicializador Firestore

    init?(id: String, data: [String: Any]) {

        guard
            let authorId = data["authorId"] as? String,
            let authorName = data["authorName"] as? String,
            let content = data["content"] as? String
        else {
            return nil
        }

        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.content = content

        self.createdAt =
            (data["createdAt"] as? Timestamp)?.dateValue()
            ?? (data["createdAt"] as? Date)
            ?? Date()
    }

    // MARK: - Dados para Firestore

    var firestoreData: [String: Any] {
        [
            "authorId": authorId,
            "authorName": authorName,
            "content": content,
            "createdAt": Timestamp(date: createdAt)
        ]
    }
}
