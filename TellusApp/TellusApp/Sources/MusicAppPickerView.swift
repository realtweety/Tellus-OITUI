import SwiftUI
import UIKit

// Tellus > Insula > Extras > Music App (Island content architecture phase 4, DESIGN-Island-Content.md
// section 16): which app Insula opens when the AirPods prompt shows. Tellus is the only settings UI now
// (the Insula Settings page is being retired), so the picker that briefly lived in Settings lives here.
//
// It shows the curated three apps plus a None row, then every other installed app under a search bar so a
// sideloaded player -- the owner uses Muriel via TrollStore -- can be picked too. The choice is stored in
// IslandMusicAppBundleID in the .insula domain, the same key the Insula tweak reads.
struct MusicAppPickerView: View {
    @StateObject private var preferences = PreferenceStore(domain: .insula)
    @State private var installedApps: [TellusAppInfo] = []
    @State private var appIcons: [String: UIImage] = [:]   // bundle id -> icon, loaded on the main thread (UIKit)
    @State private var isLoadingApps = true
    @State private var searchText = ""
    @State private var selectedBundleID = ""

    // The curated apps, shown first. These bundle ids are the real ones; an app that is not installed
    // simply shows without an icon and is still tappable (harmless -- the prompt will not show for it).
    private struct CuratedApp: Identifiable {
        let bundleID: String
        let name: String
        var id: String { bundleID }
    }

    private let curatedApps: [CuratedApp] = [
        CuratedApp(bundleID: "com.apple.Music", name: "Apple Music"),
        CuratedApp(bundleID: "com.spotify.client", name: "Spotify"),
        CuratedApp(bundleID: "com.google.ios.youtubemusic", name: "YouTube Music"),
    ]

    private var curatedBundleIDs: Set<String> { Set(curatedApps.map { $0.bundleID }) }

    // Every installed app except the curated ones (those have their own section), narrowed by the search.
    private var visibleApps: [TellusAppInfo] {
        let needle = searchText.lowercased()
        let curated = curatedBundleIDs
        return installedApps.filter { app in
            if curated.contains(app.bundleIdentifier) { return false }
            if needle.isEmpty { return true }
            return app.displayName.lowercased().contains(needle)
                || app.bundleIdentifier.lowercased().contains(needle)
        }
    }

    var body: some View {
        List {
            Section("Music apps") {
                ForEach(curatedApps) { app in
                    selectionRow(title: app.name,
                                 icon: icon(forBundleID: app.bundleID),
                                 isSelected: selectedBundleID == app.bundleID) {
                        select(bundleID: app.bundleID)
                    }
                }
                selectionRow(title: "None", icon: nil, isSelected: selectedBundleID.isEmpty) {
                    select(bundleID: "")
                }
            }

            Section("All apps") {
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
                                     isSelected: selectedBundleID == app.bundleIdentifier) {
                            select(bundleID: app.bundleIdentifier)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Music App")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search apps")
        .onAppear {
            preferences.reload()
            selectedBundleID = preferences.string(forKey: "IslandMusicAppBundleID", default: "")
            loadAppsIfNeeded()
        }
    }

    // MARK: - Rows

    // A tappable row: an icon (or a placeholder so rows line up), the name, and a checkmark when chosen.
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

    private func icon(forBundleID bundleID: String) -> UIImage? {
        appIcons[bundleID]
    }

    // MARK: - Actions

    private func select(bundleID: String) {
        selectedBundleID = bundleID
        // An empty bundle id means "None"; the tweak treats a missing/empty value as "no app chosen".
        _ = preferences.write(["IslandMusicAppBundleID": bundleID])
    }

    // Enumerating every app can take a moment, so that runs off the main thread and the list shows a spinner
    // until it is ready. Icons are the exception: they come from UIKit, which is main-thread only, so they are
    // loaded on the main thread once the (system-app-filtered) list arrives. Every app in the list plus the
    // curated three get an icon -- Apple Music is a system app, so it is filtered out of `apps` but still needs
    // its icon for the curated row.
    private func loadAppsIfNeeded() {
        guard isLoadingApps else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let apps = TellusInstalledApps()
            DispatchQueue.main.async {
                var icons: [String: UIImage] = [:]
                for app in apps {
                    if let icon = TellusAppIcon(app.bundleIdentifier) {
                        icons[app.bundleIdentifier] = icon
                    }
                }
                for curated in curatedApps where icons[curated.bundleID] == nil {
                    if let icon = TellusAppIcon(curated.bundleID) {
                        icons[curated.bundleID] = icon
                    }
                }
                self.appIcons = icons
                self.installedApps = apps
                self.isLoadingApps = false
            }
        }
    }
}
