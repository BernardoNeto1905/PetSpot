import Combine
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class CommunityModeration: ObservableObject {
    enum Reason: String, CaseIterable {
        case spam = "Spam"
        case harassment = "Assédio"
        case privateInformation = "Informação pessoal"
        case other = "Outro motivo"
    }

    struct BlockedUser: Identifiable {
        let id: String
        let name: String
    }

    let uid: String
    @Published private(set) var blockedUsers: [BlockedUser] = []
    @Published private(set) var blocksLoaded = false
    @Published private(set) var loadError: String?
    @Published private(set) var feedRevision = 0

    private var listener: ListenerRegistration?
    private var listenerID: UUID?

    init(uid: String) {
        self.uid = uid
    }

    private var blocks: CollectionReference {
        FirestoreUser.document(for: uid).collection("blockedUsers")
    }

    func startListening() {
        stopListening()
        loadError = nil
        let id = UUID()
        listenerID = id
        listener = blocks.addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            guard let self, self.listenerID == id, Auth.auth().currentUser?.uid == self.uid else { return }
            if let error {
                self.loadError = error.localizedDescription
                return
            }
            guard let snapshot, !snapshot.metadata.isFromCache || self.blocksLoaded else { return }
            self.blockedUsers = snapshot.documents.map {
                BlockedUser(id: $0.documentID, name: $0.get("name") as? String ?? "Utilizador")
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            self.blocksLoaded = true
            self.loadError = nil
        }
    }

    func stopListening() {
        listenerID = nil
        listener?.remove()
        listener = nil
    }

    func isBlocked(_ authorID: String) -> Bool {
        blockedUsers.contains { $0.id == authorID }
    }

    func block(_ item: CommunityItem) async throws {
        try validateTarget(item)
        try await blocks.document(item.authorId).setData([
            "name": item.authorName,
            "createdAt": FieldValue.serverTimestamp()
        ])
    }

    func unblock(_ user: BlockedUser) async throws {
        guard Auth.auth().currentUser?.uid == uid else { throw CommunityServiceError.notAuthenticated }
        try await blocks.document(user.id).delete()
    }

    func report(_ item: CommunityItem, reason: Reason) async throws {
        try validateTarget(item)
        let db = Firestore.firestore()
        let report = db.collection("communityReports").document(item.id)
            .collection("reporters").document(uid)
        let fields: [String: Any] = [
            "postID": item.id,
            "authorID": item.authorId,
            "reporterID": uid,
            "reason": reason.rawValue,
            "createdAt": FieldValue.serverTimestamp()
        ]
        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                if try !transaction.getDocument(report).exists {
                    transaction.setData(fields, forDocument: report)
                }
            } catch {
                errorPointer?.pointee = error as NSError
            }
            return nil
        }
    }

    func refreshFeed() { feedRevision += 1 }

    private func validateTarget(_ item: CommunityItem) throws {
        guard Auth.auth().currentUser?.uid == uid else { throw CommunityServiceError.notAuthenticated }
        guard item.authorId != uid else { throw CommunityServiceError.unauthorized }
    }
}
