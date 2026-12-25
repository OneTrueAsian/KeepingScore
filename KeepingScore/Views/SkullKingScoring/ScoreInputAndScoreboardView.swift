import SwiftUI
#if canImport(UIKit)
import UIKit

// MARK: - Keyboard dismiss helper
extension UIApplication {
    func endEditing() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
#endif

/// Skull King scoring screen:
/// - Enter bid / tricks / bonus per player per round
/// - Submit round (uses GameManager.calculateScore + GameManager.addRound)
/// - Inline "Edit Scores" directly in the scoreboard (Save / Cancel)
/// - Tap outside any field OR tap "Done" to dismiss the number pad
struct ScoreInputAndScoreboardView: View {
    @EnvironmentObject var gameManager: GameManager
    @Environment(\.dismiss) private var dismiss
    @State private var showLeaveAlert = false
    @State private var playerToRemove: Player?
    @State private var showRemoveAlert = false

    // Round entry inputs
    @State private var bids: [String] = []
    @State private var tricks: [String] = []
    @State private var bonuses: [String] = []

    // Alerts / navigation
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var showWarningAlert = false
    @State private var warningMessage = ""
    @State private var navigateToLeaderboard = false

    // Inline scoreboard edit mode
    @State private var isEditingScoreboard = false
    @State private var editedTotals: [UUID: String] = [:]
    @Environment(\.dynamicTypeSize) private var typeSize

