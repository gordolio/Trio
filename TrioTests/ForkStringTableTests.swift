import Foundation
import Testing

/// The fork's strings live in the "Fork" table (Fork.xcstrings), not upstream's Localizable.xcstrings, so syncing
/// with nightscout/Trio never conflicts on the string catalog.
///
/// Every build writes a .stringsdata file per Swift file listing each localizable string, its table and position.
/// This test reads the ones from the build it runs in. A string in the Localizable table must be one upstream's
/// catalog already has (with translations); anything else is a new fork string that needs the Fork table:
///
///     Text("Start test", tableName: "Fork")
///     String(localized: "Start test", table: "Fork")
///     Button(String(localized: "Start test", table: "Fork")) { … }
///
/// Upstream's catalog entries always carry translations; the entries Xcode adds while building a fork file don't,
/// so a string that Xcode slipped into Localizable.xcstrings still fails here.
@Suite("Fork string table") struct ForkStringTableTests {
    /// Strings in upstream's own code that upstream hasn't added to its catalog yet. Only upstream strings go here,
    /// never fork ones. Drop an entry once upstream's catalog has it.
    static let upstreamUncatalogued: [(file: String, keyPrefix: String)] = [
        ("Trio/Sources/Modules/AppDiagnostics/AppDiagnosticsStateModel.swift", "No crash reports or usage data."),
        ("Trio/Sources/Modules/Home/View/Chart/ChartElements/GlucoseChartView.swift", "Glucose Chart"),
        ("Trio/Sources/Modules/Home/View/Chart/ChartElements/GlucoseChartView.swift", "Loading data..."),
        ("Trio/Sources/Modules/Onboarding/View/Animations/LogoBurstSplash.swift", "Main Content"),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "All glucose, insulin, and carb data."),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "Crash reporting and anonymous usage"),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "Once a day (or after a new build"),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "Problem reports"),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "Settings → Report a Problem is separate"),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "What telemetry never sends"),
        ("Trio/Sources/Modules/WatchConfig/View/WatchConfigGarminView.swift", "Add Mock Garmin Watch"),
        ("Trio/Sources/Modules/WatchConfig/View/WatchConfigGarminView.swift", "Remove All Devices"),
        ("Trio/Sources/Modules/WatchConfig/View/WatchConfigGarminView.swift", "Simulator Testing"),
        ("Trio/Sources/Modules/WatchConfig/View/WatchConfigGarminView.swift", "Simulator only - for testing UI workflow")
    ]

    /// Targets whose strings count. TrioTests is left out: test strings are never shown.
    static let targets = ["Trio", "Trio Watch App", "LiveActivityExtension", "Trio Watch Complication Extension"]

    static let repoRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    struct Entry: Hashable {
        let file: String
        let line: Int
        let key: String
    }

    @Test("New fork strings use the Fork table, not upstream's Localizable table") func forkStringsUseForkTable() throws {
        let entries = try Self.localizableEntries()
        try #require(!entries.isEmpty, "Found no Localizable strings in the build's .stringsdata files")
        let upstreamKeys = try Self.upstreamCatalogKeys()

        let offenders = entries.filter { entry in
            !upstreamKeys.contains(entry.key) && !Self.upstreamUncatalogued.contains {
                $0.file == entry.file && entry.key.hasPrefix($0.keyPrefix)
            }
        }
        .sorted { ($0.file, $0.line) < ($1.file, $1.line) }

        let report = offenders.map { "\($0.file):\($0.line): \"\($0.key)\"" }.joined(separator: "\n")
        #expect(
            offenders.isEmpty,
            """
            \(offenders.count) string(s) go to upstream's Localizable table but aren't in its catalog. \
            Fork strings belong in the Fork table: Text("…", tableName: "Fork") or \
            String(localized: "…", table: "Fork"). See ForkStringTableTests.swift.
            \(report)
            """
        )
    }

    /// The compiler's .stringsdata leaves out NSLocalizedString, but Xcode's catalog sync still adds those keys to
    /// Localizable.xcstrings, so read the source for them.
    @Test("New fork NSLocalizedString calls name the Fork table") func forkNSLocalizedStringsUseForkTable() throws {
        let upstreamKeys = try Self.upstreamCatalogKeys()
        let call = try NSRegularExpression(pattern: #"NSLocalizedString\(\s*"((?:[^"\\]|\\.)*)"\s*,([^)]*)"#)
        let fm = FileManager.default

        var offenders: [String] = []
        for folder in Self.sourceFolders {
            guard let walker = fm.enumerator(at: Self.repoRoot.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            else { continue }
            for case let url as URL in walker where url.pathExtension == "swift" {
                let text = try String(contentsOf: url, encoding: .utf8)
                let file = String(url.path.dropFirst(Self.repoRoot.path.count + 1))
                let range = NSRange(text.startIndex..., in: text)
                for match in call.matches(in: text, range: range) {
                    let key = String(text[Range(match.range(at: 1), in: text)!])
                    let rest = String(text[Range(match.range(at: 2), in: text)!])
                    // Only "Fork" counts: nil, "" and "Localizable" all select upstream's table.
                    let namesForkTable = rest.range(of: #"tableName\s*:\s*"Fork""#, options: .regularExpression) != nil
                    guard !namesForkTable, !upstreamKeys.contains(key) else { continue }
                    let line = text[..<Range(match.range, in: text)!.lowerBound].filter { $0 == "\n" }.count + 1
                    offenders.append("\(file):\(line): \"\(key)\"")
                }
            }
        }
        #expect(
            offenders.isEmpty,
            """
            \(offenders.count) NSLocalizedString call(s) use upstream's Localizable table for a key it doesn't have. \
            Add tableName: "Fork" and put the key in Fork.xcstrings.
            \(offenders.sorted().joined(separator: "\n"))
            """
        )
    }

    /// Folders holding the app's own Swift sources, relative to the repo root.
    static let sourceFolders = ["Trio", "Trio Watch App Extension", "Trio Watch Complication", "LiveActivity", "Model"]

    /// Keys in upstream's Localizable.xcstrings that have translations.
    static func upstreamCatalogKeys() throws -> Set<String> {
        let url = repoRoot.appendingPathComponent("Trio/Sources/Localizations/Main/Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let strings = json?["strings"] as? [String: [String: Any]] ?? [:]
        return Set(strings.compactMap { key, entry in
            (entry["localizations"] as? [String: Any]).map { $0.isEmpty ? nil : key } ?? nil
        })
    }

    /// Every string the build put in the Localizable table, from the app's own targets.
    static func localizableEntries() throws -> Set<Entry> {
        let intermediates = try buildDirectory().appendingPathComponent("Intermediates.noindex/Trio.build")
        let fm = FileManager.default
        let configs = try fm.contentsOfDirectory(atPath: intermediates.path)
        let root = repoRoot.path + "/"

        var entries = Set<Entry>()
        for config in configs {
            for target in targets {
                let dir = intermediates.appendingPathComponent("\(config)/\(target).build")
                guard let walker = fm.enumerator(at: dir, includingPropertiesForKeys: nil) else { continue }
                for case let url as URL in walker where url.pathExtension == "stringsdata" {
                    guard let data = try? JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any],
                          let source = data["source"] as? String, source.hasPrefix(root),
                          !isStale(url, source: source),
                          let tables = data["tables"] as? [String: [[String: Any]]]
                    else { continue }
                    for item in tables["Localizable"] ?? [] {
                        guard let key = item["key"] as? String else { continue }
                        let location = item["location"] as? [String: Any]
                        entries.insert(Entry(
                            file: String(source.dropFirst(root.count)),
                            line: location?["startingLine"] as? Int ?? 0,
                            key: key
                        ))
                    }
                }
            }
        }
        return entries
    }

    struct NoBuildDirectory: Error, CustomStringConvertible {
        let description: String
    }

    /// The DerivedData …/Build folder of this test run. The app under test runs from its installed copy in the
    /// simulator, but Xcode passes the built-products folder (…/Build/Products/<config>) in the environment.
    static func buildDirectory() throws -> URL {
        let env = ProcessInfo.processInfo.environment
        for value in env.values {
            for path in value.split(separator: ":") {
                if let range = path.range(of: "/Build/Products/") {
                    return URL(fileURLWithPath: String(path[..<range.lowerBound]) + "/Build")
                }
            }
        }
        throw NoBuildDirectory(
            description: "No …/Build/Products/ path in the test environment. Keys: \(env.keys.sorted().joined(separator: ", "))"
        )
    }

    /// Left over from an earlier build: the source is gone or was edited after this data was written.
    static func isStale(_ stringsdata: URL, source: String) -> Bool {
        let fm = FileManager.default
        guard let sourceDate = (try? fm.attributesOfItem(atPath: source))?[.modificationDate] as? Date,
              let dataDate = (try? fm.attributesOfItem(atPath: stringsdata.path))?[.modificationDate] as? Date
        else { return true }
        return dataDate < sourceDate
    }
}
