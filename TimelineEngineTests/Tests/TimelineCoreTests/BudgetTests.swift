import XCTest
@testable import TimelineCore

final class BudgetTests: XCTestCase {
    private func line(_ amount: Double?, booked: Bool = false, vendor: String? = nil, contact: String? = nil,
                      id: String = UUID().uuidString) -> BudgetLine {
        BudgetLine(id: id, amount: amount, vendorName: vendor, vendorContactId: contact, isBooked: booked ? true : nil)
    }

    func testSuggestedAmountsNeedATotal() {
        var budget = WeddingBudget()
        let floral = BudgetCategory.category(id: "floral-decor")!
        XCTAssertNil(budget.suggested(for: floral))
        XCTAssertNil(budget.remaining)
        budget.total = 50_000
        XCTAssertEqual(budget.suggested(for: floral), 6_000)
    }

    func testVenueSetupPicksSections() {
        let venue = BudgetCategory.active(for: .venue).map(\.id)
        XCTAssertTrue(venue.contains("venue-food-combined"))
        XCTAssertFalse(venue.contains("catering-bar"))
        XCTAssertEqual(venue.count, 9)

        let tent = BudgetCategory.active(for: .tent).map(\.id)
        XCTAssertFalse(tent.contains("venue-food-combined"))
        XCTAssertTrue(tent.contains("catering-bar") && tent.contains("rentals") && tent.contains("venue"))
        XCTAssertEqual(tent.count, 11)
    }

    func testTotalsCountOnlyTheActiveSetupPlusOwnLines() {
        var budget = WeddingBudget(total: 40_000)
        budget.sections = [
            "venue-food-combined": [line(20_000, booked: true)],
            "catering-bar": [line(9_000)],
            "music": [line(3_000, booked: true)],
        ]
        budget.customLines = [BudgetLine(title: "Favors", amount: 500)]
        XCTAssertEqual(budget.totalPlanned, 23_500)
        XCTAssertEqual(budget.totalBooked, 23_000, "only checked lines count as booked")
        XCTAssertEqual(budget.remaining, 16_500, "remaining counts everything planned")

        budget.setup = .tent
        XCTAssertEqual(budget.totalPlanned, 12_500)
        XCTAssertFalse(budget.isOverBudget)

        budget.total = 10_000
        XCTAssertTrue(budget.isOverBudget)
        XCTAssertEqual(budget.remaining, -2_500)
    }

    func testBookedOnlyWhenEveryVendorIsChecked() {
        var budget = WeddingBudget(total: 100_000)
        let music = BudgetCategory.category(id: "music")!   // 9% → $9,000
        XCTAssertEqual(budget.status(for: music), .notStarted)

        budget.sections = ["music": [line(9_000)]]
        XCTAssertEqual(budget.status(for: music), .inProgress, "hitting the suggestion isn't booked by itself")

        budget.sections = ["music": [line(4_000, booked: true)]]
        XCTAssertEqual(budget.status(for: music), .booked)

        budget.sections = ["music": [line(4_000, booked: true), line(1_500)]]
        XCTAssertEqual(budget.status(for: music), .inProgress, "the DJ isn't booked yet")

        budget.sections = ["music": [line(6_000, booked: true), line(4_000, booked: true)]]
        XCTAssertEqual(budget.status(for: music), .over, "over the suggestion wins")

        budget.total = nil
        XCTAssertEqual(budget.status(for: music), .booked)
    }

    func testSectionsHoldSeveralVendors() {
        var budget = WeddingBudget(total: 50_000)
        let photo = BudgetCategory.category(id: "photo-video")!
        var photographer = line(4_000, vendor: "Lens & Light")
        photographer.vendorType = .photographer
        var videographer = line(2_500, vendor: "Reel Love")
        videographer.vendorType = .videographer
        budget.save(photographer, in: photo.id)
        budget.save(videographer, in: photo.id)
        XCTAssertEqual(budget.lines(in: photo).map(\.vendorName), ["Lens & Light", "Reel Love"])
        XCTAssertEqual(budget.amount(in: photo), 6_500)

        // Editing keeps its place.
        photographer.amount = 4_200
        budget.save(photographer, in: photo.id)
        XCTAssertEqual(budget.lines(in: photo).first?.amount, 4_200)

        // Moving it to the couple's own lines.
        budget.save(photographer, in: nil)
        XCTAssertEqual(budget.lines(in: photo).count, 1)
        XCTAssertEqual(budget.customLines?.count, 1)
        XCTAssertEqual(budget.sectionId(ofLine: photographer.id), .some(nil))

        budget.removeLine(id: videographer.id)
        XCTAssertNil(budget.sections, "empty sections are dropped")
    }

