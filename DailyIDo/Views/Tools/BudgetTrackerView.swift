import SwiftUI

/// The Budget side of the Tools tab: the total, the suggested split by section
/// with each section's vendors, what's booked so far, and the couple's own lines.
struct BudgetTrackerView: View {
    @ObservedObject var store: TimelineStore

    private struct LineEditing: Identifiable {
        let id = UUID()
        let line: BudgetLine
        /// The section it's in (or being added to). Nil for the couple's own lines.
        let sectionId: String?
        let isNew: Bool
        /// Show the "What is it?" category picker (the + button and own items).
        let choosesCategory: Bool
    }

    @State private var editingTotal = false
    @State private var editingLine: LineEditing?
    @State private var confirmReset = false
    @State private var confirmResetAll = false

    private var q: TimelineQuestionnaire { store.questionnaire }
    private var budget: WeddingBudget { q.budget ?? WeddingBudget() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Wedding Budget")
                        .font(TimelineStyle.title(32))
                        .foregroundColor(TimelineStyle.ink)
                    Text("See where every dollar should go, and track what you've booked.")
                        .font(.system(size: 15))
                        .foregroundColor(TimelineStyle.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                totalCard

                if budget.isOverBudget, let remaining = budget.remaining {
                    overBudgetBanner(remaining)
                }

                setupPicker
                sections
                customLines
                percentagesNote
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(Color(hex: Constants.Colors.background).ignoresSafeArea())
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button(action: { startAddingLine(own: false) }) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(TimelineStyle.ink)
                }
                .accessibilityLabel("Add a budget item")

                Menu {
                    Button {
                        editingTotal = true
                    } label: {
                        Label("Change total budget", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label("Reset budget", systemImage: "arrow.counterclockwise")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 18))
                        .foregroundColor(TimelineStyle.ink)
                }
            }
        }
        .sheet(isPresented: $editingTotal) {
            BudgetTotalEditor(total: budget.total) { store.setBudgetTotal($0) }
        }
        .sheet(item: $editingLine) { editing in
            BudgetLineEditor(line: editing.line, sectionId: editing.sectionId, isNew: editing.isNew,
                             choosesCategory: editing.choosesCategory, store: store)
        }
        .confirmationDialog("Reset your budget?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Clear costs, keep vendors", role: .destructive) {
                store.resetBudget()
            }
            Button("Start over, including vendors", role: .destructive) {
                confirmResetAll = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Clearing costs removes your total, amounts, booked checks and your own items. Your vendors stay listed with no cost, and stay in Vendor contacts on your timeline.")
        }
        .alert("Delete every vendor too?", isPresented: $confirmResetAll) {
            Button("Start over", role: .destructive) {
                store.resetBudget(includingVendors: true)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears your budget and deletes every vendor in Vendor contacts on your timeline, with their phone numbers and emails. It can't be undone.")
        }
    }

    // MARK: - Total

    private var totalCard: some View {
        Button(action: {
            HapticManager.shared.buttonTap()
            editingTotal = true
        }) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("TOTAL BUDGET")
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(0.5)
                        .foregroundColor(TimelineStyle.secondary)
                    Spacer()
                    if budget.total != nil {
                        Text("Edit")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(TimelineStyle.rose)
                    }
                }

                if let total = budget.total, total > 0, let remaining = budget.remaining {
                    let notYetBooked = budget.totalPlanned - budget.totalBooked
                    Text(BudgetFormat.currency(total))
                        .font(TimelineStyle.title(40))
                        .foregroundColor(TimelineStyle.ink)

                    BudgetProgressBar(fraction: budget.totalBooked / total,
                                      planned: budget.totalPlanned / total,
                                      isOver: budget.isOverBudget)

                    HStack(alignment: .top) {
                        stat("BOOKED", BudgetFormat.currency(budget.totalBooked),
                             detail: notYetBooked > 0
                                ? "+ \(BudgetFormat.currency(notYetBooked)) not booked yet"
                                : "\(Int((budget.totalBooked / total * 100).rounded()))% of budget",
                             color: TimelineStyle.text)
                        Spacer()
                        stat(budget.isOverBudget ? "OVER BUDGET" : "REMAINING", BudgetFormat.currency(abs(remaining)),
                             color: budget.isOverBudget ? BudgetPalette.overText : BudgetPalette.bookedText,
                             alignment: .trailing)
                    }
                } else {
                    Text("What's your total wedding budget?")
                        .font(TimelineStyle.title(26))
                        .foregroundColor(TimelineStyle.ink)
                        .multilineTextAlignment(.leading)
                    Text("Add it and we'll suggest how much to set aside for each part of your wedding.")
                        .font(.system(size: 15))
                        .foregroundColor(TimelineStyle.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Label("Add your budget", systemImage: "plus.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(TimelineStyle.rose)
                        .padding(.top, 2)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(TimelineStyle.card)
                    .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 3)
            )
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(TimelineStyle.border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func stat(_ title: String, _ value: String, detail: String? = nil, color: Color,
                      alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(0.4)
                .foregroundColor(TimelineStyle.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(color)
            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(TimelineStyle.secondary)
            }
        }
    }

    private func overBudgetBanner(_ remaining: Double) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundColor(BudgetPalette.overText)
                .padding(.top, 2)
            Text("You're \(BudgetFormat.currency(abs(remaining))) over budget. Consider adjusting a section or increasing your total budget.")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(BudgetPalette.overText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14).fill(BudgetPalette.overFill))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(BudgetPalette.overBorder, lineWidth: 1))
    }

    // MARK: - Venue setup

    private var setupPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Venue, Food and Beverage")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(TimelineStyle.text)
            Text("Does your venue provide the food and drink, or are you bringing in catering?")
                .font(.system(size: 13))
                .foregroundColor(TimelineStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 0) {
                ForEach(BudgetVenueSetup.allCases, id: \.self) { setup in
                    let isSelected = budget.resolvedSetup == setup
                    Button(action: {
                        HapticManager.shared.buttonTap()
                        withAnimation(.easeInOut(duration: 0.2)) { store.setBudgetSetup(setup) }
                    }) {
                        Text(setup.label)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(isSelected ? TimelineStyle.text : TimelineStyle.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(isSelected ? Color.white : Color.clear)
                                    .shadow(color: isSelected ? .black.opacity(0.06) : .clear, radius: 4, x: 0, y: 2)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(4)
            .background(RoundedRectangle(cornerRadius: 10).fill(TimelineStyle.border.opacity(0.6)))
        }
    }

    // MARK: - Sections

    private var sections: some View {
        let categories = budget.activeCategories
        return VStack(alignment: .leading, spacing: 10) {
            Text("Where it goes")
                .font(TimelineStyle.title(24))
                .foregroundColor(TimelineStyle.ink)
            Text("Add each vendor and what they cost. Check Booked once the contract's signed.")
                .font(.system(size: 13))
                .foregroundColor(TimelineStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                ForEach(categories.indices, id: \.self) { index in
                    let category = categories[index]
                    BudgetSectionRow(
                        category: category,
                        lines: budget.lines(in: category),
                        vendorName: { q.vendorName(for: $0) },
                        amount: budget.amount(in: category),
                        suggested: budget.suggested(for: category),
                        status: budget.status(for: category),
                        onEdit: { line in
                            HapticManager.shared.buttonTap()
                            editingLine = LineEditing(line: line, sectionId: category.id, isNew: false, choosesCategory: false)
                        },
                        onAdd: {
                            HapticManager.shared.buttonTap()
                            editingLine = LineEditing(line: BudgetLine(), sectionId: category.id, isNew: true, choosesCategory: false)
                        }
                    )
                    if index < categories.count - 1 {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, 14)
            .background(RoundedRectangle(cornerRadius: 18).fill(TimelineStyle.card))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(TimelineStyle.border, lineWidth: 1))
        }
    }

    // MARK: - The couple's own lines

    private var customLines: some View {
        let lines = budget.customLines ?? []
        return VStack(alignment: .leading, spacing: 10) {
            Text("Your own items")
                .font(TimelineStyle.title(24))
                .foregroundColor(TimelineStyle.ink)

            if lines.isEmpty {
                Text("Anything else you're paying for, like favors, welcome bags or the honeymoon.")
                    .font(.system(size: 15))
                    .foregroundColor(TimelineStyle.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(lines.indices, id: \.self) { index in
                        customRow(lines[index])
                        if index < lines.count - 1 {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 14)
                .background(RoundedRectangle(cornerRadius: 18).fill(TimelineStyle.card))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(TimelineStyle.border, lineWidth: 1))
            }

            Button(action: { startAddingLine(own: true) }) {
                Label("Add your own item", systemImage: "plus.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(TimelineStyle.rose)
            }
            .buttonStyle(PlainButtonStyle())
        }
    }

    private func customRow(_ line: BudgetLine) -> some View {
        Button(action: {
            HapticManager.shared.buttonTap()
            editingLine = LineEditing(line: line, sectionId: nil, isNew: false, choosesCategory: true)
        }) {
            HStack(alignment: .top, spacing: 10) {
                BookedMark(isBooked: line.booked)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(line.title?.isEmpty == false ? line.title! : "Item")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(TimelineStyle.text)
                        .multilineTextAlignment(.leading)
                    if let vendor = q.vendorName(for: line) {
                        Text(vendor)
                            .font(.system(size: 13))
                            .foregroundColor(TimelineStyle.secondary)
                    }
                }
                Spacer(minLength: 0)
                Text(line.amount.map(BudgetFormat.currency) ?? "—")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(TimelineStyle.text)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    /// The + button asks what the item is (a section, or something else);
    /// "Add your own item" starts on "something else".
    private func startAddingLine(own: Bool) {
        HapticManager.shared.buttonTap()
        editingLine = LineEditing(line: BudgetLine(title: own ? "" : nil), sectionId: nil, isNew: true, choosesCategory: true)
    }

    private var percentagesNote: some View {
        (Text("A note on these percentages: ").bold().foregroundColor(TimelineStyle.text)
         + Text("Industry benchmarks vary significantly by market, season, and priorities. In major cities, venue alone can exceed 30% of budget. Music might be 2% with a great DJ or 9%+ with a live band. Photography could easily be your top priority and worth doubling. Destination weddings shift everything. These numbers are a starting point — your wedding, your budget, your call.").italic())
            .font(.system(size: 14))
            .foregroundColor(TimelineStyle.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(TimelineStyle.cream))
    }
}

// MARK: - Section row

private struct BudgetSectionRow: View {
    let category: BudgetCategory
    let lines: [BudgetLine]
    let vendorName: (BudgetLine) -> String?
    let amount: Double
    let suggested: Double?
    let status: BudgetStatus
    let onEdit: (BudgetLine) -> Void
    let onAdd: () -> Void

    private var bookedAmount: Double {
        lines.filter(\.booked).reduce(0) { $0 + ($1.amount ?? 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(category.label)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(status == .over ? BudgetPalette.overText : TimelineStyle.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(Int(category.percent))%")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(TimelineStyle.secondary)
                Spacer(minLength: 4)
                BudgetStatusChip(status: status)
            }
            .contentShape(Rectangle())
            .onTapGesture { if lines.isEmpty { onAdd() } }

            ForEach(lines) { line in
                Button(action: { onEdit(line) }) {
                    vendorRow(line)
                }
                .buttonStyle(PlainButtonStyle())
            }

            Button(action: onAdd) {
                Text(lines.isEmpty ? "+ Add vendor" : "+ Add another vendor")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(TimelineStyle.rose)
            }
            .buttonStyle(PlainButtonStyle())

            HStack(spacing: 4) {
                Text(BudgetFormat.currency(amount))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(TimelineStyle.text)
                Text(suggested.map { "of \(BudgetFormat.currency($0)) suggested" } ?? "planned")
                    .font(.system(size: 13))
                    .foregroundColor(TimelineStyle.secondary)
            }

            if let suggested {
                BudgetProgressBar(fraction: bookedAmount / suggested, planned: amount / suggested, isOver: status == .over)
            }
        }
        .padding(.vertical, 12)
    }

    private func vendorRow(_ line: BudgetLine) -> some View {
        let name = vendorName(line)
        let showsType = category.vendorTypes.count > 1
        return HStack(spacing: 10) {
            BookedMark(isBooked: line.booked)
            VStack(alignment: .leading, spacing: 1) {
                Text(name ?? (showsType ? line.vendorType?.label : nil) ?? "Vendor to be named")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(name == nil ? TimelineStyle.secondary : TimelineStyle.text)
                    .multilineTextAlignment(.leading)
                if showsType, name != nil, let type = line.vendorType {
                    Text(type.label)
                        .font(.system(size: 12))
                        .foregroundColor(TimelineStyle.secondary)
                }
            }
            Spacer(minLength: 4)
            Text(line.amount.map(BudgetFormat.currency) ?? "—")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(TimelineStyle.text)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(TimelineStyle.secondary.opacity(0.6))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 10).fill(TimelineStyle.cream))
        .contentShape(Rectangle())
    }
}

/// A filled check once a line is booked, an empty circle before.
private struct BookedMark: View {
    let isBooked: Bool

    var body: some View {
        Image(systemName: isBooked ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 16))
            .foregroundColor(isBooked ? BudgetPalette.bookedText : TimelineStyle.secondary.opacity(0.45))
            .accessibilityLabel(isBooked ? "Booked" : "Not booked yet")
    }
}

private struct BudgetStatusChip: View {
    let status: BudgetStatus

    private var colors: (fill: Color, text: Color) {
        switch status {
        case .notStarted: return (TimelineStyle.border.opacity(0.6), TimelineStyle.secondary)
        case .inProgress: return (Color(hex: "#FEF0C7"), Color(hex: "#93370D"))
        case .booked: return (Color(hex: "#E3F1E8"), BudgetPalette.bookedText)
        case .over: return (BudgetPalette.overFill, BudgetPalette.overText)
        }
    }

    var body: some View {
        Text(status == .booked ? "Booked ✓" : status.label)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(colors.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(colors.fill))
    }
}

/// Solid for what's booked, lighter for amounts entered but not booked yet.
private struct BudgetProgressBar: View {
    let fraction: Double
    var planned: Double = 0
    let isOver: Bool

    private func clamp(_ value: Double) -> CGFloat { CGFloat(min(max(value, 0), 1)) }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(TimelineStyle.border.opacity(0.6))
                Capsule()
                    .fill((isOver ? BudgetPalette.overText : TimelineStyle.rose).opacity(0.3))
                    .frame(width: geometry.size.width * clamp(max(planned, fraction)))
                Capsule()
                    .fill(isOver ? BudgetPalette.overText.opacity(0.7) : TimelineStyle.rose.opacity(0.75))
                    .frame(width: geometry.size.width * clamp(fraction))
            }
        }
        .frame(height: 6)
        .animation(.easeInOut(duration: 0.3), value: fraction)
        .animation(.easeInOut(duration: 0.3), value: planned)
    }
}

enum BudgetPalette {
    static let bookedText = Color(hex: "#2D6A4F")
    static let overText = Color(hex: "#B42318")
    static let overFill = Color(hex: "#FEF3F2")
    static let overBorder = Color(hex: "#FECDCA")
}

enum BudgetFormat {
    private static let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "en_US")
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    /// "$50,000"
    static func currency(_ value: Double) -> String {
        currencyFormatter.string(from: NSNumber(value: value.rounded())) ?? "$\(Int(value))"
    }

    /// For editing: "50000", or "1234.50" when there are cents.
    static func plain(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value)
    }

    /// Keeps digits and one decimal point with at most two places.
    static func sanitize(_ text: String) -> String {
        var result = ""
        var decimals: Int?
        for character in text {
            if character.isASCII && character.isNumber {
                if let count = decimals {
                    guard count < 2 else { continue }
                    decimals = count + 1
                }
                result.append(character)
            } else if (character == "." || character == ","), decimals == nil {
                decimals = 0
                result.append(".")
            }
        }
        return result
    }

    static func parse(_ text: String) -> Double? {
        guard let value = Double(sanitize(text)), value > 0 else { return nil }
        return value
    }
}

