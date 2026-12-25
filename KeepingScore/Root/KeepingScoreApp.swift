import SwiftUI

/// App entry point.
///
/// Shared feature managers are created here once and injected into the root view
/// hierarchy so each game mode can access its own source of truth.
@main
struct KeepingScoreApp: App {
    @StateObject private var gameManager = GameManager()
    @StateObject private var tournamentStore = TournamentStore()
    @StateObject private var monopolyManager = MonopolyGameManager()

    @State private var showingNavyScreen = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameManager)
                .environmentObject(tournamentStore)
                .environmentObject(monopolyManager)
                // Screens use fixed light or navy colours, so the system setting is ignored.
                .onPreferenceChange(NavyScreenKey.self) { showingNavyScreen = $0 }
                .preferredColorScheme(showingNavyScreen ? .dark : .light)
                // The navy accent disappears on the navy screens' Back and Done buttons.
                .tint(showingNavyScreen ? SkullKingTheme.accentGold : Color.accentColor)
        }
    }
}