    func testVendorTypesFindTheirSection() {
        XCTAssertEqual(BudgetCategory.sectionId(for: .dj, setup: .venue), "music")
        XCTAssertEqual(BudgetCategory.sectionId(for: .makeup, setup: .venue), "attire")
        XCTAssertEqual(BudgetCategory.sectionId(for: .caterer, setup: .venue), "venue-food-combined")
        XCTAssertEqual(BudgetCategory.sectionId(for: .caterer, setup: .tent), "catering-bar")
        XCTAssertEqual(BudgetCategory.sectionId(for: .venue, setup: .tent), "venue")
        XCTAssertNil(BudgetCategory.sectionId(for: .photoBooth, setup: .venue))
        XCTAssertNil(BudgetCategory.sectionId(for: .other, setup: .venue))
    }

    func testDeletingAVendorUnlinksItsLines() {
        var budget = WeddingBudget()
        budget.sections = [
            "floral-decor": [line(nil, vendor: "Lilac & Lace", contact: "c1")],
            "music": [line(3_000, vendor: "The Band", contact: "c2")],
        ]
        budget.customLines = [BudgetLine(title: "Extra flowers", vendorName: "Lilac & Lace", vendorContactId: "c1")]
        XCTAssertTrue(budget.containsVendor(id: "c1"))
        budget.unlinkVendor(id: "c1")
        XCTAssertNil(budget.sections?["floral-decor"], "a line that was only the vendor is dropped")
        XCTAssertEqual(budget.sections?["music"]?.first?.vendorContactId, "c2")
        XCTAssertNil(budget.customLines?.first?.vendorName)
        XCTAssertEqual(budget.customLines?.first?.title, "Extra flowers")
        XCTAssertFalse(budget.containsVendor(id: "c1"))
    }

    func testLineShowsTheContactsCurrentName() {
        var q = TimelineQuestionnaire()
        q.vendorContacts = [VendorContact(id: "c1", category: .florist, businessName: "Lilac and Lace Florals")]
        XCTAssertEqual(q.vendorName(for: line(nil, vendor: "Lilac", contact: "c1")), "Lilac and Lace Florals")
        XCTAssertEqual(q.vendorName(for: line(nil, vendor: "The Band", contact: "gone")), "The Band")
    }

    func testBudgetRoundTripsInTheQuestionnaire() throws {
        var q = TimelineQuestionnaire()
        q.budget = WeddingBudget(total: 30_000, setup: .tent, sections: ["rentals": [line(4_500, booked: true)]],
                                 customLines: [BudgetLine(title: "Honeymoon", amount: 6_000)])
        let decoded = try JSONDecoder().decode(TimelineQuestionnaire.self, from: JSONEncoder().encode(q))
        XCTAssertEqual(decoded.budget, q.budget)

        // Timelines saved before the budget existed still load.
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(TimelineQuestionnaire())) as! [String: Any]
        old.removeValue(forKey: "budget")
        let legacy = try JSONDecoder().decode(TimelineQuestionnaire.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertNil(legacy.budget)
    }

    func testOneLinePerSectionBudgetsCarryOver() throws {
        let json = """
        {"total": 50000, "entries": {"music": {"id": "music", "amount": 6000, "vendorName": "Starlight Band"},
                                     "floral-decor": {"id": "floral-decor"}}}
        """
        let budget = try JSONDecoder().decode(WeddingBudget.self, from: Data(json.utf8))
        XCTAssertEqual(budget.sections?["music"]?.first?.vendorName, "Starlight Band")
        XCTAssertNil(budget.sections?["floral-decor"], "empty old entries are dropped")
        let saved = String(data: try JSONEncoder().encode(budget), encoding: .utf8) ?? ""
        XCTAssertFalse(saved.contains("entries"))
    }

