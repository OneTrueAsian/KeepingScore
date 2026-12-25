import Foundation

/// Bracket rules, kept free of UI and persistence.
///
/// Every format is "out after N losses". Single elimination is a fixed bracket. Double and
/// triple are drawn one round at a time: players with the same number of losses meet, and
/// once no two share a count, the two with the most losses meet. That produces the final,
/// so an undefeated finalist has to be beaten N times.
enum TournamentBracketEngine {

    // MARK: - Round 1

    /// Builds round 1. When the field isn't a power of two, the first seeds get a bye.
    static func firstRound(participantIds: [UUID]) -> [TournamentMatch] {
        var bracketSize = 1
        while bracketSize < participantIds.count { bracketSize *= 2 }
        let byeCount = bracketSize - participantIds.count

        var pairs: [(UUID, UUID?)] = participantIds.prefix(byeCount).map { ($0, nil) }
        for i in stride(from: byeCount, to: participantIds.count - 1, by: 2) {
            pairs.append((participantIds[i], participantIds[i + 1]))
        }

        return pairs.enumerated().map { index, pair in
            makeMatch(round: 1, number: index + 1, a: pair.0, b: pair.1)
        }
    }

    /// A match without a second player is a bye, so it is already won.
    static func makeMatch(round: Int, number: Int, a: UUID, b: UUID?) -> TournamentMatch {
        var match = TournamentMatch(roundNumber: round, matchNumber: number, playerAId: a, playerBId: b)
        if b == nil {
            match.status = .completed
            match.result = TournamentMatchResult(winnerParticipantId: a)
        }
        return match
    }

    // MARK: - Later rounds

    /// Once the latest round is complete, draws the next one or crowns the champion.
    static func advance(_ tournament: inout Tournament) {
        guard let currentRound = tournament.matches.map(\.roundNumber).max() else { return }
        let current = tournament.matches.filter { $0.roundNumber == currentRound }
        guard current.allSatisfy({ $0.status == .completed }) else { return }

        let pairs: [(UUID, UUID?)]
        let champion: UUID?

        if tournament.format == .singleElimination {
            let winners = current.compactMap(\.winnerParticipantId)
            champion = winners.first
            pairs = winners.count <= 1 ? [] : stride(from: 0, to: winners.count, by: 2).map {
                (winners[$0], $0 + 1 < winners.count ? winners[$0 + 1] : nil)
            }
        } else {
            let losses = losses(in: tournament.matches)
            let alive = seedOrder(of: tournament).filter { losses[$0, default: 0] < tournament.format.lossLimit }
            champion = alive.first
            pairs = alive.count <= 1 ? [] : draw(alive, losses: losses, history: tournament.matches, lastRound: current)
        }

        if pairs.isEmpty {
            tournament.winnerParticipantId = champion
            tournament.status = .completed
            return
        }

        for (index, pair) in pairs.enumerated() {
            tournament.matches.append(makeMatch(round: currentRound + 1, number: index + 1, a: pair.0, b: pair.1))
        }
    }

    /// Pairs players for one round of double or triple elimination.
    private static func draw(
        _ alive: [UUID],
        losses: [UUID: Int],
        history: [TournamentMatch],
        lastRound: [TournamentMatch]
    ) -> [(UUID, UUID?)] {
        let groups = Dictionary(grouping: alive) { losses[$0, default: 0] }
        let counts = groups.keys.sorted()

        // Nobody shares a loss count: the two weakest records play, the best one waits.
        guard groups.values.contains(where: { $0.count > 1 }) else {
            let playing = counts.suffix(2).compactMap { groups[$0]?.first }
            return [(playing[0], playing[1])]
        }

        let byes = history.filter { $0.playerBId == nil }.compactMap(\.playerAId)
        let justLost = Set(lastRound.compactMap(loser))
        var meetings: [Set<UUID>: Int] = [:]
        for match in history {
            if let a = match.playerAId, let b = match.playerBId { meetings[[a, b], default: 0] += 1 }
        }

        var pairs: [(UUID, UUID?)] = []
        for count in counts {
            var waiting = groups[count] ?? []
            guard waiting.count > 1 else { continue }

            var bye: UUID?
            if waiting.count % 2 == 1 {
                bye = waiting.enumerated().min { lhs, rhs in
                    let l = (byes.filter { $0 == lhs.element }.count, justLost.contains(lhs.element) ? 0 : 1, lhs.offset)
                    let r = (byes.filter { $0 == rhs.element }.count, justLost.contains(rhs.element) ? 0 : 1, rhs.offset)
                    return l < r
                }?.element
                waiting.removeAll { $0 == bye }
            }

            while waiting.count > 1 {
                let a = waiting.removeFirst()
                // The opponent met least often, to avoid rematches.
                let index = waiting.indices.min {
                    (meetings[[a, waiting[$0]], default: 0], $0) < (meetings[[a, waiting[$1]], default: 0], $1)
                }!
                pairs.append((a, waiting.remove(at: index)))
            }

            if let bye { pairs.append((bye, nil)) }
        }
        return pairs
    }

    // MARK: - Records

