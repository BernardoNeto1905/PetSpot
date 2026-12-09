//
//  CommunityItem.swift
//  PetSpot
//
//  Created by Bernardo Neto on 12/11/2026.
//

import Foundation
import FirebaseFirestore

// MARK: - Tipo de publicação

enum CommunityItemType: String, CaseIterable, Identifiable {
    case post
    case alert
    case meetup

    var id: String { rawValue }

    var title: String {
        switch self {
        case .post: return "Publicação"
        case .alert: return "Aviso"
        case .meetup: return "Encontro"
        }
    }
}

// MARK: - Categoria

enum CommunityCategory: String, CaseIterable, Identifiable {
    case general = "Geral"
    case lostPets = "Pets Perdidos"
    case meetups = "Encontros"
    case tips = "Dicas"

    var id: String { rawValue }
}

// MARK: - Tipo de alerta

enum CommunityAlertType: String, CaseIterable, Identifiable {
    case lost
    case found

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lost: return "Animal perdido"
        case .found: return "Animal encontrado"
        }
    }
}

// MARK: - Estado do encontro

enum CommunityMeetupStatus: String, CaseIterable {
    case open
    case full
    case cancelled
}

// MARK: - Estado da participação

enum MeetupParticipationStatus: String, CaseIterable {
    case confirmed
    case maybe
}

// MARK: - Modelo principal

struct CommunityItem: Identifiable, Equatable {

    var id: String
    var isDeleting = false

    var type: CommunityItemType
    var category: CommunityCategory

    // Autor
    var authorId: String
    var authorName: String

    // Conteúdo
    var content: String
    var title: String?
    var imageURL: String?
    var imageURLs: [String]

    // Animal
    var petID: String?
    var petName: String?
    var petType: String?
    var petDescription: String?

    // Avisos
    var alertType: CommunityAlertType?
    var location: String?
    var latitude: Double?
    var longitude: Double?
    var lastSeenDate: Date?
    var contact: String?
    var isResolved: Bool

    // Encontros
    var meetupDate: Date?
    var acceptedSpecies: [String]
    var maxParticipants: Int?
    var meetupStatus: CommunityMeetupStatus
    var participantsCount: Int

    // Interações
    var likesCount: Int
    var commentsCount: Int

    // Data
    var createdAt: Date

    init(
        id: String = UUID().uuidString,
        type: CommunityItemType,
        category: CommunityCategory,
        authorId: String,
        authorName: String,
        content: String,
        title: String? = nil,
        imageURL: String? = nil,
        imageURLs: [String] = [],
        petID: String? = nil,
        petName: String? = nil,
        petType: String? = nil,
        petDescription: String? = nil,
        alertType: CommunityAlertType? = nil,
        location: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        lastSeenDate: Date? = nil,
        contact: String? = nil,
        isResolved: Bool = false,
        meetupDate: Date? = nil,
        acceptedSpecies: [String] = [],
        maxParticipants: Int? = nil,
        meetupStatus: CommunityMeetupStatus = .open,
        participantsCount: Int = 0,
        likesCount: Int = 0,
        commentsCount: Int = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.type = type
        self.category = category
        self.authorId = authorId
        self.authorName = authorName
        self.content = content
        self.title = title
        self.imageURL = imageURL
        self.imageURLs = imageURLs
        self.petID = petID
        self.petName = petName
        self.petType = petType
        self.petDescription = petDescription
        self.alertType = alertType
        self.location = location
        self.latitude = latitude
        self.longitude = longitude
        self.lastSeenDate = lastSeenDate
        self.contact = contact
        self.isResolved = isResolved
        self.meetupDate = meetupDate
        self.acceptedSpecies = acceptedSpecies
        self.maxParticipants = maxParticipants
        self.meetupStatus = meetupStatus
        self.participantsCount = participantsCount
        self.likesCount = likesCount
        self.commentsCount = commentsCount
        self.createdAt = createdAt
    }

    // MARK: - Firestore para modelo

