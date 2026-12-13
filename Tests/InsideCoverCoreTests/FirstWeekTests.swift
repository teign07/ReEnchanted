import XCTest
@testable import InsideCoverCore

/// Week one: every day opens with the Book doing something to the reader, at
/// most one new door opens a day, and the Academy draws the reader in a little
/// more each day.
final class FirstWeekTests: XCTestCase {
    private let calendar = Calendar.current

    private func date(_ day: Int, hour: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    private func onboardingFact(on day: Int) -> SelfFact {
        SelfFact(
            id: "test:onboarding-name", questionID: "onboarding-name", question: "Name",
            answer: "Wren", bookTranslation: "", sensitivity: .identity,
            usePermission: .privateContext, tags: ["onboarding"],
            createdAt: date(day, hour: 9), updatedAt: date(day, hour: 9)
        )
    }

    private func page(_ text: String, on day: Int, hour: Int = 12) -> BookPage {
        BookPage(type: .souvenir, createdAt: date(day, hour: hour), promptText: "Souvenir", userInput: text)
    }

    private func surface(_ id: String, sourceID: String, type: BookPageType = .souvenir,
                         metadata: [String: String] = [:]) -> SurfacePage {
        SurfacePage(
            id: id, type: type, sourceID: sourceID, intent: .capture, renderStyle: .promptCard,
            score: 50, reason: "test", prompt: id, detail: "",
            payload: BookPagePayload(headline: id, body: "", metadata: metadata)
        )
    }

    private func inputs(startedOn day: Int, pages: [BookPage] = []) -> BookSourceInputs {
        var inputs = BookSourceInputs.empty
        inputs.selfFacts = [onboardingFact(on: day)]
        inputs.days = Dictionary(grouping: pages) { BookDay.id(for: $0.createdAt) }
            .map { id, pages in BookDay(id: id, date: pages[0].createdAt, pages: pages) }
        return inputs
    }

    // MARK: - The reader's day

    func testTheWeekIsCountedFromTheFirstAnswers() {
        let inputs = inputs(startedOn: 3)
        XCTAssertEqual(FirstWeek.readerDay(inputs: inputs, now: date(3, hour: 23)), 0)
        XCTAssertEqual(FirstWeek.readerDay(inputs: inputs, now: date(9)), 6)
        XCTAssertNil(FirstWeek.readerDay(inputs: inputs, now: date(10)), "the eighth day is past the week")
        XCTAssertNil(FirstWeek.readerDay(inputs: .empty, now: date(3)), "no first answers, no first week")
    }

    // MARK: - The first leaf is a move

    func testADoorStepsBackBehindTheFirstMove() {
        let calendarDoor = surface("calendar", sourceID: BookPageSourceRegistry.source(for: .calendar).id, type: .calendar)
        let quiet = surface("quiet", sourceID: "plain")
        let dare = surface("dare", sourceID: "dares", metadata: ["curatorActionCommission": "true"])
        let ordered = FirstWeek.ordered([calendarDoor, quiet, dare])
        XCTAssertEqual(ordered.map(\.id), ["dare", "calendar", "quiet"], "a dare is a move; the door waits")
    }

    func testARevealOutranksADareForTheFirstLeaf() {
        let pagewright = surface("pagewright", sourceID: FirstRunPageSequence.pagewrightIntroSourceID,
                                 metadata: ["opensPagewright": "true"])
        let dare = surface("dare", sourceID: "dares", metadata: ["curatorActionCommission": "true"])
        let reading = surface("reading", sourceID: "notices", metadata: ["milestone": "true"])
        XCTAssertEqual(FirstWeek.ordered([pagewright, dare, reading]).first?.id, "reading")
    }

    func testADeskThatAlreadyLeadsWithAMoveIsLeftAlone() {
        let dare = surface("dare", sourceID: "dares", metadata: ["curatorActionCommission": "true"])
        let door = surface("compass", sourceID: FirstRunPageSequence.compassIntroductionSourceID)
        XCTAssertEqual(FirstWeek.ordered([dare, door]).map(\.id), ["dare", "compass"])
        XCTAssertEqual(FirstWeek.ordered([door]).map(\.id), ["compass"], "a desk of only a door stays as it is")
    }

    // MARK: - One new door a day

    func testHeldDoorsDoNotShortenTheDesk() {
        let doors = [FirstRunPageSequence.compassIntroductionSourceID,
                     FirstRunPageSequence.pagewrightIntroSourceID,
                     BookPageSourceRegistry.source(for: .calendar).id].map { surface($0, sourceID: $0) }
        let pages = (0..<10).map { surface("page-\($0)", sourceID: "source-\($0)") }
        let bench = Array(doors.prefix(2)) + pages + [doors[2]]
        let desk = Array(FirstWeek.oneDoor(bench, doorsShownToday: []).prefix(9))
        XCTAssertEqual(desk.count, 9, "the desk refills from the bench behind the held doors")
        XCTAssertEqual(desk.filter(FirstWeek.isDoor).count, 1)
    }

    func testTheDeskShowsOneNewDoorADay() {
        let dare = surface("dare", sourceID: "dares", metadata: ["curatorActionCommission": "true"])
        let calendar = surface("calendar", sourceID: BookPageSourceRegistry.source(for: .calendar).id, type: .calendar)
        let compass = surface("compass", sourceID: FirstRunPageSequence.compassIntroductionSourceID)
        XCTAssertEqual(FirstWeek.ordered([dare, calendar, compass]).map(\.id), ["dare", "calendar"],
                       "a fresh day opens the first door it's offered")
        XCTAssertEqual(FirstWeek.ordered([dare, calendar, compass],
                                          doorsShownToday: [FirstRunPageSequence.compassIntroductionSourceID]).map(\.id),
                       ["dare", "compass"], "today's door stays open; another waits for tomorrow")
    }

    func testOnlyOneNewDoorOpensADay() {
        var inputs = inputs(startedOn: 3)
        // Day one: the Welcome (with the brain) was the door; the mission is done.
        inputs.surfaceHistory = [
            "source:\(BookPageSourceRegistry.source(for: .welcome).id)": SurfaceHistoryRecord(lastShownAt: date(3, hour: 10), recentShowCount: 1),
            "source:\(FirstRunPageSequence.firstMissionSourceID)": SurfaceHistoryRecord(lastShownAt: date(3, hour: 11), recentShowCount: 1)
        ]
        // Had on an open leaf, not merely put on the desk. The two Belief
        // lessons are had too, so the next lesson is a door.
        inputs.firstRunEngagedKeys.insert("source:\(FirstRunPageSequence.firstMissionSourceID)")
        inputs.firstRunEngagedKeys.insert("first-door-apprenticeship:\(FirstRunPageSequence.beliefEarnPracticeIndex)")
        inputs.firstRunEngagedKeys.insert("first-door-apprenticeship:\(FirstRunPageSequence.beliefSpendPracticeIndex)")
        let sameDay = BookDay(id: BookDay.id(for: date(3)), date: date(3), pages: [])
        XCTAssertNil(FirstRunPageSequence.guidedRider(
            for: sameDay, context: CuratorContext.make(for: sameDay), inputs: inputs, now: date(3, hour: 15)
        ), "the Compass waits for tomorrow")

        let nextDay = BookDay(id: BookDay.id(for: date(4)), date: date(4), pages: [])
        let compass = FirstRunPageSequence.guidedRider(
            for: nextDay, context: CuratorContext.make(for: nextDay), inputs: inputs, now: date(4, hour: 10)
        )
        XCTAssertEqual(compass?.sourceID, FirstRunPageSequence.compassIntroductionSourceID)
        // Day one's lesson hands over the book the Compass came out of.
        XCTAssertTrue(compass?.payload.body.contains("The Wonder Compass") == true)
        XCTAssertEqual(compass?.payload.metadata["opensWonderCompassSection"], "wonder-compass-read-this-first")
        XCTAssertEqual(compass?.leafInvitation?.title, "Open Read This First")
        XCTAssertTrue(compass.map(DeskLoop.goesOut) == false, "a lesson about going out isn't the day's errand")
    }

    // MARK: - The Academy envelops the reader slowly

    private func cast(_ id: String, type: BookPageType, body: String) -> SurfacePage {
        SurfacePage(
            id: id, type: type, sourceID: "source-\(id)", intent: .capture, renderStyle: .promptCard,
            score: 50, reason: "test", prompt: id, detail: "",
            payload: BookPagePayload(headline: id, body: body, metadata: [:])
        )
    }

    private var academyBench: [SurfacePage] {
        [
            cast("note", type: .note, body: "Professor Cedric Stonebrook just slipped you a note."),
            cast("bleed", type: .theBleed, body: "Penny's evening paper."),
            cast("letter", type: .letter, body: "A letter from Headmistress Seraphina Thorne."),
            cast("story", type: .narrativeOS, body: "Professor Boggle comes into the Kitchens."),
            cast("compass", type: .wonderCompass, body: "Find the last bright thing in the room."),
            cast("readings", type: .twoReadings, body: "Professor Vivian Villanelle and Professor Eleanor Euphony disagree."),
            cast("weather", type: .mood, body: "Give the sky inside you a name."),
            cast("fuel", type: .fuel, body: "Dr. Vellum's Plate Note.")
        ]
    }

    func testNightOneEasesTheReaderInWithOneNewFace() {
        let night = inputs(startedOn: 3)
        let desk = AcademyEnvelopment.envelop(academyBench, inputs: night, today: nil, now: date(3, hour: 20))
        let named = desk.flatMap(AcademyEnvelopment.faces(namedIn:))
        let academy = desk.filter { !AcademyEnvelopment.hostedTypes.contains($0.type) && !AcademyEnvelopment.faces(namedIn: $0).isEmpty
            || AcademyEnvelopment.academyTypes.contains($0.type) }
        XCTAssertLessThanOrEqual(academy.count, 2, desk.map(\.id).description)
        XCTAssertTrue(desk.contains { $0.id == "compass" }, "the reader's own life stays")
        XCTAssertTrue(desk.contains { $0.id == "fuel" } && desk.contains { $0.id == "weather" }, "daily Pages are never held")
        XCTAssertEqual(Set(named).count, 2, "one Cast arrival, plus the Fuel Log's host: \(named)")
    }

    /// December's scenes name four or five of the Cast at once. The month's
    /// live scene still comes on night one, introducing them by showing, and
    /// the ordinary Pages around it still bring their one new face at most.
    func testTheMonthsStorySceneComesOnNightOneWhoeverIsInIt() {
        let night = inputs(startedOn: 3)
        var scene = cast("scene", type: .narrativeOS,
            body: "Penny Blackletter rolls the register while Professor Boggle counts heads and Ambrose Trencher counts loaves. Headmistress Thorne says nothing.")
        scene = SurfacePage(id: scene.id, type: scene.type, sourceID: scene.sourceID, intent: scene.intent,
            renderStyle: scene.renderStyle, score: scene.score, reason: scene.reason, prompt: scene.prompt, detail: scene.detail,
            payload: BookPagePayload(headline: scene.payload.headline, body: scene.payload.body, metadata: [
                MonthlyIssuePageMetadata.issueID: "issue",
                MonthlyIssuePageMetadata.authoredStoryScene: "true",
                MonthlyIssuePageMetadata.mayReserve: "true"
            ]))
        let desk = AcademyEnvelopment.envelop([scene] + academyBench, inputs: night, today: nil, now: date(3, hour: 20))
        let kept = desk.first { $0.id == "scene" }
        XCTAssertNotNil(kept, "the live scene holds its chair: \(desk.map(\.id))")
        XCTAssertEqual(kept?.payload.body, scene.payload.body, "a scene introduces its people itself")
        let letter = desk.first { $0.id == "letter" }
        XCTAssertEqual(letter?.payload.body, "A letter from Headmistress Seraphina Thorne.",
                       "Thorne arrived in the scene; her letter needn't introduce her again")
        XCTAssertFalse(desk.contains { $0.id == "note" }, "Stonebrook is still one face too many tonight")
        XCTAssertTrue(desk.contains { $0.id == "fuel" } && desk.contains { $0.id == "compass" })
    }

    // MARK: - The loop leads every desk

    private func loopPage(_ id: String, _ type: BookPageType, metadata: [String: String] = [:]) -> SurfacePage {
        SurfacePage(id: id, type: type, sourceID: "source-\(id)", intent: .capture, renderStyle: .promptCard,
                    score: 50, reason: "test", prompt: id, detail: "",
                    payload: BookPagePayload(headline: id, body: id, metadata: metadata))
    }

    func testTheLoopTakesTheFrontOfTheDesk() {
        var reader = inputs(startedOn: 3, pages: [page("A heron stood on the car park roof.", on: 3, hour: 10)])
        reader.firstRunEngagedKeys.insert(FirstCatchReturn.seenKey)
        let today = BookDay(id: BookDay.id(for: date(4)), date: date(4), pages: [])
        let lesson = loopPage("lesson", .helpTips, metadata: ["firstRunStep": "pagewright-intro"])
        let fuel = loopPage("fuel", .fuel, metadata: ["facultyWindowID": "lunch"])
        let ordinary = (0..<6).map { loopPage("play-\($0)", .quotes) }
        let bench = [loopPage("atlas", .marginsAtlas), loopPage("photo", .enchantment), loopPage("story", .narrativeOS),
                     loopPage("compass", .wonderCompass), loopPage("issue", .bindery)]
        let desk = DeskLoop.spine([lesson] + ordinary + [fuel, loopPage("tarot", .tarot)] + bench,
                                  inputs: reader, today: today, now: date(4))
        let shown = Array(desk.prefix(DeskLoop.visibleLeaves)).map(\.id)

        XCTAssertEqual(Array(shown.prefix(4)), ["lesson", "compass", "story", "issue"],
                       "lesson, a way out, their ink told back as a story, the binding: \(shown)")
        XCTAssertTrue(shown.contains("fuel"), "a Page that holds its chair stays on the desk: \(shown)")
        XCTAssertEqual(desk.count, 14, "nothing is thrown away; it waits on the bench")
    }

    func testFirstCatchSpeaksBeforeAnotherAskAndOnlyRetiresOnSight() throws {
        let line = "There was a crow sitting on the supermarket trolley."
        let catchPage = BookPage(type: .plainPage, createdAt: date(3, hour: 23), promptText: "Capture", userInput: line)
        var reader = inputs(startedOn: 3, pages: [catchPage])
        reader.localBrainIsReady = false
        let tonight = try XCTUnwrap(reader.days.first)
        XCTAssertNil(FirstCatchReturn.surface(inputs: reader, today: tonight, now: catchPage.createdAt))
        let morning = BookDay.day(containing: date(4))
        let lesson = loopPage("earn", .helpTips, metadata: ["firstDoorApprenticeshipDay": "7"])
        let bench = [lesson, loopPage("dare", .wickerDare), loopPage("memory", .bookRemembered),
                     loopPage("braid", .bookOfYou), loopPage("issue", .bindery)]
        func desk() -> [SurfacePage] {
            let pages = DeskLoop.spine(bench, inputs: reader, today: morning, now: date(4))
            return DeskLoop.arranged(FirstWeek.ordered(BookCurator.readingArc(pages)))
        }
        let pages = desk()
        let story = try XCTUnwrap(pages.first)
        XCTAssertTrue(FirstCatchReturn.isReturn(story))
        XCTAssertEqual(story.payload.metadata["rememberedText"], line)
        XCTAssertTrue(story.payload.body.contains("“\(line)”"))
        XCTAssertTrue(story.payload.body.contains("A crow's turned up at the Academy with a trolley."))
        XCTAssertEqual(BookObservationLedger.evidencePageIDs(for: story), [catchPage.id])
        XCTAssertEqual(BeliefEconomyPolicy.keepReward(for: story), 0)
        XCTAssertEqual(pages.filter { $0.type == .bookRemembered }.count, 1)
        XCTAssertEqual(pages.dropFirst().prefix(3).map(\.id), ["earn", "dare", "issue"])
        XCTAssertTrue(pages.contains { $0.id == "braid" })
        reader.surfaceHistory = CuratorVarietyGovernor.recordingServed(
            keys: pages.flatMap(\.curatorServedHistoryKeys), into: [:], now: date(4))
        XCTAssertEqual(desk().first?.id, story.id, "Being dealt isn't being read")
        let seen = FirstRunPageSequence.recordingShownGuidance(in: [], history: [:], pages: [story])
        XCTAssertEqual(seen, [FirstCatchReturn.seenKey])
        XCTAssertEqual(FirstRunPageSequence.recordingEngagement(in: [], page: story), seen)
        reader.firstRunEngagedKeys = Set(seen)
        XCTAssertFalse(desk().contains(where: FirstCatchReturn.isReturn))
    }

    func testFirstCatchHonoursSourceSettingsAndReadingBoundaries() throws {
        let caught = page("The kettle sang twice.", on: 3)
        var reader = inputs(startedOn: 3, pages: [caught])
        reader.selfFacts = [] // skipped the introduction
        let morning = BookDay.day(containing: date(4))
        let story = try XCTUnwrap(FirstCatchReturn.surface(inputs: reader, today: morning, now: date(4)))
        XCTAssertTrue(story.payload.body.contains("kettle's in the Academy kitchen"))
        for preferences in [CuratorSurfacePreferences(disabledSourceIDs: [story.sourceID]),
                            CuratorSurfacePreferences(dismissedSurfaceIDs: [story.id])] {
            let desk = DeskLoop.spine([loopPage("dare", .wickerDare)], inputs: reader,
                                      today: morning, now: date(4), preferences: preferences)
            XCTAssertFalse(desk.contains(where: FirstCatchReturn.isReturn))
        }
        let key = try XCTUnwrap(BookObservationLedger.key(for: story))
        reader.bookReadingBoundaries = [BookReadingBoundary(id: key, createdAt: date(4))]
        XCTAssertNil(FirstCatchReturn.surface(inputs: reader, today: morning, now: date(4)))
    }

    func testFirstCatchDoesNotTurnPrivateOrDifficultMaterialIntoMischief() {
        var sensitive = page("The sky turned red.", on: 3)
        sensitive.privacy = .localSensitive
        var generated = page("A crow took my toast.", on: 3)
        generated.origin = .generated
        var sealed = page("A robin flew past.", on: 3)
        sealed.tags = [ReaderShelf.sealedTag]
        var shadow = page("The kettle sang twice.", on: 3)
        shadow.tags = [ReaderShelf.shadowTag]
        let hard = page("My cat died yesterday.", on: 3)
        let body = BookPage(type: .body, createdAt: date(3), promptText: "Body", userInput: "I slept until noon.")
        let morning = BookDay.day(containing: date(4))
        let unsuitable = inputs(startedOn: 3, pages: [sensitive, generated, sealed, shadow, hard, body])
        XCTAssertNil(FirstCatchReturn.surface(inputs: unsuitable, today: morning, now: date(4)))

        var difficultDay = morning
        var distress = page("I need to rest.", on: 4, hour: 9)
        distress.tags = ["distress"]
        difficultDay.pages = [distress]
        let reader = inputs(startedOn: 3, pages: [page("A bus drove past.", on: 3)])
        XCTAssertNil(FirstCatchReturn.surface(inputs: reader, today: difficultDay, now: date(4)))
        let later = date(30).addingTimeInterval(86_400)
        XCTAssertNil(FirstCatchReturn.surface(inputs: reader, today: .day(containing: later), now: later))
    }

    func testASecondKettleContinuesOnlyTheStoryTheReaderKept() throws {
        let original = page("The kettle sang twice.", on: 3)
        let morning = BookDay.day(containing: date(4))
        let first = try XCTUnwrap(FirstCatchReturn.surface(inputs: inputs(startedOn: 3, pages: [original]),
                                                          today: morning, now: date(4)))
        let saved = BookPage(type: .bookRemembered, createdAt: date(4), promptText: first.prompt,
                             userInput: first.payload.body, tags: ["remembered-page:\(original.id)"],
                             origin: .generated, metadata: first.payload.metadata)
        let second = page("The kettle clicked off just as the rain started.", on: 16)
        func visit(_ pages: [BookPage], day: Int = 17, block: Bool = false) throws -> SurfacePage {
            var reader = inputs(startedOn: 3, pages: pages + [second])
            reader.resurfacingCandidates = [second]
            if block {
                reader.bookReadingBoundaries = [BookReadingBoundary(
                    id: try XCTUnwrap(BookObservationLedger.key(for: first)), createdAt: date(5))]
            }
            let today = BookDay.day(containing: date(day))
            return try XCTUnwrap(BookRememberedPageSourceAdapter().candidates(
                for: today, context: CuratorContext.make(for: today), inputs: reader, now: date(day)).first)
        }
        let unseen = try visit([original])
        XCTAssertEqual(unseen.payload.metadata["insideChapter"], "1")
        XCTAssertNil(unseen.payload.metadata["insideEarlierLeafID"])
        let sequel = try visit([original, saved])
        XCTAssertEqual(sequel.payload.metadata["insideChapter"], "2")
        XCTAssertEqual(sequel.payload.metadata["insideEarlierLeafID"], saved.id)
        XCTAssertEqual(sequel.payload.metadata["rememberedText"], second.userInput)
        XCTAssertEqual(BookObservationLedger.evidencePageIDs(for: sequel), [second.id, original.id, saved.id])
        XCTAssertTrue(sequel.payload.body.contains("blew bubbles"))
        XCTAssertFalse(sequel.payload.body.contains(original.userInput))
        XCTAssertNil(sequel.payload.metadata["tinyAction"])
        XCTAssertEqual(BookObservationLedger.key(for: unseen), BookObservationLedger.key(for: sequel))

        var sealed = original
        sealed.tags.append(ReaderShelf.sealedTag)
        var revised = original
        revised.userInput = "A kettle sat on a shelf."
        for archive in [[sealed, saved], [revised, saved], [saved]] {
            XCTAssertNil(try visit(archive).payload.metadata["insideChapter"])
        }
        XCTAssertNil(try visit([original, saved], block: true).payload.metadata["insideChapter"])
        let ending = BookPage(type: .bookRemembered, createdAt: date(17), promptText: sequel.prompt,
                              userInput: sequel.payload.body, origin: .generated, metadata: sequel.payload.metadata)
        XCTAssertNil(try visit([original, saved, ending], day: 27).payload.metadata["insideChapter"])
    }

    func testOpeningGivesASecondRequestRoomWithoutMovingTheFeastOrTheReturn() {
        let mission = loopPage("mission", .wickerDare, metadata: [DeskLoop.beatMetadataKey: "out"])
        let memory = loopPage("memory", .bookRemembered,
                              metadata: [DeskLoop.beatMetadataKey: "back", "rememberedText": "A paper moon."])
        let question = loopPage("question", .diary)
        let feast = loopPage("feast", .festival)
        let quiet = loopPage("quiet", .quotes)
        let original = [question, memory, mission, feast, quiet]
        let desk = DeskLoop.arranged(original)
        XCTAssertEqual(desk.map(\.id), ["mission", "memory", "quiet", "feast", "question"])
        XCTAssertEqual(desk.prefix(3).filter(\.isReaderFacingAsk).count, 1)
        XCTAssertEqual(DeskLoop.arranged(desk).map(\.id), desk.map(\.id))
        let busy = [mission, memory, question, loopPage("spell", .spell), quiet]
        XCTAssertEqual(DeskLoop.arranged(busy).map(\.id), busy.map(\.id))
    }

    /// The desk is re-sorted after it's built; the loop comes back to the
    /// front. A door lesson never takes the first leaf, so the way out does.
    func testTheLoopSurvivesTheDesksReSort() {
        let door = loopPage("pagewright", .helpTips, metadata: ["firstRunStep": "pagewright-intro", "opensPagewright": "true"])
        let out = loopPage("dare", .wickerDare, metadata: [DeskLoop.beatMetadataKey: "out"])
        let back = loopPage("story", .narrativeOS, metadata: [DeskLoop.beatMetadataKey: "back"])
        let shuffled = [loopPage("quotes", .quotes), back, loopPage("fuel", .fuel), door, out]
        XCTAssertEqual(DeskLoop.arranged(shuffled).map(\.id), ["dare", "pagewright", "story", "quotes", "fuel"])

        let move = loopPage("belief", .helpTips, metadata: ["firstDoorApprenticeshipDay": "2"])
        XCTAssertEqual(DeskLoop.arranged([loopPage("quotes", .quotes), out, move, back]).map(\.id),
                       ["belief", "dare", "story", "quotes"])
    }

    /// The First Mission shows where Capture is by opening it, and its words
    /// point at the glowing tab rather than listing the whole edge.
    func testTheFirstMissionPointsAtCapture() {
        let mission = FirstRunPageSequence.firstMissionSurface(playerName: "Ada")
        XCTAssertEqual(mission.payload.metadata["opensCapture"], "true")
        XCTAssertEqual(mission.leafInvitation?.title, "Show me where")
        XCTAssertEqual(mission.leafPresentation, .activityPreview)
        XCTAssertTrue(mission.payload.body.contains("tap Capture on my edge"))
        XCTAssertFalse(mission.payload.body.contains("wax seals"))
    }

    func testAReaderWithNothingKeptIsStillSentOut() {
        let reader = inputs(startedOn: 3)
        let today = BookDay(id: BookDay.id(for: date(3)), date: date(3), pages: [])
        let desk = DeskLoop.spine([loopPage("quotes", .quotes), loopPage("atlas", .marginsAtlas), loopPage("dare", .wickerDare)],
                                  inputs: reader, today: today, now: date(3, hour: 20))
        XCTAssertEqual(desk.map(\.id), ["dare", "quotes", "atlas"], "nothing of theirs to give back yet")
    }

    func testALessonThatSendsTheReaderOutIsTheWayOut() {
        let reader = inputs(startedOn: 3)
        let today = BookDay(id: BookDay.id(for: date(3)), date: date(3), pages: [])
        let mission = loopPage("mission", .helpTips, metadata: ["firstRunStep": "first-mission"])
        let desk = DeskLoop.spine([mission, loopPage("quotes", .quotes), loopPage("dare", .wickerDare)],
                                  inputs: reader, today: today, now: date(3))
        XCTAssertEqual(desk.map(\.id), ["mission", "quotes", "dare"], "one ask at a time")
    }

    func testTheAcademyGrowsWithDaysAndKeptPages() {
        let start = inputs(startedOn: 3)
        let night = AcademyEnvelopment.envelop(academyBench, inputs: start, today: nil, now: date(3, hour: 20))
        let dayFive = AcademyEnvelopment.envelop(academyBench, inputs: start, today: nil, now: date(8))
        XCTAssertGreaterThan(dayFive.count, night.count)

        let eager = inputs(startedOn: 3, pages: (0..<12).map { page("A kept sentence with some substance number \($0).", on: 3, hour: 10 + $0) })
        XCTAssertEqual(AcademyEnvelopment.stage(inputs: eager, today: nil, now: date(4))?.warIsOpen, true,
                       "an eager reader is drawn in sooner")
        let enveloped = AcademyEnvelopment.stage(inputs: start, today: nil, now: date(20))
        XCTAssertNil(enveloped?.academyPages, "no limits once the reader is in")
        XCTAssertEqual(enveloped?.warIsOpen, true)
        XCTAssertNil(AcademyEnvelopment.stage(inputs: start, today: nil, now: date(3 + AcademyEnvelopment.introductionWindowDays)),
                     "an old Book is left alone")
        XCTAssertNil(AcademyEnvelopment.stage(inputs: .empty, today: nil, now: date(4)), "a Book that hasn't begun is untouched")
    }

    func testANewFaceIsIntroducedOnceAndAMetOneIsNot() {
        var reader = inputs(startedOn: 3)
        let note = cast("note", type: .note, body: "Professor Cedric Stonebrook just slipped you a note.")
        let first = AcademyEnvelopment.envelop([note], inputs: reader, today: nil, now: date(4))
        XCTAssertTrue(first.first?.payload.body.hasPrefix("Professor Cedric Stonebrook is slow on purpose.") == true)

        reader.firstRunEngagedKeys = Set(AcademyEnvelopment.metKeys(for: first))
        let later = AcademyEnvelopment.envelop([note], inputs: reader, today: nil, now: date(5))
        XCTAssertEqual(later.first?.payload.body, note.payload.body)
    }

    func testThePactWarWaitsAndThenArrivesExplained() {
        let reader = inputs(startedOn: 3)
        let verdict = cast("verdict", type: .pactVerdict, body: "Two Talismans have stopped on words you wrote.")
        XCTAssertTrue(AcademyEnvelopment.envelop([verdict], inputs: reader, today: nil, now: date(5)).isEmpty)

        let arrived = AcademyEnvelopment.envelop([verdict], inputs: reader, today: nil, now: date(8))
        XCTAssertTrue(arrived.first?.payload.body.hasPrefix(AcademyEnvelopment.warIntroduction) == true)
        var after = reader
        after.firstRunEngagedKeys = Set(AcademyEnvelopment.metKeys(for: arrived))
        XCTAssertEqual(AcademyEnvelopment.envelop([verdict], inputs: after, today: nil, now: date(9)).first?.payload.body,
                       verdict.payload.body)
    }

    func testCastNamesMatchWholeCapitalisedWordsOnly() {
        let page = cast("x", type: .todaysSky, body: "A penny for the Moon. Orion is up. Mookish weather.")
        XCTAssertTrue(AcademyEnvelopment.faces(namedIn: page).isEmpty)
        let named = cast("y", type: .note, body: "Zara said Professor Mook was late again.")
        XCTAssertEqual(AcademyEnvelopment.faces(namedIn: named), ["zara-finch", "professor-thaddeus-mook"])
    }

    func testAReaderWhoSkippedTheQuestionsStillHasAFirstWeek() {
        var inputs = BookSourceInputs.empty
        let first = page("The kettle clicked off just as the rain started.", on: 3)
        inputs.days = [BookDay(id: BookDay.id(for: first.createdAt), date: first.createdAt, pages: [first])]
        XCTAssertEqual(FirstWeek.readerDay(inputs: inputs, now: date(4)), 1, "counted from the first kept Page")
        XCTAssertNotNil(AcademyEnvelopment.stage(inputs: inputs, today: nil, now: date(4)))
    }

    func testWickerIsAlreadyMetAfterHowWeMet() {
        var reader = inputs(startedOn: 3)
        reader.selfFacts.append(SelfFact(
            id: "onboarding-wicker-roll", questionID: "onboarding-wicker-roll", question: "Roll", answer: "97",
            bookTranslation: "", sensitivity: .delight, usePermission: .privateContext, tags: ["onboarding"],
            createdAt: date(3, hour: 9), updatedAt: date(3, hour: 9)
        ))
        XCTAssertTrue(AcademyEnvelopment.met(inputs: reader).contains(AcademyEnvelopment.metKey("wicker-eddies")))
    }

    func testTheCensusCountsTheReaderBeforeTheCast() {
        var inputs = inputs(startedOn: 3, pages: [page("The kettle clicked off just as the rain started.", on: 3)])
        inputs.relationshipField = ["a|b": RelationshipTie(warmth: 1)]
        let today = BookDay(id: BookDay.id(for: date(4)), date: date(4), pages: [])
        let census = BookTodayCensusProjector.census(for: today, inputs: inputs, relationship: BookRelationshipSnapshot.firstOpening, now: date(4))
        let held = BookTodayCensusProjector.academyCensusFactIDs.union(["changed-relationships", "relationship-receipts"])
        XCTAssertTrue(census.facts.allSatisfy { !held.contains($0.id) }, "\(census.facts.map { $0.id })")
    }

}
