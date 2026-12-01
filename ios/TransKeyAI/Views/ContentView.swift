import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var showOnboarding: Bool = false

    var body: some View {
        TabView {
            KeyboardSetupGuideView(viewModel: viewModel)
                .tabItem {
                    Label("Thiết lập", systemImage: "keyboard")
                }

            TranslationSandboxView(viewModel: viewModel)
                .tabItem {
                    Label("Thử dịch", systemImage: "text.bubble")
                }

            SettingsView(viewModel: viewModel)
                .tabItem {
                    Label("Cài đặt", systemImage: "slider.horizontal.3")
                }

            PrivacyView()
                .tabItem {
                    Label("Riêng tư", systemImage: "hand.raised.shield")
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
