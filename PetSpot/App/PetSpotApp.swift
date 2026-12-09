//
//  PetSpotApp.swift
//  PetSpot
//
//  Created by Bernardo on 09/10/2026.
//


import SwiftUI
import FirebaseCore
import FirebaseAuth

@main
struct PetSpotApp: App {
        
    init(){
        FirebaseApp.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            PetSpotRootView()
        }
    }
}

struct PetSpotRootView: View {
    @State private var user: FirebaseAuth.User?
    @State private var isCheckingSession = true
    @State private var isAuthenticating = false
    @State private var listener: AuthStateDidChangeListenerHandle?

    var body: some View {
        Group {
            if isCheckingSession {
                ProgressView("A verificar sessão...")
            } else if let user, !isAuthenticating {
                MainTabView(user: user)
                    .id(user.uid)
            } else {
                AuthView(isLoading: $isAuthenticating)
            }
        }
        .onAppear {
            guard listener == nil else { return }
            listener = Auth.auth().addStateDidChangeListener { _, currentUser in
                if let previousUID = user?.uid, previousUID != currentUser?.uid {
                    Task {
                        await LocalNotificationService.shared.cancelReminders(for: previousUID)
                    }
                } else if isCheckingSession && currentUser == nil {
                    Task {
                        if Auth.auth().currentUser == nil {
                            await LocalNotificationService.shared.cancelReminders(for: nil)
                        }
                    }
                }
                user = currentUser
                isCheckingSession = false
            }
        }
        .onDisappear {
            if let listener {
                Auth.auth().removeStateDidChangeListener(listener)
                self.listener = nil
            }
        }
    }
}
