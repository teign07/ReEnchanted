import XCTest
@testable import InsideCoverCore

/// A Page with something to do should say what, in its own verb. "Open the page"
/// is a filing verb; the Book asking you to cast a spell is the Book.
final class LeafInvitationTests: XCTestCase {
    private func page(_ type: BookPageType) -> SurfacePage {
        SurfacePage(
            id: "probe-\(type.rawValue)",
            type: type,
            sourceID: "probe",
            score: 10,
            prompt: "probe",
            detail: "probe",
            payload: BookPagePayload(headline: "probe", body: "probe")
        )
    }

    private func page(_ type: BookPageType, _ metadata: [String: String]) -> SurfacePage {
        SurfacePage(
            id: "probe-\(type.rawValue)",
            type: type,
            sourceID: "probe",
            score: 10,
            prompt: "probe",
            detail: "probe",
            payload: BookPagePayload(headline: "probe", body: "probe", metadata: metadata)
        )
    }

    func testPagesWithSomethingToDoSayWhat() {
        XCTAssertEqual(page(.enchantment).leafInvitation?.title, "Choose a photo and cast")
        XCTAssertEqual(page(.wonderCompass).leafInvitation?.title, "Begin the Compass Run")
        XCTAssertEqual(page(.tarot).leafInvitation?.title, "Turn the cards")
        XCTAssertEqual(page(.twoReadings).leafInvitation?.title, "Take a side")
        XCTAssertEqual(page(.gamePage).leafInvitation?.title, "Play")
        XCTAssertEqual(page(.rest).leafInvitation?.title, "Mark the rest")
    }

    /// A plate that has already been illuminated is reading matter. Asking the
    /// reader to illuminate it again would be asking for work already done.
    func testAnIlluminatedPlateStopsAsking() {
        XCTAssertNotNil(page(.illuminatedPhoto, [:]).leafInvitation)
        XCTAssertNil(
            page(.illuminatedPhoto, ["renderedPreviewPath": "/tmp/plate.jpg"]).leafInvitation
        )
    }

    /// A bargain on the desk is only ever *offered*. Naming the debt would front
    /// a cost the reader has not agreed to, and letting it go is meant to be free.
    func testABargainIsOnlyEverOffered() {
        let title = page(.faeBargain).leafInvitation?.title ?? ""
        XCTAssertEqual(title, "Hear the bargain")
        for owed in ["pay", "owe", "debt"] {
            XCTAssertFalse(title.lowercased().contains(owed), "a desk bargain must not name a debt")
        }
    }

    /// Letters and notes reach the reader through the generation path, which
    /// offers "Let me write" when there is writing to do. A verb here would ask
    /// again for one already written.
    func testWritingPagesAreLeftToTheGenerationPath() {
        XCTAssertNil(page(.letter).leafInvitation)
        XCTAssertNil(page(.note).leafInvitation)
    }

    /// nil is a real answer, not a gap. A Page that cannot honour a verb should
    /// fall back to the plain invitation rather than promise something.
    func testReadingPagesHaveNoVerbOfTheirOwn() {
        // bookNotices is deliberately not in this list: a Notice asks whether
        // the Book has it right (onBookNoticeFeedback, onBookOpinionContested),
        // so it is one of the asking Pages, not reading matter.
        for type in [BookPageType.diary, .quotes, .affirmations, .lore, .quip] {
            XCTAssertNil(page(type).leafInvitation, "\(type) should not claim a verb")
        }
    }

    /// Every verb needs a symbol to print beside it on the leaf.
    func testEveryVerbCarriesASymbol() {
        for type in BookPageType.allCases {
            guard let invitation = page(type).leafInvitation else { continue }
            XCTAssertFalse(invitation.title.isEmpty, "\(type)")
            XCTAssertFalse(invitation.symbol.isEmpty, "\(type) has a verb but nothing to print with it")
        }
    }

    func testCompassExplanationOffersAStartDoorAndTheRunKeepsItsOwnControls() {
        let day = BookDay.today()
        let context = CuratorContext.make(for: day)
        let explanation = FirstRunPageSequence.requestedIntroduction(
            .compass, for: day, context: context, inputs: .empty, now: Date()
        )
        XCTAssertTrue(explanation.offersCompassRunStart)
        XCTAssertTrue(explanation.payload.body.contains("Turn the page. I'll show you one."))

        let run = FirstRunPageSequence.requestedIntroduction(
            .compassRun, for: day, context: context, inputs: .empty, now: Date()
        )
        XCTAssertFalse(run.offersCompassRunStart)
        XCTAssertEqual(run.payload.metadata["compassStep"], "run")
        XCTAssertEqual(run.leafInvitation?.title, "Begin the Compass Run")
    }

