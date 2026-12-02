import XCTest
@testable import InsideCoverCore

/// December 2026, The Long Watch. The pack is authored in
/// `ContentPacks/the-long-watch/build_pack.py`; these hold it to November's contracts
/// while it's built a week at a time.
final class TheLongWatchPackTests: XCTestCase {
    private func pack() throws -> WorldEventPack {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try ContentPackFileLocator.decoder().decode(
            WorldEventPack.self,
            from: Data(contentsOf: root.appendingPathComponent("ContentPacks/the-long-watch/the-long-watch.reenchantedevents.json")))
    }

    private func event() throws -> WorldEvent { try XCTUnwrap(try pack().events.first) }

    private func scene(_ id: String) throws -> AuthoredStoryScene {
        try XCTUnwrap(try pack().storyScenes?.first { $0.id == "the-long-watch.scene.\(id)" }, id)
    }

    // MARK: The issue

    func testTheIssueValidatesForRelease() throws {
        let p = try pack()
        let manifest = try XCTUnwrap(p.authoringManifests?.first)
        let working = MonthlyIssueAuthoringValidator.validate(manifest, against: p, mode: .working)
        XCTAssertTrue(working.errors.isEmpty, "\(working.errors)")
        let release = MonthlyIssueAuthoringValidator.validate(manifest, against: p, mode: .release)
        XCTAssertTrue(release.isValid, "\(release.errors)")
        XCTAssertEqual(manifest.phasePlans.map(\.role), WorldEventPhaseRole.allCases)
        let event = try event()
        XCTAssertEqual(event.calendar.startMonth, 12)
        XCTAssertEqual(event.calendar.durationDays, 31)
        XCTAssertEqual(event.phases.map(\.role), WorldEventPhaseRole.allCases)
        XCTAssertEqual(event.phases.map(\.startsAtProgress), event.phases.map(\.startsAtProgress).sorted())
        // The solstice, live day 20, is the whole of the climax.
        let climax = try XCTUnwrap(event.phases.first { $0.role == .climax })
        XCTAssertEqual(climax.startsAtProgress * 31, 20, accuracy: 0.0001)
    }

    func testTheLadderNeverLeadsTheRecord() throws {
        XCTAssertEqual(WorldEventCatchUpAudit.problems(in: try event()), [])
        XCTAssertGreaterThanOrEqual(try event().record?.entries.count ?? 0, 14)
    }

