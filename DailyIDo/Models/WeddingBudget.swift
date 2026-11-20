import Foundation

// MARK: - Budget Tracker
//
// The couple's wedding budget. The suggested sections (labels, percentages and
// tips) ship with the app and mirror thedailyido.com/budgettracker; only the
// couple's own numbers, vendors and added lines are stored. The budget rides in
// `TimelineQuestionnaire.budget`, so it syncs through `wedding_timelines`
// alongside the vendor contacts it links to.

/// Whether the venue quotes food, drink and rentals together, or the couple is
/// bringing in catering (a tent, or a venue without its own kitchen).
enum BudgetVenueSetup: String, Codable, CaseIterable {
    case venue, tent

    var label: String {
        switch self {
        case .venue: return "Venue"
        case .tent: return "Tent or venue needing catering"
        }
    }
}

/// One suggested section of the budget.
struct BudgetCategory: Identifiable, Equatable {
    let id: String
    let label: String
    /// Suggested share of the total budget, in percent.
    let percent: Double
    let tip: String
    /// The kind of vendor contact created when the couple names this section's vendor.
    let vendorCategory: VendorCategory
    /// Shown only for this venue setup. Nil shows for both.
    var setup: BudgetVenueSetup? = nil

    static func active(for setup: BudgetVenueSetup) -> [BudgetCategory] {
        all.filter { $0.setup == nil || $0.setup == setup }
    }

    static func category(id: String) -> BudgetCategory? {
        all.first { $0.id == id }
    }

    static let all: [BudgetCategory] = [
        BudgetCategory(
            id: "venue-food-combined", label: "Venue, Food & Beverage", percent: 50,
            tip: "The single largest line item. Venue rental, catering, bar service, and cake are often quoted together. Ask venues for all-inclusive packages to simplify comparison.",
            vendorCategory: .venue, setup: .venue),
        BudgetCategory(
            id: "catering-bar", label: "Catering & Beverage", percent: 25,
            tip: "Per-head catering costs vary widely by region ($85–$250+). Open bar adds $45–$100/person. Ask about minimums and service charges, which can add 22–25%.",
            vendorCategory: .caterer, setup: .tent),
        BudgetCategory(
            id: "rentals", label: "Rentals", percent: 15,
            tip: "Covers tables, chairs, linens, china, glassware, and any specialty furniture or lounge pieces. Rental costs add up quickly for tented weddings where nothing is provided by the venue.",
            vendorCategory: .rentals, setup: .tent),
        BudgetCategory(
            id: "venue", label: "Venue", percent: 10,
            tip: "Venue rental ranges from $2k (restaurant buyout) to $20k+ (estate). Off-peak dates (Friday, Sunday, January–March) can cut venue cost by 20–40%.",
            vendorCategory: .venue, setup: .tent),
        BudgetCategory(
            id: "floral-decor", label: "Floral Design & Decor", percent: 12,
            tip: "Greenery-forward arrangements and dried florals can reduce this significantly. Ceremony arch, centerpieces, and personal flowers (bouquet, bouts) are the big-ticket items.",
            vendorCategory: .florist),
        BudgetCategory(
            id: "music", label: "Music", percent: 9,
            tip: "A live band typically costs $5k–$15k; a DJ runs $1.5k–$4k. The 9% default assumes a live band — adjust down to ~2% if you're going the DJ route.",
            vendorCategory: .band),
        BudgetCategory(
            id: "photo-video", label: "Photographer & Videographer", percent: 8,
            tip: "Photos and video are among the few things you keep forever. A photographer-only package runs $3k–$7k; adding videography adds $2k–$5k. Book 12–18 months out.",
            vendorCategory: .photographer),
        BudgetCategory(
            id: "attire", label: "Attire, Rings & Beauty", percent: 8,
            tip: "Includes wedding dress, alterations, suit/tux rental or purchase, rings, hair, and makeup. Sample sales and trunk shows can yield 30–50% off bridal gowns.",
            vendorCategory: .attire),
        BudgetCategory(
            id: "planner", label: "Wedding Planner", percent: 8,
            tip: "A full-service planner (8–12% of total budget) vs. a day-of coordinator ($1k–$3k flat). A good planner often saves their own fee through vendor relationships.",
            vendorCategory: .planner),
        BudgetCategory(
            id: "transportation", label: "Transportation", percent: 2,
            tip: "Covers getting-ready vehicles, ceremony-to-reception shuttle, and the couple's getaway car. Vintage cars and trolleys are popular splurges in this category. This could cost more depending on your guest count and if you choose to offer transportation for your guests.",
            vendorCategory: .transportation),
        BudgetCategory(
            id: "stationery", label: "Stationery", percent: 2,
            tip: "Save-the-dates, invitations, menus, programs, and signage. Digital save-the-dates and a rented chalkboard for day-of signage can significantly reduce this.",
            vendorCategory: .stationery),
        BudgetCategory(
            id: "officiant", label: "Officiant", percent: 1,
            tip: "A professional officiant costs $300–$800. Having a close friend get ordained through the Universal Life Church is free (just check your state's legal requirements first).",
            vendorCategory: .officiant),
    ]
}