    func testOtherCompassExplainersOfferTheSameDoor() {
        for source in [
            FirstRunPageSequence.compassWhatSourceID,
            FirstRunPageSequence.compassGiftSourceID,
            FirstRunPageSequence.compassWhySourceID
        ] {
            XCTAssertTrue(page(.helpTips, ["source": source]).offersCompassRunStart)
        }
        XCTAssertTrue(page(.helpTips, ["tipID": "wonder-compass"]).offersCompassRunStart)
        XCTAssertTrue(page(.wonderCompass, ["readingPage": "true"]).offersCompassRunStart)
        XCTAssertTrue(page(.wonderCompass, ["compassBookPreview": "true"]).offersCompassRunStart)
        XCTAssertTrue(page(.lore, ["snippetID": "labyrinth-system-compass-runs"]).offersCompassRunStart)
        XCTAssertTrue(page(.lore, ["snippetID": "labyrinth-class-compass-core"]).offersCompassRunStart)
    }

    func testCompassStartDoorDoesNotInterruptMissionsStepsOrUnrelatedPages() {
        XCTAssertFalse(page(.wonderCompass).offersCompassRunStart)
        for step in ["run", "notice", "embark", "sense", "write", "rest"] {
            XCTAssertFalse(page(.wonderCompass, [
                "compassStep": step,
                "readingPage": "true"
            ]).offersCompassRunStart)
            XCTAssertFalse(page(.lore, [
                "compassStep": step,
                "snippetID": "labyrinth-class-compass-core"
            ]).offersCompassRunStart)
        }
        XCTAssertFalse(page(.helpTips, ["tipID": "glow-menu"]).offersCompassRunStart)
        XCTAssertFalse(page(.lore, ["tags": "wonder-compass"]).offersCompassRunStart)
        XCTAssertFalse(page(.letter, ["snippetID": "labyrinth-system-compass-runs"]).offersCompassRunStart)
        XCTAssertFalse(page(.letter, ["snippetID": "labyrinth-class-compass-core"]).offersCompassRunStart)
    }
}

/// Leaf purpose stays the same across devices, content lengths and Page states.
final class LeafPresentationContractTests: XCTestCase {
    private func page(_ type: BookPageType, body: String = "A small beginning.", metadata: [String: String] = [:]) -> SurfacePage {
        SurfacePage(id: "leaf-contract", type: type, sourceID: "probe", score: 10,
            prompt: "A question", detail: "A little context",
            payload: BookPagePayload(headline: "A Page", body: body, metadata: metadata))
    }

    func testShortAnswersStayOnTheLeafWithoutAnActivityGate() {
        for type in [BookPageType.diary, .souvenir, .mood, .body, .fuel, .location, .plainPage] {
            let short = page(type)
            let long = page(type, body: String(repeating: "A longer prompt. ", count: 100))
            XCTAssertEqual(short.leafPresentation, .shortAnswer)
            XCTAssertEqual(long.leafPresentation, short.leafPresentation)
            XCTAssertFalse(short.leafRequiresUnfoldingToKeep)
        }
    }

    func testActivitiesAlwaysUnfoldEvenWhenTheirTextWouldFit() {
        for type in [BookPageType.narrativeOS, .academyClass, .twoReadings, .tarot, .radio,
                     .marginsAtlas, .inventory, .gamePage, .pactVerdict, .wordNegotiation, .packPage] {
            let activity = page(type)
            XCTAssertEqual(activity.leafPresentation, .activityPreview, "\(type)")
            XCTAssertTrue(activity.leafRequiresUnfoldingToKeep, "\(type) cannot be completed by keeping its teaser")
        }
    }

    func testARecipeCanBeKeptWithoutUnfoldingItButTheRescuePageCannot() {
        let recipe = page(.recipe)
        XCTAssertEqual(recipe.leafPresentation, .activityPreview)
        XCTAssertFalse(recipe.leafRequiresUnfoldingToKeep, "a reader may want only the recipe")
        let rescue = page(.recipe, metadata: [KitchenOffering.rescueKey: "true"])
        XCTAssertTrue(rescue.leafRequiresUnfoldingToKeep, "writing it down is the Page")
    }

