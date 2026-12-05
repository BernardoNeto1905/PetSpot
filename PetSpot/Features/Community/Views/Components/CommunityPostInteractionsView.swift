//
//  CommunityPostInteractionsView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 05/12/2026.
//



import SwiftUI
import FirebaseFirestore

struct CommunityPostInteractionsView: View {

    let item: CommunityItem
    var showShare: Bool = false

    @State private var isLiked = false
    @State private var likesCount = 0
    @State private var commentsCount = 0

    @State private var likeListener: ListenerRegistration?
    @State private var itemListener: ListenerRegistration?

    @State private var isUpdatingLike = false
    @State private var errorMessage: String?

    private var db: Firestore {
        Firestore.firestore()
    }

    var body: some View {

        HStack(spacing: 22) {

            // Like
            Button {
                toggleLike()
            } label: {

                Label(
                    "\(likesCount)",
                    systemImage: isLiked ? "heart.fill" : "heart"
                )
                .foregroundStyle(isLiked ? .red : .secondary)
            }
            .disabled(isUpdatingLike)

            // Comentários
            NavigationLink {
                CommunityCommentsView(item: item)
            } label: {

                Label(
                    "\(commentsCount)",
                    systemImage: "bubble.right"
                )
                .foregroundStyle(.secondary)
            }

            Spacer()

            if showShare {

                ShareLink(
                    item: "\(item.authorName): \(item.content)",
                    subject: Text("Publicação PetSpot")
                ) {
                    Label(
                        "Partilhar",
                        systemImage: "square.and.arrow.up"
                    )
                    .foregroundStyle(.secondary)
                }
            }
        }
        .font(.subheadline)
        .onAppear {
            startListeners()
        }
        .onDisappear {
            stopListeners()
        }
        .alert(
            "Erro",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Listeners

    private func startListeners() {

        likesCount = item.likesCount
        commentsCount = item.commentsCount

        itemListener = db.collection("communityItems")
            .document(item.id)
            .addSnapshotListener { snapshot, _ in

                guard let data = snapshot?.data() else { return }

                DispatchQueue.main.async {
                    likesCount = data["likesCount"] as? Int ?? 0
                    commentsCount = data["commentsCount"] as? Int ?? 0
                }
            }

        likeListener = CommunityLikeService.listenToLike(
            itemID: item.id
        ) { liked in

            DispatchQueue.main.async {
                isLiked = liked
            }
        }
    }

    private func stopListeners() {
        itemListener?.remove()
        likeListener?.remove()

        itemListener = nil
        likeListener = nil
    }

    // MARK: - Toggle Like

    private func toggleLike() {

        guard !isUpdatingLike else { return }

        isUpdatingLike = true

        Task {
            do {
                _ = try await CommunityLikeService.toggleLike(
                    itemID: item.id
                )
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }

            await MainActor.run {
                isUpdatingLike = false
            }
        }
    }
}
