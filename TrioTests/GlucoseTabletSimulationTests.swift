import Foundation
import Testing

@testable import Trio

@Suite("Glucose Tablet Simulation") struct GlucoseTabletSimulationTests {
    /// A tablet on its own UserDefaults, so tests neither share state nor touch the app's settings.
    private func makeTablet() -> GlucoseTabletSimulation {
        let name = "GlucoseTabletSimulationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return GlucoseTabletSimulation(defaults: defaults)
    }

    private let taken = Date(timeIntervalSince1970: 1_800_000_000)

    private func minutes(_ value: Double) -> Date {
        taken.addingTimeInterval(value * 60)
    }

    @Test("No tablet has no effect") func noTablet() {
        let tablet = makeTablet()
        #expect(tablet.takenDate == nil)
        #expect(tablet.effect(at: taken) == 0)
        #expect(tablet.slope(at: taken) == 0)
        #expect(!tablet.isActive(at: taken))
    }

    @Test("At 90 min the effect is the target delta", arguments: [
        25.0,
        -25.0,
        0.0,
        50.0,
        -50.0
    ]) func targetDeltaAtNinetyMinutes(delta: Double) {
        let tablet = makeTablet()
        tablet.targetDelta = delta
        tablet.take(at: taken)
        #expect(abs(tablet.effect(at: minutes(90)) - delta) < 0.001)
    }

    @Test("The effect starts at 0 and peaks at 35 mg/dL at 30 min") func riseAndPeak() {
        let tablet = makeTablet()
        tablet.take(at: taken)
        #expect(abs(tablet.effect(at: taken)) < 0.001)
        #expect(abs(tablet.effect(at: minutes(30)) - 35) < 0.001)
        #expect(tablet.effect(at: minutes(30)) > tablet.effect(at: minutes(10)))
        #expect(tablet.effect(at: minutes(30)) > tablet.effect(at: minutes(40)))
        #expect(tablet.effect(at: minutes(30)) > tablet.effect(at: minutes(90)))
    }

    @Test("The effect fades to 0 by 120 min and stays there") func fadeAndCutoff() {
        let tablet = makeTablet()
        tablet.targetDelta = 25
        tablet.take(at: taken)
        #expect(abs(tablet.effect(at: minutes(105)) - 12.5) < 0.001)
        #expect(tablet.effect(at: minutes(120)) == 0)
        #expect(tablet.effect(at: minutes(200)) == 0)
        #expect(!tablet.isActive(at: minutes(120)))
    }

    @Test("Nothing happens before the tablet is taken") func beforeTaken() {
        let tablet = makeTablet()
        tablet.take(at: taken)
        #expect(tablet.effect(at: minutes(-5)) == 0)
        #expect(!tablet.isActive(at: minutes(-5)))
    }

    @Test("The slope rises, then falls after the peak") func slopeDirection() {
        let tablet = makeTablet()
        tablet.targetDelta = -25
        tablet.take(at: taken)
        #expect(tablet.slope(at: minutes(5)) > 0)
        #expect(tablet.slope(at: minutes(60)) < 0)
    }

    @Test("Taking and clearing the tablet") func takeAndClear() {
        let tablet = makeTablet()
        tablet.take(at: taken)
        #expect(tablet.takenDate == taken)
        #expect(tablet.isActive(at: minutes(1)))
        tablet.clear()
        #expect(tablet.takenDate == nil)
        #expect(!tablet.isActive(at: minutes(1)))
    }

    @Test("The target delta defaults to +25 and keeps 0 as a real value") func targetDeltaStorage() {
        let tablet = makeTablet()
        #expect(tablet.targetDelta == GlucoseTabletSimulation.defaultTargetDelta)
        tablet.targetDelta = 0
        #expect(tablet.targetDelta == 0)
    }
}
