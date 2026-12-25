import Foundation
import SwiftUI

/// Central source of truth for tournament data and bracket progression.
///
/// This store handles persistence, tournament creation, bracket generation, and
/// match result recording for the tournament feature.
@MainActor
final class TournamentStore: ObservableObject {
    @Published private(set) var tournaments: [Tournament] = []
    /// Set to the matchId when a result is recorded. Views observe this to auto-navigate back.
    @Published var completedMatchId: UUID? = nil
    /// Set to the matchId when a tie is detected. Match stays pending; views navigate back so user can re-score.
    @Published var tieMatchId: UUID? = nil

    private let fileURL: URL

    /// Where versions before double and triple elimination kept tournaments. They
    /// can't read the new formats and would save over them, so they get their own file.
    private let legacyFileURL: URL?

    init(filename: String = "tournaments-v2.json") {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.fileURL = docs.appendingPathComponent(filename)
        self.legacyFileURL = filename == "tournaments-v2.json" ? docs.appendingPathComponent("tournaments.json") : nil
        load()
    }

    // MARK: - Read

    func tournament(id: UUID) -> Tournament? {
        tournaments.first(where: { $0.id == id })
    }

    // MARK: - Create (existing signature kept)

    func createTournament(
        name: String,
        format: TournamentFormat,
        expectedParticipantCount: Int
    ) -> Tournament {
        let safeName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = safeName.isEmpty ? "Tournament \(formattedDate(Date()))" : safeName

        let t = Tournament(
            name: displayName,
            status: .draft,
            format: format,
            randomizeSeeding: true,
            participants: [],
            matches: [],
            winnerParticipantId: nil,
            expectedParticipantCount: expectedParticipantCount
        )

        insertDraft(t)
        return t
    }

    // MARK: - Create (compat overload)

    func createTournament(
        name: String?,
        format: TournamentFormat,
        randomizeSeeding: Bool,
        expectedParticipantCount: Int?
    ) -> Tournament {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = trimmed.isEmpty ? "Tournament \(formattedDate(Date()))" : trimmed

        let t = Tournament(
            name: displayName,
            status: .draft,
            format: format,
            randomizeSeeding: randomizeSeeding,
            participants: [],
            matches: [],
            winnerParticipantId: nil,
            expectedParticipantCount: expectedParticipantCount ?? 0
        )

        insertDraft(t)
        return t
    }

    /// Takes the place of a draft nobody was added to, so going back to setup
    /// and continuing again doesn't pile up empty ones.
    private func insertDraft(_ tournament: Tournament) {
        if let empty = tournaments.firstIndex(where: { $0.status == .draft && $0.participants.isEmpty }) {
            tournaments.remove(at: empty)
        }
        tournaments.insert(tournament, at: 0)
        save()
    }

    // MARK: - Update

    func updateTournament(_ updated: Tournament) {
        guard let idx = tournaments.firstIndex(where: { $0.id == updated.id }) else { return }
        tournaments[idx] = updated
        save()
    }

    func deleteTournament(id: UUID) {
        tournaments.removeAll { $0.id == id }
        save()
    }

    func deleteAll() {
        tournaments.removeAll()
        save()
    }

    // MARK: - Subtask 1 support (compile-only + persistence)
    /// Stores gameType + scoringSessionId on a match and persists immediately.
    /// Returns the scoringSessionId used for this match.
    func setScoringContext(
        tournamentId: UUID,
        matchId: UUID,
        gameType: TournamentGameType
    ) -> UUID? {
        guard let tIndex = tournaments.firstIndex(where: { $0.id == tournamentId }) else { return nil }
        var t = tournaments[tIndex]

        guard let mIndex = t.matches.firstIndex(where: { $0.id == matchId }) else { return nil }

        var match = t.matches[mIndex]
        match.gameType = gameType

        // Create session id if it doesn't exist yet (future-proof for re-score later)
        if match.scoringSessionId == nil {
            match.scoringSessionId = UUID()
        }

        t.matches[mIndex] = match
        t.lastGameType = gameType
        tournaments[tIndex] = t
        save()

        return match.scoringSessionId
    }

    // MARK: - Record Match Result

    /// Records a result and signals auto-navigation back to the bracket.
    func recordMatchResult(
        tournamentId: UUID,
        matchId: UUID,
        winnerParticipantId: UUID,
        scores: [UUID: Int]? = nil
    ) {
        guard let tIdx = tournaments.firstIndex(where: { $0.id == tournamentId }) else { return }
        var t = tournaments[tIdx]
        guard let mIdx = t.matches.firstIndex(where: { $0.id == matchId }) else { return }

        var match = t.matches[mIdx]
        match.result = TournamentMatchResult(winnerParticipantId: winnerParticipantId)
        match.status = .completed
        if let scores = scores {
            match.finalScoresByParticipantId = scores
        }
        t.matches[mIdx] = match
        TournamentBracketEngine.advance(&t)
        tournaments[tIdx] = t
        save()
        completedMatchId = matchId
    }

