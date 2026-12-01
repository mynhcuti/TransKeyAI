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

                            ZStack {
                                Circle()
                                    .fill(Color.accentColor.opacity(0.12))
                                    .frame(width: 112, height: 112)

                                Image(systemName: step.symbolName)
                                    .font(.system(size: 46, weight: .medium))
                                    .foregroundStyle(.tint)
                            }
                            .padding(.bottom, 8)

                            Text(step.title)
                                .font(.title2.bold())
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 16)

                            Text(step.description)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)

                            Spacer()
                        }
                        .tag(step.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))

                VStack(spacing: 12) {
                    Button {
                        if currentPage < steps.count - 1 {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                currentPage += 1
                            }
                        } else {
                            onComplete()
                        }
                    } label: {
                        Text(currentPage < steps.count - 1 ? "Tiếp tục" : "Bắt đầu ngay")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)

                    if currentPage < steps.count - 1 {
                        Button("Bỏ qua") {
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
