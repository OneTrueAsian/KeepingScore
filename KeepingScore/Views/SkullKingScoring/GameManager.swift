import SwiftUI

/// The two scoring systems in the Skull King rulebook.
enum SkullKingScoring: String, CaseIterable, Identifiable {
    case classic = "Classic"
    case rascal = "Rascal"

    var id: String { rawValue }

    var summary: String {
        switch self {
        case .classic: return "Make your bid to score; every trick off costs points."
        case .rascal: return "10 per card dealt: all if exact, half if off by one, nothing otherwise."
        }
    }
}

/// Source of truth for a Skull King session.
///
/// It owns the player list, current round, game-over state, and round scoring
/// calculation used by the Skull King views.
class GameManager: ObservableObject {
    @Published var players: [Player] = []
    @Published var currentRound: Int = 1
    @Published var maxRounds: Int = 10
    @Published var isGameStarted: Bool = false
    @Published var isGameOver: Bool = false
    @Published var scoring: SkullKingScoring = .classic
    /// Set when Skull King is launched from a tournament match. Cleared after result is recorded.
    var tournamentMatchContext: TournamentMatchContext? = nil {
        didSet { if tournamentMatchContext == nil { restoreNormalSettings() } }
    }
    /// The settings for normal games, held while a tournament match uses its own.
    private var normalSettings: (rounds: Int, scoring: SkullKingScoring)?

    func useMatchSettings(rounds: Int, scoring: SkullKingScoring) {
        if normalSettings == nil { normalSettings = (maxRounds, self.scoring) }
        maxRounds = rounds
        self.scoring = scoring
    }

    func restoreNormalSettings() {
        guard let normalSettings else { return }
        maxRounds = normalSettings.rounds
        scoring = normalSettings.scoring
        self.normalSettings = nil
    }

    /// Cards in each hand this round. The 70-card base deck limits big tables:
    /// with 8 players, rounds 9 and 10 are dealt 8 cards again.
    var cardsDealt: Int {
        if let held = heldHand, held.round == currentRound,
           Set(players.map(\.id)).isSubset(of: held.players) {
            return held.cards
        }
        return min(currentRound, 70 / max(players.count, 1))
    }
    /// The size of a hand that was already dealt when someone left.
    private var heldHand: (round: Int, cards: Int, players: Set<UUID>)?

    /// Calculates a player's score for a round.
    /// Classic: a zero bid is worth 10 per card dealt, won or lost, and bonus
    /// points only count when the bid is made.
    /// Rascal: cards dealt x 10 plus bonus, in full, half or not at all.
    func calculateScore(bid: Int, tricksWon: Int, bonus: Int) -> Int {
        if scoring == .rascal {
            let potential = 10 * cardsDealt + bonus
            switch abs(tricksWon - bid) {
            case 0: return potential
            case 1: return potential / 2
            default: return 0
            }
        }
        guard bid == tricksWon else {
            return bid == 0 ? -10 * cardsDealt : -10 * abs(tricksWon - bid)
        }
        return (bid == 0 ? 10 * cardsDealt : 20 * bid) + bonus
    }
    /// Reasons a round's numbers look wrong. These are warnings, not errors:
    /// the Kraken, White Whale, the two-player ghost and bigger decks can all
    /// make unusual numbers legitimate.
    func roundWarnings(bids: [Int], tricks: [Int]) -> [String] {
        let cards = cardsDealt
        var warnings: [String] = []
        for (index, bid) in bids.enumerated() where bid > cards && players.indices.contains(index) {
            warnings.append("\(players[index].name) bid \(bid), more than the \(cards) dealt.")
        }
        let total = tricks.reduce(0, +)
        if total > cards {
            warnings.append("Tricks add up to \(total), more than the \(cards) dealt.")
        } else if total < cards && players.count > 2 {
            // With two players, Graybeard's ghost takes tricks nobody records.
            warnings.append("Tricks add up to \(total) of \(cards). Fine if the Kraken or White Whale discarded a trick.")
        }
        return warnings
    }

    /// Applies scores for all players for the current round.
    func addRound(scores: [Int]) {
        guard scores.count == players.count else {
            print("⚠️ Mismatch: scores.count != players.count")
            return
        }
        for index in players.indices {
            players[index].totalScore += scores[index]
        }
        advanceRound()
    }
    private func advanceRound() {
        heldHand = nil
        if currentRound >= maxRounds {
            isGameOver = true
        } else {
            currentRound += 1
        }
    }

    /// Drops a player who has left. With one player remaining, the game is over.
    /// - Parameter midHand: this round's cards are already out, so their number stands.
    func removePlayer(id: UUID, midHand: Bool = false) {
        if midHand { heldHand = (currentRound, cardsDealt, Set(players.map(\.id))) }
        players.removeAll { $0.id == id }
        if players.count < 2 { isGameOver = true }
    }

    /// Resets scores and round state while keeping the same player roster.
    func resetGame() {
        DispatchQueue.main.async {
            for index in self.players.indices {
                self.players[index].totalScore = 0
            }
            self.currentRound = 1
            self.heldHand = nil
            self.isGameOver = false
        }
    }
}

