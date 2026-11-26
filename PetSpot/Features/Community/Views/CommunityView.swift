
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

    @State private var selectedFilter = "Geral"
    @State private var showingCreateView = false

    @State private var items: [CommunityItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    @State private var listener: ListenerRegistration?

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
            !item.isMeetupExpired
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

                CreateCommunityItemView { item in
                    _ = try await CommunityService.addItem(item)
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

            // MARK: Ciclo de vida

            .onAppear {
                startListening()
            }
            .onDisappear {
                stopListening()
            }
        }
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

        if isLoading {

            loadingView

        } else if filteredItems.isEmpty {

            emptyState

        } else {

            feedView
        }
    }

    // MARK: - Feed

    private var feedView: some View {

        ScrollView {

            LazyVStack(spacing: 14) {

                ForEach(filteredItems) { item in

                    switch item.type{
                    case .post:
                        CommunityPostCardView(item: item)
                    case .alert:
                        CommunityAlertCardView(item: item)
                    case .meetup:
                        CommunityMeetupCardView(item: item)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 20)
        }
        .refreshable {
            await refreshItems()
        }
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

            Text("Ainda não existem publicações")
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

    // MARK: - Firestore

    private func startListening() {

        guard listener == nil else {
            return
        }

        isLoading = true

        listener = CommunityService.listenToItems { result in

            isLoading = false

            switch result {

            case .success(let fetchedItems):

                items = fetchedItems

            case .failure(let error):

                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Parar listener

    private func stopListening() {

        listener?.remove()
        listener = nil
    }

    // MARK: - Atualizar feed

    @MainActor
    private func refreshItems() async {

        do {

            items = try await CommunityService.fetchItems()

        } catch {

            errorMessage = error.localizedDescription
        }
    }
}
