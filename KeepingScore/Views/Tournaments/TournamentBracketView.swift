import SwiftUI

struct TournamentBracketView: View {
    @EnvironmentObject private var tournamentStore: TournamentStore

    let tournamentId: UUID?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.hasRoomForPinnedFooter) private var pinsChrome

    @State private var currentRound: Int = 1
    /// Clearing this pops the match and every scoring screen above it.
    @State private var openMatchId: UUID? = nil

    private var tournament: Tournament? {
        guard let tournamentId else { return nil }
        return tournamentStore.tournament(id: tournamentId)
    }

    var body: some View {
        VStack(spacing: 16) {
            if let tournament {
                let rounds = availableRounds(from: tournament.matches)
                let roundToShow = min(max(currentRound, rounds.first ?? 1), rounds.last ?? 1)
                let matchesForRound = tournament.matches
                    .filter { $0.roundNumber == roundToShow }
                    .sorted { $0.matchNumber < $1.matchNumber }

                // Short windows and large text scroll the header and the round buttons
                // along with the matches, or there's no room left to see a match.
                if pinsChrome { header(round: roundToShow, tournament: tournament) }

                ScrollView {
                    VStack(spacing: 12) {
                        if !pinsChrome { header(round: roundToShow, tournament: tournament) }

                        ForEach(matchesForRound) { match in
                            if match.playerBId == nil {
                                byeCard(match: match, tournament: tournament)
                                    .padding(.horizontal, pinsChrome ? 0 : 16)
                            } else {
                                Button {
                                    openMatchId = match.id
                                } label: {
                                    matchCard(match: match, tournament: tournament)
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, pinsChrome ? 0 : 16)
                            }
                        }

                        let waiting = TournamentBracketEngine.waitingPlayers(in: roundToShow, of: tournament)
                        if !waiting.isEmpty {
                            Text("Waiting this round: \(waiting.map(\.displayName).joined(separator: ", "))")
                                .font(.footnote)
                                .foregroundColor(Color.scorePrimary.opacity(0.75))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, pinsChrome ? 0 : 16)
                        }

                        if !pinsChrome && rounds.count > 1 {
                            roundButtons(rounds: rounds, shown: roundToShow)
                        }
                    }
                    .padding(.horizontal, pinsChrome ? 16 : 0)
                    .padding(.bottom, 24)
                }

                if pinsChrome && rounds.count > 1 {
                    roundButtons(rounds: rounds, shown: roundToShow)
                        .padding(.bottom, 8)
                }

                Spacer(minLength: 0)
            } else {
                Text("Bracket not available.")
                    .foregroundColor(Color.scorePrimary)
                    .padding()
                Spacer()
            }
        }
        .background(Color.scoreBackground.ignoresSafeArea())
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .navigationDestination(item: $openMatchId) { matchId in
            if let tournamentId {
                TournamentMatchDetailView(tournamentId: tournamentId, matchId: matchId)
            }
        }
        // onReceive, not onChange: this view is covered by the match screens when these fire.
        .onReceive(tournamentStore.$completedMatchId) { completedId in
            guard completedId != nil else { return }
            tournamentStore.completedMatchId = nil
            openMatchId = nil
        }
        // A tied Skull King match also returns here, still pending, to be replayed.
        .onReceive(tournamentStore.$tieMatchId) { tiedId in
            guard tiedId != nil else { return }
            tournamentStore.tieMatchId = nil
            openMatchId = nil
        }
        .onAppear {
            // Start on the latest round that has been generated
            if let t = tournament {
                currentRound = availableRounds(from: t.matches).last ?? 1
            }
        }
        .onChange(of: tournament?.matches.count) { _, _ in
            // Auto-advance to the newly generated round
            if let t = tournament {
                currentRound = availableRounds(from: t.matches).last ?? 1
            }
        }
    }

    private func roundButtons(rounds: [Int], shown: Int) -> some View {
        HStack {
            Button("Prev") { currentRound = max(rounds.first ?? 1, shown - 1) }
                .lineLimit(1)
                .fixedSize()
                .buttonStyle(.bordered)
                .tint(Color.scorePrimary)

            Spacer()

            Text("Round \(shown) of \(rounds.last ?? shown)")
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color.scorePrimary.opacity(0.8))

            Spacer()

            Button("Next") { currentRound = min(rounds.last ?? shown, shown + 1) }
                .lineLimit(1)
                .fixedSize()
                .buttonStyle(.bordered)
                .tint(Color.scorePrimary)
        }
        .padding(.horizontal)
    }

    private func header(round: Int, tournament: Tournament) -> some View {
        let champion = tournament.status == .completed ? tournament.winnerParticipantId : nil

        return VStack(alignment: .leading, spacing: 6) {
            if let champion {
                Label("\(displayName(for: champion, in: tournament)) wins the tournament!", systemImage: "trophy.fill")
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundColor(.white)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.scorePrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.bottom, 8)
            }

            Text("Round \(round)")
                .font(.largeTitle.bold())
                .foregroundColor(Color.scorePrimary)

            Text(champion == nil ? "Tap a match to start scoring." : "Tap a match to review its result.")
                .font(.subheadline)
                .foregroundColor(Color.scorePrimary.opacity(0.75))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
        .padding(.top, 12)
    }

    private func byeCard(match: TournamentMatch, tournament: Tournament) -> some View {
        HStack {
            Text("\(displayName(for: match.playerAId, in: tournament)) has a bye")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text(byeNote(match, in: tournament))
                .font(.caption)
        }
        .foregroundColor(Color.scorePrimary.opacity(0.75))
        .padding()
        .background(Color.white.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func byeNote(_ match: TournamentMatch, in tournament: Tournament) -> String {
        guard tournament.format != .singleElimination, let id = match.playerAId else { return "Advances" }
        return TournamentBracketEngine.record(of: id, before: match.roundNumber, in: tournament)
    }

    private func matchCard(match: TournamentMatch, tournament: Tournament) -> some View {
        let aId = match.playerAId
        let bId = match.playerBId
        let aName = displayName(for: aId, in: tournament)
        let bName = displayName(for: bId, in: tournament)
        let isCompleted = match.status == .completed
        let winnerId = match.winnerParticipantId

        // Large text has no room for the status beside the match number.
        let titleRow = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout())

        return VStack(alignment: .leading, spacing: 8) {
            titleRow {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Match \(TournamentBracketEngine.displayNumber(of: match, in: tournament))")
                        .font(.headline)
                        .foregroundColor(Color.scorePrimary)
                    if let stage = TournamentBracketEngine.stageName(of: match, in: tournament) {
                        Text(stage)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(Color.scorePrimary.opacity(0.7))
                    }
                }
                if !typeSize.isAccessibilitySize { Spacer() }
                Text(isCompleted ? "Completed" : "Pending")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundColor(isCompleted ? .white : Color.scorePrimary.opacity(0.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(isCompleted ? Color.scorePrimary : Color.scorePrimary.opacity(0.1))
                    .clipShape(Capsule())
            }

            HStack {
                playerRow(name: aName, participantId: aId, winnerId: winnerId, scores: match.finalScoresByParticipantId)
                Text("vs")
                    .font(.caption)
                    .foregroundColor(Color.scorePrimary.opacity(0.5))
                playerRow(name: bName, participantId: bId, winnerId: winnerId, scores: match.finalScoresByParticipantId)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
        .contentShape(Rectangle())
    }

    private func playerRow(name: String, participantId: UUID?, winnerId: UUID?, scores: [UUID: Int]?) -> some View {
        let isWinner = participantId != nil && participantId == winnerId
        let score = participantId.flatMap { scores?[$0] }

        return VStack(alignment: .center, spacing: 2) {
            if isWinner {
                Image(systemName: "crown.fill")
                    .font(.caption2)
                    .foregroundColor(Color.scoreGold)
            }
            Text(name)
                .font(.subheadline.weight(isWinner ? .bold : .regular))
                .foregroundColor(isWinner ? Color.scorePrimary : Color.scorePrimary.opacity(0.75))
            if let score {
                Text("\(score) pts")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Color.scorePrimary.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func displayName(for participantId: UUID?, in tournament: Tournament) -> String {
        guard let id = participantId else { return "TBD" }
        return tournament.participants.first(where: { $0.id == id })?.displayName ?? "TBD"
    }

    private func availableRounds(from matches: [TournamentMatch]) -> [Int] {
        let set = Set(matches.map { $0.roundNumber })
        return Array(set).sorted()
    }
}
