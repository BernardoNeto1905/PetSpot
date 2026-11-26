//
//  CommunityPostCardView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI

struct CommunityPostCardView: View {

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

    var body: some View {
        
        NavigationLink {
            CommunityPostDetailView(item: item)
        } label: {

            VStack(alignment: .leading, spacing: 14) {

                header

                if !item.content.isEmpty {

                    Text(item.content)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                imageGallery

                footer
            }
            .padding(16)
            .background(Color(uiColor: .secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Cabeçalho

    private var header: some View {

        HStack(spacing: 10) {

            Image(systemName: "person.crop.circle.fill")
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

            Text(item.category.rawValue.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(petSpotGreen)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(petSpotGreen.opacity(0.10))
                .clipShape(Capsule())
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

        HStack(spacing: 18) {

            Label(
                "\(item.likesCount)",
                systemImage: "heart"
            )

            Label(
                "\(item.commentsCount)",
                systemImage: "bubble.right"
            )

            Spacer()

            ShareLink(
                item: shareText,
                subject: Text("Publicação PetSpot")
            ) {

                Label(
                    "Partilhar",
                    systemImage: "square.and.arrow.up"
                )
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    // MARK: - Partilha

    private var shareText: String {

        "\(item.authorName): \(item.content)"
    }
}

