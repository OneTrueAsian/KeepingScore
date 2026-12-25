import SwiftUI

/// ScoringView
/// Handles score input and running totals over a set (or indefinite) number of rounds.
struct ScoringView: View {
    // Input
    let players: [String]
    let totalRounds: Int   // -1 means indefinite rounds
    var tournamentContext: TournamentMatchContext? = nil

    @EnvironmentObject private var tournamentStore: TournamentStore

    // Score tracking
    @State private var scores: [String: Int] = [:]
    @State private var enteredPoints: [String: String] = [:]
    @State private var currentRound: Int = 1
    @State private var lastRoundSubmitted = false

    // Players who have left mid-game
    @State private var removedPlayers: Set<String> = []
    @State private var playerToRemove: String?
    @State private var showRemoveAlert = false

    // Editing existing scores
    @State private var isEditingScores = false
    @State private var updatedScores: [String: String] = [:]

    // Alerts
    @State private var showTieAlert = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    @State private var showLeaderboard = false
    @State private var showLeaveAlert = false
    @State private var showUnsubmittedAlert = false

    @Environment(\.hasRoomForPinnedFooter) private var pinsFooter
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isTyping: Bool

    private var activePlayers: [String] { players.filter { !removedPlayers.contains($0) } }
    private var onePlayerLeft: Bool { !removedPlayers.isEmpty && activePlayers.count == 1 }
    private var isFinished: Bool { lastRoundSubmitted && (totalRounds >= 0 || onePlayerLeft) }
    // A tournament match is always two players; leaving one would be a forfeit.
    private var canRemovePlayers: Bool {
        tournamentContext == nil && !isFinished && !isEditingScores && activePlayers.count > 1
    }
    private var isInfiniteRounds: Bool { totalRounds < 0 }
    private var hasTypedPoints: Bool { enteredPoints.values.contains { !$0.isEmpty } }
    // A finished tournament match still has to be recorded before it's safe to leave.
    private var hasProgressToLose: Bool {
        if isFinished { return tournamentContext != nil }
        return currentRound > 1 || lastRoundSubmitted || hasTypedPoints || scores.values.contains { $0 != 0 }
    }
    private var sortedPlayers: [(name: String, score: Int)] {
        activePlayers
            .map { ($0, scores[$0, default: 0]) }
            .sorted { lhs, rhs in
                if lhs.1 == rhs.1 {
                    return lhs.0.localizedCaseInsensitiveCompare(rhs.0) == .orderedAscending
                }
                return lhs.1 > rhs.1
            }
    }

    private var scoreboardOrder: [String] {
        activePlayers.sorted { scores[$0, default: 0] > scores[$1, default: 0] }
    }

