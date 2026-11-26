//
//  CommunityMeetupCardView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI

struct CommunityMeetupCardView: View {

    let item: CommunityItem

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.65,
        blue: 0.45
    )

    private var photos: [String] {

        if !item.imageURLs.isEmpty {
            return item.imageURLs
        }

        if let imageURL = item.imageURL {
            return [imageURL]
        }

        return []
    }

    private var meetupStatusTitle: String {

        switch item.meetupStatus {

        case .open:
            return "Inscrições abertas"

        case .full:
            return "Lotado"

        case .cancelled:
            return "Cancelado"
        }
    }

    private var meetupStatusColor: Color {

        switch item.meetupStatus {

        case .open:
            return petSpotGreen

        case .full:
            return .orange

        case .cancelled:
            return .red
        }
    }

    var body: some View {
        
        NavigationLink {
            CommunityMeetupDetailView(item: item)
        } label: {

            VStack(alignment: .leading, spacing: 14) {

                header

                if let title = item.title,
                   !title.isEmpty {

                    Text(title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                }

                if !item.content.isEmpty {

                    Text(item.content)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                meetupInformation

                imageGallery

                footer
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay {

                RoundedRectangle(cornerRadius: 18)
                    .stroke(petSpotGreen.opacity(0.25), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Cabeçalho

    private var header: some View {

        HStack(spacing: 10) {

            Image(systemName: "calendar")
                .font(.title2)
                .foregroundStyle(petSpotGreen)

            VStack(alignment: .leading, spacing: 3) {

                Text(item.authorName)
                    .font(.subheadline.weight(.semibold))

                Text(item.createdAt.formatted(
                    .relative(presentation: .named)
                ))
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Text("ENCONTRO")
                .font(.caption2.weight(.bold))
                .foregroundStyle(petSpotGreen)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(petSpotGreen.opacity(0.10))
                .clipShape(Capsule())
        }
    }

    // MARK: - Informação do encontro

    private var meetupInformation: some View {

        VStack(alignment: .leading, spacing: 12) {

            // Estado

            Label(
                meetupStatusTitle,
                systemImage: statusIcon
            )
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(meetupStatusColor)

            // Localização

            if let location = item.location,
               !location.isEmpty {

                Label(
                    location,
                    systemImage: "mappin.and.ellipse"
                )
                .font(.subheadline)
            }

            // Data

            if let date = item.meetupDate {

                Label(
                    date.formatted(
                        date: .abbreviated,
                        time: .shortened
                    ),
                    systemImage: "clock"
                )
                .font(.subheadline)
            }

            // Animais aceites

            if !item.acceptedSpecies.isEmpty {

                VStack(alignment: .leading, spacing: 6) {

                    Label(
                        "Animais aceites",
                        systemImage: "pawprint.fill"
                    )
                    .font(.subheadline.weight(.medium))

                    Text(item.acceptedSpecies.joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            // Participantes

            participantsInformation
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(petSpotGreen.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var statusIcon: String {

        switch item.meetupStatus {

        case .open:
            return "checkmark.circle.fill"

        case .full:
            return "person.2.fill"

        case .cancelled:
            return "xmark.circle.fill"
        }
    }

    // MARK: - Participantes

    private var participantsInformation: some View {

        VStack(alignment: .leading, spacing: 6) {

            Label(
                "Participantes",
                systemImage: "person.2"
            )
            .font(.subheadline.weight(.medium))

            if let maxParticipants = item.maxParticipants {

                Text(
                    "\(item.participantsCount) / \(maxParticipants) participantes"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)

            } else {

                Text(
                    "\(item.participantsCount) participantes"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Galeria

    @ViewBuilder
    private var imageGallery: some View {

        if !photos.isEmpty {

            if photos.count == 1 {

                remoteImage(photos[0])
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

            } else {

                ScrollView(.horizontal, showsIndicators: false) {

                    HStack(spacing: 10) {

                        ForEach(photos, id: \.self) { url in

                            remoteImage(url)
                                .frame(width: 250, height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }
        }
    }

    private func remoteImage(_ urlString: String) -> some View {

        AsyncImage(url: URL(string: urlString)) { phase in

            switch phase {

            case .success(let image):

                image
                    .resizable()
                    .scaledToFill()

            case .failure:

                imagePlaceholder

            case .empty:

                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            @unknown default:

                imagePlaceholder
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .tertiarySystemGroupedBackground))
        .clipped()
    }

    private var imagePlaceholder: some View {

        Image(systemName: "photo")
            .font(.largeTitle)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Rodapé

    private var footer: some View {

        HStack {

            Spacer()

            ShareLink(
                item: shareText,
                subject: Text("Encontro PetSpot")
            ) {

                Label(
                    "Partilhar encontro",
                    systemImage: "square.and.arrow.up"
                )
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // MARK: - Partilha

    private var shareText: String {

        var text = item.title ?? "Encontro PetSpot"

        text += "\n\(item.content)"

        if let location = item.location {
            text += "\nLocalização: \(location)"
        }

        if let date = item.meetupDate {
            text += "\nData: \(date.formatted(date: .abbreviated, time: .shortened))"
        }

        if !item.acceptedSpecies.isEmpty {
            text += "\nAnimais aceites: \(item.acceptedSpecies.joined(separator: ", "))"
        }

        return text
    }
}

