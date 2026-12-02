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
    /// The kinds of vendor that belong in this section, most likely first. A
    /// vendor the couple names here is saved as a contact of the type they
    /// tag it with (the first type if there's only one).
    let vendorTypes: [VendorCategory]
    /// Shown only for this venue setup. Nil shows for both.
    var setup: BudgetVenueSetup? = nil

    var defaultVendorType: VendorCategory { vendorTypes.first ?? .other }

    static func active(for setup: BudgetVenueSetup) -> [BudgetCategory] {
        all.filter { $0.setup == nil || $0.setup == setup }
    }

    static func category(id: String) -> BudgetCategory? {
        all.first { $0.id == id }
    }

    /// The section a vendor of this type lands in for the current setup, so a
    /// vendor added on the timeline shows up in the budget. Nil for types that
    /// don't belong to a suggested section (photo booth, other).
    static func sectionId(for type: VendorCategory, setup: BudgetVenueSetup) -> String? {
        active(for: setup).first { $0.vendorTypes.contains(type) }?.id
    }

    static let all: [BudgetCategory] = [
        BudgetCategory(
            id: "venue-food-combined", label: "Venue, Food & Beverage", percent: 50,
            tip: "The single largest line item. Venue rental, catering, bar service, and cake are often quoted together. Ask venues for all-inclusive packages to simplify comparison.",
            vendorTypes: [.venue, .caterer, .bakery], setup: .venue),
        BudgetCategory(
            id: "catering-bar", label: "Catering & Beverage", percent: 25,
            tip: "Per-head catering costs vary widely by region ($85–$250+). Open bar adds $45–$100/person. Ask about minimums and service charges, which can add 22–25%.",
            vendorTypes: [.caterer, .bakery], setup: .tent),
        BudgetCategory(
            id: "rentals", label: "Rentals", percent: 15,
            tip: "Covers tables, chairs, linens, china, glassware, and any specialty furniture or lounge pieces. Rental costs add up quickly for tented weddings where nothing is provided by the venue.",
            vendorTypes: [.rentals], setup: .tent),
        BudgetCategory(
            id: "venue", label: "Venue", percent: 10,
            tip: "Venue rental ranges from $2k (restaurant buyout) to $20k+ (estate). Off-peak dates (Friday, Sunday, January–March) can cut venue cost by 20–40%.",
            vendorTypes: [.venue], setup: .tent),
        BudgetCategory(
            id: "floral-decor", label: "Floral Design & Decor", percent: 12,
            tip: "Greenery-forward arrangements and dried florals can reduce this significantly. Ceremony arch, centerpieces, and personal flowers (bouquet, bouts) are the big-ticket items.",
            vendorTypes: [.florist]),
        BudgetCategory(
            id: "music", label: "Music", percent: 9,
            tip: "A live band typically costs $5k–$15k; a DJ runs $1.5k–$4k. The 9% default assumes a live band — adjust down to ~2% if you're going the DJ route.",
            vendorTypes: [.band, .dj, .ceremonyMusicians]),
        BudgetCategory(
            id: "photo-video", label: "Photographer & Videographer", percent: 8,
            tip: "Photos and video are among the few things you keep forever. A photographer-only package runs $3k–$7k; adding videography adds $2k–$5k. Book 12–18 months out.",
            vendorTypes: [.photographer, .videographer]),
        BudgetCategory(
            id: "attire", label: "Attire, Rings & Beauty", percent: 8,
            tip: "Includes wedding dress, alterations, suit/tux rental or purchase, rings, hair, and makeup. Sample sales and trunk shows can yield 30–50% off bridal gowns.",
            vendorTypes: [.attire, .rings, .hair, .makeup]),
        BudgetCategory(
            id: "planner", label: "Wedding Planner", percent: 8,
            tip: "A full-service planner (8–12% of total budget) vs. a day-of coordinator ($1k–$3k flat). A good planner often saves their own fee through vendor relationships.",
            vendorTypes: [.planner]),
        BudgetCategory(
            id: "transportation", label: "Transportation", percent: 2,
            tip: "Covers getting-ready vehicles, ceremony-to-reception shuttle, and the couple's getaway car. Vintage cars and trolleys are popular splurges in this category. This could cost more depending on your guest count and if you choose to offer transportation for your guests.",
            vendorTypes: [.transportation]),
        BudgetCategory(
            id: "stationery", label: "Stationery", percent: 2,
            tip: "Save-the-dates, invitations, menus, programs, and signage. Digital save-the-dates and a rented chalkboard for day-of signage can significantly reduce this.",
            vendorTypes: [.stationery]),
        BudgetCategory(
            id: "officiant", label: "Officiant", percent: 1,
            tip: "A professional officiant costs $300–$800. Having a close friend get ordained through the Universal Life Church is free (just check your state's legal requirements first).",
            vendorTypes: [.officiant]),
    ]
}

