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
    case tooManyImages

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Não foi possível processar uma das fotografias."
        case .imageTooLarge:
            return "A fotografia continua demasiado grande após a compressão."
        case .tooManyImages:
            return "Podes partilhar até cinco fotografias."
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

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)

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

    func stageImages(_ images: [UIImage], for publication: DocumentReference, uid: String, in batch: WriteBatch) throws -> [String] {
        guard images.count <= 5 else { throw CommunityStorageError.tooManyImages }
        return try images.map { image in
            let reference = db.collection(collectionName).document()
            let data = try prepareImage(image)
            batch.setData([
                "imageData": data,
                "userID": uid,
                "itemID": publication.documentID,
                "contentType": "image/jpeg",
                "createdAt": FieldValue.serverTimestamp()
            ], forDocument: reference)
            return reference.documentID
        }
    }

    func deleteImages(for itemID: String, uid: String, legacyIDs: [String]) async throws {
        let collection = db.collection(collectionName)
        try await FirestoreDeletion.removeDocuments(matching: collection
            .whereField("userID", isEqualTo: uid)
            .whereField("itemID", isEqualTo: itemID))

        // Versões anteriores gravavam o ID do rascunho na fotografia.
        for id in Set(legacyIDs) where !id.isEmpty && !id.contains("/") {
            let reference = collection.document(id)
            let snapshot = try await reference.getDocument(source: .server)
            if snapshot.get("userID") as? String == uid {
                try await reference.delete()
            }
        }
    }
}