    func testPreviewNeverReplacesTheAuthoritativeStoryOrItsChoices() {
        let body = (1...240).map { "word\($0)" }.joined(separator: " ")
        let story = page(.narrativeOS, body: body, metadata: ["storyChoiceSliceOfLifeTitle": "Stay and listen"])
        let preview = story.leafActivityPreview(from: story.payload.body)
        XCTAssertLessThan(preview.split(whereSeparator: \.isWhitespace).count, 75)
        XCTAssertTrue(preview.hasSuffix(story.leafUnfoldLine))
        XCTAssertEqual(story.payload.body, body)
        let opened = story.unfoldingFromLeaf()
        XCTAssertEqual(opened.payload.body, body)
        XCTAssertEqual(opened.payload.metadata["storyChoiceSliceOfLifeTitle"], "Stay and listen")
        XCTAssertEqual(opened.payload.metadata["leafReadingComplete"], "false")
    }

    /// A dare you have to unfold to find out about is a sealed envelope.
    /// The ask itself is printed on the leaf; only the answering is folded.
    func testAnErrandsAskIsOnThePaper() {
        let dare = SurfacePage(id: "dare", type: .wickerDare, sourceID: "probe", score: 10,
            prompt: "I Dare You: Overdress for Toothpaste",
            detail: "Put on one fancy thing just to brush your teeth.",
            payload: BookPagePayload(headline: "Overdress for Toothpaste",
                body: "Go on. I dare you.\n\nWhen it's done, tell me what you wore.\n\n—Wicker"))
        let darePreview = dare.leafActivityPreview(from: dare.payload.body)
        XCTAssertTrue(darePreview.hasPrefix("Go on. I dare you.\n\nPut on one fancy thing"), darePreview)

        let mission = page(.wonderCompass,
            body: "Pippa has one for you.\n\nSit in a chair and decide what it thinks of you.\n\nBring back what the chair thinks.",
            metadata: ["playfulMissionID": "chair-held",
                       "mission": "Sit in a chair and decide what it thinks of you."])
        let missionPreview = mission.leafActivityPreview(from: mission.payload.body)
        XCTAssertTrue(missionPreview.contains("decide what it thinks of you"), missionPreview)
        XCTAssertFalse(missionPreview.contains("…"))

        // Wicker's first-dare opener runs long. The dare still prints whole.
        let longOpener = String(repeating: "Wicker here, and I've been waiting. ", count: 8)
        let first = SurfacePage(id: "dare", type: .wickerDare, sourceID: "probe", score: 10,
            prompt: "I Dare You", detail: dare.detail,
            payload: BookPagePayload(headline: "A Dare", body: longOpener + "\n\nWhen it's done, tell me."))
        XCTAssertTrue(first.leafActivityPreview(from: first.payload.body).contains(dare.detail))
    }

    /// The leaf sets the scene and names both readers. Printing the first
    /// speech alone made one side look like the whole argument and pushed
    /// "Take a side" onto a second leaf.
    func testTwoReadingsLeafSetsTheSceneAndNamesBothReaders() {
        let body = """
        The page lay flat between them. "2 Coffees."

        Zara Finch turned the page, her eyes flicking over the words like she was checking for hidden catches. "Two coffees. That's a small return. It proves you can find something solid."

        Orion Blackthorn shook his head. "It's just a number."
        """
        let readings = page(.twoReadings, body: body,
                            metadata: ["entityAName": "Zara Finch", "entityBName": "Orion Blackthorn"])
        let preview = readings.leafActivityPreview(from: readings.payload.body)
        XCTAssertTrue(preview.hasPrefix("The page lay flat between them."), preview)
        XCTAssertFalse(preview.contains("hidden catches"), "no single speech on the leaf: \(preview)")
        XCTAssertTrue(preview.contains("Zara Finch and Orion Blackthorn don't agree"), preview)
        XCTAssertTrue(preview.hasSuffix(readings.leafUnfoldLine))
        XCTAssertEqual(readings.leafInvitation?.title, "Take a side")
    }