/// What the couple entered for a suggested section, or a line they added.
struct BudgetLine: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    /// Only for lines the couple added; suggested sections use their label.
    var title: String?
    /// Amount booked.
    var amount: Double?
    var vendorName: String?
    /// The matching entry in `TimelineQuestionnaire.vendorContacts`.
    var vendorContactId: String?
    var note: String?

    var isEmpty: Bool {
        amount == nil && vendorName == nil && vendorContactId == nil && note == nil
    }
}

enum BudgetStatus: Equatable {
    case notStarted, inProgress, booked, over

    var label: String {
        switch self {
        case .notStarted: return "Not started"
        case .inProgress: return "In progress"
        case .booked: return "Booked"
        case .over: return "Over budget"
        }
    }
}

struct WeddingBudget: Codable, Equatable {
    var total: Double?
    var setup: BudgetVenueSetup?
    /// The couple's entries for suggested sections, keyed by `BudgetCategory.id`.
    var entries: [String: BudgetLine]?
    var customLines: [BudgetLine]?

    var resolvedSetup: BudgetVenueSetup { setup ?? .venue }
    var activeCategories: [BudgetCategory] { BudgetCategory.active(for: resolvedSetup) }

    func entry(for category: BudgetCategory) -> BudgetLine {
        entries?[category.id] ?? BudgetLine(id: category.id)
    }

    /// Nil until the couple sets a total.
    func suggested(for category: BudgetCategory) -> Double? {
        guard let total, total > 0 else { return nil }
        return total * category.percent / 100
    }

    /// Booked across the sections for the current venue setup plus the couple's own lines.
    /// Sections hidden by the other setup don't count.
    var totalBooked: Double {
        let sections = activeCategories.reduce(0) { $0 + (entry(for: $1).amount ?? 0) }
        let custom = (customLines ?? []).reduce(0) { $0 + ($1.amount ?? 0) }
        return sections + custom
    }

    /// Negative when over budget. Nil until the couple sets a total.
    var remaining: Double? {
        guard let total, total > 0 else { return nil }
        return total - totalBooked
    }

    var isOverBudget: Bool { (remaining ?? 0) < 0 }

    /// Same rules as the website: under the suggestion is "in progress", at it is
    /// "booked", past it is "over budget".
    func status(for category: BudgetCategory) -> BudgetStatus {
        let actual = entry(for: category).amount ?? 0
        guard actual > 0 else { return .notStarted }
        guard let suggested = suggested(for: category) else { return .booked }
        if actual > suggested { return .over }
        return actual < suggested ? .inProgress : .booked
    }
}

extension WeddingBudget {
    /// Clears a deleted vendor contact from every line that named it.
    mutating func unlinkVendor(id: String) {
        func unlink(_ line: inout BudgetLine) {
            guard line.vendorContactId == id else { return }
            line.vendorContactId = nil
            line.vendorName = nil
        }
        if var entries {
            for key in entries.keys { unlink(&entries[key]!) }
            self.entries = entries.filter { !$0.value.isEmpty }
            if self.entries?.isEmpty == true { self.entries = nil }
        }
        if var customLines {
            for index in customLines.indices { unlink(&customLines[index]) }
            self.customLines = customLines
        }
    }
}

extension TimelineQuestionnaire {
    /// The vendor shown on a budget line: the linked contact's current name
    /// (it may have been edited on the timeline), else what was typed.
    func vendorName(for line: BudgetLine) -> String? {
        if let id = line.vendorContactId,
           let contact = vendorContacts?.first(where: { $0.id == id }) {
            let name = contact.businessName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { return name }
        }
        return line.vendorName
    }
}
