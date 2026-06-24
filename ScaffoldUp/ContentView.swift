//
//  ContentView.swift
//  ScaffoldUp
//
//  RootView: the Splash -> Onboarding (first launch only) -> Main app state
//  machine. No login / welcome / auth screens of any kind. iOS 14 safe.
//

import SwiftUI

enum AppPhase { case onboarding, main }

struct RootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var phase: AppPhase = .main
    
    @StateObject private var store = AppStore()
    @StateObject private var notifications = NotificationManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearanceRaw = AppAppearance.dark.rawValue

    private var appearance: AppAppearance { AppAppearance(rawValue: appearanceRaw) ?? .dark }

    var body: some View {
        ZStack {
            switch phase {
            case .onboarding:
                OnboardingView {
                    hasCompletedOnboarding = true
                    withAnimation(.easeInOut(duration: 0.5)) { phase = .main }
                }
                .transition(.opacity)

            case .main:
                RootTabView().transition(.opacity)
            }
        }
        .onAppear {
            if !hasCompletedOnboarding {
                phase = .onboarding
            }
            configureGlobalAppearance()
        }
        .environmentObject(store)
        .environmentObject(notifications)
        .preferredColorScheme(appearance.colorScheme)
        .onChange(of: scenePhase) { phase in
            if phase != .active { store.flush() }
        }
    }
    
    /// List/Form are UITableView-backed on iOS 14; clear their background so the
    /// steel backdrop shows through, and make navigation bars transparent.
    private func configureGlobalAppearance() {
        UITableView.appearance().backgroundColor = .clear
        UITableViewCell.appearance().backgroundColor = .clear

        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.titleTextAttributes = [.foregroundColor: UIColor(hex: 0xA7BAD6)]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor(hex: 0xE9F1FE)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = UIColor(hex: 0xFACC15)
    }
    
}
