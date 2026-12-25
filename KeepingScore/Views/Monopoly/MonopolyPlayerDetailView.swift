import SwiftUI

struct MonopolyPlayerDetailView: View {
    let player: MonopolyPlayer
    @EnvironmentObject private var manager: MonopolyGameManager
    @Environment(\.dismiss) private var dismiss

    @State private var showMoneySheet: MoneySheetMode? = nil
    @State private var showTransferSheet = false
    @State private var showPropertyView = false
    @State private var showBankruptAlert = false
    @State private var showRecoverAlert = false
    @State private var showLeaveAlert = false

    private var current: MonopolyPlayer {
        manager.players.first(where: { $0.id == player.id }) ?? player
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                MonopolyTheme.boardCream.ignoresSafeArea()

                VStack(spacing: 0) {
                    MonopolyHeaderView()

                    ScrollView {
                        VStack(spacing: 16) {
                            playerHeaderCard
                            // A player who has left has nothing to manage; Undo brings them back.
                            if current.hasLeft != true {
                                actionButtons
                            }
                            transactionHistory
                        }
                        .padding(16)
                        .padding(.bottom, 32)
                    }
                }
            }
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .scoreNavigationTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundColor(MonopolyTheme.red)
                }
            }
            .sheet(item: $showMoneySheet) { mode in
                MoneyInputSheet(mode: mode, player: current)
                    .environmentObject(manager)
            }
            .sheet(isPresented: $showTransferSheet) {
                TransferSheet(fromPlayer: current)
                    .environmentObject(manager)
            }
            .sheet(isPresented: $showPropertyView) {
                MonopolyPropertyView(player: current)
                    .environmentObject(manager)
            }
            .alert("Mark Bankrupt?", isPresented: $showBankruptAlert) {
                Button("Mark Bankrupt", role: .destructive) {
                    manager.markBankrupt(current.id)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("\(manager.playerCash(for: current.id).asCurrency) and all of \(current.name)'s properties will be returned to the bank.")
            }
            .alert("\(current.name) is leaving?", isPresented: $showLeaveAlert) {
                Button("Leave Game", role: .destructive) {
                    manager.playerLeft(current.id)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(leaveMessage)
            }
            .alert("Recover Player?", isPresented: $showRecoverAlert) {
                Button("Recover") { manager.recoverPlayer(current.id) }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: - Player Header Card

    private var playerHeaderCard: some View {
        MonopolyCard {
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    Text(current.token)
                        .font(.system(size: 48))
                        .frame(width: 70, height: 70)
                        .background(MonopolyTheme.boardCream)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(MonopolyTheme.red.opacity(0.2), lineWidth: 1.5))

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(current.name)
                                .font(.title2.bold())
                                .foregroundColor(MonopolyTheme.textPrimary)
                            if current.isBankrupt {
                                Text(current.outLabel)
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.gray)
                                    .clipShape(Capsule())
                            }
                        }
                        Text(manager.playerCash(for: current.id).asCurrency)
                            .font(.title.bold())
                            .foregroundColor(manager.playerCash(for: current.id) < 0 ? MonopolyTheme.red : MonopolyTheme.textPrimary)
                    }
                    Spacer()
                }

                Divider()

                // Stats row
                HStack(spacing: 0) {
                    statCell(
                        value: "\(manager.properties(for: current.id).count)",
                        label: manager.properties(for: current.id).count == 1 ? "Property" : "Properties"
                    )
                    Divider().frame(height: 40)
                    statCell(
                        value: "\(manager.totalHouses(for: current.id))",
                        label: manager.totalHouses(for: current.id) == 1 ? "House" : "Houses"
                    )
                    Divider().frame(height: 40)
                    statCell(
                        value: "\(manager.totalHotels(for: current.id))",
                        label: manager.totalHotels(for: current.id) == 1 ? "Hotel" : "Hotels"
                    )
                    Divider().frame(height: 40)
                    statCell(
                        value: "\(current.getOutOfJailFreeCards)",
                        label: "Jail Cards"
                    )
                }

                // Property color dots
                let owned = manager.properties(for: current.id)
                if !owned.isEmpty {
                    let groups = Dictionary(grouping: owned, by: { $0.colorGroup })
                    let sortedGroups = PropertyColorGroup.allCases.filter { groups[$0] != nil }
                    HStack(spacing: 4) {
                        ForEach(sortedGroups, id: \.self) { group in
                            let count = groups[group]?.count ?? 0
                            HStack(spacing: 2) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(group.color)
                                    .frame(width: 18, height: 12)
                                if count > 1 {
                                    Text("×\(count)")
                                        .font(.caption2.bold())
                                        .foregroundColor(MonopolyTheme.textSecondary)
                                }
                            }
                        }
                        Spacer()
                        Text("Net Worth: \(manager.netWorth(for: current.id).asCurrency)")
                            .font(.caption)
                            .foregroundColor(MonopolyTheme.textSecondary)
                    }

                    Text("Cash, property and buildings. Mortgaged property counts at its mortgage value.")
                        .font(.caption2)
                        .foregroundColor(MonopolyTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding(16)
        }
    }

    private func statCell(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline)
                .foregroundColor(MonopolyTheme.textPrimary)
            Text(label)
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundColor(MonopolyTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 10) {
            // Someone who is bankrupt can only be brought back.
            if current.isBankrupt {
                Button("Recover Player") {
                    showRecoverAlert = true
                }
                .buttonStyle(MonopolyGreenButtonStyle())
            } else {
                solventActions
            }

            if manager.canGoOut(current.id) || current.isBankrupt {
                Button("Leave Game") {
                    showLeaveAlert = true
                }
                .buttonStyle(MonopolyGrayButtonStyle())
            }
        }
    }

    private var solventActions: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button("+ Add Money") {
                    showMoneySheet = .add
                }
                .buttonStyle(MonopolyGreenButtonStyle())

                Button("– Deduct Money") {
                    showMoneySheet = .deduct
                }
                .buttonStyle(MonopolyRedButtonStyle())
            }

            Button("Transfer") {
                showTransferSheet = true
            }
            .buttonStyle(MonopolyBlueButtonStyle())

            Button("Manage Properties") {
                showPropertyView = true
            }
            .buttonStyle(MonopolyGrayButtonStyle())

            // Jail free card
            HStack(spacing: 10) {
                Button("+ Jail Card") {
                    manager.addGetOutOfJailCard(to: current.id)
                }
                .buttonStyle(MonopolySmallGrayButtonStyle())

                if current.getOutOfJailFreeCards > 0 {
                    Button("Use Jail Card") {
                        manager.useGetOutOfJailCard(for: current.id)
                    }
                    .buttonStyle(MonopolySmallGreenButtonStyle())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if manager.canGoOut(current.id) {
                Button("Mark Bankrupt") {
                    showBankruptAlert = true
                }
                .buttonStyle(MonopolyRedButtonStyle())
            }
        }
    }

    private var leaveMessage: String {
        let count = manager.properties(for: current.id).count
        let cash = manager.playerCash(for: current.id).asCurrency
        return "\(cash) and \(count) \(count == 1 ? "property" : "properties") go back to the bank, along with any houses, hotels and jail cards."
    }

    // MARK: - Transaction History

    private var transactionHistory: some View {
        MonopolyCard {
            VStack(alignment: .leading, spacing: 0) {
                Text("Transaction History")
                    .font(.headline)
                    .foregroundColor(MonopolyTheme.textPrimary)
                    .padding(16)

                Divider()

                if current.transactions.isEmpty {
                    Text("No transactions yet")
                        .font(.subheadline)
                        .foregroundColor(MonopolyTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(20)
                } else {
                    ForEach(current.transactions.prefix(20)) { tx in
                        TransactionRow(transaction: tx)
                        if tx.id != current.transactions.prefix(20).last?.id {
                            Divider().padding(.leading, 16)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Transaction Row

private struct TransactionRow: View {
    let transaction: MonopolyTransaction

    var body: some View {
        HStack {
            Text(transaction.amount > 0 ? "+ \(transaction.amount.asCurrency)" : "– \(abs(transaction.amount).asCurrency)")
                .font(.subheadline.bold())
                .foregroundColor(transaction.amount > 0 ? MonopolyTheme.green : MonopolyTheme.red)
                .lineLimit(1)
                .fixedSize()
                .frame(minWidth: 90, alignment: .leading)

            Text(transaction.label)
                .font(.subheadline)
                .foregroundColor(MonopolyTheme.textPrimary)
                .lineLimit(1)

            Spacer()

            Text(transaction.timestamp.timeAgoShort)
                .font(.caption)
                .foregroundColor(MonopolyTheme.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

// MARK: - Money Sheet Mode

enum MoneySheetMode: String, Identifiable {
    case add, deduct
    var id: String { rawValue }
}

// MARK: - Money Input Sheet

struct MoneyInputSheet: View {
    let mode: MoneySheetMode
    let player: MonopolyPlayer
    @EnvironmentObject private var manager: MonopolyGameManager
    @Environment(\.dismiss) private var dismiss

    @State private var amountText: String = ""
    @State private var label: String = ""
    @FocusState private var isAmountFieldFocused: Bool
    @Environment(\.hasRoomForPinnedFooter) private var pinsFooter

    private let quickAmounts = [1, 5, 10, 20, 50, 100, 500]
    private var commonLabels: [String] {
        mode == .add ? ["Bank", "Salary", "Trade"] : ["Rent", "Tax", "Trade"]
    }

    private var amount: Int { Int(amountText) ?? 0 }
    private var currentCash: Int { manager.playerCash(for: player.id) }
    private var isValid: Bool {
        problem == nil
    }
    /// Why the button is disabled, or nil when it can be used.
    private var problem: String? {
        if isTooLarge(amountText) { return "That amount is too large." }
        if amount <= 0 { return "Enter an amount." }
        if mode == .deduct && amount > currentCash { return "Only \(currentCash.asCurrency) available." }
        return nil
    }
    private var savedLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return mode == .add ? "Added money" : "Deducted money"
    }
    private var title: String { mode == .add ? "Add Money" : "Deduct Money" }
    private var quickAmountPrefix: String { mode == .add ? "+" : "-" }

    private func setAmount(_ newValue: Int) {
        amountText = newValue > 0 ? "\(newValue)" : ""
    }

    private func addQuickAmount(_ quickAmount: Int) {
        guard amount <= Limits.maxEntry - quickAmount else { return }
        setAmount(amount + quickAmount)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundColor(MonopolyTheme.textSecondary)
            }
            confirmButton
        }
        .frame(maxWidth: .infinity)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                MonopolyTheme.boardCream.ignoresSafeArea()

                ScrollView {
                VStack(spacing: 20) {
                    // Amount display
                    MonopolyCard {
                        VStack(spacing: 8) {
                            Text(amount > 0 ? amount.asCurrency : "$—")
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundColor(mode == .add ? MonopolyTheme.green : MonopolyTheme.red)

                            TextField(
                                "",
                                text: $amountText,
                                prompt: Text("Tap to enter an amount")
                                    .foregroundColor(MonopolyTheme.textSecondary)
                            )
                                #if !os(macOS)
                                .keyboardType(.numberPad)
                                #endif
                                .multilineTextAlignment(.center)
                                .font(.title3)
                                .foregroundColor(MonopolyTheme.textPrimary)
                                .padding(12)
                                .background(Color.white)
                                .focused($isAmountFieldFocused)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(
                                    mode == .add ? MonopolyTheme.green.opacity(0.5) : MonopolyTheme.red.opacity(0.5),
                                    lineWidth: 2
                                ))

                            HStack(spacing: 8) {
                                Button("Done") {
                                    isAmountFieldFocused = false
                                }
                                .buttonStyle(MonopolySmallGrayButtonStyle())

                                Button("Clear") {
                                    setAmount(0)
                                }
                                .buttonStyle(MonopolySmallRedButtonStyle())
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .padding(16)
                    }

                    // Quick amounts
                    MonopolyCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Quick Amount")
                                .font(.subheadline.bold())
                                .foregroundColor(MonopolyTheme.textSecondary)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                                ForEach(quickAmounts, id: \.self) { amt in
                                    Button {
                                        addQuickAmount(amt)
                                    } label: {
                                        Text("\(quickAmountPrefix)\(amt)")
                                            .font(.subheadline.bold())
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.4)
                                            .foregroundColor(mode == .add ? .white : MonopolyTheme.red)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(mode == .add ? MonopolyTheme.green : MonopolyTheme.red.opacity(0.10))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                    }

                    // Label
                    MonopolyCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Description (optional)")
                                .font(.subheadline.bold())
                                .foregroundColor(MonopolyTheme.textSecondary)

                            HStack(spacing: 8) {
                                ForEach(commonLabels, id: \.self) { lbl in
                                    Button {
                                        label = lbl
                                    } label: {
                                        Text(lbl)
                                            .font(.subheadline.bold())
                                            .foregroundColor(label == lbl ? .white : MonopolyTheme.textPrimary)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(label == lbl ? MonopolyTheme.red : Color.gray.opacity(0.10))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("Or type a custom description:")
                                .font(.caption)
                                .foregroundColor(MonopolyTheme.textSecondary)

                            TextField(
                                "",
                                text: $label,
                                prompt: Text("e.g. Rent from Boardwalk")
                                    .foregroundColor(MonopolyTheme.textSecondary)
                            )
                                .font(.body)
                                .foregroundColor(MonopolyTheme.textPrimary)
                                .padding(12)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.gray.opacity(0.3), lineWidth: 1.5))
                        }
                        .padding(16)
                    }

                    if !pinsFooter { footer }
                }
                .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom) {
                    if pinsFooter {
                        footer
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(MonopolyTheme.boardCream)
                    }
                }
            }
            .navigationTitle(title)
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .scoreNavigationLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(MonopolyTheme.red)
                }
            }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder
    private var confirmButton: some View {
        if mode == .add {
            Button {
                if manager.addCash(to: player.id, amount: amount, label: savedLabel) {
                    dismiss()
                }
            } label: { Text(title) }
            .buttonStyle(MonopolyGreenButtonStyle())
            .disabled(!isValid)
            .opacity(isValid ? 1 : 0.5)
        } else {
            Button {
                if manager.deductCash(from: player.id, amount: amount, label: savedLabel) {
                    dismiss()
                }
            } label: { Text(title) }
            .buttonStyle(MonopolyRedButtonStyle())
            .disabled(!isValid)
            .opacity(isValid ? 1 : 0.5)
        }
    }
}

// MARK: - Transfer Sheet

struct TransferSheet: View {
    let fromPlayer: MonopolyPlayer
    @EnvironmentObject private var manager: MonopolyGameManager
    @Environment(\.dismiss) private var dismiss

    @State private var amountText: String = ""
    @State private var selectedRecipientId: UUID? = nil
    @FocusState private var isAmountFieldFocused: Bool
    @Environment(\.hasRoomForPinnedFooter) private var pinsFooter

    private var amount: Int { Int(amountText) ?? 0 }
    private var otherPlayers: [MonopolyPlayer] {
        manager.players.filter { $0.id != fromPlayer.id && !$0.isBankrupt }
    }
    private var currentCash: Int { manager.playerCash(for: fromPlayer.id) }
    private var isValid: Bool { problem == nil }
    private var problem: String? {
        if isTooLarge(amountText) { return "That amount is too large." }
        if amount <= 0 { return "Enter an amount." }
        if amount > currentCash { return "Only \(currentCash.asCurrency) available." }
        if selectedRecipientId == nil { return "Choose who to pay." }
        return nil
    }
    private let quickAmounts = [1, 5, 10, 20, 50, 100, 500]

    private func setAmount(_ newValue: Int) {
        amountText = newValue > 0 ? "\(newValue)" : ""
    }

    private func addQuickAmount(_ quickAmount: Int) {
        guard amount <= Limits.maxEntry - quickAmount else { return }
        setAmount(amount + quickAmount)
    }

    private var footer: some View {
        VStack(spacing: 6) {
            if let problem {
                Text(problem)
                    .font(.footnote)
                    .foregroundColor(MonopolyTheme.textSecondary)
            }
            Button {
                guard let toId = selectedRecipientId else { return }
                if manager.transfer(from: fromPlayer.id, to: toId, amount: amount) {
                    dismiss()
                }
            } label: {
                Text("Transfer")
            }
            .buttonStyle(MonopolyBlueButtonStyle())
            .disabled(!isValid)
            .opacity(isValid ? 1 : 0.5)
        }
        .frame(maxWidth: .infinity)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                MonopolyTheme.boardCream.ignoresSafeArea()

                ScrollView {
                VStack(spacing: 20) {
                    // Amount
                    MonopolyCard {
                        VStack(spacing: 8) {
                            Text(amount > 0 ? amount.asCurrency : "$—")
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundColor(MonopolyTheme.blue)

                            TextField(
                                "",
                                text: $amountText,
                                prompt: Text("Tap to enter an amount")
                                    .foregroundColor(MonopolyTheme.textSecondary)
                            )
                                #if !os(macOS)
                                .keyboardType(.numberPad)
                                #endif
                                .multilineTextAlignment(.center)
                                .font(.title3)
                                .foregroundColor(MonopolyTheme.textPrimary)
                                .padding(12)
                                .background(Color.white)
                                .focused($isAmountFieldFocused)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(MonopolyTheme.blue.opacity(0.5), lineWidth: 2))

                            HStack(spacing: 8) {
                                Button("Done") {
                                    isAmountFieldFocused = false
                                }
                                .buttonStyle(MonopolySmallGrayButtonStyle())

                                Button("Clear") {
                                    setAmount(0)
                                }
                                .buttonStyle(MonopolySmallRedButtonStyle())
                            }
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .padding(16)
                    }

                    // Quick amounts
                    MonopolyCard {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                            ForEach(quickAmounts, id: \.self) { amt in
                                Button {
                                    addQuickAmount(amt)
                                } label: {
                                    Text("-\(amt)")
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.4)
                                        .foregroundColor(MonopolyTheme.red)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(MonopolyTheme.red.opacity(0.10))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }

                    // Recipient
                    MonopolyCard {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Transfer To")
                                .font(.subheadline.bold())
                                .foregroundColor(MonopolyTheme.textSecondary)
                                .padding(16)

                            Divider()

                            ForEach(otherPlayers) { player in
                                Button {
                                    selectedRecipientId = player.id
                                } label: {
                                    HStack(spacing: 12) {
                                        Text(player.token).font(.title2).fixedSize()
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(player.name)
                                                .font(.headline)
                                                .foregroundColor(MonopolyTheme.textPrimary)
                                            Text(player.cash.asCurrency)
                                                .font(.subheadline)
                                                .foregroundColor(MonopolyTheme.textSecondary)
                                        }
                                        Spacer()
                                        if selectedRecipientId == player.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(MonopolyTheme.blue)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if player.id != otherPlayers.last?.id {
                                    Divider().padding(.leading, 16)
                                }
                            }
                        }
                    }

                    if !pinsFooter { footer }
                }
                .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom) {
                    if pinsFooter {
                        footer
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(MonopolyTheme.boardCream)
                    }
                }
            }
            .navigationTitle("Transfer")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .scoreNavigationLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(MonopolyTheme.red)
                }
            }
        }
    }
}

/// True for a long run of digits that is past what the game will take.
private func isTooLarge(_ text: String) -> Bool {
    !text.isEmpty && text.allSatisfy(\.isNumber) && Limits.number(text) == nil
}

#Preview {
    let mgr = MonopolyGameManager()
    mgr.startGame(
        players: [MonopolyPlayer(name: "Ethan", token: "🎩", cash: 1600)],
        startingCash: 1500
    )
    return MonopolyPlayerDetailView(player: mgr.players[0])
        .environmentObject(mgr)
}
