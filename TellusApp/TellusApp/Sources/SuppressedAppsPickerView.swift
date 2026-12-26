import SwiftUI
import UIKit

// Tellus > Insula > Extras > Suppressed Apps (0.5.0 rule pair 2, DESIGN-Rule-Pairs.md): the apps whose
// notifications stay off the Island. Multi-select (unlike the music picker's radio choice): every tick writes
// the whole list to IslandSuppressedApps at once, so the change is live -- Insula reads the list at
// evaluation, no respring. System apps are included on purpose (TellusAllInstalledApps): the owner's noisy
// sources include Apple's own (HIPCharge, com.apple.powerui.smartcharging), and Messages & friends are
// legitimate suppressions too.
struct SuppressedAppsPickerView: View {
    @StateObject private var preferences = PreferenceStore(domain: .insula)
    @State private var installedApps: [TellusAppInfo] = []
    @State private var appIcons: [String: UIImage] = [:]   // bundle id -> icon, loaded on the main thread (UIKit)
    @State private var isLoadingApps = true
    @State private var searchText = ""
    @State private var suppressed: Set<String> = []

    // Every installed app narrowed by the search (name or bundle id), like the music picker.
    private var visibleApps: [TellusAppInfo] {
        let needle = searchText.lowercased()
        return installedApps.filter { app in
            if needle.isEmpty { return true }
            return app.displayName.lowercased().contains(needle)
                || app.bundleIdentifier.lowercased().contains(needle)
        }
    }

    var body: some View {
        List {
            Section {
                if isLoadingApps {
                    HStack {
                        Spacer()
                        ProgressView("Loading apps…")
                        Spacer()
                    }
                } else if visibleApps.isEmpty {
                    Text(searchText.isEmpty ? "No apps found." : "No matches.")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(visibleApps, id: \.bundleIdentifier) { app in
                        selectionRow(title: app.displayName,
                                     icon: appIcons[app.bundleIdentifier],
                                     isSelected: suppressed.contains(app.bundleIdentifier)) {
                            toggle(app.bundleIdentifier)
                        }
                    }
                }
            } header: {
                Text("Suppressed")
            } footer: {
                Text("Notifications from these apps never show on the Island; the stock banner behaves as usual. Changes take effect immediately. Needs the Queuing System on, and Insula 0.5.0 or later.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Suppressed Apps")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search apps")
        .onAppear {
            preferences.reload()
            suppressed = Set((preferences.snapshot["IslandSuppressedApps"] as? [String]) ?? [])
            loadAppsIfNeeded()
        }
    }

    // MARK: - Rows

    // The music picker's row pattern, duplicated deliberately: a small self-contained file beats refactoring
    // the proven picker for thirty lines.
    private func selectionRow(title: String, icon: UIImage?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                iconView(icon)
                Text(title)
                    .foregroundColor(.primary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundColor(.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func iconView(_ icon: UIImage?) -> some View {
        ZStack {
            if let icon = icon {
                Image(uiImage: icon).resizable()
            } else {
                RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.2))
            }
        }
        .frame(width: 29, height: 29)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - Actions

    private func toggle(_ bundleID: String) {
        if suppressed.contains(bundleID) {
            suppressed.remove(bundleID)
        } else {
            suppressed.insert(bundleID)
        }
        // The whole list is written at once, sorted for a stable diff. An empty list stores an empty array;
        // the tweak reads a missing key as "nothing suppressed" either way.
        _ = preferences.write(["IslandSuppressedApps": suppressed.sorted()])
    }

    // The music picker's loading pattern: enumeration off the main thread, icons on it (UIKit off the main
    // thread corrupts the heap -- it crashed the picker before).
    private func loadAppsIfNeeded() {
        guard isLoadingApps else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let apps = TellusAllInstalledApps()
            DispatchQueue.main.async {
                var icons: [String: UIImage] = [:]
                for app in apps {
                    if let icon = TellusAppIcon(app.bundleIdentifier) {
                        icons[app.bundleIdentifier] = icon
                    }
                }
                self.appIcons = icons
                self.installedApps = apps
                self.isLoadingApps = false
            }
        }
    }
}
