import SwiftUI
import FirebaseAuth
import FirebaseFirestore

private struct MeetupMessage: Identifiable {
    let id: String
    let author: String
    let name: String
    let text: String
    let date: Date

    init?(_ doc: QueryDocumentSnapshot) {
        let data = doc.data(with: .estimate)
        guard let author = data["authorId"] as? String, let name = data["authorName"] as? String,
              let text = data["text"] as? String, let time = data["createdAt"] as? Timestamp else { return nil }
        self.id = doc.documentID
        self.author = author
        self.name = name
        self.text = text
        self.date = time.dateValue()
    }

    func connects(to other: Self?) -> Bool {
        guard let other else { return false }
        return author == other.author && Calendar.current.isDate(date, inSameDayAs: other.date)
            && abs(date.timeIntervalSince(other.date)) < 300
    }
}

struct MeetupChatView: View {
    let item: CommunityItem
    @EnvironmentObject private var moderation: CommunityModeration
    @State private var messages: [MeetupMessage] = []
    @State private var listener: ListenerRegistration?
    @State private var generation = UUID()
    @State private var loaded = false
    @State private var denied = false
    @State private var loadError: String?
    @State private var sendError: String?
    @State private var draft = ""
    @State private var sending = false
    @State private var limit = 60
    @State private var hasOlder = false

    private var collection: CollectionReference {
        Firestore.firestore().collection("communityItems").document(item.id).collection("messages")
    }

    var body: some View {
        Group {
            if denied {
                VStack(spacing: 16) {
                    Image(systemName: "bubble.left.and.bubble.right").font(.largeTitle)
                    Text("Confirma a tua participação para entrar na conversa.")
                        .multilineTextAlignment(.center)
                    NavigationLink("Ver participantes") { CommunityParticipantsView(item: item) }
                }.padding()
            } else if let loadError {
                VStack { Text(loadError); Button("Tentar novamente") { listen() } }.padding()
            } else if loaded && moderation.blocksLoaded {
                transcript
                    .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            } else if let error = moderation.loadError {
                Text(error).padding()
            } else {
                ProgressView("A abrir a conversa…")
            }
        }
        .navigationTitle(item.title ?? "Conversa do encontro")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { listen() }
        .onDisappear { generation = UUID(); listener?.remove(); listener = nil; loaded = false; messages = [] }
    }

    private var transcript: some View {
        let visible = messages.filter { !moderation.isBlocked($0.author) }
        return ScrollView {
            LazyVStack(spacing: 0) {
                if hasOlder {
                    Button("Mensagens anteriores") { limit += 60; listen() }.padding()
                }
                ForEach(Array(visible.enumerated()), id: \.element.id) { index, message in
                    let previous = index > 0 ? visible[index - 1] : nil
                    let next = index + 1 < visible.count ? visible[index + 1] : nil
                    if previous.map({ !Calendar.current.isDate($0.date, inSameDayAs: message.date) }) ?? true {
                        Text(message.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.caption.bold()).foregroundStyle(.secondary).padding(.vertical, 12)
                    }
                    bubble(message, first: !message.connects(to: previous), last: !message.connects(to: next))
                }
            }.padding(.horizontal, 12).padding(.bottom, 8)
        }
        .defaultScrollAnchor(.bottom)
        .background(Color(.systemGroupedBackground))
        .overlay {
            if visible.isEmpty && !hasOlder {
                ContentUnavailableView("Começa a conversa", systemImage: "bubble.left.and.bubble.right",
                                       description: Text("Envia a primeira mensagem ao grupo."))
            }
        }
    }

    private func bubble(_ message: MeetupMessage, first: Bool, last: Bool) -> some View {
        let mine = message.author == moderation.uid
        let shape = UnevenRoundedRectangle(topLeadingRadius: mine || first ? 17 : 5,
                                           bottomLeadingRadius: mine || last ? 17 : 5,
                                           bottomTrailingRadius: !mine || last ? 17 : 5,
                                           topTrailingRadius: !mine || first ? 17 : 5)
        return HStack {
            if mine { Spacer(minLength: 46) }
            VStack(alignment: .leading, spacing: 3) {
                if first && !mine { Text(message.name).font(.caption.bold()).foregroundStyle(.tint) }
                Text(message.text).textSelection(.enabled)
                Text(message.date, style: .time).font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(mine ? Color.green.opacity(0.19) : Color(.secondarySystemGroupedBackground), in: shape)
            if !mine { Spacer(minLength: 46) }
        }.padding(.top, first ? 8 : 2)
    }

    private var composer: some View {
        VStack {
            if let sendError { Text(sendError).font(.caption).foregroundStyle(.red) }
            HStack(alignment: .bottom) {
                TextField("Mensagem", text: $draft, axis: .vertical)
                    .lineLimit(1...5).textFieldStyle(.roundedBorder)
                    .disabled(sending)
                Button { Task { await send() } } label: {
                    Image(systemName: "arrow.up.circle.fill").font(.title)
                }
                .accessibilityLabel("Enviar mensagem")
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.unicodeScalars.count > 2000)
            }
            if draft.unicodeScalars.count > 2000 { Text("O limite é de 2000 caracteres.").font(.caption) }
        }.padding(10).background(.bar)
    }

    private func listen() {
        listener?.remove()
        let token = UUID()
        generation = token
        denied = false
        loadError = nil
        listener = collection.order(by: "createdAt").limit(toLast: limit)
            .addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                guard generation == token, Auth.auth().currentUser?.uid == moderation.uid else { return }
                if let error {
                    messages = []
                    loaded = false
                    denied = (error as NSError).code == FirestoreErrorCode.permissionDenied.rawValue
                    loadError = error.localizedDescription
                } else if let snapshot, !snapshot.metadata.isFromCache {
                    messages = snapshot.documents.compactMap(MeetupMessage.init)
                    hasOlder = snapshot.documents.count == limit
                    loaded = true
                }
            }
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sending, !text.isEmpty, text.unicodeScalars.count <= 2000,
              let user = Auth.auth().currentUser, user.uid == moderation.uid else { return }
        sending = true
        sendError = nil
        defer { sending = false }
        do {
            try await collection.document().setData(["authorId": user.uid, "authorName": user.displayName ?? "Participante",
                                                      "text": text, "createdAt": FieldValue.serverTimestamp()])
            draft = ""
        } catch { sendError = "Falhou o envio. Podes tentar novamente." }
    }
}
