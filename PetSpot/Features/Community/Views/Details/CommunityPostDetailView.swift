//
//  CommunityPostDetailView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI

struct CommunityPostDetailView: View {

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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                authorSection

                contentSection

                if !photos.isEmpty {
                    imageSection
                }

                interactionSection
            }
            .padding()
        }
        .navigationTitle("Publicação")
        .navigationBarTitleDisplayMode(.inline)
        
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

            Text(item.category.rawValue)
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.green.opacity(0.12))
                .foregroundStyle(.green)
                .clipShape(Capsule())
        }
    }

    // MARK: - Conteúdo

    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text(item.content)
                .font(.body)
                .lineSpacing(4)
                .textSelection(.enabled)
        }
    }

    // MARK: - Imagens

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text("Fotografias")
                .font(.headline)

            ForEach(Array(photos.enumerated()), id: \.offset) { index, imageID in

                FirestoreImageView(imageID: imageID)
                    .frame(maxWidth: .infinity)
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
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

    // MARK: - Interações

    
    private var interactionSection: some View {
        VStack(alignment: .leading, spacing: 16) {

            Text("Interações")
                .font(.headline)

            CommunityPostInteractionsView(item: item)

            Divider()

            NavigationLink {
                CommunityCommentsView(item: item)
            } label: {

                HStack {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .foregroundStyle(.green)

                    Text("Ver todos os comentários")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }
        }
    }

    
}
