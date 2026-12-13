import XCTest
@testable import InsideCoverCore

/// The Reader enters the paper's contests on the paper itself; the interest desk
/// prints an attributed headline when no article can be read; the op-ed is built
/// as a column, not stretched from two lines of facts.
final class BleedContestsAndOpinionTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ month: Int, _ day: Int, _ hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
    }

    private func bookDay(_ date: Date, _ pages: [BookPage] = []) -> BookDay {
        BookDay(id: BookDay.id(for: date, calendar: calendar), date: calendar.startOfDay(for: date), pages: pages)
    }

    private func named() -> BookSourceInputs {
        var inputs = BookSourceInputs.empty
        inputs.selfFacts = [SelfFact(id: "name", questionID: "onboarding-name", question: "Your name?", answer: "Wren",
                                     bookTranslation: "Wren", sensitivity: .identity, usePermission: .quoteAllowed,
                                     tags: ["name"], createdAt: date(10, 1), updatedAt: date(10, 1))]
        return inputs
    }

    private func record(_ storyID: String, at: Date, slot: String = "paper") -> BleedPrintRecord {
        BleedPrintRecord(slotID: slot, printedAt: at, items: [.init(storyID: storyID, revision: "x", title: "", body: "", sourcePageIDs: [])])
    }

    // MARK: Contests

    func testABallotTickedOnThePaperIsCountedWithoutAKeptMargin() throws {
        let opened = date(10, 31, 7)
        let poll = try XCTUnwrap(BleedWeekendDesk.poll(inputs: .empty, now: opened, history: []))
        XCTAssertTrue(poll.composedBody.contains(BleedWeekendDesk.ballotBoxCopy), poll.composedBody)
        var inputs = named()
        inputs.bleedContestEntries = [BleedContestEntry(storyID: poll.storyID!, text: "No", enteredAt: date(10, 31, 12))]
        let result = try XCTUnwrap(BleedWeekendDesk.pollResults(
            day: bookDay(date(11, 1, 7)), inputs: inputs, now: date(11, 1, 7), history: [record(poll.storyID!, at: opened)]))
        XCTAssertTrue(result.composedBody.contains("Wren voted no"), result.composedBody)
    }

    func testACaptionTypedOnThePaperIsTheEntryAndBeatsAnOldMargin() throws {
        let picture = BleedCaptionDesk.Picture(id: "tarot:hanged", assetName: "TarotMajor12HangedMan", from: "From Serenity's deck",
                                               title: "The Hanged Man", description: "a man hanging upside down from a tree, calm")
        let opened = date(11, 19, 7)
        let story = "caption-competition:\(picture.id)"
        var inputs = named()
        inputs.bleedContestEntries = [BleedContestEntry(storyID: story, text: "  “Hanging in there, as advised.”\nignored line",
                                                        enteredAt: date(11, 19, 13))]
        let results = try XCTUnwrap(BleedCaptionDesk.results(
            kind: .morning, day: bookDay(date(11, 20, 7)), inputs: inputs, now: date(11, 20, 7), calendar: calendar,
            history: [record(story, at: opened)], pool: [picture]))
        XCTAssertEqual(results.caption?.readerCaption, "Hanging in there, as advised.")
    }

    func testAnEntryMadeBeforeTheContestOpenedDoesNotCount() {
        let entries = [BleedContestEntry(storyID: "the-poll:x", text: "Yes", enteredAt: date(10, 1))]
        XCTAssertNil(BleedContestBox.entry(for: "the-poll:x", openedAt: date(10, 31), in: entries, now: date(11, 1)))
    }

    func testAContestStaysOpenUntilItsResultsPrint() {
        let opened = date(10, 31, 7)
        let paper = record("the-poll:same-heron", at: opened)
        let entries = [BleedContestEntry(storyID: "the-poll:same-heron", text: "Yes", enteredAt: date(10, 31, 8))]
        let open = BleedContestBox.slots(in: paper, history: [paper], entries: entries, now: date(10, 31, 20))
        XCTAssertEqual(open, [BleedContestBox.Slot(storyID: "the-poll:same-heron", kind: .poll, entry: "Yes", isOpen: true)])
        let decided = record("poll-results:same-heron", at: date(11, 1, 7), slot: "next")
        let closed = BleedContestBox.slots(in: paper, history: [paper, decided], entries: entries, now: date(11, 1, 8))
        XCTAssertEqual(closed.first?.isOpen, false)
        XCTAssertEqual(closed.first?.entry, "Yes", "a closed contest still shows what the Reader entered")
    }

    func testOneEntryPerContestIsRemembered() {
        let first = BleedContestEntry(storyID: "the-poll:a", text: "Yes", enteredAt: date(10, 31, 8))
        let changed = BleedContestEntry(storyID: "the-poll:a", text: "No", enteredAt: date(10, 31, 9))
        XCTAssertEqual(BleedContestBox.remembering(changed, in: [first]), [changed])
    }

    func testOnAPaperWithTheBoxTheMarginIsALetterAgain() {
        let page = BookPage(id: "kept", type: .theBleed, createdAt: date(11, 1), promptText: "",
                            userInput: "THE BLEED\n\n— The Poll —\nthe poll · the weekend paper\n\nTick YES or NO \(BleedWeekendDesk.ballotBoxCopy).\n\nMargin note: Dear Penny, the stairs moved again.")
        XCTAssertFalse(BleedWeekendDesk.isPollEntry(page))
    }

    // MARK: The interest desk's headlines

    func testGoogleNewsHeadlinesAreAttributedDatedAndAboutTheInterest() throws {
        let now = date(12, 13, 9)
        let xml = """
        <rss><channel>
        <item><title>Knitting circle breaks world record for longest scarf - Durango Herald</title>
        <link>https://news.google.com/rss/articles/CBMiA1</link><pubDate>Fri, 11 Dec 2026 15:00:00 GMT</pubDate>
        <source url="https://www.durangoherald.com">Durango Herald</source></item>
        <item><title>Royal Knitting by Slim Aarons - For Sale - Artsy</title>
        <link>https://news.google.com/rss/articles/CBMiA2</link><pubDate>Fri, 11 Dec 2026 15:00:00 GMT</pubDate>
        <source url="https://www.artsy.net">Artsy</source></item>
        <item><title>Old knitting news from last month - Paper</title>
        <link>https://news.google.com/rss/articles/CBMiA3</link><pubDate>Mon, 02 Nov 2026 15:00:00 GMT</pubDate>
        <source url="https://paper.example">Paper</source></item>
        <item><title>Council approves new budget for the library - Gazette</title>
        <link>https://news.google.com/rss/articles/CBMiA4</link><pubDate>Fri, 11 Dec 2026 15:00:00 GMT</pubDate>
        <source url="https://gazette.example">Gazette</source></item>
        </channel></rss>
        """
        let headlines = BleedInterestNewsDesk.headlines(fromGoogleNewsRSS: xml, interest: "knitting", now: now)
        XCTAssertEqual(headlines.map(\.headline), ["Knitting circle breaks world record for longest scarf"],
                       "no listings, nothing stale, nothing off the subject")
        let headline = try XCTUnwrap(headlines.first)
        XCTAssertEqual(headline.sourceName, "Durango Herald")
        let brief = BleedInterestNewsDesk.setting(
            BleedNewsroom.interestBrief(interest: "knitting", kind: .morning, history: []), with: headline)
        XCTAssertFalse(brief.needsLocalBrain, "nothing to write from but the headline, so nothing is written")
        XCTAssertTrue(brief.composedBody.hasPrefix("Durango Herald reports: Knitting circle breaks world record for longest scarf.\n\n"),
                      brief.composedBody)
        XCTAssertEqual(brief.newsHeadline, headline.headline)
        XCTAssertEqual(brief.newsURL, "https://news.google.com/rss/articles/CBMiA1")
        XCTAssertNil(BleedInterestNewsDesk.chooseHeadline(from: headlines, previouslyPrintedURLs: [brief.newsURL!]),
                     "a headline already printed doesn't print again")
    }

    // MARK: The op-ed

    private func benchQuestion(_ now: Date) -> ContestedQuestion {
        ContestedQuestion(
            id: "bench", question: "Who repainted the bench?", aboutMovementIDs: [],
            positions: [ContestedPosition(id: "a", holderID: "wicker-eddies", holderName: "Wicker", claim: "It was always blue.",
                                          groundedInIDs: [], confidence: 60, silence: .none, formedAt: now),
                        ContestedPosition(id: "b", holderID: "pippa-pilcrow", holderName: "Pippa", claim: "The paint is fresh.",
                                          groundedInIDs: [], confidence: 40, silence: .none, formedAt: now)],
            bookPosition: "A private guess.", status: .open, openedAt: now, lastMovedAt: now)
    }

    func testAnOpEdIsAColumnClaimReasonTheOtherSideAndALastWord() throws {
        let now = date(10, 31, 7)
        var inputs = BookSourceInputs.empty
        inputs.contestedQuestions = [benchQuestion(now)]
        let column = try XCTUnwrap(BleedWeekendDesk.opEd(inputs: inputs, now: now, history: []))
        let jobs = try XCTUnwrap(column.opinionJobs)
        XCTAssertEqual(jobs.map(\.part), [.claim, .reason, .otherSide, .lastWord])
        XCTAssertTrue(jobs.allSatisfy { $0.instructions.contains("ONE sentence") })
        XCTAssertFalse(jobs.contains { $0.prompt.contains("private guess") }, "the Book's own position stays private")
        let written = BleedOpinionDesk.column(for: column, words: [
            .claim: "The bench was blue before any of us got here.",
            .reason: "I trust what I saw over what smells new.",
            .otherSide: "Pippa, fresh paint only proves somebody owns a brush.",
            .lastWord: "Sit on it and tell me it isn't blue."
        ])
        let paragraphs = written.components(separatedBy: "\n\n")
        XCTAssertEqual(paragraphs.count, 4, written)
        XCTAssertEqual(paragraphs[0], "The bench was blue before any of us got here. I trust what I saw over what smells new.")
        XCTAssertEqual(paragraphs[1], "Pippa says the paint is fresh. Pippa, fresh paint only proves somebody owns a brush.")
        XCTAssertTrue(paragraphs[3].hasPrefix("The views expressed are"), written)
        // With no model at all, the floor is still a column.
        let floor = try XCTUnwrap(column.fallbackBody)
        XCTAssertTrue(floor.hasPrefix("It was always blue."), floor)
        XCTAssertTrue(floor.contains("Pippa says the paint is fresh."), floor)
        XCTAssertEqual(floor.components(separatedBy: "\n\n").count, 4, floor)
    }

    func testAColumnSentenceThatNamesItsWriterOrProposesAPlanIsRefused() {
        XCTAssertNil(BleedOpinionDesk.usable("Wicker thinks the bench was always blue.", part: .claim, writerID: "wicker-eddies"))
        XCTAssertNil(BleedOpinionDesk.usable("We should repaint it ourselves tonight.", part: .lastWord, writerID: "wicker-eddies"))
        XCTAssertNil(BleedOpinionDesk.usable("Fine.", part: .claim, writerID: "wicker-eddies"))
        XCTAssertEqual(BleedOpinionDesk.usable("Wicker Eddies: “Sit on it and tell me it isn't blue”", part: .lastWord, writerID: "wicker-eddies"),
                       "Sit on it and tell me it isn't blue.")
    }

    func testAClaimThatNamesItsHolderIsReportedAsItStands() {
        XCTAssertEqual(BleedOpinionDesk.reported("Pippa thinks the paint is fresh", by: "Pippa"), "Pippa thinks the paint is fresh.")
        XCTAssertEqual(BleedOpinionDesk.reported("Wicker did it.", by: "Pippa"), "Pippa says Wicker did it.")
    }
}
