import SwiftUI

extension AIAssistantsConfig {
    /// Whether Trio asks about an assistant's meal requests, and when the iPhone asks as well.
    struct ApprovalSection: View {
        @ObservedObject var state: StateModel

        var body: some View {
            Section {
                Toggle(String(localized: "Allow meal requests", table: "Fork"), isOn: $state.preferences.allowsMealRequests)
            } header: {
                Text("Approving requests", tableName: "Fork")
            } footer: {
                if !state.preferences.allowsMealRequests {
                    Text("Assistants can still read your status. Any meal they ask for is declined.", tableName: "Fork")
                }
            }
            .listRowBackground(Color.chart)

            Section {
                Picker(
                    String(localized: "Ask on iPhone if no answer", table: "Fork"),
                    selection: $state.preferences.phoneBackupDelay
                ) {
                    ForEach(AIAssistantsPreferences.phoneBackupDelays, id: \.self) { delay in
                        Text(Self.title(forDelay: delay)).tag(delay)
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        "If your watch hasn't answered by then, your iPhone asks too. Without a watch, it asks right away.",
                        tableName: "Fork"
                    )
                    Text(
                        "Swiping a request away on your watch declines it, unless it's open on your iPhone. Requests expire after 5 minutes.",
                        tableName: "Fork"
                    )
                }
            }
            .listRowBackground(Color.chart)
        }

        private static func title(forDelay delay: TimeInterval) -> String {
            switch delay {
            case 0:
                return String(localized: "Right away", table: "Fork")
            case 15:
                return String(localized: "After 15 s", table: "Fork")
            case 30:
                return String(localized: "After 30 s", table: "Fork")
            case 60:
                return String(localized: "After 1 min", table: "Fork")
            default:
                return String(localized: "After \(Int(delay)) s", table: "Fork")
            }
        }
    }
}
