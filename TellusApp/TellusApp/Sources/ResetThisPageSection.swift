import SwiftUI

// The "Reset This Page" card at the bottom of a Tellus settings page -- the parity half of the
// Insula Settings bundle's per-page reset (OITIBaseListController's oitiResetPageAsk: /
// oitiResetPage): a red destructive row, the same confirmation, and the same semantics. Every key
// the page owns goes back to its default; a key the Settings plists give no default (the typed
// position fields, the music-app choice, the double-tap switch) is removed, which is what "not
// set" means everywhere else. The Island page deliberately has no such card: like the Settings
// root page, its switches turn the Island and Apple Mode on and off, and its position reset
// already lives inline there.
struct ResetThisPageSection: View {
    let preferences: PreferenceStore
    let spec: [(key: String, defaultValue: Any?)]
    @State private var confirming = false

    var body: some View {
        Section {
            Button("Reset This Page", role: .destructive) { confirming = true }
                .confirmationDialog("Reset This Page", isPresented: $confirming, titleVisibility: .visible) {
                    Button("Reset", role: .destructive) { _ = preferences.resetPage(spec) }
                    Button("Cancel", role: .cancel) { }
                } message: {
                    Text("Every setting on this page goes back to its default, including the switches.")
                }
        }
    }
}
