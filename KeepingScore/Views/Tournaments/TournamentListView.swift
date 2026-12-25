import SwiftUI

struct TournamentListView: View {
    @EnvironmentObject private var tournamentStore: TournamentStore
    @State private var goToSetup = false
    @State private var showDeleteAllConfirmation = false

    var body: some View {
        List {
            if tournamentStore.tournaments.isEmpty {
                VStack(spacing: 8) {
                    Text("No tournaments yet")
                        .font(.headline)
                        .foregroundColor(Color.scorePrimary.opacity(0.7))

                    Text("Tap + to create a tournament.")
                        .font(.footnote)
                        .foregroundColor(Color.scorePrimary.opacity(0.5))
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 32)
                .listRowBackground(Color.clear)
            } else {
                ForEach(tournamentStore.tournaments) { tournament in
                    NavigationLink(destination: destination(for: tournament)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(tournament.name)
                                .font(.headline)
                                .foregroundColor(Color.scorePrimary)

                            Text(summary(of: tournament))
                                .font(.caption)
                                .foregroundColor(Color.scorePrimary.opacity(0.7))
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.clear)
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let id = tournamentStore.tournaments[index].id
                        tournamentStore.deleteTournament(id: id)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.scoreBackground)
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .scoreNavigationTrailing) {
                HStack(spacing: 16) {
                    Button {
                        showDeleteAllConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                            .foregroundColor(tournamentStore.tournaments.isEmpty ? Color.scorePrimary.opacity(0.35) : Color.scoreDestructive)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .disabled(tournamentStore.tournaments.isEmpty)

                    Button {
                        goToSetup = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundColor(Color.scorePrimary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                }
            }
        }
        .navigationDestination(isPresented: $goToSetup) {
            TournamentSetupView()
        }
        .alert("Delete All Tournament History?", isPresented: $showDeleteAllConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete All", role: .destructive) {
                tournamentStore.deleteAll()
            }
        } message: {
            Text("This will permanently remove every saved tournament from history.")
        }
    }

    /// Tells same-named tournaments apart: status, size, start time and winner.
    private func summary(of tournament: Tournament) -> String {
        var parts = [
            tournament.status.rawValue.capitalized,
            tournament.format.displayName,
            "\(tournament.participants.count) player\(tournament.participants.count == 1 ? "" : "s")",
            tournament.createdAt.formatted(date: .abbreviated, time: .shortened)
        ]
        if tournament.status == .completed,
           let winner = tournament.participants.first(where: { $0.id == tournament.winnerParticipantId }) {
            parts.append("Won by \(winner.displayName)")
        }
        return parts.joined(separator: " · ")
    }

    private func destination(for tournament: Tournament) -> some View {
        TournamentEntryView(tournamentId: tournament.id, openedAsDraft: tournament.status == .draft)
    }
}

/// Keeps showing the screen it opened with. Starting a draft pushes the bracket
/// itself, so swapping this screen too would stack the bracket twice.
private struct TournamentEntryView: View {
    let tournamentId: UUID
    @State private var openedAsDraft: Bool

    init(tournamentId: UUID, openedAsDraft: Bool) {
        self.tournamentId = tournamentId
        _openedAsDraft = State(initialValue: openedAsDraft)
    }

    var body: some View {
        if openedAsDraft {
            TournamentParticipantsView(tournamentId: tournamentId)
        } else {
            TournamentBracketView(tournamentId: tournamentId)
        }
    }
}

#Preview {
    TournamentListView()
        .environmentObject(TournamentStore())
}