    /// The number shown for a match: its place among the round's played matches,
    /// so byes don't leave gaps.
    static func displayNumber(of match: TournamentMatch, in tournament: Tournament) -> Int {
        1 + tournament.matches.filter {
            $0.roundNumber == match.roundNumber && $0.playerBId != nil && $0.matchNumber < match.matchNumber
        }.count
    }

    static func loser(of match: TournamentMatch) -> UUID? {
        guard let a = match.playerAId, let b = match.playerBId, let winner = match.winnerParticipantId else { return nil }
        return winner == a ? b : a
    }

    /// Byes are not losses.
    static func losses(in matches: [TournamentMatch]) -> [UUID: Int] {
        matches.compactMap(loser).reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }

    /// Participants in the order they were drawn into round 1.
    private static func seedOrder(of tournament: Tournament) -> [UUID] {
        tournament.matches
            .filter { $0.roundNumber == 1 }
            .flatMap { [$0.playerAId, $0.playerBId].compactMap { $0 } }
    }

    /// Which part of a double or triple bracket a match belongs to, or nil for single elimination.
    static func stageName(of match: TournamentMatch, in tournament: Tournament) -> String? {
        guard tournament.format != .singleElimination,
              let a = match.playerAId, let b = match.playerBId else { return nil }

        let before = losses(in: tournament.matches.filter { $0.roundNumber < match.roundNumber })
        let alive = tournament.participants.filter { before[$0.id, default: 0] < tournament.format.lossLimit }
        let aLosses = before[a, default: 0]
        let bLosses = before[b, default: 0]

        // With two entrants the opening match is "Undefeated", not yet a final.
        if alive.count == 2 && match.roundNumber > 1 { return "Final" }
        guard aLosses == bLosses else { return "Playoff" }
        return recordName(losses: aLosses)
    }

    /// A player's record going into `round`.
    static func record(of participantId: UUID, before round: Int, in tournament: Tournament) -> String {
        recordName(losses: losses(in: tournament.matches.filter { $0.roundNumber < round })[participantId, default: 0])
    }

    private static func recordName(losses: Int) -> String {
        switch losses {
        case 0: return "Undefeated"
        case 1: return "One loss"
        default: return "Two losses"
        }
    }

    /// Players still in who have no match or bye in `round`.
    static func waitingPlayers(in round: Int, of tournament: Tournament) -> [TournamentParticipant] {
        guard tournament.format != .singleElimination else { return [] }
        let before = losses(in: tournament.matches.filter { $0.roundNumber < round })
        let playing = Set(tournament.matches
            .filter { $0.roundNumber == round }
            .flatMap { [$0.playerAId, $0.playerBId].compactMap { $0 } })
        return tournament.participants.filter {
            before[$0.id, default: 0] < tournament.format.lossLimit && !playing.contains($0.id)
        }
    }

    // MARK: - Editing results

    /// The tournament as it would be with this match's result replaced.
    static func replacingResult(
        in tournament: Tournament,
        matchId: UUID,
        winnerParticipantId: UUID,
        scores: [UUID: Int]?
    ) -> Tournament {
        var t = tournament
        guard let index = t.matches.firstIndex(where: { $0.id == matchId }) else { return t }

        let winnerChanged = t.matches[index].winnerParticipantId != winnerParticipantId
        t.matches[index].result = TournamentMatchResult(winnerParticipantId: winnerParticipantId)
        t.matches[index].status = .completed
        if let scores { t.matches[index].finalScoresByParticipantId = scores }
        if winnerChanged { redraw(after: t.matches[index].roundNumber, in: &t) }
        return t
    }

    /// True if changing this match's winner would throw away a later result.
    static func changingWinnerDiscardsResults(in tournament: Tournament, matchId: UUID, newWinnerId: UUID) -> Bool {
        guard let match = tournament.matches.first(where: { $0.id == matchId }),
              let oldWinner = match.winnerParticipantId,
              oldWinner != newWinnerId else { return false }

        let updated = replacingResult(in: tournament, matchId: matchId, winnerParticipantId: newWinnerId, scores: nil)
        let kept = Set(updated.matches.map(\.id))
        return tournament.matches.contains {
            $0.roundNumber > match.roundNumber
                && $0.status == .completed
                && $0.playerBId != nil
                && !kept.contains($0.id)
        }
    }

    /// Redraws every round after `round`, keeping results for pairings that didn't change.
    private static func redraw(after round: Int, in tournament: inout Tournament) {
        let previous = tournament.matches.filter { $0.roundNumber > round }
        tournament.matches.removeAll { $0.roundNumber > round }
        tournament.winnerParticipantId = nil
        tournament.status = .active

        while true {
            let count = tournament.matches.count
            advance(&tournament)
            guard tournament.matches.count > count else { return }

            for i in count..<tournament.matches.count {
                let new = tournament.matches[i]
                if var old = previous.first(where: {
                    $0.roundNumber == new.roundNumber
                        && Set([$0.playerAId, $0.playerBId]) == Set([new.playerAId, new.playerBId])
                }) {
                    old.matchNumber = new.matchNumber
                    tournament.matches[i] = old
                }
            }
        }
    }
}
