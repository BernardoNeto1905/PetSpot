//
//  CommunityStorageService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 23/11/2026.
//

import Foundation
import UIKit
import FirebaseFirestore

enum CommunityStorageError: LocalizedError {
    case invalidImage
    case imageTooLarge
    case uploadFailed
    case deleteFailed

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Não foi possível processar uma das fotografias."
        case .imageTooLarge:
            return "A fotografia continua demasiado grande após a compressão."
        case .uploadFailed:
            return "Não foi possível guardar a fotografia."
        case .deleteFailed:
            return "Não foi possível eliminar a fotografia."
        }
    }
}

final class CommunityStorageService {

    static let shared = CommunityStorageService()

    private let db = Firestore.firestore()
    private let collectionName = "communityImages"

    private let maximumImageSize = 850 * 1024
    private let maximumDimension: CGFloat = 1600

    private init() {}

    // MARK: - Preparar imagem

    private func prepareImage(_ image: UIImage) throws -> Data {

        let originalSize = image.size

        guard originalSize.width > 0, originalSize.height > 0 else {
            throw CommunityStorageError.invalidImage
        }

        let scale = min(
            maximumDimension / max(originalSize.width, originalSize.height),
            1
        )

        let newSize = CGSize(
            width: originalSize.width * scale,
            height: originalSize.height * scale
        )

        let renderer = UIGraphicsImageRenderer(size: newSize)

        let resizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }

        for quality in stride(
            from: 0.75,
            through: 0.30,
            by: -0.05
        ) {
            if let data = resizedImage.jpegData(
                compressionQuality: quality
            ), data.count <= maximumImageSize {
                return data
            }
        }

        throw CommunityStorageError.imageTooLarge
    }

    // MARK: - Guardar uma fotografia

    func uploadImage(
        _ image: UIImage,
        userID: String,
        itemID: String
    ) async throws -> String {

        let imageData = try prepareImage(image)

        let document = db.collection(collectionName).document()

        let imageDocument: [String: Any] = [
            "imageData": imageData,
            "userID": userID,
            "itemID": itemID,
            "contentType": "image/jpeg",
            "createdAt": FieldValue.serverTimestamp()
        ]

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in

            document.setData(imageDocument) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }

        return document.documentID
    }

    // MARK: - Guardar várias fotografias

    func uploadImages(
        _ images: [UIImage],
        userID: String,
        itemID: String
    ) async throws -> [String] {

        var uploadedImageIDs: [String] = []

        do {
            for image in images {
                let imageID = try await uploadImage(
                    image,
                    userID: userID,
                    itemID: itemID
                )

                uploadedImageIDs.append(imageID)
            }

            return uploadedImageIDs

        } catch {
            // Evita deixar imagens parcialmente carregadas
            try? await deleteImages(at: uploadedImageIDs)
            throw error
        }
    }

    // MARK: - Eliminar uma fotografia

    func deleteImage(at imageID: String) async throws {

        let document = db.collection(collectionName).document(imageID)

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in

            document.delete { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    // MARK: - Eliminar várias fotografias

    func deleteImages(at imageIDs: [String]) async throws {

        for imageID in imageIDs {
            try await deleteImage(at: imageID)
        }
    }
}
