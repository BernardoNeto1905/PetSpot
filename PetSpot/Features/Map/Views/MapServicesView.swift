
//
//  MapServicesView.swift
//  PetSpot
//
//  Created by Bernardo on 11/10/2026.
//

import SwiftUI
import MapKit
import UIKit

struct MapServicesView: View {

    @ObservedObject var viewModel: MapViewModel

    @State private var viewMode: ViewMode = .map
    @State private var selectedFilter: ServiceFilter = .all
    @State private var selectedSpot: PetSpotElement? = nil
    @Namespace private var mapScope
    @GestureState private var cardOffset: CGFloat = 0
    @State private var showingDirections = false

    enum ViewMode {
        case map
        case list
    }

    enum ServiceFilter: String, CaseIterable, Identifiable {
        case all = "Todos"
        case park = "Parques"
        case vet = "Veterinários"
        case shop = "Lojas"

        var id: String { self.rawValue }
    }

    // MARK: - Filtrar serviços

    var filteredSpots: [PetSpotElement] {

        let spots = viewModel.petSpots

        switch selectedFilter {

        case .all:
            return spots

        case .park:
            return spots.filter {
                let cat = $0.category.lowercased()
                return cat.contains("parque") ||
                    cat.contains("park") ||
                    cat.contains("dog_park")
            }

        case .vet:
            return spots.filter {
                let cat = $0.category.lowercased()
                return cat.contains("vet") ||
                    cat.contains("veterinary")
            }

        case .shop:
            return spots.filter {
                let cat = $0.category.lowercased()
                return cat.contains("loja") ||
                    cat.contains("shop") ||
                    cat.contains("pet") ||
                    cat.contains("grooming")
            }
        }
    }

    // MARK: - View

