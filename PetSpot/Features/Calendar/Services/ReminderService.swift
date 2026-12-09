//
//  ReminderService.swift
//  PetSpot
//
//  Created by Calvin Calvo on 24/10/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

enum ReminderService {

    private static let db = Firestore.firestore()

    // MARK: - Notificações locais

    private static func notificationID(for reminderID: String, uid: String) -> String {
        LocalNotificationService.reminderPrefix(for: uid) + reminderID
    }

    private static func syncLocalNotification(
        for reminder: Reminder,
        uid: String,
        requestPermission: Bool = true
    ) async {
        guard Auth.auth().currentUser?.uid == uid else { return }
        let service = LocalNotificationService.shared
        let notificationID = notificationID(for: reminder.id, uid: uid)

        // Se estiver concluído ou a data já tiver passado,
        // não deve existir uma notificação pendente.
        guard !reminder.isCompleted, reminder.date > Date() else {
            service.cancelNotification(id: notificationID)
            return
        }

        let status = await service.checkPermission()

        if status == .notDetermined {
            guard requestPermission else { return }
            let granted = (try? await service.requestPermission()) ?? false

            guard granted else {
                service.cancelNotification(id: notificationID)
                return
            }
        } else {
            switch status {
            case .authorized, .provisional, .ephemeral:
                break

            default:
                service.cancelNotification(id: notificationID)
                return
            }
        }

        let body: String

        if !reminder.notes.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty {
            body = reminder.notes
        } else {
            body = "Está na hora do teu lembrete no PetSpot."
        }

        guard Auth.auth().currentUser?.uid == uid else { return }
        do {
            try await service.scheduleNotification(
                id: notificationID,
                title: reminder.title,
                body: body,
                date: reminder.date
            )
            if Auth.auth().currentUser?.uid != uid {
                service.cancelNotification(id: notificationID)
            }
        } catch {
            // Uma falha na notificação não deve impedir
            // que o lembrete seja guardado no Firebase.
        }
    }

    private static func cancelLocalNotification(
        reminderID: String,
        uid: String
    ) {
        LocalNotificationService.shared.cancelNotification(
            id: notificationID(for: reminderID, uid: uid)
        )
    }

    // MARK: - Firebase

    private static func remindersCollection() throws -> CollectionReference {
        guard let userID = Auth.auth().currentUser?.uid else {
            throw ReminderServiceError.notAuthenticated
        }

        return db.collection("users")
            .document(userID)
            .collection("reminders")
    }

    // MARK: - Adicionar lembrete

    @discardableResult
    static func addReminder(
        title: String,
        date: Date,
        notes: String = "",
        category: String = "Geral",
        petID: String? = nil,
        syncWithiOSReminders: Bool = false,
        iosReminderIdentifier: String? = nil
    ) async throws -> Reminder {

        let cleanTitle = title.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanTitle.isEmpty else {
            throw ReminderServiceError.emptyTitle
        }

        let collection = try remindersCollection()
        let uid = try ownerID(of: collection)
        let document = collection.document()

        let reminder = Reminder(
            id: document.documentID,
            title: cleanTitle,
            date: date,
            notes: notes,
            isCompleted: false,
            category: category,
            syncWithiOSReminders: syncWithiOSReminders,
            iosReminderIdentifier: iosReminderIdentifier,
            petID: petID
        )

        try await document.setData([
            "id": reminder.id,
            "title": reminder.title,
            "date": reminder.date,
            "notes": reminder.notes,
            "isCompleted": reminder.isCompleted,
            "category": reminder.category,
            "syncWithiOSReminders": reminder.syncWithiOSReminders,
            "iosReminderIdentifier": (reminder.iosReminderIdentifier as Any?) ?? NSNull(),
            "petID": reminder.petID.map { $0 as Any } ?? NSNull(),
            "createdAt": FieldValue.serverTimestamp()
        ])

        await syncLocalNotification(for: reminder, uid: uid)

        return reminder
    }

    // MARK: - Obter lembretes

    static func fetchReminders() async throws -> [Reminder] {
        let snapshot = try await remindersCollection()
            .order(by: "date", descending: false)
            .getDocuments()

        return snapshot.documents.compactMap { document in
            makeReminder(
                id: document.documentID,
                data: document.data()
            )
        }
    }

