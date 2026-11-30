import SwiftUI
import UIKit

struct KeyboardSetupGuideView: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: viewModel.isKeyboardEnabled ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(viewModel.isKeyboardEnabled ? .green : .orange)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(viewModel.isKeyboardEnabled ? "TransKey AI Keyboard Enabled" : "Keyboard Not Yet Enabled")
                                .font(.headline)
                            Text(
                                viewModel.isKeyboardEnabled
                                    ? "Switch to TransKey AI using the Globe key while typing."
                                    : "Follow the steps below to enable TransKey AI in iOS Settings."
                            )
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Activation Steps") {
                    setupStepRow(number: "1", title: "Open iOS Settings", detail: "Tap the button below or open Settings → General → Keyboard → Keyboards.")
                    setupStepRow(number: "2", title: "Add New Keyboard", detail: "Select \"Add New Keyboard...\" and choose \"TransKey AI\".")
                    setupStepRow(number: "3", title: "Allow Full Access (for Online Translation)", detail: "Tap \"TransKey AI\" in your keyboards list and enable \"Allow Full Access\" so the keyboard can reach the translation backend over HTTPS.")
                    setupStepRow(number: "4", title: "Switch with the Globe Key", detail: "In any supported chat or game text field, tap or hold the Globe icon to pick TransKey AI.")
                }

                Section {
                    Button {
                        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(settingsURL)
                        }
                    } label: {
                        Label("Open iOS Settings", systemImage: "gear")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    Button {
                        viewModel.refreshKeyboardStatus()
                    } label: {
                        Label("Refresh Keyboard Status", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }

                Section("Why Full Access Is Requested") {
                    Text("Apple restricts third-party keyboards from making network requests unless \"Allow Full Access\" is enabled. Without Full Access, you can still type Vietnamese normally, and you can test the UI using Demo Mode in Settings.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("TransKey AI")
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                viewModel.refreshKeyboardStatus()
            }
        }
    }

    private func setupStepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Color.accentColor, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
