import SwiftUI

extension ISFTest {
    /// The docs' 4 hours after the bolus: the time left, what ends the test, and glucose since the bolus against the
    /// user's target.
    struct WaitView: View {
        @Bindable var state: StateModel

        var body: some View {
            // Minutes are all a wait of hours needs, so the countdown ticks once a minute.
            TimelineView(.everyMinute) { context in
                SettingsTestScreen(paintsBackground: false) {
                    countdown(now: context.date)
                    // What ends the test comes before the chart, so it is on screen without scrolling.
                    rulesCard
                    glucoseCard
                } footer: {
                    Button(String(localized: "End Test", table: "Fork")) { state.showStopOptions = true }
                        .buttonStyle(.testSecondary)
                        // Off while the test ends.
                        .disabled(state.isEnding)
                        // On the button, so where the dialog shows as a popover it points at the button.
                        .confirmationDialog(
                            String(localized: "End the test?", table: "Fork"),
                            isPresented: $state.showStopOptions,
                            titleVisibility: .visible
                        ) {
                            Button(String(localized: "End Test", table: "Fork"), role: .destructive) {
                                Task { await state.endEarly() } }
                            Button(String(localized: "Keep Going", table: "Fork"), role: .cancel) {}
                        } message: {
                            // A low Trio suspended for before End Test was tapped still gives its result.
                            Text(
                                "There will be no result unless Trio suspended for a low during the test. Your usual dosing mode comes back.",
                                tableName: "Fork"
                            )
                        }
                }
            }
            .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
                Task { await state.checkRunningTest() }
            }
        }

        // MARK: - Pieces

        /// How long until the 4 hours are up, and the bolus they run from.
        private func countdown(now: Date) -> some View {
            let end = state.test?.plannedEnd ?? now
            let remaining = max(0, end.timeIntervalSince(now))
            // Rounded up, so the last minute reads "1 m left" and not "0 m".
            let minutesLeft = (remaining / 60).rounded(.up)
            return SettingsTestCard {
                VStack(spacing: 10) {
                    Text("\(SettingsTestFormat.duration(minutesLeft * 60)) left", tableName: "Fork")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    SettingsTestProgressBar(progress: 1 - remaining / Config.docsWait)
                    if let bolusText {
                        Text(bolusText)
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("Ends at \(end.formatted(date: .omitted, time: .shortened))", tableName: "Fork")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }

        /// "Bolus 2.24 U at 2:20 PM", or without the units when the pump recorded none, and the insulin on board at it the
        /// units count (`ISFTestEvaluator.shownIOBAtBolus`), "· 0.30 U on board counted", once it has been read.
        private var bolusText: String? {
            guard let test = state.test, let bolusAt = test.bolusAt else { return nil }
            let time = bolusAt.formatted(date: .omitted, time: .shortened)
            let bolus = test.bolusUnits.map { String(localized: "Bolus \(state.formatUnits($0)) U at \(time)", table: "Fork") }
                ?? String(localized: "Bolus at \(time)", table: "Fork")
            guard let iob = ISFTestEvaluator.shownIOBAtBolus(of: test) else { return bolus }
            // The amount stays with its unit and "on board" stays together; the line can still break between the rest.
            let amount = SettingsTestFormat.keepTogether(state.formatSignedUnits(iob), unit: "U")
            let counted = String(localized: "\(amount) on board counted", table: "Fork")
                .replacingOccurrences(of: "on board", with: "on\u{00A0}board")
            return bolus + " · " + counted
        }

        /// The low comes first: it is the one thing to act on during the wait. Red is kept for it, and the other rule
        /// uses a neutral glyph, so it doesn't look like a failed check.
        private var rulesCard: some View {
            SettingsTestCard(title: String(localized: "During the test", table: "Fork")) {
                SettingsTestDocsQuote(text: Docs.waitFourHours)
                rule(
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red),
                    String(
                        localized: "If Trio suspends insulin for a low, the test ends: treat the low as usual.",
                        table: "Fork"
                    ),
                    emphasized: true
                )
                // Logged, food or a treated low ends the test; unlogged, it would read as the ISF.
                rule(
                    Image(systemName: "nosign").foregroundStyle(.secondary),
                    String(
                        localized: "If you eat or treat a low, log it. The test then ends without a result, so it can't mislead you.",
                        table: "Fork"
                    )
                )
                rule(
                    Image(systemName: "nosign").foregroundStyle(.secondary),
                    String(localized: "Another bolus also ends the test without a result.", table: "Fork")
                )
            }
        }

        private var glucoseCard: some View {
            SettingsTestCard(title: String(localized: "Glucose since the bolus", table: "Fork")) {
                if let test = state.test {
                    // "--" once the newest reading is out of date: the warning under the chart says why.
                    let now = state.glucoseNow
                    let start = test.startGlucose
                    SettingsTestMetricRow(metrics: [
                        SettingsTestMetric(title: String(localized: "Start"), value: start.map(state.format) ?? "--"),
                        SettingsTestMetric(title: String(localized: "Now"), value: now.map(state.format) ?? "--"),
                        SettingsTestMetric(
                            title: String(localized: "Change", table: "Fork"),
                            value: start.flatMap { start in now.map { state.formatChange($0 - start) } } ?? "--"
                        )
                    ])

                    // With nothing to draw yet, a line says so instead of an empty chart.
                    if state.runningReadings.isEmpty {
                        Text("No readings since the bolus yet.", tableName: "Fork")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        SettingsTestGlucoseChart(
                            points: state.runningReadings.map { SettingsTestGlucosePoint(date: $0.date, glucose: $0.glucose) },
                            units: state.glucoseUnits,
                            target: NSDecimalNumber(decimal: rounded(test.target, scale: 0, roundingMode: .plain)).intValue
                        )
                    }

                    if state.readingIsStale {
                        Label(
                            String(
                                localized: "No recent glucose readings. Trio can't watch for lows without them.",
                                table: "Fork"
                            ),
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .font(.footnote)
                        .foregroundStyle(.orange)
                    }
                }
            }
        }

        private func rule(_ icon: some View, _ text: String, emphasized: Bool = false) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                icon
                    .frame(minWidth: 22)
                    .accessibilityHidden(true)
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(emphasized ? .subheadline.weight(.semibold) : .subheadline)
        }
    }
}
