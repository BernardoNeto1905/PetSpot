//
//  CommunityCommentsView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct CommunityCommentsView: View {
    @EnvironmentObject private var moderation: CommunityModeration

    private var visibleComments: [CommunityComment] {
        comments.filter { !moderation.isBlocked($0.authorId) }
    }


    let item: CommunityItem

    @State private var comments: [CommunityComment] = []
    @State private var commentText = ""

    @State private var isLoading = true
    @State private var isSending = false

    @State private var errorMessage: String?
    @State private var listener: ListenerRegistration?

    private var currentUserID: String {
        Auth.auth().currentUser?.uid ?? ""
    }

    private var canSendComment: Bool {
        !commentText.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty && !isSending
    }

    var body: some View {
        VStack(spacing: 0) {

            // Lista de comentários
            commentsSection

            Divider()

            // Campo para escrever
            commentInputSection
        }
        .navigationTitle("Comentários")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            startListening()
        }
        .onDisappear {
            stopListening()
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

    // MARK: - Lista de comentários

    private var commentsSection: some View {
        Group {
            if isLoading {

                ProgressView("A carregar comentários...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            } else if visibleComments.isEmpty {

                emptyState

            } else {

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {

                        ForEach(visibleComments) { comment in

                            CommunityCommentRowView(
                                comment: comment,
                                currentUserID: currentUserID
                            ) {
                                deleteComment(comment)
                            }

                            Divider()
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    // MARK: - Estado vazio

    private var emptyState: some View {
        VStack(spacing: 12) {

            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)

            Text("Ainda não existem comentários")
                .font(.headline)

            Text("Sê o primeiro a comentar esta publicação.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    // MARK: - Campo de comentário

    private var commentInputSection: some View {
        HStack(alignment: .bottom, spacing: 10) {

            TextField(
                "Escreve um comentário...",
                text: $commentText,
                axis: .vertical
            )
            .lineLimit(1...4)
            .textFieldStyle(.roundedBorder)
            .disabled(isSending)

            Button {
                sendComment()
            } label: {
                if isSending {
                    ProgressView()
                        .frame(width: 36, height: 36)
                } else {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(
                            canSendComment ? .green : .gray
                        )
                }
            }
            .disabled(!canSendComment)
        }
        .padding()
        .background(.background)
    }

    // MARK: - Listener

    private func startListening() {

        guard listener == nil else { return }

        listener = CommunityCommentService.listenToComments(
            itemID: item.id
        ) { result in

            DispatchQueue.main.async {

                isLoading = false

                switch result {

                case .success(let fetchedComments):
                    comments = fetchedComments

                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func stopListening() {
        listener?.remove()
        listener = nil
    }

    // MARK: - Adicionar comentário

    private func sendComment() {

        let text = commentText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !text.isEmpty else { return }

        guard Auth.auth().currentUser != nil else {
            errorMessage = "Tens de iniciar sessão para comentar."
            return
        }

        isSending = true

        Task {
            do {
                try await CommunityCommentService.addComment(
                    itemID: item.id,
                    content: text
                )

                await MainActor.run {
                    commentText = ""
                    isSending = false
                }

            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isSending = false
                }
            }
        }
    }

    // MARK: - Apagar comentário

    private func deleteComment(_ comment: CommunityComment) {

        Task {
            do {
                try await CommunityCommentService.deleteComment(
                    itemID: item.id,
                    commentID: comment.id
                )

            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