/// One vendor (or cost) in a suggested section, or a line the couple added.
struct BudgetLine: Codable, Equatable, Identifiable {
    var id: String = UUID().uuidString
    /// Only for lines the couple added; section lines go by their vendor.
    var title: String?
    var amount: Double?
    var vendorName: String?
    /// The matching entry in `TimelineQuestionnaire.vendorContacts`.
    var vendorContactId: String?
    /// What kind of vendor this is, for sections that hold more than one kind
    /// (photographer or videographer, band or DJ).
    var vendorType: VendorCategory?
    /// The couple checked "Booked" (contract signed or deposit paid).
    var isBooked: Bool?
    var note: String?

    var booked: Bool { isBooked == true }

    var isEmpty: Bool {
        amount == nil && vendorName == nil && vendorContactId == nil && note == nil && !booked
            && (title ?? "").isEmpty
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

struct WeddingBudget: Equatable {
    var total: Double?
    var setup: BudgetVenueSetup?
    /// The vendors in each suggested section, keyed by `BudgetCategory.id`.
    var sections: [String: [BudgetLine]]?
    /// Lines the couple added that aren't part of a suggested section.
    var customLines: [BudgetLine]?

    init(total: Double? = nil, setup: BudgetVenueSetup? = nil,
         sections: [String: [BudgetLine]]? = nil, customLines: [BudgetLine]? = nil) {
        self.total = total
        self.setup = setup
        self.sections = sections
        self.customLines = customLines
    }

    var resolvedSetup: BudgetVenueSetup { setup ?? .venue }
    var activeCategories: [BudgetCategory] { BudgetCategory.active(for: resolvedSetup) }

    func lines(in category: BudgetCategory) -> [BudgetLine] {
        sections?[category.id] ?? []
    }

    func amount(in category: BudgetCategory) -> Double {
        lines(in: category).reduce(0) { $0 + ($1.amount ?? 0) }
    }

    /// Nil until the couple sets a total.
    func suggested(for category: BudgetCategory) -> Double? {
        guard let total, total > 0 else { return nil }
        return total * category.percent / 100
    }

    /// Lines that count toward the total: the current setup's sections plus the
    /// couple's own lines. Sections hidden by the other setup don't count.
    private var countedLines: [BudgetLine] {
        activeCategories.flatMap { lines(in: $0) } + (customLines ?? [])
    }

    /// Everything with an amount, booked or not.
    var totalPlanned: Double { countedLines.reduce(0) { $0 + ($1.amount ?? 0) } }

    /// Only lines the couple marked booked.
    var totalBooked: Double { countedLines.filter(\.booked).reduce(0) { $0 + ($1.amount ?? 0) } }

    /// Negative when over budget. Nil until the couple sets a total.
    var remaining: Double? {
        guard let total, total > 0 else { return nil }
        return total - totalPlanned
    }

    var isOverBudget: Bool { (remaining ?? 0) < 0 }

    /// Over the suggestion is "over budget" whatever else is true. Otherwise a
    /// section is "booked" only once every vendor in it is checked booked, and
    /// "in progress" as soon as anything is entered.
    func status(for category: BudgetCategory) -> BudgetStatus {
        let entered = lines(in: category).filter { !$0.isEmpty }
        guard !entered.isEmpty else { return .notStarted }
        if let suggested = suggested(for: category), amount(in: category) > suggested { return .over }
        return entered.allSatisfy(\.booked) ? .booked : .inProgress
    }

    /// Which section a line lives in: a section id, `.some(nil)` for the
    /// couple's own lines, or nil if it isn't saved yet.
    func sectionId(ofLine id: String) -> String?? {
        if let match = sections?.first(where: { $0.value.contains { $0.id == id } }) { return .some(match.key) }
        if customLines?.contains(where: { $0.id == id }) == true { return .some(nil) }
        return nil
    }

    func containsVendor(id: String) -> Bool {
        let sectionLines = (sections ?? [:]).values.flatMap { $0 }
        return (sectionLines + (customLines ?? [])).contains { $0.vendorContactId == id }
    }
}

extension WeddingBudget {
    /// Saves a line into a section (or the couple's own lines when nil). An
    /// edit keeps its place; a line moved to another section goes to the end.
    /// Empty lines are dropped.
    mutating func save(_ line: BudgetLine, in sectionId: String?) {
        let current = self.sectionId(ofLine: line.id)
        if let current, current == sectionId {
            if let sectionId, let index = sections?[sectionId]?.firstIndex(where: { $0.id == line.id }) {
                sections?[sectionId]?[index] = line
            } else if sectionId == nil, let index = customLines?.firstIndex(where: { $0.id == line.id }) {
                customLines?[index] = line
            }
        } else {
            removeLine(id: line.id)
            if let sectionId {
                var all = sections ?? [:]
                all[sectionId, default: []].append(line)
                sections = all
            } else {
                customLines = (customLines ?? []) + [line]
            }
        }
        if line.isEmpty { removeLine(id: line.id) }
        tidy()
    }

    mutating func removeLine(id: String) {
        if var all = sections {
            for key in all.keys { all[key]?.removeAll { $0.id == id } }
            sections = all
        }
        customLines?.removeAll { $0.id == id }
        tidy()
    }

    /// For a deleted vendor contact: lines that were only that vendor go away;
    /// lines with an amount, note or booked check keep those and lose the name.
    mutating func unlinkVendor(id: String) {
        func unlink(_ lines: [BudgetLine]) -> [BudgetLine] {
            lines.compactMap { line in
                guard line.vendorContactId == id else { return line }
                var line = line
                line.vendorContactId = nil
                line.vendorName = nil
                return line.isEmpty ? nil : line
            }
        }
        sections = sections?.mapValues(unlink)
        customLines = customLines.map(unlink)
        tidy()
    }

    /// "Reset budget" without losing vendors: a fresh budget where every vendor
    /// stays in its section with no cost, booked check or note. Vendors saved
    /// only on the timeline join their section too, so the budget lists every
    /// vendor and re-adding one doesn't make a second copy. The couple's own
    /// items and the total are cleared; the venue setup is kept.
    func clearingMoney(contacts: [VendorContact]) -> WeddingBudget? {
        var fresh = WeddingBudget(setup: setup)
        let contactIds = Set(contacts.map(\.id))
        var placed = Set<String>()
        for (sectionId, lines) in sections ?? [:] {
            for line in lines {
                let linked = line.vendorContactId.map(contactIds.contains) ?? false
                guard linked || line.vendorName != nil else { continue }
                if let id = line.vendorContactId {
                    guard !placed.contains(id) else { continue }
                    placed.insert(id)
                }
                fresh.save(BudgetLine(id: line.id, vendorName: line.vendorName,
                                      vendorContactId: linked ? line.vendorContactId : nil,
                                      vendorType: line.vendorType), in: sectionId)
            }
        }
        for contact in contacts where !placed.contains(contact.id) {
            let name = contact.businessName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty,
                  let sectionId = BudgetCategory.sectionId(for: contact.category, setup: resolvedSetup) else { continue }
            fresh.save(BudgetLine(vendorName: name, vendorContactId: contact.id, vendorType: contact.category),
                       in: sectionId)
        }
        return fresh == WeddingBudget() ? nil : fresh
    }

    private mutating func tidy() {
        sections = sections?.filter { !$0.value.isEmpty }
        if sections?.isEmpty == true { sections = nil }
        if customLines?.isEmpty == true { customLines = nil }
    }
}

// MARK: - Saved format

extension WeddingBudget: Codable {
    private enum CodingKeys: String, CodingKey {
        case total, setup, sections, customLines
        /// Builds before 1.5 (8) kept one line per section.
        case entries
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        total = try container.decodeIfPresent(Double.self, forKey: .total)
        setup = try container.decodeIfPresent(BudgetVenueSetup.self, forKey: .setup)
        customLines = try container.decodeIfPresent([BudgetLine].self, forKey: .customLines)
        var sections = try container.decodeIfPresent([String: [BudgetLine]].self, forKey: .sections) ?? [:]
        if let entries = try container.decodeIfPresent([String: BudgetLine].self, forKey: .entries) {
            for (key, line) in entries where sections[key] == nil && !line.isEmpty {
                sections[key] = [line]
            }
        }
        self.sections = sections.isEmpty ? nil : sections
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(total, forKey: .total)
        try container.encodeIfPresent(setup, forKey: .setup)
        try container.encodeIfPresent(sections, forKey: .sections)
        try container.encodeIfPresent(customLines, forKey: .customLines)
    }
}

extension TimelineQuestionnaire {
    /// The vendor shown on a budget line: the linked contact's current name
    /// (it may have been edited on the timeline), else what was typed.
    func vendorName(for line: BudgetLine) -> String? {
        vendorContact(for: line).flatMap { contact in
            let name = contact.businessName.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? nil : name
        } ?? line.vendorName
    }

    func vendorContact(for line: BudgetLine) -> VendorContact? {
        guard let id = line.vendorContactId else { return nil }
        return vendorContacts?.first { $0.id == id }
    }
}

extension TimelineQuestionnaire {
    /// Vendor names match ignoring case and extra spaces.
    static func vendorKey(_ name: String) -> String {
        name.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The saved vendor with this name, if there is one.
    func vendorContact(named name: String) -> VendorContact? {
        let key = Self.vendorKey(name)
        guard !key.isEmpty else { return nil }
        return vendorContacts?.first { Self.vendorKey($0.businessName) == key }
    }

    /// Points a budget line at its vendor contact so the budget and the
    /// timeline share one vendor list. A name that matches a saved vendor links
    /// to it rather than making a second copy. `email` and `phone` are already
    /// trimmed (nil when blank).
    mutating func linkVendor(_ line: inout BudgetLine, defaultType: VendorCategory?, email: String?, phone: String?) {
        guard let name = line.vendorName else {
            line.vendorContactId = nil
            return
        }
        var contacts = vendorContacts ?? []
        let type = line.vendorType ?? defaultType
        let key = Self.vendorKey(name)
        let linked = line.vendorContactId.flatMap { id in contacts.firstIndex { $0.id == id } }
        let sameName = contacts.firstIndex { Self.vendorKey($0.businessName) == key }

        let index: Int
        var matchedByName = false
        if let linked, Self.vendorKey(contacts[linked].businessName) == key {
            contacts[linked].businessName = name
            index = linked
        } else if let sameName {
            // Already saved (say, on the timeline): use that one.
            index = sameName
            matchedByName = true
        } else if let linked, !contacts[linked].hasDetails {
            // A bare name fix: rename in place.
            contacts[linked].businessName = name
            index = linked
        } else {
            // A different vendor: start a new contact rather than renaming the old one.
            contacts.append(VendorContact(category: type ?? .other, businessName: name))
            index = contacts.count - 1
        }

        if let type, !matchedByName || contacts[index].category == .other {
            contacts[index].category = type
        }
        if matchedByName {
            // Don't wipe details saved on the timeline with blank fields.
            if let email { contacts[index].email = email }
            if let phone { contacts[index].phone = phone }
        } else {
            contacts[index].email = email
            contacts[index].phone = phone
        }
        line.vendorContactId = contacts[index].id
        vendorContacts = contacts
    }
}