    private static func fetchReminder(
        id: String,
        in collection: CollectionReference
    ) async throws -> Reminder? {
        let document = try await collection
            .document(id)
            .getDocument()

        guard let data = document.data() else {
            return nil
        }

        return makeReminder(id: document.documentID, data: data)
    }

    static func restoreLocalNotifications(for uid: String) async {
        await LocalNotificationService.shared.cancelLegacyReminders()
        guard !Task.isCancelled, Auth.auth().currentUser?.uid == uid,
              let reminders = try? await fetchReminders() else { return }
        for reminder in reminders where !reminder.isCompleted && reminder.date > Date() {
            if Task.isCancelled { return }
            await syncLocalNotification(for: reminder, uid: uid, requestPermission: false)
        }
    }

    private static func ownerID(of collection: CollectionReference) throws -> String {
        guard let uid = collection.parent?.documentID else {
            throw ReminderServiceError.notAuthenticated
        }
        return uid
    }

    private static func makeReminder(
        id: String,
        data: [String: Any]
    ) -> Reminder? {

        guard
            let title = data["title"] as? String,
            let timestamp = data["date"] as? Timestamp
        else {
            return nil
        }

        return Reminder(
            id: id,
            title: title,
            date: timestamp.dateValue(),
            notes: data["notes"] as? String ?? "",
            isCompleted: data["isCompleted"] as? Bool ?? false,
            category: data["category"] as? String ?? "Geral",
            syncWithiOSReminders: data["syncWithiOSReminders"] as? Bool ?? false,
            iosReminderIdentifier: data["iosReminderIdentifier"] as? String,
            petID: data["petID"] as? String
        )
    }

    // MARK: - Atualizar lembrete

    static func updateReminder(_ reminder: Reminder) async throws {
        let collection = try remindersCollection()
        let uid = try ownerID(of: collection)
        try await collection
            .document(reminder.id)
            .updateData([
                "title": reminder.title,
                "date": reminder.date,
                "notes": reminder.notes,
                "isCompleted": reminder.isCompleted,
                "category": reminder.category,
                "syncWithiOSReminders": reminder.syncWithiOSReminders,
                "iosReminderIdentifier": (reminder.iosReminderIdentifier as Any?) ?? NSNull(),
                "petID": reminder.petID.map { $0 as Any } ?? NSNull()
            ])

        await syncLocalNotification(for: reminder, uid: uid)
    }

    // MARK: - Concluir / reabrir lembrete

    static func setCompleted(
        reminderID: String,
        isCompleted: Bool
    ) async throws {
        let collection = try remindersCollection()
        let uid = try ownerID(of: collection)
        try await collection
            .document(reminderID)
            .updateData([
                "isCompleted": isCompleted
            ])

        if isCompleted {
            cancelLocalNotification(reminderID: reminderID, uid: uid)
        } else if let reminder = try await fetchReminder(id: reminderID, in: collection) {
            await syncLocalNotification(for: reminder, uid: uid)
        }
    }

    // MARK: - Guardar ID do lembrete do iPhone

    static func updateIOSReminderIdentifier(
        reminderID: String,
        identifier: String?
    ) async throws {

        try await remindersCollection()
            .document(reminderID)
            .updateData([
                "iosReminderIdentifier": identifier as Any? ?? NSNull()
            ])
    }

    // MARK: - Apagar lembrete

    static func deleteReminder(_ reminder: Reminder) async throws {
        let collection = try remindersCollection()
        let uid = try ownerID(of: collection)

        // Eliminar primeiro da app Lembretes da Apple, se estiver sincronizado.
        if reminder.syncWithiOSReminders,
           let identifier = reminder.iosReminderIdentifier,
           !identifier.isEmpty {

            let manager = ReminderManager()
            try await manager.deleteReminder(identifier: identifier)
        }

        // Eliminar do Firestore.
        try await collection.document(reminder.id).delete()

        // Cancelar a notificação local.
        cancelLocalNotification(reminderID: reminder.id, uid: uid)
    }
}

// MARK: - Erros

enum ReminderServiceError: LocalizedError {
    case notAuthenticated
    case emptyTitle

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "Tens de iniciar sessão para gerir os lembretes."
        case .emptyTitle:
            return "O título do lembrete não pode estar vazio."
        }
    }
}