    // MARK: - One shared vendor list

    func testResetKeepsVendorsWithNoCost() {
        let contacts = [
            VendorContact(id: "c1", category: .florist, businessName: "Lilac & Lace"),
            VendorContact(id: "c2", category: .dj, businessName: "DJ Sam"),
            VendorContact(id: "c3", category: .photographer, businessName: "Lens & Light"),  // timeline only
            VendorContact(id: "c4", category: .photoBooth, businessName: "Snap Booth"),     // no section
        ]
        var budget = WeddingBudget(total: 40_000, setup: .tent)
        var dj = BudgetLine(amount: 2_000, vendorName: "DJ Sam", vendorContactId: "c2", vendorType: .dj, isBooked: true, note: "Paid")
        dj.id = "dj"
        budget.sections = [
            "floral-decor": [line(3_000, booked: true, vendor: "Lilac & Lace", contact: "c1"), line(500)],
            "music": [dj],
        ]
        budget.customLines = [BudgetLine(title: "Favors", amount: 400)]

        let fresh = budget.clearingMoney(contacts: contacts)!
        XCTAssertNil(fresh.total)
        XCTAssertEqual(fresh.setup, .tent, "the venue setup isn't money")
        XCTAssertNil(fresh.customLines)
        XCTAssertEqual(fresh.totalPlanned, 0)
        XCTAssertEqual(fresh.sections?["floral-decor"]?.map(\.vendorContactId), ["c1"], "the unnamed cost goes")
        let keptDJ = fresh.sections?["music"]?.first
        XCTAssertEqual(keptDJ?.id, "dj")
        XCTAssertEqual(keptDJ?.vendorType, .dj)
        XCTAssertNil(keptDJ?.amount)
        XCTAssertFalse(keptDJ?.booked ?? true)
        XCTAssertNil(keptDJ?.note)
        XCTAssertEqual(fresh.sections?["photo-video"]?.first?.vendorContactId, "c3", "timeline-only vendors join their section")
        XCTAssertFalse(fresh.containsVendor(id: "c4"))

        XCTAssertNil(WeddingBudget(total: 10_000).clearingMoney(contacts: []), "nothing left means no budget")
    }

    func testTypingASavedVendorsNameLinksToIt() {
        var q = TimelineQuestionnaire()
        q.vendorContacts = [VendorContact(id: "c1", category: .florist, businessName: "Lilac & Lace", phone: "555-0100")]
        var newLine = BudgetLine(vendorName: "  lilac &  LACE ")
        q.linkVendor(&newLine, defaultType: .florist, email: nil, phone: nil)
        XCTAssertEqual(newLine.vendorContactId, "c1")
        XCTAssertEqual(q.vendorContacts?.count, 1, "no second copy")
        XCTAssertEqual(q.vendorContacts?.first?.phone, "555-0100", "blank fields don't wipe saved details")

        var other = BudgetLine(vendorName: "Bloom Co")
        q.linkVendor(&other, defaultType: .florist, email: "hi@bloom.co", phone: nil)
        XCTAssertEqual(q.vendorContacts?.count, 2)
        XCTAssertEqual(q.vendorContacts?.last?.email, "hi@bloom.co")
        XCTAssertEqual(q.vendorContact(named: "BLOOM CO")?.id, other.vendorContactId)

        // Renaming a linked line to another saved vendor's name moves the link.
        let bloomId = other.vendorContactId
        other.vendorName = "Lilac & Lace"
        q.linkVendor(&other, defaultType: .florist, email: nil, phone: nil)
        XCTAssertEqual(other.vendorContactId, "c1")
        XCTAssertEqual(q.vendorContacts?.first(where: { $0.id == bloomId })?.businessName, "Bloom Co",
                       "the other vendor isn't renamed")
    }
}
