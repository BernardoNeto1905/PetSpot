//
//  CommunityCommentRowView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 25/11/2026.
//

import SwiftUI

struct CommunityCommentRowView: View {

    let comment: CommunityComment
    let currentUserID: String
    let onDelete: () -> Void

    @State private var showDeleteConfirmation = false

    private var isAuthor: Bool {
        comment.authorId == currentUserID
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {

            // Avatar
            Image(systemName: "person.circle.fill")
                .font(.system(size: 38))
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 7) {

                // Autor e data
                HStack(alignment: .firstTextBaseline) {

                    Text(comment.authorName)
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Spacer()

                    Text(comment.createdAt.formatted(
                        date: .abbreviated,
                        time: .shortened
                    ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }

                // Conteúdo
                Text(comment.content)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                // Apagar comentário
                if isAuthor {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Apagar", systemImage: "trash")
                            .font(.caption)
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 10)
        .confirmationDialog(
            "Apagar comentário?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Apagar comentário", role: .destructive) {
                onDelete()
            }

            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Esta ação não pode ser desfeita.")
        }
    }
}
