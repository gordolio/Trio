import SwiftUI

/// Fork-only: the glucose simulator's tablet controls, placed in its settings by one line in `CustomCGMOptionsView`.
/// The tablet itself is `GlucoseTabletSimulation`.
struct GlucoseTabletSimulationSection: View {
    let units: GlucoseUnits

    private let tablet = GlucoseTabletSimulation()
    @State private var targetDelta = GlucoseTabletSimulation().targetDelta
    @State private var takenDate = GlucoseTabletSimulation().takenDate

    var body: some View {
        Section(header: Text("Glucose Tablet Simulation", tableName: "Fork")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Target Delta at 90 min:", tableName: "Fork").bold()
                    Spacer()
                    Text(signed(targetDelta)).bold()
                    Text(units.rawValue).foregroundStyle(Color.secondary)
                }.padding(.top)

                Slider(value: $targetDelta, in: -50 ... 50, step: 5)
                    .accentColor(.accentColor)
                    .onChange(of: targetDelta) { _, newValue in
                        tablet.targetDelta = newValue
                    }
                    .padding(.vertical)

                HStack(spacing: 8) {
                    Button(String(localized: "Correct (0)", table: "Fork")) { targetDelta = 0 }
                        .buttonStyle(.bordered)
                        .font(.caption)
                    Button(String(localized: "Strong (-25)", table: "Fork")) { targetDelta = -25 }
                        .buttonStyle(.bordered)
                        .font(.caption)
                    Button(String(localized: "Weak (+25)", table: "Fork")) { targetDelta = 25 }
                        .buttonStyle(.bordered)
                        .font(.caption)
                }
                .padding(.bottom, 4)

                explanation
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(nil)

                Divider()

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(alignment: .leading, spacing: 10) {
                        tabletControl(now: context.date)

                        Text(
                            "The tablet starts a glucose response curve that peaks at ~30 min and reaches the target delta at 90 min. The effect clears automatically after 120 min.",
                            tableName: "Fork"
                        )
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(nil)

                        Divider()

                        preview(now: context.date)
                    }
                }
            }
        }
        .listRowBackground(Color.chart)
    }

    @ViewBuilder private var explanation: some View {
        if targetDelta > 0 {
            Text(
                "Glucose will rise, then partially come back down, settling at +\(Int(targetDelta)) mg/dL after 90 min. Calibration will suggest lowering your CR (ratio too weak).",
                tableName: "Fork"
            )
        } else if targetDelta < 0 {
            Text(
                "Glucose will rise from carbs, then insulin pulls it below baseline to \(Int(targetDelta)) mg/dL after 90 min. Calibration will suggest raising your CR (ratio too strong).",
                tableName: "Fork"
            )
        } else {
            Text(
                "Glucose will rise from carbs then return to baseline by 90 min. Calibration will confirm your CR is correct.",
                tableName: "Fork"
            )
        }
    }

    @ViewBuilder private func tabletControl(now: Date) -> some View {
        if isActive(at: now) {
            HStack {
                Image(systemName: "pills.fill")
                    .foregroundStyle(.green)
                Text("Tablet Active", tableName: "Fork")
                    .bold()
                    .foregroundStyle(.green)
                Spacer()
                Button("Clear") {
                    tablet.clear()
                    takenDate = nil
                }
                .foregroundStyle(.red)
                .buttonStyle(.bordered)
                .font(.caption)
            }
            .padding(.vertical, 4)
        } else {
            Button {
                tablet.take()
                takenDate = tablet.takenDate
            } label: {
                Label(String(localized: "Simulate Glucose Tablet", table: "Fork"), systemImage: "pills.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .padding(.vertical, 4)
        }
    }

    private func preview(now: Date) -> some View {
        VStack(spacing: 8) {
            Text("BG Preview", tableName: "Fork")
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                previewValue(String(localized: "Current"), glucose(at: now).formatted(for: units))

                Image(systemName: "arrow.right")
                    .foregroundStyle(.secondary)
                    .font(.caption)

                previewValue(
                    String(localized: "Next (5 min)", table: "Fork"),
                    glucose(at: now.addingTimeInterval(300)).formatted(for: units)
                )

                if isActive(at: now) {
                    let offset = tablet.effect(at: now)
                    previewValue(String(localized: "Tablet Effect", table: "Fork"), signed(offset))
                        .foregroundStyle(offset > 0 ? .red : offset < 0 ? .blue : .primary)
                }
            }
            .padding(.vertical, 4)
        }
        .padding(.bottom)
    }

    private func previewValue(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(verbatim: value)
                .font(.title3.monospacedDigit())
                .fontWeight(.semibold)
            Text(units.rawValue)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func isActive(at date: Date) -> Bool {
        guard let takenDate else { return false }
        let elapsed = date.timeIntervalSince(takenDate)
        return elapsed >= 0 && elapsed < GlucoseTabletSimulation.duration
    }

    /// A signed mg/dL change in the user's units.
    private func signed(_ mgdL: Double) -> String {
        units == .mgdL ? String(format: "%+.0f", mgdL) : String(format: "%+.1f", mgdL / 18.0)
    }

    /// The simulator's reading at `date` without its random noise, plus the tablet. Reads the simulator's saved
    /// settings the way upstream's `OscillatingGenerator` does: a missing or 0 setting means its default.
    private func glucose(at date: Date) -> Double {
        func setting(_ key: String, _ fallback: Double) -> Double {
            let value = UserDefaults.standard.double(forKey: key)
            return value != 0 ? value : fallback
        }
        let defaults = OscillatingGenerator.Defaults.self
        let center = setting("GlucoseSimulator_CenterValue", defaults.centerValue)
        let amplitude = setting("GlucoseSimulator_Amplitude", defaults.amplitude)
        let period = setting("GlucoseSimulator_Period", defaults.period)
        let sine = sin(2 * .pi * date.timeIntervalSince1970 / period)
        return center + amplitude * sine + tablet.effect(at: date)
    }
}