// MARK: - Locked

struct BudgetLockedView: View {
    let onUnlock: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(TimelineStyle.accent.opacity(0.2))
                        .frame(width: 120, height: 120)
                    Image(systemName: "chart.pie.fill")
                        .font(.system(size: 48))
                        .foregroundColor(TimelineStyle.rose)
                }
                .padding(.top, 12)

                VStack(spacing: 10) {
                    Text("Your wedding budget,\nall in one place")
                        .font(TimelineStyle.title(36))
                        .foregroundColor(TimelineStyle.ink)
                        .multilineTextAlignment(.center)

                    Text("Jamie and Heather's suggested split for every part of your wedding, sized to your budget, with room to track everything you've booked.")
                        .font(.system(size: 16))
                        .foregroundColor(TimelineStyle.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 14) {
                    ToolFeatureRow(icon: "chart.pie.fill", text: "See what to set aside for each part of your wedding")
                    ToolFeatureRow(icon: "checkmark.seal.fill", text: "Track what you've booked against each suggestion")
                    ToolFeatureRow(icon: "person.crop.rectangle.stack.fill", text: "Keep each vendor with their budget line, and on your timeline")
                    ToolFeatureRow(icon: "plus.circle.fill", text: "Add your own items, like favors or the honeymoon")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(TimelineStyle.cream))

                PrimaryButton(title: "Unlock with Pro", action: onUnlock)
            }
            .padding(24)
        }
        .background(Color(hex: Constants.Colors.background).ignoresSafeArea())
    }
}

