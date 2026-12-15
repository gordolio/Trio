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
    static let upstreamUncatalogued: [(file: String, key: String)] = [
        (
            "Trio/Sources/Modules/AppDiagnostics/AppDiagnosticsStateModel.swift",
            "No crash reports or usage data. A minimal daily version check is still sent."
        ),
        ("Trio/Sources/Modules/Home/View/Chart/ChartElements/GlucoseChartView.swift", "Glucose Chart"),
        ("Trio/Sources/Modules/Home/View/Chart/ChartElements/GlucoseChartView.swift", "Loading data..."),
        ("Trio/Sources/Modules/Onboarding/View/Animations/LogoBurstSplash.swift", "Main Content"),
        (
            "Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift",
            "All glucose, insulin, and carb data. All therapy settings (basal, ISF, carb ratio, glucose targets). Your Nightscout URL and API token. Your Tidepool credentials. Remote-command secrets and APNS keys. Location data. Your logs are never sent automatically."
        ),
        (
            "Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift",
            "Crash reporting and anonymous usage telemetry are enabled by default. Use the diagnostics-sharing chooser above to opt out: pick \"Crash Reports Only\" to keep crash reporting but disable telemetry, or \"Disable Sharing\" to turn off both. A minimal daily version check is still sent either way — see \"Anonymous telemetry\" below. Changes take effect immediately."
        ),
        (
            "Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift",
            "Once a day (or after a new build is installed), Trio sends a small JSON object to a self-hosted endpoint maintained by the Trio team and hosted in the European Union. No third-party analytics service is involved."
        ),
        ("Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift", "Problem reports"),
        (
            "Trio/Sources/Modules/Telemetry/View/TelemetryPrivacyView.swift",
            "Settings → Report a Problem is separate from telemetry, and it only sends when you fill in the form and tap send. A report can include your logs, which do contain glucose, insulin, carbs, and your therapy settings, along with any screenshots you attach and, unless you stay anonymous, the contact details you fill in. Reports go to a support server run by the Trio team in the European Union, are kept for 90 days at most and then deleted automatically. You can also delete one yourself at any time under Sent Reports."
        ),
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
        let (entries, outdated) = try Self.localizableEntries()
        try #require(!entries.isEmpty, "Found no Localizable strings in the build's .stringsdata files")
        #expect(
            outdated.isEmpty,
            """
            These files were edited after the build, so their strings weren't checked. \
            Build and run the tests again.
            \(outdated.sorted().joined(separator: "\n"))
            """
        )
        let upstreamKeys = try Self.upstreamCatalogKeys()

        let offenders = entries.filter { entry in
            !upstreamKeys.contains(entry.key) && !Self.upstreamUncatalogued.contains {
                $0.file == entry.file && $0.key == entry.key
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
        // Group 1: a plain key; groups 2–3: the hashes and text of a raw #"…"# key; group 4: the other arguments.
        let call = try NSRegularExpression(
            pattern: #"NSLocalizedString\(\s*(?:"((?:[^"\\]|\\.)*)"|(#+)"(.*?)"\2)\s*,([^)]*)"#
        )
        let fm = FileManager.default

        var offenders: [String] = []
        for folder in Self.sourceFolders {
            guard let walker = fm.enumerator(at: Self.repoRoot.appendingPathComponent(folder), includingPropertiesForKeys: nil)
            else { continue }
            for case let url as URL in walker where url.pathExtension == "swift" {
                // Comments are blanked so a commented-out tableName doesn't count; newlines stay for line numbers.
                let text = Self.blankingComments(try String(contentsOf: url, encoding: .utf8))
                let file = String(url.path.dropFirst(Self.repoRoot.path.count + 1))
                let range = NSRange(text.startIndex..., in: text)
                for match in call.matches(in: text, range: range) {
                    let group = { (index: Int) in Range(match.range(at: index), in: text).map { String(text[$0]) } }
                    let key = group(1).map(Self.decoded) ?? group(3) ?? ""
                    let rest = group(4) ?? ""
                    // Only "Fork" counts: nil, "" and "Localizable" all select upstream's table.
                    let namesForkTable = rest.range(of: #"tableName\s*:[\s(]*#*"Fork""#, options: .regularExpression) != nil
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

    /// `text` with its `//` and `/* */` comments replaced by spaces, keeping newlines. String literals are left as they
    /// are, so a `//` inside a URL stays.
    static func blankingComments(_ text: String) -> String {
        let chars = Array(text)
        var out = ""
        out.reserveCapacity(chars.count)
        var i = 0
        var inString = false
        var multiline = false
        func at(_ offset: Int) -> Character? { i + offset < chars.count ? chars[i + offset] : nil }

        while i < chars.count {
            let c = chars[i]
            if inString {
                out.append(c)
                if c == "\\", let next = at(1) {
                    out.append(next)
                    i += 2
                    continue
                }
                if multiline, c == "\"", at(1) == "\"", at(2) == "\"" {
                    out.append("\"\"")
                    i += 3
                    inString = false
                    continue
                }
                if !multiline, c == "\"" { inString = false }
                i += 1
            } else if c == "/", at(1) == "/" {
                while i < chars.count, chars[i] != "\n" {
                    out.append(" ")
                    i += 1
                }
            } else if c == "/", at(1) == "*" {
                var depth = 0 // Swift block comments nest
                repeat {
                    if chars[i] == "/", at(1) == "*" {
                        depth += 1
                        out.append("  ")
                        i += 2
                    } else if chars[i] == "*", at(1) == "/" {
                        depth -= 1
                        out.append("  ")
                        i += 2
                    } else {
                        out.append(chars[i] == "\n" ? "\n" : " ")
                        i += 1
                    }
                } while depth > 0 && i < chars.count
            } else {
                if c == "\"" {
                    inString = true
                    multiline = at(1) == "\"" && at(2) == "\""
                    if multiline {
                        out.append("\"\"\"")
                        i += 3
                        continue
                    }
                }
                out.append(c)
                i += 1
            }
        }
        return out
    }

    /// The value of a Swift string literal's contents, so `Delete preset \"%@\"` matches the catalog key.
    static func decoded(_ literal: String) -> String {
        var out = ""
        var chars = literal.makeIterator()
        while let c = chars.next() {
            guard c == "\\", let escaped = chars.next() else {
                out.append(c)
                continue
            }
            switch escaped {
            case "n": out.append("\n")
            case "t": out.append("\t")
            case "r": out.append("\r")
            case "0": out.append("\0")
            case "u":
                _ = chars.next() // {
                var hex = ""
                while let h = chars.next(), h != "}" { hex.append(h) }
                if let value = UInt32(hex, radix: 16), let scalar = Unicode.Scalar(value) { out.append(Character(scalar)) }
            default: out.append(escaped) // \" \\ \'
            }
        }
        return out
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

    /// Every string the build put in the Localizable table, from the app's own targets, and the source files edited
    /// after the build finished, whose strings therefore can't be checked.
    static func localizableEntries() throws -> (entries: Set<Entry>, outdated: Set<String>) {
        let products = try productsDirectory()
        let build = products.deletingLastPathComponent().deletingLastPathComponent()
        let intermediates = build.appendingPathComponent("Intermediates.noindex/Trio.build")
        let fm = FileManager.default
        let root = repoRoot.path + "/"

        // The compiler leaves a .stringsdata file alone when its content doesn't change, so its date says nothing
        // about freshness. Per target and source file, read only the newest copy: older ones are other
        // architectures or configurations from earlier builds.
        var newest: [String: (url: URL, date: Date, source: String)] = [:]
        for config in try fm.contentsOfDirectory(atPath: intermediates.path) {
            for target in targets {
                let dir = intermediates.appendingPathComponent("\(config)/\(target).build")
                guard let walker = fm.enumerator(at: dir, includingPropertiesForKeys: nil) else { continue }
                for case let url as URL in walker where url.pathExtension == "stringsdata" {
                    guard let data = try? JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any],
                          let source = data["source"] as? String, source.hasPrefix(root),
                          fm.fileExists(atPath: source), // a deleted file's data is left over
                          let date = modificationDate(url)
                    else { continue }
                    let id = target + "|" + source
                    if newest[id].map({ date > $0.date }) ?? true { newest[id] = (url, date, source) }
                }
            }
        }

        let finished = try buildFinished(products)
        var entries = Set<Entry>()
        var outdated = Set<String>()
        for (url, _, source) in newest.values {
            let file = String(source.dropFirst(root.count))
            if let edited = modificationDate(URL(fileURLWithPath: source)), edited > finished { outdated.insert(file) }
            guard let data = try? JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any],
                  let tables = data["tables"] as? [String: [[String: Any]]]
            else { continue }
            for item in tables["Localizable"] ?? [] {
                guard let key = item["key"] as? String else { continue }
                let location = item["location"] as? [String: Any]
                entries.insert(Entry(file: file, line: location?["startingLine"] as? Int ?? 0, key: key))
            }
        }
        return (entries, outdated)
    }

    /// When the build finished: the newest executable in the app bundle (the app, its extensions, the watch app and
    /// the test bundle are all linked into it). swiftformat's edits during the build land before this.
    static func buildFinished(_ products: URL) throws -> Date {
        let app = products.appendingPathComponent("Trio.app")
        let fm = FileManager.default
        var latest = Date.distantPast
        let walker = try #require(fm.enumerator(at: app, includingPropertiesForKeys: nil), "Can't read \(app.path)")
        for case let url as URL in walker where fm.isExecutableFile(atPath: url.path) {
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue,
                  let date = modificationDate(url) else { continue }
            latest = max(latest, date)
        }
        try #require(latest > .distantPast, "No executables in \(app.path)")
        return latest
    }

    static func modificationDate(_ url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    struct NoBuildDirectory: Error, CustomStringConvertible {
        let description: String
    }

    /// This test run's built-products folder (…/Build/Products/<config>). The app under test runs from its installed
    /// copy in the simulator, but Xcode passes the built-products folder in the environment.
    static func productsDirectory() throws -> URL {
        let env = ProcessInfo.processInfo.environment
        for value in env.values {
            for path in value.split(separator: ":") {
                guard let range = path.range(of: "/Build/Products/") else { continue }
                let config = path[range.upperBound...].split(separator: "/").first ?? ""
                return URL(fileURLWithPath: String(path[..<range.upperBound]) + config)
            }
        }
        throw NoBuildDirectory(
            description: "No …/Build/Products/ path in the test environment. Keys: \(env.keys.sorted().joined(separator: ", "))"
        )
    }
}
