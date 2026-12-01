//
//  FirestoreImageView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 30/11/2026.
//

import SwiftUI
import FirebaseFirestore

struct FirestoreImageView: View {

    let imageID: String

    @State private var image: UIImage?
    @State private var isLoading = true
    @State private var hasError = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                imagePlaceholder
            }
        }
        .clipped()
        .task(id: imageID) {
            await loadImage()
        }
    }

    private var imagePlaceholder: some View {
        ZStack {
            Color.gray.opacity(0.12)

            Image(systemName: hasError
                  ? "exclamationmark.triangle"
                  : "photo")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
        }
    }

    @MainActor
    private func loadImage() async {

        isLoading = true
        hasError = false
        image = nil

        do {
            let document = try await Firestore.firestore()
                .collection("communityImages")
                .document(imageID)
                .getDocument()

            guard let data = document.data(),
                  let imageData = data["imageData"] as? Data,
                  let decodedImage = UIImage(data: imageData) else {
                hasError = true
                isLoading = false
                return
            }

            image = decodedImage

        } catch {
            print("Erro ao carregar imagem do Firestore: \(error)")
            hasError = true
        }

        isLoading = false
    }
}
