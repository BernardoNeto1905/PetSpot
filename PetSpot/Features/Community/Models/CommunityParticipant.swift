//
//  CommunityParticipant.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import Foundation
import FirebaseFirestore

struct CommunityParticipant: Identifiable, Equatable {

    // O ID corresponde ao UID do utilizador no Firebase Auth.
    let id: String

    let authorId: String
    let authorName: String
    let status: MeetupParticipationStatus
    let createdAt: Date

    // MARK: - Inicializador

    init(
        id: String,
        authorId: String,
        authorName: String,
        status: MeetupParticipationStatus,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.status = status
        self.createdAt = createdAt
    }

    // MARK: - Inicializador Firestore

    init?(id: String, data: [String: Any]) {

        guard
            let authorId = data["authorId"] as? String,
            let authorName = data["authorName"] as? String,
            let statusString = data["status"] as? String,
            let status = MeetupParticipationStatus(rawValue: statusString)
        else {
            return nil
        }

        self.id = id
        self.authorId = authorId
        self.authorName = authorName
        self.status = status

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
            "status": status.rawValue,
            "createdAt": Timestamp(date: createdAt)
        ]
    }
}
