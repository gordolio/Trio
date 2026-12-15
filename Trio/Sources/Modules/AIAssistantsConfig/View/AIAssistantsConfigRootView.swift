import AuthenticationServices
import SwiftUI
import Swinject

extension AIAssistantsConfig {
    struct RootView: BaseView {
        let resolver: Resolver

        @StateObject var state = StateModel()

        var body: some View {
            ContentView(state: state)
                .onAppear(perform: configureView)
        }
    }

    /// The screen, apart from `RootView` so previews and tests can show it with a state model they
    /// seed themselves, without a resolver.
    struct ContentView: View {
        @ObservedObject var state: StateModel

        @Environment(\.colorScheme) var colorScheme
        @Environment(AppState.self) var appState
        @State private var showingSignOutConfirmation = false

        var body: some View {
            Form {
                HeaderView()
                if state.serviceURL == nil {
                    unconfiguredSection
                } else {
                    if state.isLinked {
                        AccountSection(state: state)
                    } else {
                        signInSection
                    }
                    ConnectSection(state: state)
                }
                QuestionsSection(state: state)
                ApprovalSection(state: state)
                if state.isLinked {
                    signOutSection
                }
            }
            .listSectionSpacing(sectionSpacing)
            .scrollContentBackground(.hidden)
            .background(appState.trioBackgroundColor(for: colorScheme))
            .navigationTitle(String(localized: "AI Assistants", table: "Fork"))
            .navigationBarTitleDisplayMode(.inline)
            .copiedToast(message: state.copiedMessage, trigger: state.copyCount)
        }

        private var unconfiguredSection: some View {
            Section {
                Text("This build isn't set up for AI Assistants.", tableName: "Fork")
                Text(
                    "To turn it on, set AI_ASSISTANTS_SERVICE_HOST (a GitHub secret, or ConfigOverride.xcconfig) and build Trio again.",
                    tableName: "Fork"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.chart)
        }

        private var signInSection: some View {
            Section(
                header: Text("Account", tableName: "Fork"),
                footer: Text("Use the same Apple ID when an assistant asks you to sign in.", tableName: "Fork")
            ) {
                if case .signedOut = state.linkState {
                    Text("You've been signed out. Sign in again to keep sharing.", tableName: "Fork")
                }
                SignInWithAppleButton(.signIn, onRequest: state.prepare) { result in
                    Task { await state.complete(result) }
                }
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 44)
                .disabled(state.isSigningIn)
                .opacity(state.isSigningIn ? 0.5 : 1)

                if state.isSigningIn {
                    ProgressView(String(localized: "Signing in…", table: "Fork"))
                }
                if let errorMessage = state.errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .listRowBackground(Color.chart)
        }

        private var signOutSection: some View {
            Section {
                if state.isSigningOut {
                    ProgressView(String(localized: "Signing out…", table: "Fork"))
                        .frame(maxWidth: .infinity)
                }
                Button(String(localized: "Sign Out", table: "Fork"), role: .destructive) {
                    showingSignOutConfirmation = true
                }
                .frame(maxWidth: .infinity)
                .disabled(state.isSigningOut)
                .confirmationDialog(
                    String(localized: "Sign out of AI Assistants?", table: "Fork"),
                    isPresented: $showingSignOutConfirmation,
                    titleVisibility: .visible
                ) {
                    Button(String(localized: "Sign Out", table: "Fork"), role: .destructive) {
                        Task { await state.signOut() }
                    }
                } message: {
                    Text(
                        "Trio stops sharing, and the status your assistants can see is deleted. You can sign in again anytime.",
                        tableName: "Fork"
                    )
                }
            }
            .listRowBackground(Color.chart)
        }
    }
}
