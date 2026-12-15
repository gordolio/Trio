import AppIntents
import Foundation
import Swinject

@available(iOS 16.0, *) struct OpenTreatmentIntent: AppIntent {
    static var title = LocalizedStringResource("Open Treatment", table: "Fork")
    static var description = IntentDescription(LocalizedStringResource("Opens the Treatment panel in Trio", table: "Fork"))
    static var openAppWhenRun: Bool = true

    @MainActor func perform() async throws -> some IntentResult {
        let resolver = TrioApp.resolver
        let router = resolver.resolve(Router.self)!
        router.mainModalScreen.send(.treatmentView)
        return .result()
    }
}
