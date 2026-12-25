import SwiftUI

struct MonopolySetupView: View {
    @EnvironmentObject private var manager: MonopolyGameManager

    @State private var playerNames: [String] = ["", ""]
    @State private var playerTokens: [String] = ["🎩", "🚂"]
    @State private var startingCash: Int = 1500
    @State private var showGame = false
    @State private var showReplaceAlert = false
    @State private var tokenTarget: TokenTarget?

    /// Which row's token is being chosen. The sheet is built from this value, so it
    /// can't open for the wrong player.
    private struct TokenTarget: Identifiable {
        let id: Int
    }

    private let cashOptions = [1000, 1500, 2000, 2500, 3000]

    private func defaultPlayerName(for index: Int) -> String {
        "Player \(index + 1)"
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                MonopolyTheme.boardCream.ignoresSafeArea()

                VStack(spacing: 0) {
                    MonopolyHeaderView()

                    ScrollView {
                        VStack(spacing: 20) {
                            if manager.savedGameUnreadable {
                                Text("Your saved game couldn't be read, so it can't be resumed. A copy of the file was kept.")
                                    .font(.footnote)
                                    .foregroundColor(MonopolyTheme.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if hasSavedGame {
                                resumeSection
                            }
                            startingCashSection
                            playersSection
                            startButton
                        }
                        .padding(16)
                    }
                }
            }
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .navigationDestination(isPresented: $showGame) {
                MonopolyScoreboardView()
                    .navigationBarBackButtonHidden(true)
            }
            .alert("Replace saved game?", isPresented: $showReplaceAlert) {
                Button("Start New Game", role: .destructive) { startNewGame() }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("Starting a new game erases the saved one.")
            }
            .sheet(item: $tokenTarget) { target in
                TokenPickerSheet(takenTokens: Set(playerTokens.enumerated()
                    .filter { $0.offset != target.id }
                    .map(\.element)
                ), selectedToken: Binding(
                    get: { playerTokens.indices.contains(target.id) ? playerTokens[target.id] : "" },
                    set: { if playerTokens.indices.contains(target.id) { playerTokens[target.id] = $0 } }
                ))
            }
        }
    }

    // MARK: - Resume

    private var hasSavedGame: Bool {
        manager.isGameActive && !manager.players.isEmpty
    }

    private var resumeSection: some View {
        MonopolyCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Saved Game")
                    .font(.headline)
                    .foregroundColor(MonopolyTheme.textPrimary)

                Text(manager.players.filter { $0.hasLeft != true }.map { "\($0.token) \($0.name)  \($0.cash.asCurrency)" }.joined(separator: "\n"))
                    .font(.subheadline)
                    .foregroundColor(MonopolyTheme.textSecondary)

                Button {
                    showGame = true
                } label: {
                    Text("Resume Game")
                }
                .buttonStyle(MonopolyGreenButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
    }

    // MARK: - Starting Cash

    private var startingCashSection: some View {
        MonopolyCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Starting Cash")
                    .font(.headline)
                    .foregroundColor(MonopolyTheme.textPrimary)

                HStack(spacing: 8) {
                    ForEach(cashOptions, id: \.self) { amount in
                        Button {
                            startingCash = amount
                        } label: {
                            Text("$\(amount)")
                                .font(.caption.bold())
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .foregroundColor(startingCash == amount ? .white : MonopolyTheme.textPrimary)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(startingCash == amount ? MonopolyTheme.red : Color.gray.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
    }

    // MARK: - Players

    private var playersSection: some View {
        MonopolyCard {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Players")
                        .font(.headline)
                        .foregroundColor(MonopolyTheme.textPrimary)
                    Spacer()
                    if playerNames.count < 8 {
                        Button {
                            let nextToken = monopolyTokens.first {
                                !playerTokens.contains($0)
                            } ?? "⭐"
                            playerNames.append("")
                            playerTokens.append(nextToken)
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundColor(MonopolyTheme.green)
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Add player")
                    }
                }
                .padding(16)

                Divider()

                ForEach(playerNames.indices, id: \.self) { idx in
                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            Button {
                                tokenTarget = TokenTarget(id: idx)
                            } label: {
                                Text(playerTokens[idx])
                                    .font(.system(size: 24))
                                    .frame(width: 44, height: 44)
                                    .background(Color.gray.opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)

                            TextField(
                                "",
                                text: $playerNames[idx],
                                prompt: Text(defaultPlayerName(for: idx))
                                    .foregroundColor(MonopolyTheme.textSecondary)
                            )
                                .autocorrectionDisabled()
                                #if !os(macOS)
                                .textInputAutocapitalization(.words)
                                #endif
                                .font(.body)
                                .foregroundColor(MonopolyTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.25), lineWidth: 1))

                            if playerNames.count > 2 {
                                Button {
                                    playerNames.remove(at: idx)
                                    playerTokens.remove(at: idx)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundColor(MonopolyTheme.red)
                                        .font(.title3)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove player")
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if idx < playerNames.count - 1 {
                            Divider().padding(.leading, 76)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Start Button

    private var startButton: some View {
        Button {
            if hasSavedGame {
                showReplaceAlert = true
            } else {
                startNewGame()
            }
        } label: {
            Text("Start Game")
        }
        .buttonStyle(MonopolyGreenButtonStyle())
        .disabled(playerNames.count < 2)
        .padding(.bottom, 32)
    }

    private func startNewGame() {
        let newPlayers = zip(playerNames.indices, zip(playerNames, playerTokens)).map { index, pair in
            let (name, token) = pair
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return MonopolyPlayer(
                name: trimmedName.isEmpty ? defaultPlayerName(for: index) : trimmedName,
                token: token,
                cash: startingCash
            )
        }
        manager.startGame(players: newPlayers, startingCash: startingCash)
        showGame = true
    }
}

// MARK: - Token Picker Sheet

private struct TokenPickerSheet: View {
    /// Tokens the other players hold.
    let takenTokens: Set<String>
    @Binding var selectedToken: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                ForEach(monopolyTokens, id: \.self) { token in
                    Button {
                        selectedToken = token
                        dismiss()
                    } label: {
                        Text(token)
                            .font(.system(size: 44))
                            .frame(width: 80, height: 80)
                            .background(
                                selectedToken == token
                                    ? MonopolyTheme.red.opacity(0.15)
                                    : Color.gray.opacity(0.08)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(
                                        selectedToken == token ? MonopolyTheme.red : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(takenTokens.contains(token))
                    .opacity(takenTokens.contains(token) ? 0.25 : 1)
                    .accessibilityHint(takenTokens.contains(token) ? "Taken by another player" : "")
                }
            }
            .padding(24)
            .navigationTitle("Choose Token")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .scoreNavigationTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundColor(MonopolyTheme.red)
                }
            }
        }
        .presentationDetents([.medium])
    }
}


#Preview {
    MonopolySetupView()
        .environmentObject(MonopolyGameManager())
}
