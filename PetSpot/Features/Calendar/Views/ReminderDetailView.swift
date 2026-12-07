//
//  ReminderDetailView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 05/12/2026.
//

import SwiftUI

struct ReminderDetailView: View {

    @Environment(\.dismiss) private var dismiss

    let reminder: Reminder
    let pet: Pet?
    let onDelete: (String) -> Void

    @State private var showingDeleteConfirmation = false
    @State private var errorMessage: String?
    @State private var isDeleting = false

    private let primaryGreen = Color(
        red: 0.0,
        green: 0.68,
        blue: 0.45
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {

                // Ícone e título
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: iconForCategory(reminder.category))
                        .font(.system(size: 30))
                        .foregroundColor(primaryGreen)
                        .padding(18)
                        .background(primaryGreen.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                    Text(reminder.title)
                        .font(.title2.bold())

                    Text(reminder.category)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Divider()

                // Data e hora
                detailRow(
                    icon: "calendar",
                    title: "Data",
                    value: reminder.date.formatted(
                        .dateTime
                            .locale(Locale(identifier: "pt_PT"))
                            .hour()
                            .minute()
                    )
                )

                detailRow(
                    icon: "clock",
                    title: "Hora",
                    value: reminder.date.formatted(
                        .dateTime
                            .locale(Locale(identifier: "pt_PT"))
                            .hour()
                            .minute()
                    )
                )

                // Animal associado
                if let pet {
                    detailRow(
                        icon: "pawprint.fill",
                        title: "Animal",
                        value: pet.name
                    )
                } else {
                    detailRow(
                        icon: "pawprint",
                        title: "Animal",
                        value: "Sem animal associado"
                    )
                }

                // Estado
                detailRow(
                    icon: reminder.isCompleted
                        ? "checkmark.circle.fill"
                        : "circle",
                    title: "Estado",
                    value: reminder.isCompleted
                        ? "Concluído"
                        : "Por concluir"
                )

                // Notas
                VStack(alignment: .leading, spacing: 10) {
                    Label("Notas", systemImage: "note.text")
                        .font(.headline)

                    Text(
                        reminder.notes.trimmingCharacters(
                            in: .whitespacesAndNewlines
                        ).isEmpty
                        ? "Sem notas adicionais."
                        : reminder.notes
                    )
                    .font(.body)
                    .foregroundColor(
                        reminder.notes.trimmingCharacters(
                            in: .whitespacesAndNewlines
                        ).isEmpty
                        ? .secondary
                        : .primary
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider()

                // Eliminar
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    HStack {
                        if isDeleting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "trash")
                        }

                        Text("Eliminar lembrete")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundColor(.white)
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(isDeleting)
            }
            .padding(20)
        }
        .background(Color(
            red: 0.96,
            green: 0.96,
            blue: 0.98
        ).ignoresSafeArea())
        .navigationTitle("Detalhes")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Eliminar lembrete?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Eliminar lembrete", role: .destructive) {
                Task {
                    await deleteReminder()
                }
            }

            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Esta ação não pode ser desfeita.")
        }
        .alert("Não foi possível eliminar", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {
                errorMessage = nil
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func detailRow(
        icon: String,
        title: String,
        value: String
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(primaryGreen)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(value)
                    .font(.body.weight(.medium))
            }

            Spacer()
        }
    }

    private func iconForCategory(_ category: String) -> String {
        switch category.lowercased() {
        case "desparasitação", "comprimido":
            return "pill.fill"
        case "vacina":
            return "syringe.fill"
        case "consulta":
            return "stethoscope"
        default:
            return "bell.fill"
        }
    }

    @MainActor
    private func deleteReminder() async {
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await ReminderService.deleteReminder(reminder)

            onDelete(reminder.id)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