    func testALongOpeningIsCutBetweenSentences() {
        let sentence = "The lamp is on and the kettle's ticking as it cools down slowly. "
        let story = page(.narrativeOS, body: String(repeating: sentence, count: 12))
        let excerpt = story.leafActivityPreview(from: story.payload.body)
            .components(separatedBy: "\n\n")[0]
        XCTAssertTrue(excerpt.hasSuffix("slowly."), excerpt)
        XCTAssertFalse(excerpt.contains("…"))
    }

    func testWhatTheBookNoticedIsReadOnPaper() {
        for type in [BookPageType.bookNotices, .bookRemembered, .bookConnections] {
            let noticing = page(type, body: String(repeating: "I saw the heron again. ", count: 12))
            XCTAssertEqual(noticing.leafPresentation, .readingWithActivity, "\(type)")
            XCTAssertFalse(noticing.leafRequiresUnfoldingToKeep, "\(type)")
        }
    }

    func testReadPagesResumeAtOptionsAndShortAnswersCarryTheirDraft() {
        let article = page(.theBleed, body: "The complete printed issue.")
        XCTAssertEqual(article.leafPresentation, .readingWithActivity)
        XCTAssertFalse(article.leafRequiresUnfoldingToKeep)
        let opened = article.unfoldingFromLeaf()
        XCTAssertEqual(opened.payload.metadata["leafReadingComplete"], "true")
        XCTAssertEqual(opened.payload.body, article.payload.body)
        XCTAssertNil(article.payload.metadata["leafReadingComplete"])
        let journal = page(.diary).unfoldingFromLeaf(draft: "My own answer.")
        XCTAssertEqual(journal.payload.metadata["pagesRisingLeafDraft"], "My own answer.")
    }

    func testAuthoredChoicesAlwaysPreviewAndNarrativeOnlyScenesReadWhole() {
        for count in [20, 800] {
            let body = String(repeating: "A word. ", count: count)
            let isShort = count * 2 <= SurfacePage.leafReadingWordBudget
            let metadata = [
                MonthlyIssuePageMetadata.authoredStoryScene: "true",
                MonthlyIssuePageMetadata.interaction: MonthlyIssueInteractionKind.choice.rawValue
            ]
            let scene = page(.narrativeOS, body: body, metadata: metadata)
            XCTAssertEqual(scene.leafPresentation, .activityPreview)
            XCTAssertEqual(scene.leafInvitation?.title, "Read and choose")
            XCTAssertEqual(scene.unfoldingFromLeaf().payload.body, body)
            let narrative = page(.narrativeOS, body: body, metadata: [
                "storyScene": body,
                MonthlyIssuePageMetadata.authoredStoryScene: "true",
                MonthlyIssuePageMetadata.interaction: MonthlyIssueInteractionKind.none.rawValue
            ])
            // A scene with nothing to choose is read on its leaves while it
            // fits in three, and unfolded once when it does not.
            XCTAssertEqual(narrative.leafPresentation, isShort ? .reading : .activityPreview)
            XCTAssertEqual(narrative.leafRequiresUnfoldingToKeep, !isShort)
        }
    }

    private func longProse(opening: String) -> String {
        ([opening] + (1...40).map { "Another thing happened, number \($0), and it mattered." })
            .joined(separator: "\n\n")
    }

    func testReadingLongerThanThreeLeavesIsATeaserThatNeverRepeatsItsOpening() {
        let opening = "The heron was back on the wall this morning."
        let long = longProse(opening: opening)
        let letter = page(.letter, body: "A short card.", metadata: ["letterProse": long])
        XCTAssertEqual(letter.leafPresentation, .activityPreview)
        XCTAssertTrue(letter.leafRequiresUnfoldingToKeep)
        XCTAssertEqual(letter.leafInvitation?.title, "Read it")
        XCTAssertEqual(letter.pagesRisingReadingBody, long, "the unfolded Page keeps every word")

        let teaser = letter.leafActivityPreview(from: letter.pagesRisingReadingBody)
        XCTAssertFalse(teaser.contains(opening), "the opening is read once, unfolded")
        XCTAssertTrue(teaser.hasSuffix(letter.leafUnfoldLine))
        XCTAssertLessThan(teaser.split(whereSeparator: \.isWhitespace).count, 40)
        XCTAssertEqual(letter.unfoldingFromLeaf().payload.metadata["leafReadingComplete"], "false")
    }

