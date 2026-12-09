//
//  LocalNotificationService.swift
//  PetSpot
//
//  Created by Calvin Calvo on 26/10/2026.
//


import Foundation
import UserNotifications

final class LocalNotificationService {

    static let shared = LocalNotificationService()

    private let notificationCenter = UNUserNotificationCenter.current()

    private init() {}

    // MARK: - Pedir autorização

    func requestPermission() async throws -> Bool {
        return try await notificationCenter.requestAuthorization(
            options: [.alert, .sound, .badge]
        )
    }

    // MARK: - Consultar autorização

    func checkPermission() async -> UNAuthorizationStatus {
        let settings = await notificationCenter.notificationSettings()
        return settings.authorizationStatus
    }

    // MARK: - Agendar notificação

    func scheduleNotification(
        id: String,
        title: String,
        body: String,
        date: Date
    ) async throws {

        guard date > Date() else {
            throw LocalNotificationError.dateInPast
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: date
        )

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: components,
            repeats: false
        )

        let request = UNNotificationRequest(
            identifier: id,
            content: content,
            trigger: trigger
        )

        // Substituir uma notificação anterior com o mesmo identificador.
        notificationCenter.removePendingNotificationRequests(
            withIdentifiers: [id]
        )

        try await notificationCenter.add(request)
    }

    // MARK: - Cancelar uma notificação

    func cancelNotification(id: String) {
        notificationCenter.removePendingNotificationRequests(
            withIdentifiers: [id]
        )
    }

    static func reminderPrefix(for uid: String) -> String {
        "petspot_reminder_user_\(uid.count)_\(uid)_"
    }

    func cancelReminders(for uid: String?) async {
        let prefix = uid.map(Self.reminderPrefix(for:)) ?? "petspot_reminder_"
        await cancelReminders { id in
            id.hasPrefix(prefix) || Self.isLegacyReminder(id)
        }
    }

    func cancelLegacyReminders() async {
        await cancelReminders(matching: Self.isLegacyReminder)
    }

    private static func isLegacyReminder(_ id: String) -> Bool {
        id.hasPrefix("petspot_reminder_") && !id.hasPrefix("petspot_reminder_user_")
    }

    private func cancelReminders(matching matches: (String) -> Bool) async {
        let pending = await notificationCenter.pendingNotificationRequests()
        let delivered = await notificationCenter.deliveredNotifications()
        let identifiers = Set(
            (pending.map(\.identifier) + delivered.map(\.request.identifier)).filter(matches)
        )
        notificationCenter.removePendingNotificationRequests(withIdentifiers: Array(identifiers))
        notificationCenter.removeDeliveredNotifications(withIdentifiers: Array(identifiers))
    }

    // MARK: - Cancelar todas as notificações pendentes

    func cancelAllNotifications() {
        notificationCenter.removeAllPendingNotificationRequests()
    }

    // MARK: - Consultar notificações pendentes

    func pendingNotifications() async -> [UNNotificationRequest] {
        return await notificationCenter.pendingNotificationRequests()
    }
}

// MARK: - Erros

enum LocalNotificationError: LocalizedError {
    case dateInPast

    var errorDescription: String? {
        switch self {
        case .dateInPast:
            return "A data da notificação tem de ser futura."
        }
    }
}
