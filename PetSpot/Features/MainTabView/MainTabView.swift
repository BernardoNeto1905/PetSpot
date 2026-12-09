
import SwiftUI
import Combine
import FirebaseAuth

struct MainTabView: View {


    @StateObject private var mapViewModel = MapViewModel()
    @StateObject private var locationManager = LocationManager()

    // Fotografia partilhada entre os separadores
    @StateObject private var profile: UserProfileStore
    @StateObject private var moderation: CommunityModeration

    init(user: FirebaseAuth.User) {
        _profile = StateObject(wrappedValue: UserProfileStore(user: user))
        _moderation = StateObject(wrappedValue: CommunityModeration(uid: user.uid))
    }

    // Separador selecionado
    @State private var selectedTab = 0

    var body: some View {

        TabView(selection: $selectedTab) {

            // Os Meus Pets
            PetListView { selectedTab = 4 }
            .tabItem {
                Label("Os Meus Pets", systemImage: "pawprint.fill")
            }
            .tag(0)

            // Mapa
            MapServicesView(viewModel: mapViewModel)
                .tabItem {
                    Label("Mapa", systemImage: "map.fill")
                }
                .tag(1)

            // Agenda
            ScheduleView()
                .tabItem {
                    Label("Agenda", systemImage: "calendar")
                }
                .tag(2)

            // Comunidade
            CommunityView()
                .tabItem {
                    Label("Comunidade", systemImage: "person.3.fill")
                }
                .tag(3)

            // Perfil
            ProfileView()
            .tabItem {
                Label("Perfil", systemImage: "person.crop.circle.fill")
            }
            .tag(4)
        }

        .environmentObject(profile)
        .environmentObject(moderation)
        .task(id: profile.uid) { await ReminderService.restoreLocalNotifications(for: profile.uid) }
        .onAppear {
            profile.startListening()
            moderation.startListening()
        }
        .onDisappear {
            profile.stopListening()
            moderation.stopListening()
        }
        .onReceive(
            locationManager.$userLocation.compactMap { $0 }
        ) { location in

            Task { @MainActor in
                await mapViewModel.loadPetSpots(
                    latitude: location.latitude,
                    longitude: location.longitude
                )
            }
        }
    }
}
