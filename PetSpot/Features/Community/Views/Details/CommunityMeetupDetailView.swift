//
//  CommunityMeetupDetailView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI

struct CommunityMeetupDetailView: View {

    let item: CommunityItem

    private var photos: [String] {
        if !item.imageURLs.isEmpty {
            return item.imageURLs
        }

        if let imageURL = item.imageURL, !imageURL.isEmpty {
            return [imageURL]
        }

        return []
    }

    private var statusColor: Color {
        switch item.meetupStatus {
        case .open:
            return .green
        case .full:
            return .orange
        case .cancelled:
            return .red
        }
    }

    private var statusTitle: String {
        switch item.meetupStatus {
        case .open:
            return "Aberto"
        case .full:
            return "Lotado"
        case .cancelled:
            return "Cancelado"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {

                titleSection

                authorSection

                descriptionSection

                meetupInformationSection

                participantsSection

                if !photos.isEmpty {
                    imageSection
                }
            }
            .padding()
        }
        .navigationTitle("Encontro")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Título

    private var titleSection: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text(item.title ?? "Encontro")
                .font(.title2)
                .fontWeight(.bold)

            HStack {

                Image(systemName: "circle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(statusColor)

                Text(statusTitle)
                    .font(.subheadline.bold())
                    .foregroundStyle(statusColor)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(statusColor.opacity(0.12))
            .clipShape(Capsule())
        }
    }

    // MARK: - Autor

    private var authorSection: some View {
        HStack(spacing: 12) {

            Image(systemName: "person.circle.fill")
                .font(.system(size: 42))
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 4) {

                Text(item.authorName)
                    .font(.headline)

                Text(item.createdAt.formatted(
                    date: .abbreviated,
                    time: .shortened
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }

    // MARK: - Descrição

    private var descriptionSection: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text("Sobre o encontro")
                .font(.headline)

            Text(item.content)
                .font(.body)
                .lineSpacing(4)
                .textSelection(.enabled)
        }
    }

    // MARK: - Informação do encontro

    private var meetupInformationSection: some View {
        VStack(alignment: .leading, spacing: 16) {

            Text("Informação do encontro")
                .font(.headline)

            if let date = item.meetupDate {

                informationRow(
                    icon: "calendar",
                    title: "Data",
                    value: date.formatted(date: .long, time: .omitted)
                )

                informationRow(
                    icon: "clock",
                    title: "Hora",
                    value: date.formatted(date: .omitted, time: .shortened)
                )
            }

            informationRow(
                icon: "mappin.and.ellipse",
                title: "Localização",
                value: item.location
            )

            informationRow(
                icon: "pawprint.fill",
                title: "Espécies aceites",
                value: item.acceptedSpecies.isEmpty
                ? "Não indicadas"
                : item.acceptedSpecies.joined(separator: ", ")
            )
        }
    }

    
    // MARK: - Participantes

    private var participantsSection: some View {
        NavigationLink {
            CommunityParticipantsView(item: item)
        } label: {
            VStack(alignment: .leading, spacing: 14) {

                HStack {
                    Text("Participantes")
                        .font(.headline)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                informationRow(
                    icon: "person.2.fill",
                    title: "Participantes",
                    value: "\(item.participantsCount)"
                )

                if let limit = item.maxParticipants {

                    informationRow(
                        icon: "person.crop.circle.badge.checkmark",
                        title: "Limite",
                        value: "\(limit) participantes"
                    )

                    ProgressView(
                        value: min(
                            Double(item.participantsCount),
                            Double(limit)
                        ),
                        total: Double(limit)
                    )
                    .tint(statusColor)

                } else {

                    Text("Sem limite de participantes definido.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text("Ver participantes e participar no encontro")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Imagens

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text("Fotografias")
                .font(.headline)

            ForEach(Array(photos.enumerated()), id: \.offset) { index, url in

                AsyncImage(url: URL(string: url)) { phase in

                    switch phase {

                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 12))

                    case .failure, .empty:
                        imagePlaceholder

                    @unknown default:
                        imagePlaceholder
                    }
                }
            }
        }
    }

    private var imagePlaceholder: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color.gray.opacity(0.12))
            .frame(height: 220)
            .overlay {
                ProgressView()
            }
    }

    // MARK: - Componentes

    private func informationRow(
        icon: String,
        title: String,
        value: String?
    ) -> some View {

        HStack(alignment: .top, spacing: 12) {

            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.green)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {

                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(value?.isEmpty == false ? value! : "Não indicado")
                    .font(.body)
            }

            Spacer()
        }
    }
}
