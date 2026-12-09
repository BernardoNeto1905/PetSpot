import Combine
import FirebaseAuth
import FirebaseFirestore
import UIKit

@MainActor
final class UserProfileStore: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var displayName: String
    @Published private(set) var phoneNumber: String?
    @Published private(set) var isReady = false
    @Published private(set) var loadError: String?

    let uid: String
    private let user: FirebaseAuth.User
    private let document: DocumentReference
    private var listener: ListenerRegistration?
    private var listenerID: UUID?
    private var lastPhoto: String?
    private var isRepairing = false

    init(user: FirebaseAuth.User) {
        self.user = user
        uid = user.uid
        displayName = user.displayName ?? "Utilizador"
        document = FirestoreUser.document(for: user.uid)
    }

    func startListening() {
        stopListening()
        loadError = nil
        let id = UUID()
        listenerID = id
        listener = document.addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            guard let self, self.listenerID == id, self.isCurrentSession else { return }

            if let error {
                self.isReady = false
                self.loadError = "Não foi possível carregar o perfil. " + error.localizedDescription
                return
            }
            guard let snapshot else { return }
            self.receive(snapshot)
        }
    }

    func stopListening() {
        listenerID = nil
        listener?.remove()
        listener = nil
    }

    private func receive(_ snapshot: DocumentSnapshot) {
        let fields = snapshot.data() ?? [:]
        let name = (fields["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let email = (fields["email"] as? String) ?? ""
        let needsProfile = name.isEmpty || email.isEmpty

        if needsProfile {
            isReady = false
            if !snapshot.metadata.isFromCache && !snapshot.metadata.hasPendingWrites {
                repairProfile(refreshEmail: false)
            }
            return
        }

        do {
            let profile = try snapshot.data(as: FirestoreUser.self)
            displayName = profile.name
            phoneNumber = profile.phoneNumber
            if lastPhoto != profile.profilePhotoBase64 {
                lastPhoto = profile.profilePhotoBase64
                image = lastPhoto.flatMap { Data(base64Encoded: $0) }.flatMap { UIImage(data: $0) }
            }
            loadError = nil
            isReady = true
        } catch {
            isReady = false
            loadError = "Não foi possível ler os dados do perfil. " + error.localizedDescription
            return
        }

        if !snapshot.metadata.isFromCache && !snapshot.metadata.hasPendingWrites,
           let currentEmail = user.email, email.caseInsensitiveCompare(currentEmail) != .orderedSame {
            repairProfile(refreshEmail: true)
        }
    }

    private func repairProfile(refreshEmail: Bool) {
        guard !isRepairing else { return }
        isRepairing = true
        Task {
            defer { isRepairing = false }
            do {
                try checkSession()
                if refreshEmail { try await user.reload() }
                try checkSession()
                guard let email = user.email else { throw ProfileError.missingEmail }
                try await FirestoreUser.ensureProfile(
                    uid: uid,
                    name: user.displayName ?? "Utilizador",
                    email: email
                )
            } catch {
                if isCurrentSession {
                    loadError = "Não foi possível completar o perfil. " + error.localizedDescription
                }
            }
        }
    }

    func savePhoto(_ image: UIImage) async throws {
        try checkSession()
        let longestSide = max(image.size.width, image.size.height)
        guard image.size.width > 0, image.size.height > 0 else { throw ProfileError.invalidImage }
        let scale = min(1, 768 / longestSide)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let thumbnail = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }

        for quality: CGFloat in [0.8, 0.65, 0.5, 0.35] {
            if let data = thumbnail.jpegData(compressionQuality: quality), data.count <= 450 * 1024 {
                try await document.updateData(["profilePhotoBase64": data.base64EncodedString()])
                return
            }
        }
        throw ProfileError.invalidImage
    }

    func deletePhoto() async throws {
        try checkSession()
        try await document.updateData(["profilePhotoBase64": FieldValue.delete()])
    }

    func updateDetails(name: String?, phoneNumber: String?) async throws {
        try checkSession()
        var fields: [String: Any] = [:]
        if let name { fields["name"] = name }
        if let phoneNumber {
            fields["phoneNumber"] = phoneNumber.isEmpty ? FieldValue.delete() : phoneNumber
        }
        if !fields.isEmpty {
            try await document.updateData(fields)
        }
    }

    private var isCurrentSession: Bool {
        Auth.auth().currentUser?.uid == uid
    }

    private func checkSession() throws {
        guard isCurrentSession else { throw ProfileError.sessionChanged }
    }
}

private enum ProfileError: LocalizedError {
    case sessionChanged, missingEmail, invalidImage

    var errorDescription: String? {
        switch self {
        case .sessionChanged: return "A sessão desta conta terminou."
        case .missingEmail: return "A conta não tem um endereço de email."
        case .invalidImage: return "Não foi possível preparar a fotografia."
        }
    }
}
