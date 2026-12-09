//
//  CommunityParticipantsView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct CommunityParticipantsView: View {
    @EnvironmentObject private var moderation: CommunityModeration

    private var visibleParticipants: [CommunityParticipant] {
        participants.filter { !moderation.isBlocked($0.authorId) }
    }


    let item: CommunityItem

    @State private var participants: [CommunityParticipant] = []
    @State private var selectedStatus: MeetupParticipationStatus?

    @State private var isLoading = true
    @State private var isUpdating = false
    @State private var errorMessage: String?

    @State private var listener: ListenerRegistration?

    private var currentUserID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var confirmedParticipants: [CommunityParticipant] {
        visibleParticipants.filter { $0.status == .confirmed }
    }

    private var maybeParticipants: [CommunityParticipant] {
        visibleParticipants.filter { $0.status == .maybe }
    }

    private var currentUserParticipation: CommunityParticipant? {
        participants.first {
            $0.authorId == currentUserID
        }
    }

    private var isMeetupAvailable: Bool {
        item.meetupStatus == .open
    }

    private var hasReachedLimit: Bool {
        guard let limit = item.maxParticipants else {
            return false
        }

        return confirmedParticipants.count >= limit
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                participationSummary

                if isMeetupAvailable {
                    participationActions
                } else {
                    meetupUnavailableMessage
                }

                participantsList
            }
            .padding()
        }
        .navigationTitle("Participantes")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            startListening()
        }
        .onDisappear {
            stopListening()
        }
        .alert(
            "Erro",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Resumo

    private var participationSummary: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("Participação no encontro")
                .font(.headline)

            HStack {

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(confirmedParticipants.count)")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("Confirmados")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(maybeParticipants.count)")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("Talvez")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let limit = item.maxParticipants {

                ProgressView(
                    value: min(
                        Double(confirmedParticipants.count),
                        Double(limit)
                    ),
                    total: Double(limit)
                )
                .tint(.green)

                Text("\(confirmedParticipants.count) de \(limit) vagas confirmadas")
                    .font(.caption)
                    .foregroundStyle(.secondary)

            } else {

                Text("Sem limite de participantes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color.green.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Ações de participação

    private var participationActions: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text("A tua participação")
                .font(.headline)

            if currentUserParticipation != nil {

                Text("Já tens uma participação registada.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if currentUserParticipation?.status == .confirmed {
                    Label(
                        "Presença confirmada",
                        systemImage: "checkmark.circle.fill"
                    )
                    .foregroundStyle(.green)

                } else {
                    Label(
                        "Participação por confirmar",
                        systemImage: "questionmark.circle.fill"
                    )
                    .foregroundStyle(.orange)
                }

                Button(role: .destructive) {
                    removeParticipation()
                } label: {
                    Text("Cancelar participação")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(isUpdating)

            } else {

                Button {
                    updateParticipation(to: .confirmed)
                } label: {
                    Label(
                        "Confirmar presença",
                        systemImage: "checkmark.circle.fill"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled(isUpdating || hasReachedLimit)

                Button {
                    updateParticipation(to: .maybe)
                } label: {
                    Label(
                        "Talvez participe",
                        systemImage: "questionmark.circle"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(isUpdating)
            }

            if hasReachedLimit && currentUserParticipation == nil {
                Text("O encontro já atingiu o limite de participantes confirmados.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if isUpdating {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Encontro indisponível

    private var meetupUnavailableMessage: some View {
        Label(
            item.meetupStatus == .full
                ? "Este encontro já está lotado."
                : "Este encontro foi cancelado.",
            systemImage: "info.circle.fill"
        )
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Lista de participantes

    private var participantsList: some View {
        VStack(alignment: .leading, spacing: 18) {

            Text("Lista de participantes")
                .font(.headline)

            if isLoading {

                ProgressView("A carregar participantes...")
                    .frame(maxWidth: .infinity)

            } else if visibleParticipants.isEmpty {

                ContentUnavailableView(
                    "Sem participantes",
                    systemImage: "person.2",
                    description: Text("Ainda ninguém se inscreveu neste encontro.")
                )

            } else {

                if !confirmedParticipants.isEmpty {

                    participantGroup(
                        title: "Confirmados",
                        participants: confirmedParticipants,
                        icon: "checkmark.circle.fill",
                        color: .green
                    )
                }

                if !maybeParticipants.isEmpty {

                    participantGroup(
                        title: "Talvez participem",
                        participants: maybeParticipants,
                        icon: "questionmark.circle.fill",
                        color: .orange
                    )
                }
            }
        }
    }

    // MARK: - Grupo de participantes

    private func participantGroup(
        title: String,
        participants: [CommunityParticipant],
        icon: String,
        color: Color
    ) -> some View {

        VStack(alignment: .leading, spacing: 12) {

            Label(title, systemImage: icon)
                .font(.subheadline.bold())
                .foregroundStyle(color)

            ForEach(participants) { participant in

                HStack(spacing: 12) {

                    Image(systemName: "person.circle.fill")
                        .font(.system(size: 38))
                        .foregroundStyle(color)

                    VStack(alignment: .leading, spacing: 4) {

                        Text(participant.authorName)
                            .font(.subheadline)
                            .fontWeight(.medium)

                        Text(
                            participant.authorId == currentUserID
                                ? "Tu"
                                : "Participante"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Spacer()
                }
            }
        }
    }

    // MARK: - Firebase

    private func startListening() {

        guard listener == nil else { return }

        listener = CommunityParticipantService.listenToParticipants(
            itemID: item.id
        ) { result in

            DispatchQueue.main.async {

                isLoading = false

                switch result {

                case .success(let fetchedParticipants):
                    participants = fetchedParticipants

                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: - Atualizar participação

    private func updateParticipation(
        to status: MeetupParticipationStatus
    ) {

        guard Auth.auth().currentUser != nil else {
            errorMessage = "Tens de iniciar sessão para participar."
            return
        }

        isUpdating = true

        Task {
            do {

                try await CommunityParticipantService.setParticipation(
                    itemID: item.id,
                    status: status
                )

                await MainActor.run {
                    isUpdating = false
                }

            } catch {

                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isUpdating = false
                }
            }
        }
    }

    // MARK: - Remover participação

    private func removeParticipation() {

        isUpdating = true

        Task {
            do {

                try await CommunityParticipantService.removeParticipation(
                    itemID: item.id
                )

                await MainActor.run {
                    isUpdating = false
                }

            } catch {

                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isUpdating = false
                }
            }
        }
    }
}