// MARK: - Editing

struct CurrencyField: View {
    @Binding var text: String
    var isLarge = false
    var autoFocus = false

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            Text("$")
                .font(.system(size: isLarge ? 24 : 16, weight: .semibold))
                .foregroundColor(TimelineStyle.secondary)
            TextField("0", text: $text)
                .keyboardType(.decimalPad)
                .font(.system(size: isLarge ? 24 : 16, weight: isLarge ? .bold : .regular))
                .foregroundColor(TimelineStyle.text)
                .focused($isFocused)
                .onChange(of: text) { newValue in
                    let cleaned = BudgetFormat.sanitize(newValue)
                    if cleaned != newValue { text = cleaned }
                }
        }
        .padding(.horizontal, 14)
        .frame(height: isLarge ? 60 : 48)
        .background(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.3), lineWidth: 1.2))
        .onAppear {
            guard autoFocus else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { isFocused = true }
        }
    }
}

struct BudgetTotalEditor: View {
    let onSave: (Double?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(total: Double?, onSave: @escaping (Double?) -> Void) {
        self.onSave = onSave
        _text = State(initialValue: total.map(BudgetFormat.plain) ?? "")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("What's your total wedding budget?")
                    .font(TimelineStyle.title(28))
                    .foregroundColor(TimelineStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
                CurrencyField(text: $text, isLarge: true, autoFocus: true)
                Text("Each section's suggestion is a share of this. You can change it anytime.")
                    .font(.system(size: 13))
                    .foregroundColor(TimelineStyle.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(20)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(TimelineStyle.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        HapticManager.shared.success()
                        onSave(BudgetFormat.parse(text))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(TimelineStyle.rose)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct BudgetLineEditor: View {
    @ObservedObject var store: TimelineStore
    let isNew: Bool
    let choosesCategory: Bool

    private enum Choice: Hashable {
        case section(String)
        case own
    }

    @Environment(\.dismiss) private var dismiss
    @State private var line: BudgetLine
    @State private var choice: Choice?
    @State private var amountText: String
    @State private var email: String
    @State private var phone: String
    @State private var confirmDelete = false

    /// `sectionId` is the section the line is in, or being added to (nil for
    /// the couple's own lines). With `choosesCategory`, the couple picks it.
    init(line: BudgetLine, sectionId: String?, isNew: Bool, choosesCategory: Bool, store: TimelineStore) {
        self.store = store
        self.isNew = isNew
        self.choosesCategory = choosesCategory
        var line = line
        let contact = store.questionnaire.vendorContact(for: line)
        line.vendorName = store.questionnaire.vendorName(for: line)
        _line = State(initialValue: line)
        if let sectionId {
            _choice = State(initialValue: .section(sectionId))
        } else {
            // A new item from the + button starts unchosen; own items start on "something else".
            _choice = State(initialValue: (isNew && line.title == nil) ? nil : .own)
        }
        _amountText = State(initialValue: line.amount.map(BudgetFormat.plain) ?? "")
        _email = State(initialValue: contact?.email ?? "")
        _phone = State(initialValue: contact?.phone ?? "")
    }

    private var budget: WeddingBudget { store.questionnaire.budget ?? WeddingBudget() }

    private var section: BudgetCategory? {
        if case .section(let id) = choice { return BudgetCategory.category(id: id) }
        return nil
    }

    private var canSave: Bool {
        switch choice {
        case .none: return false
        case .own: return !(line.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .section: return true
        }
    }

    private var savedContacts: [VendorContact] {
        (store.questionnaire.vendorContacts ?? []).filter {
            !$0.businessName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// The saved vendor contact this line points at, if it still exists.
    private var linkedContact: VendorContact? {
        guard let id = line.vendorContactId else { return nil }
        return store.questionnaire.vendorContacts?.first { $0.id == id }
    }

    /// Saved vendors of this section's kinds that aren't in the budget yet,
    /// offered first so adding one doesn't make a second copy.
    private var vendorPicks: [VendorContact] {
        guard isNew, let section else { return [] }
        return savedContacts.filter {
            section.vendorTypes.contains($0.category)
                && (!budget.containsVendor(id: $0.id) || $0.id == line.vendorContactId)
        }
    }

    private func suggestionText(_ category: BudgetCategory) -> String {
        let share = "Suggested: \(Int(category.percent))% of your budget"
        guard let amount = budget.suggested(for: category) else { return share }
        return "\(share) · \(BudgetFormat.currency(amount))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if choosesCategory {
                        categoryPicker
                    } else if let section {
                        sectionHeader(section)
                    }

                    if let section, section.vendorTypes.count > 1 {
                        VStack(alignment: .leading, spacing: 8) {
                            SubLabel(text: "What kind of vendor?")
                            ChoiceChips(options: section.vendorTypes.map { ($0, $0.label) }, selection: $line.vendorType)
                        }
                    }

                    vendorFields

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Cost")
                        CurrencyField(text: $amountText)
                    }

                    bookedToggle

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Note (optional)")
                        AnswerTextField(placeholder: "Deposit paid, balance due", text: $line.note.orEmpty)
                    }

                    if !isNew {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            confirmDelete = true
                        }) {
                            Label(choice == .own ? "Delete this item" : "Remove this vendor from the budget", systemImage: "trash")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(TimelineStyle.rose)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(TimelineStyle.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isNew ? "Add" : "Save", action: save)
                        .fontWeight(.semibold)
                        .foregroundColor(canSave ? TimelineStyle.rose : TimelineStyle.secondary.opacity(0.5))
                        .disabled(!canSave)
                }
            }
            .confirmationDialog(choice == .own ? "Delete this item?" : "Remove this vendor?",
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                if let contact = linkedContact {
                    Button("Remove from budget only", role: .destructive) {
                        store.deleteBudgetLine(id: line.id)
                        dismiss()
                    }
                    Button("Also delete from Vendor contacts", role: .destructive) {
                        store.deleteBudgetLine(id: line.id)
                        store.deleteVendorContact(id: contact.id)
                        dismiss()
                    }
                } else {
                    Button(choice == .own ? "Delete" : "Remove", role: .destructive) {
                        store.deleteBudgetLine(id: line.id)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if let contact = linkedContact {
                    Text("\(contact.businessName) is also in Vendor contacts on your timeline. Keep them there, or delete them everywhere?")
                }
            }
        }
        .presentationDetents([.large])
    }

    private var navigationTitle: String {
        if choosesCategory { return isNew ? "Add a budget item" : "Edit item" }
        return ""
    }

    // MARK: Pieces

    private func sectionHeader(_ category: BudgetCategory) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(category.label)
                    .font(TimelineStyle.title(28))
                    .foregroundColor(TimelineStyle.ink)
                Text(suggestionText(category))
                    .font(.system(size: 14))
                    .foregroundColor(TimelineStyle.secondary)
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: Constants.Colors.goldMid))
                    .padding(.top, 2)
                Text(category.tip)
                    .font(.system(size: 14))
                    .foregroundColor(TimelineStyle.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(TimelineStyle.cream))
        }
    }

    /// "What is it?": one of the suggested sections, or something of their own.
    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            SubLabel(text: "What is it?")
            Menu {
                ForEach(budget.activeCategories) { category in
                    Button(category.label) { choice = .section(category.id) }
                }
                Divider()
                Button("Something else") { choice = .own }
            } label: {
                HStack {
                    Text(choiceLabel ?? "Choose a category")
                        .font(.system(size: 16))
                        .foregroundColor(choiceLabel == nil ? TimelineStyle.secondary.opacity(0.7) : TimelineStyle.text)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 13))
                        .foregroundColor(TimelineStyle.secondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.3), lineWidth: 1.2))
            }

            if choice == .own {
                AnswerTextField(placeholder: "Name it, e.g. Welcome bags", text: $line.title.orEmpty)
                    .padding(.top, 4)
            } else if let section {
                Text(suggestionText(section))
                    .font(.system(size: 13))
                    .foregroundColor(TimelineStyle.secondary)
            }
        }
    }

    private var choiceLabel: String? {
        switch choice {
        case .none: return nil
        case .own: return "Something else"
        case .section: return section?.label
        }
    }

    private var vendorFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !vendorPicks.isEmpty {
                SubLabel(text: "Your vendors")
                VendorPickList(picks: vendorPicks, selectedId: line.vendorContactId) { contact in
                    HapticManager.shared.buttonTap()
                    if line.vendorContactId == contact.id {
                        clearVendor()
                    } else {
                        choose(contact)
                    }
                }
                .padding(.bottom, 8)
            }

            SubLabel(text: vendorPicks.isEmpty || vendorPicks.contains { $0.id == line.vendorContactId }
                     ? "Vendor" : "Or a new vendor")
            AnswerTextField(placeholder: "Business name", text: $line.vendorName.orEmpty)
            if isNew, line.vendorContactId == nil, let name = line.vendorName,
               let match = store.questionnaire.vendorContact(named: name) {
                Text("\(match.businessName) is already in your vendor contacts. We'll use that one.")
                    .font(.system(size: 12))
                    .foregroundColor(TimelineStyle.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !savedContacts.isEmpty {
                Menu {
                    ForEach(savedContacts) { contact in
                        Button("\(contact.businessName) · \(contact.category.label)") { choose(contact) }
                    }
                } label: {
                    Label("Choose from your vendor contacts", systemImage: "person.crop.rectangle.stack")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(TimelineStyle.rose)
                }
                .padding(.top, 2)
            }

            SubLabel(text: "Email (optional)")
                .padding(.top, 8)
            AnswerTextField(placeholder: "Email address", text: $email)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SubLabel(text: "Phone (optional)")
                .padding(.top, 8)
            AnswerTextField(placeholder: "Phone number", text: $phone)
                .keyboardType(.phonePad)

            Text("Vendors you add here also show in the vendor contacts on your timeline.")
                .font(.system(size: 12))
                .foregroundColor(TimelineStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
    }

    private var bookedToggle: some View {
        Button(action: {
            HapticManager.shared.buttonTap()
            line.isBooked = line.booked ? nil : true
        }) {
            HStack(spacing: 12) {
                Image(systemName: line.booked ? "checkmark.square.fill" : "square")
                    .font(.system(size: 24))
                    .foregroundColor(line.booked ? BudgetPalette.bookedText : TimelineStyle.secondary.opacity(0.6))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Booked")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(TimelineStyle.text)
                    Text("Contract signed or deposit paid")
                        .font(.system(size: 13))
                        .foregroundColor(TimelineStyle.secondary)
                }
                Spacer()
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12).fill(line.booked ? Color(hex: "#E3F1E8") : TimelineStyle.cream))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityAddTraits(line.booked ? .isSelected : [])
    }

    private func choose(_ contact: VendorContact) {
        line.vendorName = contact.businessName
        line.vendorContactId = contact.id
        email = contact.email ?? ""
        phone = contact.phone ?? ""
        if let section, section.vendorTypes.contains(contact.category) {
            line.vendorType = contact.category
        }
    }

    private func clearVendor() {
        line.vendorName = nil
        line.vendorContactId = nil
        email = ""
        phone = ""
    }

    private func save() {
        HapticManager.shared.success()
        var saved = line
        saved.amount = BudgetFormat.parse(amountText)
        let sectionId: String?
        switch choice {
        case .section(let id):
            sectionId = id
            saved.title = nil
        default:
            sectionId = nil
        }
        store.saveBudgetLine(saved, sectionId: sectionId, vendorEmail: email, vendorPhone: phone)
        dismiss()
    }
}

/// Saved vendors to pick from, one per row; the picked one is filled in.
private struct VendorPickList: View {
    let picks: [VendorContact]
    let selectedId: String?
    let onTap: (VendorContact) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(picks) { contact in
                let isSelected = contact.id == selectedId
                Button(action: { onTap(contact) }) {
                    HStack(spacing: 10) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                            .font(.system(size: 18))
                            .foregroundColor(isSelected ? .white : TimelineStyle.rose)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(contact.businessName)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(isSelected ? .white : TimelineStyle.text)
                            Text(contact.category.label)
                                .font(.system(size: 12))
                                .foregroundColor(isSelected ? .white.opacity(0.85) : TimelineStyle.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(isSelected ? TimelineStyle.ink : TimelineStyle.cream))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(TimelineStyle.border, lineWidth: isSelected ? 0 : 1))
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
