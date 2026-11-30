import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var showOnboarding: Bool = false

    var body: some View {
        TabView {
            KeyboardSetupGuideView(viewModel: viewModel)
                .tabItem {
                    Label("Setup", systemImage: "keyboard")
                }

            TranslationSandboxView(viewModel: viewModel)
                .tabItem {
                    Label("Test", systemImage: "text.bubble")
                }

            SettingsView(viewModel: viewModel)
                .tabItem {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }

            PrivacyView()
                .tabItem {
                    Label("Privacy", systemImage: "hand.raised.shield")
                }
        }
        .onAppear {
            viewModel.refreshKeyboardStatus()
            if !viewModel.settings.hasCompletedOnboarding {
                showOnboarding = true
            }
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView {
                viewModel.completeOnboarding()
                showOnboarding = false
            }
        }
    }
}