    /// Updates an existing match result manually (no auto-navigation).
    func updateMatchResult(
        tournamentId: UUID,
        matchId: UUID,
        winnerParticipantId: UUID,
        scores: [UUID: Int]? = nil
    ) {
        guard let tIdx = tournaments.firstIndex(where: { $0.id == tournamentId }) else { return }
        tournaments[tIdx] = TournamentBracketEngine.replacingResult(
            in: tournaments[tIdx],
            matchId: matchId,
            winnerParticipantId: winnerParticipantId,
            scores: scores
        )
        save()
    }

    /// True if changing this match's winner would throw away a later result.
    func changingWinnerDiscardsResults(tournamentId: UUID, matchId: UUID, newWinnerId: UUID) -> Bool {
        guard let t = tournament(id: tournamentId) else { return false }
        return TournamentBracketEngine.changingWinnerDiscardsResults(in: t, matchId: matchId, newWinnerId: newWinnerId)
    }

    // MARK: - Start Tournament

    func startTournament(tournamentId: UUID) {
        guard let idx = tournaments.firstIndex(where: { $0.id == tournamentId }) else { return }
        var t = tournaments[idx]

        // Only a draft can be started; anything else would reopen a finished bracket.
        guard t.status == .draft, t.participants.count >= 2 else { return }

        if t.matches.isEmpty {
            let seededIds: [UUID] = {
                let ids = t.participants.map { $0.id }
                return t.randomizeSeeding ? deterministicShuffle(ids, seed: t.id.uuidString) : ids
            }()

            t.matches = TournamentBracketEngine.firstRound(participantIds: seededIds)
        }

        t.status = .active
        tournaments[idx] = t
        save()
    }

    /// Unsticks brackets saved before byes existed, which have unplayable "vs TBD" matches.
    private func resolveStuckByes(in tournament: inout Tournament) {
        var changed = false
        for i in tournament.matches.indices {
            let match = tournament.matches[i]
            guard match.status != .completed, match.playerBId == nil, let a = match.playerAId else { continue }
            tournament.matches[i].status = .completed
            tournament.matches[i].result = TournamentMatchResult(winnerParticipantId: a)
            changed = true
        }
        if changed { TournamentBracketEngine.advance(&tournament) }
    }

    // MARK: - Deterministic Shuffle

    private func deterministicShuffle<T>(_ items: [T], seed: String) -> [T] {
        var arr = items
        var rng = SeededRNG(seed: seed)

        if arr.count > 1 {
            for i in stride(from: arr.count - 1, through: 1, by: -1) {
                let j = Int(rng.nextUInt64() % UInt64(i + 1))
                if i != j { arr.swapAt(i, j) }
            }
        }
        return arr
    }

    private struct SeededRNG {
        private var state: UInt64

        init(seed: String) {
            var hash: UInt64 = 1469598103934665603
            for b in seed.utf8 {
                hash ^= UInt64(b)
                hash &*= 1099511628211
            }
            self.state = hash == 0 ? 0xCBF29CE484222325 : hash
        }

        mutating func nextUInt64() -> UInt64 {
            var x = state
            x ^= x >> 12
            x ^= x << 25
            x ^= x >> 27
            state = x
            return x &* 2685821657736338717
        }
    }

    // MARK: - Persistence

    /// Decodes one record at a time, so one bad entry doesn't take the rest with it.
    private struct Readable: Decodable {
        let tournament: Tournament?
        init(from decoder: Decoder) throws {
            tournament = try? Tournament(from: decoder)
        }
    }

    private func load() {
        let manager = FileManager.default
        var source = fileURL
        if !manager.fileExists(atPath: source.path), let legacyFileURL {
            source = legacyFileURL
        }
        guard manager.fileExists(atPath: source.path) else { return }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let data = try Data(contentsOf: source)
            let records = try decoder.decode([Readable].self, from: data)
            tournaments = records.compactMap(\.tournament)
            if tournaments.count < records.count { keepCopy(of: source) }
        } catch {
            keepCopy(of: source)
            print("TournamentStore.load() failed:", error)
        }
        for i in tournaments.indices where tournaments[i].status == .active {
            resolveStuckByes(in: &tournaments[i])
        }
        if source != fileURL { save() }
    }

    /// Sets the original aside before a later save can write over what couldn't be read.
    private func keepCopy(of url: URL) {
        let copy = url.deletingLastPathComponent()
            .appendingPathComponent("tournaments.unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.copyItem(at: url, to: copy)
    }

    private func save() {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601

            let data = try encoder.encode(tournaments)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            print("TournamentStore.save() failed:", error)
        }
    }

    private func formattedDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f.string(from: date)
    }
}
