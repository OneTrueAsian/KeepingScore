import SwiftUI
/// Alternate setup screen using a Stepper for player count (2–8).
struct PlayerSetupView: View {
    @EnvironmentObject var gameManager: GameManager
    @State private var playerNames: [String] = Array(repeating: "", count: 8)
    @State private var playerCount: Int = 2
    @State private var showError = false
    @State private var errorMessage = ""
    var body: some View {
        VStack(spacing: 20) {
            Text("Skull King Players")
                .font(.title.bold())
            Stepper("Players: \(playerCount)", value: $playerCount, in: 2...8)
                .padding(.horizontal)
            Form {
                Section(header: Text("Names")) {
                    ForEach(0..<playerCount, id: \.self) { index in
                        TextField("Player \(index + 1)", text: $playerNames[index])
                            #if !os(macOS)
                            .textInputAutocapitalization(.words)
                            #endif
                    }
                }
            }
            Button("Start Game") {
                startGame()
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal)
        }
        .navigationTitle("Player Setup")
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .alert("Error", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }
    private func startGame() {
        let trimmed = playerNames
            .prefix(playerCount)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard trimmed.count >= 2 else {
            errorMessage = "Please enter at least two player names."
            showError = true
            return
        }
        gameManager.players = trimmed.map { Player(name: $0) }
        gameManager.currentRound = 1
        gameManager.isGameStarted = true
        // Left over if a tournament match was backed out of.
        gameManager.tournamentMatchContext = nil
        gameManager.isGameOver = false
    }
}
#Preview {
    NavigationStack {
        PlayerSetupView()
            .environmentObject(GameManager())
    }
}
