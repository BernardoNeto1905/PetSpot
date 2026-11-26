//
//  CommunityStorageService.swift
//  PetSpot
//
//  Created by Bernardo Neto on 23/11/2026.
//

import Foundation
import UIKit
import FirebaseStorage

enum CommunityStorageError: LocalizedError {
    case invalidImage
    case uploadFailed
    case downloadURLFailed

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Não foi possível processar uma das fotografias."
        case .uploadFailed:
            return "Não foi possível enviar a fotografia."
        case .downloadURLFailed:
            return "Não foi possível obter o endereço da fotografia."
        }
    }
}

final class CommunityStorageService {

    static let shared = CommunityStorageService()

    private let storage = Storage.storage()

    private init() {}

    // MARK: - Upload de uma fotografia

    func uploadImage(
        _ image: UIImage,
        userID: String,
        itemID: String
    ) async throws -> String {

        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw CommunityStorageError.invalidImage
        }

        let imageID = UUID().uuidString

        let imageReference = storage.reference()
            .child("communityItems")
            .child(userID)
            .child(itemID)
            .child("\(imageID).jpg")

        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        do {
            _ = try await withCheckedThrowingContinuation {
                (continuation: CheckedContinuation<StorageMetadata?, Error>) in

                imageReference.putData(
                    imageData,
                    metadata: metadata
                ) { metadata, error in

                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: metadata)
                    }
                }
            }

            let downloadURL: URL = try await withCheckedThrowingContinuation {
                (continuation: CheckedContinuation<URL, Error>) in

                imageReference.downloadURL { url, error in

                    if let error {
                        continuation.resume(throwing: error)
                    } else if let url {
                        continuation.resume(returning: url)
                    } else {
                        continuation.resume(
                            throwing: CommunityStorageError.downloadURLFailed
                        )
                    }
                }
            }

            return downloadURL.absoluteString

        } catch {
            throw error
        }
    }

    // MARK: - Upload de várias fotografias

    func uploadImages(
        _ images: [UIImage],
        userID: String,
        itemID: String
    ) async throws -> [String] {

        var uploadedURLs: [String] = []

        for image in images {
            let url = try await uploadImage(
                image,
                userID: userID,
                itemID: itemID
            )

            uploadedURLs.append(url)
        }

        return uploadedURLs
    }

    // MARK: - Eliminar uma fotografia

    func deleteImage(at url: String) async throws {

        guard let imageURL = URL(string: url) else {
            return
        }

        let reference = storage.reference(forURL: imageURL.absoluteString)

        try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in

            reference.delete { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }
    }

    // MARK: - Eliminar várias fotografias

    func deleteImages(at urls: [String]) async throws {

        for url in urls {
            try await deleteImage(at: url)
        }
    }
}
