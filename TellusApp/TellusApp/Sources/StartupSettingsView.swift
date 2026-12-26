import SwiftUI

struct StartupSettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var preferences = PreferenceStore(domain: .insula)

    var body: some View {
        Form {
            AppleModeBanner()
            RecoveryStatusBanner()

            Section {
                Toggle("Enable Hello Animation", isOn: boolBinding)
                Picker("Animation", selection: variantBinding) {
                    Text("Classic (the clip)").tag("classic")
                    Text("Pulse").tag("pulse")
                    Text("Wave").tag("wave")
                    Text("Bloom").tag("bloom")
                }
            } footer: {
                Text("Plays a Hello animation after a respring, once the phone is unlocked. It plays at most once every five minutes. Turning it on requires a respring; turning it off takes effect immediately. The animation choice (Insula 0.5.0 or later) takes effect immediately: Classic is the original clip; Pulse, Wave and Bloom are drawn by Insula itself.")
            }

            ResetThisPageSection(preferences: preferences, spec: [
                ("IslandStartupHelloEnabled", false),
                ("IslandStartupHelloVariant", nil),   // 0.5.0 feature 4: removing is Classic, the code's default
            ])
        }
        .navigationTitle("Startup Animation")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { preferences.reload() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { preferences.reload() }
        }
    }

    private var boolBinding: Binding<Bool> {
        Binding(
            get: { preferences.bool(forKey: "IslandStartupHelloEnabled", default: false) },
            set: { _ = preferences.write(["IslandStartupHelloEnabled": NSNumber(value: $0)]) }
        )
    }

    // 0.5.0 feature 4 (DESIGN-Startup-Variants.md): the Hello's animation variant. Live -- the tweak reads
    // the key at every presentation, so no respring is needed for the choice (the enable toggle still is).
    private var variantBinding: Binding<String> {
        Binding(
            get: { preferences.string(forKey: "IslandStartupHelloVariant", default: "classic") },
            set: { _ = preferences.write(["IslandStartupHelloVariant": $0]) }
        )
    }
}
