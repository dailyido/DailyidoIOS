import SwiftUI

/// The Budget side of the Tools tab: the total, the suggested split by section,
/// what's booked so far, and the couple's own lines.
struct BudgetTrackerView: View {
    @ObservedObject var store: TimelineStore

    private struct LineEditing: Identifiable {
        let id = UUID()
        let line: BudgetLine
        let category: BudgetCategory?
        let isNew: Bool
    }

    @State private var editingTotal = false
    @State private var editingLine: LineEditing?
    @State private var confirmReset = false

    private var q: TimelineQuestionnaire { store.questionnaire }
    private var budget: WeddingBudget { q.budget ?? WeddingBudget() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Wedding budget")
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
                Button(action: startAddingLine) {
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
            BudgetLineEditor(line: editing.line, category: editing.category, isNew: editing.isNew, store: store)
        }
        .confirmationDialog("Reset your budget?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Clear my budget", role: .destructive) {
                store.resetBudget()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This clears your total, amounts and your own items. Your vendor contacts stay.")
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
                    Text(BudgetFormat.currency(total))
                        .font(TimelineStyle.title(40))
                        .foregroundColor(TimelineStyle.ink)

                    BudgetProgressBar(fraction: budget.totalBooked / total, isOver: budget.isOverBudget)

                    HStack(alignment: .top) {
                        stat("BOOKED", BudgetFormat.currency(budget.totalBooked),
                             detail: "\(Int((budget.totalBooked / total * 100).rounded()))% of budget",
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
            Text("Venue & food")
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
            Text("Tap a section to add your vendor and what you've booked.")
                .font(.system(size: 13))
                .foregroundColor(TimelineStyle.secondary)

            VStack(spacing: 0) {
                ForEach(categories.indices, id: \.self) { index in
                    let category = categories[index]
                    let line = budget.entry(for: category)
                    BudgetSectionRow(
                        category: category,
                        line: line,
                        vendorName: q.vendorName(for: line),
                        suggested: budget.suggested(for: category),
                        status: budget.status(for: category)
                    ) {
                        HapticManager.shared.buttonTap()
                        editingLine = LineEditing(line: line, category: category, isNew: false)
                    }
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

            Button(action: startAddingLine) {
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
            editingLine = LineEditing(line: line, category: nil, isNew: false)
        }) {
            HStack(alignment: .top, spacing: 12) {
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

    private func startAddingLine() {
        HapticManager.shared.buttonTap()
        editingLine = LineEditing(line: BudgetLine(title: ""), category: nil, isNew: true)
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
    let line: BudgetLine
    let vendorName: String?
    let suggested: Double?
    let status: BudgetStatus
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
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

                if let vendorName {
                    Text(vendorName)
                        .font(.system(size: 14))
                        .foregroundColor(TimelineStyle.text)
                } else {
                    Text("+ Add vendor")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(TimelineStyle.rose)
                }

                HStack(spacing: 4) {
                    Text(BudgetFormat.currency(line.amount ?? 0))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(TimelineStyle.text)
                    Text(suggested.map { "of \(BudgetFormat.currency($0)) suggested" } ?? "booked")
                        .font(.system(size: 13))
                        .foregroundColor(TimelineStyle.secondary)
                }

                if let suggested {
                    BudgetProgressBar(fraction: (line.amount ?? 0) / suggested, isOver: status == .over)
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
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

private struct BudgetProgressBar: View {
    let fraction: Double
    let isOver: Bool

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(TimelineStyle.border.opacity(0.6))
                Capsule()
                    .fill(isOver ? BudgetPalette.overText.opacity(0.7) : TimelineStyle.rose.opacity(0.75))
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 6)
        .animation(.easeInOut(duration: 0.3), value: fraction)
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
    /// Nil for the couple's own lines.
    let category: BudgetCategory?
    let isNew: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var line: BudgetLine
    @State private var amountText: String
    @State private var confirmDelete = false

    init(line: BudgetLine, category: BudgetCategory?, isNew: Bool, store: TimelineStore) {
        self.store = store
        self.category = category
        self.isNew = isNew
        var line = line
        line.vendorName = store.questionnaire.vendorName(for: line)
        _line = State(initialValue: line)
        _amountText = State(initialValue: line.amount.map(BudgetFormat.plain) ?? "")
    }

    private var budget: WeddingBudget { store.questionnaire.budget ?? WeddingBudget() }

    private var canSave: Bool {
        category != nil || !(line.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var savedContacts: [VendorContact] {
        (store.questionnaire.vendorContacts ?? []).filter {
            !$0.businessName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    private var suggestionText: String? {
        guard let category else { return nil }
        let share = "Suggested: \(Int(category.percent))% of your budget"
        guard let amount = budget.suggested(for: category) else { return share }
        return "\(share) · \(BudgetFormat.currency(amount))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let category {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(category.label)
                                .font(TimelineStyle.title(28))
                                .foregroundColor(TimelineStyle.ink)
                            if let suggestionText {
                                Text(suggestionText)
                                    .font(.system(size: 14))
                                    .foregroundColor(TimelineStyle.secondary)
                            }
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
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            SubLabel(text: "What is it?")
                            AnswerTextField(placeholder: "e.g. Welcome bags", text: $line.title.orEmpty)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Vendor")
                        AnswerTextField(placeholder: "Business name", text: $line.vendorName.orEmpty)
                        if !savedContacts.isEmpty {
                            Menu {
                                ForEach(savedContacts) { contact in
                                    Button("\(contact.businessName) · \(contact.category.label)") {
                                        line.vendorName = contact.businessName
                                        line.vendorContactId = contact.id
                                    }
                                }
                            } label: {
                                Label("Choose from your vendor contacts", systemImage: "person.crop.rectangle.stack")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(TimelineStyle.rose)
                            }
                            .padding(.top, 2)
                        }
                        Text("Vendors you name here also show in the vendor contacts on your timeline.")
                            .font(.system(size: 12))
                            .foregroundColor(TimelineStyle.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Amount booked")
                        CurrencyField(text: $amountText)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        SubLabel(text: "Note (optional)")
                        AnswerTextField(placeholder: "Deposit paid, balance due", text: $line.note.orEmpty)
                    }

                    if let category, budget.entries?[category.id] != nil {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            store.saveBudgetLine(BudgetLine(id: category.id), category: category)
                            dismiss()
                        }) {
                            Label("Clear this section", systemImage: "arrow.counterclockwise")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(TimelineStyle.secondary)
                        }
                        .padding(.top, 4)
                    } else if category == nil && !isNew {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            confirmDelete = true
                        }) {
                            Label("Delete this item", systemImage: "trash")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(TimelineStyle.rose)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "Add a budget item" : (category == nil ? "Edit item" : ""))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(TimelineStyle.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isNew ? "Add" : "Save") {
                        HapticManager.shared.success()
                        var saved = line
                        saved.amount = BudgetFormat.parse(amountText)
                        store.saveBudgetLine(saved, category: category)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(canSave ? TimelineStyle.rose : TimelineStyle.secondary.opacity(0.5))
                    .disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this item?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    store.deleteBudgetLine(id: line.id)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
    }
}
