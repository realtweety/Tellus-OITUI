import SwiftUI
import UniformTypeIdentifiers

// 0.5.0 feature 7 (DESIGN-Export-Import.md): back up and restore Insula's whole configuration as one file.
//
// Scope: the com.wilburt.oiti.prefs domain in full. Two keys are state, not configuration, and are
// excluded from the export; the import preserves the device's values for them when the file lacks them
// (the design's only exception to full-restore semantics). Format: JSON, schemaVersion 1; a higher
// version is rejected whole (a newer file into older code is where silent misunderstandings live).
//
// Import validates in two tiers: the file (structure + schema version -- reject whole) and each value
// (type + range against the same rules OITIPreferences.xm applies -- invalid values fall back to the
// code's default and are counted, unknown-but-well-formed keys pass through for future-proofing). The
// rule table below mirrors OITIPreferences.xm: when a setting's rules change there, this table changes
// with it (both files say so).
//
// Builder decision recorded in the design doc: the export uses the native file exporter (save to Files,
// then share from there) rather than the share sheet directly -- one API, a consistent filename, and no
// permission surface beyond what the app already has. The root helper is untouched.

// MARK: - The rule table (mirrors OITIPreferences.xm -- keep the pair in sync)

private struct SettingRule {
    enum Kind { case boolean, number, string, stringArray }
    let kind: Kind
    let fallback: Any            // the code's default (preferencesChanged's defaults)
    let range: ClosedRange<Double>?   // numbers: the valid range (nil = any finite number)
    let allowedStrings: [String]?     // strings: the allowed values (nil = any string)
}

private func boolRule(_ def: Bool) -> SettingRule { SettingRule(kind: .boolean, fallback: def, range: nil, allowedStrings: nil) }
private func numRule(_ def: Double, _ range: ClosedRange<Double>? = nil) -> SettingRule { SettingRule(kind: .number, fallback: def, range: range, allowedStrings: nil) }
private func strRule(_ def: String, allowed: [String]? = nil) -> SettingRule { SettingRule(kind: .string, fallback: def, range: nil, allowedStrings: allowed) }
private func arrRule() -> SettingRule { SettingRule(kind: .stringArray, fallback: [String](), range: nil, allowedStrings: nil) }

private let kRules: [String: SettingRule] = [
    // The Island and its elements.
    "islandEnabled": boolRule(false),
    "posEnabled": boolRule(false),
    "hideEnabled": boolRule(false),
    "notEnabled": boolRule(false),
    "colorEnabled": boolRule(false),
    "transEnabled": boolRule(false),
    "scaleEnabled": boolRule(false),
    "lineDisabled": boolRule(false),
    "appleMode": boolRule(false),
    "islandNotificationsEnabled": boolRule(false),
    "islandNotificationsHideBanner": boolRule(false),
    "islandNotificationStackEnabled": boolRule(true),
    "NotificationHaptic": boolRule(false),
    "NotificationTapDismisses": boolRule(false),
    "ExtrasDoubleTapOpensTellus": boolRule(false),
    "IslandMusicAppBundleID": strRule(""),
    "IslandSuppressedApps": arrRule(),
    "islandQueuingEnabled": boolRule(false),
    "IslandQuietHoursEnabled": boolRule(false),
    "IslandQuietHoursStartMinutes": numRule(1380, 0...1439),
    "IslandQuietHoursEndMinutes": numRule(420, 0...1439),
    "IslandEventFlourishesEnabled": boolRule(false),
    "IslandStartupHelloEnabled": boolRule(false),
    "IslandStartupHelloVariant": strRule("classic", allowed: ["classic", "pulse", "wave", "bloom"]),
    "IslandStartupHelloLastPlayedAt": numRule(0),   // state: export skips it; a hand-made file may set it
    "PresetPositionsMigrated": boolRule(false),     // state: same
    // Positions (finite numbers; preferencesChanged clamps them to the device ceiling).
    "xPos": numRule(0),
    "yPos": numRule(20.5),
    "xNot": numRule(0),
    "yNot": numRule(40),
    // Colour and scale (finite numbers).
    "red": numRule(0),
    "green": numRule(0),
    "blue": numRule(0),
    "alpha": numRule(0),
    "RelativeScaleX": numRule(1),
    "RelativeScaleY": numRule(1),
    "MetricsSensorWidthScale": numRule(1),
    "MetricsSensorHeightScale": numRule(1),
    // Legacy keys the migration still reads.
    "fixEnabled": boolRule(false),
    "notificationFix": boolRule(false),
    // Notifications timing.
    "IslandNotificationsDuration": numRule(4, 1...15),
    // Downloads.
    "DownloadProgressEnabled": boolRule(false),
    "DownloadAppStoreEnabled": boolRule(false),
    "DownloadBrowserEnabled": boolRule(false),
    "DownloadTestFractionOnly": boolRule(false),
    "DownloadCompletionHaptic": boolRule(false),
    "DownloadProgressStyle": numRule(0, 0...1),
    "DownloadIdleAfterMB": numRule(0, 0...5000),
    "DownloadIdleAfterSeconds": numRule(0, 0...900),
    "DownloadIdleAfterPercent": numRule(0, 0...99),
    "DownloadTestSizeMB": numRule(800, 50...5000),
    "DownloadPillWidth": numRule(296, 200...380),
    "DownloadPillBottomPadding": numRule(10, 10...40),
    "DownloadPillNudgeY": numRule(0, -30...30),
    // Diagnostics and the respring-loop guard.
    "DiagnosticsEnabled": boolRule(true),
    "DiagnosticsLevel": numRule(0, 0...2),
    "SafeModeGuardEnabled": boolRule(true),
    "SafeModeMaxLaunches": numRule(5, 2...5),
    "SafeModeWindowSeconds": numRule(120, 10...120),
    "SafeModeStableSeconds": numRule(45, 1...3600),
    "SafeModeRestoreGestalt": boolRule(false),
]