    func testReadingThatFitsInThreeLeavesStaysOnThem() {
        let budget = SurfacePage.leafReadingWordBudget
        let fits = String(repeating: "word ", count: budget).trimmingCharacters(in: .whitespaces)
        let over = fits + " word"
        let kept = page(.letter, metadata: ["letterProse": fits])
        XCTAssertEqual(kept.leafPresentation, .readingWithActivity)
        XCTAssertFalse(kept.leafRequiresUnfoldingToKeep)
        XCTAssertEqual(page(.letter, metadata: ["letterProse": over]).leafPresentation, .activityPreview)
    }

    func testLongBleedAndStoryResultsBecomeTeasers() {
        let paper = page(.theBleed, metadata: ["bleedProse": longProse(opening: "MORNING BLEED")])
        XCTAssertEqual(paper.leafPresentation, .activityPreview)
        XCTAssertEqual(paper.leafUnfoldLine, "Today's whole paper is folded inside.")

        let result = page(.narrativeOS, metadata: [
            "storyResultLeaf": "true",
            "storyScene": longProse(opening: "The bridge held."),
            "storyResultChoiceTitle": "Stay and listen"
        ])
        XCTAssertEqual(result.leafPresentation, .activityPreview)
        let teaser = result.leafActivityPreview(from: result.pagesRisingReadingBody)
        XCTAssertTrue(teaser.hasPrefix("You chose: Stay and listen."), teaser)
        XCTAssertFalse(teaser.contains("The bridge held."))

        let shortResult = page(.narrativeOS, metadata: [
            "storyResultLeaf": "true", "storyScene": "The bridge held. You crossed."
        ])
        XCTAssertEqual(shortResult.leafPresentation, .reading)
    }

    func testPagesShortByNatureOrAuthoredForTheLeafNeverBecomeTeasers() {
        let long = longProse(opening: "A long authored thing.")
        for type in [BookPageType.welcome, .helpTips, .lore, .quotes, .quip, .todaysSky] {
            XCTAssertNotEqual(page(type, body: long).leafPresentation, .activityPreview, "\(type)")
        }
    }

    func testCompassExplanationsResumeAtTheStartOptionAcrossPageTypes() {
        for (type, metadata) in [
            (BookPageType.helpTips, ["tipID": "wonder-compass"]),
            (.lore, ["snippetID": "labyrinth-system-compass-runs"]),
            (.lore, ["snippetID": "labyrinth-class-compass-core"]),
            (.wonderCompass, ["readingPage": "true"])
        ] {
            let explanation = page(type, metadata: metadata)
            XCTAssertEqual(explanation.leafInvitation?.title, "Start a Compass Run")
            XCTAssertEqual(explanation.leafPresentation, .readingWithActivity)
            XCTAssertEqual(explanation.unfoldingFromLeaf().payload.metadata["leafReadingComplete"], "true")
        }
        XCTAssertEqual(page(.wonderCompass, metadata: ["compassStep": "run"]).leafInvitation?.title, "Begin the Compass Run")
        XCTAssertEqual(page(.wonderCompass, metadata: ["compassStep": "write"]).leafInvitation?.title, "Continue the Compass Run")
    }

    func testFinishedStoriesAndKeptPagesRemainReadable() {
        let finished = page(.narrativeOS, metadata: ["storyResultLeaf": "true"])
        XCTAssertEqual(finished.leafPresentation, .reading)
        for type in [BookPageType.anchor, .narrativeOS, .bookFae, .academyClass] {
            let result = page(type, metadata: ["storyResultLeaf": "true", "anchorID": "home"])
            XCTAssertFalse(result.isStoryPlayablePage, "A finished result must not ask for another choice: \(type)")
            XCTAssertEqual(result.leafPresentation, .reading)
            XCTAssertFalse(result.leafRequiresUnfoldingToKeep)
        }
        let kept = page(.academyClass, metadata: ["keptPageID": "original-page"])
        XCTAssertEqual(kept.leafPresentation, .reading)
        XCTAssertFalse(kept.leafRequiresUnfoldingToKeep)
        let binding = page(.aboutYou, metadata: ["chapterBinding": "true"])
        XCTAssertTrue(binding.leafRequiresUnfoldingToKeep)
    }
}
