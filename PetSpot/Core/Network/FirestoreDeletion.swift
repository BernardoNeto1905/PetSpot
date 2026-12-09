import FirebaseFirestore

enum FirestoreDeletion {
    static func removeDocuments(matching query: Query) async throws {
        // PDFs e fotografias podem ocupar quase 1 MiB por documento.
        // Limita também a leitura de memória e o tamanho de cada batch.
        while true {
            try Task.checkCancellation()
            let page = try await query.limit(to: 8).getDocuments(source: .server)
            guard !page.documents.isEmpty else { return }
            let batch = query.firestore.batch()
            for document in page.documents {
                batch.deleteDocument(document.reference)
            }
            try await batch.commit()
        }
    }
}
