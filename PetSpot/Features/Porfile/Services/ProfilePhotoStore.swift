
import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import UIKit

@MainActor
final class ProfilePhotoStore: ObservableObject {

    @Published var image: UIImage?
    @Published var isLoading = false

    private let db = Firestore.firestore()

    // MARK: - Carregar fotografia

    func loadPhoto() async {
        guard let user = Auth.auth().currentUser else {
            image = nil
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let document = try await db
                .collection("users")
                .document(user.uid)
                .getDocument()

            guard let base64 = document.data()?["profilePhotoBase64"] as? String,
                  let data = Data(base64Encoded: base64),
                  let loadedImage = UIImage(data: data) else {
                image = nil
                return
            }

            image = loadedImage

        } catch {
            print("Erro ao carregar fotografia: \(error.localizedDescription)")
        }
    }

    // MARK: - Guardar fotografia

    func savePhoto(_ originalImage: UIImage) async throws {

        guard let user = Auth.auth().currentUser else {
            throw NSError(
                domain: "ProfilePhotoStore",
                code: 401,
                userInfo: [
                    NSLocalizedDescriptionKey: "Utilizador não autenticado."
                ]
            )
        }

        guard let imageData = compressImage(originalImage) else {
            throw NSError(
                domain: "ProfilePhotoStore",
                code: 400,
                userInfo: [
                    NSLocalizedDescriptionKey: "Não foi possível processar a fotografia."
                ]
            )
        }

        let base64 = imageData.base64EncodedString()

        try await db
            .collection("users")
            .document(user.uid)
            .setData([
                "profilePhotoBase64": base64
            ], merge: true)

        image = UIImage(data: imageData)
    }

    // MARK: - Remover fotografia

    func deletePhoto() async throws {

        guard let user = Auth.auth().currentUser else {
            return
        }

        try await db
            .collection("users")
            .document(user.uid)
            .updateData([
                "profilePhotoBase64": FieldValue.delete()
            ])

        image = nil
    }

    // MARK: - Comprimir imagem

    private func compressImage(_ image: UIImage) -> Data? {

        let maxDimension: CGFloat = 1024

        let originalSize = image.size

        let scale = min(
            1,
            maxDimension / max(originalSize.width, originalSize.height)
        )

        let newSize = CGSize(
            width: originalSize.width * scale,
            height: originalSize.height * scale
        )

        let renderer = UIGraphicsImageRenderer(size: newSize)

        let resizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }

        // Manter a imagem abaixo de aproximadamente 450 KB.
        for quality in stride(
            from: 0.75,
            through: 0.20,
            by: -0.05
        ) {
            if let data = resizedImage.jpegData(
                compressionQuality: quality
            ), data.count <= 450 * 1024 {
                return data
            }
        }

        return nil
    }

    // MARK: - Limpar ao terminar sessão

    func clear() {
        image = nil
    }
}
