import SwiftUI
import Swinject

extension CarbRatioCalibration {
    struct RootView: BaseView {
        let resolver: Resolver

        @StateObject var state = StateModel()

        @Environment(\.colorScheme) var colorScheme
        @Environment(AppState.self) var appState

        var body: some View {
            VStack(spacing: 0) {
                // Progress bar
                SettingsTestStepBar(current: state.currentStep)
                    .padding(.horizontal)
                    .padding(.top, 8)

                // Content based on current step
                stepContent
                    .padding()
            }
            .background(appState.trioBackgroundColor(for: colorScheme).ignoresSafeArea())
            .navigationTitle(String(localized: "Carb Ratio Calibration", table: "Fork"))
            .navigationBarTitleDisplayMode(.inline)
            .alert("Error", isPresented: .constant(state.errorMessage != nil)) {
                Button("OK") {
                    state.errorMessage = nil
                }
            } message: {
                Text(state.errorMessage ?? "")
            }
            .confirmationDialog(
                String(localized: "Deliver Bolus", table: "Fork"),
                isPresented: $state.showStartTestConfirmation,
                titleVisibility: .visible
            ) {
                Button(
                    String(
                        localized: "Deliver \(state.calculatedBolus.formatted(.number.precision(.fractionLength(2))))U Bolus",
                        table: "Fork"
                    )
                ) {
                    Task {
                        await state.executeTestBolus()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(
                    "This will log \(state.totalCarbs.formatted())g carbs and deliver a \(state.calculatedBolus.formatted(.number.precision(.fractionLength(2))))U bolus. The 90-minute observation will begin immediately.",
                    tableName: "Fork"
                )
            }
            .onAppear {
                configureView()
            }
        }

        @ViewBuilder private var stepContent: some View {
            switch state.currentStep {
            case .preflight:
                PreflightCheckView(state: state)
            case .prep:
                PrepPhaseView(state: state)
            case .test:
                TestPhaseView(state: state)
            case .observation:
                ObservationPhaseView(state: state)
            case .results:
                ResultsView(state: state)
            }
        }

        func configureView() {
            state.resolver = resolver
        }
    }
}

// MARK: - Preview

#Preview {
    Text("Carb Ratio Calibration", tableName: "Fork")
}
