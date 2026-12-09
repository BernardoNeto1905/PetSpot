//
//  CommunityParticipantService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum CommunityParticipantService {

    private static let db = Firestore.firestore()

    // MARK: - Referências Firestore

    private static func meetupDocument(itemID: String) -> DocumentReference {
        db.collection("communityItems").document(itemID)
    }

    private static func participantsCollection(
        itemID: String
    ) -> CollectionReference {
        meetupDocument(itemID: itemID).collection("participants")
    }

    // MARK: - Ouvir participantes em tempo real

    @discardableResult
    static func listenToParticipants(
        itemID: String,
        onUpdate: @escaping (Result<[CommunityParticipant], Error>) -> Void
    ) -> ListenerRegistration {

        participantsCollection(itemID: itemID)
            .order(by: "createdAt", descending: false)
            .addSnapshotListener { snapshot, error in

                if let error {
                    onUpdate(.failure(error))
                    return
                }

                let participants = snapshot?.documents.compactMap {
                    CommunityParticipant(
                        id: $0.documentID,
                        data: $0.data()
                    )
                } ?? []

                onUpdate(.success(participants))
            }
    }

    // MARK: - Criar ou atualizar participação

    static func setParticipation(
        itemID: String,
        status: MeetupParticipationStatus
    ) async throws {

        guard let user = Auth.auth().currentUser else {
            throw CommunityParticipantServiceError.notAuthenticated
        }

        let meetupRef = meetupDocument(itemID: itemID)

        // Um documento por utilizador e por encontro.
        let participantRef = participantsCollection(itemID: itemID)
            .document(user.uid)

        try await runTransaction { transaction in

            // Ler o encontro.
            let meetupSnapshot = try transaction.getDocument(meetupRef)

            guard let meetupData = meetupSnapshot.data(), meetupData["isDeleting"] as? Bool != true else {
                throw CommunityParticipantServiceError.meetupNotFound
            }

            guard let type = meetupData["type"] as? String,
                  type == CommunityItemType.meetup.rawValue else {
                throw CommunityParticipantServiceError.invalidMeetup
            }

            let meetupStatus = CommunityMeetupStatus(
                rawValue: meetupData["meetupStatus"] as? String ?? "open"
            ) ?? .open

            guard meetupStatus != .cancelled else {
                throw CommunityParticipantServiceError.meetupCancelled
            }

            // Ler a participação atual do utilizador.
            let participantSnapshot = try transaction.getDocument(
                participantRef
            )

            let previousStatus: MeetupParticipationStatus?

            if let data = participantSnapshot.data(),
               let statusString = data["status"] as? String {
                previousStatus = MeetupParticipationStatus(
                    rawValue: statusString
                )
            } else {
                previousStatus = nil
            }

            // Obter a contagem atual.
            let currentCount = max(
                0,
                meetupData["participantsCount"] as? Int ?? 0
            )

            let limit = meetupData["maxParticipants"] as? Int

            let wasConfirmed = previousStatus == .confirmed
            let willBeConfirmed = status == .confirmed

            // Só uma nova confirmação ocupa uma vaga.
            if willBeConfirmed && !wasConfirmed {

                if let limit, currentCount >= limit {
                    throw CommunityParticipantServiceError.meetupFull
                }
            }

            // Atualizar a contagem apenas quando muda
            // o número de presenças confirmadas.
            var updatedCount = currentCount

            if !wasConfirmed && willBeConfirmed {
                updatedCount += 1
            } else if wasConfirmed && !willBeConfirmed {
                updatedCount = max(0, updatedCount - 1)
            }

            let participant = CommunityParticipant(
                id: user.uid,
                authorId: user.uid,
                authorName: user.displayName ?? "Utilizador",
                status: status
            )

            transaction.setData(
                participant.firestoreData,
                forDocument: participantRef
            )

            var meetupUpdates: [String: Any] = [
                "participantsCount": updatedCount
            ]

            // Atualizar o estado do encontro quando existe limite.
            if let limit {
                meetupUpdates["meetupStatus"] =
                    updatedCount >= limit
                    ? CommunityMeetupStatus.full.rawValue
                    : CommunityMeetupStatus.open.rawValue
            }

            transaction.updateData(
                meetupUpdates,
                forDocument: meetupRef
            )
        }
    }

    // MARK: - Cancelar participação

    static func removeParticipation(itemID: String) async throws {

        guard let user = Auth.auth().currentUser else {
            throw CommunityParticipantServiceError.notAuthenticated
        }

        let meetupRef = meetupDocument(itemID: itemID)

        let participantRef = participantsCollection(itemID: itemID)
            .document(user.uid)

        try await runTransaction { transaction in

            let meetupSnapshot = try transaction.getDocument(meetupRef)

            guard let meetupData = meetupSnapshot.data(), meetupData["isDeleting"] as? Bool != true else {
                throw CommunityParticipantServiceError.meetupNotFound
            }

            guard let type = meetupData["type"] as? String,
                  type == CommunityItemType.meetup.rawValue else {
                throw CommunityParticipantServiceError.invalidMeetup
            }

            let participantSnapshot = try transaction.getDocument(
                participantRef
            )

            guard let participantData = participantSnapshot.data() else {
                throw CommunityParticipantServiceError.participationNotFound
            }

            let previousStatus = MeetupParticipationStatus(
                rawValue: participantData["status"] as? String ?? ""
            )

            let currentCount = max(
                0,
                meetupData["participantsCount"] as? Int ?? 0
            )

            var updatedCount = currentCount

            // Só diminuir se a participação estava confirmada.
            if previousStatus == .confirmed {
                updatedCount = max(0, currentCount - 1)
            }

            transaction.deleteDocument(participantRef)

            var meetupUpdates: [String: Any] = [
                "participantsCount": updatedCount
            ]

            if let limit = meetupData["maxParticipants"] as? Int {

                let currentMeetupStatus = CommunityMeetupStatus(
                    rawValue: meetupData["meetupStatus"] as? String ?? "open"
                ) ?? .open

                // Não reabrir encontros cancelados.
                if currentMeetupStatus != .cancelled {
                    meetupUpdates["meetupStatus"] =
                        updatedCount >= limit
                        ? CommunityMeetupStatus.full.rawValue
                        : CommunityMeetupStatus.open.rawValue
                }
            }

            transaction.updateData(
                meetupUpdates,
                forDocument: meetupRef
            )
        }
    }

    // MARK: - Transação Firestore

    private static func runTransaction(
        operation: @escaping (Transaction) throws -> Void
    ) async throws {

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in

            db.runTransaction({ transaction, errorPointer -> Any? in

                do {
                    try operation(transaction)
                    return nil

                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }

            }, completion: { _, error in

                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            })
        }
    }
}

// MARK: - Erros

enum CommunityParticipantServiceError: LocalizedError {

    case notAuthenticated
    case meetupNotFound
    case invalidMeetup
    case meetupCancelled
    case meetupFull
    case participationNotFound

    var errorDescription: String? {

        switch self {

        case .notAuthenticated:
            return "Tens de iniciar sessão para participar num encontro."

        case .meetupNotFound:
            return "O encontro não foi encontrado."

        case .invalidMeetup:
            return "Este elemento não é um encontro comunitário."

        case .meetupCancelled:
            return "Este encontro foi cancelado."

        case .meetupFull:
            return "O encontro já atingiu o limite de participantes."

        case .participationNotFound:
            return "Não foi encontrada uma participação para cancelar."
        }
    }
}
