
//
//  CommunityView.swift
//  PetSpot
//
//  Created by Bernardo Neto on 16/10/2026.
//

import SwiftUI
import FirebaseFirestore

struct CommunityView: View {

    // MARK: - Estado

    @EnvironmentObject private var moderation: CommunityModeration
    @State private var selectedFilter = "Geral"
    @State private var showingCreateView = false

    @State private var items: [CommunityItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    @State private var cursor: DocumentSnapshot?
    @State private var isLoadingPage = false
    @State private var requestID = UUID()
    @State private var listenerID: UUID?
    @State private var loadedItemsListener: ListenerRegistration?
    @State private var isVisible = false

    // MARK: - Configuração

    private let filters = [
        "Geral",
        "Pets Perdidos",
        "Encontros",
        "Dicas"
    ]

    private let petSpotGreen = Color(
        red: 0.0,
        green: 0.65,
        blue: 0.45
    )

    // MARK: - Filtragem

    private var filteredItems: [CommunityItem] {

        // Remover meetups expirados
        let activeItems = items.filter { item in
            !moderation.isBlocked(item.authorId) &&
                ((!item.isDeleting && !item.isMeetupExpired) || (item.isDeleting && item.authorId == moderation.uid))
        }

        guard selectedFilter != "Geral" else {
            return activeItems
        }

        return activeItems.filter {
            $0.category.rawValue == selectedFilter
        }
    }

    // MARK: - Body

    var body: some View {

        NavigationStack {

            VStack(spacing: 0) {

                header

                filtersSection

                contentSection
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground))
            .safeAreaInset(edge: .bottom, spacing: 0) {
                createButton
            }
            .toolbar(.hidden, for: .navigationBar)

            // MARK: Criação

            .sheet(isPresented: $showingCreateView) {

                CreateCommunityItemView { item, images in
                    try await CommunityService.addItem(item, images: images)
                    moderation.refreshFeed()
                }
            }

            // MARK: Erros

            .alert(
                "Erro",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: {
                        if !$0 {
                            errorMessage = nil
                        }
                    }
                )
            ) {

                Button("OK", role: .cancel) {
                    errorMessage = nil
                }

            } message: {

                Text(errorMessage ?? "Ocorreu um erro.")
            }

        }
        .onAppear { isVisible = true }
        .onDisappear {
            isVisible = false
            stopListening()
        }
        .task(id: moderation.feedRevision) { await refreshItems() }
    }

    // MARK: - Cabeçalho

    private var header: some View {

        HStack {

            VStack(alignment: .leading, spacing: 4) {

                Text("Comunidade")
                    .font(.system(size: 32, weight: .bold))

                Text("Partilha momentos com a comunidade PetSpot.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "pawprint.fill")
                .font(.title2)
                .foregroundStyle(petSpotGreen)
                .frame(width: 46, height: 46)
                .background(petSpotGreen.opacity(0.12))
                .clipShape(Circle())
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 18)
    }

    // MARK: - Filtros

    private var filtersSection: some View {

        ScrollView(.horizontal, showsIndicators: false) {

            HStack(spacing: 10) {

                ForEach(filters, id: \.self) { filter in

                    Button {

                        selectedFilter = filter

                    } label: {

                        Text(filter)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(
                                selectedFilter == filter
                                ? petSpotGreen
                                : Color(uiColor: .secondarySystemGroupedBackground)
                            )
                            .foregroundStyle(
                                selectedFilter == filter
                                ? .white
                                : .primary
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 16)
    }

    // MARK: - Conteúdo

    @ViewBuilder
    private var contentSection: some View {

        if let message = moderation.loadError, !moderation.blocksLoaded {
            ContentUnavailableView {
                Label("Não foi possível carregar os bloqueios", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Tentar novamente") { moderation.startListening() }
            }
        } else if (isLoading && items.isEmpty) || !moderation.blocksLoaded {
            loadingView
        } else {
            feedView
        }
    }

    private var feedView: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                if filteredItems.isEmpty { emptyState }

                ForEach(filteredItems) { item in
                    if item.isDeleting {
                        NavigationLink {
                            CommunityItemDetailView(item: item)
                        } label: {
                            Label("Concluir eliminação da publicação", systemImage: "trash")
                        }
                    } else {
                        switch item.type {
                        case .post: CommunityPostCardView(item: item)
                        case .alert: CommunityAlertCardView(item: item)
                        case .meetup: CommunityMeetupCardView(item: item)
                        }
                    }
                }

                if cursor != nil {
                    if isLoadingPage {
                        ProgressView("A carregar mais publicações…")
                    } else {
                        Button("Carregar mais publicações") { Task { await loadNextPage() } }
                            .buttonStyle(.bordered)
                            .disabled(isLoading)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .refreshable { await refreshItems() }
    }

    // MARK: - Carregamento

    private var loadingView: some View {

        VStack(spacing: 12) {

            Spacer()

            ProgressView()
                .tint(petSpotGreen)

            Text("A carregar a comunidade...")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Estado vazio

    private var emptyState: some View {

        VStack(spacing: 14) {

            Spacer()

            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)

            Text(cursor == nil ? "Ainda não existem publicações" : "Sem publicações visíveis nesta página")
                .font(.headline)

            Text(
                selectedFilter == "Geral"
                ? "Sê o primeiro a partilhar algo com a comunidade."
                : "Ainda não existem conteúdos nesta categoria."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 30)

            Button {

                showingCreateView = true

            } label: {

                Text("Criar publicação")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(petSpotGreen)
                    .clipShape(Capsule())
            }
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Botão de criação

    private var createButton: some View {

        HStack(spacing: 14) {

            VStack(alignment: .leading, spacing: 3) {

                Text("Partilha com a comunidade")
                    .font(.headline)

                Text("Publicações, avisos e encontros")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {

                showingCreateView = true

            } label: {

                Image(systemName: "plus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(petSpotGreen)
                    .clipShape(Circle())
                    .shadow(
                        color: .black.opacity(0.15),
                        radius: 5,
                        y: 3
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    @MainActor
    private func refreshItems() async {
        let id = UUID()
        requestID = id
        isLoading = true
        isLoadingPage = false
        defer { if requestID == id { isLoading = false } }

        do {
            let page = try await CommunityService.fetchPage()
            guard requestID == id, !Task.isCancelled else { return }
            items = page.items
            cursor = page.nextCursor
            listenToLoadedItems()
        } catch {
            if requestID == id && !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    @MainActor
    private func loadNextPage() async {
        guard let cursor, !isLoading, !isLoadingPage else { return }
        let id = requestID
        isLoadingPage = true
        defer { if requestID == id { isLoadingPage = false } }

        do {
            let page = try await CommunityService.fetchPage(after: cursor)
            guard requestID == id else { return }
            let existing = Set(items.map(\.id))
            items.append(contentsOf: page.items.filter { !existing.contains($0.id) })
            self.cursor = page.nextCursor
            listenToLoadedItems()
        } catch {
            if requestID == id { errorMessage = error.localizedDescription }
        }
    }

    private func listenToLoadedItems() {
        stopListening()
        guard isVisible else { return }
        let id = UUID()
        listenerID = id
        loadedItemsListener = CommunityService.listenToLoadedItems(
            through: cursor, loadedCount: items.count
        ) { updated in
            guard listenerID == id, !isLoadingPage else { return }
            items = updated.items
            cursor = updated.nextCursor
        }
    }

    private func stopListening() {
        listenerID = nil
        loadedItemsListener?.remove()
        loadedItemsListener = nil
    }

}
