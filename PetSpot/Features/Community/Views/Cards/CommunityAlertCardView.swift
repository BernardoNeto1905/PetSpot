//
//  CommunityAlertCardView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI

struct CommunityAlertCardView: View {

    let item: CommunityItem

    private var isLost: Bool {
        item.alertType == .lost
    }

    private var alertColor: Color {
        isLost ? .red : Color(
            red: 0.0,
            green: 0.65,
            blue: 0.45
        )
    }

    private var alertTitle: String {
        item.alertType?.title ?? "Aviso"
    }

    private var photos: [String] {

        if !item.imageURLs.isEmpty {
            return item.imageURLs
        }

        if let imageURL = item.imageURL {
            return [imageURL]
        }

        return []
    }

    var body: some View {
        
        NavigationLink {
            CommunityAlertDetailView(item: item)
        } label: {

            VStack(alignment: .leading, spacing: 14) {

                header

                alertInformation

                if !item.content.isEmpty {

                    Text(item.content)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                imageGallery

                footer
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay {

                RoundedRectangle(cornerRadius: 18)
                    .stroke(
                        alertColor.opacity(0.30),
                        lineWidth: 1
                    )
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Cabeçalho

    private var header: some View {

        HStack(spacing: 10) {

            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(alertColor)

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

            Text(alertTitle.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(alertColor)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(alertColor.opacity(0.10))
                .clipShape(Capsule())
        }
    }

    // MARK: - Informação do animal

    private var alertInformation: some View {

        VStack(alignment: .leading, spacing: 10) {

            if let petName = item.petName,
               !petName.isEmpty {

                Label(
                    petName,
                    systemImage: "pawprint.fill"
                )
                .font(.headline)
            }

            if let petType = item.petType {

                Label(
                    petType,
                    systemImage: "pawprint"
                )
                .font(.subheadline)
            }

            if let petDescription = item.petDescription,
               !petDescription.isEmpty {

                Text(petDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let location = item.location,
               !location.isEmpty {

                Label(
                    location,
                    systemImage: "mappin.and.ellipse"
                )
                .font(.subheadline)
            }

            if let date = item.lastSeenDate {

                Label(
                    date.formatted(
                        date: .abbreviated,
                        time: .shortened
                    ),
                    systemImage: "clock"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if let contact = item.contact,
               !contact.isEmpty {

                Label(
                    contact,
                    systemImage: "phone"
                )
                .font(.subheadline)
                .foregroundStyle(alertColor)
            }

            if item.isResolved {

                Label(
                    "Animal encontrado",
                    systemImage: "checkmark.circle.fill"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    Color(red: 0.0, green: 0.65, blue: 0.45)
                )
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alertColor.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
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
                subject: Text("Alerta PetSpot")
            ) {

                Label(
                    "Partilhar alerta",
                    systemImage: "square.and.arrow.up"
                )
            }
        }
        .font(.caption)
        .foregroundStyle(alertColor)
    }

    // MARK: - Partilha

    private var shareText: String {

        var text = "\(alertTitle): \(item.petName ?? "Animal")"

        if let location = item.location {
            text += "\nLocalização: \(location)"
        }

        if let date = item.lastSeenDate {
            text += "\nData: \(date.formatted(date: .abbreviated, time: .shortened))"
        }

        if let contact = item.contact {
            text += "\nContacto: \(contact)"
        }

        if !item.petDescription.isNilOrEmpty {
            text += "\nDescrição: \(item.petDescription ?? "")"
        }

        return text
    }
}

// MARK: - Auxiliar

private extension Optional where Wrapped == String {

    var isNilOrEmpty: Bool {
        self?.isEmpty ?? true
    }
}

