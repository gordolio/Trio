import Foundation

/// Fork-only: a simulated glucose tablet for the glucose simulator CGM, to try the carb ratio test without eating.
///
/// It only changes the simulator's fake readings; a real CGM never calls it. Upstream's `OscillatingGenerator`
/// adds `effect(at:)` to each reading and `slope(at:)` to its trend arrow, one line each. Its controls are
/// `GlucoseTabletSimulationSection`.
///
/// The curve, from the moment the tablet is taken: a quadratic rise to a 35 mg/dL peak at 30 min, a straight line
/// to `targetDelta` at 90 min, then a straight fade to 0 at 120 min.
struct GlucoseTabletSimulation {
    static let defaultTargetDelta: Double = 25
    static let duration: TimeInterval = 120 * 60

    private static let peak: Double = 35
    private static let riseMinutes: Double = 30
    private static let observationMinutes: Double = 90

    private enum Keys {
        static let takenDate = "GlucoseSimulator_TabletTakenDate"
        static let targetDelta = "GlucoseSimulator_TabletTargetDelta"
    }

    var defaults: UserDefaults = .standard

    /// When the tablet was taken, or nil when none was.
    var takenDate: Date? {
        get {
            let seconds = defaults.double(forKey: Keys.takenDate)
            return seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
        }
        nonmutating set { defaults.set(newValue?.timeIntervalSince1970 ?? 0, forKey: Keys.takenDate) }
    }

    /// The glucose change in mg/dL at 90 min: above 0 the carb ratio looks too weak, below 0 too strong.
    /// 0 is a real value (the ratio is right), so an unset key is told apart from 0.
    var targetDelta: Double {
        get {
            defaults.object(forKey: Keys.targetDelta) == nil
                ? Self.defaultTargetDelta
                : defaults.double(forKey: Keys.targetDelta)
        }
        nonmutating set { defaults.set(newValue, forKey: Keys.targetDelta) }
    }

    /// Whether the tablet is still acting at `date`: from when it was taken until 120 min later.
    func isActive(at date: Date = Date()) -> Bool {
        guard let takenDate else { return false }
        let elapsed = date.timeIntervalSince(takenDate)
        return elapsed >= 0 && elapsed < Self.duration
    }

    func take(at date: Date = Date()) {
        takenDate = date
    }

    func clear() {
        takenDate = nil
    }

    /// The tablet's glucose offset in mg/dL at `date`, 0 outside the 120 min it acts.
    func effect(at date: Date) -> Double {
        guard isActive(at: date), let takenDate else { return 0 }
        let minutes = date.timeIntervalSince(takenDate) / 60
        let delta = targetDelta

        if minutes <= Self.riseMinutes {
            let fraction = minutes / Self.riseMinutes
            return Self.peak * (2 * fraction - fraction * fraction)
        } else if minutes <= Self.observationMinutes {
            let fraction = (minutes - Self.riseMinutes) / (Self.observationMinutes - Self.riseMinutes)
            return Self.peak - (Self.peak - delta) * fraction
        } else {
            let fraction = (minutes - Self.observationMinutes) / (Self.duration / 60 - Self.observationMinutes)
            return delta * (1 - fraction)
        }
    }

    /// The tablet's rate of change in mg/dL per second at `date`, the unit of the simulator's own slope.
    func slope(at date: Date) -> Double {
        guard takenDate != nil else { return 0 }
        let step: TimeInterval = 30
        return (effect(at: date.addingTimeInterval(step)) - effect(at: date)) / step
    }
}