    var body: some View {

        ZStack(alignment: .top) {

            Group {

                switch viewMode {

                case .map:

                    ContentView(
                        viewModel: viewModel,
                        spots: filteredSpots,
                        selectedSpot: $selectedSpot,
                        mapScope: mapScope
                    )
                    .ignoresSafeArea()

                case .list:

                    ServiceListView(
                        viewModel: viewModel,
                        spots: filteredSpots
                    )
                    .padding(.top, 110)
                }
            }

            // Indicador de carregamento

            if viewModel.isLoading {

                ProgressView("A carregar serviços...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
                    .padding(.top, 150)
            } else if viewModel.errorMessage != nil {
                VStack(spacing: 8) {
                    Label("Não foi possível carregar os serviços do mapa.", systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                    Button("Tentar novamente") {
                        Task { await viewModel.retry() }
                    }
                    .buttonStyle(.bordered)
                }
                .multilineTextAlignment(.center)
                .padding()
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
                .padding(.top, 150)
            }

            // Filtros e controlos superiores

            VStack(spacing: 0) {

                filterScrollView

                headerControlsView
                    .padding(.top, 10)
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(.systemBackground).opacity(0.85),
                        Color(.systemBackground).opacity(0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .frame(height: 140)
            )

            // Cartão de detalhes do serviço

            if viewMode == .map {
                VStack(alignment: .trailing, spacing: 8) {
                    Spacer()
                    MapUserLocationButton(scope: mapScope)
                        .mapControlVisibility(.visible)
                        .accessibilityLabel("Centrar na minha localização")
                        .padding(.trailing, 16)
                    spotDetailCardView
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.bottom, selectedSpot == nil ? 8 : 0)
            }
        }

        .mapScope(mapScope)

        // Menu de navegação

        .confirmationDialog(
            "Como pretendes obter direções?",
            isPresented: $showingDirections,
            titleVisibility: .visible
        ) {

            if let spot = selectedSpot,
               let latitude = spot.lat,
               let longitude = spot.lon {

                Button("Apple Maps") {
                    PetSpotNavigation.openAppleMaps(
                        latitude: latitude,
                        longitude: longitude
                    )
                }

                Button("Google Maps") {
                    PetSpotNavigation.openGoogleMaps(
                        latitude: latitude,
                        longitude: longitude
                    )
                }

                Button("Waze") {
                    PetSpotNavigation.openWaze(
                        latitude: latitude,
                        longitude: longitude
                    )
                }
            }

            Button("Cancelar", role: .cancel) {
                selectedSpot = nil
            }
        }
    }

    // MARK: - Filtros

    private var filterScrollView: some View {

        ScrollView(.horizontal, showsIndicators: false) {

            HStack(spacing: 10) {

                ForEach(ServiceFilter.allCases) { filter in

                    Button {
                        selectedFilter = filter
                    } label: {

                        Text(filter.rawValue)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                selectedFilter == filter
                                ? Color.green
                                : Color(.systemBackground)
                            )
                            .foregroundColor(
                                selectedFilter == filter
                                ? .white
                                : .primary
                            )
                            .cornerRadius(24)
                            .shadow(
                                color: .black.opacity(0.08),
                                radius: 4,
                                x: 0,
                                y: 2
                            )
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
    }

    // MARK: - Controlos superiores

    private var headerControlsView: some View {

        HStack {

            HStack(spacing: 6) {

                Image(systemName: "location.fill")
                    .font(.caption)
                    .foregroundColor(.green)

                Text("\(filteredSpots.count) serviços perto de ti")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color(.systemBackground))
            .cornerRadius(20)
            .shadow(
                color: .black.opacity(0.08),
                radius: 4,
                x: 0,
                y: 2
            )

            Spacer()

            HStack(spacing: 0) {

                Button {
                    viewMode = .map
                } label: {

                    Text("Mapa")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            viewMode == .map ? Color.green : Color.clear
                        )
                        .foregroundColor(
                            viewMode == .map ? .white : .primary
                        )
                        .cornerRadius(18)
                }

                Button {
                    viewMode = .list
                } label: {

                    Text("Lista")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            viewMode == .list ? Color.green : Color.clear
                        )
                        .foregroundColor(
                            viewMode == .list ? .white : .primary
                        )
                        .cornerRadius(18)
                }
            }
            .padding(4)
            .background(Color(.systemBackground))
            .cornerRadius(22)
            .shadow(
                color: .black.opacity(0.08),
                radius: 4,
                x: 0,
                y: 2
            )
        }
        .padding(.horizontal, 16)
    }

    private func dismissCard() {
        withAnimation(.snappy) {
            selectedSpot = nil
        }
    }

    // MARK: - Cartão de detalhes

    @ViewBuilder
    private var spotDetailCardView: some View {

        if let spot = selectedSpot, viewMode == .map {

            VStack(alignment: .leading, spacing: 12) {

                Button {
                    dismissCard()
                } label: {
                    Capsule()
                        .fill(Color.secondary.opacity(0.45))
                        .frame(width: 36, height: 5)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Baixar painel")

                HStack(alignment: .top) {

                    VStack(alignment: .leading, spacing: 4) {

                        Text(spot.name)
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)

                        Text(spot.category)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Text("Disponível")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.green.opacity(0.15))
                        .foregroundColor(.green)
                        .cornerRadius(12)
                }

                HStack(spacing: 12) {

                    if let phoneURL = spot.phoneURL {

                        Link(destination: phoneURL) {
                            Label("Ligar", systemImage: "phone.fill")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(16)
                        }

                    } else {

                        Label("Sem telefone", systemImage: "phone")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.gray.opacity(0.12))
                            .foregroundColor(.secondary)
                            .cornerRadius(16)
                    }

                    Button {
                        showingDirections = true
                    } label: {

                        Label(
                            "Obter Direções",
                            systemImage: "location.fill"
                        )
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.green.opacity(0.12))
                        .foregroundColor(.green)
                        .cornerRadius(16)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
            .background(Color(.systemBackground))
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: 32,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 32
                )
            )
            .shadow(
                color: .black.opacity(0.15),
                radius: 15,
                x: 0,
                y: -5
            )
            .offset(y: cardOffset)
            .simultaneousGesture(
                DragGesture(minimumDistance: 12)
                    .updating($cardOffset) { value, offset, _ in
                        if value.translation.height > abs(value.translation.width) {
                            offset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        if value.translation.height > abs(value.translation.width),
                           value.predictedEndTranslation.height > 55 {
                            dismissCard()
                        }
                    }
            )
            .transition(.move(edge: .bottom))
            .animation(.spring(), value: selectedSpot != nil)
        }
    }
}

// MARK: - Abrir aplicações de navegação

enum PetSpotNavigation {

    static func openAppleMaps(
        latitude: Double,
        longitude: Double
    ) {

        guard let url = URL(
            string: "maps://?daddr=\(latitude),\(longitude)&dirflg=d"
        ) else {
            return
        }

        UIApplication.shared.open(url)
    }

    static func openGoogleMaps(
        latitude: Double,
        longitude: Double
    ) {

        guard let url = URL(
            string: "comgooglemaps://?daddr=\(latitude),\(longitude)&directionsmode=driving"
        ) else {
            return
        }

        UIApplication.shared.open(url)
    }

    static func openWaze(
        latitude: Double,
        longitude: Double
    ) {

        guard let url = URL(
            string: "waze://?ll=\(latitude),\(longitude)&navigate=yes"
        ) else {
            return
        }

        UIApplication.shared.open(url)
    }
}