    func testTheLadderIsShortAndKeepsTheBooksVoice() throws {
        for rung in try event().catchUp ?? [] {
            XCTAssertLessThanOrEqual(rung.body.split(whereSeparator: \.isWhitespace).count, 165, rung.id)
            XCTAssertNotNil(rung.openQuestion?.nonEmpty, rung.id)
            let lower = rung.body.lowercased()
            for word in CastStoryMemoryAudit.bannedWords { XCTAssertFalse(lower.contains(word), "\(rung.id) says \(word)") }
            XCTAssertNil(rung.body.range(of: #", which\b"#, options: .regularExpression), rung.id)
            XCTAssertFalse(rung.body.contains("\\n"), "\(rung.id) has a literal backslash-n")
            XCTAssertTrue(lower.contains("wild hunt") || lower.contains("the hunt"), "\(rung.id) doesn't say what's coming")
        }
    }

    func testTheTwelveNightsAreTenLeavesThatEachCloseWhenTheNextComes() throws {
        let p = try pack()
        let atoms = try XCTUnwrap(p.authoringManifests?.first).content
        let nights = (2...11).map { String(format: "the-long-watch.mission.night-%02d", $0) }
        for (index, id) in nights.enumerated() {
            let atom = try XCTUnwrap(atoms.first { $0.id == id }, id)
            XCTAssertEqual(atom.interaction, .fieldMission, id)
            XCTAssertEqual(atom.firstLiveDay, 21 + index, id)
            XCTAssertEqual(atom.lastLiveDay, 21 + index, id)
            let scene = try XCTUnwrap(p.storyScenes?.first { $0.id == id })
            XCTAssertTrue(scene.opening.contains("Twelve Nights"), id)
            XCTAssertTrue(scene.opening.contains("Wild Hunt"), id)
        }
    }

    func testEveryScenesRoutesAreWhole() throws {
        for scene in try pack().storyScenes ?? [] {
            XCTAssertEqual(AuthoredStoryProgress.diagnostics(for: scene), [], scene.id)
        }
    }

    // MARK: The Cast remember it

    func testTheMemoriesKeepTheContract() throws {
        let cast = Set(NarrativePackRegistry.bundledPacks.flatMap(\.entities).map(\.id))
        let problems = CastStoryMemoryAudit.problems(in: try pack(), knownEntityIDs: cast)
        XCTAssertEqual(problems, [], problems.joined(separator: "\n"))
    }

    func testEveryoneInAScenesCastRemembersSomethingFromIt() throws {
        for scene in try pack().storyScenes ?? [] {
            var remembered = Set((scene.castMemories ?? []).map(\.entityID))
            for node in scene.nodes ?? [] {
                remembered.formUnion((node.castMemories ?? []).map(\.entityID))
                for choice in node.choices { remembered.formUnion((choice.castMemories ?? []).map(\.entityID)) }
            }
            for member in scene.castIDs ?? [] {
                XCTAssertTrue(remembered.contains(member), "\(member) was in \(scene.id) and remembers nothing")
            }
        }
    }

    /// A crossing's memories freeze only when the Reader's return is answered, so they
    /// sit on the scene, never on a node or choice the invitation could commit.
    func testCrossingsRememberOnlyWhatTheReaderBroughtBack() throws {
        let crossings = (try pack().storyScenes ?? []).filter { $0.missionInvitation != nil }
        XCTAssertFalse(crossings.isEmpty)
        for crossing in crossings {
            XCTAssertNil(crossing.nodes, crossing.id)
            XCTAssertFalse((crossing.castMemories ?? []).isEmpty, "\(crossing.id) remembers nothing it was told")
            XCTAssertNotNil(crossing.missionKeptResponse?.nonEmpty, crossing.id)
        }
    }

    // MARK: Recalls

    private func ledger(_ entity: String, _ key: String) -> CastStoryMemoryLedger {
        CastStoryMemoryLedger(memories: [CastStoryMemory(
            id: "the-guest|\(key)|\(entity)", entityID: entity, key: key, memory: "November.",
            witness: .withReader, storyTitle: "The Guest Who Came on All Souls", momentTitle: "The Knock",
            runID: "the-guest:2026", sourceID: "test", happenedAt: Date(), frozenAt: Date())])
    }

    func testTheRollRemembersWhatYouToldTheGuest() throws {
        let entry = try XCTUnwrap(try scene("the-roll").nodes?.first)
        func roll(_ key: String?) -> String {
            CastStoryRecall.render(entry.body, recalls: entry.recalls,
                                   ledger: key.map { ledger("ambrose-trencher", $0) } ?? .empty)
        }
        XCTAssertTrue(roll("the-guest.knock.reader-name-given").contains("you could taste where"))
        XCTAssertTrue(roll("the-guest.knock.reader-name-borrowed").contains("a name that wasn't yours"))
        XCTAssertTrue(roll("the-guest.knock.reader-name-kept").contains("poured it tea instead"))
        let missed = roll(nil)
        XCTAssertTrue(missed.hasSuffix("Then Boggle says your name."), "a Reader who missed November isn't told they were there")
        XCTAssertFalse(missed.contains("All Souls"))
        XCTAssertFalse(missed.contains("{"))
        XCTAssertEqual(entry.choices.map(\.id), ["here", "kept-name", "silent"])
    }

    /// Every recall and every quotation renders whole, for every Reader: each remembered
    /// option, the Reader who remembers nothing, and the Reader who never answered a crossing.
    func testEveryRecallAndQuotationRendersWhole() throws {
        for scene in try pack().storyScenes ?? [] {
            for node in scene.nodes ?? [] {
                var bodies = [CastStoryRecall.render(node.body, recalls: node.recalls, ledger: .empty)]
                for recall in node.recalls ?? [] {
                    for option in recall.options {
                        bodies.append(CastStoryRecall.render(node.body, recalls: node.recalls,
                            ledger: ledger(recall.entityID ?? "ambrose-trencher", option.key)))
                    }
                }
                for body in bodies {
                    var text = body
                    if let insertion = node.findingInsertion {
                        XCTAssertTrue(text.contains(insertion.marker), node.id)
                        text = text.replacingOccurrences(of: insertion.marker, with: insertion.fallback)
                        XCTAssertFalse(insertion.fallback.contains("{"), node.id)
                        XCTAssertFalse(insertion.quotationTemplate.replacingOccurrences(of: "{sentence}", with: "").contains("{"), node.id)
                    }
                    XCTAssertFalse(text.contains("{"), "\(node.id) leaves a marker: \(text.prefix(80))")
                    XCTAssertFalse(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, node.id)
                }
            }
        }
    }

    func testDeskPiecesAreWellFormed() throws {
        let p = try pack()
        let manifestIDs = Set(try XCTUnwrap(p.authoringManifests?.first).content.map(\.id))
        let cues = Set(BleedDayDesk.LetterCue.allCases.map(\.rawValue))
        let pieces = (p.bleedArticles ?? []).filter { $0.tags.contains("classified") || $0.tags.contains("cast-letter") }
        XCTAssertGreaterThanOrEqual(pieces.count, 25)
        for piece in pieces {
            XCTAssertFalse(manifestIDs.contains(piece.id), "\(piece.id) would also print as its own article")
            XCTAssertNotNil(piece.tags.first { $0.hasPrefix("from-day:") }, piece.id)
            if piece.tags.contains("classified") { XCTAssertNotNil(piece.reply?.nonEmpty, piece.id) }
            if piece.tags.contains("cast-letter") {
                let cue = piece.tags.first { $0.hasPrefix("cue:") }.map { String($0.dropFirst(4)) }
                XCTAssertTrue(cue.map(cues.contains) == true, piece.id)
                XCTAssertFalse(piece.byline.isEmpty, piece.id)
            }
        }
        let recaps = (p.bleedArticles ?? []).filter { $0.tags.contains("weekly-recap") }
        XCTAssertEqual(recaps.count, 4)
        for recap in recaps {
            XCTAssertLessThanOrEqual(recap.body.split(whereSeparator: \.isWhitespace).count, 150, recap.id)
            XCTAssertFalse(recap.body.lowercased().contains("you "), recap.id)
        }
    }

    // MARK: The map

    func testTheMapOnlyPutsRealPeopleInRealRooms() throws {
        let cast = Set(NarrativePackRegistry.bundledPacks.flatMap(\.entities).map(\.id))
        let event = try event()
        let sets = event.phases.map { ($0.id, AcademyStagingSet(staging: $0.staging, closedRoomIDs: $0.closedRoomIDs,
                                                                   roomNotes: $0.roomNotes, borrowedRooms: $0.borrowedRooms)) }
            + [("foreshadow", event.foreshadowAcademy ?? AcademyStagingSet()), ("residue", event.residueAcademy ?? AcademyStagingSet())]
        for (label, set) in sets {
            for staging in set.staging ?? [] {
                XCTAssertNotNil(AcademyGeography.room(id: staging.roomID), "\(label): \(staging.roomID)")
                XCTAssertTrue(cast.contains(staging.castID) || staging.name?.nonEmpty != nil, "\(label): \(staging.castID)")
            }
            for note in set.roomNotes ?? [] {
                XCTAssertNotNil(AcademyGeography.room(id: note.roomID), "\(label): \(note.roomID)")
            }
        }
        for scene in try pack().storyScenes ?? [] {
            if let room = scene.roomID { XCTAssertNotNil(AcademyGeography.room(id: room), "\(scene.id): \(room)") }
            for member in scene.castIDs ?? [] { XCTAssertTrue(cast.contains(member), "\(scene.id): \(member)") }
        }
    }

    func testEveryPulseHasAQuietVersion() throws {
        let pulses = try event().phases.flatMap { $0.pulses ?? [] }
        XCTAssertEqual(Set(pulses.map(\.id)).count, pulses.count)
        for pulse in pulses {
            XCTAssertNotNil(pulse.tender?.nonEmpty, pulse.id)
        }
    }

    // MARK: The Book's voice

    /// Everything the Book says to the Reader, wherever it's said.
    private func readerProse() throws -> [(id: String, text: String)] {
        var out: [(String, String)] = []
        for scene in try pack().storyScenes ?? [] {
            out.append((scene.id, scene.opening))
            for text in [scene.missionInvitation, scene.missionReturnPrompt, scene.missionKeptResponse, scene.report] {
                if let text { out.append((scene.id, text)) }
            }
            for node in scene.nodes ?? [] {
                out.append((node.id, node.body))
                out.append((node.id, node.prompt))
                for recall in node.recalls ?? [] {
                    out.append((node.id, recall.fallback))
                    for option in recall.options { out.append(("\(node.id)/\(option.key)", option.line)) }
                }
                for choice in node.choices {
                    out.append(("\(node.id)/\(choice.id)", choice.title))
                    out.append(("\(node.id)/\(choice.id)", choice.result))
                }
            }
        }
        for beat in try event().beats ?? [] {
            out.append((beat.id, beat.body))
            out.append((beat.id, beat.report))
        }
        for phase in try event().phases {
            if let scene = phase.scene { out.append((phase.id, scene)) }
            for pulse in phase.pulses ?? [] { out.append((pulse.id, pulse.text)); out.append((pulse.id, pulse.tender ?? "")) }
            for note in phase.roomNotes ?? [] { out.append((phase.id, note.note)) }
        }
        return out
    }

    /// Strips what the Cast say aloud, so the narration can be judged on its own.
    private func narration(_ text: String) -> String {
        text.replacingOccurrences(of: #"“[^”]*”"#, with: "“”", options: .regularExpression)
    }

    func testTheBookNarratesInItsOwnVoice() throws {
        for (id, text) in try readerProse() {
            let lower = text.lowercased()
            let spoken = narration(text)
            for word in CastStoryMemoryAudit.bannedWords + ["gentle", "gently"] {
                XCTAssertNil(lower.range(of: "\\b\(word)\\b", options: .regularExpression), "\(id) says \(word)")
            }
            XCTAssertFalse(text.contains(";"), "\(id) has a semicolon")
            XCTAssertFalse(text.contains("—") || text.contains("–"), "\(id) has a dash")
            XCTAssertFalse(text.contains("\""), "\(id) has a straight quote")
            XCTAssertNil(spoken.range(of: #"\bthe Book\b"#, options: [.regularExpression, .caseInsensitive]),
                         "\(id): the narrator never calls itself the Book")
            XCTAssertNil(spoken.range(of: #", which\b"#, options: .regularExpression), "\(id) hangs a clause on a which")
            for hands in ["my hands", "my hand ", "my fingers", "i hold", "i pick up", "i carry"] {
                XCTAssertFalse(spoken.lowercased().contains(hands), "the Book has no hands: \(id)")
            }
            for idiom in ["has teeth", "grew teeth", "with teeth", "opens a door to", "a doorway into", "seems to"] {
                XCTAssertFalse(lower.contains(idiom), "\(id): \(idiom)")
            }
            for adult in ["quarrel", "a great many books", "revelation", "indefensible", "in the event that"] {
                XCTAssertFalse(lower.contains(adult), "\(id): a child wouldn't say \(adult)")
            }
        }
    }

    // MARK: The month's other channels

    private func file<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try ContentPackFileLocator.decoder().decode(
            T.self, from: Data(contentsOf: root.appendingPathComponent("ContentPacks/the-long-watch/\(name)")))
    }

    /// Live days each phase covers, from its start to the day before the next one.
    private func phaseDays() throws -> [String: ClosedRange<Int>] {
        let phases = try event().phases
        var days: [String: ClosedRange<Int>] = [:]
        for (index, phase) in phases.enumerated() {
            let start = Int((phase.startsAtProgress * 31).rounded())
            let end = index + 1 < phases.count ? Int((phases[index + 1].startsAtProgress * 31).rounded()) - 1 : 30
            days[phase.id] = start...end
        }
        return days
    }

    func testClassesLettersAndTheNoticeEachSitInsideOnePhase() throws {
        let beats = try XCTUnwrap(try event().beats)
        XCTAssertEqual(beats.count, 8)
        let days = try phaseDays()
        let cast = Set(NarrativePackRegistry.bundledPacks.flatMap(\.entities).map(\.id))
        for beat in beats {
            let window = try XCTUnwrap(days[beat.phaseID], beat.id)
            XCTAssertTrue(window.contains(beat.opensOnDay) && window.contains(beat.expiresAfterDay), beat.id)
            XCTAssertLessThanOrEqual(beat.opensOnDay, beat.expiresAfterDay, beat.id)
            for member in beat.castIDs ?? [] { XCTAssertTrue(cast.contains(member), "\(beat.id): \(member)") }
            XCTAssertTrue(beat.body.contains("Wild Hunt"), "\(beat.id) doesn't say what goes over")
        }
        XCTAssertEqual(Set(beats.compactMap(\.pageType)), [.academyClass, .letter, .bookNotices])
    }

    func testARelicNeedsTheSceneAndItsCrossing() throws {
        let p = try pack()
        let manifest = try XCTUnwrap(p.authoringManifests?.first)
        let relics = manifest.content.filter { $0.tags.contains("relic") }
        XCTAssertEqual(relics.count, 5)
        let scenes = Set((p.storyScenes ?? []).map(\.id))
        for relic in relics {
            XCTAssertEqual(relic.dependencies.count, 1, relic.id)
            XCTAssertTrue(scenes.contains(relic.dependencies[0].contentID), relic.id)
            let gate = try JSONSerialization.jsonObject(with: JSONEncoder().encode(relic.gate)) as? [String: Any]
            let all = gate?["allOf"] as? [[String: Any]] ?? []
            let receipt = try XCTUnwrap(all.compactMap { $0["receipt"] as? [String: Any] }.first, relic.id)
            let crossing = try XCTUnwrap(receipt["contentID"] as? String)
            XCTAssertTrue(crossing.contains(".mission."), relic.id)
            XCTAssertTrue(scenes.contains(crossing), "\(relic.id): \(crossing)")
        }
    }

    func testWonderLinesAndNotePromptsKeepTheLibrarysPromises() throws {
        let p = try pack()
        let lines = try XCTUnwrap(p.wonderLines)
        XCTAssertGreaterThanOrEqual(lines.count, 15)
        let prompts = try XCTUnwrap(p.notePrompts)
        XCTAssertGreaterThanOrEqual(prompts.count, 12)
        for line in lines {
            XCTAssertTrue(WonderBraid.acceptable(line), line.id)
        }
        for prompt in prompts {
            XCTAssertTrue(NotePrompts.acceptable(prompt), prompt.id)
        }
        // They stay in the library after December, so nothing in them is dated.
        let all = lines.map(\.line) + prompts.map(\.text)
        for text in all {
            for dated in ["december", "midwinter", "solstice", "christmas", "the hunt"] {
                XCTAssertFalse(text.lowercased().contains(dated), "\(text): \(dated)")
            }
            XCTAssertFalse(text.contains(";") || text.contains("—") || text.contains("\""), text)
        }
    }

    func testRadioShipsOnlyWithItsRecordings() throws {
        let banters = try pack().radioBanters ?? []
        let manifest = try XCTUnwrap(try pack().authoringManifests?.first)
        let atoms = Set(manifest.content.filter { $0.channel == .radioBanter }.map(\.id))
        XCTAssertEqual(Set(banters.map(\.id)), atoms)
        for item in banters {
            XCTAssertTrue(["thornwave", "fae-fi", "mothlight-beats"].contains(item.stationID), item.stationID)
            let caption = item.banter.caption.lowercased()
            for giveaway in ["riddled", "named", "his name", "laughed", "serenity"] {
                XCTAssertFalse(caption.contains(giveaway), "\(item.id): \(giveaway)")
            }
        }
    }

    func testTheRoadIsOnlyThereForTheLongNights() throws {
        let phases = try event().phases
        for phase in phases {
            let rooms = phase.borrowedRooms ?? []
            if phase.id == "the-watch" || phase.id == "the-twelve-nights" {
                XCTAssertEqual(rooms.map(\.id), ["borrowed-the-road"], phase.id)
                XCTAssertEqual(rooms.first?.joins.map(\.roomID), ["location-great-hall"])
            } else {
                XCTAssertTrue(rooms.isEmpty, phase.id)
            }
        }
    }

    // MARK: The margins pack

    func testTheCastsBusinessIsWellFormed() throws {
        let margins = try file(PageArchetypePack.self, "margins.reenchantedpack.json")
        let ladders = try XCTUnwrap(margins.undertakings)
        XCTAssertEqual(ladders.count, 3)
        let phases = Set(try event().phases.map(\.id))
        let cast = Set(NarrativePackRegistry.bundledPacks.flatMap(\.entities).map(\.id))
        let forbidden = ["you should", "your task", "try to", "can you", "help him", "help her", "we need you",
                         "bring me", "go and", "your turn", "find one", "fetch me", "for you to"]
        for ladder in ladders {
            XCTAssertEqual(ladder.eventID, "the-long-watch")
            XCTAssertEqual(ladder.stages.count, 5, ladder.id)
            XCTAssertEqual(Set(ladder.stages.map(\.id)).count, 5, ladder.id)
            XCTAssertTrue(cast.contains(ladder.actorID), ladder.actorID)
            XCTAssertTrue(ladder.stages.contains { $0.arrivesAs == .letter && $0.door != nil }, ladder.id)
            XCTAssertTrue(ladder.stages.contains { $0.arrivesAs == .witnessedScene }, ladder.id)
            for stage in ladder.stages {
                XCTAssertTrue(phases.contains(stage.phaseID ?? ""), "\(ladder.id)/\(stage.id)")
                XCTAssertNotNil(stage.scene, "\(ladder.id)/\(stage.id) is still a report")
                XCTAssertFalse(stage.trace.isEmpty)
                for member in stage.castIDs ?? [] { XCTAssertTrue(cast.contains(member), member) }
                let text = [stage.scene, stage.deniability, stage.line].compactMap { $0 }.joined(separator: " ")
                for phrase in forbidden + CastStoryMemoryAudit.bannedWords + ["gentle", "gently"] {
                    XCTAssertFalse(text.lowercased().contains(phrase), "\(ladder.id)/\(stage.id): '\(phrase)'")
                }
                XCTAssertFalse(text.contains(";") || text.contains("—") || text.contains("\""), "\(ladder.id)/\(stage.id)")
                XCTAssertNil(narration(text).range(of: #", which\b"#, options: .regularExpression), "\(ladder.id)/\(stage.id)")
            }
        }
    }

    func testWinterSpellsOnlyWakeThroughTheLongWatch() throws {
        let margins = try file(PageArchetypePack.self, "margins.reenchantedpack.json")
        XCTAssertEqual(margins.archetypes.count, 5)
        for spell in margins.archetypes {
            XCTAssertEqual(spell.trigger?.activeWorldEventIDs, ["the-long-watch"], spell.id)
            for band in spell.trigger?.timeBands ?? [] {
                XCTAssertTrue(["dawn", "day", "dusk", "night"].contains(band), "\(spell.id): \(band) never matches")
            }
            XCTAssertTrue(spell.bodyTemplate.contains("The rule:"), "\(spell.id) plays its rule straight")
            XCTAssertTrue(spell.bodyTemplate.contains("Write in the margin"), spell.id)
            XCTAssertFalse(spell.bodyTemplate.contains("\"") || spell.bodyTemplate.contains(";"), spell.id)
            for word in CastStoryMemoryAudit.bannedWords + ["gentle"] {
                XCTAssertFalse(spell.bodyTemplate.lowercased().contains(word), "\(spell.id): \(word)")
            }
        }
        let pencilings = try XCTUnwrap(margins.marginaliaSnippets)
        XCTAssertGreaterThanOrEqual(pencilings.count, 12)
        XCTAssertTrue(pencilings.allSatisfy { $0.placementTrigger?.activeWorldEventIDs == ["the-long-watch"] })
    }

    /// Pagewright's cabinet: the season's drawings sit on This Month all December, usable at once,
    /// then settle on Past Months. The story marks are placed by the Book and never offered by hand.
    func testTheSeasonsDrawingsReachPagewrightInDecember() throws {
        let margins = try file(PageArchetypePack.self, "margins.reenchantedpack.json")
        let cabinet = try XCTUnwrap(margins.marginaliaPack, "no art in the cabinet")
        let byHand = cabinet.allAssets.filter { !$0.directedOnly }
        let directed = cabinet.allAssets.filter(\.directedOnly)
        XCTAssertEqual(byHand.count, 18)
        XCTAssertEqual(directed.count, 8)
        XCTAssertTrue(cabinet.allAssets.allSatisfy { $0.tags.contains("monthly-content") }, "usable without a quest")

        func context(_ year: Int, _ month: Int) -> IlluminationPlacementContext {
            IlluminationPlacementContext(semanticTags: [], month: month, year: year,
                                         activeWorldEventIDs: [], worldEventPhases: [])
        }
        for asset in byHand {
            let trigger = try XCTUnwrap(asset.placementTrigger, asset.id)
            XCTAssertTrue(asset.isOccasional, asset.id)
            XCTAssertTrue(trigger.isFutureIssue(in: context(2026, 11)), "\(asset.id) waits for December")
            XCTAssertFalse(trigger.isFutureIssue(in: context(2026, 12)), asset.id)
            XCTAssertTrue(trigger.allowsOccasion(context(2026, 12)), "\(asset.id) is on This Month")
            XCTAssertFalse(trigger.allowsOccasion(context(2027, 1)), "\(asset.id) moves to Past Months")
            XCTAssertTrue(asset.assetName.contains("the-long-watch.seasonal.v1."), asset.id)
        }
    }

    // MARK: Paper and words

    func testThePaperLeavesBindAndTheRiddlesHaveAnswers() throws {
        let play = try file(EditionPlayContentPack.self, "paper.editionplay.json")
        XCTAssertEqual(play.eventID, "the-long-watch")
        XCTAssertEqual(play.entitlementPackID, try pack().id)
        XCTAssertEqual([play.eventStartMonth, play.eventStartDay, play.eventDurationDays], [12, 1, 31])
        let phases = Set(try event().phases.map(\.id))
        for leaf in play.leaves {
            XCTAssertTrue(Set(leaf.eventPhaseIDs).isSubset(of: phases), leaf.id)
            XCTAssertNil(leaf.assetName, "\(leaf.id) needs art nobody's drawn")
            XCTAssertFalse(leaf.instruction.contains("\"") || leaf.instruction.contains(";"), leaf.id)
        }
        XCTAssertEqual(play.leaves.filter { $0.cadence == .weekly }.count, 1)
        let monthly = play.leaves.filter { $0.cadence == .monthly }
        XCTAssertEqual(Set(monthly.map(\.form)).count, monthly.count, "a monthly binds two of different forms")
        let riddles = try XCTUnwrap(play.leaves.first { $0.id.hasSuffix("riddles-at-the-range") })
        XCTAssertNotNil(riddles.answerKey?.nonEmpty)
        XCTAssertTrue(play.leaves.contains { $0.form == .blackout && ($0.body?.count ?? 0) > 400 })
    }

    func testTheWinterWordsMergeOntoTheCore() throws {
        let words = try file(SentenceBuilderPack.self, "words.sentencepack.json")
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        XCTAssertNotNil(SentenceBuilderPackRegistry.validateImport(data: try Data(contentsOf: root.appendingPathComponent(
            "ContentPacks/the-long-watch/words.sentencepack.json"))), "an empty import is refused")
        XCTAssertEqual(words.themes.map(\.id), ["long-night", "wassail"])
        let merged = SentenceBuilderPack.core.merged(with: words)
        XCTAssertTrue(merged.concreteWords.contains("candle") && merged.concreteWords.contains("chalk"))
        for word in words.concreteWords + words.sensoryWords + words.animateVerbs + words.crossingWords {
            XCTAssertFalse(SentenceBuilderPack.core.avoidWords.contains(word), word)
        }
    }
}
