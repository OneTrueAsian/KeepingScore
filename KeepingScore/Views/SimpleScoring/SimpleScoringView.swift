import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// SimpleScoringView
/// Lets users configure a simple game: total rounds (or indefinite) and players.
struct SimpleScoringView: View {
    // MARK: Tournament context (optional — only set when launched from a tournament match)
    var preloadedPlayers: [String] = []
    var tournamentContext: TournamentMatchContext? = nil

    // MARK: State
    @State private var players: [String] = []
    @State private var newPlayer: String = ""
    @State private var navigateToScoring = false

    @State private var numberOfRounds: String = ""
    @State private var showInfoAlert = false
    @State private var duplicateName: String? = nil
    @State private var isIndefiniteRounds: Bool = false

    private enum Field { case rounds, name }
    @FocusState private var focusedField: Field?

    private var roundCount: Int? {
        Int(numberOfRounds).flatMap { (1...Limits.maxRounds).contains($0) ? $0 : nil }
    }

    private var isStartDisabled: Bool {
        players.count < 2 || (!isIndefiniteRounds && roundCount == nil)
    }

    private func showNameField(_ proxy: ScrollViewProxy) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            withAnimation { proxy.scrollTo("addPlayer", anchor: .center) }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    roundsSection
                    playersSection
                    startButton
                }
                .padding()
            }
            // The keyboard's Done bar would otherwise sit on top of the name field.
            .onChange(of: focusedField) { _, field in
                if field == .name { showNameField(proxy) }
            }
            // Adding a player moves the screen, so bring the field back again.
            .onChange(of: players.count) { _, _ in
                if focusedField == .name { showNameField(proxy) }
            }
        }
        .background(Color.scoreBackground.ignoresSafeArea())
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        #if !os(macOS)
        .toolbarBackground(Color.scoreBackground, for: .navigationBar)
        #endif
        #if !os(macOS)
        .toolbarBackground(.visible, for: .navigationBar)
        #endif
        .tint(Color.scorePrimary)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focusedField = nil }
            }
        }
        .alert("Rounds Info", isPresented: $showInfoAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Enter how many rounds you want to play, or turn on 'Indefinite' to just keep scoring until you stop.")
        }
        .alert("Duplicate name", isPresented: Binding(
            get: { duplicateName != nil },
            set: { if !$0 { duplicateName = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("\"\(duplicateName ?? "")\" is already in the list. Use a different name.")
        }
        .onAppear {
            if !preloadedPlayers.isEmpty && players.isEmpty {
                players = preloadedPlayers
            }
        }
        .navigationDestination(isPresented: $navigateToScoring) {
            ScoringView(
                players: players,
                totalRounds: isIndefiniteRounds ? -1 : (roundCount ?? 1),
                tournamentContext: tournamentContext
            )
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tournamentContext == nil ? "Set Up Your Game" : "Match Setup")
                .font(.title.bold())
                .foregroundColor(Color.scorePrimary)

            Text(tournamentContext == nil
                 ? "Add players and pick how many rounds to track."
                 : "Pick how many rounds this match lasts.")
                .font(.subheadline)
                .foregroundColor(Color.scorePrimary.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var roundsSection: some View {
        sectionContainer(accentColor: Color.scoreSecondaryAction) {
            HStack {
                Label("Rounds", systemImage: "repeat")
                    .font(.headline)
                    .foregroundColor(Color.scorePrimary)

                Spacer()

                Button {
                    showInfoAlert = true
                } label: {
                    Image(systemName: "info.circle.fill")
                        .imageScale(.medium)
                        .foregroundColor(Color.scoreSecondaryAction)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Indefinite game")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Color.scorePrimary)

                    Text("Turn on indefinite rounds to keep scoring until you're done.")
                        .font(.caption)
                        .foregroundColor(Color.scorePrimary.opacity(0.75))
                }

                Spacer()

                Toggle("", isOn: $isIndefiniteRounds)
                    .labelsHidden()
                    .toggleStyle(SwitchToggleStyle(tint: Color.scoreSecondaryAction))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isIndefiniteRounds
                                  ? Color.scoreSecondaryAction.opacity(0.18)
                                  : Color.scoreBackground)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(
                                isIndefiniteRounds
                                ? Color.scoreSecondaryAction.opacity(0.45)
                                : Color.scorePrimary.opacity(0.2),
                                lineWidth: 1
                            )
                    )
            }

            if !isIndefiniteRounds {
                styledTextField(
                    placeholder: "Number of rounds",
                    text: $numberOfRounds,
                    isNumberPad: true,
                    field: .rounds
                )

                if !numberOfRounds.isEmpty && roundCount == nil {
                    Text("Enter 1 to \(Limits.maxRounds) rounds.")
                        .font(.caption)
                        .foregroundColor(Color.scoreDestructive)
                }
            }
        }
    }

    private var playersSection: some View {
        sectionContainer(accentColor: Color.scoreSecondaryAction) {
            HStack {
                Label("Players", systemImage: "person.3.fill")
                    .font(.headline)
                    .foregroundColor(Color.scorePrimary)

                Spacer()

                Text("\(players.count)")
                    .foregroundColor(Color.scorePrimary.opacity(0.7))
                    .font(.subheadline)
            }

            // A tournament match has fixed players.
            if tournamentContext == nil {
                HStack(spacing: 12) {
                    styledTextField(
                        placeholder: "Enter player name",
                        text: $newPlayer,
                        isNumberPad: false,
                        field: .name
                    )

                    Button {
                        addPlayer()
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Add")
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.scoreSecondaryAction)
                    .disabled(newPlayer.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .id("addPlayer")
            }

            if players.count < 2 {
                Text("Add at least 2 players.")
                    .font(.caption)
                    .foregroundColor(Color.scorePrimary.opacity(0.75))
            }

            if !players.isEmpty {
                ForEach(players, id: \.self) { player in
                    HStack {
                        Text(player)
                            .font(.body)
                            .foregroundColor(Color.scorePrimary)

                        Spacer()

                        if tournamentContext == nil {
                            Button(role: .destructive) {
                                removePlayer(player)
                            } label: {
                                Image(systemName: "trash.fill")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .foregroundColor(Color.scoreDestructive)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var startButton: some View {
        Button {
            navigateToScoring = true
        } label: {
            Text("Start Game")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundColor(Color.scorePrimary.opacity(isStartDisabled ? 0.75 : 1))
                .background(Capsule().fill(isStartDisabled ? Color.scorePrimary.opacity(0.12) : Color.scorePrimaryAction))
        }
        .buttonStyle(NoDimButtonStyle())
        .disabled(isStartDisabled)
    }

    // MARK: - Helpers

    /// Shared styling for text fields (Number of rounds, Enter player name).
    private func styledTextField(
        placeholder: String,
        text: Binding<String>,
        isNumberPad: Bool,
        field: Field
    ) -> some View {
        ZStack(alignment: .leading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder)
                    .foregroundColor(Color.scorePrimary.opacity(0.72))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }

            TextField("", text: text)
                .focused($focusedField, equals: field)
                // Names must be kept exactly as typed.
                .autocorrectionDisabled(field == .name)
                #if !os(macOS)
                .textInputAutocapitalization(field == .name ? .words : .never)
                #endif
                .onSubmit {
                    // Return adds the player and stays ready for the next name.
                    guard field == .name else { return }
                    addPlayer()
                    focusedField = .name
                }
                #if !os(macOS)
                .keyboardType(isNumberPad ? .numberPad : .default)
                #endif
                .font(.body)
                .foregroundColor(Color.scorePrimary)
                .textFieldStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.scorePrimary.opacity(0.25), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func sectionContainer<Content: View>(
        accentColor: Color,
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.95))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accentColor.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
    }

    private func addPlayer() {
        let trimmed = newPlayer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        // Scores are keyed by name, so names must be unique.
        guard !players.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            duplicateName = trimmed
            return
        }
        players.append(trimmed)
        newPlayer = ""
    }

    private func removePlayer(_ player: String) {
        players.removeAll { $0 == player }
    }
}

#Preview {
    NavigationStack {
        SimpleScoringView()
    }
}