    // The screen and its alerts are split so the compiler can type-check each part.
    private var screen: some View {
        ScrollView {
            VStack(spacing: 24) {

                // ROUND PILL
                HStack {
                    Text("Round")
                        .font(.headline)
                        .foregroundColor(.white)

                    Spacer()

                    Text(isInfiniteRounds ? "#\(currentRound)"
                                          : "#\(currentRound) of \(totalRounds)")
                        .font(.headline)
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(Color.scorePrimary)
                )

                // ENTER SCORES SECTION
                VStack(alignment: .leading, spacing: 8) {
                    Text("Enter scores for this round")
                        .font(.headline)
                        .foregroundColor(.scorePrimary)

                    VStack(spacing: 12) {
                        ForEach(activePlayers, id: \.self) { player in
                            entryRow(player)
                        }

                        if !pinsFooter {
                            roundButtons(sideBySide: false)
                        }
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color.scorePrimary)
                    )
                }

                // SCOREBOARD SECTION
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Scoreboard")
                            .font(.headline)
                            .foregroundColor(.scorePrimary)

                        Spacer()

                        Button(isEditingScores ? "Done Editing" : "Edit Scores") {
                            toggleScoreEditing()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.scoreSecondaryAction)
                    }

                    VStack(spacing: 12) {
                        ForEach(scoreboardOrder, id: \.self) { player in
                            scoreboardRow(player)
                        }
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Color.scorePrimary)
                    )
                }

                Spacer(minLength: 16)
            }
            .padding()
        }
        // Pinned, so a long list of players never hides them. Side by side to leave
        // room above the keyboard.
        .safeAreaInset(edge: .bottom) {
            if pinsFooter {
                roundButtons(sideBySide: true)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(Color.scoreBackground)
            }
        }
        .background(Color.scoreBackground.ignoresSafeArea())
        .navigationTitle("Simple Scoring")
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        #if !os(macOS)
        .toolbarBackground(Color.scoreBackground, for: .navigationBar)
        #endif
        #if !os(macOS)
        .toolbarBackground(.visible, for: .navigationBar)
        #endif
        .tint(.scorePrimary)
        // Our own Back button, so a game in progress isn't dropped by one tap.
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .scoreNavigationLeading) {
                Button {
                    if hasProgressToLose { showLeaveAlert = true } else { dismiss() }
                } label: {
                    Label("Back", systemImage: "chevron.backward")
                }
            }
        }
        .alert(tournamentContext == nil ? "Leave game?" : "Leave match?", isPresented: $showLeaveAlert) {
            Button("Leave", role: .destructive) { dismiss() }
            Button("Stay", role: .cancel) { }
        } message: {
            Text(tournamentContext == nil
                 ? "This game isn't saved. Leaving discards its scores."
                 : "This result hasn't been recorded. Leaving discards it.")
        }
        .alert("End without this round?", isPresented: $showUnsubmittedAlert) {
            Button("End Game", role: .destructive) {
                enteredPoints.removeAll()
                finishCurrentGame()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("The scores you've typed haven't been submitted and won't count.")
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { isTyping = false }
            }
        }
    }

    var body: some View {
        screen
        .onAppear {
            // Only fill in what's missing, so coming back doesn't zero a game.
            for player in activePlayers where scores[player] == nil {
                scores[player] = 0
            }
        }
        .alert("It's a Tie!", isPresented: $showTieAlert) {
            Button("OK") { }
        } message: {
            Text("Scores are equal. The board has been reset — play another round to determine the winner.")
        }
        .alert("Remove \(playerToRemove ?? "player")?", isPresented: $showRemoveAlert, presenting: playerToRemove) { player in
            Button("Remove", role: .destructive) { remove(player) }
            Button("Cancel", role: .cancel) { }
        } message: { player in
            Text(removeMessage(for: player))
        }
        .alert("Error", isPresented: $showErrorAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .sheet(isPresented: $showLeaderboard) {
            SimpleScoringLeaderboardView(
                players: sortedPlayers,
                isTournament: tournamentContext != nil,
                canPlayAgain: activePlayers.count > 1 || removedPlayers.isEmpty,
                onPlayAgain: resetGame,
                onEndGame: endGameFromLeaderboard,
                onRecordTournamentResult: recordTournamentResultIfNeeded
            )
        }
    }

    private func roundButtons(sideBySide: Bool) -> some View {
        let layout = sideBySide
            ? AnyLayout(HStackLayout(spacing: 12))
            : AnyLayout(VStackLayout(spacing: 12))

        return layout {
            Button {
                if isFinished { showLeaderboard = true } else { submitRound() }
            } label: {
                Text(isFinished ? "View Results" : "Submit Round")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .background(
                Capsule()
                    .fill(Color.scorePrimaryAction)
            )
            .foregroundColor(.scorePrimary)
            // Finishing the edit would otherwise overwrite this round.
            .disabled(isEditingScores)
            .opacity(isEditingScores ? 0.5 : 1)

            if isInfiniteRounds && !isFinished {
                Button(role: .destructive) {
                    if hasTypedPoints { showUnsubmittedAlert = true } else { finishCurrentGame() }
                } label: {
                    Text(tournamentContext == nil ? "End Game" : "End Match")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background(
                    Capsule()
                        .fill(Color.scoreDestructive)
                )
                .foregroundColor(.white)
                .disabled(isEditingScores)
                .opacity(isEditingScores ? 0.5 : 1)
            }
        }
    }

    private func entryRow(_ player: String) -> some View {
        HStack {
            Text(player)
                .foregroundColor(.white)

            Spacer()

            TextField("", text: Binding(
                get: { enteredPoints[player] ?? "" },
                set: { enteredPoints[player] = $0 }
            ), prompt: Text("0").foregroundColor(.white.opacity(0.7)))
            #if !os(macOS)
            .keyboardType(.numbersAndPunctuation) // scores can be negative
            #endif
            .focused($isTyping)
            .multilineTextAlignment(.trailing)
            .frame(width: 80)
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.black.opacity(0.6))
            )
            .foregroundColor(.white)

            if canRemovePlayers {
                Button {
                    playerToRemove = player
                    showRemoveAlert = true
                } label: {
                    Image(systemName: "person.fill.xmark")
                        .foregroundColor(.white.opacity(0.8))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(player) from game")
            }
        }
    }

    private func scoreboardRow(_ player: String) -> some View {
        HStack {
            Text(player)
                .foregroundColor(.white)

            Spacer()

            if isEditingScores {
                TextField("Score", text: Binding(
                    get: { updatedScores[player] ?? "\(scores[player, default: 0])" },
                    set: { updatedScores[player] = $0 }
                ))
                #if !os(macOS)
                .keyboardType(.numbersAndPunctuation)
                #endif
                .focused($isTyping)
                .multilineTextAlignment(.trailing)
                .frame(width: 80)
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.black.opacity(0.6))
                )
                .foregroundColor(.white)
            } else {
                Text("\(scores[player, default: 0])")
                    .monospacedDigit()
                    .foregroundColor(.white)
            }
        }
    }

    // MARK: - Actions

    private func submitRound() {
        var roundDelta: [String: Int] = [:]

        for player in activePlayers {
            let text = enteredPoints[player] ?? ""
            guard !text.isEmpty else {
                errorMessage = "Please enter a score for all players."
                showErrorAlert = true
                return
            }
            guard let value = Limits.number(text) else {
                errorMessage = Limits.problem(with: text)
                showErrorAlert = true
                return
            }
            roundDelta[player] = value
        }

        for (player, delta) in roundDelta {
            scores[player, default: 0] += delta
        }

        enteredPoints.removeAll()

        if isInfiniteRounds {
            currentRound += 1
        } else {
            if currentRound >= totalRounds {
                finishCurrentGame()
            } else {
                currentRound += 1
            }
        }
    }

    private func removeMessage(for player: String) -> String {
        let others = activePlayers.filter { $0 != player }
        if others.count == 1 {
            return "\(others[0]) is the only player left, so the game ends and \(others[0]) wins."
        }
        return "Their score is dropped and the game continues without them. This can't be undone."
    }

    private func remove(_ player: String) {
        isTyping = false
        removedPlayers.insert(player)
        scores[player] = nil
        enteredPoints[player] = nil
        updatedScores[player] = nil
        if activePlayers.count == 1 { finishCurrentGame() }
    }

    private func toggleScoreEditing() {
        if isEditingScores {
            var newScores: [String: Int] = [:]
            for player in activePlayers {
                let text = (updatedScores[player] ?? "\(scores[player, default: 0])")
                    .trimmingCharacters(in: .whitespaces)
                guard let value = Limits.number(text) else {
                    errorMessage = "\(player): \(Limits.problem(with: text))"
                    showErrorAlert = true
                    return
                }
                newScores[player] = value
            }
            scores = newScores
        } else {
            updatedScores = Dictionary(uniqueKeysWithValues: activePlayers.map {
                ($0, "\(scores[$0, default: 0])")
            })
        }
        isEditingScores.toggle()
    }

    private func finishCurrentGame() {
        lastRoundSubmitted = true
        showLeaderboard = true
    }

    private func resetGame() {
        scores = Dictionary(uniqueKeysWithValues: activePlayers.map { ($0, 0) })
        enteredPoints = [:]
        currentRound = 1
        lastRoundSubmitted = false
        showLeaderboard = false
        isEditingScores = false
        updatedScores = [:]
    }

    private func endGameFromLeaderboard() {
        showLeaderboard = false
        dismiss()
    }

    private func recordTournamentResultIfNeeded() {
        guard let context = tournamentContext else { return }

        let highScore = players.compactMap { scores[$0] }.max() ?? 0
        let tied = players.filter { scores[$0, default: 0] == highScore }

        if tied.count > 1 {
            showLeaderboard = false
            resetGame()
            showTieAlert = true
            return
        }

        guard let winnerName = tied.first,
              let winnerParticipantId = context.participantsByName[winnerName] else {
            return
        }

        let scoresByParticipantId = Dictionary(
            uniqueKeysWithValues: players.compactMap { name -> (UUID, Int)? in
                guard let pid = context.participantsByName[name] else { return nil }
                return (pid, scores[name, default: 0])
            }
        )

        tournamentStore.recordMatchResult(
            tournamentId: context.tournamentId,
            matchId: context.matchId,
            winnerParticipantId: winnerParticipantId,
            scores: scoresByParticipantId
        )

        // The bracket sees the result and pops back to itself.
        showLeaderboard = false
    }
}

