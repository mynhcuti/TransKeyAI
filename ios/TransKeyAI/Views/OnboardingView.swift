import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void
    @State private var currentPage = 0

    private let steps = OnboardingStep.defaultSteps

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                TabView(selection: $currentPage) {
                    ForEach(steps) { step in
                        VStack(spacing: 20) {
                            Spacer()
                            Image(systemName: step.symbolName)
                                .font(.system(size: 64, weight: .light))
                                .foregroundStyle(.tint)
                                .padding(.bottom, 8)

                            Text(step.title)
                                .font(.title2.bold())
                                .multilineTextAlignment(.center)

                            Text(step.description)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                            Spacer()
                        }
                        .tag(step.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                VStack(spacing: 12) {
                    Button {
                        if currentPage < steps.count - 1 {
                            withAnimation {
                                currentPage += 1
                            }
                        } else {
                            onComplete()
                        }
                    } label: {
                        Text(currentPage < steps.count - 1 ? "Continue" : "Get Started")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)

                    if currentPage < steps.count - 1 {
                        Button("Skip") {
                            onComplete()
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle("TransKey AI")
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
    }
}