    // Focus (used to dismiss keyboard reliably)
    @FocusState private var focusedField: Field?
    private enum Field: Hashable {
        case bid(Int)
        case tricks(Int)
        case bonus(Int)
        case scoreboard(UUID)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                headerSection
                roundPill
                roundInputCard
                scoreboardCard
                Spacer(minLength: 18)
            }
            .padding()
            .frame(maxWidth: 650)
            .frame(maxWidth: .infinity)
        }
        // ✅ Swipe/tap dismissal behavior
        .scrollDismissesKeyboard(.interactively)
        .contentShape(Rectangle())
        .onTapGesture {
            focusedField = nil
            #if canImport(UIKit)
            UIApplication.shared.endEditing()
            #endif
        }
        .background(SkullKingTheme.backgroundGradient.ignoresSafeArea())
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .skullKingAppearance()
        // Our own Back button, so a game in progress isn't dropped by one tap.
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .scoreNavigationLeading) {
                Button {
                    if hasProgressToLose { showLeaveAlert = true } else { dismiss() }
                } label: {
                    Label("Back", systemImage: "chevron.backward")
                }
                .tint(SkullKingTheme.accentGold)
            }
        }
        .alert("Leave game?", isPresented: $showLeaveAlert) {
            Button("Leave", role: .destructive) { dismiss() }
            Button("Stay", role: .cancel) { }
        } message: {
            Text("This game isn't saved. Leaving discards its scores.")
        }
        .alert("Remove \(playerToRemove?.name ?? "player")?", isPresented: $showRemoveAlert, presenting: playerToRemove) { player in
            Button("Remove", role: .destructive) { remove(player) }
            Button("Cancel", role: .cancel) { }
        } message: { player in
            Text(removeMessage(for: player))
        }
        .onAppear(perform: initializeArraysIfNeeded)
        .onChange(of: gameManager.players.count) { _, _ in
            initializeArraysIfNeeded()
        }
        .alert("Error", isPresented: $showErrorAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .alert("Check this round", isPresented: $showWarningAlert) {
            Button("Submit Anyway") { applyRound() }
            Button("Go Back", role: .cancel) { }
        } message: {
            Text(warningMessage)
        }
        .navigationDestination(isPresented: $navigateToLeaderboard) {
            LeaderboardView().environmentObject(gameManager)
        }
        // ✅ "Done" button above number pad
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                    #if canImport(UIKit)
                    UIApplication.shared.endEditing()
                    #endif
                }
                .tint(SkullKingTheme.accentGold)
            }
        }
    }

    private var hasProgressToLose: Bool {
        // A finished tournament match still has to be recorded before it's safe to leave.
        if gameManager.isGameOver { return gameManager.tournamentMatchContext != nil }
        return gameManager.currentRound > 1 || hasTypedThisRound
    }

    private var hasTypedThisRound: Bool {
        (bids + tricks + bonuses).contains { !$0.isEmpty }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "flag.checkered.2.crossed")
                    .foregroundColor(SkullKingTheme.accentGold)
                    .font(.title3)

                Text("Round Scoring")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(SkullKingTheme.textPrimary)
            }

            Text("Enter bids, tricks, and bonuses for each player. \(gameManager.scoring.rawValue) scoring.")
                .font(.subheadline)
                .foregroundColor(SkullKingTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }

    // MARK: - Round pill

    private var roundPill: some View {
        HStack {
            Text("Round \(gameManager.currentRound)")
                .font(.headline)
                .foregroundColor(SkullKingTheme.textPrimary)

            Spacer()

            // Big tables can't be dealt a card per round number.
            Text(gameManager.cardsDealt == gameManager.currentRound
                 ? "of \(gameManager.maxRounds)"
                 : "of \(gameManager.maxRounds) · \(gameManager.cardsDealt) cards")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(SkullKingTheme.textSecondary)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.10), lineWidth: 1)
                )
        )
    }

    // MARK: - Round input card

    private var roundInputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Round Input")
                    .font(.headline)
                    .foregroundColor(SkullKingTheme.textPrimary)

                Spacer()

                // Every field is labelled, so large text can do without the legend.
                if !typeSize.isAccessibilitySize {
                    HStack(spacing: 10) {
                        legendDot("Bid")
                        legendDot("Tricks")
                        legendDot("Bonus")
                    }
                    .font(.caption)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(SkullKingTheme.textSecondary)
                }
            }

            Divider().overlay(SkullKingTheme.divider)

            VStack(spacing: 12) {
                ForEach(Array(gameManager.players.enumerated()), id: \.element.id) { i, player in
                    playerInputRow(index: i, player: player)

                    if i != gameManager.players.indices.last {
                        Divider().overlay(SkullKingTheme.divider)
                    }
                }
            }

            // Coming back from the final scores must not allow another round.
            Button {
                if gameManager.isGameOver { navigateToLeaderboard = true } else { submitScores() }
            } label: {
                Text(gameManager.isGameOver ? "View Results" : "Submit Round")
            }
            .buttonStyle(SkullKingPrimaryButtonStyle())
            .padding(.top, 4)
            // Saving the edit would otherwise overwrite this round.
            .disabled(isEditingScoreboard)
            .opacity(isEditingScoreboard ? 0.5 : 1)
        }
        .padding(18)
        .background(SkullKingTheme.cardBackground(isWinner: false))
    }

    private func playerInputRow(index: Int, player: Player) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(player.name)
                    .font(.headline)
                    .foregroundColor(SkullKingTheme.textPrimary)

                Spacer()

                Text("\(player.totalScore)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(SkullKingTheme.textSecondary)
                    .monospacedDigit()

                if canRemovePlayers {
                    Button {
                        playerToRemove = player
                        showRemoveAlert = true
                    } label: {
                        Image(systemName: "person.fill.xmark")
                            .foregroundColor(SkullKingTheme.textSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Remove \(player.name) from game")
                }
            }

            HStack(spacing: 10) {
                smallNumberField(
                    title: "Bid",
                    placeholder: "–",
                    text: binding(for: $bids, index: index),
                    focused: .bid(index)
                )

                smallNumberField(
                    title: "Tricks",
                    placeholder: "–",
                    text: binding(for: $tricks, index: index),
                    focused: .tricks(index)
                )

                smallNumberField(
                    title: "Bonus",
                    placeholder: "0",
                    text: binding(for: $bonuses, index: index),
                    focused: .bonus(index)
                )
            }
        }
    }

    // MARK: - Scoreboard card (INLINE EDITING)

    private var scoreboardCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Scoreboard")
                    .font(.headline)
                    .foregroundColor(SkullKingTheme.textPrimary)

                Spacer()

                if isEditingScoreboard {
                    Button("Cancel") { cancelScoreboardEdit() }
                        .foregroundColor(SkullKingTheme.textSecondary)

                    Button("Save") { saveScoreboardEdit() }
                        .foregroundColor(SkullKingTheme.accentGold)
                        .font(.headline)
                } else {
                    Button("Edit Scores") { beginScoreboardEdit() }
                        .foregroundColor(SkullKingTheme.accentGold)
                        .font(.subheadline.weight(.semibold))
                }
            }

            Divider().overlay(SkullKingTheme.divider)

            VStack(spacing: 10) {
                ForEach(Array(sortedPlayers.enumerated()), id: \.element.id) { (rank, player) in
                    HStack(spacing: 12) {
                        Text("\(gameManager.players.filter { $0.totalScore > player.totalScore }.count + 1).")
                            .font(.headline)
                            .foregroundColor(SkullKingTheme.textSecondary)
                            .fixedSize()
                            .frame(minWidth: 28, alignment: .leading)

                        Text(player.name)
                            .font(.headline)
                            .foregroundColor(SkullKingTheme.textPrimary)

                        Spacer()

                        if isEditingScoreboard {
                            TextField(
                                "0",
                                text: Binding(
                                    get: { editedTotals[player.id] ?? "\(player.totalScore)" },
                                    set: { editedTotals[player.id] = $0 }
                                )
                            )
                            #if !os(macOS)
                            .keyboardType(.numbersAndPunctuation) // totals can be negative
                            #endif
                            .multilineTextAlignment(.trailing)
                            .foregroundColor(SkullKingTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(width: 110)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.white.opacity(0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.white.opacity(0.10), lineWidth: 1)
                            )
                            .focused($focusedField, equals: .scoreboard(player.id)) // ✅ enables outside-tap dismiss
                        } else {
                            Text("\(player.totalScore)")
                                .font(.headline)
                                .foregroundColor(player.totalScore == gameManager.players.map(\.totalScore).max() ? SkullKingTheme.accentGold : SkullKingTheme.textPrimary)
                                .monospacedDigit()
                        }
                    }

                    if rank != sortedPlayers.indices.last {
                        Divider().overlay(SkullKingTheme.divider)
                    }
                }
            }
        }
        .padding(18)
        .background(SkullKingTheme.cardBackground(isWinner: false))
    }

    private var sortedPlayers: [Player] {
        gameManager.players.sorted { $0.totalScore > $1.totalScore }
    }

    // MARK: - Scoreboard edit helpers

    private func beginScoreboardEdit() {
        isEditingScoreboard = true
        editedTotals = Dictionary(uniqueKeysWithValues: gameManager.players.map { ($0.id, "\($0.totalScore)") })
    }

    private func cancelScoreboardEdit() {
        // Nothing is written until Save, so there is nothing to put back.
        isEditingScoreboard = false
        focusedField = nil
        #if canImport(UIKit)
        UIApplication.shared.endEditing()
        #endif
    }

    private func saveScoreboardEdit() {
        var totals: [Int] = []
        for player in gameManager.players {
            let raw = (editedTotals[player.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let total = Limits.number(raw) else {
                errorMessage = "\(player.name): \(Limits.problem(with: raw))"
                showErrorAlert = true
                return
            }
            totals.append(total)
        }
        for i in gameManager.players.indices {
            gameManager.players[i].totalScore = totals[i]
        }
        isEditingScoreboard = false
        focusedField = nil
        #if canImport(UIKit)
        UIApplication.shared.endEditing()
        #endif
    }

    // MARK: - UI helpers

    private func legendDot(_ text: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Color.white.opacity(0.22))
                .frame(width: 6, height: 6)
            Text(text)
        }
    }

    private func smallNumberField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        focused: Field
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(SkullKingTheme.textSecondary)

            ZStack(alignment: .leading) {
                if text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(placeholder)
                        .foregroundColor(SkullKingTheme.textSecondary.opacity(0.8))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                }

                TextField("", text: text)
                    #if !os(macOS)
                    .keyboardType(.numberPad)
                    #endif
                    .foregroundColor(SkullKingTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .focused($focusedField, equals: focused) // ✅ enables outside-tap dismiss
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(focusedField == focused ? 0.10 : 0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        focusedField == focused
                        ? SkullKingTheme.accentGold.opacity(0.35)
                        : Color.white.opacity(0.10),
                        lineWidth: 1
                    )
            )
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Player leaving

    // A tournament match is always two players; leaving one would be a forfeit.
    private var canRemovePlayers: Bool {
        gameManager.tournamentMatchContext == nil && !gameManager.isGameOver && !isEditingScoreboard
    }

    private func removeMessage(for player: Player) -> String {
        let others = gameManager.players.filter { $0.id != player.id }
        if others.count == 1 {
            return "\(others[0].name) is the only player left, so the game ends and \(others[0].name) wins."
        }
        return "Their score is dropped and the game continues without them. This can't be undone."
    }

    private func remove(_ player: Player) {
        guard let index = gameManager.players.firstIndex(where: { $0.id == player.id }) else { return }
        focusedField = nil
        #if canImport(UIKit)
        UIApplication.shared.endEditing()
        #endif
        initializeArraysIfNeeded()
        // Anything typed means the cards are out, including the leaver's numbers.
        let midHand = hasTypedThisRound
        // Trim the inputs first so everyone else keeps what they have typed.
        bids.remove(at: index)
        tricks.remove(at: index)
        bonuses.remove(at: index)
        gameManager.removePlayer(id: player.id, midHand: midHand)
        if gameManager.isGameOver { navigateToLeaderboard = true }
    }

    // MARK: - Data helpers

    private func initializeArraysIfNeeded() {
        let count = gameManager.players.count
        if bids.count != count {
            bids = Array(repeating: "", count: count)
            tricks = Array(repeating: "", count: count)
            bonuses = Array(repeating: "", count: count)
        }
    }

    private func binding(for array: Binding<[String]>, index: Int) -> Binding<String> {
        Binding(
            get: {
                guard array.wrappedValue.indices.contains(index) else { return "" }
                return array.wrappedValue[index]
            },
            set: { newValue in
                if array.wrappedValue.indices.contains(index) {
                    array.wrappedValue[index] = newValue
                }
            }
        )
    }

    // MARK: - Submit round

    private func number(_ text: String) -> Int? {
        guard let value = Limits.number(text), value >= 0 else { return nil }
        return value
    }

    /// Blocks missing numbers, asks about unlikely ones, otherwise scores the round.
    private func submitScores() {
        initializeArraysIfNeeded()

        var enteredBids: [Int] = []
        var enteredTricks: [Int] = []
        for (i, player) in gameManager.players.enumerated() {
            guard let bid = number(bids[i]), let won = number(tricks[i]) else {
                let field = number(bids[i]) == nil ? "bid" : "tricks"
                let text = number(bids[i]) == nil ? bids[i] : tricks[i]
                errorMessage = Limits.problem(with: text) == "That number is too large."
                    ? "\(player.name)'s \(field) is too large."
                    : "Enter \(player.name)'s \(field). Type 0 for none."
                showErrorAlert = true
                return
            }
            let bonus = bonuses[i].trimmingCharacters(in: .whitespaces)
            guard bonus.isEmpty || number(bonus) != nil else {
                errorMessage = "\(player.name)'s bonus must be a whole number, 0 or more."
                showErrorAlert = true
                return
            }
            enteredBids.append(bid)
            enteredTricks.append(won)
        }

        let warnings = gameManager.roundWarnings(bids: enteredBids, tricks: enteredTricks)
        guard warnings.isEmpty else {
            warningMessage = warnings.joined(separator: "\n")
            showWarningAlert = true
            return
        }
        applyRound()
    }

    private func applyRound() {
        let roundScores = gameManager.players.indices.map { i in
            gameManager.calculateScore(
                bid: number(bids[i]) ?? 0,
                tricksWon: number(tricks[i]) ?? 0,
                bonus: number(bonuses[i]) ?? 0
            )
        }

        gameManager.addRound(scores: roundScores)

        // reset for next round
        bids = Array(repeating: "", count: gameManager.players.count)
        tricks = Array(repeating: "", count: gameManager.players.count)
        bonuses = Array(repeating: "", count: gameManager.players.count)

        #if canImport(UIKit)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        #endif

        // dismiss keyboard after submitting
        focusedField = nil
        #if canImport(UIKit)
        UIApplication.shared.endEditing()
        #endif

        if gameManager.isGameOver {
            navigateToLeaderboard = true
        }
    }
}
