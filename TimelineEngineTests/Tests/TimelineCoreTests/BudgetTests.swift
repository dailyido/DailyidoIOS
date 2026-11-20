import XCTest
@testable import TimelineCore

final class BudgetTests: XCTestCase {
    private func line(_ id: String, _ amount: Double?, vendor: String? = nil, contact: String? = nil) -> BudgetLine {
        BudgetLine(id: id, amount: amount, vendorName: vendor, vendorContactId: contact)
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
        budget.entries = [
            "venue-food-combined": line("venue-food-combined", 20_000),
            "catering-bar": line("catering-bar", 9_000),
            "music": line("music", 3_000),
        ]
        budget.customLines = [BudgetLine(title: "Favors", amount: 500)]
        XCTAssertEqual(budget.totalBooked, 23_500)
        XCTAssertEqual(budget.remaining, 16_500)

        budget.setup = .tent
        XCTAssertEqual(budget.totalBooked, 12_500)
        XCTAssertFalse(budget.isOverBudget)

        budget.total = 10_000
        XCTAssertTrue(budget.isOverBudget)
        XCTAssertEqual(budget.remaining, -2_500)
    }

    func testStatusMatchesTheWebsite() {
        var budget = WeddingBudget(total: 100_000)
        let music = BudgetCategory.category(id: "music")!   // 9% → $9,000
        XCTAssertEqual(budget.status(for: music), .notStarted)
        budget.entries = ["music": line("music", 4_000)]
        XCTAssertEqual(budget.status(for: music), .inProgress)
        budget.entries = ["music": line("music", 9_000)]
        XCTAssertEqual(budget.status(for: music), .booked)
        budget.entries = ["music": line("music", 9_500)]
        XCTAssertEqual(budget.status(for: music), .over)
        budget.total = nil
        XCTAssertEqual(budget.status(for: music), .booked)
    }

    func testDeletingAVendorUnlinksItsLines() {
        var budget = WeddingBudget()
        budget.entries = [
            "floral-decor": line("floral-decor", nil, vendor: "Lilac & Lace", contact: "c1"),
            "music": line("music", 3_000, vendor: "The Band", contact: "c2"),
        ]
        budget.customLines = [BudgetLine(title: "Extra flowers", vendorName: "Lilac & Lace", vendorContactId: "c1")]
        budget.unlinkVendor(id: "c1")
        XCTAssertNil(budget.entries?["floral-decor"], "a line with nothing left is dropped")
        XCTAssertEqual(budget.entries?["music"]?.vendorContactId, "c2")
        XCTAssertNil(budget.customLines?.first?.vendorName)
        XCTAssertEqual(budget.customLines?.first?.title, "Extra flowers")
    }

    func testLineShowsTheContactsCurrentName() {
        var q = TimelineQuestionnaire()
        q.vendorContacts = [VendorContact(id: "c1", category: .florist, businessName: "Lilac and Lace Florals")]
        XCTAssertEqual(q.vendorName(for: line("floral-decor", nil, vendor: "Lilac", contact: "c1")), "Lilac and Lace Florals")
        XCTAssertEqual(q.vendorName(for: line("music", nil, vendor: "The Band", contact: "gone")), "The Band")
    }

    func testBudgetRoundTripsInTheQuestionnaire() throws {
        var q = TimelineQuestionnaire()
        q.budget = WeddingBudget(total: 30_000, setup: .tent, entries: ["rentals": line("rentals", 4_500)],
                                 customLines: [BudgetLine(title: "Honeymoon", amount: 6_000)])
        let decoded = try JSONDecoder().decode(TimelineQuestionnaire.self, from: JSONEncoder().encode(q))
        XCTAssertEqual(decoded.budget, q.budget)

        // Timelines saved before the budget existed still load.
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(TimelineQuestionnaire())) as! [String: Any]
        old.removeValue(forKey: "budget")
        let legacy = try JSONDecoder().decode(TimelineQuestionnaire.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertNil(legacy.budget)
    }
}
