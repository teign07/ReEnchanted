import XCTest
@testable import InsideCoverCore

final class WeeklyWorldDeskTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    func testLettersComeOutOfTheColumnWhole() {
        let body = "Dear Editor,\nI read about the moth. I have questions about the moth.\n— Ambrose Trencher, the Kitchens\n\nDear Editor,\nNo comment.\n— W."
        let letters = WeeklyWorldDesk.letters(in: body)
        XCTAssertEqual(letters.count, 2)
        XCTAssertEqual(letters[0].text, "I read about the moth. I have questions about the moth.")
        XCTAssertEqual(letters[0].signature, "Ambrose Trencher, the Kitchens")
        XCTAssertEqual(letters[1].signature, "W.")
        XCTAssertTrue(WeeklyWorldDesk.letters(in: "Dear Editor,\nNo signature here.").isEmpty)
    }

    func testAMorningPaperReportedTheDayBefore() {
        let morning = WeeklyWorldDesk.reportedDay(slotID: "bleed-2026-10-09-morning", calendar: calendar)
        XCTAssertEqual(morning?.0, "2026-10-08")
        XCTAssertEqual(morning?.1, .morning)
        let evening = WeeklyWorldDesk.reportedDay(slotID: "bleed-2026-10-09-evening", calendar: calendar)
        XCTAssertEqual(evening?.0, "2026-10-09")
        // The first of a month reports the last of the one before.
        XCTAssertEqual(WeeklyWorldDesk.reportedDay(slotID: "bleed-2026-11-01-morning", calendar: calendar)?.0, "2026-10-31")
        XCTAssertNil(WeeklyWorldDesk.reportedDay(slotID: "evening-18", calendar: calendar))
    }

    func testPapersAreTheWeeksOwnAndNeverInvented() {
        let fronts = [
            BleedFrontPageRecord(reportedDayID: "2026-10-08", kind: .evening, printedAt: date(8, hour: 18), issueNumber: 1,
                                 kicker: "Today so far", headline: "Wren Found a Moth"),
            BleedFrontPageRecord(reportedDayID: "2026-10-08", kind: .morning, printedAt: date(9, hour: 7), issueNumber: 2,
                                 kicker: "Attested", headline: "Wren Found a Moth Asleep Inside the Lampshade"),
            BleedFrontPageRecord(reportedDayID: "2026-10-09", kind: .evening, printedAt: date(9, hour: 18), issueNumber: 3,
                                 kicker: "", headline: BleedDayDesk.unfiledHeadline),
            // Outside the week: not this issue's.
            BleedFrontPageRecord(reportedDayID: "2026-10-15", kind: .morning, printedAt: date(16, hour: 7), issueNumber: 9,
                                 kicker: "Attested", headline: "Next Week's News"),
        ]
        let letters = "Dear Editor,\nOne.\n— A\n\nDear Editor,\nTwo.\n— B\n\nDear Editor,\nThree.\n— C"
        let history = [
            BleedPrintRecord(slotID: "bleed-2026-10-09-morning", printedAt: date(9, hour: 7), items: [
                .init(storyID: "cast-letter:ambrose-trencher:1", revision: "r", title: "The Academy Writes In", body: letters, sourcePageIDs: []),
                .init(storyID: "academy-report:1", revision: "r", title: "Not a letter", body: "Dear Editor,\nNot one.\n— X", sourcePageIDs: []),
            ]),
            BleedPrintRecord(slotID: "bleed-2026-10-10-evening", printedAt: date(10, hour: 18), items: [
                .init(storyID: "cast-letter:wicker:2", revision: "r", title: "The Academy Writes In", body: "Dear Editor,\nFour.\n— D", sourcePageIDs: []),
            ]),
        ]
        let papers = WeeklyWorldDesk.papers(frontPages: fronts, history: history, start: date(8), end: date(15), calendar: calendar)
        XCTAssertEqual(papers.map(\.id), ["2026-10-08", "2026-10-10"])
        // The morning's front page wins over the evening's for the same day.
        XCTAssertEqual(papers[0].headline, "Wren Found a Moth Asleep Inside the Lampshade")
        XCTAssertEqual(papers[0].kind, .morning)
        // Two letters at most, only from the letters column.
        XCTAssertEqual(papers[0].letters.map(\.text), ["One.", "Two."])
        // A day with letters and no front page still prints its letters, without a headline.
        XCTAssertNil(papers[1].headline)
        XCTAssertEqual(papers[1].letters.map(\.signature), ["D"])
    }

    func testAHeadlineRunTwiceInAWeekIsPrintedOnce() {
        let fronts = [
            BleedFrontPageRecord(reportedDayID: "2026-10-09", kind: .morning, printedAt: date(10, hour: 7), issueNumber: 1,
                                 kicker: "Confirmed overnight", headline: "Wren's Breath Showed at the Bus Stop"),
            BleedFrontPageRecord(reportedDayID: "2026-10-11", kind: .morning, printedAt: date(12, hour: 7), issueNumber: 2,
                                 kicker: "Confirmed overnight", headline: "Wren's Breath Showed at the Bus Stop"),
            BleedFrontPageRecord(reportedDayID: "2026-10-12", kind: .morning, printedAt: date(13, hour: 7), issueNumber: 3,
                                 kicker: "Late news", headline: "Wren's Breath Showed at the Bus Stop"),
        ]
        let history = [BleedPrintRecord(slotID: "bleed-2026-10-12-morning", printedAt: date(12, hour: 7), items: [
            .init(storyID: "cast-letter:wicker:1", revision: "r", title: "The Academy Writes In", body: "Dear Editor,\nCloud?\n— W. Eddies", sourcePageIDs: []),
        ])]
        let papers = WeeklyWorldDesk.papers(frontPages: fronts, history: history, start: date(8), end: date(15), calendar: calendar)
        XCTAssertEqual(papers.map(\.id), ["2026-10-09", "2026-10-11"])
        XCTAssertEqual(papers[0].headline, "Wren's Breath Showed at the Bus Stop")
        XCTAssertNil(papers[1].headline)
        XCTAssertEqual(papers[1].letters.map(\.text), ["Cloud?"])
    }

    func testStorySoFarOnlyForAWeekThatReadNoneOfAStillRunningStory() {
        let rung = WorldEventCatchUpRung(id: "r1", fromDay: 4, title: "The Count Gets Out", body: "Somebody opened the wrong book.",
                                         openQuestion: "Who opened it?")
        let live = StorySoFarPageSourceAdapter.Standing(packID: "p", runID: "run", eventTitle: "Count Unbound",
                                                        liveDay: 9, stage: .live, rung: rung)
        let story = WeeklyWorldDesk.storySoFar(live, weekReadScenes: false)
        XCTAssertEqual(story?.title, "The Count Gets Out")
        XCTAssertEqual(story?.openQuestion, "Who opened it?")
        XCTAssertNil(WeeklyWorldDesk.storySoFar(live, weekReadScenes: true))
        var finished = live
        finished.stage = .residue
        XCTAssertNil(WeeklyWorldDesk.storySoFar(finished, weekReadScenes: false))
        XCTAssertNil(WeeklyWorldDesk.matter(frontPages: [], history: [], standing: nil, weekReadScenes: false,
                                            start: date(8), end: date(15), calendar: calendar))
    }

    func testAnIssueBoundBeforeTheWorldWasFrozenStillDecodes() throws {
        let issue = WeeklyIssue(number: 3, startDate: date(8), endDate: date(15), dateRange: "Oct 8–14",
                                keptCount: 2, highlights: [], setAsideLine: nil)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(issue)) as! [String: Any]
        json.removeValue(forKey: "world")
        let decoded = try JSONDecoder().decode(WeeklyIssue.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(decoded.world)
    }

    // MARK: The week's standings

    private func paper(_ day: Int, hour: Int = 7, _ items: [BleedPrintRecord.Item]) -> BleedPrintRecord {
        BleedPrintRecord(slotID: "bleed-2026-10-\(String(format: "%02d", day))-\(hour < 12 ? "morning" : "evening")",
                         printedAt: date(day, hour: hour), items: items)
    }

    private func item(_ id: String, _ body: String = "", snapshot: [String: String]? = nil) -> BleedPrintRecord.Item {
        .init(storyID: id, revision: body, title: id, body: body, sourcePageIDs: [], snapshot: snapshot)
    }

    private func belief(_ values: [String: Int]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: values.map { ("belief:\($0.key)", "\($0.value)") })
    }

    func testBeliefStandingsMoveAgainstThePaperBeforeTheWeek() throws {
        let opening = belief(["wren": 50, "pippa-pilcrow": 40, "wicker": 30, "thorne": 20, "serenity": 10])
        var closing = belief(["wren": 48, "pippa-pilcrow": 46, "wicker": 30, "thorne": 20, "serenity": 10])
        closing["belief:tip:wren"] = "rise"
        let history = [
            paper(6, [item(BleedAlmanacDesk.beliefID, "table", snapshot: opening)]),
            paper(10, [item(BleedAlmanacDesk.beliefID, "The last paper tipped Wren to rise. Wren fell. Torn up.", snapshot: belief(["wren": 49]))]),
            paper(13, hour: 18, [item(BleedAlmanacDesk.beliefID, "The last paper tipped Pippa to rise. Pippa rose. Paid.", snapshot: closing)]),
        ]
        let box = try XCTUnwrap(WeeklyWorldDesk.standings(history: history, start: date(8), end: date(15))?.boxes.first)
        XCTAssertEqual(box.id, BleedAlmanacDesk.beliefID)
        XCTAssertEqual(box.rows.count, 5)
        XCTAssertTrue(box.rows[0].hasSuffix("48\u{00A0}▼2"), box.rows[0])
        XCTAssertTrue(box.rows[1].hasSuffix("46\u{00A0}▲6"), box.rows[1])
        XCTAssertTrue(box.rows[2].hasSuffix(" · 30"), "an unmoved row carries no arrow")
        XCTAssertFalse(box.rows.joined().contains("tip"), "a tip is not a row")
        XCTAssertTrue(box.notes.contains { $0.hasPrefix("The week's riser:") && $0.hasSuffix("up 6.") })
        XCTAssertTrue(box.notes.contains("Penny's tips this week: 1 paid, 1 torn up."))
    }

    func testAColumnThatDidntRunThisWeekHasNoBox() {
        let lastWeek = [paper(6, [item(BleedAlmanacDesk.beliefID, "table", snapshot: belief(["a": 1, "b": 2, "c": 3, "d": 4, "e": 5]))])]
        XCTAssertNil(WeeklyWorldDesk.standings(history: lastWeek, start: date(8), end: date(15)))
        // One paper and nothing before it: the table prints, but no movement is claimed.
        let once = [paper(9, [item(BleedAlmanacDesk.beliefID, "table", snapshot: belief(["a": 1, "b": 2, "c": 3, "d": 4, "e": 5]))])]
        let box = WeeklyWorldDesk.standings(history: once, start: date(8), end: date(15))?.boxes.first
        XCTAssertEqual(box?.rows.count, 5)
        XCTAssertFalse(box?.rows.joined().contains("▲") ?? true)
        XCTAssertEqual(box?.notes, [])
    }

    func testOddsSettledOverTheWeekAreTalliedOnce() throws {
        let monday = "Settled: the last paper gave Wren 2–1 on the next step. It came in.\nWill Wren reach the next step of the vigil by Friday? · Evens"
        let thursday = "Settled: the last paper gave Ambrose Trencher Evens on the next step. It didn't come in.\nSettled: the last paper gave Wren 2–1 on the next step. It came in."
        let history = [paper(12, [item(BleedDataDesk.oddsID, thursday)]), paper(9, [item(BleedDataDesk.oddsID, monday)])]
        let box = try XCTUnwrap(WeeklyWorldDesk.standings(history: history, start: date(8), end: date(15))?.boxes.first)
        XCTAssertEqual(box.rows, ["Wren · 2–1 · came in", "Ambrose Trencher · Evens · didn't"])
        XCTAssertEqual(box.notes, ["Penny's week: 1 for 2."])
    }

    func testThePactTableIsTheWeeksLastAndCountsWhatChangedHands() throws {
        let territory = try XCTUnwrap(PactTerritoryRegistry.all.first)
        let talismans = AcademyChapterRegistry.chapters.map(\.talismanID)
        let body = "TERRITORY · HELD BY · CONTROL\nEast Stacks · Dusk Thorn · 4 (+1)\n\nClosest fight: the east stacks, where they are level."
        let history = [
            paper(6, [item(BleedDataDesk.warID, "TERRITORY · HELD BY · CONTROL\nOld · Row · 1", snapshot: ["pact:\(territory.id)": talismans[0]])]),
            paper(11, [item(BleedDataDesk.warID, body, snapshot: ["pact:\(territory.id)": talismans[1]])]),
        ]
        let box = try XCTUnwrap(WeeklyWorldDesk.standings(history: history, start: date(8), end: date(15))?.boxes.first)
        XCTAssertEqual(box.rows, ["East Stacks · Dusk Thorn · 4 (+1)"])
        XCTAssertTrue(box.notes.first?.hasPrefix("Changed hands this week: \(BleedDataDesk.talismanName(talismans[1])) took") ?? false, "\(box.notes)")
        XCTAssertTrue(box.notes.contains { $0.hasPrefix("Closest fight:") })
    }

    func testAWorldWithOnlyStandingsIsStillKept() {
        let history = [paper(9, [item(BleedDataDesk.marketID, "KETTLE ▲ · 3 days running\nMOTH — · new listing\n\nKettle keeps coming back.")])]
        let world = WeeklyWorldDesk.matter(frontPages: [], history: history, standing: nil, weekReadScenes: true,
                                           start: date(8), end: date(15), calendar: calendar)
        XCTAssertEqual(world?.standings?.boxes.first?.rows, ["KETTLE ▲ · 3 days running", "MOTH — · new listing"])
        XCTAssertEqual(world?.standings?.boxes.first?.notes, ["Kettle keeps coming back."])
    }
}
