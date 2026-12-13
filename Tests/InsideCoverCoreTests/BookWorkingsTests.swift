import XCTest
@testable import InsideCoverCore

final class BookWorkingsTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour
        ))!
    }

    private func openLedger(appetite: BookWorkingAppetite = .alive) -> BookWorkingLedger {
        BookWorkingLedger(authority: BookWorkingAuthority(
            isEnabled: true,
            appetite: appetite,
            allowsCalendarOpenings: true,
            allowsNotificationSummons: true,
            earliestHour: 17,
            latestHour: 22,
            grantedAt: date(2026, 7, 1),
            pausedUntil: nil
        ))
    }

    private func working(
        id: String,
        createdAt: Date,
        startsAt: Date,
        status: BookWorkingStatus = .arranged,
        grounding: BookWorkingGrounding? = nil
    ) -> BookWorking {
        BookWorking(
            id: id,
            recipeID: "test",
            initiatorKind: .book,
            initiatorID: "the-book",
            initiatorName: "The Book",
            title: "A Test Opening",
            summons: "The Book moved.",
            invitation: "Notice one thing.",
            returnPrompt: "What happened?",
            createdAt: createdAt,
            startsAt: startsAt,
            endsAt: startsAt.addingTimeInterval(40 * 60),
            status: status,
            effects: [
                BookWorkingEffect(
                    id: "\(id)-calendar",
                    kind: .calendarOpening,
                    status: .executed,
                    attemptedAt: createdAt,
                    detail: "written"
                )
            ],
            grounding: grounding
        )
    }

    private func keptLine(_ index: Int, day: Int) -> BookPage {
        BookPage(
            id: "kept-\(index)",
            type: .souvenir,
            createdAt: date(2026, 7, day, 10 + (index % 6)),
            promptText: "Keep one exact detail.",
            userInput: "Exact ordinary detail number \(index) remained in the light.",
            tags: ["souvenir"]
        )
    }

    private func invitationCandidates(
        inputs: BookSourceInputs,
        now: Date? = nil,
        distress: Bool = false
    ) -> [SurfacePage] {
        let evaluationDate = now ?? date(2026, 7, 20, 10)
        let today = BookDay(
            id: BookDay.id(for: evaluationDate),
            date: evaluationDate,
            pages: []
        )
        var context = CuratorContext.make(for: today)
        if distress {
            context.distress = DistressSignals(isActive: true, reasons: ["test"])
        }
        return BookWorkingInvitationPageSourceAdapter().candidates(
            for: today,
            context: context,
            inputs: inputs,
            now: evaluationDate
        )
    }

    private func matureInvitationInputs() -> BookSourceInputs {
        let pages = (1...12).map { keptLine($0, day: (($0 - 1) / 4) + 1) }
        var inputs = BookSourceInputs.empty
        inputs.days = Dictionary(grouping: pages) { BookDay.id(for: $0.createdAt) }
            .map { id, pages in
                BookDay(id: id, date: pages[0].createdAt, pages: pages)
            }
        return inputs
    }

    func testSealedPactCannotPrepareAWorking() {
        let now = date(2026, 7, 20, 10)
        let plan = BookWorkingEngine.reconcile(
            ledger: .empty,
            context: BookWorkingContext(now: now, calendarEvents: [], distressActive: false),
            calendar: calendar
        )
        XCTAssertNil(plan.newlyPrepared)
        XCTAssertNil(plan.ledger.current)
    }

    func testAlivePactPreparesAnAttributableWorkingInsideBoundedHours() throws {
        let now = date(2026, 7, 20, 10)
        let wickerBusiness = try XCTUnwrap(
            CastUndertakingEngine.seeded(existing: [], now: now)
                .first(where: { $0.actorID == "wicker-eddies" })
        )
        let plan = BookWorkingEngine.reconcile(
            ledger: openLedger(),
            context: BookWorkingContext(
                now: now,
                calendarEvents: [],
                distressActive: false,
                activeUndertakings: [wickerBusiness]
            ),
            calendar: calendar
        )
        let working = try XCTUnwrap(plan.newlyPrepared)
        let startHour = calendar.component(.hour, from: working.startsAt)
        XCTAssertGreaterThanOrEqual(startHour, 17)
        XCTAssertLessThan(startHour, 22)
        XCTAssertGreaterThanOrEqual(working.startsAt.timeIntervalSince(now), 3 * 3_600)
        XCTAssertFalse(working.initiatorName.isEmpty)
        XCTAssertEqual(working.initiatorKind, .book)
        XCTAssertEqual(working.initiatorName, "The Book")
        XCTAssertEqual(Set(working.effects.map(\.kind)), Set(BookWorkingEffectKind.allCases))
    }

    func testFirstBookWorkingIsShapedByASafeKeptPageWithoutQuotingItOutside() throws {
        let now = date(2026, 7, 20, 10)
        let sourceWords = "The kitchen window held a small square of gold after the rain."
        let sourcePage = BookPage(
            id: "ordinary-source",
            type: .souvenir,
            createdAt: date(2026, 7, 19, 20),
            promptText: "Keep one exact detail.",
            userInput: sourceWords,
            tags: ["souvenir"]
        )
        let working = try XCTUnwrap(BookWorkingEngine.reconcile(
            ledger: openLedger(),
            context: BookWorkingContext(
                now: now,
                calendarEvents: [],
                distressActive: false,
                groundingPages: [sourcePage]
            ),
            calendar: calendar
        ).newlyPrepared)

        XCTAssertEqual(working.grounding?.sourcePageID, sourcePage.id)
        XCTAssertEqual(working.grounding?.lens, .weatherAndLight)
        XCTAssertEqual(working.invitation, BookWorkingGroundingLens.weatherAndLight.outsideInvitation)
        XCTAssertEqual(working.summons, working.invitation)
        XCTAssertFalse(working.title.contains(sourceWords))
        XCTAssertFalse(working.summons.contains(sourceWords))
        XCTAssertFalse(working.invitation.contains(sourceWords))
    }

    func testGroundingRejectsSensitiveGeneratedAndOpenWritingPages() {
        let body = BookPage(
            id: "body",
            type: .body,
            createdAt: date(2026, 7, 18),
            promptText: "Body",
            userInput: "A private bodily detail lives here."
        )
        let sensitive = BookPage(
            id: "sensitive",
            type: .souvenir,
            createdAt: date(2026, 7, 19),
            promptText: "Souvenir",
            userInput: "A locally sensitive ordinary detail lives here.",
            privacy: .localSensitive
        )
        let generated = BookPage(
            id: "generated",
            type: .souvenir,
            createdAt: date(2026, 7, 20),
            promptText: "Souvenir",
            userInput: "The Book generated these words itself.",
            origin: .generated
        )
        let openWriting = BookPage(
            id: "open-writing",
            type: .plainPage,
            createdAt: date(2026, 7, 21),
            promptText: "",
            userInput: "Anything at all might be written here."
        )

        XCTAssertNil(BookWorkingGrounding.select(from: [body, sensitive, generated, openWriting]))
    }

    func testGroundingMovesToAnotherPageAfterOneHasAlreadyBeenUsed() throws {
        let older = BookPage(
            id: "older",
            type: .souvenir,
            createdAt: date(2026, 7, 17),
            promptText: "Keep one detail.",
            userInput: "A brass key warmed in the sun."
        )
        let newer = BookPage(
            id: "newer",
            type: .location,
            createdAt: date(2026, 7, 18),
            promptText: "Mark one place.",
            userInput: "The garden gate opened onto rain."
        )

        XCTAssertEqual(
            BookWorkingGrounding.select(from: [older, newer])?.sourcePageID,
            newer.id
        )
        XCTAssertEqual(
            BookWorkingGrounding.select(from: [older, newer], excluding: [newer.id])?.sourcePageID,
            older.id
        )
    }

    func testInvitationWaitsForAnEarnedReadBackAndTheSecondWeek() {
        let pages = (1...6).map { keptLine($0, day: (($0 - 1) / 2) + 1) }
        var inputs = BookSourceInputs.empty
        inputs.days = Dictionary(grouping: pages) { BookDay.id(for: $0.createdAt) }
            .map { id, pages in
                BookDay(id: id, date: pages[0].createdAt, pages: pages)
            }

        XCTAssertTrue(invitationCandidates(inputs: inputs).isEmpty)

        let firstReading = BookPage(
            id: "kept-first-reading",
            type: .bookNotices,
            createdAt: date(2026, 7, 4, 20),
            promptText: "I Read Back",
            userInput: "",
            tags: ["first-reading", "book-notices"]
        )
        inputs.days.append(BookDay(
            id: BookDay.id(for: firstReading.createdAt),
            date: firstReading.createdAt,
            pages: [firstReading]
        ))
        XCTAssertTrue(
            invitationCandidates(inputs: inputs, now: date(2026, 7, 7, 10)).isEmpty,
            "The Book must not ask for standing authority during its first week."
        )

        let invitation = invitationCandidates(inputs: inputs, now: date(2026, 7, 8, 10))
        XCTAssertEqual(invitation.first?.payload.metadata["bookWorkingInvitation"], "true")
        XCTAssertEqual(invitation.first?.payload.metadata["milestone"], "true")
        XCTAssertEqual(invitation.first?.payload.metadata["automaticRepeatRestDays"], "30")
        XCTAssertEqual(invitation.first?.payload.headline, "I Want Hands")
        XCTAssertTrue(invitation.first?.payload.body.contains("bite my own margins") == true)
    }

    func testMatureButNewArchiveStillWaitsForTheSecondWeek() {
        XCTAssertTrue(
            invitationCandidates(
                inputs: matureInvitationInputs(),
                now: date(2026, 7, 7, 10)
            ).isEmpty
        )
    }

    func testMatureArchiveCanReceiveInvitationWithoutHistoricalFirstReading() {
        XCTAssertEqual(invitationCandidates(inputs: matureInvitationInputs()).count, 1)
    }

    func testInvitationYieldsAfterPactButNotOnAHardDay() {
        var inputs = matureInvitationInputs()
        XCTAssertEqual(invitationCandidates(inputs: inputs, distress: true).count, 1)

        inputs.bookWorkings = openLedger()
        XCTAssertTrue(invitationCandidates(inputs: inputs).isEmpty)
    }

    func testPlannerAvoidsOccupiedCalendarTimeWithABuffer() throws {
        let now = date(2026, 7, 20, 10)
        let occupied = CalendarEventSignal(
            id: "busy-evening",
            title: "Private event",
            startsAt: date(2026, 7, 20, 16),
            endsAt: date(2026, 7, 20, 23),
            isAllDay: false
        )
        let working = try XCTUnwrap(BookWorkingEngine.reconcile(
            ledger: openLedger(),
            context: BookWorkingContext(now: now, calendarEvents: [occupied], distressActive: false),
            calendar: calendar
        ).newlyPrepared)
        XCTAssertFalse(calendar.isDate(working.startsAt, inSameDayAs: now))
        XCTAssertGreaterThanOrEqual(working.startsAt, occupied.endsAt!)
    }

    func testDistressAndRollingWeekLimitBothProduceSilence() {
        let now = date(2026, 7, 20, 10)
        XCTAssertNil(BookWorkingEngine.reconcile(
            ledger: openLedger(),
            context: BookWorkingContext(now: now, calendarEvents: [], distressActive: true),
            calendar: calendar
        ).newlyPrepared)

        var capped = openLedger()
        capped.history = (0..<3).map { offset in
            let hoursAgo = Double((offset + 2) * 40)
            let createdAt = now.addingTimeInterval(-hoursAgo * 3_600)
            return working(
                id: "recent-\(offset)",
                createdAt: createdAt,
                startsAt: createdAt.addingTimeInterval(4 * 3_600),
                status: .elapsed
            )
        }
        XCTAssertNil(BookWorkingEngine.reconcile(
            ledger: capped,
            context: BookWorkingContext(now: now, calendarEvents: [], distressActive: false),
            calendar: calendar
        ).newlyPrepared)
    }

    func testMinimumGapPreventsBurstingEvenBelowWeeklyLimit() {
        let now = date(2026, 7, 20, 10)
        var ledger = openLedger()
        ledger.history = [working(
            id: "yesterday",
            createdAt: now.addingTimeInterval(-24 * 3_600),
            startsAt: now.addingTimeInterval(-20 * 3_600),
            status: .elapsed
        )]
        XCTAssertNil(BookWorkingEngine.reconcile(
            ledger: ledger,
            context: BookWorkingContext(now: now, calendarEvents: [], distressActive: false),
            calendar: calendar
        ).newlyPrepared)
    }

    func testRevocationCancelsTheCurrentCausalChain() throws {
        let now = date(2026, 7, 20, 10)
        var ledger = openLedger()
        ledger.current = working(
            id: "current",
            createdAt: now,
            startsAt: date(2026, 7, 20, 18)
        )
        let cancelled = try XCTUnwrap(ledger.cancelCurrent(at: now.addingTimeInterval(60)))
        XCTAssertNil(ledger.current)
        XCTAssertEqual(cancelled.status, .cancelled)
        XCTAssertTrue(cancelled.effects.allSatisfy { $0.status == .cancelled })
        XCTAssertEqual(ledger.history.last?.id, "current")
    }

    func testElapsedWorkingReturnsAsTypedLivedEvidence() throws {
        let now = date(2026, 7, 21, 10)
        let sourcePage = BookPage(
            id: "working-source",
            type: .souvenir,
            createdAt: date(2026, 7, 21, 9),
            promptText: "Keep one exact detail.",
            userInput: "A red kite crossed the pharmacy roof after rain.",
            tags: ["souvenir"]
        )
        var ledger = openLedger()
        ledger.history = [working(
            id: "returned-working",
            createdAt: date(2026, 7, 20, 10),
            startsAt: date(2026, 7, 20, 18),
            status: .elapsed,
            grounding: BookWorkingGrounding(
                sourcePageID: sourcePage.id,
                sourcePageType: sourcePage.type,
                lens: .weatherAndLight
            )
        )]
        var inputs = BookSourceInputs()
        inputs.bookWorkings = ledger
        let returnDay = BookDay(id: "2026-07-21", date: now, pages: [sourcePage])
        let surface = try XCTUnwrap(BookWorkingReturnPageSourceAdapter().candidates(
            for: returnDay,
            context: CuratorContext.make(for: returnDay),
            inputs: inputs,
            now: now
        ).first)
        XCTAssertEqual(surface.payload.metadata["bookWorkingID"], "returned-working")
        XCTAssertEqual(surface.payload.metadata["bookWorkingGroundingPageID"], sourcePage.id)
        XCTAssertTrue(surface.payload.body.contains(sourcePage.userInput))
        XCTAssertTrue(surface.detail.contains("wasn't random"))

        inputs.days = []
        let withdrawnSurface = try XCTUnwrap(BookWorkingReturnPageSourceAdapter().candidates(
            for: BookDay(id: "2026-07-21", date: now, pages: []),
            context: CuratorContext.make(for: BookDay(id: "2026-07-21", date: now, pages: [])),
            inputs: inputs,
            now: now
        ).first)
        XCTAssertNil(withdrawnSurface.payload.metadata["bookWorkingGroundingPageID"])
        XCTAssertFalse(withdrawnSurface.payload.body.contains(sourcePage.userInput))

        let receipt = try XCTUnwrap(LivedQuestReceipt.from(
            surface: surface,
            readerInput: "A red kite over the pharmacy roof.",
            mediaAssets: [],
            completedAt: now
        ))
        XCTAssertEqual(receipt.kind, .bookWorking)
        XCTAssertEqual(receipt.questID, "returned-working")
        XCTAssertTrue(receipt.hasWrittenProof)
    }

    private func pastFirstOpening() -> BookWorkingLedger {
        var ledger = openLedger()
        ledger.history = [working(id: "first", createdAt: date(2026, 7, 10, 11),
                                  startsAt: date(2026, 7, 10, 18), status: .returned)]
        return ledger
    }

    func testKeptAnswerCanVisitButTheExchangeStaysHome() throws {
        let now = date(2026, 7, 20, 10)
        let letter = BookPage(id: "private-letter", type: .letter, createdAt: date(2026, 7, 17),
                              promptText: "Letter", userInput: "I have a problem with the filing.",
                              playerReply: "Try filing the moths under lamps.",
                              tags: ["sender:penny-blackletter"], origin: .generated)
        var day = BookDay(id: "mail", date: letter.createdAt, pages: [letter])
        let exchange = try XCTUnwrap(CastCorrespondence.next(desk: WritingDesk(), days: [day], now: now))
        let privateLine = "I filed the moths under lamps. The drawer glows now. I can find it with my eyes shut."
        let surface = try XCTUnwrap(exchange.finishedNote(privateLine))
        let note = BookPage(id: "private-note", type: .note, createdAt: now, promptText: surface.prompt,
                            userInput: privateLine, tags: [WritingDeskPlanner.heldTag], origin: .generated,
                            metadata: surface.payload.metadata)
        day.pages.append(note)
        func plan(_ mail: BookDay) -> BookWorkingPlan {
            BookWorkingEngine.reconcile(ledger: pastFirstOpening(), context: BookWorkingContext(
                now: now, calendarEvents: [], distressActive: false, correspondenceDays: [mail]
            ), calendar: calendar)
        }
        var ledger = plan(day).ledger
        let visit = try XCTUnwrap(ledger.current)
        XCTAssertEqual(visit.visit?.noteID, note.id)
        XCTAssertEqual(visit.initiatorID, "penny-blackletter")
        XCTAssertNil(visit.sourceUndertakingID)
        XCTAssertTrue(visit.summons.contains("moth"))
        XCTAssertEqual(visit.endsAt.timeIntervalSince(visit.startsAt), 600)
        XCTAssertTrue(visit.returnPrompt.isEmpty)
        XCTAssertNil(ledger.visitStory(in: [day], now: now, calendar: calendar))
        ledger.recordEffect(workingID: visit.id, kind: .widgetMark, succeeded: true, at: now)
        let story = try XCTUnwrap(ledger.visitStory(in: [day], now: now, forWidget: true, calendar: calendar))
        XCTAssertNil(story.message(at: now))
        XCTAssertEqual(story.message(at: visit.startsAt), visit.summons)
        XCTAssertEqual(story.message(at: visit.endsAt), visit.visit?.after)
        XCTAssertNil(story.message(at: story.fadesAt))
        XCTAssertEqual(story.changes(after: now), [visit.startsAt, visit.endsAt, story.fadesAt])
        let outside = String(decoding: try JSONEncoder().encode(story), as: UTF8.self) + visit.invitation + visit.id
        for secret in [letter.id, note.id, letter.playerReply, privateLine, "drawer glows"] {
            XCTAssertFalse(outside.contains(secret))
        }
        XCTAssertEqual(try JSONDecoder().decode(BookWorkingLedger.self, from: JSONEncoder().encode(ledger)), ledger)
        var changed = day
        changed.pages[0].playerReply = "Try filing the moths under books."
        XCTAssertNil(ledger.visitStory(in: [changed], now: now, calendar: calendar))
        XCTAssertNil(plan(changed).newlyPrepared?.visit)
        day.pages[1].tags.append(ReaderShelf.sealedTag)
        XCTAssertNil(ledger.visitStory(in: [day], now: now, calendar: calendar))
        XCTAssertNil(plan(day).newlyPrepared?.visit)
        XCTAssertNil(ledger.visitStory(in: [], now: now, calendar: calendar))
    }

    func testVisitUsesAnExistingSlotAndNeverBecomesAnUnansweredErrand() throws {
        let now = date(2026, 7, 20, 10)
        let business = try XCTUnwrap(CastUndertakingEngine.seeded(existing: [], now: now)
            .first { $0.actorID == "wicker-eddies" })
        var context = BookWorkingContext(now: now, calendarEvents: [], distressActive: false,
                                         activeUndertakings: [business])
        func plan(_ ledger: BookWorkingLedger, wanted: String? = nil) -> BookWorkingPlan {
            BookWorkingEngine.reconcile(ledger: ledger, context: context, preferredRecipeID: wanted, calendar: calendar)
        }
        XCTAssertNil(plan(.empty).newlyPrepared)
        XCTAssertNil(plan(openLedger()).newlyPrepared?.visit)
        XCTAssertEqual(plan(pastFirstOpening(), wanted: "book-stolen-opening").newlyPrepared?.recipeID,
                       "book-stolen-opening")
        context.distressActive = true
        XCTAssertNil(plan(pastFirstOpening()).newlyPrepared)
        context.distressActive = false
        var ledger = plan(pastFirstOpening()).ledger
        let visit = try XCTUnwrap(ledger.current)
        XCTAssertNotNil(visit.visit)
        XCTAssertEqual(visit.sourceUndertakingID, business.id)
        ledger.recordEffect(workingID: visit.id, kind: .widgetMark, succeeded: true, at: now)
        ledger.advance(to: visit.endsAt)
        ledger.recordReturn(workingID: visit.id, at: visit.endsAt)
        XCTAssertEqual(ledger.history.last?.status, .elapsed)
        var inputs = BookSourceInputs.empty
        inputs.bookWorkings = ledger
        // The older errand was never answered. A visit must not dig it up.
        inputs.bookWorkings.history[0].status = .elapsed
        let day = BookDay(id: "visit", date: visit.endsAt, pages: [])
        XCTAssertTrue(BookWorkingReturnPageSourceAdapter().candidates(
            for: day, context: CuratorContext.make(for: day), inputs: inputs, now: visit.endsAt
        ).isEmpty)
        XCTAssertTrue(WorkingProjector.features(forDay: day, in: GrimoireSlice(
            days: [day], workings: [visit], calendar: calendar
        )).isEmpty)
        context.now = visit.endsAt
        XCTAssertNil(plan(ledger).newlyPrepared)
        XCTAssertEqual(ledger.visitStory(in: [], now: context.now, calendar: calendar)?.message(at: context.now),
                       visit.visit?.after)
        context.now = now.addingTimeInterval(48 * 3600)
        let next = try XCTUnwrap(plan(ledger).newlyPrepared)
        XCTAssertNil(next.visit)
        ledger.authority.isEnabled = false
        XCTAssertNil(ledger.visitStory(in: [], now: visit.endsAt, calendar: calendar))
    }

    func testMoonVisitsUseTheEveningSkyWithoutBorrowingAPage() throws {
        for (day, phase) in [(14, "New Moon"), (29, "Full Moon")] {
            let now = date(2026, 7, day, 10)
            let result = BookWorkingEngine.reconcile(
                ledger: pastFirstOpening(),
                context: BookWorkingContext(now: now, calendarEvents: [], distressActive: false,
                                            groundingPages: [keptLine(1, day: 8)]),
                calendar: calendar
            )
            let working = try XCTUnwrap(result.newlyPrepared)
            XCTAssertEqual(MoonPhaseCalendar.phase(on: working.startsAt).name, phase)
            XCTAssertNotNil(working.visit)
            XCTAssertEqual(working.initiatorKind, .book)
            XCTAssertNil(working.grounding)
            XCTAssertEqual(working.invitation, working.summons)
            XCTAssertFalse(working.summons.contains("?"))
        }
    }

    func testNinetyMorningsWithNoMailRespectThePactAndLeaveSpaceBetweenVisits() {
        for appetite in BookWorkingAppetite.allCases {
            var ledger = openLedger(appetite: appetite)
            var plans: [BookWorking] = []
            for day in 0..<90 {
                let now = date(2026, 7, 1, 10).addingTimeInterval(Double(day) * 86_400)
                let plan = BookWorkingEngine.reconcile(
                    ledger: ledger, context: BookWorkingContext(now: now, calendarEvents: [], distressActive: false),
                    calendar: calendar
                )
                ledger = plan.ledger
                guard let next = plan.newlyPrepared else { continue }
                if let last = plans.last {
                    XCTAssertGreaterThanOrEqual(now.timeIntervalSince(last.createdAt), appetite.minimumGap)
                    XCTAssertTrue(last.visit == nil || next.visit == nil)
                }
                let week = plans.filter { now.timeIntervalSince($0.createdAt) <= 7 * 86_400 }
                XCTAssertLessThan(week.count, appetite.rollingWeekLimit)
                if next.visit != nil {
                    XCTAssertFalse(plans.contains { $0.recipeID == next.recipeID && now.timeIntervalSince($0.createdAt) < 28 * 86_400 })
                }
                plans.append(next)
            }
            XCTAssertTrue(plans.contains { $0.visit != nil }, "No visits at \(appetite)")
        }
    }
}
