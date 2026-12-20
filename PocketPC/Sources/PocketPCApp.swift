import SwiftUI

@main
struct PocketPCApp: App {
    @StateObject private var library = GameLibraryStore()
    @StateObject private var settingsStore = GlobalSettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .environmentObject(settingsStore)
                .preferredColorScheme(.dark)
        }
    }
}