private struct SimpleScoringLeaderboardView: View {
    let players: [(name: String, score: Int)]
    let isTournament: Bool
    let canPlayAgain: Bool
    let onPlayAgain: () -> Void
    let onEndGame: () -> Void
    let onRecordTournamentResult: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.hasRoomForPinnedFooter) private var pinsFooter

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Text("Leaderboard")
                            .font(.largeTitle.bold())
                            .foregroundColor(.scorePrimary)

                        Text("Final Scores")
                            .font(.headline)
                            .foregroundColor(.scorePrimary.opacity(0.75))
                    }

                    if let winner = players.first {
                        let winners = players.filter { $0.score == winner.score }
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label(winners.count > 1 ? "Tie" : "Winner", systemImage: "crown.fill")
                                    .font(.headline)
                                    .foregroundColor(.scorePrimaryAction)

                                Spacer()

                                Text("\(winner.score)")
                                    .font(.title2.bold())
                                    .foregroundColor(.white)
                                    .monospacedDigit()
                            }

                            Text(winners.map(\.name).joined(separator: " & "))
                                .font(.title2.weight(.semibold))
                                .foregroundColor(.white)
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(Color.scorePrimary)
                        )
                    }

                    VStack(spacing: 12) {
                        ForEach(Array(players.enumerated()), id: \.offset) { _, player in
                            HStack {
                                // Equal scores share a place.
                                Text("\(players.filter { $0.score > player.score }.count + 1).")
                                    .font(.headline)
                                    .foregroundColor(.white.opacity(0.8))
                                    .fixedSize()
                                    .frame(minWidth: 28, alignment: .leading)

                                Text(player.name)
                                    .font(.headline)
                                    .foregroundColor(.white)

                                Spacer()

                                Text("\(player.score)")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .monospacedDigit()
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Color.scorePrimary)
                            )
                        }
                    }

                    if !pinsFooter { actionButtons }
                }
                .padding()
            }
            // Pinned, so ending the game never needs a scroll. A short window or
            // large text has no room for that, so there they scroll with the scores.
            .safeAreaInset(edge: .bottom) {
                if pinsFooter {
                    actionButtons
                        .padding(.horizontal)
                        .padding(.vertical, 12)
                        .background(Color.scoreBackground)
                }
            }
            .background(Color.scoreBackground.ignoresSafeArea())
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .scoreNavigationTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            if !isTournament {
                if canPlayAgain {
                    Button {
                        dismiss()
                        onPlayAgain()
                    } label: {
                        Text("Play Again")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .background(
                        Capsule()
                            .fill(Color.scorePrimaryAction)
                    )
                    .foregroundColor(.scorePrimary)
                }

                Button {
                    dismiss()
                    onEndGame()
                } label: {
                    Text("End Game")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background(
                    Capsule()
                        .fill(Color.scoreDestructive)
                )
                .foregroundColor(.white)
            } else {
                Button {
                    dismiss()
                    onRecordTournamentResult()
                } label: {
                    Text("Record Match Result & Return")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .background(
                    Capsule()
                        .fill(Color.scorePrimaryAction)
                )
                .foregroundColor(.scorePrimary)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ScoringView(players: ["Yay"], totalRounds: 5)
    }
}