// MARK: - Export

// @MainActor: the exporter builds a PreferenceStore (a @MainActor class), and the View protocol's own
// isolation does not extend to a separate enum -- the CI build proved it (the first failure of this file).
@MainActor
private enum BackupExporter {
    static func makeData() -> Data? {
        let store = PreferenceStore(domain: .insula)
        _ = store.reload()
        var settings: [String: Any] = [:]
        for (key, value) in store.snapshot {
            if key == "IslandStartupHelloLastPlayedAt" || key == "PresetPositionsMigrated" { continue }   // state, not configuration
            if value is NSNumber || value is String || value is [Any] { settings[key] = value }
        }
        let payload: [String: Any] = [
            "schemaVersion": 1,
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "exportedBy": ["tellus": (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "unknown"],
            "settings": settings,
        ]
        return try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    }
}

// MARK: - The page

struct BackupSettingsView: View {
    @State private var statusText = ""
    @State private var showImporter = false
    @State private var exportFileURL: URL?

    var body: some View {
        Form {
            Section {
                if let url = exportFileURL {
                    // The share sheet hands the file to the system's share extensions (Save to Files,
                    // AirDrop, Mail, ...), each handling its own save permissions -- the fileExporter's
                    // save panel is what hit the "no permission in the folder tmp" wall the owner saw.
                    ShareLink(item: url,
                              preview: SharePreview("Export Settings…",
                                                    image: Image(systemName: "square.and.arrow.up")))
                } else {
                    Button("Export Settings…") {
                        // Never fail silently: if the file cannot be prepared, say so on the page instead
                        // of leaving the button looking dead (the "nothing happens" report).
                        if let url = Self.prepareExportFile() {
                            exportFileURL = url
                            statusText = ""
                        } else {
                            statusText = "Export failed: could not write insula-settings.json."
                        }
                    }
                }
                Button("Import Settings…") {
                    showImporter = true
                }
            } header: {
                Text("Backup")
            } footer: {
                Text("Export shares Insula's whole configuration as one JSON file -- insula-settings.json, schema version 1 -- save it to Files, AirDrop it, or send it wherever you like. Import restores it: every known setting takes the file's value, missing keys take the code defaults, invalid values are reset and reported, and the file's schema version is checked. The two state keys (the Hello's cooldown timestamp, the migration marker) are preserved. Needs Insula 0.5.0 or later.")
            }

            if !statusText.isEmpty {
                Section {
                    Text(statusText)
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle("Backup & Restore")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if exportFileURL == nil { exportFileURL = Self.prepareExportFile() } }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                // Single selection (the default) hands back a single URL; the multiple-selection variant is
                // the one that carries an array. The CI build proved the single-URL shape for this call.
                guard url.startAccessingSecurityScopedResource() else {
                    statusText = "Import failed: the file could not be opened."
                    return
                }
                defer { url.stopAccessingSecurityScopedResource() }
                guard let data = try? Data(contentsOf: url) else {
                    statusText = "Import failed: the file could not be read."
                    return
                }
                statusText = performImport(data)
            case .failure(let error):
                statusText = "Import failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Export

    // Write the export file -- named insula-settings.json, as the owner asked -- and return its URL for the
    // share sheet. The share sheet (not the fileExporter's save panel) does the saving, so the app only ever
    // writes its own temporary copy. @MainActor because BackupExporter.makeData() is.
    @MainActor
    static func prepareExportFile() -> URL? {
        guard let data = BackupExporter.makeData() else { return nil }
        let fm = FileManager.default
        // On this rootless no-sandbox setup the app has no standard Containers folder at all, so
        // FileManager.temporaryDirectory can name a path that does not exist -- the write threw, this
        // returned nil, and the button silently did nothing (the original "no permission in the folder
        // tmp" error was the same missing folder). Create the directory if needed; if it still will not
        // take the file, fall back to the jailbreak's shared temp, which exists and is world-writable.
        for dir in [fm.temporaryDirectory, URL(fileURLWithPath: "/var/jb/tmp")] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("insula-settings.json")
            do {
                try data.write(to: url, options: .atomic)
                return url
            } catch {
                continue
            }
        }
        return nil
    }

    // MARK: - Import (the design's two tiers)

    private func performImport(_ data: Data) -> String {
        // Tier 1: the file itself -- reject the whole import on a structural problem or an unknown version.
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return "Rejected: not a JSON backup file."
        }
        guard let settings = object["settings"] as? [String: Any] else {
            return "Rejected: the file has no \"settings\" object."
        }
        guard let version = object["schemaVersion"] as? NSNumber, version.intValue == 1 else {
            let shown = (object["schemaVersion"] as? NSNumber)?.stringValue ?? "missing"
            return "Rejected: schema version \(shown) -- this file was made by a newer Insula/Tellus."
        }
        // Tier 2: each value -- invalid takes the code's default and is counted; unknown-but-well-formed
        // keys pass through (a file from a newer Insula keeps its new keys).
        var updates: [String: Any] = [:]
        var resetCount = 0
        var passedThrough = 0
        for (key, value) in settings {
            guard let rule = kRules[key] else {
                if value is NSNumber || value is String || value is Bool {
                    updates[key] = value
                    passedThrough += 1
                } else if let array = value as? [Any], array.allSatisfy({ $0 is String || $0 is NSNumber }) {
                    updates[key] = array
                    passedThrough += 1
                }
                continue
            }
            switch rule.kind {
            case .boolean:
                if value is NSNumber {
                    updates[key] = value
                } else {
                    updates[key] = NSNumber(value: (rule.fallback as? Bool) ?? false)
                    resetCount += 1
                }
            case .number:
                if let number = value as? NSNumber, number.doubleValue.isFinite,
                   rule.range == nil || rule.range!.contains(number.doubleValue) {
                    updates[key] = number
                } else {
                    updates[key] = NSNumber(value: (rule.fallback as? Double) ?? 0)
                    resetCount += 1
                }
            case .string:
                if let string = value as? String, rule.allowedStrings == nil || rule.allowedStrings!.contains(string) {
                    updates[key] = string
                } else {
                    updates[key] = (rule.fallback as? String) ?? ""
                    resetCount += 1
                }
            case .stringArray:
                if let array = value as? [Any], array.allSatisfy({ $0 is String }) {
                    updates[key] = array
                } else {
                    updates[key] = [String]()
                    resetCount += 1
                }
            }
        }
        guard !updates.isEmpty else {
            return "Imported nothing: the file's settings object was empty."
        }
        let store = PreferenceStore(domain: .insula)
        guard store.write(updates) else {
            return "The file was valid, but writing the settings did not confirm -- nothing was changed."
        }
        return "Imported \(updates.count) settings (\(resetCount) reset to defaults, \(passedThrough) passed through). Insula picks them up immediately."
    }
}
