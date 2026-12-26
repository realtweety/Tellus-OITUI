import SwiftUI

// Tellus > Insula > Extras (0.4.1): the more playful switches. Everything here is off by default.
struct ExtrasSettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var preferences = PreferenceStore(domain: .insula)

    var body: some View {
        Form {
            AppleModeBanner()
            RecoveryStatusBanner()

            Section {
                Toggle("Double Tap Opens Tellus", isOn: doubleTapBinding)
            } footer: {
                Text("Double tap the Island while it is idle to open Tellus. It does nothing while Insula shows something, while the phone is locked, or in Apple Mode. It needs the Island to reach into the status bar at the top of the screen; if it sits lower (the stock position on a phone without an Island), move it up with Use Custom Position. Takes effect immediately. Needs Insula 0.4.1 or later; a moved or scaled Island needs 0.4.2 or later.")
            }

            Section {
                Toggle("Use the Queuing System", isOn: queuingBinding)
                NavigationLink {
                    MusicAppPickerView()
                } label: {
                    Label("Music App", systemImage: "music.note")
                }
                NavigationLink {
                    SuppressedAppsPickerView()
                } label: {
                    Label(suppressedCount > 0 ? "Suppressed Apps (\(suppressedCount))" : "Suppressed Apps",
                          systemImage: "bell.slash")
                }
            } header: {
                Text("Insula Queuing System")
            } footer: {
                Text("An opinionated queuing system for Apple's Dynamic Island events and Insula's Dynamic Island events. Turning this on or off needs a respring. With it on, Apple's charging, timer, now-playing and hotspot elements yield to Insula notices (Insula 0.5.0 or later): when a notice comes up, those elements are cleared from the Island for it. Apps chosen under Suppressed Apps keep their notifications off the Island (Insula 0.5.0 or later).")
            }

            ResetThisPageSection(preferences: preferences, spec: [
                ("islandQueuingEnabled", false),      // Root.plist default; the toggle's footer says a respring applies it
                ("ExtrasDoubleTapOpensTellus", nil),  // no plist default: removing is off, the code's default
                ("IslandMusicAppBundleID", nil),      // no plist default: removing is None (the picker's empty choice)
                ("IslandSuppressedApps", nil),         // rule pair 2: removing is an empty list -- nothing suppressed
            ])
        }
        .navigationTitle("Extras")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { preferences.reload() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { preferences.reload() }
        }
    }

    private var doubleTapBinding: Binding<Bool> {
        Binding(
            get: { preferences.bool(forKey: "ExtrasDoubleTapOpensTellus", default: false) },
            set: { _ = preferences.write(["ExtrasDoubleTapOpensTellus": NSNumber(value: $0)]) }
        )
    }

    private var queuingBinding: Binding<Bool> {
        Binding(
            get: { preferences.bool(forKey: "islandQueuingEnabled", default: false) },
            set: { _ = preferences.write(["islandQueuingEnabled": NSNumber(value: $0)]) }
        )
    }

    // Rule pair 2 (DESIGN-Rule-Pairs.md): the row shows the count so the list's size is visible at a glance.
    private var suppressedCount: Int {
        (preferences.snapshot["IslandSuppressedApps"] as? [String])?.count ?? 0
    }
}