    init?(id: String, data: [String: Any]) {

        guard
            let typeString = data["type"] as? String,
            let type = CommunityItemType(rawValue: typeString),
            let categoryString = data["category"] as? String,
            let category = CommunityCategory(rawValue: categoryString),
            let authorId = data["authorId"] as? String,
            let authorName = data["authorName"] as? String,
            let content = data["content"] as? String
        else {
            return nil
        }

        self.id = id
        self.isDeleting = data["isDeleting"] as? Bool ?? false
        self.type = type
        self.category = category
        self.authorId = authorId
        self.authorName = authorName
        self.content = content

        self.title = data["title"] as? String
        self.imageURL = data["imageURL"] as? String
        self.imageURLs = data["imageURLs"] as? [String] ?? []

        self.petID = data["petID"] as? String
        self.petName = data["petName"] as? String
        self.petType = data["petType"] as? String
        self.petDescription = data["petDescription"] as? String

        if let value = data["alertType"] as? String {
            self.alertType = CommunityAlertType(rawValue: value)
        } else {
            self.alertType = nil
        }

        self.location = data["location"] as? String
        self.latitude = data["latitude"] as? Double
        self.longitude = data["longitude"] as? Double
        self.lastSeenDate = (data["lastSeenDate"] as? Timestamp)?.dateValue()
            ?? (data["lastSeenDate"] as? Date)
        self.contact = data["contact"] as? String
        self.isResolved = data["isResolved"] as? Bool ?? false

        self.meetupDate = (data["meetupDate"] as? Timestamp)?.dateValue()
            ?? (data["meetupDate"] as? Date)

        self.acceptedSpecies = data["acceptedSpecies"] as? [String] ?? []
        self.maxParticipants = data["maxParticipants"] as? Int

        if let status = data["meetupStatus"] as? String {
            self.meetupStatus = CommunityMeetupStatus(rawValue: status) ?? .open
        } else {
            self.meetupStatus = .open
        }

        self.participantsCount = data["participantsCount"] as? Int ?? 0
        self.likesCount = data["likesCount"] as? Int ?? 0
        self.commentsCount = data["commentsCount"] as? Int ?? 0

        self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
            ?? (data["createdAt"] as? Date)
            ?? Date()
    }

    // MARK: - Modelo para Firestore

    var firestoreData: [String: Any] {
        [
            "id": id,
            "type": type.rawValue,
            "category": category.rawValue,
            "authorId": authorId,
            "authorName": authorName,
            "content": content,
            "title": title as Any? ?? NSNull(),
            "imageURL": imageURL as Any? ?? NSNull(),
            "imageURLs": imageURLs,
            "petID": petID as Any? ?? NSNull(),
            "petName": petName as Any? ?? NSNull(),
            "petType": petType as Any? ?? NSNull(),
            "petDescription": petDescription as Any? ?? NSNull(),
            "alertType": alertType?.rawValue as Any? ?? NSNull(),
            "location": location as Any? ?? NSNull(),
            "latitude": latitude as Any? ?? NSNull(),
            "longitude": longitude as Any? ?? NSNull(),
            "lastSeenDate": lastSeenDate as Any? ?? NSNull(),
            "contact": contact as Any? ?? NSNull(),
            "isResolved": isResolved,
            "meetupDate": meetupDate as Any? ?? NSNull(),
            "acceptedSpecies": acceptedSpecies,
            "maxParticipants": maxParticipants as Any? ?? NSNull(),
            "meetupStatus": meetupStatus.rawValue,
            "participantsCount": participantsCount,
            "likesCount": likesCount,
            "commentsCount": commentsCount,
            "createdAt": createdAt
        ]
    }
    
    // MARK: - Expiração do meetup

    var isMeetupExpired: Bool {
        guard type == .meetup,
              let meetupDate else {
            return false
        }

        let expirationDate = meetupDate.addingTimeInterval(24 * 60 * 60)

        return Date() >= expirationDate
    }
}
