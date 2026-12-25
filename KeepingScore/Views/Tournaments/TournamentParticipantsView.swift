// TournamentParticipantsView.swift
import SwiftUI

struct TournamentParticipantsView: View {
    @EnvironmentObject private var store: TournamentStore
    @Environment(\.dismiss) private var dismiss

    let tournamentId: UUID

    @State private var newName: String = ""
    @State private var goToBracket: Bool = false

    @State private var showDuplicateWarning: Bool = false
    @State private var duplicateWarningText: String = ""

    @State private var renamingId: UUID? = nil
    @State private var renameText: String = ""
    @State private var showShortFieldAlert: Bool = false

    private var tournament: Tournament? {
        store.tournament(id: tournamentId)
    }

    private var participants: [TournamentParticipant] {
        tournament?.participants ?? []
    }

    private var canAddMore: Bool {
        guard let expected = tournament?.expectedParticipantCount else { return true }
        return participants.count < expected
    }

    /// The bracket is drawn when the tournament starts, so the roster is fixed after that.
    private var isLocked: Bool { tournament.map { $0.status != .draft } ?? false }

    // One list holds the whole screen, so it all scrolls when the keyboard, a short
    // window or large text leaves little room.
    var body: some View {
        List {
            Section {
                header
                if !isLocked { addPlayerCard }
                Text("Participants")
                    .font(.title3.bold())
                    .foregroundColor(Color.scorePrimary)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            participantRows

            Section {
                startButton
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        #if os(macOS)
        .listStyle(.inset)
        #else
        .listStyle(.insetGrouped)
        #endif
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .navigationDestination(isPresented: $goToBracket) {
            TournamentBracketView(tournamentId: tournamentId)
        }
        .background(Color.scoreBackground.ignoresSafeArea())
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .scoreNavigationTrailing) {
                if !isLocked && participants.count >= 1 {
                    EditButton()
                        .tint(Color.scorePrimary) // ✅ ensure visible
                }
            }
        }
        #endif
        .alert("Start with \(participants.count) of \(tournament?.expectedParticipantCount ?? 0) players?", isPresented: $showShortFieldAlert) {
            Button("Start") { start() }
            Button("Keep Adding", role: .cancel) { }
        }
        .alert("Rename player", isPresented: Binding(
            get: { renamingId != nil },
            set: { if !$0 { renamingId = nil } }
        )) {
            TextField("Name", text: $renameText)
            Button("Save") { rename() }
            Button("Cancel", role: .cancel) { }
        }
        .alert("Duplicate name", isPresented: $showDuplicateWarning) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(duplicateWarningText)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tournament?.displayName ?? "Tournament")
                .font(.largeTitle.bold())
                .foregroundColor(Color.scorePrimary)

            Text(isLocked ? "The bracket is drawn, so players can only be renamed." : "Add players to your tournament.")
                .font(.subheadline)
                .foregroundColor(Color.scorePrimary.opacity(0.8))

            if let expected = tournament?.expectedParticipantCount {
                Text("\(participants.count) of \(expected) added")
                    .font(.footnote)
                    .foregroundColor(Color.scorePrimary.opacity(0.7))
            } else {
                Text("\(participants.count) players added")
                    .font(.footnote)
                    .foregroundColor(Color.scorePrimary.opacity(0.7))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var addPlayerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add Player")
                .font(.headline)
                .foregroundColor(Color.scorePrimary)

            HStack(spacing: 10) {
                TextField(
                    "",
                    text: $newName,
                    prompt: Text("Add player name")
                        .foregroundColor(Color.scorePrimary.opacity(0.72))
                )
                .foregroundColor(Color.scorePrimary) // ✅ visible typed text
                #if !os(macOS)
                .textInputAutocapitalization(.words)
                #endif
                .disableAutocorrection(true)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

                Button {
                    addPlayer()
                } label: {
                    Text("Add")
                        .font(.headline)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minWidth: 72, minHeight: 44)
                        .background(Color.scorePrimary)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.borderless)
                .disabled(!canSubmitNewPlayer || !canAddMore)
                .opacity((!canSubmitNewPlayer || !canAddMore) ? 0.5 : 1.0)
            }

            if !canAddMore {
                Text("Max participants reached.")
                    .font(.footnote)
                    .foregroundColor(Color.scorePrimary.opacity(0.7))
            }
        }
        .padding()
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 6, x: 0, y: 3)
    }

    private var participantRows: some View {
        Section {
            ForEach(participants) { p in
                HStack {
                    Text(p.displayName)
                        .foregroundColor(Color.scorePrimary)
                    Spacer()
                    Button {
                        renameText = p.displayName
                        renamingId = p.id
                    } label: {
                        Image(systemName: "pencil")
                            .foregroundColor(Color.scorePrimary.opacity(0.72))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Rename \(p.displayName)")
                }
                .listRowBackground(Color.white)
                #if os(macOS)
                .contextMenu {
                    if !isLocked {
                        Button("Delete", role: .destructive) {
                            if let index = participants.firstIndex(where: { $0.id == p.id }) {
                                deleteParticipants(at: IndexSet(integer: index))
                            }
                        }
                    }
                }
                #endif
            }
            .onDelete(perform: isLocked ? nil : deleteParticipants)
        }
    }

    private var startButton: some View {
        Button {
            if isLocked {
                goToBracket = true
            } else if let t = tournament, participants.count < t.expectedParticipantCount {
                showShortFieldAlert = true
            } else {
                start()
            }
        } label: {
            Text(isLocked ? "View Bracket" : "Start Tournament")
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.scorePrimary)
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.borderless)
        .disabled(!isLocked && participants.count < 2)
        .opacity(!isLocked && participants.count < 2 ? 0.5 : 1.0)
    }

    private var canSubmitNewPlayer: Bool {
        !newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func start() {
        store.startTournament(tournamentId: tournamentId)
        goToBracket = true
    }

    private func rename() {
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var t = tournament,
              let index = t.participants.firstIndex(where: { $0.id == renamingId }) else { return }

        if t.participants.contains(where: { $0.id != renamingId && $0.displayName.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            duplicateWarningText = "\"\(trimmed)\" is already in the list. Use a different name."
            // Let the rename alert finish closing before showing this one.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showDuplicateWarning = true }
            return
        }

        t.participants[index].displayName = trimmed
        store.updateTournament(t)
    }

    private func addPlayer() {
        guard !isLocked, var t = tournament else { return }

        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Match results are keyed by name, so names must be unique.
        if t.participants.contains(where: { $0.displayName.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            duplicateWarningText = "\"\(trimmed)\" is already in the list. Use a different name."
            showDuplicateWarning = true
            return
        }

        t.participants.append(TournamentParticipant(id: UUID(), displayName: trimmed))
        store.updateTournament(t)

        newName = ""
    }

    private func deleteParticipants(at offsets: IndexSet) {
        guard !isLocked, var t = tournament else { return }
        t.participants.remove(atOffsets: offsets)
        store.updateTournament(t)
    }
}
