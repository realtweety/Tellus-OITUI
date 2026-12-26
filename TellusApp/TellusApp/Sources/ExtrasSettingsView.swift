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
                Toggle("Timer Yields to Notices", isOn: yieldTimerBinding)
                Toggle("Now Playing Yields to Notices", isOn: yieldNowPlayingBinding)
                Toggle("Hotspot Yields to Notices", isOn: yieldHotspotBinding)
            } header: {
                Text("Insula Queuing System")
            } footer: {
                Text("An opinionated queuing system for Apple's Dynamic Island events and Insula's Dynamic Island events. Turning this on or off needs a respring. The yield switches need Insula 0.5.0 or later, are on by default and take effect immediately: when an Insula notice comes up, the chosen Apple element is cleared from the Island for it -- the charging element already does this. Untick any element you would rather keep.")
            }

            ResetThisPageSection(preferences: preferences, spec: [
                ("islandQueuingEnabled", false),      // Root.plist default; the toggle's footer says a respring applies it
                ("ExtrasDoubleTapOpensTellus", nil),  // no plist default: removing is off, the code's default
                ("IslandMusicAppBundleID", nil),      // no plist default: removing is None (the picker's empty choice)
                ("islandYieldTimerEnabled", true),       // rule pair 1: on by default -- removing is on, the code's default
                ("islandYieldNowPlayingEnabled", true),  // rule pair 1
                ("islandYieldHotspotEnabled", true),     // rule pair 1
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

    // Rule pair 1 (DESIGN-Rule-Pairs.md): which Apple elements yield to Insula notices. On by default -- the
    // owner's 25 Dec call: part of the queuing system's package, like the charging yield (which has no toggle);
    // the switches here are per-element opt-outs. Live settings: the rules read them at evaluation, so no
    // respring is needed (unlike the queuing master switch).
    private var yieldTimerBinding: Binding<Bool> {
        Binding(
            get: { preferences.bool(forKey: "islandYieldTimerEnabled", default: true) },
            set: { _ = preferences.write(["islandYieldTimerEnabled": NSNumber(value: $0)]) }
        )
    }

    private var yieldNowPlayingBinding: Binding<Bool> {
        Binding(
            get: { preferences.bool(forKey: "islandYieldNowPlayingEnabled", default: true) },
            set: { _ = preferences.write(["islandYieldNowPlayingEnabled": NSNumber(value: $0)]) }
        )
    }

    private var yieldHotspotBinding: Binding<Bool> {
        Binding(
            get: { preferences.bool(forKey: "islandYieldHotspotEnabled", default: true) },
            set: { _ = preferences.write(["islandYieldHotspotEnabled": NSNumber(value: $0)]) }
        )
    }
}
