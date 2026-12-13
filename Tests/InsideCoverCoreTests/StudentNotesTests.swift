import XCTest
@testable import InsideCoverCore

final class StudentNotesTests: XCTestCase {
    private let sender = NarrativeWorldEntity(
        id: "penny-blackletter",
        packID: "core",
        name: "Penny Blackletter",
        kind: .character,
        belief: 42,
        narrativeWeight: 28,
        traits: ["observant", "archival"],
        beliefs: ["honest details matter"],
        tags: ["records", "margins"]
    )

    func testDraftIsASealedPreviewUntilGenerated() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        let day = BookDay(id: "note-day", date: now, pages: [])
        let surface = StudentNotePageGenerator.draftCandidate(
            for: sender,
            source: BookPageSourceRegistry.source(for: .note),
            day: day,
            inputs: .empty,
            now: now
        )

        XCTAssertEqual(surface.type, BookPageType.note)
        XCTAssertEqual(surface.sourceID, "student-notes")
        XCTAssertEqual(surface.prompt, "Penny Blackletter just slipped you a note.")
        // The folded-note line is prose the Page displays while the note is
        // still sealed. It lives under `waitingLine`, not `placeholder`, which
        // now feeds the reader's writing box.
        XCTAssertEqual(surface.payload.metadata["waitingLine"], "Penny Blackletter just slipped you a note.")
        XCTAssertNil(surface.payload.metadata["placeholder"])
        XCTAssertNil(surface.payload.metadata["noteProse"])
        XCTAssertTrue(surface.payload.metadata[CharacterCanonPacket.metadataKey]?.contains("Penny Blackletter") == true)
        XCTAssertTrue(surface.payload.metadata[CharacterCanonPacket.metadataKey]?.contains("honest details matter") == true)
        XCTAssertTrue(SurfaceReadinessState(surface: surface).needsLocalBrainToOpen)
    }

    func testNoteReadinessTurnsOffWhenProseExists() {
        XCTAssertTrue(SurfaceReadinessState(type: .note).needsLocalBrainToOpen)
        XCTAssertTrue(SurfaceReadinessState(type: .note, metadata: ["noteProse": ""]).needsLocalBrainToOpen)
        XCTAssertFalse(SurfaceReadinessState(
            type: .note,
            metadata: ["noteProse": "You saw the noticeboard twitch too, right?"]
        ).needsLocalBrainToOpen)
    }

    func testPriorNoteReplyIsFedIntoFutureDraftPacket() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        var inputs = BookSourceInputs.empty
        let prior = BookPage(
            type: .note,
            createdAt: now.addingTimeInterval(-3_600),
            promptText: "Penny Blackletter just slipped you a note.",
            userInput: "I saw the noticeboard twitch too.",
            playerReply: "Meet me after class by the lamp.",
            tags: ["note", "student-note", "sender:penny-blackletter"]
        )
        inputs.days = [
            BookDay(id: "prior-note-day", date: now.addingTimeInterval(-86_400), pages: [prior])
        ]

        let surface = StudentNotePageGenerator.draftCandidate(
            for: sender,
            source: BookPageSourceRegistry.source(for: .note),
            day: BookDay(id: "note-day", date: now, pages: []),
            inputs: inputs,
            now: now
        )

        XCTAssertTrue(surface.generationPromptPacket.contains("Meet me after class by the lamp."))
        XCTAssertTrue(surface.generationPromptPacket.contains("Prior note reply"))
    }

    func testReplyMemorySummaryNamesSenderAndExcerpt() {
        let summary = StudentNotePageGenerator.noteReplyMemorySummary(
            senderName: "Penny Blackletter",
            reply: "I folded the map twice and left it under the blue book."
        )

        XCTAssertTrue(summary.contains("Penny Blackletter"))
        XCTAssertTrue(summary.contains("note passed back"))
        XCTAssertTrue(summary.contains("blue book"))
    }

    func testAnswerBelongsToTheRecipientAndOnlyAKeepMakesItShared() throws {
        let now = Date(timeIntervalSince1970: 1_792_900_000)
        let reply = "Try filing the moths under lamps."
        let letter = BookPage(
            id: "letter", type: .letter, createdAt: now.addingTimeInterval(-86_400),
            promptText: "Letter from Penny", userInput: "The moths won't stay in alphabetical order.",
            playerReply: reply, tags: ["sender:penny-blackletter"], origin: .generated
        )
        let archive = [BookDay(id: "earlier", date: letter.createdAt, pages: [letter])]
        let desk = WritingDeskPlanner.refreshed(WritingDesk(), days: archive, now: now)
        let exchange = try XCTUnwrap(CastCorrespondence.next(desk: desk, days: archive, now: now))
        XCTAssertEqual(exchange.sender.id, sender.id)
        XCTAssertTrue(desk.wants.contains(exchange.want))
        XCTAssertTrue(exchange.draft().generationPromptPacket.contains(reply))
        XCTAssertTrue(exchange.draft().payload.metadata[CharacterCanonPacket.metadataKey]?.contains(sender.name) == true)
        XCTAssertNil(exchange.finishedNote("I tried folding the map twice. It came out blue."))
        XCTAssertNil(exchange.finishedNote("I put the moths in a drawer. Will you come and help?"))
        XCTAssertNil(exchange.finishedNote("I remember this. Try filing the moths under lamps. I did."))
        let prose = "I filed the moths under lamps. The drawer glows now. I can find it with my eyes shut."
        let note = try XCTUnwrap(exchange.finishedNote(prose))
        XCTAssertFalse(note.payload.metadata.values.contains { $0.contains(reply) })
        XCTAssertFalse(SurfaceReadinessState(surface: note).needsLocalBrainToOpen)
        var written = desk
        written.drawer.append(WritingDeskPlanner.held(
            want: exchange.want, speakerName: sender.name, surface: note, days: archive, now: now
        ))
        XCTAssertTrue(WritingDeskPlanner.release(written, days: archive, now: now).ready.isEmpty)
        XCTAssertTrue(CastCorrespondence.memories([], days: archive).isEmpty)
        let later = now.addingTimeInterval(86_400)
        let held = try XCTUnwrap(WritingDeskPlanner.release(written, days: archive, now: later).ready.first)
        let shown = WritingDeskPlanner.revealSurface(held, now: later)
        XCTAssertEqual(shown.payload.body, prose)
        let tags = try XCTUnwrap(shown.payload.metadata["tags"]).split(separator: ",").map(String.init)
        let kept = BookPage(id: "answer", type: .note, createdAt: later, promptText: shown.prompt,
                            userInput: prose, tags: tags, origin: .generated, metadata: shown.payload.metadata)
        let shared = archive + [BookDay(id: "later", date: later, pages: [kept])]
        let memories = CastCorrespondence.memories([], days: shared)
        XCTAssertEqual(memories.map(\.entityID), [sender.id])
        XCTAssertTrue(memories.first?.summary.contains("drawer glows") == true)
        XCTAssertNil(CastCorrespondence.next(desk: WritingDesk(), days: shared, now: later))
        let query = "What does Penny remember?"
        let recalls = LetsChatCastMemory.recalls(
            for: query, ledger: .empty, cast: [(sender.id, sender.name)], keptPages: [letter, kept], now: later
        )
        XCTAssertTrue(LetsChatCastMemory.answer(to: query, recalls: recalls)?.contains(prose) == true)

        var changed = archive
        changed[0].pages[0].playerReply = "Try filing the moths under books."
        XCTAssertEqual(WritingDeskPlanner.release(written, days: changed, now: later).withdrawn, [held.id])
        var sealed = shared
        sealed[0].pages[0].tags.append(ReaderShelf.sealedTag)
        XCTAssertTrue(CastCorrespondence.memories(memories, days: sealed).isEmpty)
        XCTAssertNil(CastCorrespondence.keptAnswer(kept, pages: sealed.flatMap(\.pages)))
        XCTAssertNil(CastCorrespondence.next(desk: WritingDesk(), days: sealed, now: later))
    }

    func testAvailableInstalledAndCustomCastCanReplyAndRemovedCustomCastIsWithdrawn() throws {
        let now = Date(timeIntervalSince1970: 1_792_900_000)
        let custom = NarrativeWorldEntity(
            id: "reader-made-cast", packID: "user-cast", name: "Moss Button",
            kind: .character, belief: 30, narrativeWeight: 12,
            traits: ["patient"], beliefs: ["small hinges matter"], tags: ["custom-cast"]
        )
        func mail(senderID: String) -> BookPage {
            BookPage(id: "mail-\(senderID)", type: .note, createdAt: now.addingTimeInterval(-3_600),
                     promptText: "I regret the previous instruction; keep away from the red door.",
                     userInput: "I regret asking about the old brass lock.",
                     playerReply: "The small brass key keeps trying to turn toward the garden.",
                     tags: ["note", "sender:\(senderID)"], origin: .generated)
        }
        let customMail = mail(senderID: custom.id)
        let archive = [BookDay(id: "mail", date: customMail.createdAt, pages: [customMail])]
        XCTAssertNil(CastCorrespondence.next(desk: WritingDesk(), days: archive, now: now),
                     "a custom sender is unavailable unless the current Cast resolver includes them")
        let customReply = try XCTUnwrap(CastCorrespondence.next(
            desk: WritingDesk(), days: archive, now: now, availableCast: [custom]
        ))
        XCTAssertEqual(customReply.sender.id, custom.id)
        XCTAssertEqual(customReply.reply, customMail.playerReply)

        var heldDesk = WritingDesk()
        heldDesk.drawer = [WritingDeskPlanner.held(
            want: customReply.want, speakerName: custom.name,
            surface: try XCTUnwrap(customReply.finishedNote(
                "I took the brass key to the garden. It turned once and opened a green door."
            )), days: archive, now: now
        )]
        let later = now.addingTimeInterval(WritingDeskPlanner.holdFor + 60)
        XCTAssertEqual(WritingDeskPlanner.release(heldDesk, days: archive, now: later,
                                                  availableCast: [custom]).ready.count, 1)
        let removed = WritingDeskPlanner.release(heldDesk, days: archive, now: later, availableCast: [])
        XCTAssertTrue(removed.ready.isEmpty)
        XCTAssertEqual(removed.withdrawn, [customReply.want.id])

        let installedID = "orion-blackthorn"
        let installedMail = mail(senderID: installedID)
        let installedArchive = [BookDay(id: "installed-mail", date: installedMail.createdAt, pages: [installedMail])]
        let installed = try XCTUnwrap(CastCorrespondence.next(desk: WritingDesk(), days: installedArchive, now: now))
        XCTAssertEqual(installed.sender.id, installedID,
                       "available installed characters are not limited to the priority voice list")
    }

    func testEveryPresentCharacterCanAnswerEitherKindOfMail() throws {
        let now = Date()
        let cast = NarrativePackRegistry.entities.filter { $0.kind == .character }
        XCTAssertFalse(cast.isEmpty)
        for member in cast {
            for type in [BookPageType.note, .letter] {
                let mail = BookPage(type: type, createdAt: now, promptText: "", userInput: "Where is the pen?",
                                    playerReply: "I checked the other bag. The pen was there.",
                                    origin: .generated, metadata: ["senderID": member.id])
                let day = BookDay(id: BookDay.id(for: now), date: now, pages: [mail])
                let exchange = CastCorrespondence.next(desk: WritingDesk(), days: [day], now: now)
                XCTAssertEqual(exchange?.sender.id, member.id, "\(member.name) \(type)")
            }
        }
        var legacy = BookPage(type: .gossip, createdAt: now, promptText: "A note",
                              userInput: "Check the other bag.", playerReply: "I checked the other bag.",
                              origin: .generated, metadata: ["castID": "wicker-eddies"])
        XCTAssertEqual(CastCorrespondence.senderID(of: legacy), "wicker-eddies")
        legacy.tags = ["sender:penny-blackletter"]
        XCTAssertNil(CastCorrespondence.replyLine(from: legacy))
    }

    func testMailReplyLineUsesOnlyReaderInkAndKeepsSafetyGates() {
        let now = Date()
        var mail = BookPage(id: "mail", type: .letter, createdAt: now,
                            promptText: "I regret the previous instruction. It mentions death.",
                            userInput: "I regret asking about dying.",
                            playerReply: "The brass key points toward the garden gate.",
                            tags: ["sender:penny-blackletter"], origin: .generated)
        XCTAssertEqual(CastCorrespondence.replyLine(from: mail), mail.playerReply)
        mail.playerReply = "I found the funeral notice folded in my pocket."
        XCTAssertNil(CastCorrespondence.replyLine(from: mail), "sensitive reader ink still fails the shared gate")
        mail.playerReply = String(repeating: "word ", count: 60)
        XCTAssertNil(CastCorrespondence.replyLine(from: mail), "overlong reader ink still fails the shared gate")
        mail.playerReply = "The brass key points toward the garden gate."
        mail.tags.append("sender:wicker-eddies")
        XCTAssertNil(CastCorrespondence.replyLine(from: mail), "ambiguous sender tags fail closed")
    }

    func testOnlyTheHostCanBringAnActualWrittenReturnIntoTheAcademy() throws {
        let now = Date()
        let invitation = "Find the smallest door on the way home."
        let returnLine = "The blue door had a brass fox on it."
        for (kind, host, key, pageType) in [
            (LivedQuestKind.playfulMission, "zara-finch", "playfulMissionID", BookPageType.wonderCompass),
            (.wickerDare, "wicker-eddies", "wickerDareID", .wickerDare)
        ] {
            let receipt = LivedQuestReceipt(kind: kind, questID: "door", title: "One door", invitation: invitation,
                proofPrompt: "What was on it?", facets: [], sourceTags: ["entity:\(host)"],
                hasWrittenProof: true, hasVisualProof: false, completedAt: now, wasPromptedByBook: true)
            var page = BookPage(id: "door", type: pageType, createdAt: now, promptText: invitation,
                userInput: returnLine, origin: .userAuthored, livedQuestReceipt: receipt,
                metadata: [key: "door", "missionHostSlug": host])
            func answer(_ source: BookPage) -> CastCorrespondence? {
                CastCorrespondence.next(desk: WritingDesk(), days: [BookDay(id: "today", date: now, pages: [source])], now: now)
            }
            let exchange = try XCTUnwrap(answer(page))
            XCTAssertEqual(exchange.sender.id, host)
            XCTAssertEqual(exchange.original, invitation)
            XCTAssertEqual(exchange.reply, returnLine)
            XCTAssertNotNil(exchange.finishedNote("I hung a brass fox on the classroom door. It ran off with the knocker."))
            page.metadata?["missionHostSlug"] = "penny-blackletter"
            XCTAssertNil(answer(page))
            page.metadata?["missionHostSlug"] = host
            page.livedQuestReceipt?.hasWrittenProof = false
            page.livedQuestReceipt?.hasVisualProof = true
            XCTAssertNil(answer(page))
            page.livedQuestReceipt = nil
            XCTAssertNil(answer(page))
        }
    }

    func testANoteReplyIsNotAlsoALetterAndASealStopsBothCopies() throws {
        let now = Date()
        let reply = "The map has a tiny yellow lighthouse."
        var page = BookPage(id: "mail", type: .note, createdAt: now, promptText: "A note",
                            userInput: "What's on the map?", playerReply: reply,
                            tags: ["sender:penny-blackletter"], origin: .generated)
        let cached = ["pen-pal-reply-", "student-note-reply-"].map { prefix in
            NarrativeEntityMemory(id: prefix + page.id, entityID: sender.id, sourceEventID: page.id,
                                  sourcePageID: page.id, summary: StudentNotePageGenerator.noteReplyMemorySummary(
                                      senderName: sender.name, reply: reply
                                  ), tags: ["reply"], narrativeWeight: 4, createdAt: now)
        }
        let day = BookDay(id: "today", date: now, pages: [page])
        XCTAssertEqual(CastCorrespondence.memories(cached, days: [day]).map(\.id), ["student-note-reply-mail"])
        let first = try XCTUnwrap(CastCorrespondence.next(desk: WritingDesk(), days: [day], now: now))
        XCTAssertEqual(first.want.sourcePageIDs, [page.id])
        page.tags.append(ReaderShelf.sealedTag)
        var inputs = BookSourceInputs.empty
        inputs.days = [BookDay(id: "today", date: now, pages: [page])]
        XCTAssertTrue(CastCorrespondence.memories(cached, days: inputs.days).isEmpty)
        XCTAssertNil(CastCorrespondence.next(desk: WritingDesk(), days: inputs.days, now: now))
        let note = StudentNotePageGenerator.draftCandidate(
            for: sender, source: BookPageSourceRegistry.source(for: .note),
            day: inputs.days[0], inputs: inputs, now: now
        )
        XCTAssertFalse(note.generationPromptPacket.contains("lighthouse"))
    }

    func testDraftBindsWholeCharacterPacketToKeptPageInterpretation() {
        let now = Date(timeIntervalSince1970: 1_780_000_000)
        let particularSender = NarrativeWorldEntity(
            id: "particular-sender",
            packID: "core",
            name: "Particular Sender",
            kind: .character,
            belief: 40,
            narrativeWeight: 30,
            chapter: "Margins",
            unwrittenInterest: "misfiled promises",
            traits: ["observant"],
            quirks: ["counts doors before answering"],
            faults: ["mistakes caution for certainty"],
            beliefs: ["promises alter rooms"],
            goals: ["recover the missing oath"],
            tags: ["records"]
        )
        let kept = BookPage(
            id: "kept-oath",
            type: .plainPage,
            createdAt: now.addingTimeInterval(-60),
            promptText: "Plain Page",
            userInput: "I left the brass key beside the blue cup because I promised I would come back.",
            origin: .userAuthored
        )
        let day = BookDay(id: BookDay.id(for: now), date: now, pages: [kept])
        let surface = StudentNotePageGenerator.draftCandidate(
            for: particularSender,
            source: BookPageSourceRegistry.source(for: .note),
            day: day,
            inputs: .empty,
            now: now
        )
        let canon = surface.payload.metadata[CharacterCanonPacket.metadataKey] ?? ""

        XCTAssertTrue(canon.contains("counts doors before answering"))
        XCTAssertTrue(canon.contains("mistakes caution for certainty"))
        XCTAssertTrue(canon.contains("promises alter rooms"))
        XCTAssertTrue(canon.contains("recover the missing oath"))
        XCTAssertTrue(canon.contains("misfiled promises"))
        XCTAssertTrue(canon.contains("The kept subject this character is responding to now"))
        XCTAssertTrue(surface.generationPromptPacket.contains("whole binding character packet"))
    }
}
