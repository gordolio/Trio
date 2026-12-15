import SwiftUI
import Swinject

extension BasalTest {
    struct RootView: BaseView {
        let resolver: Resolver

        @State var state = StateModel()

        var body: some View {
            WizardLayout(state: state)
                .navigationTitle(String(localized: "Basal Test", table: "Fork"))
                .navigationBarTitleDisplayMode(.inline)
                .alert(
                    String(localized: "Something went wrong", table: "Fork"),
                    isPresented: .constant(state.errorMessage != nil)
                ) {
                    Button("OK") { state.errorMessage = nil }
                } message: {
                    Text(state.errorMessage ?? "")
                }
                .onAppear(perform: configureView)
                .settingsTestScreen(.basal)
        }
    }

    /// The step bar and the current step, on Trio's background.
    struct WizardLayout: View {
        @Environment(\.colorScheme) private var colorScheme
        @Environment(AppState.self) private var appState

        let state: StateModel

        var body: some View {
            VStack(spacing: 0) {
                SettingsTestStepBar(current: state.step)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                switch state.step {
                case .check: CheckView(state: state)
                case .fast: FastView(state: state)
                case .result: ResultView(state: state)
                }
            }
            .background(appState.trioBackgroundColor(for: colorScheme).ignoresSafeArea())
        }
    }
}
