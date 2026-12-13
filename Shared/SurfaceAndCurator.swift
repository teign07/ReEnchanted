import Foundation


/// The nightly braid follows the last braid, not the civil calendar. A Page
/// kept at 10 p.m. after the 9:30 braid belongs to the next loose bundle even
/// after midnight passes.
struct NightlyBraidWindow {
    /// A long absence mustn't turn the last week before it into today's news.
    static let carryDays = 7

    static func oldestLooseDate(now: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: -carryDays, to: start) ?? start
    }

    static func pendingPages(
        for day: BookDay,
        previousDays: [BookDay],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [BookPage] {
        let archive = uniquePages(in: previousDays + [day])
        let braids = archive.filter { $0.type == .bookOfYou && $0.createdAt <= now }
        // A recovered night consumes exactly its own IDs. A Page kept after
        // an earlier 9:30 braid still belongs to the next ordinary window.
        let lastBraidAt = braids.filter { MissedBraid.completedAt($0) == nil }.map(\.createdAt).max()
            ?? braids.map(\.createdAt).min()
        // Before the Book has ever braided, retain the established first-day
        // behavior rather than pulling an arbitrarily large archive into its
        // first local-model prompt.
        let floor = max(lastBraidAt ?? calendar.startOfDay(for: now),
                        oldestLooseDate(now: now, calendar: calendar))

        return archive
            .filter { page in
                page.type != .bookOfYou
                    && BraidPromptBuilder.isBraidEligible(page)
                    && !page.usedInBookOfYou
                    && page.createdAt > floor
                    && page.createdAt <= now
            }
            .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    }

    static func readingDay(
        for day: BookDay,
        previousDays: [BookDay],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> BookDay {
        let pending = pendingPages(
            for: day,
            previousDays: previousDays,
            now: now,
            calendar: calendar
        )
        return BookDay(
            id: day.id,
            date: day.date,
            pages: pending,
            captureWindowPageIDs: pending.map(\.id)
        )
    }

    static func readingDay(
        for day: BookDay,
        pageIDs: Set<String>,
        previousDays: [BookDay]
    ) -> BookDay {
        let pages = uniquePages(in: previousDays + [day])
            .filter { pageIDs.contains($0.id) && BraidPromptBuilder.isBraidEligible($0) }
            .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
        return BookDay(
            id: day.id,
            date: day.date,
            pages: pages,
            captureWindowPageIDs: pages.map(\.id)
        )
    }

    private static func uniquePages(in days: [BookDay]) -> [BookPage] {
        var pagesByID: [String: BookPage] = [:]
        for page in days.flatMap(\.pages) {
            pagesByID[page.id] = page
        }
        return Array(pagesByID.values)
    }
}

/// One real, closed day. Recompute before committing so a removed or newly
/// sealed source cannot be restored by a generation that was already running.
struct MissedBraid: Equatable {
    let reading: BookDay
    let through: Date
    let passages: [AuthoredContentReceipt]

    static func next(days: [BookDay], ledger: AuthoredContentReceiptLedger,
                     readerStory: ReaderStory, now: Date, calendar: Calendar = .current) -> Self? {
        let today = calendar.startOfDay(for: now)
        let oldest = NightlyBraidWindow.oldestLooseDate(now: now, calendar: calendar)
        let recent = days.filter { $0.date >= oldest && $0.date < today }
        let lastBraid = recent.flatMap(\.pages).filter { $0.type == .bookOfYou }.map(\.createdAt).max()
        for day in recent.sorted(by: { $0.date > $1.date }) {
            guard day.bookOfYou == nil, let interval = calendar.dateInterval(of: .day, for: day.date),
                  interval.start >= (lastBraid ?? oldest) else { continue }
            let pages = day.pages.filter {
                $0.type != .bookOfYou && !$0.usedInBookOfYou && interval.contains($0.createdAt)
                    && $0.createdAt < interval.end
            }.sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
            let raw = BookDay(id: day.id, date: day.date, pages: pages, captureWindowPageIDs: pages.map(\.id))
            let reading = BraidPromptBuilder.weavableDay(raw, readerStory: readerStory)
            guard !reading.capturedPages.isEmpty else { continue }
            let through = interval.end.addingTimeInterval(-0.001)
            let passages = MonthlyIssueBraidMatter.pending(ledger: ledger, days: days, replacing: nil,
                now: through)
            return Self(reading: reading, through: through, passages: passages)
        }
        return nil
    }

    /// Keep the actual completion time separate from the edition's calendar date.
    static let completionPrefix = "braid-finished:"
    static func completedAt(_ page: BookPage) -> Date? {
        guard let tag = page.tags.first(where: { $0.hasPrefix(completionPrefix) }),
              let seconds = TimeInterval(tag.dropFirst(completionPrefix.count)), seconds.isFinite else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    func finishing(_ draft: BookPage, at completion: Date) -> BookPage {
        var braid = draft
        braid.createdAt = through
        braid.tags.append(Self.completionPrefix + String(completion.timeIntervalSince1970))
        braid.usedInBookOfYou = true
        braid = MonthlyIssueBraidMatter.binding(passages, into: braid)
        braid.mediaAssets = BookPageMediaAsset.displayable(
            reading.capturedPages.flatMap(\.mediaAssets).filter { $0.metadata["authoredMark"] == nil }
        )
        return BraidPageDetails.withSourcePages(braid, pageIDs: Set(reading.capturedPages.map(\.id)))
    }
}


struct BraidRecoveryState: Codable, Equatable {
    private(set) var canRetry = false
    private(set) var lastError: String?

    var retryActionTitle: String? {
        canRetry ? "Try again" : nil
    }

    mutating func beginAttempt() {
        canRetry = false
    }

    mutating func recordFailure(_ error: String, day: BookDay) {
        guard day.bookOfYou == nil, !day.capturedPages.isEmpty else {
            canRetry = false
            lastError = nil
            return
        }
        canRetry = true
        lastError = error
    }

    mutating func recordSuccess() {
        canRetry = false
        lastError = nil
    }

    static func dayByMarkingCapturedPagesUsed(
        _ day: BookDay,
        braid: BookPage,
        usedPageIDs: Set<String>? = nil
    ) -> BookDay {
        var updatedDay = day
        let capturedIDs = usedPageIDs ?? Set(day.capturedPages.map(\.id))
        updatedDay.pages = updatedDay.pages.map { page in
            var updated = page
            if capturedIDs.contains(updated.id) {
                updated.usedInBookOfYou = true
            }
            return updated
        }
        updatedDay.pages.append(braid)
        return updatedDay
    }

    /// Marks every Page consumed by a cross-midnight braid in its actual
    /// archived day. The generated braid itself is still seated on today.
    static func daysByMarkingPagesUsed(
        _ days: [BookDay],
        pageIDs: Set<String>
    ) -> [BookDay] {
        days.map { day in
            var updatedDay = day
            updatedDay.pages = day.pages.map { page in
                guard pageIDs.contains(page.id) else { return page }
                var updated = page
                updated.usedInBookOfYou = true
                return updated
            }
            return updatedDay
        }
    }

    /// What happened when tonight's braid met the one already on the day.
    enum Adoption: Equatable {
        /// There was no braid yet, or the new page won the tasting.
        case adopted
        /// A braid already on the day read better, so it stays official.
        /// The new page is still on the day unless the caller asked to replace.
        case keptExisting
    }

    /// Adopt a finished braid, deciding *by quality* which page is the day's
    /// official Book of You.
    ///
    /// `BookDay.bookOfYou` reads the last braid on the day, so before this
    /// existed "which braid is official" was decided by whichever generation
    /// finished most recently. A reader who asked for another one and got a
    /// thinner page silently lost the page they preferred. The same selector
    /// that picks between candidates inside one generation now also picks
    /// between generations, and the winner is re-seated last.
    ///
    /// - Parameter replacingPrior: `true` for "re-braid the last", where the
    ///   reader asked for a replacement rather than a second page. Even then a
    ///   worse rewrite is discarded: unravelling is a request for a better
    ///   page, not a promise to accept whatever comes back.
    static func dayByAdoptingBraid(
        _ day: BookDay,
        braid: BookPage,
        usedPageIDs: Set<String>? = nil,
        context: BraidPromptBuilder.Context,
        replacingPrior: Bool = false
    ) -> (day: BookDay, adoption: Adoption) {
        let priorBraids = day.pages.filter { $0.type == .bookOfYou }
        var updatedDay = dayByMarkingCapturedPagesUsed(
            day,
            braid: braid,
            usedPageIDs: usedPageIDs
        )
        guard let incumbent = priorBraids.last else {
            return (updatedDay, .adopted)
        }

        let winner = BraidGenerationSelector.bestUsable(
            from: [incumbent, braid],
            day: updatedDay,
            context: context
        )?.page
        // A tasting that cannot separate them (both register-broken, say) keeps
        // the page the reader already has rather than churning it.
        let newPageWon = winner?.id == braid.id

        if newPageWon {
            if replacingPrior {
                updatedDay.pages.removeAll { $0.id == incumbent.id }
            }
            return (updatedDay, .adopted)
        }

        if replacingPrior {
            updatedDay.pages.removeAll { $0.id == braid.id }
            return (updatedDay, .keptExisting)
        }
        // Keep both, but re-seat the incumbent last so it stays official.
        if let index = updatedDay.pages.firstIndex(where: { $0.id == incumbent.id }) {
            let page = updatedDay.pages.remove(at: index)
            updatedDay.pages.append(page)
        }
        return (updatedDay, .keptExisting)
    }
}

struct PreparedPageRecoveryState: Codable, Equatable {
    private(set) var lastFailureAt: Date?
    var cooldown: TimeInterval

    init(lastFailureAt: Date? = nil, cooldown: TimeInterval = 20 * 60) {
        self.lastFailureAt = lastFailureAt
        self.cooldown = cooldown
    }

    func shouldBegin(
        isPreparing: Bool,
        isLocalBrainWorking: Bool,
        preparedSurface: SurfacePage?,
        slotID: String,
        requiredMetadataKey: String,
        now: Date
    ) -> Bool {
        guard !isPreparing, !isLocalBrainWorking else { return false }
        guard !isCoolingDown(now: now) else { return false }
        return !Self.preparedSurfaceIsCurrent(
            preparedSurface,
            slotID: slotID,
            requiredMetadataKey: requiredMetadataKey
        )
    }

    func isCoolingDown(now: Date) -> Bool {
        guard let lastFailureAt else { return false }
        return now.timeIntervalSince(lastFailureAt) < cooldown
    }

    mutating func recordFailure(at date: Date = Date()) {
        lastFailureAt = date
    }

    mutating func recordSuccess() {
        lastFailureAt = nil
    }

    static func preparedSurfaceIsCurrent(
        _ surface: SurfacePage?,
        slotID: String,
        requiredMetadataKey: String
    ) -> Bool {
        guard let surface,
              surface.payload.metadata["slotID"] == slotID,
              surface.payload.metadata[requiredMetadataKey]?.isEmpty == false else {
            return false
        }
        return true
    }
}

struct WorkBlockingState: Codable, Equatable {
    var isLocalBrainWorking = false
    var localBrainStatus: String?
    var isBraiding = false
    var isPreparingAutomaticIllumination = false
    var isPreparingStoryPage = false
    var isPreparingGossipPage = false
    var isPreparingFacultyResearchPage = false
    var isPreparingLetterPage = false
    var isPreparingBleedEdition = false
    var isRequestingWeather = false

    var labWorkStatus: String {
        if let localBrainStatus {
            return localBrainStatus
        }
        if isBraiding {
            return "braiding"
        }
        if isPreparingAutomaticIllumination {
            return "preparing illumination"
        }
        if isPreparingStoryPage {
            return "preparing story"
        }
        if isPreparingGossipPage {
            return "preparing gossip"
        }
        if isPreparingFacultyResearchPage {
            return "preparing faculty research"
        }
        if isPreparingLetterPage {
            return "preparing letter"
        }
        if isPreparingBleedEdition {
            return "running the presses"
        }
        return "idle"
    }

    func canOpenSurface(needsLocalBrain: Bool) -> Bool {
        !(isLocalBrainWorking && needsLocalBrain)
    }

    func surfaceBusyIndicator(for type: BookPageType) -> Bool {
        switch type {
        case .bookOfYou:
            return isBraiding
        case .narrativeOS:
            return isPreparingStoryPage
        case .bookFae:
            return isPreparingStoryPage
        case .gossip, .bookAside:
            return isPreparingGossipPage
        case .facultyResearch:
            return isPreparingFacultyResearchPage
        case .letter:
            return isPreparingLetterPage
        case .theBleed:
            return isPreparingBleedEdition
        case .weather:
            return isRequestingWeather
        case .illuminatedPhoto:
            return isPreparingAutomaticIllumination
        default:
            return false
        }
    }

    var canStartBraid: Bool {
        !isBraiding && !isLocalBrainWorking
    }

    var canRequestWeather: Bool {
        !isLocalBrainWorking
    }
}

struct SurfaceReadinessState: Codable, Equatable {
    var type: BookPageType
    var metadata: [String: String]

    init(surface: SurfacePage) {
        self.init(type: surface.type, metadata: surface.payload.metadata)
    }

    init(type: BookPageType, metadata: [String: String] = [:]) {
        self.type = type
        self.metadata = metadata
    }

    var needsLocalBrainToOpen: Bool {
        switch type {
        case .bookOfYou:
            return true
        case .taleBound:
            // A teaser waiting for "Let me write". The plain telling rides
            // along, so a failed telling still opens the tale.
            return metadata["taleGemmaOffered"] == "true" && !hasNonEmptyMetadata("taleTelling")
        case .illuminatedPhoto:
            return !hasNonEmptyMetadata("renderedPreviewPath")
        case .narrativeOS:
            return !hasNonEmptyMetadata("storyScene")
        case .bookFae:
            return !hasNonEmptyMetadata("storyScene")
        case .gossip, .bookAside:
            return !hasNonEmptyMetadata("gossipProse")
        case .note:
            return !hasNonEmptyMetadata("noteProse")
        case .theBleed:
            return !hasNonEmptyMetadata("bleedProse")
        case .bookJump:
            return !hasNonEmptyMetadata("bookJumpProse")
        case .facultyResearch:
            return !hasNonEmptyMetadata("researchProse")
        case .weather:
            return metadata["selector"] == "fallback"
        case .supportGuild:
            return !hasNonEmptyMetadata("guildProse")
        case .twoReadings:
            return !hasNonEmptyMetadata("twoReadingsProse")
        case .castBond:
            return !hasNonEmptyMetadata("castBondProse")
        case .academyClass:
            return hasNonEmptyMetadata("sessionID") && !hasNonEmptyMetadata("classProse")
        case .elective:
            return metadata["electiveOffer"] == "true" && !hasNonEmptyMetadata("electiveAsk")
        case .packPage:
            return hasNonEmptyMetadata("packPrompt") && !hasNonEmptyMetadata("packProse")
        case .wordNegotiation:
            return false
        case .gamePage:
            return false
        default:
            return false
        }
    }

    private func hasNonEmptyMetadata(_ key: String) -> Bool {
        metadata[key]?.isEmpty == false
    }
}

enum SurfaceActionDecision: Codable, Equatable {
    case blocked(message: String)
    case braid
    case open
}

struct SurfaceActionRouter: Codable, Equatable {
    var workState: WorkBlockingState

    func decision(for type: BookPageType, readiness: SurfaceReadinessState) -> SurfaceActionDecision {
        guard workState.canOpenSurface(needsLocalBrain: readiness.needsLocalBrainToOpen) else {
            return .blocked(message: "I'm already writing. One moment, please.")
        }
        if type == .bookOfYou {
            return .braid
        }
        return .open
    }
}

struct SurfacePage: Identifiable, Equatable, Codable {
    let id: String
    let type: BookPageType
    let sourceID: String
    let intent: BookPageIntent
    let renderStyle: BookPageRenderStyle
    let score: Int
    let reason: String
    let prompt: String
    let detail: String
    let payload: BookPagePayload

    var source: BookPageSource {
        BookPageSourceRegistry.source(id: sourceID, fallbackType: type)
    }

    var origin: BookPageOrigin {
        source.origin
    }

    var privacy: BookPagePrivacy {
        source.privacy
    }

    var mediaAssets: [BookPageMediaAsset] {
        var assets = BookPageMediaAsset.decodedFromSurfaceMetadata(
            payload.metadata[BookPageMediaAsset.surfaceMetadataKey]
        )
        if type == .illustration,
           let assetName = nonEmptyMetadataValue("assetName") {
            assets.append(BookPageMediaAsset(
                kind: .bundledImage,
                reference: assetName,
                caption: payload.headline,
                sourceID: sourceID,
                metadata: payload.metadata
            ))
        }
        if type == .illuminatedPhoto || type == .enchantment {
            if let renderedPath = nonEmptyMetadataValue("renderedPreviewPath") {
                assets.append(BookPageMediaAsset(
                    kind: .renderedImageFile,
                    reference: renderedPath,
                    caption: payload.headline,
                    sourceID: sourceID,
                    metadata: payload.metadata
                ))
            }
            if let assetLocalIdentifier = nonEmptyMetadataValue("assetLocalIdentifier") {
                assets.append(BookPageMediaAsset(
                    kind: .photoLibraryAsset,
                    reference: assetLocalIdentifier,
                    caption: payload.headline,
                    sourceID: sourceID,
                    metadata: payload.metadata
                ))
            }
        }
        if let proofImagePath = nonEmptyMetadataValue("proofImagePath") {
            assets.append(BookPageMediaAsset(
                kind: .renderedImageFile,
                reference: proofImagePath,
                caption: payload.metadata["proofCaption"] ?? payload.headline,
                sourceID: sourceID,
                metadata: payload.metadata
            ))
        }
        if let kindRawValue = nonEmptyMetadataValue("imageAssetKind"),
           let kind = BookPageMediaAsset.Kind(rawValue: kindRawValue),
           let reference = nonEmptyMetadataValue("imageAssetReference") {
            assets.append(BookPageMediaAsset(
                kind: kind,
                reference: reference,
                caption: payload.headline,
                sourceID: sourceID,
                metadata: payload.metadata
            ))
        }
        if type == .bookPocket,
           let encodedKeepsakes = payload.metadata[PocketKeepsakeArchive.metadataKey] {
            assets.append(contentsOf: PocketKeepsakeArchive.decode(encodedKeepsakes)
                .flatMap { $0.mediaAssets ?? [] })
        }
        if type == .theBleed,
           let encodedPlates = payload.metadata[TheBleedEditionBuilder.plateAssetsMetadataKey] {
            assets.append(contentsOf: TheBleedEditionBuilder.decodedPlateAssets(encodedPlates))
        }
        var seenMedia = Set<String>()
        assets = assets.filter { asset in
            seenMedia.insert("\(asset.kind.rawValue):\(asset.reference)").inserted
        }
        return assets
    }

    init(
        id: String? = nil,
        type: BookPageType,
        sourceID: String? = nil,
        intent: BookPageIntent? = nil,
        renderStyle: BookPageRenderStyle = .promptCard,
        score: Int = 50,
        reason: String = "I have a little room for this page.",
        prompt: String,
        detail: String,
        payload: BookPagePayload? = nil
    ) {
        let source = BookPageSourceRegistry.source(for: type)
        self.type = type
        self.sourceID = sourceID ?? source.id
        self.intent = intent ?? Self.defaultIntent(for: type)
        self.id = id ?? "\(self.sourceID)-\(self.intent.rawValue)"
        self.renderStyle = renderStyle
        self.score = score
        self.reason = reason
        self.prompt = prompt
        self.detail = detail
        self.payload = payload ?? BookPagePayload(headline: prompt, body: detail)
    }

    private static func defaultIntent(for type: BookPageType) -> BookPageIntent {
        switch type {
        case .rest:
            return .rest
        case .bookOfYou:
            return .braid
        case .askTheBook, .anchor, .inkrestOfficeHours, .tarot:
            return .reflect
        case .faeBargain:
            return .capture
        case .bookFae:
            return .simulate
        case .pactDispatch:
            return .importReference
        case .pactVerdict:
            return .reflect
        case .pactErrand:
            return .capture
        case .spell:
            // A Spell asks the reader to go and do a thing and bring it back.
            return .capture
        case .recipe:
            // Made it, made it badly, or not yet, and what it smelled like.
            return .capture
        case .festival:
            return .capture
        case .twoReadings:
            return .reflect
        case .taleBound:
            // Bound whole and handed over. There is nothing to answer.
            return .reflect
        case .castBond:
            return .importReference
        case .body, .fuel, .facultyResearch, .supportGuild, .weather, .note, .letter, .academyClass, .bookConnections, .bookNotices, .neighbours, .glowInvitation, .theBleed, .todaysSky, .bookJump, .radio, .inventory, .gamePage:
            return .reflect
        case .elective:
            return .capture
        case .wickerDare:
            return .capture
        case .packPage, .wordNegotiation:
            return .reflect
        case .calendar:
            return .reflect
        case .wonderCompass, .lore, .creatorNote, .illustration, .quip, .quotes, .helpTips, .welcome, .marginsAtlas, .bindery:
            return .importReference
        case .affirmations:
            return .reflect
        case .enchantment:
            return .capture
        case .illuminatedPhoto, .bookRemembered, .bookPocket, .frontMatter:
            return .resurface
        case .location:
            return .reflect
        case .narrativeOS:
            return .simulate
        case .gossip, .bookAside:
            return .simulate
        case .mood, .diary, .souvenir, .aboutYou, .plainPage:
            return .capture
        }
    }

    private func nonEmptyMetadataValue(_ key: String) -> String? {
        let value = payload.metadata[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }
}

/// One real ribbon tucked into one exact Page of the living Book.
///
/// The snapshot is deliberate. Curated Pages rotate, and rebuilding a playful
/// mission from its family id could choose different wording later. A ribbon
/// promises to return to the Page the reader marked, not merely something of
/// the same type. The logical document id and text offset let repagination on
/// another screen size settle on the same passage.
struct SavedPageRibbon: Codable, Equatable, Identifiable {
    var surface: SurfacePage
    var documentID: String
    var textOffset: Int
    var title: String
    var savedAt: Date
    /// Which of the ribbon's three strands holds this Page: 0, 1 or 2. Nil on
    /// a ribbon tucked before there were three, which reads as the first.
    var strand: Int? = nil

    var id: String { documentID }

    /// The archived Page this strand keeps from going grey: the kept Page a
    /// visiting leaf points at, or the Page itself.
    var protectedPageID: String {
        surface.payload.metadata["keptPageID"]?.nonEmpty ?? surface.id
    }

    func marks(documentID: String, textRange: ClosedRange<Int>) -> Bool {
        self.documentID == documentID && textRange.contains(textOffset)
    }

    var surfaceForFolio: SurfacePage {
        surface.withMetadata([
            "pagesRisingFolioDocumentID": documentID,
            "savedPageRibbon": "true"
        ])
    }
}

/// The Book's ribbon has three strands (docs/the-knock-plan.md §4). Each holds
/// one Page: the reader can riffle back to it, and the Curse can't drink the
/// ink of a Page under a ribbon. Three is few on purpose. Tucking a fourth
/// means moving one, and the Page it leaves goes back into the weather.
enum BookRibbons {
    static let strandCount = 3

    /// The ribbons with this Page tucked in, or nil when every strand is in use
    /// and the reader hasn't said which to move. A Page that's already marked
    /// keeps its strand and takes the new place on it.
    static func tucking(
        _ ribbon: SavedPageRibbon,
        into ribbons: [SavedPageRibbon],
        movingStrand: Int? = nil
    ) -> [SavedPageRibbon]? {
        var tucked = ribbon
        var result = ribbons
        if let index = result.firstIndex(where: { $0.documentID == ribbon.documentID }) {
            tucked.strand = result[index].strand ?? 0
            result[index] = tucked
            return result
        }
        if let movingStrand, let index = result.firstIndex(where: { ($0.strand ?? 0) == movingStrand }) {
            tucked.strand = movingStrand
            result[index] = tucked
            return result
        }
        let used = Set(result.map { $0.strand ?? 0 })
        guard let free = (0..<strandCount).first(where: { !used.contains($0) }) else { return nil }
        tucked.strand = free
        result.append(tucked)
        return result
    }

    static func lifting(documentID: String, from ribbons: [SavedPageRibbon]) -> [SavedPageRibbon] {
        ribbons.filter { $0.documentID != documentID }
    }

    /// In strand order, so the three always sit in the same places.
    static func ordered(_ ribbons: [SavedPageRibbon]) -> [SavedPageRibbon] {
        ribbons.sorted { ($0.strand ?? 0) < ($1.strand ?? 0) }
    }
}

// MARK: - Exact-Page capability contract

/// Private stage directions for what one concrete Page can honestly ask of the
/// reader and what kind of lived result it can create. This belongs to the
/// exact Page, not merely its Page type: two Wonder Compass Pages can require
/// very different amounts of time, movement, context, and courage.
///
/// Legacy Pages receive a conservative inferred contract. Authored adapters
/// can attach a precise contract without changing SurfacePage's persisted
/// shape, because the versioned contract travels in string-only metadata.
enum PageCapabilityAuthorship: String, Codable, Equatable {
    case inferred
    case authored
}

enum PageCapabilityEffort: String, Codable, Equatable, CaseIterable {
    case glance
    case small
    case involved
}

/// How much of the desk's ordinary taste the Curator will give up rather than
/// hand back a shelf that is emptier than its material.
///
/// Ordered by cost: a second piece of spice goes first, because it costs the
/// desk nothing the reader can name; then the ask caps, because a second
/// writing prompt is merely less elegant, while another commission
/// spends something the reader feels. The one-per-desk cap on the Book talking about itself goes
/// last: a shelf where the Book is the subject twice over is the exact texture
/// that cap was written to stop, so it is the most reluctant thing to give up.
/// Nothing here can lift a correctness rule.
enum DeskCapRelaxation: Int, CaseIterable {
    case none
    case spice
    case asks
    case actions
    case bookSelfTalk

    /// The order the Curator is willing to give things up in.
    static let escalation: [DeskCapRelaxation] = [.spice, .asks, .actions, .bookSelfTalk]

    // Compared by rank, not identity: each level lifts everything the cheaper
    // levels lifted, so a later escalation never silently re-tightens an
    // earlier cap.
    var liftsSpiceCap: Bool { rawValue >= DeskCapRelaxation.spice.rawValue }
    var liftsAskCaps: Bool { rawValue >= DeskCapRelaxation.asks.rawValue }
    var liftsActionCaps: Bool { rawValue >= DeskCapRelaxation.actions.rawValue }
    var liftsBookSelfTalkCap: Bool { rawValue >= DeskCapRelaxation.bookSelfTalk.rawValue }
}

enum PageCapabilityReach: String, Codable, Equatable, CaseIterable {
    case insideBook
    case nearbyWorld
    case plannedWorld
}

enum PageCapabilityMobility: String, Codable, Equatable, CaseIterable {
    case stationary
    case shortDistance
    case extendedTravel
}

enum PageCapabilityCost: String, Codable, Equatable, CaseIterable {
    case free
    case optionalSpend
}

enum PageCapabilityProofMode: String, Codable, Equatable, CaseIterable {
    case response
    case observation
    case photograph
    case voice
    case place
    case person
}

enum PageEmotionalFunction: String, Codable, Equatable, CaseIterable {
    case soothe
    case notice
    case wonder
    case play
    case connect
    case express
    case remember
    case act
}

/// Only genuine prerequisites are hard gates. Preferences, present capacity,
/// effort, reach, and emotional fit remain weighted pressures so an imperfect
/// inference can never silently make an otherwise possible Page disappear.
enum PageCapabilityRequirement: String, Codable, Equatable, CaseIterable {
    case weatherContext
    case locationContext
    case nearbyPlace
    case nearbyAnchor
    case openCalendarWindow
    case someCapacity
    case wideCapacity
}

struct PageCapabilityContract: Codable, Equatable {
    static let currentVersion = 1
    static let metadataKey = "pageCapabilityContract"

    var version: Int
    var authorship: PageCapabilityAuthorship
    var supportedMovements: [BookReenchantmentMovement]
    var supportedRoles: [BookSessionRole]
    var emotionalFunctions: [PageEmotionalFunction]
    var effort: PageCapabilityEffort
    var reach: PageCapabilityReach
    var mobility: PageCapabilityMobility
    var cost: PageCapabilityCost
    var estimatedMinutes: Int
    var asksReader: Bool
    /// 0 means nearly frictionless; 1 means a high-pressure commission.
    var pressureCost: Double
    var proofModes: [PageCapabilityProofMode]
    var requirements: [PageCapabilityRequirement]

    init(
        version: Int = PageCapabilityContract.currentVersion,
        authorship: PageCapabilityAuthorship = .authored,
        supportedMovements: [BookReenchantmentMovement] = BookReenchantmentMovement.allCases,
        supportedRoles: [BookSessionRole] = BookSessionRole.allCases,
        emotionalFunctions: [PageEmotionalFunction] = [.notice],
        effort: PageCapabilityEffort = .small,
        reach: PageCapabilityReach = .insideBook,
        mobility: PageCapabilityMobility = .stationary,
        cost: PageCapabilityCost = .free,
        estimatedMinutes: Int = 5,
        asksReader: Bool = false,
        pressureCost: Double = 0.08,
        proofModes: [PageCapabilityProofMode] = [],
        requirements: [PageCapabilityRequirement] = []
    ) {
        self.version = version
        self.authorship = authorship
        self.supportedMovements = supportedMovements
        self.supportedRoles = supportedRoles
        self.emotionalFunctions = emotionalFunctions
        self.effort = effort
        self.reach = reach
        self.mobility = mobility
        self.cost = cost
        self.estimatedMinutes = max(1, estimatedMinutes)
        self.asksReader = asksReader
        self.pressureCost = max(0, min(1, pressureCost))
        self.proofModes = proofModes
        self.requirements = requirements
    }

    var signature: String {
        let parts = [
            "v\(version)", authorship.rawValue,
            supportedMovements.map(\.rawValue).sorted().joined(separator: "."),
            supportedRoles.map(\.rawValue).sorted().joined(separator: "."),
            emotionalFunctions.map(\.rawValue).sorted().joined(separator: "."),
            effort.rawValue, reach.rawValue, mobility.rawValue, cost.rawValue,
            String(estimatedMinutes), String(asksReader), String(pressureCost),
            proofModes.map(\.rawValue).sorted().joined(separator: "."),
            requirements.map(\.rawValue).sorted().joined(separator: ".")
        ]
        return "page-capability-v\(version)-\(abs(parts.joined(separator: "|").stableHash))"
    }

    func isEligible(in mood: CuratorMood) -> Bool {
        requirements.allSatisfy { requirement in
            switch requirement {
            case .weatherContext:
                return mood.hasWeatherContext
            case .locationContext:
                return mood.hasCoarseLocationContext
            case .nearbyPlace:
                return mood.hasNearbyPlaces
            case .nearbyAnchor:
                return mood.hasNearbyAnchor
            case .openCalendarWindow:
                guard let minutes = mood.minutesToNextCalendarEvent else { return true }
                return minutes > estimatedMinutes + 10
            case .someCapacity:
                guard let capacity = mood.readerCurrentState.capacity else { return true }
                return capacity >= 4
            case .wideCapacity:
                guard let capacity = mood.readerCurrentState.capacity else { return true }
                return capacity >= 8
            }
        }
    }

    /// Soft fit for the reader's actual moment. Every eligible Page keeps a
    /// nonzero path; this changes probability, never possibility.
    func selectionMultiplier(
        mood: CuratorMood,
        movement: BookReenchantmentMovement?,
        role: BookSessionRole?
    ) -> Double {
        var multiplier = 1.0

        if authorship == .authored, let movement, !supportedMovements.isEmpty {
            multiplier *= supportedMovements.contains(movement) ? 1.14 : 0.72
        }
        if authorship == .authored, let role, !supportedRoles.isEmpty {
            multiplier *= supportedRoles.contains(role) ? 1.08 : 0.80
        }

        if let capacity = mood.readerCurrentState.capacity {
            if capacity <= 3 {
                switch effort {
                case .glance: multiplier *= 1.30
                case .small: multiplier *= 0.78
                case .involved: multiplier *= 0.34
                }
                if asksReader { multiplier *= 0.82 }
            } else if capacity >= 8 {
                switch effort {
                case .glance: multiplier *= 0.94
                case .small: multiplier *= 1.04
                case .involved: multiplier *= 1.16
                }
            }
        }

        if mood.upcomingCalendarEventCount >= 3
            || (mood.minutesToNextCalendarEvent.map { $0 <= 45 } ?? false) {
            multiplier *= effort == .glance ? 1.20 : (effort == .involved ? 0.58 : 0.88)
        }

        let profile = mood.declaredCuration
        if reach != .insideBook {
            switch profile.leavingHome {
            case "keep wonder indoors": multiplier *= 0.22
            // "Ask gently" is still asking. Only a Reader who said they choose
            // their own outings, or keep wonder indoors, has turned errands down.
            case "only when i choose it": multiplier *= 0.62
            default: break
            }
        }
        if mobility != .stationary,
           let access = profile.movementAccess,
           ["short distances", "seated options", "no stairs"].contains(access) {
            multiplier *= mobility == .extendedTravel ? 0.24 : 0.58
        }
        if let budget = profile.timeBudget {
            if budget == "one minute" {
                multiplier *= estimatedMinutes <= 1 ? 1.22 : (estimatedMinutes > 10 ? 0.30 : 0.66)
            } else if budget == "ten minutes", estimatedMinutes > 10 {
                multiplier *= 0.54
            }
        }
        if cost == .optionalSpend,
           (profile.moneyBoundary == "free by default" || profile.moneyBoundary == "ask first") {
            multiplier *= 0.34
        }

        return max(0.04, min(2.4, multiplier))
    }

    func branchMultiplier(for branch: BookPreparedExperimentBranch) -> Double {
        switch branch {
        case .afterDismissal:
            if pressureCost >= 0.75 { return 0.06 }
            if asksReader || pressureCost >= 0.30 { return 0.24 }
            if emotionalFunctions.contains(.soothe) { return 1.80 }
            return 1.05
        case .afterKeep:
            if emotionalFunctions.contains(.remember) || emotionalFunctions.contains(.connect) {
                return 1.45
            }
            if pressureCost >= 0.75 { return 0.62 }
            return 1.08
        case .current, .adaptive:
            return 1
        }
    }

    func applying(to surface: SurfacePage) -> SurfacePage {
        // Sorted keys: the same contract must encode to the same string, or two
        // copies of one Page compare unequal and the desk thinks it changed.
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return surface }
        return surface.withMetadata([
            Self.metadataKey: data.base64EncodedString(),
            "pageCapabilityVersion": String(version),
            "pageCapabilitySignature": signature,
            "pageCapabilityAuthorship": authorship.rawValue,
            "pageCapabilityEffort": effort.rawValue,
            "pageCapabilityReach": reach.rawValue,
            "pageCapabilityEstimatedMinutes": String(estimatedMinutes),
            "pageCapabilityPressureCost": String(pressureCost),
            "pageCapabilityProofModes": proofModes.map(\.rawValue).joined(separator: ","),
            "pageCapabilityEmotionalFunctions": emotionalFunctions.map(\.rawValue).joined(separator: ",")
        ])
    }

    static func read(from surface: SurfacePage) -> PageCapabilityContract? {
        guard let encoded = surface.payload.metadata[metadataKey],
              let data = Data(base64Encoded: encoded),
              let contract = try? JSONDecoder().decode(PageCapabilityContract.self, from: data),
              contract.version == currentVersion else {
            return nil
        }
        return contract
    }

    static func inferred(for page: SurfacePage) -> PageCapabilityContract {
        let tags = Set((page.payload.metadata["tags"] ?? "")
            .split(separator: ",")
            .map { String($0).readerLearningNormalizedTag })
        let action = page.isReaderActionCommission
        let asks = page.isReaderFacingAsk

        let effort: PageCapabilityEffort
        if action || [.bookJump, .facultyResearch, .marginsAtlas, .narrativeOS].contains(page.type) {
            effort = .involved
        } else if asks || page.type.isCompositionPrompt {
            effort = .small
        } else {
            effort = .glance
        }

        let reach: PageCapabilityReach
        if [.bookJump, .festival, .calendar].contains(page.type) {
            reach = .plannedWorld
        } else if [.wonderCompass, .anchor, .location, .pactErrand, .wickerDare, .spell, .elective].contains(page.type)
                    || !tags.isDisjoint(with: ["outward", "walking", "outing"]) {
            reach = .nearbyWorld
        } else {
            reach = .insideBook
        }

        let emotionalFunctions: [PageEmotionalFunction]
        switch page.type {
        case .rest, .body, .fuel, .weather, .radio:
            emotionalFunctions = [.soothe, .notice]
        case .wonderCompass, .todaysSky, .location, .enchantment, .illuminatedPhoto:
            emotionalFunctions = [.notice, .wonder]
        case .quip, .gamePage, .wickerDare, .bookFae, .spell:
            emotionalFunctions = [.play, .wonder]
        case .letter, .castBond, .supportGuild, .bookConnections:
            emotionalFunctions = [.connect]
        case .diary, .mood, .aboutYou, .plainPage:
            emotionalFunctions = [.express]
        case .souvenir, .bookRemembered, .bookPocket:
            emotionalFunctions = [.remember]
        default:
            emotionalFunctions = action ? [.act, .wonder] : [.notice]
        }

        var proofModes: [PageCapabilityProofMode] = []
        if page.type.isCompositionPrompt || [.mood, .aboutYou].contains(page.type) { proofModes.append(.response) }
        if action || [.wonderCompass, .souvenir].contains(page.type) { proofModes.append(.observation) }
        if [.illuminatedPhoto, .enchantment].contains(page.type) { proofModes.append(.photograph) }
        if [.location, .anchor].contains(page.type) { proofModes.append(.place) }
        if [.letter, .castBond, .supportGuild].contains(page.type) { proofModes.append(.person) }

        let pressure: Double
        if action { pressure = 1 }
        else if page.type.isCompositionPrompt { pressure = 0.55 }
        else if asks { pressure = 0.35 }
        else { pressure = 0.08 }

        return PageCapabilityContract(
            authorship: .inferred,
            emotionalFunctions: emotionalFunctions,
            effort: effort,
            reach: reach,
            mobility: reach == .insideBook ? .stationary : (reach == .plannedWorld ? .extendedTravel : .shortDistance),
            cost: tags.isDisjoint(with: ["spend", "shopping", "purchase", "paid"])
                && !page.opensSpending ? .free : .optionalSpend,
            estimatedMinutes: effort == .glance ? 1 : (effort == .small ? 5 : 20),
            asksReader: asks,
            pressureCost: pressure,
            proofModes: proofModes
        )
    }
}

/// How an exact Page crosses, or deliberately does not cross, the boundary
/// between the Book and ordinary life.
///
/// This is not another curation score. It resolves the selected Page's
/// capability into an epistemic promise: what the Page may invite, what sort
/// of return it may accept, and whether a lived receipt is even possible.
enum LivedEncounterMode: String, Codable, Equatable, CaseIterable {
    /// The experience completes inside the Book. A Story choice or Diary answer
    /// may matter deeply, but cannot be evidence that ordinary life changed.
    case contained
    /// The Page may direct attention outward without asking the reader to
    /// perform or report anything.
    case witness
    /// The Page gently offers an outward action and an optional return.
    case invitation
    /// The Page explicitly commissions an outward action.
    case commission
}

/// A universal, versioned law for the seam between Pages and lived evidence.
///
/// Every selected Page receives one. Most Pages are honestly `.contained`.
/// Outward Pages can name an invitation and the evidence they are permitted to
/// recognize, but the contract never claims that opening, keeping, proximity,
/// or generated prose proves an encounter occurred.
struct LivedEncounterContract: Codable, Equatable {
    static let currentVersion = 1
    static let metadataKey = "livedEncounterContract"

    var version: Int
    var authorship: PageCapabilityAuthorship
    var mode: LivedEncounterMode
    var encounterID: String
    var invitation: String
    var returnPrompt: String
    var acceptedProofModes: [PageCapabilityProofMode]
    var facets: [LivedWonderFacet]
    /// Nil means the Book owes no scheduled outcome question. A non-nil value
    /// is only a lower bound; a later governor may wait longer or stay silent.
    var earliestFollowUpHours: Int?
    var sourceCapabilitySignature: String

    init(
        version: Int = LivedEncounterContract.currentVersion,
        authorship: PageCapabilityAuthorship = .authored,
        mode: LivedEncounterMode,
        encounterID: String,
        invitation: String = "",
        returnPrompt: String = "",
        acceptedProofModes: [PageCapabilityProofMode] = [],
        facets: [LivedWonderFacet] = [],
        earliestFollowUpHours: Int? = nil,
        sourceCapabilitySignature: String = ""
    ) {
        self.version = version
        self.authorship = authorship
        self.mode = mode
        self.encounterID = encounterID.trimmingCharacters(in: .whitespacesAndNewlines)
        self.invitation = invitation.trimmingCharacters(in: .whitespacesAndNewlines)
        self.returnPrompt = returnPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        self.acceptedProofModes = acceptedProofModes.reduce(into: []) { result, mode in
            if !result.contains(mode) { result.append(mode) }
        }.sorted { $0.rawValue < $1.rawValue }
        self.facets = facets.reduce(into: []) { result, facet in
            if !result.contains(facet) { result.append(facet) }
        }.sorted { $0.rawValue < $1.rawValue }
        self.earliestFollowUpHours = earliestFollowUpHours.map { max(1, $0) }
        self.sourceCapabilitySignature = sourceCapabilitySignature
    }

    var signature: String {
        let parts = [
            "v\(version)",
            authorship.rawValue,
            mode.rawValue,
            encounterID,
            invitation,
            returnPrompt,
            acceptedProofModes.map(\.rawValue).joined(separator: "."),
            facets.map(\.rawValue).joined(separator: "."),
            earliestFollowUpHours.map(String.init) ?? "",
            sourceCapabilitySignature
        ]
        return "lived-encounter-v\(version)-\(abs(parts.joined(separator: "|").stableHash))"
    }

    /// A contract can authorize a receipt; it cannot create one. Returned
    /// evidence must still satisfy one of the accepted modes.
    var mayMintLivedReceipt: Bool {
        (mode == .invitation || mode == .commission)
            && !encounterID.isEmpty
            && !invitation.isEmpty
            && acceptedProofModes.contains(where: { $0 != .response })
    }

    func acceptedEvidenceModes(
        readerInput: String,
        mediaAssets: [BookPageMediaAsset]
    ) -> [PageCapabilityProofMode] {
        guard mayMintLivedReceipt else { return [] }
        let hasReaderWords = readerInput
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty == false
        let hasPhotograph = mediaAssets.contains { asset in
            guard [.renderedImageFile, .photoLibraryAsset].contains(asset.kind) else {
                return false
            }
            return asset.metadata["proofPhoto"] == "true"
                || asset.metadata["uneditedPhoto"] == "true"
                || asset.metadata["cameraSeal"] == "true"
                || asset.metadata["pressedPhotograph"] == "true"
                || asset.metadata["proofImagePath"]?.nonEmpty != nil
        }
        let hasVoice = mediaAssets.contains {
            $0.kind == .audioFile
                && ($0.metadata["keptVoice"] == "true" || $0.metadata["proofVoice"] == "true")
        }
        var evidence: [PageCapabilityProofMode] = []

        // Words are reader attestation, not independent verification. They may
        // satisfy an observation/place/person return, but a mere in-Book
        // response is deliberately excluded from lived proof.
        if hasReaderWords {
            evidence += acceptedProofModes.filter {
                [.observation, .place, .person].contains($0)
            }
        }
        if hasPhotograph, acceptedProofModes.contains(.photograph) {
            evidence.append(.photograph)
        }
        if hasVoice, acceptedProofModes.contains(.voice) {
            evidence.append(.voice)
        }
        return evidence.reduce(into: []) { result, mode in
            if !result.contains(mode) { result.append(mode) }
        }.sorted { $0.rawValue < $1.rawValue }
    }

    func applying(to surface: SurfacePage) -> SurfacePage {
        // Sorted keys: the same contract must encode to the same string, or two
        // copies of one Page compare unequal and the desk thinks it changed.
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(self) else { return surface }
        return surface.withMetadata([
            Self.metadataKey: data.base64EncodedString(),
            "livedEncounterVersion": String(version),
            "livedEncounterSignature": signature,
            "livedEncounterAuthorship": authorship.rawValue,
            "livedEncounterMode": mode.rawValue,
            "livedEncounterID": encounterID,
            "livedEncounterProofModes": acceptedProofModes.map(\.rawValue).joined(separator: ","),
            "livedEncounterFacets": facets.map(\.rawValue).joined(separator: ",")
        ])
    }

    static func read(from surface: SurfacePage) -> LivedEncounterContract? {
        guard let encoded = surface.payload.metadata[metadataKey],
              let data = Data(base64Encoded: encoded),
              let contract = try? JSONDecoder().decode(LivedEncounterContract.self, from: data),
              contract.version == currentVersion else {
            return nil
        }
        return contract
    }

    static func inferred(for surface: SurfacePage) -> LivedEncounterContract {
        let capability = surface.pageCapabilities
        let mode: LivedEncounterMode
        if capability.reach == .insideBook {
            mode = .contained
        } else if surface.spendsCuratorActionBudget {
            mode = .commission
        } else if capability.asksReader || surface.isReaderFacingAsk {
            mode = .invitation
        } else {
            mode = .witness
        }

        let metadata = surface.payload.metadata
        let encounterID = [
            metadata["playfulMissionID"],
            metadata["wickerDareID"],
            metadata["runID"],
            metadata["academyActivityID"],
            metadata["academyActivity"],
            metadata["pactErrandID"],
            metadata["errandID"],
            metadata["faeBargainID"],
            metadata["bargainID"],
            metadata["bookWorkingID"],
            metadata["bookCampaignID"],
            metadata["electiveID"]
        ]
            .compactMap { $0?.nonEmpty }
            .first
            ?? "encounter-\(abs("\(surface.sourceID)|\(surface.curatorContentNoveltyKey)".stableHash))"
        let invitation = metadata["missionPrompt"]?.nonEmpty
            ?? metadata["mission"]?.nonEmpty
            ?? metadata["wickerDarePrompt"]?.nonEmpty
            ?? metadata["electiveAsk"]?.nonEmpty
            ?? metadata["academyActivityInvitation"]?.nonEmpty
            ?? metadata["terms"]?.nonEmpty
            ?? metadata["bookCampaignIntendedEffect"]?.nonEmpty
            ?? surface.payload.body.nonEmpty
            ?? surface.detail.nonEmpty
            ?? surface.prompt
        let returnPrompt = metadata["souvenirPrompt"]?.nonEmpty
            ?? metadata["placeholder"]?.nonEmpty
            ?? metadata["electivePractice"]?.nonEmpty
            ?? metadata["proofPrompt"]?.nonEmpty
            ?? (mode == .invitation || mode == .commission
                ? "Bring back one exact thing that actually happened."
                : "")
        let proofModes = mode == .invitation || mode == .commission
            ? capability.proofModes.filter { $0 != .response }
            : []
        let facets = inferredFacets(from: capability)
        let followUpHours: Int?
        switch mode {
        case .commission:
            followUpHours = 24
        case .invitation:
            followUpHours = facets.contains(.deliberateReturn) ? 72 : 48
        case .contained, .witness:
            followUpHours = nil
        }
        return LivedEncounterContract(
            authorship: .inferred,
            mode: mode,
            encounterID: encounterID,
            invitation: invitation,
            returnPrompt: returnPrompt,
            acceptedProofModes: proofModes,
            facets: facets,
            earliestFollowUpHours: followUpHours,
            sourceCapabilitySignature: capability.signature
        )
    }

    private static func inferredFacets(
        from capability: PageCapabilityContract
    ) -> [LivedWonderFacet] {
        var facets: [LivedWonderFacet] = []
        func include(_ facet: LivedWonderFacet, when condition: Bool) {
            if condition, !facets.contains(facet) { facets.append(facet) }
        }

        include(.exactAttention, when:
            capability.emotionalFunctions.contains(.notice)
                || capability.emotionalFunctions.contains(.wonder)
                || capability.proofModes.contains(.observation)
        )
        include(.worldOtherness, when:
            capability.emotionalFunctions.contains(.wonder)
                && capability.reach != .insideBook
        )
        include(.selfAuthorship, when:
            capability.emotionalFunctions.contains(.act)
                || capability.emotionalFunctions.contains(.play)
        )
        include(.personalLanguage, when:
            capability.emotionalFunctions.contains(.express)
                || capability.proofModes.contains(.response)
        )
        include(.livingConnection, when:
            capability.emotionalFunctions.contains(.connect)
                || capability.proofModes.contains(.person)
        )
        include(.deliberateReturn, when:
            capability.emotionalFunctions.contains(.remember)
        )

        if capability.supportedMovements.count < BookReenchantmentMovement.allCases.count {
            for movement in capability.supportedMovements {
                switch movement {
                case .freshSight: include(.exactAttention, when: true)
                case .livingWorld: include(.worldOtherness, when: true)
                case .scriptFreedom: include(.scriptFreedom, when: true)
                case .chosenDetour: include(.selfAuthorship, when: true)
                case .exactLanguage: include(.personalLanguage, when: true)
                case .humanOtherness: include(.livingConnection, when: true)
                case .livingContinuity: include(.deliberateReturn, when: true)
                case .shelter: break
                }
            }
        }
        return Array(facets.prefix(3))
    }
}

extension SurfacePage {
    var pageCapabilities: PageCapabilityContract {
        PageCapabilityContract.read(from: self) ?? PageCapabilityContract.inferred(for: self)
    }

    func withPageCapabilities(_ contract: PageCapabilityContract) -> SurfacePage {
        contract.applying(to: self)
    }

    var livedEncounterContract: LivedEncounterContract {
        LivedEncounterContract.read(from: self) ?? LivedEncounterContract.inferred(for: self)
    }

    func withLivedEncounterContract(_ contract: LivedEncounterContract) -> SurfacePage {
        contract.applying(to: self)
    }

    /// Stamps inferred legacy behavior as well as authored behavior onto the
    /// selected Page, making the exact decision inspectable in private receipts.
    func withResolvedPageCapabilities() -> SurfacePage {
        let capabilityResolved = pageCapabilities.applying(to: self)
        return capabilityResolved.livedEncounterContract.applying(to: capabilityResolved)
    }

    func withMetadata(_ additions: [String: String]) -> SurfacePage {
        var metadata = payload.metadata
        metadata.merge(additions) { _, new in new }
        return SurfacePage(
            id: id,
            type: type,
            sourceID: sourceID,
            intent: intent,
            renderStyle: renderStyle,
            score: score,
            reason: reason,
            prompt: prompt,
            detail: detail,
            payload: BookPagePayload(
                headline: payload.headline,
                body: payload.body,
                metadata: metadata
            )
        )
    }

    func withReaderLexiconLanguageLaw(_ lexicon: ReaderLexicon) -> SurfacePage {
        let section = lexicon.languageLawSection().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !section.isEmpty else { return self }
        var metadata = payload.metadata
        metadata["readerLexiconPromptSection"] = section
        metadata["readerLexiconRedefinedWords"] = lexicon.redefinedEntries
            .map(\.word)
            .uniqueLexiconWords()
            .joined(separator: ",")
        metadata["readerLexiconEatenWords"] = lexicon.eatenEntries
            .map(\.word)
            .uniqueLexiconWords()
            .joined(separator: ",")
        if let treaty = lexicon.treaty {
            metadata["readerLexiconTreaty"] = treaty.rawValue
        }
        return SurfacePage(
            id: id,
            type: type,
            sourceID: sourceID,
            intent: intent,
            renderStyle: renderStyle,
            score: score,
            reason: reason,
            prompt: prompt,
            detail: detail,
            payload: BookPagePayload(
                headline: payload.headline,
                body: payload.body,
                metadata: metadata
            )
        )
    }

    static func illuminatedPhotoSurface(
        draft: IlluminatedPhotoDraft,
        renderedURL: URL?,
        idSuffix: String
    ) -> SurfacePage? {
        let source = BookPageSourceRegistry.source(for: .illuminatedPhoto)
        var metadata: [String: String] = [
            "source": source.id,
            "sourceAssetName": draft.sourceAssetName,
            "assetLocalIdentifier": draft.assetLocalIdentifier,
            "template": draft.compositionPlan.templateId.rawValue,
            "assetPack": draft.compositionPlan.assetPackId,
            "status": draft.status.rawValue,
            "privacy": "private local draft",
            "fieldNote": draft.analysis.marginalia.fieldNote,
            "stampLabel": draft.analysis.marginalia.stampLabel,
            "observations": draft.analysis.marginalia.observationList.joined(separator: " | "),
            "closingLine": draft.analysis.marginalia.closingLine,
            "scene": draft.analysis.scene,
            "motifs": draft.analysis.motifs.joined(separator: ","),
            "mood": draft.analysis.mood,
            "souvenirs": draft.analysis.souvenirCandidates.joined(separator: " | ")
        ]
        if let creatures = draft.analysis.creatures {
            metadata[Bestiary.metadataKey] = Bestiary.encoded(creatures)
        }
        if let renderedURL {
            metadata["renderedPreviewPath"] = renderedURL.path
        }

        return SurfacePage(
            id: "\(source.id)-\(draft.assetLocalIdentifier.stableHash)-\(idSuffix)",
            type: .illuminatedPhoto,
            sourceID: source.id,
            intent: .resurface,
            renderStyle: .illuminatedPhoto,
            score: 96,
            reason: "Penny found a photo with some ink hiding on it!",
            prompt: "Found in the Margins",
            detail: "I spotted this in your camera roll and turned it into a page worth a look.",
            payload: BookPagePayload(
                headline: draft.analysis.marginalia.stampLabel,
                body: draft.analysis.marginalia.closingLine,
                metadata: metadata
            )
        )
    }
}

// MARK: - Hidden magic practice

private extension Array where Element == String {
    func uniqueLexiconWords() -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for word in self {
            let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            result.append(word)
        }
        return result
    }
}

struct CuratorContext: Equatable {
    var distress: DistressSignals
    var bleed: BleedTranslation
    var stepBack: StepBackEligibility

    static func make(for day: BookDay, recentDays: [BookDay]? = nil) -> CuratorContext {
        let distress = DistressSignals.evaluate(day: day)
        return CuratorContext(
            distress: distress,
            bleed: BleedTranslator.translate(distress: distress),
            stepBack: StepBackEligibility.evaluate(
                recentDays: recentDays ?? [day],
                distress: distress
            )
        )
    }
}

enum SurfaceCadence {
    static func slotID(for date: Date, hours: Int = 2, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        let slot = (components.hour ?? 0) / max(1, hours)
        return String(format: "%04d-%02d-%02d-s%02d", year, month, day, slot)
    }

    static func minuteSlotID(for date: Date, minutes: Int = 20, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        let hour = components.hour ?? 0
        let slot = ((components.minute ?? 0) / max(1, minutes)) * max(1, minutes)
        return String(format: "%04d-%02d-%02d-h%02d-m%02d", year, month, day, hour, slot)
    }
}

/// From 8pm, the desk's evening resolution. On a day with kept pages it
/// teases the threads tonight's Book of You braid has already caught; on an
/// unwritten day it resolves the evening from the Book's own shelf instead:
/// rereading earlier days by lamplight, never counting what the reader owes.
/// Either way the reader gets a sanctioned ending without the braid's reveal
/// moving and without the desk going quiet.
enum BraidEmber {
    struct Ember: Equatable {
        enum Kind: Equatable {
            /// Two or three kept threads: tonight's braid is teased.
            case braid
            /// One kept thread: still enough to bind.
            case singleThread
            /// Nothing kept: the Book spends the evening on its own shelves.
            case lamplight
        }

        var kind: Kind
        var line: String
        var undertone: String
    }

    static let braidUndertone = "The Book of You braids tonight."
    static let lamplightUndertone = "Nothing owed. I found my own trouble."

    static let singleThreadLines = [
        "Tonight\u{2019}s braid holds one thread: {thread}. Watch what I get out of it.",
        "One thread on the desk tonight, {thread}, and I intend to make a scene of it.",
        "Tonight\u{2019}s braid starts at {thread}. That's plenty. I've worked with less."
    ]

    /// Lamplight lines when one earlier day offers an echo.
    static let rereadLines = [
        "You lived it instead of writing it. Fine. I pulled {echo} down again and it still works.",
        "Nothing crossed the desk today, so I reread {echo}. Holds up. I checked twice.",
        "Today stayed unwritten. {echo} kept me busy, and it will be smug about that.",
        "Empty desk. I had {echo} out all evening and I'm not putting it back yet."
    ]

    /// Lamplight lines when two earlier days can be laid side by side.
    static let rhymeLines = [
        "Nothing today, so I went through my own shelves: {echoA} next to {echoB}. They rhyme. I did that on purpose.",
        "The desk stayed clear, so I shoved {echoA} up against {echoB}. Neighbors now. They'll cope.",
        "An unwritten day, so I went digging: {echoA} still glows, and {echoB} hasn't moved an inch, the stubborn thing.",
        "No ink today. I spent it stacking {echoA} beside {echoB} to see what they'd do. They did something."
    ]

    /// Lamplight lines when the archive has nothing to reread yet.
    static let hearthLines = [
        "You lived today instead of writing it. I spent it arguing with the index.",
        "An unwritten day. I filled mine reorganizing the shelf by smell.",
        "No ink today. I've been prying at a page that won't open. Still won't.",
        "Nothing on the desk. I got on with my evening. It was eventful."
    ]

    static func evening(
        for day: BookDay,
        previousDays: [BookDay] = [],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Ember? {
        guard calendar.component(.hour, from: now) >= 20 else { return nil }
        let threads = threadLabels(for: day)
        let seed = KeepMarginalia.seed(for: "ember:\(day.id)")
        switch threads.count {
        case 0:
            let echoes = eveningEchoes(before: day, previousDays: previousDays, now: now, calendar: calendar)
            let line: String
            switch echoes.count {
            case 0:
                line = hearthLines[Int(seed % UInt64(hearthLines.count))]
            case 1:
                line = rereadLines[Int((seed >> 8) % UInt64(rereadLines.count))]
                    .replacingOccurrences(of: "{echo}", with: echoes[0])
            default:
                line = rhymeLines[Int((seed >> 8) % UInt64(rhymeLines.count))]
                    .replacingOccurrences(of: "{echoA}", with: echoes[0])
                    .replacingOccurrences(of: "{echoB}", with: echoes[1])
            }
            return Ember(kind: .lamplight, line: line, undertone: lamplightUndertone)
        case 1:
            let line = singleThreadLines[Int((seed >> 8) % UInt64(singleThreadLines.count))]
                .replacingOccurrences(of: "{thread}", with: threads[0])
            return Ember(kind: .singleThread, line: line, undertone: braidUndertone)
        default:
            let countWord = threads.count == 2 ? "two" : "three"
            let joined = threads.count == 2
                ? "\(threads[0]) and \(threads[1])"
                : "\(threads[0]), \(threads[1]), and \(threads[2])"
            return Ember(
                kind: .braid,
                line: "Tonight\u{2019}s braid has caught \(countWord) threads: \(joined).",
                undertone: braidUndertone
            )
        }
    }

    /// Up to `limit` echo phrases from the most recent earlier days that kept
    /// anything, strongest label per day, deduped across days: "yesterday's
    /// harbor", "Tuesday's kettle", "the harbor from June 3".
    static func eveningEchoes(
        before day: BookDay,
        previousDays: [BookDay],
        now: Date,
        calendar: Calendar = .current,
        limit: Int = 2
    ) -> [String] {
        // Day IDs are "YYYY-MM-DD", so lexicographic order is chronological.
        let prior = previousDays
            .filter { $0.id < day.id }
            .sorted { $0.id > $1.id }
            .prefix(30)
        var phrases: [String] = []
        var bareSeen: Set<String> = []
        for pastDay in prior {
            guard let label = threadLabels(for: pastDay).first else { continue }
            let bare = bareLabel(label)
            guard !bare.isEmpty, !bareSeen.contains(bare) else { continue }
            bareSeen.insert(bare)
            phrases.append(echoPhrase(bare: bare, dayDate: pastDay.date, now: now, calendar: calendar))
            if phrases.count >= limit { break }
        }
        return phrases
    }

    /// "harbor" from "the harbor" / "a weather".
    static func bareLabel(_ label: String) -> String {
        for article in ["the ", "a ", "an "] where label.hasPrefix(article) {
            return String(label.dropFirst(article.count))
        }
        return label
    }

    static func echoPhrase(bare: String, dayDate: Date, now: Date, calendar: Calendar = .current) -> String {
        let daysApart = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: dayDate),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        if daysApart == 1 {
            return "yesterday\u{2019}s \(bare)"
        }
        if daysApart <= 6 {
            return "\(dayDate.formatted(.dateTime.weekday(.wide)))\u{2019}s \(bare)"
        }
        return "the \(bare) from \(dayDate.formatted(.dateTime.month(.wide).day()))"
    }

    /// The morning callback that pays off the evening ember: it names the exact
    /// same threads the ember promised, so the braid reveal reads as a kept
    /// promise instead of a scheduled delivery. Mirrors `evening(...)`'s three
    /// kept-thread cases; nil on an unwritten day, which had no promise to keep.
    static func keptPromiseLine(for day: BookDay) -> String? {
        let threads = threadLabels(for: day)
        switch threads.count {
        case 0:
            return nil
        case 1:
            return "Last night the braid held a single thread: \(threads[0]). Here is what it made of it."
        case 2:
            return "Last night the braid caught \(threads[0]) and \(threads[1]). Here is what it made of them."
        default:
            return "Last night the braid caught \(threads[0]), \(threads[1]), and \(threads[2]). Here is what it made of them."
        }
    }

    /// Up to three short labels for today's captured pages, strongest first.
    /// A page with prose is named by its most vivid word; a wordless log is
    /// named by its page type.
    static func threadLabels(for day: BookDay) -> [String] {
        threadLabels(for: day.capturedPages)
    }

    /// The same concrete-label selection over an arbitrary group of pages,
    /// used by the weekly Bindery so a promised thread can travel farther than
    /// a single evening.
    static func threadLabels(for pages: [BookPage]) -> [String] {
        let ranked = pages.sorted {
            let left = StorySpark.score($0.userInput.nonEmpty ?? $0.promptText)
            let right = StorySpark.score($1.userInput.nonEmpty ?? $1.promptText)
            if left == right { return $0.createdAt > $1.createdAt }
            return left > right
        }
        var labels: [String] = []
        for page in ranked {
            let text = page.userInput.trimmingCharacters(in: .whitespacesAndNewlines)
            let label: String
            if let word = KeepMarginalia.featuredWord(in: text) {
                label = "the \(word)"
            } else if !text.isEmpty {
                label = "the \(page.type.shortTitle.lowercased())"
            } else {
                label = "a \(page.type.shortTitle.lowercased())"
            }
            if !labels.contains(label) { labels.append(label) }
            if labels.count == 3 { break }
        }
        return labels
    }
}

/// A page that leaves gets a warm, deterministic closing line, and sometimes
/// leaves a permanent fragment behind in the Book's Pocket.
///
/// The fragment is never a reward for swiping: `AttentionKeepsakeGovernor`
/// earns it out of distinct acts of attention paid elsewhere, and dismissal
/// itself moves that gate not at all. What release decides is only *which*
/// Page pays — the Pocket keeps what the reader let go of, so the Book's other
/// hand holds something the Keep pile never will.
enum PartingWhisper {
    /// A recognizable fragment of the Page that left: its real title and words,
    /// plus any visual it carried. The Pocket keeps provenance rather than
    /// inventing a decorative object unrelated to the dismissed Page.
    struct Keepsake: Equatable {
        var object: String
        var glyph: String
        var title: String
        var excerpt: String
        var reason: String
        var mediaAssets: [BookPageMediaAsset]
    }

    struct Whisper: Equatable {
        enum Kind: Equatable {
            /// The common case: a small aside as the page slips away.
            case wink
            /// The rarer case: the page left a real object behind.
            case keepsake
        }

        var kind: Kind
        var line: String
        /// Present only for `.keepsake`: the object to press into the Pocket.
        var keepsake: Keepsake?
    }

    /// `{page}` is filled with the page's short title, matching the mundane
    /// dismissal line's "the <kind> page" phrasing.
    ///
    /// None of them names the Page's kind: "the you page" and "the office
    /// hours page" were what a type name made of the sentence.
    static let winkLines = [
        "Away it goes.",
        "I’ll put that one back.",
        "All right. Another page.",
        "That one can wait.",
        "Back into the stacks.",
        "I thought you might like it. On we go.",
        "Ow. All right.",
        "Let’s see what else is here."
    ]

    /// Said when the release itself pays out a fragment. `{page}` is the short
    /// title as above; `{object}` is what the Pocket took off the Page.
    static let keepsakeLines = [
        "That page can go. \u{201C}{object}\u{201D} stays. It's in my Pocket.",
        "Off it wanders. I picked \u{201C}{object}\u{201D} out of it first.",
        "Gone, and I'm not empty-handed. \u{201C}{object}\u{201D} is in my Pocket now.",
        "I let it go and kept \u{201C}{object}\u{201D} out of it.",
        "Away it goes. \u{201C}{object}\u{201D} fell out of it into my Pocket.",
        "You let it go. I caught \u{201C}{object}\u{201D} on the way past.",
        "It slipped off. \u{201C}{object}\u{201D} stayed in my hand.",
        "Out it comes, and \u{201C}{object}\u{201D} drops on the desk. Pocketed."
    ]

    /// Weighty narrative and transactional cards keep their own partings, so the
    /// whisper stays out of their way.
    static let excludedTypes: Set<BookPageType> = [
        .bookOfYou, .bookPocket, .faeBargain, .pactVerdict, .pactErrand, .pactDispatch, .welcome
    ]

    static func isEligible(_ surface: SurfacePage) -> Bool {
        if excludedTypes.contains(surface.type) { return false }
        if surface.payload.metadata["purchaseThankYou"] == "true" { return false }
        return true
    }

    static func closingLine(for surface: SurfacePage) -> String? {
        guard isEligible(surface) else { return nil }
        let lineIndex = Int(surface.id.stableHash.magnitude % UInt(winkLines.count))
        return winkLines[lineIndex]
    }

    /// The whole payout decision for a released Page, kept in the shared core
    /// so it can be pinned by tests rather than living inside `dismissSurface`.
    /// Attention earns the fragment; this only decides which departing Page it
    /// is torn from. A dismissal with nothing earned returns nil and the reader
    /// gets the ordinary wink.
    static func releaseKeepsake(
        for surface: SurfacePage,
        learning: ReaderLearningModel
    ) -> Keepsake? {
        guard isEligible(surface),
              AttentionKeepsakeGovernor.isEarned(in: learning) else { return nil }
        return keepsake(from: surface, evidence: "")
    }

    /// One index along from the wink so the same Page never spends both of its
    /// partings on the same sentence shape.
    static func keepsakeClosingLine(for surface: SurfacePage, keepsake: Keepsake) -> String {
        let lineIndex = Int((surface.id.stableHash.magnitude &+ 1) % UInt(keepsakeLines.count))
        return keepsakeLines[lineIndex]
            .replacingOccurrences(of: "{object}", with: clipped(keepsake.title, limit: 56))
    }

    static func keepsake(from surface: SurfacePage, evidence: String) -> Keepsake {
        let title = clean(surface.payload.headline).nonEmpty
            ?? clean(surface.prompt).nonEmpty
            ?? surface.type.title
        let excerptCandidates = [evidence, surface.payload.body, surface.detail, surface.reason, surface.prompt]
            .map(clean)
            .filter { !$0.isEmpty && $0.caseInsensitiveCompare(title) != .orderedSame }
        let excerpt = clipped(excerptCandidates.first ?? title, limit: 420)
        return Keepsake(
            object: title,
            glyph: surface.type.symbolName,
            title: title,
            excerpt: excerpt,
            reason: clean(surface.reason),
            mediaAssets: Array(surface.mediaAssets.prefix(3))
        )
    }

    private static func clean(_ value: String) -> String {
        value
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func clipped(_ value: String, limit: Int) -> String {
        guard value.count > limit else { return value }
        let prefix = value.prefix(limit)
        let end = prefix.lastIndex(of: " ") ?? prefix.endIndex
        return String(prefix[..<end]) + "\u{2026}"
    }
}

/// Decides *whether* the Pocket is owed a fragment. `PartingWhisper` decides
/// which Page pays it, and only a released one ever does.
enum AttentionKeepsakeGovernor {
    static let distinctActionsToEarn = 4

    /// Four different Pages must receive real attention since the last fragment.
    /// Opening, refreshing, and repeating the same Page never advance the gate,
    /// and neither does dismissal: swiping the desk clear earns nothing, so a
    /// reader can never farm the Pocket by cycling Pages away.
    static func isEarned(in learning: ReaderLearningModel) -> Bool {
        meaningfulSurfaceIDsSinceLastKeepsake(in: learning).count >= distinctActionsToEarn
    }

    private static func meaningfulSurfaceIDsSinceLastKeepsake(
        in learning: ReaderLearningModel
    ) -> Set<String> {
        let sinceLastKeepsake = learning.events.reversed().prefix {
            $0.action != .keepsakeEarned
        }
        return Set(sinceLastKeepsake.compactMap { event -> String? in
            switch event.action {
            case .acted, .kept, .loved, .followedThread:
                return event.surfaceID
            default:
                return nil
            }
        })
    }
}

/// One small thing a Page shed on its way out, kept for good in the Book's
/// Pocket. The reader's attention elsewhere earned it; this Page is the one
/// they let go of.
struct PocketKeepsake: Identifiable, Codable, Equatable {
    let id: String
    let dayID: String
    let pageType: BookPageType
    /// Legacy display label. New keepsakes use the dismissed Page's headline.
    let object: String
    /// SF Symbol name shown beside it in the Pocket.
    let glyph: String
    let foundAt: Date
    /// Rich provenance added after the Pocket began keeping Page fragments.
    /// These are optional so previously stored decorative keepsakes still decode.
    let sourceSurfaceID: String?
    let title: String?
    let excerpt: String?
    let reason: String?
    let mediaAssets: [BookPageMediaAsset]?

    init(
        id: String,
        dayID: String,
        pageType: BookPageType,
        object: String,
        glyph: String,
        foundAt: Date,
        sourceSurfaceID: String? = nil,
        title: String? = nil,
        excerpt: String? = nil,
        reason: String? = nil,
        mediaAssets: [BookPageMediaAsset]? = nil
    ) {
        self.id = id
        self.dayID = dayID
        self.pageType = pageType
        self.object = object
        self.glyph = glyph
        self.foundAt = foundAt
        self.sourceSurfaceID = sourceSurfaceID
        self.title = title
        self.excerpt = excerpt
        self.reason = reason
        self.mediaAssets = mediaAssets
    }

    var isRealPageFragment: Bool {
        sourceSurfaceID?.isEmpty == false && excerpt?.isEmpty == false
    }
}

/// Rich keepsakes ride through string-only surface metadata as base-64 JSON.
/// The legacy line format remains alongside it so old Pocket Pages still open.
enum PocketKeepsakeArchive {
    static let metadataKey = "pocketKeepsakes"

    static func encode(_ keepsakes: [PocketKeepsake]) -> String {
        guard let data = try? JSONEncoder().encode(keepsakes) else { return "" }
        return data.base64EncodedString()
    }

    static func decode(_ encoded: String) -> [PocketKeepsake] {
        guard let data = Data(base64Encoded: encoded),
              let keepsakes = try? JSONDecoder().decode([PocketKeepsake].self, from: data) else {
            return []
        }
        return keepsakes
    }
}

/// The Book's Pocket: an accumulating collection of keepsakes. Newest keepsakes
/// push out the oldest once it fills, so it stays a pocket, not an archive.
struct PocketLedger: Codable, Equatable {
    private(set) var keepsakes: [PocketKeepsake] = []

    static let capacity = 60

    mutating func press(_ keepsake: PocketKeepsake) {
        keepsakes.removeAll { $0.id == keepsake.id }
        keepsakes.append(keepsake)
        if keepsakes.count > Self.capacity {
            keepsakes.removeFirst(keepsakes.count - Self.capacity)
        }
    }

    /// Most recently found first: the order the Pocket shows.
    var newestFirst: [PocketKeepsake] {
        keepsakes.sorted { $0.foundAt > $1.foundAt }
    }

    var isEmpty: Bool { keepsakes.isEmpty }
    var count: Int { keepsakes.count }
}

struct DailyCheckInWindow: Equatable {
    var id: String
    var name: String
    var startMinute: Int
    var endMinute: Int
}

enum DailyCheckInCadence {
    static let windows: [DailyCheckInWindow] = [
        DailyCheckInWindow(id: "morning", name: "Morning Check-In", startMinute: 7 * 60, endMinute: 10 * 60 + 30),
        DailyCheckInWindow(id: "midday", name: "Midday Check-In", startMinute: 12 * 60, endMinute: 15 * 60 + 30),
        DailyCheckInWindow(id: "evening", name: "Evening Check-In", startMinute: 17 * 60 + 30, endMinute: 19 * 60 + 30)
    ]

    static func currentWindow(for date: Date = Date(), calendar: Calendar = .current) -> DailyCheckInWindow {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        return windows.first { minute >= $0.startMinute && minute < $0.endMinute }
            ?? windows.min { left, right in
                abs(minute - left.startMinute) < abs(minute - right.startMinute)
            }
            ?? windows[0]
    }

    static func activeWindow(for date: Date = Date(), calendar: Calendar = .current) -> DailyCheckInWindow? {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        return windows.first { minute >= $0.startMinute && minute < $0.endMinute }
    }

    /// Whether a moment falls inside a given window, by the clock rather than
    /// by any tag the page happens to carry. Pages kept outside the ordinary
    /// check-in path: the onboarding souvenir, an imported page, anything a
    /// future flow adds: are invisible to a tag test and would let the Book
    /// ask the same question twice in one window.
    static func window(_ window: DailyCheckInWindow, contains date: Date, calendar: Calendar = .current) -> Bool {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        return minute >= window.startMinute && minute < window.endMinute
    }
}

struct SurfaceDismissalLedger: Codable, Equatable {
    var dismissedAtByDay: [String: [String: Date]]

    init(dismissedAtByDay: [String: [String: Date]] = [:]) {
        self.dismissedAtByDay = dismissedAtByDay
    }

    mutating func dismiss(surfaceID: String, dayID: String, at date: Date) {
        var dayDismissals = dismissedAtByDay[dayID] ?? [:]
        dayDismissals[surfaceID] = date
        dismissedAtByDay[dayID] = dayDismissals
    }

    mutating func restore(surfaceID: String, dayID: String) {
        dismissedAtByDay[dayID]?[surfaceID] = nil
        if dismissedAtByDay[dayID]?.isEmpty == true {
            dismissedAtByDay[dayID] = nil
        }
    }

    func activeDismissedSurfaceIDs(for dayID: String, now: Date, ttl: TimeInterval) -> Set<String> {
        let cutoff = now.addingTimeInterval(-ttl)
        return Set((dismissedAtByDay[dayID] ?? [:]).compactMap { surfaceID, dismissedAt in
            dismissedAt > cutoff ? surfaceID : nil
        })
    }

    mutating func prune(now: Date, ttl: TimeInterval) {
        let cutoff = now.addingTimeInterval(-ttl)
        dismissedAtByDay = dismissedAtByDay.reduce(into: [:]) { result, entry in
            let activeDismissals = entry.value.filter { $0.value > cutoff }
            if !activeDismissals.isEmpty {
                result[entry.key] = activeDismissals
            }
        }
    }
}

enum ReaderAlivenessCurationContext {
    static func facets(inputs: BookSourceInputs, now: Date, calendar: Calendar = .current) -> Set<String> {
        facets(
            currentLocationLabel: inputs.currentLocationLabel,
            nearbyAnchor: inputs.nearbyAnchor,
            weather: inputs.weather,
            enchantedWeather: inputs.enchantedWeather,
            calendarEvents: inputs.calendarEvents,
            readerStatePulses: inputs.readerStatePulses,
            now: now,
            calendar: calendar
        )
    }

    /// The replacement chooser needs only the live facets below. Its old entry
    /// point forced Keep and Trash to assemble `BookSourceInputs`, including the
    /// complete archive, before an already-prepared bench candidate could move
    /// into the empty slot.
    static func facets(
        currentLocationLabel: String?,
        nearbyAnchor: AnchorProximity?,
        weather: WeatherSourceSignal?,
        enchantedWeather: EnchantedWeatherSignal?,
        calendarEvents: [CalendarEventSignal],
        readerStatePulses: ReaderStatePulseLedger,
        now: Date,
        calendar: Calendar = .current
    ) -> Set<String> {
        var facets: Set<String> = []
        let hour = calendar.component(.hour, from: now)
        let dayPart: String
        switch hour {
        case 5...11: dayPart = "morning"
        case 12...16: dayPart = "afternoon"
        case 17...20: dayPart = "evening"
        default: dayPart = "night"
        }
        facets.insert("time:\(dayPart)")
        if let place = currentLocationLabel?.nonEmpty {
            facets.insert("place:\(place.readerLearningNormalizedTag)")
        }
        if let anchor = nearbyAnchor?.anchor.id.nonEmpty {
            facets.insert("anchor:\(anchor.readerLearningNormalizedTag)")
        }
        let weatherText = [weather?.phrase, enchantedWeather?.summary]
            .compactMap { $0 }.joined(separator: " ").lowercased()
        let weatherTerms = ["rain", "storm", "snow", "wind", "fog", "mist", "cloud", "sun", "clear", "heat", "cold"]
        for term in weatherTerms where weatherText.contains(term) {
            facets.insert("weather:\(term)")
        }
        let activeEventCount = calendarEvents.lazy.filter {
            $0.startsAt <= now && ($0.endsAt ?? $0.startsAt.addingTimeInterval(3600)) >= now
        }.count
        facets.insert("day-load:\(activeEventCount == 0 ? "open" : (activeEventCount >= 3 ? "crowded" : "held"))")
        let readerState = readerStatePulses.currentState(now: now)
        if let value = readerState.aliveness {
            facets.insert("state:aliveness:\(stateBand(value))")
        }
        if let value = readerState.wonder {
            facets.insert("state:wonder:\(stateBand(value))")
        }
        if let value = readerState.hiddenMagic {
            facets.insert("state:hidden-magic:\(stateBand(value))")
        }
        if let value = readerState.capacity {
            facets.insert("state:capacity:\(capacityBand(value))")
        }
        return facets
    }

    private static func stateBand(_ score: Int) -> String {
        switch score {
        case ...3: return "closed"
        case 4...5: return "flicker"
        case 6...7: return "open"
        default: return "vivid"
        }
    }

    private static func capacityBand(_ score: Int) -> String {
        switch score {
        case ...3: return "little"
        case 4...7: return "some"
        default: return "wide"
        }
    }

    static func addingSurfaceFacets(_ base: Set<String>, page: SurfacePage) -> Set<String> {
        var facets = base
        for tag in page.readerLearningTags where
            tag.hasPrefix("person:") || tag.hasPrefix("entity:") || tag.hasPrefix("sender:") {
            facets.insert(tag)
        }
        return facets
    }

    /// A non-reversible bucket for causal comparison. The raw place, weather,
    /// and company facets stay in the local aliveness portrait; opportunity
    /// receipts need only know that two selection moments were comparable.
    static func contextKey(_ facets: Set<String>) -> String {
        let seed = facets.sorted().joined(separator: "|")
        return "ctx-\(abs(seed.stableHash))"
    }
}

// MARK: - Live opportunity interrupts

/// A material change in the reader's present context that can make one exact
/// Page unusually timely. These are private policy terms, never reader labels.
enum BookLiveOpportunityKind: String, Codable, Equatable, CaseIterable {
    case shelterNeeded
    case nearbyAnchorArrived
    case weatherTurned
    case placeOpened
    case calendarWindowOpened
    case capacityOpened
}

enum BookLiveOpportunityCapacityBand: String, Codable, Equatable {
    case unknown
    case little
    case some
    case wide

    init(_ value: Int?) {
        guard let value else { self = .unknown; return }
        switch value {
        case ...3: self = .little
        case 4...7: self = .some
        default: self = .wide
        }
    }
}

/// A bounded, local snapshot of only the facts needed to tell whether an old
/// prepared score has missed a newly opened door. It contains no coordinates,
/// calendar titles, reader prose, or raw state-poll answers.
struct BookLiveOpportunityContext: Codable, Equatable {
    var contextKey: String
    var capturedAt: Date
    var nearbyAnchorID: String?
    var hasNearbyPlaces: Bool
    var placeContext: String?
    var salientWeatherTags: [String]
    var calendarIsOccupied: Bool
    var minutesToNextCalendarEvent: Int?
    var capacityBand: BookLiveOpportunityCapacityBand
    var distressActive: Bool

    static func capture(
        inputs: BookSourceInputs,
        distressActive: Bool,
        now: Date,
        calendar: Calendar = .current
    ) -> BookLiveOpportunityContext {
        let facets = ReaderAlivenessCurationContext.facets(
            inputs: inputs,
            now: now,
            calendar: calendar
        )
        let weatherTerms: Set<String> = [
            "storm", "rain", "snow", "fog", "wind", "cloud", "bright",
            "hot", "cold"
        ]
        let weatherTags = Set(RadioPageContext.weatherTags(
            weather: inputs.weather,
            enchanted: inputs.enchantedWeather
        ).map(\.readerLearningNormalizedTag))
        let salient = weatherTerms.filter { term in
            weatherTags.contains(term) || weatherTags.contains("weather:\(term)")
        }.sorted()
        let activeEvents = inputs.calendarEvents.filter { event in
            let end = event.endsAt ?? event.startsAt.addingTimeInterval(3600)
            return !event.isAllDay && event.startsAt <= now && end >= now
        }
        let nextEventMinutes = inputs.calendarEvents
            .filter { !$0.isAllDay && $0.startsAt > now }
            .map { Int($0.startsAt.timeIntervalSince(now) / 60) }
            .min()
        return BookLiveOpportunityContext(
            contextKey: ReaderAlivenessCurationContext.contextKey(facets),
            capturedAt: now,
            nearbyAnchorID: inputs.nearbyAnchor?.anchor.id.nonEmpty,
            hasNearbyPlaces: !inputs.nearbyPlaces.isEmpty,
            placeContext: inputs.currentPlaceContext?.rawValue,
            salientWeatherTags: salient,
            calendarIsOccupied: !activeEvents.isEmpty,
            minutesToNextCalendarEvent: nextEventMinutes,
            capacityBand: BookLiveOpportunityCapacityBand(
                inputs.readerStatePulses.currentState(now: now).capacity
            ),
            distressActive: distressActive
        )
    }
}

/// The Director's short-lived nomination of one exact Page. Nomination is not
/// success, evidence, or a notification entitlement; it only says this Page is
/// the best honest use of a context hinge that may soon close.
struct BookLiveOpportunityDirective: Codable, Equatable {
    var kind: BookLiveOpportunityKind
    var signature: String
    var targetSurfaceID: String
    var targetSourceID: String
    var targetType: BookPageType
    var targetContentKey: String
    var movement: BookReenchantmentMovement
    var priority: Int
    var reason: String
    var createdAt: Date
    var expiresAt: Date

    func matches(_ page: SurfacePage) -> Bool {
        page.id == targetSurfaceID
            || (page.sourceID == targetSourceID
                && page.type == targetType
                && page.curatorContentNoveltyKey == targetContentKey)
    }
}

/// Pure, deterministic policy for the rare moment when the world should be
/// allowed to amend a still-active score. It requires an actual transition,
/// an eligible authored Page whose capabilities match that transition, and a
/// stronger hinge than any live opportunity already conducting the session.
enum BookLiveOpportunityPlanner {
    private struct Trigger {
        var kind: BookLiveOpportunityKind
        var priority: Int
        var lifetime: TimeInterval
    }

    static func directive(
        from origin: BookLiveOpportunityContext,
        to current: BookLiveOpportunityContext,
        activeIntention: BookSessionIntention,
        candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        readerAliveness: ReaderAlivenessModel,
        now: Date
    ) -> BookLiveOpportunityDirective? {
        guard activeIntention.ambition != .revelation,
              activeIntention.ambition != .intervention
                || activeIntention.liveOpportunity != nil else { return nil }

        let triggers = detectedTriggers(from: origin, to: current)
            .sorted { left, right in
                if left.priority != right.priority { return left.priority > right.priority }
                return left.kind.rawValue < right.kind.rawValue
            }
        guard !triggers.isEmpty else { return nil }

        let eligibleIDs = Set(BookCurator.candidateTrace(
            from: candidates,
            preferences: preferences,
            mood: mood,
            now: now
        ).filter { $0.rejection == nil }.map(\.surfaceID))

        for trigger in triggers {
            if let existing = activeIntention.liveOpportunity,
               now < existing.expiresAt,
               existing.priority >= trigger.priority {
                continue
            }
            let fitting = candidates.filter { page in
                eligibleIDs.contains(page.id)
                    && !page.isDeskMilestone
                    && page.payload.metadata["firstRunStep"] == nil
                    && matches(trigger.kind, page: page, current: current)
                    && (!page.spendsHighPressureCausalBudget
                        || readerAliveness.allowsHighPressureCausalAttempt(now: now))
            }
            guard let page = fitting.max(by: { left, right in
                let leftScore = score(left, for: trigger, preferences: preferences)
                let rightScore = score(right, for: trigger, preferences: preferences)
                if leftScore != rightScore { return leftScore < rightScore }
                return left.id > right.id
            }) else { continue }

            let movement = preferredMovement(for: trigger.kind, page: page)
            let signatureSeed = [
                current.contextKey,
                trigger.kind.rawValue,
                page.sourceID,
                page.curatorContentNoveltyKey
            ].joined(separator: "|")
            return BookLiveOpportunityDirective(
                kind: trigger.kind,
                signature: "live-opportunity-\(abs(signatureSeed.stableHash))",
                targetSurfaceID: page.id,
                targetSourceID: page.sourceID,
                targetType: page.type,
                targetContentKey: page.curatorContentNoveltyKey,
                movement: movement,
                priority: trigger.priority,
                reason: reason(for: trigger.kind),
                createdAt: now,
                expiresAt: now.addingTimeInterval(trigger.lifetime)
            )
        }
        return nil
    }

    private static func detectedTriggers(
        from origin: BookLiveOpportunityContext,
        to current: BookLiveOpportunityContext
    ) -> [Trigger] {
        var triggers: [Trigger] = []
        let capacityFellLow = origin.capacityBand != .little && current.capacityBand == .little
        if capacityFellLow {
            triggers.append(Trigger(kind: .shelterNeeded, priority: 130, lifetime: 30 * 60))
        }
        if let anchorID = current.nearbyAnchorID,
           anchorID != origin.nearbyAnchorID {
            triggers.append(Trigger(kind: .nearbyAnchorArrived, priority: 120, lifetime: 45 * 60))
        }
        let oldWeather = Set(origin.salientWeatherTags)
        let newWeather = Set(current.salientWeatherTags)
        if !newWeather.subtracting(oldWeather).isEmpty {
            triggers.append(Trigger(kind: .weatherTurned, priority: 95, lifetime: 75 * 60))
        }
        if (!origin.hasNearbyPlaces && current.hasNearbyPlaces)
            || (current.placeContext != nil && current.placeContext != origin.placeContext) {
            triggers.append(Trigger(kind: .placeOpened, priority: 90, lifetime: 90 * 60))
        }
        let originWasClosed = origin.calendarIsOccupied
            || (origin.minutesToNextCalendarEvent.map { $0 <= 20 } ?? false)
        let currentIsOpen = !current.calendarIsOccupied
            && (current.minutesToNextCalendarEvent.map { $0 >= 35 } ?? true)
        if originWasClosed && currentIsOpen {
            triggers.append(Trigger(kind: .calendarWindowOpened, priority: 88, lifetime: 90 * 60))
        }
        if origin.capacityBand == .little && current.capacityBand == .wide {
            triggers.append(Trigger(kind: .capacityOpened, priority: 82, lifetime: 2 * 3600))
        }
        return triggers
    }

    private static func matches(
        _ kind: BookLiveOpportunityKind,
        page: SurfacePage,
        current: BookLiveOpportunityContext
    ) -> Bool {
        let capability = page.pageCapabilities
        switch kind {
        case .shelterNeeded:
            return capability.emotionalFunctions.contains(.soothe)
                && capability.effort != .involved
                && capability.pressureCost <= 0.24
        case .nearbyAnchorArrived:
            return page.type == .anchor || capability.requirements.contains(.nearbyAnchor)
        case .weatherTurned:
            let pageTags = Set(page.readerLearningTags)
            let weatherMatches = current.salientWeatherTags.contains { term in
                pageTags.contains(term) || pageTags.contains("weather:\(term)")
            }
            return page.type == .weather
                || page.type == .todaysSky
                || capability.requirements.contains(.weatherContext)
                || weatherMatches
        case .placeOpened:
            return capability.requirements.contains(.nearbyPlace)
                || capability.requirements.contains(.nearbyAnchor)
                || capability.reach == .nearbyWorld
        case .calendarWindowOpened:
            let available = current.minutesToNextCalendarEvent ?? 120
            return (capability.reach == .plannedWorld || capability.effort == .involved)
                && capability.estimatedMinutes + 10 < available
        case .capacityOpened:
            return capability.effort == .involved || capability.reach == .plannedWorld
        }
    }

    private static func score(
        _ page: SurfacePage,
        for trigger: Trigger,
        preferences: CuratorSurfacePreferences
    ) -> Double {
        let capability = page.pageCapabilities
        var value = Double(trigger.priority * 10 + page.score)
        if capability.authorship == .authored { value += 35 }
        if capability.proofModes.isEmpty == false { value += 12 }
        value += preferences.beliefSelectionMultiplier(for: page) * 20
        value -= capability.pressureCost * 24
        value -= Double(max(0, capability.estimatedMinutes - 10)) * 0.35
        return value
    }

    private static func preferredMovement(
        for kind: BookLiveOpportunityKind,
        page: SurfacePage
    ) -> BookReenchantmentMovement {
        let preferred: [BookReenchantmentMovement]
        switch kind {
        case .shelterNeeded: preferred = [.shelter, .freshSight]
        case .nearbyAnchorArrived, .weatherTurned, .placeOpened:
            preferred = [.livingWorld, .freshSight, .chosenDetour]
        case .calendarWindowOpened, .capacityOpened:
            preferred = [.chosenDetour, .scriptFreedom, .livingWorld]
        }
        return preferred.first(where: { page.pageCapabilities.supportedMovements.contains($0) })
            ?? page.pageCapabilities.supportedMovements.first
            ?? preferred[0]
    }

    private static func reason(for kind: BookLiveOpportunityKind) -> String {
        switch kind {
        case .shelterNeeded:
            return "The reader's available capacity changed enough that the old score should yield to one gentler Page."
        case .nearbyAnchorArrived:
            return "A live Outer Stacks Anchor entered reach while the earlier score was still conducting."
        case .weatherTurned:
            return "The weather acquired a timely, perceivable feature the earlier score couldn't have used."
        case .placeOpened:
            return "The reader arrived in a place with a newly usable nearby-world possibility."
        case .calendarWindowOpened:
            return "A real opening appeared in the day and can hold one finite undertaking."
        case .capacityOpened:
            return "The reader now has enough stated capacity for a larger possibility that was previously ill-timed."
        }
    }
}

enum BookSessionDirector {
    private struct MovementCandidate {
        var movement: BookReenchantmentMovement
        var support: Int
        var evidencePageIDs: [String]
        var reason: String
    }

    static func intention(
        for day: BookDay,
        inputs: BookSourceInputs,
        candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        distressActive: Bool,
        now: Date
    ) -> BookSessionIntention {
        let sessionSeed = "\(day.id)|\(Int(now.timeIntervalSince1970 / (4 * 3600)))"
        let liveContext = BookLiveOpportunityContext.capture(
            inputs: inputs,
            distressActive: distressActive,
            now: now
        )
        let liveMood = CuratorMood.make(
            inputs: inputs,
            distressActive: distressActive,
            now: now
        )
        func isSleeping(_ intention: BookSessionIntention) -> Bool {
            preferences.dismissedSurfaceIDs.contains(intention.restKey)
        }
        if let active = inputs.activeBookSessionIntention,
           active.isActive(on: day.id, now: now),
           !isSleeping(active) {
            if let origin = active.originContext,
               let directive = BookLiveOpportunityPlanner.directive(
                   from: origin,
                   to: liveContext,
                   activeIntention: active,
                   candidates: candidates,
                   preferences: preferences,
                   mood: liveMood,
                   readerAliveness: inputs.readerAliveness,
                   now: now
               ) {
                return make(
                    movement: directive.movement,
                    ambition: directive.kind == .shelterNeeded ? .glint : .intervention,
                    evidencePageIDs: [],
                    reason: directive.reason,
                    dayID: day.id,
                    seed: sessionSeed + "|" + directive.signature,
                    now: now,
                    originContext: liveContext,
                    liveOpportunity: directive,
                    expiresAtOverride: directive.expiresAt
                )
            }
            return active
        }

        if let campaign = inputs.bookInterior.longGame?.currentCampaign,
           campaign.mayClaimDeskSlot {
            let campaignIntention = make(
                movement: BookReenchantmentMovement(capacity: campaign.capacity),
                ambition: campaign.beat == .return ? .return : .intervention,
                evidencePageIDs: Array(Set(campaign.edgeEvidencePageIDs + campaign.outcomeEvidencePageIDs)).sorted(),
                reason: "A finite Long Game campaign has one evidence-backed real-world effect in progress.",
                dayID: day.id,
                seed: sessionSeed + "|" + campaign.id,
                now: now,
                originContext: liveContext
            )
            if !isSleeping(campaignIntention) { return campaignIntention }
        }

        if candidates.contains(where: { $0.payload.metadata["magicMoment"] == "true" }) {
            let evidenceIDs = candidates
                .filter { $0.payload.metadata["magicMoment"] == "true" }
                .flatMap { ($0.payload.metadata["bookActEvidencePageIDs"] ?? "").split(separator: ",").map(String.init) }
            let revealIntention = make(
                movement: .livingContinuity,
                ambition: .revelation,
                evidencePageIDs: Array(Set(evidenceIDs)).sorted(),
                reason: "Meaningful attention earned an evidence-backed reveal.",
                dayID: day.id,
                seed: sessionSeed + "|earned-reveal",
                now: now,
                originContext: liveContext
            )
            if !isSleeping(revealIntention) { return revealIntention }
        }

        let recentPages = (inputs.days + [day])
            .flatMap(\.pages)
            .sorted { $0.createdAt > $1.createdAt }
        let recentAuthored = recentPages.filter(\.hasReaderContribution)
        var movements: [MovementCandidate] = [
            MovementCandidate(
                movement: .freshSight,
                support: 16 + (inputs.weather == nil ? 0 : 5) + (inputs.nearbyAnchor == nil ? 0 : 4),
                evidencePageIDs: recentAuthored.prefix(1).map(\.id),
                reason: "The present day contains something concrete the reader can meet with fresh attention."
            ),
            MovementCandidate(
                movement: .livingWorld,
                support: 8 + (inputs.weather == nil ? 0 : 8) + (inputs.currentLocationLabel == nil ? 0 : 7)
                    + (inputs.nearbyPlaces.isEmpty ? 0 : 5),
                evidencePageIDs: recentPages.filter { [.weather, .location, .todaysSky, .anchor].contains($0.type) }.prefix(3).map(\.id),
                reason: "Place, weather, or nearby nonhuman business can become more than backdrop."
            ),
            MovementCandidate(
                movement: .scriptFreedom,
                support: 8 + min(8, inputs.selfFacts.count),
                evidencePageIDs: recentAuthored.prefix(2).map(\.id),
                reason: "The reader has supplied enough authorship for one ordinary rule to become less inevitable."
            ),
            MovementCandidate(
                movement: .chosenDetour,
                support: 9 + (livingEdgeCount(in: recentAuthored) * 5),
                evidencePageIDs: livingEdgeIDs(in: recentAuthored),
                reason: "A reader-authored desire or an open part of the day can support one chosen detour."
            ),
            MovementCandidate(
                movement: .exactLanguage,
                // Measured on the reader's own writing, not on `userInput`,
                // which on a prepared Page holds the Book's prose. A page kept
                // with only a photograph on it has a reader contribution and no
                // words, and was counting toward "the reader's own words".
                support: 7 + min(14, recentAuthored.filter { $0.readerAuthoredTextForAnalysis != nil }.count * 2),
                evidencePageIDs: recentAuthored.filter { $0.readerAuthoredTextForAnalysis != nil }.prefix(3).map(\.id),
                reason: "The reader's own words can make one blurred experience more exact."
            ),
            MovementCandidate(
                movement: .humanOtherness,
                support: 5 + min(15, inputs.people.threads.count * 4) + min(6, inputs.customCastMembers.count),
                evidencePageIDs: recentPages.filter { $0.tags.contains(where: { $0.hasPrefix("person:") || $0.hasPrefix("entity:") }) }.prefix(3).map(\.id),
                reason: "A person inside me can be met as another world rather than a familiar role."
            ),
            MovementCandidate(
                movement: .livingContinuity,
                support: 4 + min(18, inputs.resurfacingCandidates.count * 3) + min(8, inputs.continuity.signals.count),
                evidencePageIDs: Array(inputs.resurfacingCandidates.prefix(3).map(\.id)),
                reason: "Earlier life has enough surviving evidence to acquire a second life in the present."
            )
        ]

        // A pulse changes the remedy, never the eligibility of a movement.
        // Low capacity asks for shelter and small attention; a vivid day can
        // carry a larger detour. The learned outcome model still gets the
        // final weighted vote below.
        let readerState = inputs.readerStatePulses.currentState(now: now)
        func addSupport(_ amount: Int, to movement: BookReenchantmentMovement) {
            guard let index = movements.firstIndex(where: { $0.movement == movement }) else { return }
            movements[index].support += amount
        }
        if let capacity = readerState.capacity {
            if capacity <= 3 {
                addSupport(10, to: .freshSight)
                addSupport(-7, to: .chosenDetour)
                addSupport(-5, to: .humanOtherness)
            } else if capacity >= 8 {
                addSupport(7, to: .chosenDetour)
                addSupport(4, to: .humanOtherness)
            }
        }
        if let wonder = readerState.wonder, wonder <= 3 {
            addSupport(9, to: .freshSight)
            addSupport(7, to: .livingWorld)
        }
        if let aliveness = readerState.aliveness {
            if aliveness <= 3 {
                addSupport(6, to: .freshSight)
                addSupport(5, to: .livingWorld)
            } else if aliveness >= 8 {
                addSupport(5, to: .chosenDetour)
                addSupport(4, to: .humanOtherness)
            }
        }

        if let longGame = inputs.bookInterior.longGame,
           let hypothesis = longGame.hypotheses.first {
            let movement = BookReenchantmentMovement(capacity: hypothesis.capacity)
            if let index = movements.firstIndex(where: { $0.movement == movement }) {
                let hypothesisPageIDs = longGame.evidence
                    .filter { hypothesis.evidenceIDs.contains($0.id) }
                    .flatMap(\.evidencePageIDs)
                movements[index].support += 20
                movements[index].evidencePageIDs.append(contentsOf: hypothesisPageIDs)
                movements[index].reason = "My current cautious hypothesis and the present life point toward the same capacity."
            }
        }

        movements = movements.filter { movement in
            let seed = sessionSeed + "|" + movement.movement.rawValue
            let intentionID = BookSessionIntention.sessionID(
                dayID: day.id,
                movement: movement.movement,
                seed: seed
            )
            return !preferences.dismissedSurfaceIDs.contains(
                BookSessionIntention.restKey(for: intentionID)
            ) && candidates.contains {
                BookSessionComposer.intentionFit(for: $0, movement: movement.movement) > 0
            }
        }
        let movementContextKey = ReaderAlivenessCurationContext.contextKey(
            ReaderAlivenessCurationContext.facets(inputs: inputs, now: now)
        )
        let chosen = weightedMovement(
            movements,
            candidates: candidates,
            preferences: preferences,
            aliveness: inputs.readerAliveness,
            now: now,
            contextKey: movementContextKey,
            seed: sessionSeed
        ) ?? movements.first ?? MovementCandidate(
            movement: .shelter,
            support: 1,
            evidencePageIDs: [],
            reason: "Every active experiment is resting, so I offer undirected shelter instead."
        )
        let evidenceIDs = Array(Set(chosen.evidencePageIDs)).sorted()
        let ambition: BookSessionAmbition = chosen.movement == .livingContinuity && !evidenceIDs.isEmpty
            ? .return
            : (evidenceIDs.count >= 2 ? .connection : .glint)
        let causalMovementReceipt = causalMovementReceipt(
            chosen: chosen,
            among: movements,
            candidates: candidates,
            preferences: preferences,
            aliveness: inputs.readerAliveness,
            contextKey: movementContextKey,
            sessionID: BookSessionIntention.sessionID(
                dayID: day.id,
                movement: chosen.movement,
                seed: sessionSeed + "|" + chosen.movement.rawValue
            ),
            now: now
        )
        return make(
            movement: chosen.movement,
            ambition: ambition,
            evidencePageIDs: evidenceIDs,
            reason: chosen.reason,
            dayID: day.id,
            seed: sessionSeed + "|" + chosen.movement.rawValue,
            now: now,
            causalMovementReceipt: causalMovementReceipt,
            originContext: liveContext
        )
    }

    private static func make(
        movement: BookReenchantmentMovement,
        ambition: BookSessionAmbition,
        evidencePageIDs: [String],
        reason: String,
        dayID: String,
        seed: String,
        now: Date,
        causalMovementReceipt: CausalMovementReceipt? = nil,
        originContext: BookLiveOpportunityContext? = nil,
        liveOpportunity: BookLiveOpportunityDirective? = nil,
        expiresAtOverride: Date? = nil
    ) -> BookSessionIntention {
        let calendar = Calendar.current
        let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
            ?? now.addingTimeInterval(6 * 3600)
        let expiresAt = min(
            min(now.addingTimeInterval(6 * 3600), nextDay),
            expiresAtOverride ?? .distantFuture
        )
        return BookSessionIntention(
            id: BookSessionIntention.sessionID(dayID: dayID, movement: movement, seed: seed),
            dayID: dayID,
            movement: movement,
            ambition: ambition,
            evidencePageIDs: evidencePageIDs,
            evidenceReason: reason,
            createdAt: now,
            expiresAt: expiresAt,
            seed: seed,
            causalMovementReceipt: causalMovementReceipt,
            originContext: originContext,
            liveOpportunity: liveOpportunity
        )
    }

    private static func weightedMovement(
        _ movements: [MovementCandidate],
        candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        aliveness: ReaderAlivenessModel,
        now: Date,
        contextKey: String,
        seed: String
    ) -> MovementCandidate? {
        movements.min { left, right in
            movementRace(
                left,
                candidates: candidates,
                preferences: preferences,
                aliveness: aliveness,
                now: now,
                contextKey: contextKey,
                seed: seed
            ) < movementRace(
                right,
                candidates: candidates,
                preferences: preferences,
                aliveness: aliveness,
                now: now,
                contextKey: contextKey,
                seed: seed
            )
        }
    }

    private static func movementRace(
        _ candidate: MovementCandidate,
        candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        aliveness: ReaderAlivenessModel,
        now: Date,
        contextKey: String,
        seed: String
    ) -> Double {
        let weight = movementWeight(
            candidate,
            candidates: candidates,
            preferences: preferences,
            aliveness: aliveness,
            now: now,
            contextKey: contextKey
        )
        return weightedRace(seed: "\(seed)|movement|\(candidate.movement.rawValue)", weight: weight)
    }

    private static func movementWeight(
        _ candidate: MovementCandidate,
        candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        aliveness: ReaderAlivenessModel,
        now: Date,
        contextKey: String
    ) -> Double {
        let relevant = candidates.filter {
            BookSessionComposer.intentionFit(for: $0, movement: candidate.movement) > 0
        }
        let belief = relevant.map { preferences.beliefSelectionMultiplier(for: $0) }.max() ?? 0.35
        let exploration = aliveness.movementExplorationMultiplier(candidate.movement, now: now)
        let causal = aliveness.causalMovementUpliftMultiplier(
            movement: candidate.movement,
            contextKey: contextKey,
            now: now
        )
        return max(0.1, Double(max(1, candidate.support)) * belief * exploration * causal)
    }

    private static func causalMovementReceipt(
        chosen: MovementCandidate,
        among movements: [MovementCandidate],
        candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        aliveness: ReaderAlivenessModel,
        contextKey: String,
        sessionID: String,
        now: Date
    ) -> CausalMovementReceipt? {
        guard movements.count >= 2 else { return nil }
        let weighted = movements.map { movement in
            CausalMovementCandidate(
                movement: movement.movement,
                weight: movementWeight(
                    movement,
                    candidates: candidates,
                    preferences: preferences,
                    aliveness: aliveness,
                    now: now,
                    contextKey: contextKey
                )
            )
        }
        guard let selected = weighted.first(where: { $0.movement == chosen.movement }) else { return nil }
        let total = weighted.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        let idSeed = "\(sessionID)|movement|\(contextKey)"
        return CausalMovementReceipt(
            id: "causal-movement-\(abs(idSeed.stableHash))",
            policyVersion: CausalMovementReceipt.currentPolicyVersion,
            sessionID: sessionID,
            chosenMovement: chosen.movement,
            contextKey: contextKey,
            propensity: max(0.000_001, min(1, selected.weight / total)),
            candidates: weighted,
            selectedAt: now
        )
    }

    private static func livingEdgeCount(in pages: [BookPage]) -> Int {
        livingEdgeIDs(in: pages).count
    }

    private static func livingEdgeIDs(in pages: [BookPage]) -> [String] {
        let markers = ["i want", "i wish", "i keep meaning", "someday", "my dream", "i'd love", "i miss"]
        return pages.filter { page in
            let text = [page.userInput, page.playerReply].joined(separator: " ").lowercased()
            return markers.contains(where: text.contains)
        }.prefix(3).map(\.id)
    }

    fileprivate static func weightedRace(seed: String, weight: Double) -> Double {
        let scrambled = abs(seed.stableHash.stableScramble % 1_000_000)
        let unit = Double(scrambled + 1) / 1_000_001.0
        return -log(unit) / max(0.0001, weight)
    }
}

enum BookSessionComposer {
    static func intentionFit(for page: SurfacePage, movement: BookReenchantmentMovement) -> Int {
        let preferred: Set<BookPageType>
        switch movement {
        case .freshSight:
            preferred = [.plainPage, .souvenir, .wonderCompass, .weather, .body, .mood, .enchantment, .quip, .quotes]
        case .livingWorld:
            preferred = [.wonderCompass, .location, .todaysSky, .weather, .anchor, .bookNotices, .enchantment, .lore]
        case .scriptFreedom:
            preferred = [.wordNegotiation, .affirmations, .faeBargain, .bookNotices, .wonderCompass, .narrativeOS]
        case .chosenDetour:
            preferred = [.wonderCompass, .elective, .narrativeOS, .enchantment, .plainPage, .bookJump]
        case .exactLanguage:
            preferred = [.wordNegotiation, .diary, .souvenir, .quotes, .bookNotices, .plainPage]
        case .humanOtherness:
            preferred = [.letter, .note, .elective, .bookConnections, .gossip, .castBond, .bookFae]
        case .livingContinuity:
            preferred = [.bookRemembered, .bookConnections, .bookOfYou, .bookPocket, .bindery, .bookNotices]
        case .shelter:
            preferred = [.rest, .body, .weather, .plainPage, .mood, .quotes, .radio]
        }
        var value = preferred.contains(page.type) ? 18 : 0
        if movement == .livingContinuity, [.resurface, .braid, .reflect].contains(page.intent) { value += 8 }
        if movement == .shelter, page.intent == .rest { value += 12 }
        if [.freshSight, .livingWorld, .chosenDetour].contains(movement), page.type.deskLane == .outward { value += 5 }
        if movement == .humanOtherness,
           page.readerLearningTags.contains(where: { $0.hasPrefix("person:") || $0.hasPrefix("entity:") || $0.hasPrefix("sender:") }) {
            value += 8
        }
        return value
    }

    static func roleFit(for page: SurfacePage, role: BookSessionRole, movement: BookReenchantmentMovement) -> Int {
        switch role {
        case .door:
            var value = intentionFit(for: page, movement: movement)
            if page.type.deskLane == .outward || page.isReaderActionCommission { value += 12 }
            if [.capture, .rest, .resurface].contains(page.intent) { value += 6 }
            if movement == .livingContinuity, [.bookRemembered, .bookConnections, .bookOfYou].contains(page.type) { value += 14 }
            return value
        case .echo:
            var value = intentionFit(for: page, movement: movement) / 2
            if [.reflect, .resurface, .braid].contains(page.intent) { value += 14 }
            if [.bookNotices, .bookRemembered, .bookConnections, .bookPocket, .bookOfYou].contains(page.type) { value += 12 }
            if page.isReaderActionCommission { value -= 20 }
            return value
        case .horizon:
            var value = intentionFit(for: page, movement: movement) / 3
            if page.type.deskLane == .fiction || page.intent == .importReference || page.intent == .simulate { value += 14 }
            if [.lore, .quotes, .quip, .radio, .narrativeOS, .letter, .gossip, .facultyResearch].contains(page.type) { value += 7 }
            if page.isReaderActionCommission { value -= 24 }
            return value
        }
    }

    static func preferredRole(for page: SurfacePage, movement: BookReenchantmentMovement) -> BookSessionRole {
        BookSessionRole.allCases.max {
            roleFit(for: page, role: $0, movement: movement)
                < roleFit(for: page, role: $1, movement: movement)
        } ?? .horizon
    }
}

/// Private notation for the Curator's background-prepared score. The first act
/// is visible; the next two acts are conditional responses to Keep and clean
/// refusal; later acts are adaptive reserve. A prepared causal receipt remains
/// dormant until `recordServedSurfaces` records that the Page actually rose.
enum BookPreparedExperimentScore {
    static let metadataBatchID = "bookPreparedExperimentBatchID"
    static let metadataActIndex = "bookPreparedExperimentActIndex"
    static let metadataBranch = "bookPreparedExperimentBranch"
    static let metadataContextKey = "bookPreparedExperimentContextKey"
    static let metadataPreparedAt = "bookPreparedExperimentPreparedAt"

    /// How many acts the reader turns through in one published block.
    ///
    /// The folio publishes `reserveCapacity` Pages as consecutive leaves, and an
    /// act is one Door / Echo / Horizon turn of the rhythm.
    static var sequentialActCount: Int {
        max(1, BookDeskRound.reserveCapacity / BookSessionRole.allCases.count)
    }

    /// A prepared branch answers what the reader *did*. That only makes sense
    /// for Pages the reader has not reached yet.
    ///
    /// Acts 1 and 2 used to be `.afterKeep` and `.afterDismissal`: two mutually
    /// exclusive answers, prepared so the next card could arrive with no wait.
    /// That held while three cards sat on a desk and the rest was invisible
    /// bench. The folio publishes the whole block, so the reader turned through
    /// the current act, then the "if you kept it" answer, then the "if you
    /// refused it" answer — both sides of a counterfactual, back to back,
    /// whichever they had actually done. A decision tree laid end to end.
    ///
    /// Everything inside the published block is now one sequence. Branching
    /// resumes immediately past it, where it does its real work: `BookCurator`
    /// `.preparedReplacementOrder` draws the matching branch when a Page retires
    /// after a Keep or a refusal.
    static func branch(forActIndex index: Int) -> BookPreparedExperimentBranch {
        switch index {
        case ..<sequentialActCount: return .current
        case sequentialActCount: return .afterKeep
        case sequentialActCount + 1: return .afterDismissal
        default: return .adaptive
        }
    }

    static func preparing(
        _ surface: SurfacePage,
        intention: BookSessionIntention,
        role: BookSessionRole,
        actIndex: Int,
        contextKey: String,
        now: Date
    ) -> SurfacePage {
        var payload = surface.payload
        payload.metadata[metadataBatchID] = "prepared-\(intention.id)"
        payload.metadata[metadataActIndex] = String(max(0, actIndex))
        payload.metadata[metadataBranch] = branch(forActIndex: actIndex).rawValue
        payload.metadata[metadataContextKey] = contextKey
        payload.metadata[metadataPreparedAt] = String(now.timeIntervalSince1970)
        payload.metadata[BookSessionIntention.metadataRole] = role.rawValue
        return SurfacePage(
            id: surface.id,
            type: surface.type,
            sourceID: surface.sourceID,
            intent: surface.intent,
            renderStyle: surface.renderStyle,
            score: surface.score,
            reason: surface.reason,
            prompt: surface.prompt,
            detail: surface.detail,
            payload: payload
        )
    }
}

/// A swipe is navigation before it is judgment. The first distinct Door
/// refusal keeps the score alive and selects its prepared gentler branch. A
/// second distinct Door refusal sleeps this score for the ordinary dismissal
/// window. Neither event, by itself, is durable evidence against the Page
/// family, movement, or reader.
enum BookPreparedExperimentDismissalPolicy {
    static func sleepsExperiment(
        afterDismissing surface: SurfacePage,
        learning: ReaderLearningModel
    ) -> Bool {
        guard surface.preparedExperimentRole == .door,
              let intention = BookSessionIntention.read(from: surface),
              intention.movement != .shelter else {
            return false
        }
        let intentionID = intention.id
        let sessionTag = "book-session-id:\(intentionID)".readerLearningNormalizedTag
        let doorTag = "book-session-role:\(BookSessionRole.door.rawValue)".readerLearningNormalizedTag
        let priorDistinctDoors = Set(learning.events.compactMap { event -> String? in
            guard event.action == .dismissed,
                  event.surfaceID != surface.id,
                  event.tags.contains(sessionTag),
                  event.tags.contains(doorTag) else { return nil }
            return event.surfaceID
        })
        return !priorDistinctDoors.isEmpty
    }
}

/// A stable division of work between bound paper and the unfolded Page.
/// This never depends on screen size or on how many controls happen to fit.
enum LeafPresentation: Equatable {
    case reading
    case shortAnswer
    case activityPreview
    case readingWithActivity
}

extension SurfacePage {
    /// Reading that fits in three leaves, counting the leaf that carries
    /// Rip it Out / Keep / the input box, is read on the leaves. About two
    /// leaves of ink is about this many words. Anything longer is a teaser on
    /// paper and is read once, in the opened Page, so the reader never reads
    /// the same prose on the leaves and then again unfolded.
    ///
    /// A word count rather than a measured leaf count, on purpose: the
    /// division between paper and the unfolded Page must not change with the
    /// screen or the reader's text size.
    static let leafReadingWordBudget = 140

    /// Pages that are short by nature, or authored for the leaf: they never
    /// become a teaser.
    private var staysOnTheLeafWhateverItsLength: Bool {
        if offersCompassRunStart { return true }
        switch type {
        case .welcome, .helpTips, .lore, .quotes, .weather, .quip, .todaysSky,
             .illustration, .glowInvitation:
            return true
        default:
            return false
        }
    }

    /// Prepared Pages may have dried before the Curator seats them, so they do
    /// not all carry the transient insertion marker. Their established prose
    /// fields are the stronger signal that the leaf should show the writing
    /// itself instead of another preview card.
    var pagesRisingHasWrittenProse: Bool {
        if payload.metadata["pagesRisingFolioGeneratedResult"] == "true" {
            return true
        }
        if type == .bookOfYou,
           payload.metadata["keptPageID"]?.nonEmpty != nil {
            return true
        }
        if type == .weather,
           payload.metadata["rawWeather"]?.nonEmpty != nil {
            return true
        }
        return Self.pagesRisingProseKeys.contains { payload.metadata[$0]?.nonEmpty != nil }
    }

    /// A writing invitation waits for the reader to ask the local writer.
    /// Activity previews are separate: their complete prose already exists.
    var pagesRisingNeedsUserInitiatedGeneration: Bool {
        if type == .illuminatedPhoto,
           payload.metadata["cameraFirst"] == "true" {
            return false
        }
        return !pagesRisingHasWrittenProse
            && SurfaceReadinessState(surface: self).needsLocalBrainToOpen
    }

    /// Some generators retain their complete prose in typed metadata while the
    /// payload body stays a small old card-preview. Both the folio and the Keep
    /// path must read the same complete Page.
    var pagesRisingReadingBody: String {
        guard pagesRisingHasWrittenProse else { return payload.body }
        for key in Self.pagesRisingProseKeys {
            if let prose = payload.metadata[key]?.nonEmpty,
               prose != "fallback" {
                return prose
            }
        }
        return payload.body
    }

    private static let pagesRisingProseKeys = [
        "storyScene",
        "letterProse",
        "noteProse",
        "gossipProse",
        "researchProse",
        "bleedProse",
        "classProse",
        "twoReadingsProse",
        "castBondProse",
        "quillChoosingProse",
        "bookJumpProse",
        "guildProse",
        "packProse"
    ]

    /// The prose a leaf would print, counted in words.
    var leafReadingWordCount: Int {
        pagesRisingReadingBody.split(whereSeparator: \.isWhitespace).count
    }

    /// True when this Page's reading is long enough that bound paper shows a
    /// hook and the unfolded Page shows the reading.
    var isLeafReadingTeaser: Bool {
        guard !staysOnTheLeafWhateverItsLength,
              !pagesRisingNeedsUserInitiatedGeneration else { return false }
        switch baseLeafPresentation {
        case .reading, .readingWithActivity:
            return leafReadingWordCount > Self.leafReadingWordBudget
        case .shortAnswer, .activityPreview:
            return false
        }
    }

    var leafPresentation: LeafPresentation {
        isLeafReadingTeaser ? .activityPreview : baseLeafPresentation
    }

    private var baseLeafPresentation: LeafPresentation {
        if payload.metadata["keptPageID"] != nil || payload.metadata["keptPage"] == "true" {
            return .reading
        }
        if isAuthoredNarrativeOnlyPage || payload.metadata["storyResultLeaf"] == "true" {
            return .reading
        }
        if payload.metadata["opensBookShop"] == "true"
            || payload.metadata["opensPagewright"] == "true"
            || payload.metadata["opensWonderCompassSection"] != nil
            || payload.metadata["opensCapture"] == "true"
            || payload.metadata["editionOfferPeriod"] != nil
            || payload.metadata["chapterBinding"] == "true"
            || payload.metadata["seasonalDispatch"] == "true"
            || payload.metadata["weeklyIssue"] == "true" {
            return .activityPreview
        }
        if payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true" {
            return .activityPreview
        }
        if offersCompassRunStart && payload.metadata["compassBookPreview"] != "true" {
            return .readingWithActivity
        }
        switch type {
        case .diary, .souvenir, .mood, .body, .fuel, .location, .plainPage:
            return .shortAnswer
        case .aboutYou:
            return renderStyle == .loreLetter ? .readingWithActivity : .shortAnswer
        case .affirmations:
            return .shortAnswer
        case .wonderCompass:
            return offersCompassRunStart && payload.metadata["compassBookPreview"] != "true"
                ? .readingWithActivity : .activityPreview
        case .academyClass:
            return payload.metadata["worldEventBeatIDs"] == nil ? .activityPreview : .reading
        case .narrativeOS, .bookFae, .tarot, .elective, .twoReadings,
             .castBond, .faeBargain, .pactVerdict, .pactErrand, .anchor,
             .wordNegotiation, .bookJump, .enchantment, .radio, .inventory,
             .marginsAtlas, .gamePage, .askTheBook, .inkrestOfficeHours, .packPage,
             .calendar, .bindery, .frontMatter,
             .spell, .recipe, .festival, .supportGuild, .creatorNote, .bookPocket, .wickerDare, .rest:
            return .activityPreview
        case .illuminatedPhoto:
            return payload.metadata["renderedPreviewPath"]?.nonEmpty == nil ? .activityPreview : .reading
        // What the Book noticed, remembered or joined is something to read.
        // Its reactions ("you're wrong", "keep this") wait on the last leaf,
        // the same as a letter's reply; a teaser would hide the noticing.
        case .letter, .note, .theBleed, .bookOfYou, .welcome, .helpTips,
             .bookNotices, .neighbours, .bookRemembered, .bookConnections:
            return .readingWithActivity
        case .weather, .quip, .quotes, .lore, .illustration, .gossip,
             .bookAside, .facultyResearch, .pactDispatch, .todaysSky,
             .glowInvitation, .taleBound:
            return .reading
        }
    }

    /// Most activities are not finished by keeping their teaser. A recipe is:
    /// some readers want the recipe and nothing of the cooking, the tallying or
    /// the margin around it, and Keep binds the whole recipe either way. Only
    /// the Page that asks the reader to write somebody's recipe down needs its
    /// opened form, because the writing is the Page.
    var leafRequiresUnfoldingToKeep: Bool {
        guard leafPresentation == .activityPreview else { return false }
        if type == .recipe, !KitchenOffering.isRescue(self) { return false }
        return true
    }

    /// A real excerpt, followed by an honest account of what unfolds.
    /// Archive and generation paths always retain the complete source text.
    ///
    /// An errand's ask belongs on the paper: a dare or a mission you have to
    /// unfold to find out about is a sealed envelope, not a dare. So the
    /// excerpt takes whole paragraphs while they fit, and a dare's challenge
    /// (which lives in `detail`, not in Wicker's letter) is printed under the
    /// opener.
    func leafActivityPreview(from body: String) -> String {
        if isLeafReadingTeaser { return leafReadingTeaser }
        var paragraphs = body.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if paragraphs.isEmpty, let detail = detail.nonEmpty { paragraphs = [detail] }
        let excerpt: String
        if let ask = leafErrandAsk {
            if !paragraphs.contains(ask) { paragraphs.insert(ask, at: min(1, paragraphs.count)) }
            // Whoever's asking gets a line or two; the ask always prints whole.
            let lead = paragraphs.prefix { $0 != ask }.map { Self.leafExcerpt([$0], wordBudget: 32) }
            excerpt = (lead + [ask]).filter { !$0.isEmpty }.joined(separator: "\n\n")
        } else if type == .twoReadings {
            // Only the scene-setting opener. The first speech printed alone
            // reads like the whole argument and pushes the choice off the leaf.
            excerpt = Self.leafExcerpt(Array(paragraphs.prefix(1)), wordBudget: 24)
        } else {
            excerpt = Self.leafExcerpt(paragraphs, wordBudget: 56)
        }
        return [excerpt, leafUnfoldLine].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// The thing a dare or a Playful Mission actually asks you to do.
    private var leafErrandAsk: String? {
        if type == .wickerDare { return detail.nonEmpty }
        if payload.metadata["playfulMissionID"] != nil { return payload.metadata["mission"]?.nonEmpty }
        return nil
    }

    /// Whole paragraphs while they fit; an opening that's already too long is
    /// cut after its last sentence that fits, never in the middle of one.
    private static func leafExcerpt(_ paragraphs: [String], wordBudget: Int) -> String {
        func wordCount(_ text: String) -> Int { text.split(whereSeparator: \.isWhitespace).count }
        var kept: [String] = []
        var used = 0
        for paragraph in paragraphs {
            let count = wordCount(paragraph)
            if used + count <= wordBudget {
                kept.append(paragraph)
                used += count
            } else {
                break
            }
        }
        if !kept.isEmpty { return kept.joined(separator: "\n\n") }
        guard let opening = paragraphs.first else { return "" }
        var sentences: [String] = []
        opening.enumerateSubstrings(in: opening.startIndex..., options: .bySentences) { sentence, _, _, stop in
            guard let sentence = sentence?.trimmingCharacters(in: .whitespaces), !sentence.isEmpty else { return }
            if wordCount((sentences + [sentence]).joined(separator: " ")) > wordBudget {
                stop = true
            } else {
                sentences.append(sentence)
            }
        }
        if !sentences.isEmpty { return sentences.joined(separator: " ") }
        let words = opening.split(whereSeparator: \.isWhitespace)
        return words.prefix(wordBudget).joined(separator: " ") + "…"
    }

    /// What bound paper prints for a Page whose reading is too long for it:
    /// a hook and what is folded inside. Never the opening of the reading,
    /// because the unfolded Page begins with the opening and the reader
    /// would meet the same sentences twice.
    var leafReadingTeaser: String {
        [leafReadingHook, leafUnfoldLine].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private var leafReadingHook: String {
        let metadata = payload.metadata
        if type == .theBleed {
            let briefs = TheBleedEditionBuilder.decodedBriefs(metadata["bleedBriefs"] ?? "")
            if let front = briefs.first(where: { $0.id == "front-page" }),
               let headline = front.title.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty {
                return "On the front page: \(headline)"
            }
        }
        if metadata["storyResultLeaf"] == "true",
           let chosen = metadata["storyResultChoiceTitle"]?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty {
            return "You chose: \(chosen)."
        }
        func same(_ left: String, _ right: String) -> Bool {
            left.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                == right.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        let hook = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let hookWords = hook.split(whereSeparator: \.isWhitespace).count
        if (3...40).contains(hookWords), !same(hook, payload.headline), !same(hook, prompt) {
            return hook
        }
        let opening = pagesRisingReadingBody.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && !same($0, payload.headline) } ?? ""
        return opening.isEmpty ? "" : Self.leafExcerpt([opening], wordBudget: 28)
    }

    /// The last line of a preview leaf: what's folded inside, said by the
    /// Book. Not instructions. The Unfold button already says how.
    var leafUnfoldLine: String {
        if isLeafReadingTeaser {
            if payload.metadata["storyResultLeaf"] == "true" { return "What happened is folded inside." }
            switch type {
            case .theBleed: return "Today's whole paper is folded inside."
            case .letter: return "The whole letter's folded inside."
            case .note: return "The whole note's folded inside."
            case .gossip: return "The rest of the gossip's folded inside."
            default: return "The rest of it's folded inside."
            }
        }
        switch type {
        case .narrativeOS, .bookFae: return "The rest of the story's folded inside. What happens next is up to you."
        case .academyClass: return "The rest of the lesson's folded inside. Then it's your turn."
        case .wonderCompass:
            return payload.metadata["playfulMissionID"] != nil
                ? "Go and do it. Then unfold this and tell me what you found."
                : "The steps are folded inside. Start when you want."
        case .tarot: return "The cards are face down inside. Somebody has to turn them over."
        case .twoReadings:
            // The leaf only sets the scene. Say who is arguing, so one voice
            // on the paper doesn't pass for the whole argument.
            let a = payload.metadata["entityAName"]?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            let b = payload.metadata["entityBName"]?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            if let a, let b {
                return "\(a) and \(b) don't agree, and both of them are folded inside. Hear them out. Then pick a side."
            }
            return "Two of them don't agree, and both are folded inside. Hear them out. Then pick a side."
        case .castBond: return "Both sides are folded in here. You'll have to pick one."
        case .recipe: return "The ingredients and the steps are folded inside, and a space for how it turned out."
        case .marginsAtlas: return "The map's folded up in here. It's bigger than this page."
        case .radio: return "There's a radio folded in here. It's already on."
        case .askTheBook: return "Unfold me and say something. I'm listening."
        case .inkrestOfficeHours: return "Office hours are open. Unfold it and knock."
        case .inventory: return "Everything you've picked up is folded in here. Some of it does things."
        case .elective:
            if payload.metadata["electiveFlyleaf"] == "true" { return "Unfold it to pick one back up." }
            if payload.metadata["bookFavorOffer"] == "true" { return "Keeping this Page means yes." }
            return "Unfold it and read what they want. Keeping it means yes."
        case .anchor: return "Unfold it and give this place a name. I'll remember it."
        case .wordNegotiation: return "There's a word folded in here. It wants to know what it means to you."
        case .enchantment, .illuminatedPhoto: return "Unfold it and pick a photograph. We'll do something to it."
        case .faeBargain: return "There's an offer folded in here. You're allowed to say no. Fae hate that."
        case .pactVerdict: return "Both sides are folded in here. You're the judge."
        case .pactErrand: return "The errand's folded inside. Bring back what happened."
        case .gamePage: return "Unfold it. Let's play."
        case .calendar: return "The calendar's folded inside. Pick what happens next."
        case .bindery: return "Pick a book in here and I'll show you how it gets bound."
        case .supportGuild: return "Vellum and Inkrest have their charts out. What they spotted is folded inside."
        case .creatorNote: return "A note from whoever stitched me together. Unfold it if you're curious."
        case .frontMatter: return "Your sheet's folded in here: Belief, the fight, your ribbons, what you're carrying."
        case .bookPocket: return "Everything in my pocket's folded in here."
        case .spell: return "The steps are folded inside. Do them in order. Spells notice."
        case .festival: return "Something's happening. Unfold it to see what, and how to get in on it."
        case .bookJump: return "This goes somewhere. Unfold it and pick the way."
        case .wickerDare: return "Unfold it when you've done it."
        case .rest: return "Unfold it and stop for a bit."
        default: return "There's more folded inside."
        }
    }

    /// Presentation-only marks travel through the existing Page-opening route.
    func unfoldingFromLeaf(draft: String = "", media: [BookPageMediaAsset] = []) -> SurfacePage {
        var metadata = payload.metadata
        metadata["leafReadingComplete"] = leafPresentation == .readingWithActivity ? "true" : "false"
        if !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            metadata["pagesRisingLeafDraft"] = draft
        }
        if let encoded = BookPageMediaAsset.encodedForSurfaceMetadata(mediaAssets + media) {
            metadata[BookPageMediaAsset.surfaceMetadataKey] = encoded
        }
        return SurfacePage(id: id, type: type, sourceID: sourceID, intent: intent,
            renderStyle: renderStyle, score: score, reason: reason, prompt: prompt, detail: detail,
            payload: BookPagePayload(headline: payload.headline, body: payload.body, metadata: metadata))
    }

    var isLiveOpportunityInterruptTarget: Bool {
        payload.metadata[BookSessionIntention.metadataLiveOpportunityTarget] == "true"
    }

    var preparedExperimentActIndex: Int? {
        payload.metadata[BookPreparedExperimentScore.metadataActIndex].flatMap(Int.init)
    }

    var preparedExperimentBranch: BookPreparedExperimentBranch? {
        payload.metadata[BookPreparedExperimentScore.metadataBranch]
            .flatMap(BookPreparedExperimentBranch.init(rawValue:))
    }

    var preparedExperimentContextKey: String? {
        payload.metadata[BookPreparedExperimentScore.metadataContextKey]
    }

    var preparedExperimentIntentionID: String? {
        payload.metadata[BookSessionIntention.metadataID]
    }

    /// What this Page invites the reader to *do*, in its own verb.
    ///
    /// The leaf offered "Open the page" for everything, which is a filing verb
    /// rather than the Book's. A Page that wants a spell cast should say so, and
    /// most Pages with something to do need nothing more than the right sentence
    /// on a button — the steps behind it can stay where they are.
    ///
    /// nil means the Page has no verb of its own and the plain invitation is
    /// honest. Do not invent one to fill the table: "Open the page" is a better
    /// offer than a verb the Page cannot honour.
    var leafInvitation: (title: String, symbol: String)? {
        // A teaser's one job is to be opened; the verbs below assume the
        // reader has already read what they answer.
        if isLeafReadingTeaser { return ("Read it", "book.pages") }
        // A guided lesson names the one thing its button starts.
        if let button = payload.metadata["lessonButton"]?.nonEmpty {
            return (button, payload.metadata["lessonButtonSymbol"] ?? "hand.point.right")
        }
        if let section = payload.metadata["opensWonderCompassSection"] {
            return (section == "wonder-compass-read-this-first" ? "Open Read This First" : "Read the chapter", "book.closed")
        }
        // A Compass book preview's job is to open the full page; the full page,
        // once read, is where the run starts.
        if offersCompassRunStart && payload.metadata["compassBookPreview"] != "true" {
            return ("Start a Compass Run", "location.north.circle")
        }
        switch type {
        case .enchantment:
            return ("Choose a photo and cast", "wand.and.sparkles")
        case .wonderCompass:
            if let step = payload.metadata["compassStep"] {
                return (step == "run" ? "Begin the Compass Run" : "Continue the Compass Run", "location.north.circle")
            }
            if payload.metadata["readingPage"] == "true" { return nil }
            if payload.metadata["compassBookPreview"] == "true" {
                return ("Open the full page", "book.pages")
            }
            return ("Begin the Compass Run", "location.north.circle")
        case .tarot:
            return ("Turn the cards", "rectangle.portrait.on.rectangle.portrait.angled")

        // An already-illuminated plate is reading matter; only an unlit one is
        // asking for anything.
        case .illuminatedPhoto:
            guard payload.metadata["renderedPreviewPath"]?.nonEmpty == nil else { return nil }
            return ("Illuminate a photograph", "photo.on.rectangle.angled")

        // A bargain on the desk is only ever offered. Naming the debt here would
        // front a cost the reader has not agreed to, and swiping it away is
        // supposed to be free.
        case .faeBargain:
            return ("Hear the bargain", "hand.raised.fingers.spread")

        case .twoReadings:
            return ("Take a side", "arrow.triangle.branch")
        case .elective:
            return ("Take the elective", "graduationcap")
        case .academyClass:
            return ("Sit the class", "person.bust")
        case .anchor:
            return ("Anchor this place", "mappin.and.ellipse")
        case .radio:
            return ("Tune the radio", "antenna.radiowaves.left.and.right")
        case .inventory:
            return ("Open the satchel", "shippingbox")
        case .gamePage:
            return ("Play", "dice")
        case .narrativeOS:
            if isAuthoredNarrativeOnlyPage || payload.metadata["storyResultLeaf"] == "true" {
                return ("Unfold the Page", "book.pages")
            }
            return ("Read and choose", "signpost.right.and.left")
        case .bookFae:
            return ("Read and choose", "signpost.right.and.left")
        case .marginsAtlas:
            return ("Explore the map", "map")
        case .askTheBook, .inkrestOfficeHours:
            return ("Start the conversation", "text.bubble")
        case .pactVerdict:
            return ("Hear both sides", "scalemass")
        case .pactErrand:
            return ("Read the errand", "list.bullet")
        case .bookConnections:
            return ("Explore the connections", "point.3.connected.trianglepath.dotted")
        case .bookNotices:
            return ("Talk back", "quote.bubble")
        case .neighbours:
            return ("Answer it", "house.and.flag")
        case .bookOfYou:
            return ("Say what you thought", "text.bubble")
        case .taleBound:
            return ("Bind it", "books.vertical")
        case .frontMatter:
            return ("Open your sheet", "person.text.rectangle")
        case .rest:
            return ("Mark the rest", "moon.zzz")

        // Deliberately absent: `letter` and `note`. Those already reach the
        // reader through the generation path, which offers "Let me write" when
        // there is writing to do — and for one already written, a verb asking
        // for it again would be a lie.
        default:
            return nil
        }
    }

    /// Explanations offer the same Compass door on paper and in the opened Page.
    /// Use authored identities, not prose matching: a passing mention in a
    /// letter must not become an invitation to start over during a real run.
    var offersCompassRunStart: Bool {
        let metadata = payload.metadata
        guard metadata["compassStep"] == nil else { return false }
        switch type {
        case .helpTips:
            let introductions = [
                FirstRunPageSequence.compassIntroductionSourceID,
                FirstRunPageSequence.compassWhatSourceID,
                FirstRunPageSequence.compassGiftSourceID,
                FirstRunPageSequence.compassWhySourceID
            ]
            return introductions.contains(sourceID)
                || introductions.contains(metadata["source"] ?? "")
                || metadata["tipID"] == "wonder-compass"
        case .wonderCompass:
            return metadata["readingPage"] == "true"
                || metadata["compassBookPreview"] == "true"
        case .lore:
            return ["labyrinth-system-compass-runs", "labyrinth-class-compass-core"]
                .contains(metadata["snippetID"] ?? "")
        default:
            return false
        }
    }

    /// True on Pages that talk about the private local mind: the first Welcome,
    /// the recovery install rider, and any local-brain issue Page.
    ///
    /// One home for the rule. The opened Page and the leaf both offer the waking
    /// button now, and two copies of a predicate this fiddly would have drifted
    /// the first time either was touched.
    var talksAboutTheLocalBrain: Bool {
        if payload.metadata["source"] == "local-brain" { return true }
        if payload.metadata["status"] == "failed" { return true }
        let tags = payload.metadata["tags"] ?? ""
        return tags.contains("local-brain") || tags.contains("colophon")
    }

    /// Pages that offer to wake the brain while it sleeps: the ones that talk
    /// about it, and the ones the Book wrote for the reader, where it skimmed.
    /// The reader meets the offer where the brain would have done better,
    /// instead of in the Colophon.
    var offersBrainWaking: Bool {
        if talksAboutTheLocalBrain { return true }
        if isStoryPlayablePage { return true }
        let metadata = payload.metadata
        // "kept" is a letter reopened from the archive, not prose written now.
        if let status = metadata["proseStatus"] { return status != "kept" }
        return metadata["proseSource"] != nil
    }

    /// The line a skimmed Page says beside the waking button.
    var brainWakingInvitation: String {
        talksAboutTheLocalBrain
            ? "It stays on this \(BookDevice.noun)."
            : "I skimmed this one. With my brain awake I'd read you properly."
    }

    var preparedExperimentRole: BookSessionRole? {
        payload.metadata[BookSessionIntention.metadataRole]
            .flatMap(BookSessionRole.init(rawValue:))
    }

    var preparedExperimentRestKey: String? {
        preparedExperimentIntentionID.map(BookSessionIntention.restKey(for:))
    }

    func preparedExperimentIsFresh(contextKey: String, now: Date) -> Bool {
        guard let preparedContext = preparedExperimentContextKey else { return true }
        guard preparedContext == contextKey else { return false }
        guard let intention = BookSessionIntention.read(from: self) else { return false }
        return intention.isActive(on: intention.dayID, now: now)
    }
}

/// Decides when concrete reader-authored evidence is owed one visible return.
/// It stores no prose and creates no engagement cadence: a debt exists only
/// when new evidence arrived after the last earned trace, and it rests for
/// three days between appearances.
enum EarnedReaderTracePolicy {
    static let minimumRestSeconds: TimeInterval = 3 * 86_400

    static func owedEvidencePage(
        day: BookDay,
        inputs: BookSourceInputs,
        now: Date
    ) -> BookPage? {
        guard inputs.hasReflectiveMaterial(includingToday: day)
        else {
            return nil
        }
        let evidence = (inputs.days + [day])
            .flatMap(\.capturedPages)
            .filter { page in
                page.createdAt < now && page.hasReaderContribution
            }
            .sorted { left, right in
                if left.createdAt == right.createdAt { return left.id > right.id }
                return left.createdAt > right.createdAt
            }
        guard let newest = evidence.first else { return nil }
        guard let lastTraceAt = inputs.surfaceHistory[SurfacePage.earnedReaderTraceHistoryKey]?.lastShownAt else {
            return newest
        }
        guard newest.createdAt > lastTraceAt,
              now.timeIntervalSince(lastTraceAt) >= minimumRestSeconds else {
            return nil
        }
        return newest
    }
}

enum BookCurator {
    /// Stamped on a Page a loop floor placed, naming the beat it was placed for.
    ///
    /// The floors exist so the desk cannot come back without a way out or, when
    /// one is owed, an answer. They are a safety net and must stay one: if most
    /// of the block ever arrives this way, the Curator has stopped curating for
    /// what makes the reader feel alive and become a rule engine that fills
    /// slots. `CuratorStillCuratesTests` holds that line.
    static let loopFloorMetadataKey = "curatorLoopFloorBeat"

    /// Candidates the folio does not already hold, by identity *and* by content.
    ///
    /// Identity alone was the bug. A Page id carries a cadence slot (and the
    /// last-resort cupboard carries a generation), so the same Believing under
    /// a new slot looked like a stranger, and the cupboard's thirteen fixed
    /// Pages were handed over again on every pull. Content is what the reader
    /// recognises.
    ///
    /// - Parameters:
    ///   - cupboardRestDays: a cupboard Page served inside this many days is
    ///     skipped. Zero lets the cupboard recycle.
    ///   - contentWindow: how many of the most recently shown Pages count as
    ///     "already seen" by content. `nil` is all of them; `0` is none (ids
    ///     are still unique), which is what lets a pull always be filled.
    static func freshDeeperPages(
        from candidates: [SurfacePage],
        alreadyShown: [SurfacePage],
        history: [String: SurfaceHistoryRecord],
        now: Date,
        cupboardRestDays: Double = 3,
        contentWindow: Int? = nil,
        maxPerType: Int? = nil,
        alsoExcluding thisPull: [SurfacePage] = [],
        limit: Int
    ) -> [SurfacePage] {
        func documentID(_ page: SurfacePage) -> String {
            page.payload.metadata["pagesRisingFolioDocumentID"]?.nonEmpty ?? page.id
        }
        // `thisPull` is what an earlier tier of the same pull already took. It
        // is excluded outright and does not count against the content window,
        // or taking Pages would push older ones out of the window and let them
        // back in.
        var knownIDs = Set(alreadyShown.lazy.map(documentID))
        knownIDs.formUnion(thisPull.lazy.map(documentID))
        let recent = contentWindow.map { Array(alreadyShown.suffix($0)) } ?? alreadyShown
        var knownContent = Set(recent.lazy.map(\.curatorContentNoveltyKey))
        knownContent.formUnion(thisPull.lazy.map(\.curatorContentNoveltyKey))
        let eligible = candidates.filter { candidate in
            if cupboardRestDays > 0,
               candidate.payload.metadata["evergreenPlayReserve"] == "true",
               let record = candidate.curatorContentHistoryRecord(in: history),
               now.timeIntervalSince(record.lastShownAt) < cupboardRestDays * 86_400 {
                return false
            }
            return true
        }
        var next: [SurfacePage] = []
        var perType = thisPull.reduce(into: [BookPageType: Int]()) { counts, page in
            counts[page.type, default: 0] += 1
        }
        // One of each type before a second of any: a pull reads as a spread,
        // not as the first type in the bench, three times, and then the next.
        // Within a pass the candidates keep their order, so what the Curator
        // ranked first still comes first.
        let ceiling = maxPerType ?? Int.max
        var pass = 1
        while next.count < limit, pass <= min(ceiling, eligible.count) {
            for candidate in eligible where next.count < limit {
                guard perType[candidate.type, default: 0] < pass else { continue }
                let candidateID = documentID(candidate)
                guard !knownIDs.contains(candidateID) else { continue }
                let contentKey = candidate.curatorContentNoveltyKey
                guard !knownContent.contains(contentKey) else { continue }
                knownIDs.insert(candidateID)
                knownContent.insert(contentKey)
                perType[candidate.type, default: 0] += 1
                next.append(candidate)
            }
            // If no type is still at this pass's ceiling, every remaining
            // candidate has already had its chance. A higher pass cannot
            // uncover new content; rescanning an exhausted bench can be
            // quadratic in its size. Keep going when thisPull or this pass
            // filled a type's allowance, since its siblings may enter later.
            if perType.values.allSatisfy({ $0 < pass }) { break }
            pass += 1
        }
        return next
    }

    /// One "Explore deeper" pull. Fresh Pages come from the whole Curator
    /// bench, one of each type before siblings. If fresh Pages run short,
    /// genuinely rested individual Pages from that same broad bench may return.
    /// The emergency cupboard fills only a remaining material shortfall; it is
    /// never the continuing supply for an exhausted opening sample.
    ///
    /// - Parameter cupboard: asked for Pages given how many variants of each
    ///   catalogue to offer, whether the fixed seeds should rest, and a tier
    ///   number the caller folds into its ids so tiers never collide.
    static func deeperPull(
        bench: [SurfacePage],
        alreadyShown: [SurfacePage],
        history: [String: SurfaceHistoryRecord],
        now: Date,
        limit: Int,
        preferences: CuratorSurfacePreferences = .none,
        cupboard: (_ variants: Int, _ restsFixedSeeds: Bool, _ tier: Int) -> [SurfacePage]
    ) -> [SurfacePage] {
        // Prefer breadth within this pull. Repeated appearances of a type on
        // earlier pulls are never exclusions; only individual content rests.
        // The cupboard's last tier can fill a genuine material shortfall.
        let allowedBench = bench.filter { preferences.allows($0) }
        var next = freshDeeperPages(
            from: allowedBench, alreadyShown: alreadyShown, history: history, now: now,
            maxPerType: 3, limit: limit
        )
        // A Page does not lose its place forever merely because this folio
        // already holds an earlier seating. Revisit the whole eligible bench,
        // longest-rested first, only after the exact Page's normal rest has
        // elapsed. New document IDs distinguish its leaves, never its content.
        if next.count < limit {
            let rested = allowedBench.compactMap { page -> (page: SurfacePage, lastShownAt: Date)? in
                guard let record = page.curatorContentHistoryRecord(in: history),
                      CuratorNoveltyPolicy.allowsAutomaticSurface(
                        page, history: history, preferences: preferences, now: now,
                        deckSize: page.declaredDeckSize
                      ) else { return nil }
                return (page, record.lastShownAt)
            }.sorted {
                $0.lastShownAt < $1.lastShownAt
            }.map { rested in
                rested.page.withMetadata([
                    "pagesRisingFolioDocumentID": "\(rested.page.id)::explore-\(alreadyShown.count)-\(Int(now.timeIntervalSince1970))"
                ])
            }
            next += freshDeeperPages(
                from: rested, alreadyShown: alreadyShown, history: history, now: now,
                contentWindow: limit * 2, maxPerType: 3,
                alsoExcluding: next, limit: limit - next.count
            )
        }
        func top(
            variants: Int, rests: Bool, tier: Int, restDays: Double, window: Int?, cap: Int?
        ) {
            guard next.count < limit else { return }
            next += freshDeeperPages(
                from: cupboard(variants, rests, tier),
                alreadyShown: alreadyShown,
                history: history, now: now,
                cupboardRestDays: restDays, contentWindow: window,
                maxPerType: cap,
                alsoExcluding: next,
                limit: limit - next.count
            )
        }
        top(variants: 6, rests: true, tier: 1, restDays: BookEvergreenPlayReserve.restDays, window: nil, cap: 2)
        top(variants: 12, rests: false, tier: 2, restDays: 0, window: limit * 2, cap: 2)
        top(variants: 12, rests: false, tier: 3, restDays: 0, window: limit * 2, cap: 3)
        top(variants: 12, rests: false, tier: 4, restDays: 0, window: 0, cap: nil)
        return next
    }

    /// How many Pages of one type the reserve behind the published block may
    /// hold, counting the one the block already has.
    static let reserveSiblingsPerType = 3

    /// Stamped on a Fuel Log or Inner Weather Page the log floor seated. The
    /// stamp is what lets every later stage see the chair is spoken for.
    static let logFloorMetadataKey = "curatorLogFloor"

    static func surfacedPages(for day: BookDay, now: Date = Date(), limit: Int = 3) -> [SurfacePage] {
        surfacedPages(for: day, context: .make(for: day), inputs: .empty, now: now, limit: limit)
    }

    /// The exact privacy-filtered opportunity set the Curator may rank.
    ///
    /// This is exposed internally for the Curator Observatory so diagnostics
    /// inspect the same candidates as production curation rather than
    /// reconstructing a parallel approximation.
    static func candidatePool(
        for day: BookDay,
        context: CuratorContext,
        inputs: BookSourceInputs = .empty,
        now: Date = Date()
    ) -> [SurfacePage] {
        candidatePool(
            for: day,
            context: context,
            resolvedInputs: inputs.resolvingWorldEvents(for: day, now: now),
            now: now
        )
    }

    private static func candidatePool(
        for day: BookDay,
        context: CuratorContext,
        resolvedInputs inputs: BookSourceInputs,
        now: Date
    ) -> [SurfacePage] {
        guard !Task.isCancelled else { return [] }
        let preparedSurfaceIDs = Set([
            inputs.preparedAnchorSurface?.id,
            inputs.preparedIlluminatedPhotoSurface?.id,
            inputs.preparedStoryPageSurface?.id,
            inputs.preparedGossipPageSurface?.id,
            inputs.preparedFacultyResearchSurface?.id,
            inputs.preparedLetterSurface?.id,
            inputs.preparedBleedEditionSurface?.id
        ].compactMap { $0 })
        let adapterCandidates = BookPageSourceAdapters.active.flatMap { adapter in
            guard !Task.isCancelled else { return [SurfacePage]() }
            return adapter.candidates(for: day, context: context, inputs: inputs, now: now)
        }
        guard !Task.isCancelled else { return [] }
        let eventFramedCandidates = (
            adapterCandidates + BookInteriorSurfaces.candidates(for: day, inputs: inputs, now: now)
        )
        .map { WorldEventEffects.framed($0, events: inputs.activeWorldEvents) }
        let rawCandidates = MonthlyIssuePageCuration.preparing(
            eventFramedCandidates,
            manifests: inputs.monthlyIssueAuthoringManifests,
            day: day,
            inputs: inputs,
            now: now
        )
        // Monthly issue Pages stay native to their adapters. The authoring
        // graph only withholds not-yet-earned atoms and stamps the priority the
        // Curator is allowed to honor; it never creates a parallel Page feed.
        // Capture the calendar context on the Page itself. A kept September
        // leaf must remember that it was dressed in September even when it is
        // opened again in October.
        .map { page -> SurfacePage in
            var payload = page.payload
            let calendar = Calendar.current
            if payload.metadata["decorationMonth"] == nil {
                payload.metadata["decorationMonth"] = "\(calendar.component(.month, from: now))"
            }
            if payload.metadata["decorationYear"] == nil {
                payload.metadata["decorationYear"] = "\(calendar.component(.year, from: now))"
            }
            if payload.metadata["decorationWorldEventIDs"] == nil {
                payload.metadata["decorationWorldEventIDs"] = payload.metadata["worldEventIDs"] ?? ""
            }
            if payload.metadata["decorationWorldEventPhases"] == nil {
                payload.metadata["decorationWorldEventPhases"] = payload.metadata["worldEventPhases"]
                    ?? payload.metadata["worldEventPhase"]
                    ?? ""
            }
            return SurfacePage(
                id: page.id,
                type: page.type,
                sourceID: page.sourceID,
                intent: page.intent,
                renderStyle: page.renderStyle,
                score: page.score,
                reason: page.reason,
                prompt: page.prompt,
                detail: page.detail,
                payload: payload
            )
        }
        // An experiment the twin is running today lifts the kind of page its
        // belief is betting on. It adds nothing to the desk and outranks
        // nothing outright: it tilts what was already on offer, so the reader
        // is still choosing from their own day. Nil unless the reader has
        // opened the workings door; see `TwinExperimenter.arrangeable`.
        .map { page -> SurfacePage in
            guard let experiment = inputs.arrangedExperiment,
                  TwinExperimenter.isArrangeableSurface(page) else { return page }
            var payload = page.payload
            let tag = TwinExperimenter.arrangementTagPrefix + experiment.id
            payload.metadata["tags"] = [payload.metadata["tags"], tag]
                .compactMap { $0?.nonEmpty }
                .joined(separator: ",")
            payload.metadata["twinArrangementID"] = experiment.id
            return SurfacePage(
                id: page.id,
                type: page.type,
                sourceID: page.sourceID,
                intent: page.intent,
                renderStyle: page.renderStyle,
                score: page.score + TwinExperimenter.arrangementBoost,
                reason: page.reason,
                prompt: page.prompt,
                detail: page.detail,
                payload: payload
            )
        }
        .map { page in
            guard preparedSurfaceIDs.contains(page.id) else { return page }
            var payload = page.payload
            payload.metadata["curatorPreparedArtifact"] = "true"
            return SurfacePage(
                id: page.id,
                type: page.type,
                sourceID: page.sourceID,
                intent: page.intent,
                renderStyle: page.renderStyle,
                score: page.score,
                reason: page.reason,
                prompt: page.prompt,
                detail: page.detail,
                payload: payload
            )
        }
        .map {
            BookInteriorVoice.influencing(
                $0,
                interior: inputs.bookInterior
            )
        }
        let readableCandidates = rawCandidates.filter {
            BookObservationLedger.allows(
                $0,
                observations: inputs.bookObservations,
                boundaries: inputs.bookReadingBoundaries
            )
        }
        return MagicMomentGovernor.promotingEarnedReveal(
            in: readableCandidates,
            state: inputs.magicMoment
        )
    }

    static func surfacedPages(
        for day: BookDay,
        inputs: BookSourceInputs,
        now: Date = Date(),
        limit: Int = 3,
        preferences: CuratorSurfacePreferences = .none
    ) -> [SurfacePage] {
        surfacedPages(
            for: day,
            context: .make(for: day),
            inputs: inputs,
            now: now,
            limit: limit,
            preferences: preferences
        )
    }

    static func surfacedPages(
        for day: BookDay,
        context: CuratorContext,
        inputs: BookSourceInputs = .empty,
        now: Date = Date(),
        limit: Int = 3,
        preferences: CuratorSurfacePreferences = .none
    ) -> [SurfacePage] {
        let inputs = inputs.resolvingWorldEvents(for: day, now: now)
        let bookRelationship = BookRelationshipLedger.snapshot(inputs: inputs, now: now)
        let candidates = candidatePool(
            for: day,
            context: context,
            resolvedInputs: inputs,
            now: now
        )
        let mood = CuratorMood.make(inputs: inputs, distressActive: context.distress.isActive, now: now)
        let alivenessFacets = ReaderAlivenessCurationContext.facets(inputs: inputs, now: now)
        let sessionIntention = BookSessionDirector.intention(
            for: day,
            inputs: inputs,
            candidates: candidates,
            preferences: preferences,
            distressActive: context.distress.isActive,
            now: now
        )
        var picked = rankedPages(
            from: candidates,
            limit: limit,
            preferences: preferences,
            mood: mood,
            now: now,
            intention: sessionIntention,
            selectionSeed: inputs.deckRound > 0
                ? "\(sessionIntention.seed)|explore-\(inputs.deckRound)"
                : sessionIntention.seed,
            readerAliveness: inputs.readerAliveness,
            alivenessFacets: alivenessFacets
        ).map(\.page)

        // A live opportunity directive has already passed the Director's
        // transition, eligibility, pressure, and exact-Page tests. Reserve its
        // nominated Page inside the prepared score if the ordinary weighted
        // race did not seat it. This is not an extra commission: when needed it
        // replaces the score's existing ask/action or a conflicting family.
        if let directive = sessionIntention.liveOpportunity,
           now < directive.expiresAt,
           !picked.contains(where: directive.matches),
           let exactOpportunity = candidates.first(where: { candidate in
               directive.matches(candidate)
                   && preferences.allows(candidate)
                   && mood.allows(candidate)
                   && candidate.pageCapabilities.isEligible(in: mood)
           }) {
            if picked.count < limit {
                picked.append(exactOpportunity)
            } else {
                let protected: (SurfacePage) -> Bool = { holdsItsChair($0) }
                let conflictingIndex = picked.lastIndex(where: {
                    !protected($0)
                        && ($0.type == exactOpportunity.type
                            || $0.sourceID == exactOpportunity.sourceID
                            || !$0.curatorDeskExclusionKeys.isDisjoint(
                                with: exactOpportunity.curatorDeskExclusionKeys
                            ))
                })
                let pressureIndex = exactOpportunity.spendsCuratorActionBudget
                    ? picked.lastIndex(where: { !protected($0) && $0.spendsCuratorActionBudget })
                    : (exactOpportunity.spendsCuratorAskBudget
                        ? picked.lastIndex(where: { !protected($0) && $0.spendsCuratorAskBudget })
                        : nil)
                let victim = conflictingIndex
                    ?? pressureIndex
                    ?? injectionVictimIndex(
                        in: picked,
                        preferringLane: exactOpportunity.type.deskLane
                    )
                if let victim, !protected(picked[victim]) {
                    picked[victim] = exactOpportunity
                }
            }
        }

        // The Long Game is strategy, not flavor text. When its current
        // hypothesis has a genuinely eligible Page available, reserve one
        // ordinary slot for that kind of interruption. The Page itself stays
        // casual; the directive receipt remains in metadata. A recent clean
        // rejection cools this tactic so intention never becomes pestering.
        if let hypothesis = inputs.bookInterior.longGame?.hypotheses.first,
           inputs.bookInterior.longGame?.currentCampaign?.mayClaimDeskSlot != false,
           longGameDirectiveMayPress(
                hypothesis,
                learning: inputs.readerLearning,
                now: now
           ),
           !picked.contains(where: {
               $0.payload.metadata["bookCurationDirectiveID"] != nil
                   || $0.payload.metadata["bookCampaignID"] != nil
           }) {
            let campaignID = inputs.bookInterior.longGame?.currentCampaign?.id
            let strategic = rankedPages(
                from: candidates.filter {
                    if let campaignID {
                        return $0.payload.metadata["bookCampaignID"] == campaignID
                    }
                    return $0.payload.metadata["bookCurationDirectiveID"]
                        == BookCurationDirective.make(from: hypothesis).id
                },
                limit: 1,
                preferences: preferences,
                mood: mood,
                now: now,
                intention: sessionIntention,
                selectionSeed: sessionIntention.seed + "|strategic",
                readerAliveness: inputs.readerAliveness,
                alivenessFacets: alivenessFacets
            ).first?.page
            if let strategic,
               !picked.contains(where: { $0.id == strategic.id }) {
                if picked.count < limit {
                    picked.append(strategic)
                } else if let victim = injectionVictimIndex(
                    in: picked,
                    preferringLane: strategic.type.deskLane
                ) {
                    picked[victim] = strategic
                }
            }
        }

        // One Book, one will. When the Long Game has deliberately claimed a
        // desk slot, lower-level rituals may still arrive through ordinary
        // ranking, but they do not also force themselves onto the desk. This
        // keeps the Director's finite intervention from becoming a chorus of
        // simultaneous asks. The nightly braid is exempt below: it returns
        // memory rather than commissioning another real-world action.
        let longGameOwnsInterventionSlot = picked.contains {
            $0.payload.metadata["bookCurationDirectiveID"] != nil
                || $0.payload.metadata["bookCampaignID"] != nil
        }

        // Sovereign automation: a Talisman that reigns over a shelf acts unasked
        //: guarantee one of its pages a slot if the feed didn't already pick one
        // Pure surfacing; no model call.
        let sovereignTypes = PactWarEffects.sovereignShelfPageTypes(state: inputs.pactWar)
        if !longGameOwnsInterventionSlot,
           !sovereignTypes.isEmpty,
           !picked.contains(where: { sovereignTypes.contains($0.type) }),
           let inject = candidates.first(where: { candidate in
               sovereignTypes.contains(candidate.type)
                   && candidate.pageCapabilities.isEligible(in: mood)
                   && !picked.contains(where: { $0.id == candidate.id })
           }) {
            if picked.isEmpty {
                picked = [inject]
            } else if let victim = injectionVictimIndex(in: picked, preferringLane: inject.type.deskLane) {
                picked[victim] = inject
            }
        }

        if BookOfYouPageSourceAdapter.mayShowBraid(
            for: day,
            previousDays: inputs.days,
            now: now,
            authoredContentReceipts: inputs.authoredContentReceipts,
            readerStory: inputs.readerStory
        ),
           !picked.contains(where: { $0.type == .bookOfYou }),
           let braid = candidates.first(where: { candidate in
               candidate.type == .bookOfYou
                   && preferences.allows(candidate)
                   && mood.allows(candidate)
                   && candidate.pageCapabilities.isEligible(in: mood)
           }) {
            if picked.isEmpty {
                picked = [braid]
            } else if let victim = injectionVictimIndex(in: picked, preferringLane: .fiction) {
                // The braid is the fiction slot; it may replace an existing
                // non-braid fiction page so the desk stays balanced.
                picked[victim] = braid
            }
        }

        // Tarot is a daily ritual when the adapter has a reading to offer.
        // Give today's invitation an ordinary desk slot if ranking did not
        // already choose it. It never evicts a milestone or the evening braid,
        // and the candidate itself has already yielded to a reading kept
        // earlier on the same calendar day.
        if !longGameOwnsInterventionSlot,
           !picked.contains(where: { $0.type == .tarot }),
           let tarot = candidates.first(where: { candidate in
               candidate.type == .tarot
                   && preferences.allows(candidate)
                   && mood.allows(candidate)
                   && candidate.pageCapabilities.isEligible(in: mood)
                   // An injection is a shortcut past ranking, never past rest.
                   // Without this the daily invitation was placed on the desk
                   // every single day with the identical card face: fourteen
                   // desks in fourteen days, measured. The ritual returns as
                   // soon as it has a new draw to offer, or once it has rested.
                   && CuratorNoveltyPolicy.allowsAutomaticSurface(
                       candidate,
                       history: mood.surfaceHistory,
                       preferences: preferences,
                       now: now
                   )
           }) {
            let visibleLimit = min(3, max(0, limit))
            let existingVisibleAsk = picked.indices.prefix(visibleLimit).last(where: {
                picked[$0].spendsCuratorAskBudget
            })
            // A bell's log is owed to the block, not to the opening trio: the
            // scheduled floor seats it again at the head of the second trio,
            // so it may give the trio's one question to the daily invitation.
            let ownedByTheBellsLog: (SurfacePage) -> Bool = {
                ($0.type == .fuel || $0.type == .mood) && $0.hasScheduledCuratorAppearance
            }
            if tarot.spendsCuratorAskBudget,
               let existingVisibleAsk,
               !picked[existingVisibleAsk].isDeskMilestone,
               !holdsItsChair(picked[existingVisibleAsk]) || ownedByTheBellsLog(picked[existingVisibleAsk]),
               picked[existingVisibleAsk].type != .bookOfYou {
                // Tarot is an ordinary invitation, not permission to put a
                // second question on the desk. If it enters, it takes the
                // existing ask's chair.
                let displaced = picked[existingVisibleAsk]
                picked[existingVisibleAsk] = tarot
                // The invitation arrives after the scheduled floor has run, so
                // a bell's log it displaces is put back at the head of the
                // second trio, and the weakest ordinary Page behind it waits.
                if ownedByTheBellsLog(displaced), limit > visibleLimit {
                    let doorway = min(visibleLimit, picked.count)
                    picked.insert(displaced, at: doorway)
                    if picked.count > limit {
                        if let tail = picked.indices.last(where: { index in
                            let page = picked[index]
                            return index > doorway
                                && !holdsItsChair(page)
                                && !page.isDeskMilestone
                                && !page.isReaderActionCommission
                                && !page.belongsToAuthoredIssue
                                && page.deskJob != .errand
                                && page.payload.metadata[Self.loopFloorMetadataKey] == nil
                                && page.payload.metadata["curatorPreparedArtifact"] != "true"
                        }) {
                            picked.remove(at: tail)
                        } else {
                            picked.remove(at: doorway)
                        }
                    }
                }
            } else if tarot.spendsCuratorAskBudget, existingVisibleAsk != nil {
                // A protected question already owns the reader's attention.
            } else if picked.count < limit {
                picked.append(tarot)
            } else if let victim = injectionVictimIndex(in: picked, preferringLane: tarot.type.deskLane) {
                picked[victim] = tarot
            }
        }

        picked = reservingAuthoredIssuePageIfOwed(
            in: picked,
            candidates: candidates,
            day: day,
            inputs: inputs,
            context: context,
            preferences: preferences,
            mood: mood,
            now: now,
            limit: limit,
            intention: sessionIntention
        )

        // Reader-authored evidence gets the last editorial word. If both it
        // and the issue are owed the same ordinary chair, the reader's own life
        // may replace the disturbance after the disturbance has made its claim.
        picked = reservingEarnedReaderTraceIfOwed(
            in: picked,
            candidates: candidates,
            day: day,
            inputs: inputs,
            context: context,
            preferences: preferences,
            mood: mood,
            now: now,
            limit: limit,
            intention: sessionIntention,
            readerAliveness: inputs.readerAliveness,
            alivenessFacets: alivenessFacets
        )

        let experimentContextKey = ReaderAlivenessCurationContext.contextKey(alivenessFacets)
        picked = picked.enumerated().map { offset, page in
            let resolvedPage = page.withResolvedPageCapabilities()
            let capablePage = sessionIntention.liveOpportunity?.matches(resolvedPage) == true
                ? CausalCurationReceipt.removing(from: resolvedPage)
                : resolvedPage
            let role = capablePage.preparedExperimentRole
                ?? BookSessionComposer.preferredRole(for: capablePage, movement: sessionIntention.movement)
            let intended = capablePage.payload.metadata[BookSessionIntention.metadataID] == nil
                ? sessionIntention.applying(to: capablePage, role: role)
                : capablePage
            // Injections and editorial debts may have replaced an already
            // composed slot. Re-key every final Page by its actual act position
            // so the committed reserve remains one coherent prepared score.
            return BookPreparedExperimentScore.preparing(
                intended,
                intention: sessionIntention,
                role: role,
                actIndex: offset / BookDeskRound.openingCapacity,
                contextKey: experimentContextKey,
                now: now
            )
        }
        let framed = picked
            .map { PactWarEffects.framed($0, state: inputs.pactWar) }
            .map { $0.withReaderLexiconLanguageLaw(inputs.readerLexicon) }
        let telling = bookRelationship.telling(at: now)
        let voiced = framed.map {
            BookCharacterStanceEditor.voicing($0, telling: telling)
        }
        let decorated = BookInterjectionEditor.decoratingDesk(
            voiced,
            interior: inputs.bookInterior,
            days: inputs.days,
            selfFacts: inputs.selfFacts,
            relationship: bookRelationship,
            receipts: inputs.bookAsideReceipts,
            appetite: inputs.bookWorkings.authority.appetite,
            rutward: inputs.inferredSignals.net > 0,
            now: now
        )
        let dressed = MonthlyIssueMarginaliaDresser.dressing(
            decorated,
            day: day,
            inputs: inputs,
            now: now
        )
        // A deeper round must not hand back what the folio already showed. The
        // ranking filter keeps ordinary candidates out, but the injections and
        // reservations above place Pages straight from the candidate pool, and
        // the stages after them rewrite a Page's visible copy, which is what
        // its identity is made of. So the exclusion is enforced here, last,
        // against the Page as the reader would meet it.
        guard !mood.excludedContentKeys.isEmpty else { return dressed }
        return dressed.filter { !mood.excludedContentKeys.contains($0.curatorContentNoveltyKey) }
    }

    /// One ready live spine atom may claim one Page chair. The claim is an
    /// editorial debt, not a second feed: all gates, dependencies, occurrence
    /// limits, source preferences, mood, capability, memory, and novelty have
    /// already had their say. Each story node has its own dated claim, so a
    /// newly unlocked node need not wait for an earlier node's delivery rest.
    static func reservingAuthoredIssuePageIfOwed(
        in picked: [SurfacePage],
        candidates: [SurfacePage],
        day: BookDay,
        inputs: BookSourceInputs,
        context: CuratorContext,
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        now: Date,
        limit: Int,
        intention: BookSessionIntention? = nil
    ) -> [SurfacePage] {
        let visibleLimit = min(3, max(0, limit))
        guard visibleLimit > 0,
              FirstRunPageSequence.surfaces(
                  for: day,
                  context: context,
                  inputs: inputs,
                  now: now
              ) == nil
        else { return picked }

        let claims = candidates.filter { page in
            guard page.mayReserveAuthoredIssueSlot,
                  preferences.allows(page),
                  mood.allows(page),
                  page.pageCapabilities.isEligible(in: mood),
                  // A story scene is not rested like a reading: it has its own
                  // six-hour slot, and the claim's history key below is what
                  // stops it marching through consecutive desk rebuilds.
                  page.isAuthoredStoryScenePage
                      || CuratorNoveltyPolicy.allowsAutomaticSurface(
                          page,
                          history: mood.surfaceHistory,
                          preferences: preferences,
                          now: now
                      ),
                  let historyKey = page.payload.metadata[MonthlyIssuePageMetadata.claimHistoryKey]
            else { return false }
            if let occurrence = page.curatorAutomaticRecurrenceHistoryKey,
               inputs.surfaceHistory[occurrence] != nil { return false }
            return inputs.surfaceHistory[historyKey] == nil
        }.sorted { left, right in
            let leftFair = left.payload.metadata["authoredFairOffer"] == "true"
            let rightFair = right.payload.metadata["authoredFairOffer"] == "true"
            if leftFair != rightFair { return leftFair }
            let leftRank = left.authoredIssuePriority?.curatorRank ?? -1
            let rightRank = right.authoredIssuePriority?.curatorRank ?? -1
            if leftRank != rightRank { return leftRank > rightRank }
            if left.score != right.score { return left.score > right.score }
            return left.id < right.id
        }
        guard let strongest = claims.first else { return picked }

        var result = picked
        // A monthly overlay on a timed class or festival does not turn its
        // scheduled chair into a replaceable story slot.
        let existingIssueIndex = result.firstIndex {
            $0.belongsToAuthoredIssue && !$0.hasScheduledCuratorAppearance
        }
        let existingIssue = existingIssueIndex.map { result[$0] }
        let incoming: SurfacePage
        if let existingIssue,
           strongest.payload.metadata["authoredFairOffer"] != "true",
           (existingIssue.authoredIssuePriority?.curatorRank ?? -1)
                >= (strongest.authoredIssuePriority?.curatorRank ?? -1) {
            incoming = existingIssue
        } else {
            incoming = strongest
            if let existingIssueIndex {
                result[existingIssueIndex] = strongest
            }
        }

        guard let currentIndex = result.firstIndex(where: { $0.id == incoming.id }) else {
            if result.count < visibleLimit {
                result.append(incoming)
                return result
            }
            return replacingVisibleIssueVictim(
                in: result,
                with: incoming,
                visibleLimit: visibleLimit,
                intention: intention
            ) ?? replacingVisibleIssueVictim(
                in: result, with: incoming,
                visibleLimit: min(limit, BookDeskRound.reserveCapacity),
                intention: intention,
                nearest: true
            ) ?? picked
        }
        if currentIndex < visibleLimit { return result }

        guard let victim = visibleIssueVictimIndex(
            in: result,
            for: incoming,
            visibleLimit: visibleLimit,
            intention: intention
        ) ?? visibleIssueVictimIndex(
            in: result, for: incoming,
            visibleLimit: min(limit, BookDeskRound.reserveCapacity),
            intention: intention,
            nearest: true
        ) else { return picked }
        result.swapAt(currentIndex, victim)
        return result
    }

    private static func replacingVisibleIssueVictim(
        in picked: [SurfacePage],
        with incoming: SurfacePage,
        visibleLimit: Int,
        intention: BookSessionIntention?,
        nearest: Bool = false
    ) -> [SurfacePage]? {
        guard let victim = visibleIssueVictimIndex(
            in: picked,
            for: incoming,
            visibleLimit: visibleLimit,
            intention: intention,
            nearest: nearest
        ) else { return nil }
        var result = picked
        result[victim] = incoming
        return result
    }

    /// - Parameter nearest: when the opening cannot spare a chair, the issue
    ///   settles in the first act that can, not at the back of the folio.
    private static func visibleIssueVictimIndex(
        in picked: [SurfacePage],
        for incoming: SurfacePage,
        visibleLimit: Int,
        intention: BookSessionIntention?,
        nearest: Bool = false
    ) -> Int? {
        let indices = Array(picked.indices.prefix(visibleLimit))
        func soleProtectedBeat(_ page: SurfacePage) -> Bool {
            guard page.deskJob != incoming.deskJob else { return false }
            switch page.deskJob {
            case .errand, .reprise:
                return indices.filter { picked[$0].deskJob == page.deskJob }.count == 1
            case .instrument, .play, .quiet:
                return false
            }
        }
        func protected(_ page: SurfacePage) -> Bool {
            let soleDirective = page.payload.metadata["bookCurationDirectiveID"] != nil
                && indices.filter { picked[$0].payload.metadata["bookCurationDirectiveID"] != nil }.count == 1
            return page.isDeskMilestone
                || holdsItsChair(page)
                || page.type == .bookOfYou
                || page.carriesEarnedReaderTrace
                || page.payload.metadata["curatorPreparedArtifact"] == "true"
                || soleDirective
                || page.payload.metadata["bookCampaignID"] != nil
                || intention?.liveOpportunity?.matches(page) == true
                || soleProtectedBeat(page)
        }
        func preservesPressureBudget(replacing index: Int) -> Bool {
            // Each three-Page act has its own pressure budget. If the opening
            // holds protected Reader work, the issue may use a later chair in
            // the same nine-Page folio rather than vanish into the bench.
            let act = index / BookDeskRound.openingCapacity
            let remaining = indices.filter {
                $0 != index && $0 / BookDeskRound.openingCapacity == act
            }.map { picked[$0] }
            let askCount = remaining.filter(\.spendsCuratorAskBudget).count
                + (incoming.spendsCuratorAskBudget ? 1 : 0)
            let actionCount = remaining.filter(\.spendsCuratorActionBudget).count
                + (incoming.spendsCuratorActionBudget ? 1 : 0)
            // An act that is already over budget is no reason to bury the
            // issue: trading an ask for an ask adds no pressure, so it may
            // take the chair. Only a swap that makes the act heavier is refused.
            let replaced = picked[index]
            guard incoming.isAuthoredStoryScenePage else { return askCount <= 1 && actionCount <= 1 }
            let askBefore = askCount - (incoming.spendsCuratorAskBudget ? 1 : 0)
                + (replaced.spendsCuratorAskBudget ? 1 : 0)
            let actionBefore = actionCount - (incoming.spendsCuratorActionBudget ? 1 : 0)
                + (replaced.spendsCuratorActionBudget ? 1 : 0)
            return (askCount <= 1 || askCount <= askBefore)
                && (actionCount <= 1 || actionCount <= actionBefore)
        }
        let takeable = indices.filter {
            (!incoming.isAuthoredStoryScenePage || picked[$0].id != incoming.id)
                && !protected(picked[$0]) && preservesPressureBudget(replacing: $0)
        }
        func pick(_ matching: (Int) -> Bool) -> Int? {
            nearest && incoming.isAuthoredStoryScenePage
                ? takeable.first(where: matching) : takeable.last(where: matching)
        }
        if let issue = pick({ picked[$0].belongsToAuthoredIssue }) {
            return issue
        }
        if let samePressure = pick({
            (incoming.spendsCuratorAskBudget && picked[$0].spendsCuratorAskBudget)
                || (incoming.spendsCuratorActionBudget && picked[$0].spendsCuratorActionBudget)
        }) {
            return samePressure
        }
        if let sameLane = pick({ picked[$0].type.deskLane == incoming.type.deskLane }) {
            return sameLane
        }
        return pick { _ in true }
    }

    /// Reader-authored evidence creates one bounded editorial debt: once the
    /// Book is mature enough to reflect, a later desk should visibly spend that
    /// evidence instead of allowing every return Page to lose the lottery.
    ///
    /// The debt is not a feed cadence. It only reopens after new evidence, rests
    /// for at least three days, and reserves at most one ordinary Echo slot.
    private static func reservingEarnedReaderTraceIfOwed(
        in picked: [SurfacePage],
        candidates: [SurfacePage],
        day: BookDay,
        inputs: BookSourceInputs,
        context: CuratorContext,
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        now: Date,
        limit: Int,
        intention: BookSessionIntention,
        readerAliveness: ReaderAlivenessModel,
        alivenessFacets: Set<String>
    ) -> [SurfacePage] {
        let visibleLimit = min(3, max(0, limit))
        guard visibleLimit > 0,
              inputs.hasReflectiveMaterial(includingToday: day),
              !picked.prefix(visibleLimit).contains(where: \.carriesEarnedReaderTrace)
        else {
            return picked
        }

        guard EarnedReaderTracePolicy.owedEvidencePage(
            day: day,
            inputs: inputs,
            now: now
        ) != nil else { return picked }

        let eligible = candidates.filter { page in
            page.carriesEarnedReaderTrace
                && preferences.allows(page)
                && mood.allows(page)
                && page.pageCapabilities.isEligible(in: mood)
                && CuratorNoveltyPolicy.allowsAutomaticSurface(
                    page,
                    history: mood.surfaceHistory,
                    preferences: preferences,
                    now: now
                )
        }
        guard let trace = weightedOrder(
            eligible,
            preferences: preferences,
            mood: mood,
            now: now,
            intention: intention,
            role: .echo,
            readerAliveness: readerAliveness,
            alivenessFacets: alivenessFacets,
            seed: intention.seed + "|earned-reader-trace"
        ).first else {
            return picked
        }

        let tracePage = intention.applying(to: trace, role: .echo)
        var result = picked
        let visibleIndices = Array(result.indices.prefix(visibleLimit))
        let conflicts = visibleIndices.filter {
            !result[$0].curatorDeskExclusionKeys.isDisjoint(with: tracePage.curatorDeskExclusionKeys)
        }

        func isProtected(_ page: SurfacePage) -> Bool {
            // The trace is itself a return, so it may take another return's
            // chair — the beat survives. It must not take the desk's only way
            // out: measured, a night reader's desk went from an errand the loop
            // floor had just seated to two returns and a log, with fifteen
            // eligible errands sitting unused.
            let soleWayOut = page.deskJob == .errand
                && picked.prefix(visibleLimit).filter { $0.deskJob == .errand }.count == 1
            return soleWayOut
                || holdsItsChair(page)
                || page.payload.metadata["curatorPreparedArtifact"] == "true"
                || (
                    page.payload.metadata["bookCurationDirectiveID"] != nil
                        && page.spendsCuratorActionBudget
                )
                || page.payload.metadata["bookCampaignID"] != nil
        }

        let victim: Int?
        if let conflict = conflicts.first {
            victim = isProtected(result[conflict]) ? nil : conflict
        } else if result.count < visibleLimit {
            result.append(tracePage)
            return result
        } else {
            let replaceable = visibleIndices.filter { !isProtected(result[$0]) }
            if tracePage.spendsCuratorAskBudget,
               let existingAsk = replaceable.last(where: { result[$0].spendsCuratorAskBudget }) {
                victim = existingAsk
            } else if let echo = replaceable.last(where: {
                result[$0].payload.metadata[BookSessionIntention.metadataRole]
                    == BookSessionRole.echo.rawValue
            }) {
                victim = echo
            } else if let sameLane = replaceable.last(where: {
                result[$0].type.deskLane == tracePage.type.deskLane
            }) {
                victim = sameLane
            } else {
                victim = replaceable.last
            }
        }

        // A dated recipe, a feast and the only mission can own all three
        // opening places. The next turned leaf can still answer the Reader.
        // Never move a scheduled Page or add an ask to another group.
        let publishedLimit = min(limit, BookDeskRound.reserveCapacity)
        let later = result.indices.prefix(publishedLimit).dropFirst(visibleLimit)
        let slot: Int
        if let victim {
            slot = victim
        } else {
            guard conflicts.isEmpty, publishedLimit > visibleLimit,
                  !tracePage.spendsCuratorAskBudget, !tracePage.spendsCuratorActionBudget,
                  !later.contains(where: { result[$0].carriesEarnedReaderTrace }) else { return picked }
            let sameFamily = later.first { result[$0].type == tracePage.type || result[$0].sourceID == tracePage.sourceID }
            func canYield(_ index: Int) -> Bool {
                let page = result[index]
                return !isProtected(page) && page.deskJob != .errand && page.type != .bindery
                    && !page.belongsToAuthoredIssue && page.payload.metadata[loopFloorMetadataKey] == nil
            }
            if let sameFamily {
                guard canYield(sameFamily) else { return picked }
                slot = sameFamily
            } else if result.count < publishedLimit {
                result.append(tracePage)
                return result
            } else if let spare = later.first(where: canYield) {
                slot = spare
            } else {
                return picked
            }
        }
        if tracePage.spendsCuratorAskBudget,
           result.indices.contains(where: { index in
               index != slot
                   && index < visibleLimit
                   && result[index].spendsCuratorAskBudget
           }) {
            return picked
        }
        // An earned Page may already have been drawn deeper in the block.
        // Promote it once, leaving the displaced Page where it came from.
        if let existing = result.firstIndex(where: { $0.id == tracePage.id }), existing != slot {
            result.swapAt(existing, slot)
        }
        result[slot] = tracePage
        return result
    }

    /// The slot a guaranteed injection (sovereign shelf, evening braid) may
    /// claim. Prefer a page already in the injected page's lane so the desk
    /// stays balanced; otherwise the last non-milestone, non-braid slot. Never
    /// returns a milestone slot: those are pinned and never evicted.
    /// - Parameter providing: the job the incoming Page will itself supply. A
    ///   beat may always be replaced by another Page doing the same job; what
    ///   the desk must not lose is the job.
    /// Pages nothing else on the desk may take a chair from.
    ///
    /// A milestone is a promise already made. The braid is the nightly core
    /// loop. And a feast is the only Page on the desk whose entire value is
    /// that it is *today*: every other family that loses its chair to an
    /// injection comes back tomorrow, and a full moon does not. Evicting one
    /// doesn't postpone it, it deletes it for a year.
    ///
    /// Injections and floors both run after composition, so without this the
    /// feast could be seated and then quietly taken back by either — which is
    /// exactly what was happening, in both directions.
    static func holdsItsChair(_ page: SurfacePage) -> Bool {
        page.isDeskMilestone || page.type == .bookOfYou || page.hasScheduledCuratorAppearance
            || (page.isAuthoredStoryScenePage && page.mayReserveAuthoredIssueSlot)
            || page.payload.metadata[logFloorMetadataKey] == "true"
    }

    private static func injectionVictimIndex(
        in picked: [SurfacePage],
        preferringLane lane: DeskLane,
        providing incomingJob: DeskJob? = nil
    ) -> Int? {
        // The desk's only way out is as protected from an injection as a
        // milestone is. Injections run after composition, so without this an
        // injected ritual could quietly evict the errand the loop floor had
        // just seated — and it did: measured, a night reader's desk came back
        // as tarot, a pack page and the braid, with fifteen eligible errands
        // sitting unused and the floor believing it had done its job. The same
        // protection covers the desk's only return, for the same reason.
        let soleBeat: (SurfacePage) -> Bool = { page in
            guard page.deskJob != incomingJob else { return false }
            switch page.deskJob {
            case .errand, .reprise:
                return picked.filter { $0.deskJob == page.deskJob }.count == 1
            case .instrument, .play, .quiet:
                return false
            }
        }
        func isTakeable(_ page: SurfacePage) -> Bool {
            !holdsItsChair(page) && !soleBeat(page)
        }
        if let sameLane = picked.lastIndex(where: {
            $0.type.deskLane == lane && isTakeable($0)
        }) {
            return sameLane
        }
        if let anyTakeable = picked.lastIndex(where: isTakeable) {
            return anyTakeable
        }
        // Nothing but beats and promises left. An injection that has earned its
        // place still gets one, and the loop floors run again on the next desk.
        return picked.lastIndex(where: { !holdsItsChair($0) })
    }

    static func longGameDirectiveMayPress(
        _ hypothesis: BookLongGameHypothesis,
        learning: ReaderLearningModel,
        now: Date
    ) -> Bool {
        let tag = "long-game:\(hypothesis.capacity.rawValue)".readerLearningNormalizedTag
        guard let lastMeaningful = learning.events
            .filter({ event in
                event.tags.contains(tag)
                    && [.kept, .loved, .dismissed, .missed].contains(event.action)
            })
            .max(by: { $0.occurredAt < $1.occurredAt }) else {
            return true
        }
        if lastMeaningful.action == .dismissed || lastMeaningful.action == .missed {
            return now.timeIntervalSince(lastMeaningful.occurredAt) >= 3 * 86_400
        }
        return true
    }

    static func rankedPages(
        from candidates: [SurfacePage],
        limit: Int = 3,
        preferences: CuratorSurfacePreferences = .none,
        mood: CuratorMood = .neutral,
        now: Date = Date(),
        intention: BookSessionIntention? = nil,
        selectionSeed: String? = nil,
        readerAliveness: ReaderAlivenessModel = .unwritten,
        alivenessFacets: Set<String> = []
    ) -> [RankedSurfacePage] {
        // How many distinct Pages each family is offering today. A Page rests
        // as long as it takes its own deck to come round once, so the Curator
        // has to know how many siblings it has. Counted on content identity,
        // not on candidate count: five renderings of one readable Page are a
        // deck of one.
        var deckSizes: [String: Int] = [:]
        var countedContent: Set<String> = []
        for candidate in candidates
        where countedContent.insert("\(candidate.sourceID)|\(candidate.curatorContentNoveltyKey)").inserted {
            deckSizes[candidate.sourceID, default: 0] += 1
        }
        // A family that samples knows better than the sample does.
        for candidate in candidates {
            guard let declared = candidate.declaredDeckSize else { continue }
            deckSizes[candidate.sourceID] = max(deckSizes[candidate.sourceID] ?? 0, declared)
        }
        // Reader preferences and real content requirements are never overridden.
        let allowed = candidates
            .filter { preferences.allows($0) }
            .filter { mood.allows($0) }
            .filter { $0.pageCapabilities.isEligible(in: mood) }
            // What the folio has already shown, under whatever id it wore.
            .filter {
                mood.excludedContentKeys.isEmpty
                    || !mood.excludedContentKeys.contains($0.curatorContentNoveltyKey)
            }
            .filter {
                CuratorNoveltyPolicy.allowsAutomaticSurface(
                    $0,
                    history: mood.surfaceHistory,
                    preferences: preferences,
                    now: now,
                    deckSize: deckSizes[$0.sourceID]
                )
            }
        // The type-refresh cooldown only adds variety: it must never starve the
        // desk. Prefer pages that are off cooldown, but if that would leave the
        // homescreen empty, fall back to the full allowed pool.
        //
        // The fallback is deliberately "empty", not "short": suppression is
        // allowed to hand back a two-card desk rather than repeat a type the
        // reader saw twenty minutes ago (see
        // `testRecentlySurfacedPageTypeIsSuppressedBriefly`). Only a desk with
        // nothing on it is worse than a repeat.
        //
        // A deeper round skips the cooldown altogether. It exists to keep one
        // sitting from being the same type over and over, and a reader turning
        // through the folio is already protected from that by the one-per-type
        // rule on each block. Left in, it thinned every round after the first
        // to four to eight Pages and handed the rest to the cupboard.
        let offCooldown = allowed.filter { mood.allowsTypeRefresh(for: $0, now: now) }
        let pool = (offCooldown.isEmpty || mood.deckRound > 0) ? allowed : offCooldown
        // Score once per Page, not once per comparison. `totalScore` reads
        // belief, mood affinities and novelty history — scoring inside the
        // comparator ran it O(n log n) times for an answer that cannot change
        // during the sort.
        let sortedPages = pool
            .enumerated()
            .map { (offset: $0.offset, page: $0.element, score: totalScore(for: $0.element, preferences: preferences, mood: mood, now: now)) }
            .sorted { left, right in
                if left.score == right.score {
                    return left.offset < right.offset
                }
                return left.score > right.score
            }
            .map(\.page)
        // Three structural rules shape the desk, honored within rank order:
        //   1. Never repeat a source family: no two variants from the same
        //      preview system occupy the home shelf at once.
        //   2. Never repeat a kind of page: no two lore cards (or two of any
        //      type) on the shelf at once.
        //   3. Never stack blank-page "write one thing" prompts: at most one
        //      composition card (diary / souvenir / mood / about-you) at a time.
        // We would rather serve a shorter desk than break these rules.
        // A milestone wins any source/type exclusion collision before ordinary
        // cards are deduplicated. Its score still determines display order
        // later; this only protects its membership in the available shelf.
        let selectionOrder = sortedPages.enumerated().sorted { left, right in
            if left.element.isDeskMilestone != right.element.isDeskMilestone {
                return left.element.isDeskMilestone
            }
            return left.offset < right.offset
        }.map(\.element)
        // Stage one works with one representative per Page type. This keeps a
        // prolific family from buying twenty lottery tickets merely because it
        // supplied twenty variants. Stage two (inside `weightedOrder`) receives
        // the full `selectionOrder` and chooses the exact Page only after the
        // family has won its place.
        let typeRepresentatives = unique(selectionOrder)
        var picked: [SurfacePage] = []
        var pickedTypes: Set<BookPageType> = []
        var pickedSourceIDs: Set<String> = []
        var compositionCount = 0
        /// How much of the desk's taste the Curator is currently prepared to
        /// give up in order to hand back a furnished shelf. See the escalation
        /// after the main selection for what this is protecting against.
        var relaxation = DeskCapRelaxation.none
        var actionCommissionCount = 0
        var readerFacingAskCount = 0
        var bookSelfTalkCount = 0
        var playCount = 0
        // One disturbance Page per published block. The issue may surround the
        // reader through Radio, Bleed, and marginalia elsewhere; the Page desk
        // still turns one small story beat at a time.
        var authoredIssueContentCount = 0
        /// Whether the ration on Pages about the Book has been set aside for
        /// the tail of the reserve. See the completion pass below.
        var bookSelfTalkRationLifted = false
        // The opening: the Pages the reader meets first, and the only ones the
        // old three-card desk ever showed at once.
        let visibleLimit = min(3, max(0, limit))
        // What the reader actually turns through. The folio publishes a block
        // of nine leaves, and the Curator used to compose only the first three
        // of them deliberately — every density cap below was written against
        // the opening trio, so six of the nine leaves the reader really meets
        // were arranged by rank and role alone. The block is the unit now.
        let blockLimit = min(max(0, limit), BookDeskRound.reserveCapacity)
        // Caps are densities over the block rather than totals: one blank-page
        // prompt per three leaves, and so on. At `limit`
        // three this is exactly the old rule; at nine it lets the block breathe
        // without ever letting one kind of thing take a whole turn of pages.
        //
        // `tier` is "how many are allowed by the time we reach this leaf" — one
        // in the opening trio, two by the sixth leaf, three by the ninth.
        func tier(perThreeLeaves allowance: Int) -> Int {
            guard picked.count < blockLimit else {
                // Past the published block the ranking is a reserve rather than
                // a shelf, and is left unrationed so later refills still have
                // material. When the caller asked for no more than the block,
                // though, there is no "past" — the last tier stands, or a floor
                // reaching in with `ignoringDeskCapacity` would find every cap
                // lifted at exactly the moment the desk filled up.
                guard blockLimit < limit else {
                    return (max(0, blockLimit - 1) / 3 + 1) * allowance
                }
                return limit
            }
            return (picked.count / 3 + 1) * allowance
        }
        // One Page about the Book per three leaves the reader can actually turn
        // to: the opening trio takes one, the published block of nine takes
        // three. Past the block the bench is a reserve rather than a shelf, so
        // it is left unrationed — later refills still need material, and
        // anything the reserve sends forward meets this cap again on the desk
        // it lands on.
        let bookSelfTalkDepth = min(limit, BookDeskRound.reserveCapacity)
        let preparedContextKey = ReaderAlivenessCurationContext.contextKey(alivenessFacets)

        func withBookSelfTalkRationLifted<T>(_ body: () -> T) -> T {
            let previous = bookSelfTalkRationLifted
            bookSelfTalkRationLifted = true
            defer { bookSelfTalkRationLifted = previous }
            return body()
        }
        func canAdd(
            _ page: SurfacePage,
            fillingEmptyLane: Bool = false,
            ignoringDeskCapacity: Bool = false,
            allowingSiblingContent: Bool = false
        ) -> Bool {
            guard ignoringDeskCapacity || picked.count < limit else { return false }
            // One Page per type on the block, and one per source family.
            //
            // Relaxing the type rule to one-per-*trio* was built and A/B'd over
            // a simulated fortnight, on the reasoning that a rule written for a
            // three-card desk seen at a glance is too strict across nine turned
            // leaves. It bought four more trios with a way out and cost more
            // than it looked: two Pages of a kind crowd a third family off the
            // block entirely, which is the felt repetition the whole exercise
            // began with. Reverted deliberately — the ceiling on how often the
            // loop turns is errand *type* eligibility (three per session in
            // simulation, several kinds gated on a calendar, a place, or a pact
            // the simulation does not have), and that is a supply problem to
            // solve in the adapters, not a dedup rule to loosen here.
            //
            // The reserve behind the published block is the one place the rule
            // yields, and only to a sibling with different content. See the
            // reserve pass below.
            if !allowingSiblingContent {
                guard !pickedTypes.contains(page.type) else { return false }
                guard !pickedSourceIDs.contains(page.sourceID) else { return false }
            }
            let isBuildingTheBlock = picked.count < blockLimit
            // Preference caps. Each yields once the desk would otherwise come
            // back degenerate: see the escalation below.
            let currentCompositionLimit = relaxation.liftsAskCaps
                ? limit
                : tier(perThreeLeaves: 1)
            // Errands are the loop, not a tax on it. This sat at one per three
            // leaves for a long time — the same ration as the
            // Book talking about itself — which meant the single family that
            // sends the reader into their own day was metered like a garnish.
            // Two per three leaves; the one-per-type and one-per-source rules
            // above already stop it reading as the same errand twice.
            let currentActionLimit = relaxation.liftsActionCaps
                ? limit
                : tier(perThreeLeaves: 2)
            let currentSelfTalkLimit = bookSelfTalkRationLifted
                || relaxation.liftsBookSelfTalkCap
                || picked.count >= bookSelfTalkDepth
                ? limit
                : picked.count / 3 + 1
            if page.type.speaksOfItself, bookSelfTalkCount >= currentSelfTalkLimit { return false }
            if page.belongsToAuthoredIssue, authoredIssueContentCount >= 1 { return false }
            // Play may take all but one chair on the *visible* desk, never all
            // of them — the reader should always be able to see one thing that
            // is not the Academy performing. Past the opening trio there is no
            // cap: this rule was written about the three cards seen at a glance
            // and had been applied to the whole nine-leaf block, which quietly
            // made six of the nine leaves the reader actually turns through
            // less playful than anyone decided they should be.
            if picked.count < visibleLimit, !relaxation.liftsSpiceCap, !fillingEmptyLane,
               page.deskJob == .play, playCount >= tier(perThreeLeaves: 2) { return false }
            if page.type.isCompositionPrompt, compositionCount >= currentCompositionLimit { return false }
            if page.spendsCuratorActionBudget, actionCommissionCount >= currentActionLimit { return false }
            if isBuildingTheBlock, !relaxation.liftsAskCaps,
               page.spendsCuratorAskBudget, readerFacingAskCount >= tier(perThreeLeaves: 1) { return false }
            if page.spendsHighPressureCausalBudget,
               !page.isDeskMilestone,
               page.payload.metadata["firstRunStep"] == nil,
               !readerAliveness.allowsHighPressureCausalAttempt(now: now) { return false }
            return true
        }
        func add(
            _ page: SurfacePage,
            role: BookSessionRole? = nil,
            causalCandidates: [SurfacePage]? = nil,
            actIndex: Int = 0
        ) {
            let capablePage = page.withResolvedPageCapabilities()
            if page.type.isCompositionPrompt { compositionCount += 1 }
            if page.type.speaksOfItself { bookSelfTalkCount += 1 }
            if page.deskJob == .play { playCount += 1 }
            if page.belongsToAuthoredIssue { authoredIssueContentCount += 1 }
            if page.spendsCuratorActionBudget { actionCommissionCount += 1 }
            if page.spendsCuratorAskBudget { readerFacingAskCount += 1 }
            if let intention {
                let preparedBranch = BookPreparedExperimentScore.branch(forActIndex: actIndex)
                let selected: SurfacePage
                if let role,
                   intention.movement != .shelter,
                   let causalCandidates,
                   causalCandidates.count >= 2,
                   let receipt = causalReceipt(
                       for: capablePage,
                       among: causalCandidates,
                       preferences: preferences,
                       mood: mood,
                       now: now,
                       intention: intention,
                       role: role,
                       branch: preparedBranch,
                       readerAliveness: readerAliveness,
                       alivenessFacets: alivenessFacets
                   ) {
                    selected = receipt.applying(to: capablePage)
                } else {
                    selected = capablePage
                }
                let assignedRole = role
                    ?? BookSessionComposer.preferredRole(for: page, movement: intention.movement)
                let intended = intention.applying(
                    to: selected,
                    role: assignedRole
                )
                picked.append(BookPreparedExperimentScore.preparing(
                    intended,
                    intention: intention,
                    role: assignedRole,
                    actIndex: actIndex,
                    contextKey: preparedContextKey,
                    now: now
                ))
            } else {
                picked.append(capablePage)
            }
            pickedTypes.insert(page.type)
            pickedSourceIDs.insert(page.sourceID)
        }

        // The visible three-card prefix is balanced across lanes even when the
        // caller asks for a deeper refill bench. Previously `limit: 12` bypassed
        // this branch and the UI then displayed an unbalanced `prefix(3)`.
        let balancesVisibleDesk = limit >= 3
        // Milestones are promises the Book has already earned the right to
        // fulfill. Give them first claim on the visible prefix; additional
        // milestones remain first in the deeper selection order below.
        for page in typeRepresentatives where page.isDeskMilestone && picked.count < visibleLimit && canAdd(page) {
            add(page, role: picked.isEmpty ? .door : intention.map {
                BookSessionComposer.preferredRole(for: page, movement: $0.movement)
            })
        }
        // A generated or rendered artifact is work the reader explicitly
        // commissioned and the Book has finished. It reaches the visible desk
        // before ordinary probabilistic composition, without displacing a
        // protected milestone or breaking the one-commission boundary.
        for page in typeRepresentatives
            where page.payload.metadata["curatorPreparedArtifact"] == "true"
                && picked.count < visibleLimit
                && canAdd(page) {
            add(page, role: picked.isEmpty ? .door : intention.map {
                BookSessionComposer.preferredRole(for: page, movement: $0.movement)
            })
        }
        // If the desk has gone a week without turning toward the reader, the
        // best page that reflects them gets the next claim on the visible
        // prefix. It sits below milestones and finished commissions (promises
        // already made) and above ordinary composition. `typeRepresentatives`
        // is in rank order, so this takes the strongest available one.
        if balancesVisibleDesk,
           CuratorMirrorFloor.isOwed(
               history: mood.surfaceHistory,
               now: now
           ),
           picked.count < visibleLimit,
           // A page carrying the earned reader trace is already governed by
           // `EarnedReaderTracePolicy`, which owes it a specific session role
           // (`.echo`, a return rather than an opening). Claiming it here would
           // stamp `.door` on it and then satisfy that policy's own guard, so
           // the debt would be silently spent in the wrong voice. Leave those
           // to the policy; the floor takes any other mirror.
           //
           // The ration on Pages about the Book yields to this one. Every
           // mirror is a Page about the Book, so a self-surfacing milestone
           // (the Bindery, the front matter) could otherwise spend the day's
           // single ration and leave a week-old debt unpaid for another week.
           // The ration exists so the Book is not the only subject on the
           // shelf; this is the one Page whose subject is the reader.
           let mirror = withBookSelfTalkRationLifted({
               typeRepresentatives.first(where: {
                   $0.type.reflectsTheReader && !$0.carriesEarnedReaderTrace && canAdd($0)
               })
           }) {
            add(mirror, role: picked.isEmpty ? .door : intention.map {
                BookSessionComposer.preferredRole(for: mirror, movement: $0.movement)
            })
        }
        // A floor under the loop's beats.
        //
        // The visible desk is one turn of the loop before it is a balanced set:
        // a way out into the reader's day, something of their own coming back,
        // and one piece of spice. Lane balance sorts by subject matter, so it
        // can hand back a perfectly balanced desk that never once sends the
        // reader anywhere — measured over a fortnight of simulated sessions,
        // anything from the compass reached the desk six times in forty-two.
        //
        // This runs *after* composition rather than before it. An earlier
        // version claimed the door up front, and pre-empting the role
        // composition on every desk measurably cost the Book its ability to
        // learn which families work: the learning has to stay free to compose
        // the desk whenever it is already doing the right thing. So a floor
        // only intervenes when the finished desk is missing that beat entirely.
        // A hard day does not excuse the floor: the way out is still owed.
        func placeLoopFloor(
            job: DeskJob,
            in range: Range<Int>,
            preferredRole: BookSessionRole,
            seedSuffix: String,
            preferring isPreferred: (SurfacePage) -> Bool = { _ in false }
        ) {
            // Only a stretch of block the reader will actually reach.
            guard balancesVisibleDesk,
                  picked.count > range.lowerBound
            else { return }
            let seated: [Int] = picked.indices.filter { range.contains($0) }
            guard !seated.contains(where: { picked[$0].deskJob == job }) else { return }

            // A floor promotes a Page the desk was already close to showing. It
            // does not resurrect one that has quieted itself: an errand drops
            // its own score to the floor when the pressure budget is closed or
            // the reader is tired, and that is the adapter asking not to be
            // seated. Half the best candidate's score is the line.
            let bestCandidateScore = typeRepresentatives.first.map {
                totalScore(for: $0, preferences: preferences, mood: mood, now: now)
            } ?? 0
            let eligible = selectionOrder.filter { page in
                page.deskJob == job
                    // The desk is usually already full when a floor runs — that
                    // is the case it exists for — so capacity is the one gate it
                    // looks past. Every other rule still applies.
                    && canAdd(page, ignoringDeskCapacity: true)
                    && totalScore(for: page, preferences: preferences, mood: mood, now: now)
                        >= bestCandidateScore / 2
            }
            guard !eligible.isEmpty else { return }
            // A Page that answers the reader's own sentence beats one that
            // merely shares its job.
            let answering = eligible.filter(isPreferred)
            let pool = answering.isEmpty ? eligible : answering

            let chosen: SurfacePage?
            if let intention, let selectionSeed {
                chosen = weightedOrder(
                    pool,
                    preferences: preferences,
                    mood: mood,
                    now: now,
                    intention: intention,
                    role: preferredRole,
                    readerAliveness: readerAliveness,
                    alivenessFacets: alivenessFacets,
                    seed: selectionSeed + seedSuffix
                ).first
            } else {
                chosen = pool.first
            }
            guard let seat = chosen else { return }

            if picked.count < range.upperBound {
                // The role is named rather than inferred, and never doubles one
                // an earlier claim already took inside this stretch: a trio with
                // two doors and no horizon is not a turn of the loop, it is a
                // pair.
                func taken(_ role: BookSessionRole) -> Bool {
                    seated.contains {
                        picked[$0].payload.metadata[BookSessionIntention.metadataRole] == role.rawValue
                    }
                }
                let role: BookSessionRole? = intention == nil
                    ? nil
                    : (taken(preferredRole)
                        ? BookSessionRole.allCases.first { !taken($0) } ?? preferredRole
                        : preferredRole)
                // A seated slot records the same causal receipt as one the role
                // loop composed, or the Book goes blind on exactly the slots
                // the loop depends on.
                add(
                    seat.withMetadata([Self.loopFloorMetadataKey: job.rawValue]),
                    role: role,
                    causalCandidates: pool,
                    actIndex: range.lowerBound / BookSessionRole.allCases.count
                )
                return
            }
            // The desk is full, so the beat has to take a chair. It takes the
            // spice's first and an instrument's second — a log is a tool the
            // reader can reach for whenever they want, so it is the one thing
            // on the desk that does not need a reserved chair. It never takes a
            // milestone's, a finished commission's, another beat's, or the
            // Center Page's, and it inherits the seat's session role so the
            // desk still reads as a sentence.
            //
            // Instruments had to become takeable because of the reader who only
            // opens the Book late: their desk is the nightly braid, the Center
            // Page and the fuel log, with no spice anywhere on it, so a
            // spice-only rule left a night reader with a way out on six desks
            // out of eleven while a daytime reader got one on thirty-seven of
            // forty-two.
            func victimIndex(_ job: DeskJob) -> Int? {
                seated.last { index in
                    let page = picked[index]
                    return page.deskJob == job
                        && !page.isDeskMilestone
                        && !page.isReaderActionCommission
                        && page.payload.metadata["curatorPreparedArtifact"] != "true"
                }
            }
            guard let victim = victimIndex(.play) ?? victimIndex(.instrument) else { return }
            let capable = seat
                .withMetadata([Self.loopFloorMetadataKey: job.rawValue])
                .withResolvedPageCapabilities()
            if let intention {
                let previous = picked[victim]
                let role = BookSessionRole(
                    rawValue: previous.payload.metadata[BookSessionIntention.metadataRole] ?? ""
                ) ?? preferredRole
                // The replacement belongs to this same prepared act. Keeping
                // only its role would drop the sequential/conditional branch
                // and make a later leaf lose its place in the score.
                picked[victim] = BookPreparedExperimentScore.preparing(
                    intention.applying(to: capable, role: role),
                    intention: intention,
                    role: role,
                    actIndex: Int(previous.payload.metadata[BookPreparedExperimentScore.metadataActIndex] ?? "")
                        ?? victim / BookSessionRole.allCases.count,
                    contextKey: previous.payload.metadata[BookPreparedExperimentScore.metadataContextKey]
                        ?? preparedContextKey,
                    now: now
                )
            } else {
                picked[victim] = capable
            }
            pickedTypes.insert(seat.type)
            pickedSourceIDs.insert(seat.sourceID)
        }

        /// The day's feast, guaranteed.
        ///
        /// Every other floor in here defers its debt: the loop's way out, the
        /// mirror, the return beat all stand down on a hard day and come back
        /// tomorrow. A feast has no tomorrow to defer to. A full moon is
        /// available for one night and Samhain for one day a year, so a desk
        /// that quietly outranks it hasn't delayed the page, it has deleted it
        /// — the reader gets Samhain next year.
        ///
        /// So this is the one floor that does not negotiate. It still only
        /// promotes a candidate the adapters already produced, and it runs
        /// after composition like the others, so the Book keeps composing its
        /// own desk on all three hundred and fifty-odd ordinary days.
        ///
        /// It carries no hard-day rule, and neither does anything upstream of
        /// it any more: a feast is welcome on a heavy day, the grieving ones
        /// included.
        func placeFestivalFloor() {
            guard !picked.contains(where: { $0.type == .festival }) else { return }
            // Structural rules only. The ration caps — spice, debut, ask,
            // action — all exist to stop a *family* crowding the desk, and a
            // family that can appear once a year is not the thing they were
            // written about.
            //
            // `picked` is the authority here, not `pickedTypes`. Those sets
            // gain a type when a floor seats one and never lose the type the
            // floor displaced, so after any eviction they claim a family is on
            // a desk it is no longer on. The guard above already read `picked`
            // and found no feast; asking the sets as well only reinstated the
            // bug this floor exists to fix.
            guard let seat = selectionOrder.first(where: { $0.type == .festival })
            else { return }
            if picked.count < limit {
                add(seat)
                return
            }

            // The desk is full, so the feast takes a chair on the visible desk,
            // where the reader will actually meet it. Same order of preference
            // as the loop floor and the same protections: never a milestone,
            // never a finished commission, never a prepared artifact, and never
            // the nightly braid, which is the one page the reader is promised
            // every night.
            let visible = Array(picked.indices.prefix(visibleLimit))
            func victimIndex(_ job: DeskJob) -> Int? {
                visible.last { index in
                    let page = picked[index]
                    return page.deskJob == job
                        && page.type != .bookOfYou
                        && !page.isDeskMilestone
                        && !page.isReaderActionCommission
                        && page.payload.metadata["curatorPreparedArtifact"] != "true"
                }
            }
            guard let victim = victimIndex(.play)
                ?? victimIndex(.instrument)
                ?? victimIndex(.reprise)
                ?? victimIndex(.quiet)
            else { return }

            let capable = seat.withResolvedPageCapabilities()
            picked[victim] = intention == nil
                ? capable
                : BookSessionIntention.inheriting(
                    capable,
                    from: picked[victim],
                    role: BookSessionRole(
                        rawValue: picked[victim].payload.metadata[BookSessionIntention.metadataRole] ?? ""
                    ) ?? .horizon
                )
            pickedTypes.insert(seat.type)
            pickedSourceIDs.insert(seat.sourceID)
        }

        /// Logs arrive once per bell; a class or club arrives in its session.
        ///
        /// Fuel Log and Inner Weather were ordinary candidates, so they won a
        /// chair only when ranking happened to like them, and the loop floors
        /// took theirs first because a log is a tool the reader can reach for
        /// anyway. But a bell is a window: Dr. Vellum's plate-note and Dr.
        /// Inkrest's chart are open for hours and then they are not, and a log
        /// that did not make the desk in that time did not happen. The adapter
        /// already withdraws the candidate once the reader has logged that bell
        /// or the bell's occurrence has been served, so whatever is still in
        /// `allowed` is an occurrence that is owed.
        ///
        /// No hard-day rule, deliberately. The reader is allowed to name a
        /// heavy sky, and Inner Weather is the Page made for it.
        ///
        /// It runs once the whole desk is composed and promotes from
        /// `selectionOrder`. Exact occurrence history prevents repeated offers;
        /// a different bell or session does not inherit a type cooldown.
        func placeScheduledFloors() {
            for (offset, type) in [BookPageType.fuel, .mood, .academyClass, .theBleed].enumerated() {
                // Already somewhere on the bench is not the same as somewhere the
                // reader will open. The ranking was seating these at leaf 18 and
                // 21 of 27, and a floor that only asked "is it anywhere?" never
                // acted. The promise is about the published block, so a log that
                // is buried past it is brought forward, not left where it is.
                if let existing = picked.firstIndex(where: { $0.type == type }) {
                    guard existing >= blockLimit, blockLimit > visibleLimit else { continue }
                    let moved = picked.remove(at: existing)
                        .withMetadata([Self.logFloorMetadataKey: "true"])
                    let doorway = min(visibleLimit + offset, blockLimit - 1)
                    picked.insert(moved, at: min(doorway, picked.count))
                    continue
                }
                guard let seat = selectionOrder.first(where: {
                    $0.type == type && $0.hasScheduledCuratorAppearance
                })
                else { continue }
                let stamped = seat.withMetadata([Self.logFloorMetadataKey: "true"])
                // The log slips in at the head of the second trio and everything
                // behind it moves back a leaf. What falls off is the tail's
                // weakest unprotected Page, so no ranked Page loses its seat to
                // a log, it only waits one leaf longer.
                let doorway = min(picked.count, visibleLimit + offset)
                func bumped(_ index: Int) -> Bool {
                    let page = picked[index]
                    return !holdsItsChair(page)
                        && !page.isDeskMilestone
                        && !page.isReaderActionCommission
                        && !page.belongsToAuthoredIssue
                        && page.type != .bookOfYou
                        // A log the ranking already seated is as owed as one the
                        // floor seats.
                        && page.type != .fuel
                        && page.type != .mood
                        // The loop's way out is a beat the desk cannot get back.
                        && page.deskJob != .errand
                        && page.payload.metadata[Self.loopFloorMetadataKey] == nil
                        && page.payload.metadata["curatorPreparedArtifact"] != "true"
                }
                var dropped: SurfacePage?
                if picked.count >= limit {
                    // A desk no longer than its opening trio has no second
                    // trio to slip into.
                    guard limit > visibleLimit,
                          let tail = picked.indices.last(where: { $0 >= doorway && bumped($0) })
                    else { continue }
                    dropped = picked.remove(at: tail)
                }
                let capable = stamped.withResolvedPageCapabilities()
                let seated: SurfacePage
                if intention == nil {
                    seated = capable
                } else if let dropped {
                    seated = BookSessionIntention.inheriting(
                        capable,
                        from: dropped,
                        role: BookSessionRole(
                            rawValue: dropped.payload.metadata[BookSessionIntention.metadataRole] ?? ""
                        ) ?? .horizon
                    )
                } else {
                    seated = capable
                }
                picked.insert(seated, at: min(doorway, picked.count))
                pickedTypes.insert(seat.type)
                pickedSourceIDs.insert(seat.sourceID)
            }
        }

        func placeLoopFloors() {
            // The published block is three turns of the loop, not one. A reader
            // turning nine leaves should meet a way out in each trio rather than
            // once at the top and never again — the Curator used to compose only
            // the opening deliberately, so six of the nine leaves the reader
            // really turns through were arranged by rank alone.
            var lower = 0
            while lower < blockLimit {
                let upper = min(lower + 3, blockLimit)
                placeLoopFloor(
                    job: .errand,
                    in: lower..<upper,
                    preferredRole: .door,
                    seedSuffix: "|loop-way-out-\(lower)"
                )
                lower = upper
            }
            // The loop's last beat: the Book answering something the reader
            // actually wrote. Once per block, not once per trio — it answers one
            // specific sentence, and saying so three times is not three answers.
            // Only owed while the sentence is still warm, and paid by any return
            // reaching the desk, since serving one stamps its kind's history
            // forward past the keep.
            guard let keep = mood.unansweredKeep else { return }
            placeLoopFloor(
                job: .reprise,
                in: 0..<blockLimit,
                preferredRole: .echo,
                seedSuffix: "|loop-return-beat"
            ) { page in
                BookObservationLedger.evidencePageIDs(for: page).contains(keep.pageID)
            }
        }

        let belovedReservationRoll = intention.map {
            abs(($0.seed + "|beloved-first-refusal").stableHash.stableScramble % 4)
        }
        if let intention,
           belovedReservationRoll != 0,
           picked.count < visibleLimit {
            // Very high Belief gives one coherent favorite first refusal on an
            // ordinary slot. It is still absent when resting, disabled, gated,
            // incompatible with every session role, or displaced by promises
            // the Book has already earned the duty to keep.
            let belovedCandidates = selectionOrder
                .filter { page in
                    CuratorNoveltyPolicy.belief(for: page, preferences: preferences)
                        >= CuratorNoveltyPolicy.belovedBeliefThreshold
                        && BookSessionRole.allCases.contains(where: { role in
                            BookSessionComposer.roleFit(for: page, role: role, movement: intention.movement) > 0
                        })
                        && canAdd(page)
                }
            let belovedByType = Dictionary(grouping: belovedCandidates, by: \.type)
            // Each family's best belief and best score, read once rather than
            // once per comparison.
            let belovedRanks = belovedByType.mapValues { pages in
                (
                    belief: pages.map { CuratorNoveltyPolicy.belief(for: $0, preferences: preferences) }.max() ?? 0,
                    score: pages.map { totalScore(for: $0, preferences: preferences, mood: mood, now: now) }.max() ?? 0
                )
            }
            let belovedType = belovedByType.keys.max { leftType, rightType in
                let left = belovedRanks[leftType] ?? (belief: 0, score: 0)
                let right = belovedRanks[rightType] ?? (belief: 0, score: 0)
                if left.belief == right.belief {
                    if left.score == right.score {
                        return leftType.rawValue < rightType.rawValue
                    }
                    return left.score < right.score
                }
                return left.belief < right.belief
            }
            if let belovedType {
                // Belief first reserves the family. Then every eligible Page in
                // it (including its low-Belief surprises) receives the ordinary
                // second-stage exact-Page draw.
                let familyPages = selectionOrder.filter { page in
                    page.type == belovedType
                        && canAdd(page)
                        && BookSessionRole.allCases.contains(where: { role in
                            BookSessionComposer.roleFit(for: page, role: role, movement: intention.movement) > 0
                        })
                }
                let beloved = weightedOrder(
                    familyPages,
                    preferences: preferences,
                    mood: mood,
                    now: now,
                    intention: intention,
                    role: nil,
                    readerAliveness: readerAliveness,
                    alivenessFacets: alivenessFacets,
                    seed: intention.seed + "|beloved-page-detail"
                ).first
                if let beloved {
                    add(
                        beloved,
                        role: BookSessionComposer.preferredRole(for: beloved, movement: intention.movement)
                    )
                }
            }
        }
        if balancesVisibleDesk || intention != nil {
            if let intention, let selectionSeed {
                // A visible desk is a sentence before it is a taxonomy. Choose
                // one Door, Echo, and Horizon when honest candidates exist;
                // lane diversity remains the fallback rather than forcing an
                // unrelated card into a coherent session.
                for role in BookSessionRole.allCases {
                    guard picked.count < visibleLimit else { break }
                    guard !picked.contains(where: {
                        $0.payload.metadata[BookSessionIntention.metadataRole] == role.rawValue
                    }) else { continue }
                    if role == .door,
                       intention.movement == .shelter,
                       let rest = typeRepresentatives.first(where: { $0.type == .rest && canAdd($0) }) {
                        add(rest, role: .door)
                        continue
                    }
                    let eligibleRoleCandidates = selectionOrder.filter { canAdd($0) }
                    let roleOrder = weightedOrder(
                        eligibleRoleCandidates,
                        preferences: preferences,
                        mood: mood,
                        now: now,
                        intention: intention,
                        role: role,
                        branch: .current,
                        readerAliveness: readerAliveness,
                        alivenessFacets: alivenessFacets,
                        seed: selectionSeed + "|" + role.rawValue
                    )
                    if let page = roleOrder.first {
                        add(page, role: role, causalCandidates: eligibleRoleCandidates)
                    }
                }
                for page in typeRepresentatives where picked.count < visibleLimit && canAdd(page) { add(page) }
            } else {
                for lane in DeskLane.allCases {
                    guard picked.count < visibleLimit else { break }
                    guard !picked.contains(where: { $0.type.deskLane == lane }) else { continue }
                    // Covering an empty lane is a guarantee; taking only one
                    // piece of spice is a preference, and preferences yield to
                    // guarantees. Without this the cap could refuse the only
                    // Page that could have covered a lane, and the ladder would
                    // later fill the slot with a *better-ranked* Page from a
                    // lane already on the desk.
                    if let page = typeRepresentatives.first(where: {
                        $0.type.deskLane == lane && canAdd($0, fillingEmptyLane: true)
                    }) {
                        add(page)
                    }
                }
                for page in typeRepresentatives where picked.count < visibleLimit && canAdd(page) { add(page) }
                // Restore score order inside the visible trio, then append the
                // deep bench in rank order without displacing that trio.
                let rank = Dictionary(uniqueKeysWithValues: typeRepresentatives.enumerated().map { ($0.element.id, $0.offset) })
                picked.sort { (rank[$0.id] ?? 0) < (rank[$1.id] ?? 0) }
            }
        }
        placeLoopFloors()
        // Last, and after the loop floors, so a feast takes its chair from the
        // finished desk rather than from a desk still being reasoned about.
        placeFestivalFloor()

        if let intention, let selectionSeed {
            // The deep bench is not a heap of leftovers. Compose it as further
            // Door / Echo / Horizon acts under the same experiment, with a
            // Keep branch, a clean-refusal branch, then adaptive reserve. Each
            // Page receives its own dormant causal assignment now and activates
            // only if it actually reaches the visible desk.
            var actIndex = 1
            while picked.count < limit {
                let countBeforeAct = picked.count
                // Every act draws from the whole eligible pool, just like the
                // opening. A rank-truncated frontier made most of the folio a
                // fixed shortlist, and discarded exact-Page variety as well.
                for role in BookSessionRole.allCases {
                    guard picked.count < limit else { break }
                    let eligibleRoleCandidates = selectionOrder.filter { canAdd($0) }
                    guard !eligibleRoleCandidates.isEmpty else { break }
                    let branch = BookPreparedExperimentScore.branch(forActIndex: actIndex)
                    let roleOrder = weightedOrder(
                        eligibleRoleCandidates,
                        preferences: preferences,
                        mood: mood,
                        now: now,
                        intention: intention,
                        role: role,
                        branch: branch,
                        readerAliveness: readerAliveness,
                        alivenessFacets: alivenessFacets,
                        seed: "\(selectionSeed)|prepared-act-\(actIndex)|\(branch.rawValue)|\(role.rawValue)"
                    )
                    guard let page = roleOrder.first else { continue }
                    add(
                        page,
                        role: role,
                        causalCandidates: eligibleRoleCandidates,
                        actIndex: actIndex
                    )
                }
                guard picked.count > countBeforeAct else { break }
                // Each newly composed trio needs its own way out. Applying
                // floors only before this loop saw the opening, not the
                // deeper leaves that had yet to be composed.
                if countBeforeAct < blockLimit { placeLoopFloors() }
                actIndex += 1
            }
        } else {
            for page in typeRepresentatives where canAdd(page) {
                add(page)
                if picked.count <= blockLimit,
                   picked.count.isMultiple(of: 3) || picked.count == blockLimit {
                    placeLoopFloors()
                }
            }
        }

        // MARK: The furnishing invariant
        //
        // The desk is never shorter than its material allows for reasons that
        // are only preferences.
        //
        // Four separate bugs have had exactly this shape: a sensible cap,
        // written as a hard rule, quietly handing the reader a one-card desk.
        // The cooldown fallback that only fired at zero; the mirror floor that
        // outranked kindness; the composition limit and the one-ask cap
        // starving a young library. Patching them one at a time only waits for
        // the fifth, so every preference cap now yields here, in a fixed order
        // of how much character it costs to give up.
        //
        // Two things never yield, and both are correctness rather than taste:
        // no duplicate type or source family on one desk, and the high-pressure
        // attempt gate: relaxing that would corrupt the counterfactual it
        // exists to protect, which is the one cap with a principled reason to
        // starve a desk rather than bend.
        for level in DeskCapRelaxation.escalation {
            guard picked.count < visibleLimit else { break }
            let before = picked.count
            relaxation = level
            for page in typeRepresentatives where canAdd(page) { add(page) }
            // Stop as soon as a level buys nothing; the shortfall is material,
            // not taste, and a shorter desk is the honest answer.
            if picked.count == before, level == DeskCapRelaxation.escalation.last { break }
        }
        relaxation = .none

        // The ration on Pages about the Book decides where one sits, not
        // whether it stays in the reserve at all. Selection is a single pass in
        // rank order, so a Page the ration stepped over would otherwise be gone
        // from the bench entirely — and the bench is what later refills draw
        // on. Anything passed over is appended behind the published block,
        // where it is still reachable and still meets the ration again on
        // whatever desk it is eventually published into.
        if picked.count < limit {
            withBookSelfTalkRationLifted {
                for page in typeRepresentatives where canAdd(page) { add(page) }
            }
        }

        // The reserve behind the published block. One Page per type is a rule
        // about the nine leaves the reader turns through; it was also thinning
        // the bench behind them to sixteen or seventeen Pages, so a reader who
        // asked to go deeper met the end of it within one pull and was handed
        // the same fixed cupboard every time. Behind the block a type may
        // appear again, up to three times, but only as different content: the
        // second Believing is another Believing, not the first one twice.
        // Runs whenever the bench is short, including a block that came up
        // short because few types had anything unseen: that is exactly when a
        // second Page of a type beats a gap.
        //
        // The densities over the block (one ask per three leaves, and so on)
        // stop applying once the block is full, but a single pass in rank order
        // has already walked past whatever they turned away. So the pass goes
        // round again while it's still finding Pages: an ask stepped over at
        // leaf five gets its second look at leaf ten. Measured: every unseen
        // Help & Tips Page was an ask by the eleventh round, and the bench lost
        // the whole family to one pass.
        if picked.count < limit {
            var perType: [BookPageType: Int] = [:]
            for page in picked { perType[page.type, default: 0] += 1 }
            var seenContent = Set(picked.map(\.curatorContentNoveltyKey))
            var grew = true
            while grew, picked.count < limit {
                grew = false
                for page in selectionOrder where picked.count < limit {
                    guard !picked.contains(where: { $0.id == page.id }),
                          perType[page.type, default: 0] < Self.reserveSiblingsPerType,
                          !seenContent.contains(page.curatorContentNoveltyKey),
                          canAdd(page, allowingSiblingContent: true)
                    else { continue }
                    seenContent.insert(page.curatorContentNoveltyKey)
                    perType[page.type, default: 0] += 1
                    add(page)
                    grew = true
                }
            }
        }

        // Last of all, once the bench is full: a log placed earlier spends a
        // chair the bench would have given to a way out. Here it can only
        // swap, and the Pages that cannot be swapped are named in the floor.
        // Seating a second log ahead of the first can push the first back out
        // of the block, so the floor goes round once more to settle them.
        for _ in 0..<2 { placeScheduledFloors() }

        return picked
            .enumerated()
            .map { offset, page in RankedSurfacePage(page: page, rank: offset + 1) }
    }

    /// Private diagnostics for answering “why am I seeing this again?” without
    /// exporting reader data or changing the ranking result.
    static func candidateTrace(
        from candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences = .none,
        mood: CuratorMood = .neutral,
        now: Date = Date(),
        intention: BookSessionIntention? = nil
    ) -> [CuratorCandidateTrace] {
        candidates.map { page in
            let preferenceAllowed = preferences.allows(page)
            let moodAllowed = mood.allows(page)
            let capability = page.pageCapabilities
            let capabilityAllowed = capability.isEligible(in: mood)
            let noveltyAllowed = CuratorNoveltyPolicy.allowsAutomaticSurface(
                page,
                history: mood.surfaceHistory,
                preferences: preferences,
                now: now
            )
            let rejection: String?
            if !preferenceAllowed {
                rejection = "dismissed-or-disabled"
            } else if !moodAllowed {
                rejection = "reader-evidence-requirements-unmet"
            } else if !capabilityAllowed {
                rejection = "capability-requirements-unmet"
            } else if !noveltyAllowed {
                rejection = "exact-repeat-resting"
            } else {
                rejection = nil
            }
            return CuratorCandidateTrace(
                surfaceID: page.id,
                sourceID: page.sourceID,
                type: page.type,
                lane: page.type.deskLane,
                totalScore: totalScore(for: page, preferences: preferences, mood: mood, now: now),
                belief: CuratorNoveltyPolicy.belief(for: page, preferences: preferences),
                beliefSelectionMultiplier: preferences.beliefSelectionMultiplier(for: page),
                capabilitySignature: capability.signature,
                capabilityEffort: capability.effort,
                capabilityReach: capability.reach,
                capabilityFitMultiplier: capability.selectionMultiplier(
                    mood: mood,
                    movement: intention?.movement,
                    role: intention.map { BookSessionComposer.preferredRole(for: page, movement: $0.movement) }
                ),
                capabilityAllowed: capabilityAllowed,
                movement: intention?.movement,
                intentionFit: intention.map { BookSessionComposer.intentionFit(for: page, movement: $0.movement) } ?? 0,
                preferredRole: intention.map { BookSessionComposer.preferredRole(for: page, movement: $0.movement) },
                isNewType: CuratorNoveltyPolicy.isNewType(page, history: mood.surfaceHistory),
                isNewSource: CuratorNoveltyPolicy.isNewSource(page, history: mood.surfaceHistory),
                isNewContent: CuratorNoveltyPolicy.isNewContent(page, history: mood.surfaceHistory),
                rejection: rejection
            )
        }
    }

    private static func totalScore(
        for page: SurfacePage,
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        now: Date
    ) -> Int {
        preferences.adjustedScore(for: page)
            + mood.adjustment(for: page, now: now)
            + CuratorNoveltyPolicy.adjustment(
                for: page,
                history: mood.surfaceHistory,
                preferences: preferences,
                now: now
            )
    }

    /// A deterministic two-stage weighted permutation. Page types race first;
    /// then the concrete Pages inside each type race for the right to represent
    /// that family. Variant count therefore never increases a type's chance of
    /// being chosen, while every eligible individual Page keeps nonzero odds.
    private static func weightedOrder(
        _ pages: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        now: Date,
        intention: BookSessionIntention,
        role: BookSessionRole?,
        branch: BookPreparedExperimentBranch = .current,
        readerAliveness: ReaderAlivenessModel,
        alivenessFacets: Set<String>,
        seed: String
    ) -> [SurfacePage] {
        // Duplicate renderings of the same readable Page are one candidate,
        // not extra tickets in the within-type race.
        var seenContent = Set<String>()
        let indexed = pages.enumerated().compactMap { offset, page -> (offset: Int, page: SurfacePage)? in
            guard seenContent.insert(page.curatorContentNoveltyKey).inserted else { return nil }
            return (offset, page)
        }
        // A Page's selection weight is a fact about that Page under this
        // session — it cannot change while the race is being run. Drawn once
        // here, because reading it inside the comparators meant recomputing
        // belief, mood, intention fit and aliveness for the same Page on every
        // single comparison.
        let weighted = indexed.map { entry in
            (
                offset: entry.offset,
                page: entry.page,
                weight: selectionWeight(
                    for: entry.page,
                    preferences: preferences,
                    mood: mood,
                    now: now,
                    intention: intention,
                    role: role,
                    branch: branch,
                    readerAliveness: readerAliveness,
                    alivenessFacets: alivenessFacets
                )
            )
        }
        let families = Dictionary(grouping: weighted, by: { $0.page.type })
        var typeRaces: [BookPageType: Double] = [:]
        for (type, variants) in families {
            typeRaces[type] = BookSessionDirector.weightedRace(
                seed: "\(seed)|page-type|\(type.rawValue)",
                weight: variants.map(\.weight).max() ?? 0.0001
            )
        }
        let orderedTypes = families.keys.sorted { leftType, rightType in
            let leftRace = typeRaces[leftType] ?? 0.0001
            let rightRace = typeRaces[rightType] ?? 0.0001
            if leftRace == rightRace { return leftType.rawValue < rightType.rawValue }
            return leftRace < rightRace
        }
        return orderedTypes.compactMap { type -> SurfacePage? in
            guard let variants = families[type] else { return nil }
            let detailSeed = seed + "|page-detail|" + type.rawValue
            return variants
                .map { variant in
                    (
                        offset: variant.offset,
                        page: variant.page,
                        race: selectionRace(
                            for: variant.page,
                            originalOffset: variant.offset,
                            weight: variant.weight,
                            seed: detailSeed
                        )
                    )
                }
                .min { left, right in
                    if left.race == right.race { return left.offset < right.offset }
                    return left.race < right.race
                }?.page
        }
    }

    /// The ticket one Page draws in its family's race. The weight is passed in
    /// rather than computed here so a family of variants pays for its weights
    /// once, not once per comparison.
    private static func selectionRace(
        for page: SurfacePage,
        originalOffset: Int,
        weight: Double,
        seed: String
    ) -> Double {
        BookSessionDirector.weightedRace(
            seed: "\(seed)|\(page.sourceID)|\(page.curatorContentNoveltyKey)|\(originalOffset)",
            weight: weight
        )
    }

    private static func selectionWeight(
        for page: SurfacePage,
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        now: Date,
        intention: BookSessionIntention,
        role: BookSessionRole?,
        branch: BookPreparedExperimentBranch,
        readerAliveness: ReaderAlivenessModel,
        alivenessFacets: Set<String>
    ) -> Double {
        let score = totalScore(for: page, preferences: preferences, mood: mood, now: now)
        let scoreWeight = max(0.2, min(2.4, 1.0 + Double(score - 60) / 80.0))
        let intentionPoints = BookSessionComposer.intentionFit(for: page, movement: intention.movement)
        let intentionWeight = 0.35 + Double(max(0, intentionPoints)) / 18.0
        let rolePoints = role.map {
            BookSessionComposer.roleFit(for: page, role: $0, movement: intention.movement)
        } ?? 0
        let roleWeight = role == nil ? 1.0 : max(0.18, 0.35 + Double(max(0, rolePoints)) / 18.0)
        let beliefWeight = preferences.beliefSelectionMultiplier(for: page)
        let intimateFacets = ReaderAlivenessCurationContext.addingSurfaceFacets(alivenessFacets, page: page)
        let alivenessWeight = readerAliveness.curationMultiplier(
            movement: intention.movement,
            sourceID: page.sourceID,
            currentFacets: intimateFacets,
            now: now
        )
        let contextKey = ReaderAlivenessCurationContext.contextKey(alivenessFacets)
        let causalWeight = role.map {
            readerAliveness.causalUpliftMultiplier(
                movement: intention.movement,
                role: $0,
                sourceID: page.sourceID,
                contextKey: contextKey,
                now: now
            )
        } ?? 1
        let capability = page.pageCapabilities
        let capabilityWeight = capability.selectionMultiplier(
            mood: mood,
            movement: intention.movement,
            role: role
        )
        let branchWeight = capability.branchMultiplier(for: branch)
        return max(
            0.0001,
            scoreWeight * intentionWeight * roleWeight * beliefWeight * alivenessWeight
                * causalWeight * capabilityWeight * branchWeight
        )
    }

    private static func causalReceipt(
        for selected: SurfacePage,
        among candidates: [SurfacePage],
        preferences: CuratorSurfacePreferences,
        mood: CuratorMood,
        now: Date,
        intention: BookSessionIntention,
        role: BookSessionRole,
        branch: BookPreparedExperimentBranch,
        readerAliveness: ReaderAlivenessModel,
        alivenessFacets: Set<String>
    ) -> CausalCurationReceipt? {
        let contextKey = ReaderAlivenessCurationContext.contextKey(alivenessFacets)
        let weightedPages = candidates.map { page -> (page: SurfacePage, candidate: CausalCurationCandidate) in
            let armID = causalArmID(
                for: page,
                intention: intention,
                role: role,
                branch: branch,
                contextKey: contextKey
            )
            return (page, CausalCurationCandidate(
                sourceID: page.sourceID,
                armID: armID,
                weight: selectionWeight(
                    for: page,
                    preferences: preferences,
                    mood: mood,
                    now: now,
                    intention: intention,
                    role: role,
                    branch: branch,
                    readerAliveness: readerAliveness,
                    alivenessFacets: alivenessFacets
                )
            ))
        }
        // Collapse duplicate renderings of the same semantic Page, never all
        // variants of a source. Page types receive one family weight (their
        // strongest currently eligible offering), then the exact variants race
        // only inside the chosen family.
        let byArm = Dictionary(grouping: weightedPages, by: { $0.candidate.armID })
        let uniquePages = byArm.values.compactMap { duplicates in
            duplicates.max { $0.candidate.weight < $1.candidate.weight }
        }
        let weighted = uniquePages.map(\.candidate).sorted { $0.armID < $1.armID }
        let chosenArmID = causalArmID(
            for: selected,
            intention: intention,
            role: role,
            branch: branch,
            contextKey: contextKey
        )
        guard weighted.count >= 2,
              let chosen = weighted.first(where: { $0.armID == chosenArmID }) else { return nil }
        let byType = Dictionary(grouping: uniquePages, by: { $0.page.type })
        let typeWeights = byType.mapValues { variants in
            variants.map { max(0, $0.candidate.weight) }.max() ?? 0
        }
        let totalTypeWeight = typeWeights.values.reduce(0, +)
        let chosenTypeWeight = typeWeights[selected.type] ?? 0
        let chosenTypePages = byType[selected.type] ?? []
        let withinTypeTotal = chosenTypePages.reduce(0) { $0 + max(0, $1.candidate.weight) }
        guard totalTypeWeight > 0, chosenTypeWeight > 0, withinTypeTotal > 0 else { return nil }
        let typePropensity = chosenTypeWeight / totalTypeWeight
        let pagePropensity = max(0, chosen.weight) / withinTypeTotal
        let overallPropensity = typePropensity * pagePropensity
        let pressureCost = selected.pageCapabilities.pressureCost
        let idSeed = "\(intention.id)|\(role.rawValue)|\(chosenArmID)|\(contextKey)"
        return CausalCurationReceipt(
            id: "causal-\(abs(idSeed.stableHash))",
            policyVersion: CausalCurationReceipt.currentPolicyVersion,
            sessionID: intention.id,
            movement: intention.movement,
            role: role,
            chosenSourceID: selected.sourceID,
            chosenArmID: chosenArmID,
            contextKey: contextKey,
            propensity: max(0.000_001, min(1, overallPropensity)),
            candidates: weighted,
            pressureCost: pressureCost,
            selectedAt: now,
            movementReceipt: intention.causalMovementReceipt,
            chosenType: selected.type,
            typePropensity: max(0.000_001, min(1, typePropensity)),
            pagePropensityWithinType: max(0.000_001, min(1, pagePropensity)),
            pageCandidateCountWithinType: chosenTypePages.count
        )
    }

    private static func causalArmID(
        for page: SurfacePage,
        intention: BookSessionIntention,
        role: BookSessionRole,
        branch: BookPreparedExperimentBranch,
        contextKey: String
    ) -> String {
        "\(intention.movement.rawValue)-\(role.rawValue)-\(branch.rawValue)-\(page.type.rawValue)-\(page.curatorContentNoveltyKey)-\(contextKey)"
            .readerLearningNormalizedTag
    }

    private static func unique(_ pages: [SurfacePage]) -> [SurfacePage] {
        var seen = Set<String>()
        return pages.filter { page in
            let keys = page.curatorDeskExclusionKeys
            guard keys.isDisjoint(with: seen) else { return false }
            seen.formUnion(keys)
            return true
        }
    }

    /// The desk's stability contract: cards the reader is looking at stay
    /// where they are. Only the reader removes a card (keeping it or swiping
    /// it away), and only that slot refills: a background rebuild never
    /// reorders, evicts, or wholesale-replaces the shown desk. This matters
    /// because dozens of state changes bump `surfaceRefreshDate` (foregrounding,
    /// archive reloads, belief ticks, pack changes…), the curator's rank is
    /// time-sensitive, and adapters rotate cadence slots through their ids:
    /// so a naive rebuild reshuffles the desk constantly.
    ///
    /// A rebuild may still:
    ///   - refresh a shown card's content in place when the same logical slot
    ///     (`deskSlotKey`) comes back with changed content, and
    ///   - fill genuinely empty desk slots from the fresh curation order.
    /// Compose the published block as repeated Door / Echo / Horizon acts.
    ///
    /// The Curator has always known this rhythm — a way in, the Book reflecting
    /// something back, then the world beyond — and it already composed the deep
    /// bench that way. The head of the block never got it: after selection,
    /// `picked` was re-sorted into score order, so the reader met three Pages
    /// ranked by score and then six arranged as acts. One block, two different
    /// ideas of what order means.
    ///
    /// That mattered less when three cards sat on a desk and the reader chose
    /// where to look. Turning one leaf at a time, order *is* the experience, so
    /// the whole block keeps one rhythm.
    ///
    /// This reorders only. Membership, rank, and every cap the Curator applied
    /// during selection are left exactly as they were: within a single beat the
    /// better-ranked Page still wins, and no Page is added, dropped, or
    /// re-scored. Roles the Curator already stamped are honoured; anything
    /// unstamped is fitted with the same `roleFit` the Curator uses, under the
    /// movement the block itself is carrying.
    static func readingArc(_ pages: [SurfacePage]) -> [SurfacePage] {
        guard pages.count > 2 else { return pages }

        // Every Page in a block belongs to one session, so the first intention
        // found speaks for all of them. Without one there is no movement to fit
        // against, and only stamped roles can be trusted.
        let movement = pages.lazy.compactMap { BookSessionIntention.read(from: $0)?.movement }.first

        // A block with neither a movement nor a stamped role has no rhythm to
        // compose — an unranked evergreen fallback, or a first-run sequence that
        // never went through session composition. Lane spacing is then the best
        // variety available, so hand over rather than shuffling to no purpose.
        guard movement != nil || pages.contains(where: { $0.preparedExperimentRole != nil }) else {
            return readingSequence(pages)
        }

        func role(of page: SurfacePage) -> BookSessionRole? {
            if let stamped = page.preparedExperimentRole { return stamped }
            guard let movement else { return nil }
            return BookSessionComposer.preferredRole(for: page, movement: movement)
        }

        var remaining = Array(pages.enumerated())
        var ordered: [SurfacePage] = []

        while !remaining.isEmpty {
            for beat in BookSessionRole.allCases {
                guard !remaining.isEmpty else { break }

                // Prefer a Page that wants this beat. Among those, rank decides.
                let wanted = remaining.first(where: { role(of: $0.element) == beat })
                // Otherwise let the movement say which of the survivors comes
                // closest, so a thin block still moves through the rhythm rather
                // than collapsing back into a ranked list.
                let fitted: (offset: Int, element: SurfacePage)? = movement.flatMap { movement in
                    remaining.max {
                        let left = BookSessionComposer.roleFit(for: $0.element, role: beat, movement: movement)
                        let right = BookSessionComposer.roleFit(for: $1.element, role: beat, movement: movement)
                        // Ties fall to the better-ranked Page: `max` keeps the
                        // later element on equality, so invert on a tie.
                        return left == right ? $0.offset > $1.offset : left < right
                    }
                }

                let chosen = wanted ?? fitted ?? remaining[0]
                remaining.removeAll { $0.offset == chosen.offset }
                ordered.append(chosen.element)
            }
        }

        return ordered
    }

    /// Space same-lane Pages apart along the block the reader turns through.
    ///
    /// The three-card desk needed variety to be visible *at a glance*, so lane
    /// balance was a property of a set: one outward, one fiction, one other,
    /// all on screen together. The folio shows one leaf at a time, so no reader
    /// ever sees two Pages at once and lane collision cannot be seen at all.
    /// What they feel instead is monotony *across turns* — which the old rule
    /// never governed, because it only ever covered the visible three.
    ///
    /// So variety becomes a run-length rule over the whole published block. The
    /// opening Page is never moved: it is the reader's entire first impression,
    /// and rank chose it. After that, a Page that would extend a same-lane run
    /// past `maxRun` yields to the best-ranked Page of another lane. Rank order
    /// is otherwise preserved, so this spaces the block without re-ranking it.
    ///
    /// Spacing runs on the Page's job in the loop as well as its lane: after
    /// the jobs were named, "three errands then three pieces of spice" was a
    /// monotony lane balance could not see, because an errand and a quotation
    /// can share a lane.
    ///
    /// Pages about the Book itself get a stricter rule than lane spacing can
    /// give them: never two in a row, at all. They are scattered across all
    /// three lanes, so lane spacing happily seats `.bookRemembered` next to
    /// `.bookAside` while the reader turns two leaves of the Book discussing
    /// itself. When both reliefs are wanted and no single Page offers both,
    /// breaking up the self-talk wins — it is the repetition with a voice.
    static func readingSequence(
        _ pages: [SurfacePage],
        maxRun: Int = 2
    ) -> [SurfacePage] {
        guard pages.count > 2, maxRun >= 1 else { return pages }

        var remaining = pages
        var ordered: [SurfacePage] = [remaining.removeFirst()]
        var currentLane = ordered[0].type.deskLane
        var currentJob = ordered[0].deskJob
        var laneRun = 1
        var jobRun = 1

        while !remaining.isEmpty {
            // What the block would like from the next leaf, most important
            // first. Each want is given up in turn when nothing left can
            // satisfy them all, so the strongest one survives longest.
            var wants: [(SurfacePage) -> Bool] = []
            if ordered[ordered.count - 1].type.speaksOfItself {
                wants.append { !$0.type.speaksOfItself }
            }
            if jobRun >= maxRun {
                wants.append { $0.deskJob != currentJob }
            }
            if laneRun >= maxRun {
                wants.append { $0.type.deskLane != currentLane }
            }

            var pickIndex = 0
            while !wants.isEmpty {
                if let relief = remaining.firstIndex(where: { page in
                    wants.allSatisfy { $0(page) }
                }) {
                    pickIndex = relief
                    break
                }
                // Nothing can satisfy every want. Give up the least important
                // one and ask again; if they all go, rank wins, because the
                // spacing simply is not available in what is left.
                wants.removeLast()
            }

            let next = remaining.remove(at: pickIndex)
            if next.type.deskLane == currentLane {
                laneRun += 1
            } else {
                currentLane = next.type.deskLane
                laneRun = 1
            }
            if next.deskJob == currentJob {
                jobRun += 1
            } else {
                currentJob = next.deskJob
                jobRun = 1
            }
            ordered.append(next)
        }

        return ordered
    }

    static func stabilizedDeskOrder(
        previous: [SurfacePage],
        rebuilt: [SurfacePage],
        limit: Int = 3
    ) -> [SurfacePage] {
        guard !previous.isEmpty else { return Array(rebuilt.prefix(limit)) }

        let previousKeys = previous.map(\.deskSlotKey)
        // Duplicate slot keys (possible on paths that bypass the curator,
        // like the first-run sequence) make in-place matching ambiguous:
        // hold the shown desk untouched rather than guess.
        guard Set(previousKeys).count == previousKeys.count else { return previous }

        // An armed magic moment is the one deliberate exception to desk
        // stability. It should feel like a page the Book tucked in, not a
        // candidate waiting invisibly behind three familiar cards. Never
        // interrupt another milestone or evict the evening braid; when an
        // ordinary slot is available, let the earned reveal arrive on top.
        if limit > 0,
           let magic = rebuilt.first(where: { $0.payload.metadata["magicMoment"] == "true" }),
           !previous.contains(where: { shown in
               shown.id == magic.id
                   || (shown.payload.metadata["observationKey"]?.nonEmpty != nil
                       && shown.payload.metadata["observationKey"] == magic.payload.metadata["observationKey"])
           }),
           !previous.contains(where: { $0.payload.metadata["firstReading"] == "true" }) {
            var survivors = previous
            let conflictingIndex = survivors.lastIndex(where: {
                !$0.curatorDeskExclusionKeys.isDisjoint(with: magic.curatorDeskExclusionKeys)
            })
            let victimIndex = conflictingIndex ?? (survivors.count >= limit
                ? injectionVictimIndex(in: survivors, preferringLane: magic.type.deskLane)
                : nil)

            if let victimIndex,
               !survivors[victimIndex].isDeskMilestone,
               survivors[victimIndex].type != .bookOfYou {
                survivors.remove(at: victimIndex)
                var desk = [magic]
                var occupiedSlots: Set<String> = [magic.deskSlotKey]
                var occupiedKeys = Set(magic.curatorDeskExclusionKeys)
                for candidate in survivors + rebuilt where desk.count < limit {
                    guard !occupiedSlots.contains(candidate.deskSlotKey),
                          candidate.curatorDeskExclusionKeys.isDisjoint(with: occupiedKeys)
                    else { continue }
                    desk.append(candidate)
                    occupiedSlots.insert(candidate.deskSlotKey)
                    occupiedKeys.formUnion(candidate.curatorDeskExclusionKeys)
                }
                return desk
            } else if survivors.count < limit {
                return Array(([magic] + survivors).prefix(limit))
            }
        }

        let rebuiltByKey = Dictionary(
            rebuilt.map { ($0.deskSlotKey, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var desk = previous.map { shown -> SurfacePage in
            // All authored narrative scenes share one source/type slot. A
            // quick launch can publish one scene, record its delivery, then
            // enrich the bench with a different scene in that same slot.
            // Keep the encounter already placed in the reader's binding.
            if shown.payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true" {
                return shown
            }
            guard let fresh = rebuiltByKey[shown.deskSlotKey] else { return shown }
            return fresh.contentMatches(shown) ? shown : fresh
        }

        // Fill only genuinely empty slots; shown cards keep their places.
        var occupiedSlots = Set(desk.map(\.deskSlotKey))
        var occupiedKeys = Set(desk.flatMap(\.curatorDeskExclusionKeys))
        for candidate in rebuilt where desk.count < limit {
            guard !occupiedSlots.contains(candidate.deskSlotKey),
                  candidate.curatorDeskExclusionKeys.isDisjoint(with: occupiedKeys)
            else { continue }
            desk.append(candidate)
            occupiedSlots.insert(candidate.deskSlotKey)
            occupiedKeys.formUnion(candidate.curatorDeskExclusionKeys)
        }
        return desk
    }

    /// Launch enrichment's merge into a desk already in the reader's hands.
    /// A Page in `frozenIDs` (a leaf the reader has had in front of them, or
    /// one they opened, passed, or are writing into) keeps exactly what they
    /// met, in its place. Only leaves still ahead of the reader take the richer
    /// curation, so the deck never visibly reshuffles: a better Page for leaf
    /// seven simply becomes the Page they meet when they turn to it. An earned
    /// magic moment is tucked in as the next unseen leaf, never over a seen one.
    static func upgradingUnseenLeaves(
        previous: [SurfacePage],
        rebuilt: [SurfacePage],
        frozenIDs: Set<String>,
        limit: Int = 3
    ) -> [SurfacePage] {
        guard !previous.isEmpty else { return Array(rebuilt.prefix(limit)) }
        let previousKeys = previous.map(\.deskSlotKey)
        guard Set(previousKeys).count == previousKeys.count else { return previous }

        let isFrozen: (SurfacePage) -> Bool = { frozenIDs.contains($0.id) }
        let rebuiltByKey = Dictionary(
            rebuilt.map { ($0.deskSlotKey, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var desk = previous
        for index in desk.indices {
            let shown = desk[index]
            guard !isFrozen(shown),
                  shown.payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] != "true",
                  let fresh = rebuiltByKey[shown.deskSlotKey],
                  !fresh.contentMatches(shown) else { continue }
            // The upgrade must not echo a Page elsewhere on the desk.
            let othersKeys = Set(desk.indices.filter { $0 != index }
                .flatMap { desk[$0].curatorDeskExclusionKeys })
            guard fresh.curatorDeskExclusionKeys.isDisjoint(with: othersKeys) else { continue }
            desk[index] = fresh
        }

        // Everything after the last frozen leaf is still ahead of the reader.
        let aheadStart = (desk.lastIndex(where: isFrozen) ?? -1) + 1
        if limit > 0,
           let magic = rebuilt.first(where: { $0.payload.metadata["magicMoment"] == "true" }),
           !desk.contains(where: { shown in
               shown.id == magic.id
                   || (shown.payload.metadata["observationKey"]?.nonEmpty != nil
                       && shown.payload.metadata["observationKey"] == magic.payload.metadata["observationKey"])
           }),
           !desk.contains(where: { $0.payload.metadata["firstReading"] == "true" }) {
            let conflictingIndex = desk.lastIndex(where: {
                !$0.curatorDeskExclusionKeys.isDisjoint(with: magic.curatorDeskExclusionKeys)
            })
            var victimIndex: Int?
            var mayEnter = true
            if let conflictingIndex {
                // Echoing a leaf the reader has seen is worse than waiting on
                // the bench for the next round.
                if conflictingIndex >= aheadStart { victimIndex = conflictingIndex } else { mayEnter = false }
            } else if desk.count >= limit, aheadStart < desk.count {
                victimIndex = injectionVictimIndex(
                    in: Array(desk[aheadStart...]),
                    preferringLane: magic.type.deskLane
                ).map { $0 + aheadStart }
            }
            if mayEnter, let victimIndex,
               !desk[victimIndex].isDeskMilestone,
               desk[victimIndex].type != .bookOfYou {
                desk.remove(at: victimIndex)
                desk.insert(magic, at: min(aheadStart, desk.count))
            } else if mayEnter, conflictingIndex == nil, desk.count < limit {
                desk.insert(magic, at: min(aheadStart, desk.count))
            }
        }

        // Fill only genuinely empty slots, at the back; seen leaves never move.
        var occupiedSlots = Set(desk.map(\.deskSlotKey))
        var occupiedKeys = Set(desk.flatMap(\.curatorDeskExclusionKeys))
        for candidate in rebuilt where desk.count < limit {
            guard !occupiedSlots.contains(candidate.deskSlotKey),
                  candidate.curatorDeskExclusionKeys.isDisjoint(with: occupiedKeys)
            else { continue }
            desk.append(candidate)
            occupiedSlots.insert(candidate.deskSlotKey)
            occupiedKeys.formUnion(candidate.curatorDeskExclusionKeys)
        }
        return Array(desk.prefix(max(limit, 0)))
    }

    /// Gives one newly timely Page the top of an untouched desk without
    /// sacrificing promises or stacking asks. Callers must enforce the
    /// untouched-desk condition; a reader who has already begun choosing keeps
    /// the encounter exactly as met and receives this Page from the bench at
    /// the next vacancy instead.
    static func insertingLiveOpportunityIntoUntouchedDesk(
        previous: [SurfacePage],
        rebuilt: [SurfacePage],
        limit: Int = 3
    ) -> [SurfacePage] {
        guard limit > 0,
              let opportunity = rebuilt.first(where: \.isLiveOpportunityInterruptTarget),
              !previous.contains(where: { $0.id == opportunity.id }),
              !previous.contains(where: { $0.payload.metadata["firstRunStep"] != nil }) else {
            return stabilizedDeskOrder(previous: previous, rebuilt: rebuilt, limit: limit)
        }

        let protected: (SurfacePage) -> Bool = { holdsItsChair($0) }
        var survivors = Array(previous.prefix(limit)).filter { $0.id != opportunity.id }
        let conflictingIndex = survivors.lastIndex(where: {
            !protected($0)
                && ($0.type == opportunity.type
                    || $0.sourceID == opportunity.sourceID
                    || !$0.curatorDeskExclusionKeys.isDisjoint(with: opportunity.curatorDeskExclusionKeys))
        })
        let pressureIndex = opportunity.spendsCuratorActionBudget
            ? survivors.lastIndex(where: { !protected($0) && $0.spendsCuratorActionBudget })
            : (opportunity.spendsCuratorAskBudget
                ? survivors.lastIndex(where: { !protected($0) && $0.spendsCuratorAskBudget })
                : nil)
        let victimIndex = conflictingIndex
            ?? pressureIndex
            ?? (survivors.count >= limit
                ? injectionVictimIndex(in: survivors, preferringLane: opportunity.type.deskLane)
                : nil)

        if let victimIndex {
            guard !protected(survivors[victimIndex]) else {
                return stabilizedDeskOrder(previous: previous, rebuilt: rebuilt, limit: limit)
            }
            survivors.remove(at: victimIndex)
        } else if survivors.count >= limit {
            // A completely protected desk is stronger than timeliness. The
            // opportunity remains first in the prepared bench instead.
            return stabilizedDeskOrder(previous: previous, rebuilt: rebuilt, limit: limit)
        }

        var desk = [opportunity]
        var occupiedSlots: Set<String> = [opportunity.deskSlotKey]
        var occupiedKeys = Set(opportunity.curatorDeskExclusionKeys)
        var actionCount = opportunity.spendsCuratorActionBudget ? 1 : 0
        var askCount = opportunity.spendsCuratorAskBudget ? 1 : 0
        for candidate in survivors + rebuilt where desk.count < limit {
            guard candidate.id != opportunity.id,
                  !occupiedSlots.contains(candidate.deskSlotKey),
                  candidate.curatorDeskExclusionKeys.isDisjoint(with: occupiedKeys),
                  !candidate.spendsCuratorActionBudget || actionCount == 0,
                  !candidate.spendsCuratorAskBudget || askCount == 0 else { continue }
            desk.append(candidate)
            occupiedSlots.insert(candidate.deskSlotKey)
            occupiedKeys.formUnion(candidate.curatorDeskExclusionKeys)
            if candidate.spendsCuratorActionBudget { actionCount += 1 }
            if candidate.spendsCuratorAskBudget { askCount += 1 }
        }
        return desk
    }

    struct DeskRetirementResolution {
        var pages: [SurfacePage]
        var replacementIDByRetiringID: [String: String]

        func replacesAll(_ retiringIDs: Set<String>) -> Bool {
            !retiringIDs.isEmpty
                && Set(replacementIDByRetiringID.keys) == retiringIDs
        }
    }

    /// Restores an explicitly dismissed card without sacrificing a survivor if
    /// the original replacement is no longer identifiable. When a refill has
    /// merely appended a new card after a no-candidate retirement, insertion at
    /// the saved slot followed by truncation preserves the original desk order.
    static func restoringRetiredDeskSlot(
        current: [SurfacePage],
        surface: SurfacePage,
        replacementID: String?,
        preferredIndex: Int?,
        limit: Int = 3
    ) -> [SurfacePage] {
        guard limit > 0 else { return [] }
        var restored = Array(current.prefix(limit))
        guard !restored.contains(where: { $0.id == surface.id }) else { return restored }

        if let replacementID,
           let replacementIndex = restored.firstIndex(where: { $0.id == replacementID }) {
            restored[replacementIndex] = surface
        } else {
            let fallbackIndex = restored.count < limit ? restored.count : 0
            let insertionIndex = min(max(0, preferredIndex ?? fallbackIndex), restored.count)
            restored.insert(surface, at: insertionIndex)
        }
        return Array(restored.prefix(limit))
    }

    /// Resolves one or more already-hidden desk slots without ever publishing an
    /// intermediate short desk. Surviving cards keep their order; each outgoing
    /// card is replaced at its own position by the first non-conflicting rebuilt
    /// candidate. A slot is removed only in this final resolution when no valid
    /// replacement exists.
    /// Orders an already-prepared bench for an instantaneous reader-triggered
    /// refill. Ordinary exits stay inside the same score and prefer the branch
    /// composed for that response and the role that just became vacant. Once
    /// repeated distinct Door refusals sleep the score, its remaining prepared
    /// candidates wait with it and a newly directed Door takes over. Stale
    /// prepared context is discarded; unscored emergency play remains a final
    /// neutral fallback.
    static func preparedReplacementOrder(
        candidates: [SurfacePage],
        departing: SurfacePage,
        outcome: BookSessionExitOutcome,
        contextKey: String,
        now: Date,
        sleepsExperiment: Bool
    ) -> [SurfacePage] {
        let departingIntentionID = departing.preparedExperimentIntentionID
        let departingRole = departing.preparedExperimentRole
        return candidates.enumerated()
            .filter { _, candidate in
                let isFresh = candidate.preparedExperimentContextKey == nil
                    || candidate.preparedExperimentIsFresh(contextKey: contextKey, now: now)
                guard isFresh else { return false }
                if sleepsExperiment,
                   let departingIntentionID,
                   candidate.preparedExperimentIntentionID == departingIntentionID {
                    return false
                }
                return true
            }
            .sorted { left, right in
                func score(_ candidate: SurfacePage) -> Int {
                    let candidateIntentionID = candidate.preparedExperimentIntentionID
                    let isNeutral = candidateIntentionID == nil
                    var value = isNeutral ? -1_000 : 0
                    if sleepsExperiment {
                        if candidateIntentionID != nil,
                           candidateIntentionID != departingIntentionID { value += 1_000 }
                        if candidate.preparedExperimentRole == .door { value += 180 }
                        if candidate.preparedExperimentActIndex == 0 { value += 80 }
                    } else {
                        if candidateIntentionID == departingIntentionID { value += 1_000 }
                        if candidate.preparedExperimentBranch?.matches(outcome) == true { value += 240 }
                        if candidate.preparedExperimentRole == departingRole { value += 120 }
                        if candidate.preparedExperimentBranch == .adaptive { value += 30 }
                    }
                    value -= candidate.preparedExperimentActIndex ?? 99
                    return value
                }
                let leftScore = score(left.element)
                let rightScore = score(right.element)
                if leftScore == rightScore { return left.offset < right.offset }
                return leftScore > rightScore
            }
            .map(\.element)
    }

    static func resolvingRetiredDeskSlots(
        previous: [SurfacePage],
        retiringIDs: Set<String>,
        rebuilt: [SurfacePage],
        preferredCandidatesByRetiringID: [String: [SurfacePage]] = [:],
        additionallyBlockedKeys: Set<String> = [],
        enforcesVisiblePressureBudget: Bool = true,
        limit: Int = 3
    ) -> DeskRetirementResolution {
        let shown = Array(previous.prefix(limit))
        let shownIDs = Set(shown.map(\.id))
        let activeRetiringIDs = retiringIDs.intersection(shownIDs)
        guard !activeRetiringIDs.isEmpty else {
            return DeskRetirementResolution(
                pages: shown,
                replacementIDByRetiringID: [:]
            )
        }

        let survivors = shown.filter { !activeRetiringIDs.contains($0.id) }
        var occupiedKeys = Set(survivors.flatMap(\.curatorDeskExclusionKeys))
        var usedCandidateIDs = Set(survivors.map(\.id))
        let visibleSurvivors = shown.prefix(BookDeskRound.openingCapacity)
            .filter { !activeRetiringIDs.contains($0.id) }
        var actionCommissionCount = visibleSurvivors.filter(\.spendsCuratorActionBudget).count
        var readerFacingAskCount = visibleSurvivors.filter(\.spendsCuratorAskBudget).count
        var replacementIDByRetiringID: [String: String] = [:]
        var resolved: [SurfacePage] = []

        for (slotIndex, page) in shown.enumerated() {
            guard activeRetiringIDs.contains(page.id) else {
                resolved.append(page)
                continue
            }

            let replacementPool = preferredCandidatesByRetiringID[page.id] ?? rebuilt
            let fillsVisibleSlot = slotIndex < BookDeskRound.openingCapacity
            guard let replacement = replacementPool.first(where: { candidate in
                !usedCandidateIDs.contains(candidate.id)
                    // A blank writing Page has already spent the reader's
                    // sentence-making attention. Its immediate successor must
                    // change the mode, even when another composition Page is
                    // the highest-ranked refill candidate.
                    && !(activeRetiringIDs.count == 1
                        && page.type.isCompositionPrompt
                        && candidate.type.isCompositionPrompt)
                    && candidate.curatorDeskExclusionKeys.isDisjoint(with: occupiedKeys)
                    && candidate.curatorDeskExclusionKeys.isDisjoint(with: additionallyBlockedKeys)
                    && (!enforcesVisiblePressureBudget || !fillsVisibleSlot || !candidate.spendsCuratorActionBudget || actionCommissionCount == 0)
                    && (!enforcesVisiblePressureBudget || !fillsVisibleSlot || !candidate.spendsCuratorAskBudget || readerFacingAskCount == 0)
            }) else {
                continue
            }

            resolved.append(replacement)
            replacementIDByRetiringID[page.id] = replacement.id
            usedCandidateIDs.insert(replacement.id)
            occupiedKeys.formUnion(replacement.curatorDeskExclusionKeys)
            if enforcesVisiblePressureBudget, fillsVisibleSlot, replacement.spendsCuratorActionBudget {
                actionCommissionCount += 1
            }
            if enforcesVisiblePressureBudget, fillsVisibleSlot, replacement.spendsCuratorAskBudget {
                readerFacingAskCount += 1
            }
        }

        return DeskRetirementResolution(
            pages: Array(resolved.prefix(limit)),
            replacementIDByRetiringID: replacementIDByRetiringID
        )
    }

    /// Replaces the whole visible desk for an explicit reader refresh. Unlike
    /// `stabilizedDeskOrder`, this is allowed to evict shown cards, but it only
    /// publishes when every visible slot has a non-conflicting replacement so
    /// pull-to-refresh can never leave a shortened or half-refreshed desk.
    static func refreshedDeskOrder(
        previous: [SurfacePage],
        rebuilt: [SurfacePage],
        limit: Int = 3
    ) -> [SurfacePage] {
        let shown = Array(previous.prefix(limit))
        guard !shown.isEmpty else { return Array(rebuilt.prefix(limit)) }

        let retiringIDs = Set(shown.map(\.id))
        let outgoingKeys = Set(shown.flatMap(\.curatorDeskExclusionKeys))
        let resolution = resolvingRetiredDeskSlots(
            previous: shown,
            retiringIDs: retiringIDs,
            rebuilt: rebuilt,
            additionallyBlockedKeys: outgoingKeys,
            enforcesVisiblePressureBudget: false,
            limit: limit
        )
        return resolution.replacesAll(retiringIDs) ? resolution.pages : shown
    }
}

struct CuratorCandidateTrace: Equatable {
    var surfaceID: String
    var sourceID: String
    var type: BookPageType
    var lane: DeskLane
    var totalScore: Int
    var belief: Int
    var beliefSelectionMultiplier: Double
    var capabilitySignature: String
    var capabilityEffort: PageCapabilityEffort
    var capabilityReach: PageCapabilityReach
    var capabilityFitMultiplier: Double
    var capabilityAllowed: Bool
    var movement: BookReenchantmentMovement?
    var intentionFit: Int
    var preferredRole: BookSessionRole?
    var isNewType: Bool
    var isNewSource: Bool
    var isNewContent: Bool
    var rejection: String?
}

// MARK: - Curator Observatory

/// The outcome state of one Page opportunity as seen by the private
/// Observatory. In-Book interaction is intentionally separate from qualified
/// lived support, and counter-evidence has its own first-class state.
enum CuratorObservatoryOutcomeState: String, Equatable {
    case notCausal
    case awaitingEvidence
    case interactionOnly
    case livedSupport
    case counterEvidence
    case mixed
}

struct CuratorObservatoryNorthStar: Equatable {
    var direction: ReaderReenchantmentDirection
    var confidence: Int
    var currentScore: Int?
    var sevenDayAverage: Double?
    var thirtyDayChange: Double?
    var distinctMeasuredDays: Int
    var livedProofCount: Int
    var counterSignalCount: Int
    var causalOutcomeCount: Int
    var evidenceStreamCount: Int
}

struct CuratorObservatoryIntention: Equatable {
    var id: String
    var movement: BookReenchantmentMovement
    var ambition: BookSessionAmbition
    var evidenceCount: Int
    var expiresAt: Date
    var liveOpportunityKind: BookLiveOpportunityKind?
}

struct CuratorObservatoryStrategy: Equatable {
    var id: String
    var status: BookReenchantmentStrategyStatus
    var capacity: BookLongGameCapacity
    var movement: BookReenchantmentMovement
    var tactic: BookCampaignTactic
    var confidence: Int
    var outcomeEvidenceCount: Int
    var packetSignature: String
}

struct CuratorObservatoryCandidate: Equatable, Identifiable {
    var id: String { surfaceID }
    var surfaceID: String
    var sourceID: String
    var type: BookPageType
    var lane: DeskLane
    var isVisible: Bool
    var totalScore: Int
    var belief: Int
    var beliefSelectionMultiplier: Double
    var capabilitySignature: String
    var capabilityEffort: PageCapabilityEffort
    var capabilityReach: PageCapabilityReach
    var capabilityFitMultiplier: Double
    var intentionFit: Int
    var preferredRole: BookSessionRole?
    var isNewType: Bool
    var isNewSource: Bool
    var isNewContent: Bool
    var rejection: String?
}

struct CuratorObservatoryCausalEffect: Equatable {
    var treatmentCount: Int
    var controlCount: Int
    var estimatedUplift: Double
    var conservativeLowerBound: Double
    var conservativeUpperBound: Double
    var usedExactContext: Bool
    var appliedMultiplier: Double
    /// Specificity-weighted evidence behind the reading. Reported alongside the
    /// raw row counts because a reading assembled from neighbouring roles or
    /// contexts holds less than the same number of local rows would.
    var effectiveTreatmentSamples: Double = 0
    var effectiveControlSamples: Double = 0

    /// Deliberately the same rule the ledger applies before it will move the
    /// desk. These two drifting apart would let the Observatory report a
    /// reading the Curator never acted on, or hide one it did.
    var isLearned: Bool {
        effectiveTreatmentSamples >= CausalUpliftEstimate.minimumEffectiveSamples
            && effectiveControlSamples >= CausalUpliftEstimate.minimumEffectiveSamples
    }
}

struct CuratorObservatoryExposure: Equatable, Identifiable {
    var id: String { surfaceID }
    var surfaceID: String
    var sourceID: String
    var type: BookPageType
    var movement: BookReenchantmentMovement?
    var role: BookSessionRole?
    var actIndex: Int?
    var branch: BookPreparedExperimentBranch?
    var encounterMode: LivedEncounterMode
    var mayMintLivedReceipt: Bool
    var capabilitySignature: String
    var causalOpportunityID: String?
    var assignmentPropensity: Double?
    var alternativeCount: Int
    var outcomeState: CuratorObservatoryOutcomeState
    var qualifiedOutcomeCount: Int
    var interactionOnlyCount: Int
    var latestOutcomeKind: CausalAlivenessOutcomeKind?
    var latestOutcomeValue: Double?
    var causalEffect: CuratorObservatoryCausalEffect?
}

struct CuratorObservatoryCausalSummary: Equatable {
    var pageOpportunityCount: Int
    var movementOpportunityCount: Int
    var qualifiedOutcomeCount: Int
    var interactionOnlyOutcomeCount: Int
    var livedSupportCount: Int
    var counterEvidenceCount: Int
    var unresolvedOpportunityCount: Int
}

enum CuratorObservatoryColdStartStage: String, Equatable {
    case unseeded
    case seeded
    case testing
    case evidenceLed
}

/// A prose-free account of what currently authorizes cold-start curation.
/// Declared answers are kept visibly separate from qualified lived outcomes so
/// neither diagnostics nor future policy can quietly relabel a preference as
/// evidence that an intervention worked.
struct CuratorObservatoryColdStart: Equatable {
    var stage: CuratorObservatoryColdStartStage
    var onboardingPriorCount: Int
    var declaredPriorCount: Int
    var boundaryCount: Int
    var currentStateDimensionCount: Int
    var qualifiedOutcomeCount: Int
    var answeredHighValueQuestionCount: Int
    var missingHighValueQuestionIDs: [String]
}

/// One bounded, local, prose-free audit of the Curator's whole causal chain.
///
/// The Observatory does not become another analytics authority. It projects
/// the production candidate trace, committed Page metadata, causal ledger,
/// Re-enchantment reading, and active Long Game strategy into a single
/// inspectable value. It contains no Page copy, reader prose, coordinates,
/// place names, Calendar titles, media, or raw state-poll answers.
struct CuratorObservatorySnapshot: Equatable {
    static let currentVersion = 2

    var version: Int
    var builtAt: Date
    var dayID: String
    var candidateCount: Int
    var eligibleCandidateCount: Int
    var rejectedCandidateCount: Int
    var rejectionCounts: [String: Int]
    var candidates: [CuratorObservatoryCandidate]
    var exposures: [CuratorObservatoryExposure]
    var intention: CuratorObservatoryIntention?
    var movementEffect: CuratorObservatoryCausalEffect?
    var northStar: CuratorObservatoryNorthStar
    var activeStrategy: CuratorObservatoryStrategy?
    var causal: CuratorObservatoryCausalSummary
    var coldStart: CuratorObservatoryColdStart
}

enum CuratorObservatory {
    static let maxCandidateRows = 96
    static let maxExposureRows = 12

    static func snapshot(
        day: BookDay,
        candidates: [SurfacePage],
        visibleSurfaces: [SurfacePage],
        inputs: BookSourceInputs,
        preferences: CuratorSurfacePreferences = .none,
        distressActive: Bool = false,
        now: Date = Date()
    ) -> CuratorObservatorySnapshot {
        let mood = CuratorMood.make(
            inputs: inputs,
            distressActive: distressActive,
            now: now
        )
        let intention = visibleSurfaces.lazy.compactMap(BookSessionIntention.read(from:)).first
            ?? inputs.activeBookSessionIntention
        let traces = BookCurator.candidateTrace(
            from: candidates,
            preferences: preferences,
            mood: mood,
            now: now,
            intention: intention
        )
        let visibleIDs = Set(visibleSurfaces.map(\.id))
        let candidateRows = traces.map { trace in
            CuratorObservatoryCandidate(
                surfaceID: trace.surfaceID,
                sourceID: trace.sourceID,
                type: trace.type,
                lane: trace.lane,
                isVisible: visibleIDs.contains(trace.surfaceID),
                totalScore: trace.totalScore,
                belief: trace.belief,
                beliefSelectionMultiplier: trace.beliefSelectionMultiplier,
                capabilitySignature: trace.capabilitySignature,
                capabilityEffort: trace.capabilityEffort,
                capabilityReach: trace.capabilityReach,
                capabilityFitMultiplier: trace.capabilityFitMultiplier,
                intentionFit: trace.intentionFit,
                preferredRole: trace.preferredRole,
                isNewType: trace.isNewType,
                isNewSource: trace.isNewSource,
                isNewContent: trace.isNewContent,
                rejection: trace.rejection
            )
        }
        .sorted { left, right in
            if left.isVisible != right.isVisible { return left.isVisible }
            if (left.rejection == nil) != (right.rejection == nil) {
                return left.rejection == nil
            }
            if left.totalScore != right.totalScore { return left.totalScore > right.totalScore }
            return left.surfaceID < right.surfaceID
        }
        let ledger = inputs.readerAliveness.causalLedger ?? .unwritten
        let exposures = visibleSurfaces.prefix(maxExposureRows).map {
            exposure(for: $0, ledger: ledger, now: now)
        }
        let reading = ReaderReenchantmentMeasure.reading(
            pulses: inputs.readerStatePulses,
            aliveness: inputs.readerAliveness,
            longGame: inputs.bookInterior.longGame,
            learning: inputs.readerLearning,
            days: inputs.days + [day],
            now: now
        )
        let qualifiedOutcomes = ledger.outcomes.filter(\.kind.isQualified)
        let interactionOnly = ledger.outcomes.filter { !$0.kind.isQualified }
        let counter = qualifiedOutcomes.filter(isCounterEvidence)
        let support = qualifiedOutcomes.filter {
            !isCounterEvidence($0) && $0.value > 0
        }
        let opportunityIDsWithQualifiedOutcome = Set(qualifiedOutcomes.map(\.opportunityID))
        let allOpportunityIDs = Set(
            ledger.opportunities.map(\.id) + ledger.movementOpportunities.map(\.id)
        )
        let rejectionCounts = Dictionary(grouping: traces.compactMap(\.rejection), by: { $0 })
            .mapValues(\.count)
        let coldStart = coldStartReading(
            inputs: inputs,
            qualifiedOutcomeCount: qualifiedOutcomes.count,
            now: now
        )

        return CuratorObservatorySnapshot(
            version: CuratorObservatorySnapshot.currentVersion,
            builtAt: now,
            dayID: day.id,
            candidateCount: traces.count,
            eligibleCandidateCount: traces.filter { $0.rejection == nil }.count,
            rejectedCandidateCount: traces.filter { $0.rejection != nil }.count,
            rejectionCounts: rejectionCounts,
            candidates: Array(candidateRows.prefix(maxCandidateRows)),
            exposures: exposures,
            intention: intention.map {
                CuratorObservatoryIntention(
                    id: $0.id,
                    movement: $0.movement,
                    ambition: $0.ambition,
                    evidenceCount: $0.evidencePageIDs.count,
                    expiresAt: $0.expiresAt,
                    liveOpportunityKind: $0.liveOpportunity?.kind
                )
            },
            movementEffect: intention.flatMap {
                movementEffect(for: $0, ledger: ledger, now: now)
            },
            northStar: CuratorObservatoryNorthStar(
                direction: reading.direction,
                confidence: reading.confidence,
                currentScore: reading.currentScore,
                sevenDayAverage: reading.sevenDayAverage,
                thirtyDayChange: reading.thirtyDayChange,
                distinctMeasuredDays: reading.distinctMeasuredDays,
                livedProofCount: reading.livedProofCount,
                counterSignalCount: reading.counterSignalCount,
                causalOutcomeCount: reading.causalOutcomeCount,
                evidenceStreamCount: reading.evidenceStreamCount
            ),
            activeStrategy: inputs.bookInterior.longGame?.activeStrategy.map {
                CuratorObservatoryStrategy(
                    id: $0.id,
                    status: $0.status,
                    capacity: $0.capacity,
                    movement: $0.movement,
                    tactic: $0.tactic,
                    confidence: $0.confidence,
                    outcomeEvidenceCount: $0.outcomeEvidenceIDs.count,
                    packetSignature: $0.packetSignature
                )
            },
            causal: CuratorObservatoryCausalSummary(
                pageOpportunityCount: ledger.opportunities.count,
                movementOpportunityCount: ledger.movementOpportunities.count,
                qualifiedOutcomeCount: qualifiedOutcomes.count,
                interactionOnlyOutcomeCount: interactionOnly.count,
                livedSupportCount: support.count,
                counterEvidenceCount: counter.count,
                unresolvedOpportunityCount: allOpportunityIDs
                    .subtracting(opportunityIDsWithQualifiedOutcome)
                    .count
            ),
            coldStart: coldStart
        )
    }

    private static func coldStartReading(
        inputs: BookSourceInputs,
        qualifiedOutcomeCount: Int,
        now: Date
    ) -> CuratorObservatoryColdStart {
        let usableFacts = inputs.selfFacts.filter { $0.usePermission != .doNotUse }
        let answeredIDs = Set(usableFacts.map(\.questionID))
        let onboardingPriorIDs: Set<String> = [
            "onboarding-rut-strongest",
            "onboarding-most-alive",
            "onboarding-magic-source",
            "onboarding-taste",
            "onboarding-comfort-boundary",
            "onboarding-drawn-chapter"
        ]
        let boundaryIDs: Set<String> = [
            "leaving-home",
            "movement-access",
            "time-budget",
            "money-boundary"
        ]
        let declaredPriorIDs = SelfKnowledgePackRegistry.causalColdStartQuestionIDs
            .subtracting(boundaryIDs)
        let currentState = inputs.readerStatePulses.currentState(now: now)
        let stateCount = [
            currentState.aliveness,
            currentState.wonder,
            currentState.hiddenMagic,
            currentState.capacity
        ].compactMap { $0 }.count
        let onboardingCount = answeredIDs.intersection(onboardingPriorIDs).count
        let answeredHighValue = answeredIDs
            .intersection(SelfKnowledgePackRegistry.causalColdStartQuestionIDs)
            .count
        let stage: CuratorObservatoryColdStartStage
        if qualifiedOutcomeCount >= 6 {
            stage = .evidenceLed
        } else if qualifiedOutcomeCount > 0 {
            stage = .testing
        } else if onboardingCount > 0 || answeredHighValue > 0 {
            stage = .seeded
        } else {
            stage = .unseeded
        }

        return CuratorObservatoryColdStart(
            stage: stage,
            onboardingPriorCount: onboardingCount,
            declaredPriorCount: answeredIDs.intersection(declaredPriorIDs).count,
            boundaryCount: answeredIDs.intersection(boundaryIDs).count,
            currentStateDimensionCount: stateCount,
            qualifiedOutcomeCount: qualifiedOutcomeCount,
            answeredHighValueQuestionCount: answeredHighValue,
            missingHighValueQuestionIDs: SelfKnowledgePackRegistry.causalColdStartQuestionOrder
                .filter { !answeredIDs.contains($0) }
        )
    }

    private static func exposure(
        for surface: SurfacePage,
        ledger: CausalCurationLedger,
        now: Date
    ) -> CuratorObservatoryExposure {
        let intention = BookSessionIntention.read(from: surface)
        let receipt = CausalCurationReceipt.read(from: surface)
        let outcomes = receipt.map { receipt in
            ledger.outcomes
                .filter { $0.opportunityID == receipt.id }
                .sorted { $0.occurredAt < $1.occurredAt }
        } ?? []
        let qualified = outcomes.filter(\.kind.isQualified)
        let interactions = outcomes.filter { !$0.kind.isQualified }
        let hasCounter = qualified.contains(where: isCounterEvidence)
        let hasSupport = qualified.contains { !isCounterEvidence($0) && $0.value > 0 }
        let state: CuratorObservatoryOutcomeState
        if receipt == nil {
            state = .notCausal
        } else if hasCounter && hasSupport {
            state = .mixed
        } else if hasCounter {
            state = .counterEvidence
        } else if hasSupport {
            state = .livedSupport
        } else if !interactions.isEmpty {
            state = .interactionOnly
        } else {
            state = .awaitingEvidence
        }
        let contract = surface.livedEncounterContract
        return CuratorObservatoryExposure(
            surfaceID: surface.id,
            sourceID: surface.sourceID,
            type: surface.type,
            movement: intention?.movement,
            role: surface.preparedExperimentRole,
            actIndex: surface.preparedExperimentActIndex,
            branch: surface.preparedExperimentBranch,
            encounterMode: contract.mode,
            mayMintLivedReceipt: contract.mayMintLivedReceipt,
            capabilitySignature: surface.pageCapabilities.signature,
            causalOpportunityID: receipt?.id,
            assignmentPropensity: receipt?.propensity,
            alternativeCount: receipt?.candidates.count ?? 0,
            outcomeState: state,
            qualifiedOutcomeCount: qualified.count,
            interactionOnlyCount: interactions.count,
            latestOutcomeKind: outcomes.last?.kind,
            latestOutcomeValue: outcomes.last?.value,
            causalEffect: receipt.map {
                effect(
                    movement: $0.movement,
                    role: $0.role,
                    sourceID: $0.chosenSourceID,
                    contextKey: $0.contextKey,
                    ledger: ledger,
                    now: now
                )
            }
        )
    }

    private static func effect(
        movement: BookReenchantmentMovement,
        role: BookSessionRole,
        sourceID: String,
        contextKey: String,
        ledger: CausalCurationLedger,
        now: Date
    ) -> CuratorObservatoryCausalEffect {
        let estimate = ledger.estimate(
            movement: movement,
            role: role,
            sourceID: sourceID,
            contextKey: contextKey,
            now: now
        )
        return CuratorObservatoryCausalEffect(
            treatmentCount: estimate.treatmentCount,
            controlCount: estimate.controlCount,
            estimatedUplift: estimate.estimatedUplift,
            conservativeLowerBound: estimate.conservativeLowerBound,
            conservativeUpperBound: estimate.conservativeUpperBound,
            usedExactContext: estimate.usedExactContext,
            appliedMultiplier: ledger.multiplier(
                movement: movement,
                role: role,
                sourceID: sourceID,
                contextKey: contextKey,
                now: now
            ),
            effectiveTreatmentSamples: estimate.effectiveTreatmentSamples,
            effectiveControlSamples: estimate.effectiveControlSamples
        )
    }

    private static func movementEffect(
        for intention: BookSessionIntention,
        ledger: CausalCurationLedger,
        now: Date
    ) -> CuratorObservatoryCausalEffect? {
        guard let receipt = intention.causalMovementReceipt else { return nil }
        let estimate = ledger.movementEstimate(
            movement: receipt.chosenMovement,
            contextKey: receipt.contextKey,
            now: now
        )
        return CuratorObservatoryCausalEffect(
            treatmentCount: estimate.treatmentCount,
            controlCount: estimate.controlCount,
            estimatedUplift: estimate.estimatedUplift,
            conservativeLowerBound: estimate.conservativeLowerBound,
            conservativeUpperBound: estimate.conservativeUpperBound,
            usedExactContext: estimate.usedExactContext,
            appliedMultiplier: ledger.movementMultiplier(
                movement: receipt.chosenMovement,
                contextKey: receipt.contextKey,
                now: now
            ),
            effectiveTreatmentSamples: estimate.effectiveTreatmentSamples,
            effectiveControlSamples: estimate.effectiveControlSamples
        )
    }

    private static func isCounterEvidence(_ outcome: CausalCurationOutcome) -> Bool {
        outcome.kind == .declined
            || outcome.kind == .contradicted
            || outcome.value <= 0
    }
}

// MARK: - Earned readings

enum BookObservationLedger {
    static func key(for surface: SurfacePage) -> String? {
        let metadata = surface.payload.metadata
        if let explicit = metadata["observationKey"]?.nonEmpty { return explicit }
        if let id = metadata["connectionID"]?.nonEmpty { return "connection:\(id)" }
        if metadata["howYouSee"] == "true" { return "how-you-see" }
        if let id = metadata["personSlug"]?.nonEmpty {
            if metadata["personQuietDays"] != nil { return "person-return:\(id):\(metadata["personQuietDays"] ?? "0")" }
            return "person:\(id)"
        }
        if let pageID = metadata["rememberedPageID"]?.nonEmpty {
            let reason = metadata["rhymeReason"]?.nonEmpty ?? surface.reason
            return "remembered:\(pageID):\(abs(reason.stableHash))"
        }
        if let id = metadata["strongestSignalID"]?.nonEmpty { return "notice:\(id)" }
        return nil
    }

    static func kind(for surface: SurfacePage) -> String {
        let metadata = surface.payload.metadata
        if surface.type == .bookRemembered { return "remembered" }
        if metadata["howYouSee"] == "true" { return "how-you-see" }
        if let kind = metadata["connectionKind"]?.nonEmpty { return kind }
        if metadata["personSlug"] != nil { return "person" }
        return "notice"
    }

    static func evidencePageIDs(for surface: SurfacePage) -> [String] {
        surface.payload.metadata["evidencePageIDs"]?
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty } ?? []
    }

    static func allows(
        _ surface: SurfacePage,
        observations: [BookObservationRecord],
        boundaries: [BookReadingBoundary]
    ) -> Bool {
        guard let key = key(for: surface) else { return true }
        if boundaries.contains(where: { $0.id == key }) { return false }
        return !observations.contains(where: { $0.id == key })
    }

    static func recording(
        surface: SurfacePage,
        status: BookObservationStatus,
        in records: [BookObservationRecord],
        now: Date = Date()
    ) -> [BookObservationRecord] {
        guard let key = key(for: surface) else { return records }
        var updated = records
        if let index = updated.firstIndex(where: { $0.id == key }) {
            updated[index].status = status
            updated[index].updatedAt = now
        } else {
            updated.append(BookObservationRecord(
                id: key,
                kind: kind(for: surface),
                status: status,
                evidencePageIDs: evidencePageIDs(for: surface),
                firstPresentedAt: now,
                updatedAt: now
            ))
        }
        return Array(updated.sorted { $0.updatedAt < $1.updatedAt }.suffix(200))
    }
}

extension MagicMomentGovernor {
    /// Promotes one evidence-backed reading into a protected desk milestone.
    /// The evidence quality supplies most of the weight; a stable per-session
    /// jitter changes which good candidate wins when several are ready.
    static func promotingEarnedReveal(
        in candidates: [SurfacePage],
        state: MagicMomentState
    ) -> [SurfacePage] {
        guard state.isArmed,
              !candidates.contains(where: { $0.payload.metadata["firstReading"] == "true" }) else {
            return candidates
        }
        let eligible = candidates.filter { page in
            guard page.payload.metadata["firstReading"] != "true" else { return false }
            return page.payload.metadata["magicMomentEligible"] == "true"
                || page.type == .bookRemembered
                || page.payload.metadata["connectionNarrative"] == "true"
                || page.payload.metadata["howYouSee"] == "true"
        }
        guard let selected = eligible.max(by: { revealValue($0, state: state) < revealValue($1, state: state) }) else {
            return candidates
        }
        let promoted = selected.promotedMagicMoment()
        return candidates.map { $0.id == selected.id ? promoted : $0 }
    }

    private static func revealValue(_ page: SurfacePage, state: MagicMomentState) -> Int {
        let metadata = page.payload.metadata
        let base: Int
        if metadata["howYouSee"] == "true" { base = 100 }
        else if metadata["connectionKind"] == "semantic" { base = 98 }
        else if metadata["connectionKind"] == "recurrence" { base = 94 }
        else if metadata["connectionKind"] == "context" { base = 92 }
        else if page.type == .bookRemembered { base = 86 }
        else if metadata["personQuietDays"] != nil { base = 82 }
        else { base = 76 }
        let key = BookObservationLedger.key(for: page) ?? page.id
        let jitter = abs("magic:\(state.sessionCount):\(key)".stableHash) % 25
        return base + jitter
    }
}

private extension SurfacePage {
    func promotedMagicMoment() -> SurfacePage {
        var metadata = payload.metadata
        metadata["magicMoment"] = "true"
        metadata["milestone"] = "true"
        if metadata["observationKey"] == nil {
            metadata["observationKey"] = BookObservationLedger.key(for: self)
        }
        return SurfacePage(
            id: id,
            type: type,
            sourceID: sourceID,
            intent: intent,
            renderStyle: renderStyle,
            score: max(94, score),
            reason: reason,
            prompt: prompt,
            detail: detail,
            payload: BookPagePayload(headline: payload.headline, body: payload.body, metadata: metadata)
        )
    }
}

enum WorldEventEffects {
    static func framed(_ page: SurfacePage, events: [ResolvedWorldEvent]) -> SurfacePage {
        let boost = events.scoreBoost(for: page.type)
        guard boost != 0 || !events.isEmpty else { return page }
        var metadata = page.payload.metadata
        if !events.isEmpty {
            metadata["worldEventIDs"] = events.map(\.id).joined(separator: ",")
            metadata["worldEventTitles"] = events.map(\.title).joined(separator: ", ")
            metadata["worldEventPhases"] = events.map(\.phase.id).joined(separator: ",")
            metadata["worldEventPacket"] = events.influencePacket
            metadata["worldEventOutcomes"] = events.compactMap(\.outcome?.id).joined(separator: ",")
            let existingTags = metadata["tags"].map { tags in
                tags.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            } ?? []
            let eventTags = events.flatMap { event -> [String] in
                var tags = ["world-event", "event:\(event.id)", "event-phase:\(event.phase.id)"]
                if let outcome = event.outcome {
                    tags.append("event-outcome:\(outcome.id)")
                }
                return tags
            }
            metadata["tags"] = Array(Set(existingTags + eventTags)).sorted().joined(separator: ",")
        }
        let payload = BookPagePayload(
            headline: page.payload.headline,
            body: page.payload.body,
            metadata: metadata
        )
        return SurfacePage(
            id: page.id,
            type: page.type,
            sourceID: page.sourceID,
            intent: page.intent,
            renderStyle: page.renderStyle,
            score: page.score + boost,
            reason: boost == 0 ? page.reason : "\(page.reason) \(events.first?.title ?? "A world event") is tugging this page upward.",
            prompt: page.prompt,
            detail: page.detail,
            payload: payload
        )
    }
}

// MARK: - Curator awareness

/// One served-surface memory: when something last rose, and how often lately.
struct SurfaceHistoryRecord: Codable, Equatable {
    var lastShownAt: Date
    var recentShowCount: Int
}

enum ReaderLearningAction: String, Codable, Equatable {
    case surfaced
    case opened
    case acted
    case recognized
    case broughtFromElsewhere
    case followedThread
    case keepsakeEarned
    case kept
    case dismissed
    case loved
    case missed
}

struct ReaderLearningEvent: Identifiable, Codable, Equatable {
    /// An interaction recorded only so the private momentum ledger can see
    /// completion of the universal Keep gesture. It must not teach taste or
    /// resolve a causal/aliveness experiment as a distinct native action.
    static let momentumOnlyTag = "reader-learning-scope:momentum-only"
    /// A Page-local refusal. The event may remain in the bounded interaction
    /// log so the Page can still function, but no adaptive system may learn
    /// taste, timing, momentum, aliveness, or causal uplift from it.
    static let curationLearningForbiddenTag = "curation-learning-forbidden"

    var id: String
    var dayID: String
    var occurredAt: Date
    var action: ReaderLearningAction
    var surfaceID: String
    var sourceID: String
    var type: BookPageType
    var varietyKey: String
    /// Identity of the exact readable Page, not merely its family or recipe.
    /// Optional so every existing on-device learning ledger still decodes.
    var contentKey: String? = nil
    var hour: Int
    var tags: [String]
    var evidence: String?
    /// Coarse context captured at the interaction itself. This lets the Book
    /// compare what the reader actually opened or chose with weather, hour,
    /// place, and reader-named inner weather later. Older ledgers decode with
    /// no snapshot, and coordinates/calendar titles are never stored here.
    var context: BookPageContextSnapshot?
    /// Present only for ordinary randomized Curator choices. It records the
    /// eligible alternatives and selection propensity needed to distinguish
    /// causal uplift from the Book merely repeating its own preferences.
    var causalReceipt: CausalCurationReceipt?
    /// Session-level randomized movement choice. Kept separately from the
    /// Page receipt so a protected or deterministic Page can still report the
    /// outcome of an otherwise ordinary movement experiment.
    var causalMovementReceipt: CausalMovementReceipt?

    var isMomentumOnly: Bool {
        tags.contains(Self.momentumOnlyTag)
    }

    var allowsCurationLearning: Bool {
        !tags.contains(Self.curationLearningForbiddenTag)
    }

    init(
        id: String = UUID().uuidString,
        dayID: String,
        occurredAt: Date = Date(),
        action: ReaderLearningAction,
        surfaceID: String,
        sourceID: String,
        type: BookPageType,
        varietyKey: String,
        contentKey: String? = nil,
        hour: Int,
        tags: [String] = [],
        evidence: String? = nil,
        context: BookPageContextSnapshot? = nil,
        causalReceipt: CausalCurationReceipt? = nil,
        causalMovementReceipt: CausalMovementReceipt? = nil
    ) {
        self.id = id
        self.dayID = dayID
        self.occurredAt = occurredAt
        self.action = action
        self.surfaceID = surfaceID
        self.sourceID = sourceID
        self.type = type
        self.varietyKey = varietyKey
        self.contentKey = contentKey
        self.hour = max(0, min(23, hour))
        self.tags = Array(Set(tags.map(\.readerLearningNormalizedTag).filter { !$0.isEmpty })).sorted()
        self.evidence = evidence?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty.map {
            String($0.prefix(160))
        }
        self.context = context
        self.causalReceipt = causalReceipt
        self.causalMovementReceipt = causalMovementReceipt
    }
}

struct ReaderLearningAffinity: Codable, Equatable {
    var surfaced: Int = 0
    var kept: Int = 0
    var dismissed: Int = 0
    var loved: Int = 0
    var missed: Int = 0
    /// A Page's own native action was taken: a choice made, a ritual run, a
    /// game played. Real participation, but still inside the Book.
    var acted: Int = 0
    /// Something the reader selected from outside the Book's candidate set.
    /// Strong taste evidence, but not yet proof that ordinary life changed.
    var broughtFromElsewhere: Int = 0
    /// The reader came back to this later of their own accord. A crossing:
    /// the Page reached past the session it was shown in.
    var followedThread: Int = 0
    /// Something from the reader's actual life got pressed into the Book
    /// because of this Page. The strongest evidence the Book can hold.
    var keepsakeEarned: Int = 0
    var lastUpdatedAt: Date?

    /// Recency-weighted running totals, faded toward the reader's latest answer
    /// each time this family is touched. The integer counters above are the
    /// reader's whole history and stay that way: they answer "what happened" for
    /// metrics and receipts. These answer the different question the desk needs:
    /// what does the reader seem to want *now*.
    private var fadedTaste: Double = 0
    private var fadedCrossing: Double = 0
    private var fadedSignals: Double = 0

    /// What each kind of answer is worth to taste. Referenced by both the
    /// lifetime `rawScore` and the faded accumulator, so the two can never drift
    /// into disagreeing about what a keepsake is worth.
    private enum Weight {
        static let keepsakeEarned = 10
        static let followedThread = 8
        static let loved = 6
        static let broughtFromElsewhere = 5
        static let kept = 3
        static let acted = 2
        static let dismissed = -3
        static let missed = -5

        static let keepsakeCrossing = 3
        static let followedThreadCrossing = 2
    }

    /// How quickly taste goes quiet, measured in the reader's own answering
    /// time rather than the calendar.
    ///
    /// Wall-clock decay would punish absence: a reader coming back after six
    /// months would find every preference they had taught the Book faded, having
    /// done nothing but live. The Book already holds that time away must not
    /// count against a reader, and taste follows the same rule: staleness here
    /// means "many answers ago", never "long ago". A preference last confirmed
    /// four months of active reading back argues half as hard as a fresh one, and
    /// past a year of it barely argues at all, which is roughly where the causal
    /// layer stops listening too.
    static let tasteHalfLifeDays = 120.0

    /// Signals the taste model is willing to learn from. Crossings count here
    /// as well as appraisals: going outside is a stronger statement about
    /// what a reader wants than tapping a heart is.
    var meaningfulSignals: Int {
        kept + dismissed + loved + missed + acted + broughtFromElsewhere + followedThread + keepsakeEarned
    }

    /// The Book's day-to-day taste gradient.
    ///
    /// This deliberately reproduces the ordering the causal layer already
    /// uses when it scores lived outcomes (`CausalCurationLedger`: keepsake
    /// 0.75 > later return 0.65 > loved 0.45 > kept 0.12 > acted 0.08). Those
    /// two layers used to contradict each other in writing: the causal layer
    /// noting that a lived receipt "must outrank" a love, while this one
    /// discarded every crossing signal and made a tapped heart the single
    /// strongest thing a Page could earn. A Page that sent the reader out the
    /// door and brought them back with something was worth exactly zero here.
    var rawScore: Int {
        keepsakeEarned * Weight.keepsakeEarned
            + followedThread * Weight.followedThread
            + loved * Weight.loved
            + broughtFromElsewhere * Weight.broughtFromElsewhere
            + kept * Weight.kept
            + acted * Weight.acted
            + dismissed * Weight.dismissed
            + missed * Weight.missed
    }

    mutating func record(_ event: ReaderLearningEvent) {
        fade(to: event.occurredAt)
        switch event.action {
        case .surfaced:
            surfaced += 1
        case .opened, .recognized:
            // Being shown a Page and glancing at it says nothing about whether
            // it was worth showing.
            break
        case .acted:
            acted += 1
            accumulate(taste: Weight.acted)
        case .broughtFromElsewhere:
            if event.tags.contains("prompted-capture") {
                // Still a real choice, but the Book supplied the occasion.
                kept += 1
                accumulate(taste: Weight.kept)
            } else {
                broughtFromElsewhere += 1
                accumulate(taste: Weight.broughtFromElsewhere)
            }
        case .followedThread:
            followedThread += 1
            accumulate(taste: Weight.followedThread, crossing: Weight.followedThreadCrossing)
        case .keepsakeEarned:
            keepsakeEarned += 1
            accumulate(taste: Weight.keepsakeEarned, crossing: Weight.keepsakeCrossing)
        case .kept:
            kept += 1
            accumulate(taste: Weight.kept)
        case .dismissed:
            dismissed += 1
            accumulate(taste: Weight.dismissed)
        case .loved:
            loved += 1
            accumulate(taste: Weight.loved)
        case .missed:
            missed += 1
            accumulate(taste: Weight.missed)
        }
        lastUpdatedAt = event.occurredAt
    }

    private mutating func accumulate(taste: Int, crossing: Int = 0) {
        fadedTaste += Double(taste)
        fadedCrossing += Double(crossing)
        fadedSignals += 1
    }

    /// Carry the accumulators forward to a new moment in the reader's answering
    /// time. Everything already banked gets quieter; nothing is discarded.
    private mutating func fade(to moment: Date) {
        let factor = Self.fadeFactor(from: lastUpdatedAt, to: moment)
        guard factor < 1 else { return }
        fadedTaste *= factor
        fadedCrossing *= factor
        fadedSignals *= factor
    }

    private static func fadeFactor(from: Date?, to: Date) -> Double {
        guard let from else { return 1 }
        let days = to.timeIntervalSince(from) / 86_400
        guard days > 0 else { return 1 }
        return pow(0.5, days / tasteHalfLifeDays)
    }

    /// The three faded totals as of `reference`: normally the reader's most
    /// recent answer anywhere in the Book, so a family that has gone quiet while
    /// others kept earning answers argues progressively less. Passing nil reads
    /// them as of this family's own last answer, with no further fading.
    private func faded(at reference: Date?) -> (taste: Double, crossing: Double, signals: Double) {
        let factor = reference.map { Self.fadeFactor(from: lastUpdatedAt, to: $0) } ?? 1
        return (fadedTaste * factor, fadedCrossing * factor, fadedSignals * factor)
    }

    /// Positive signals that crossed beyond the session rather than merely
    /// happening inside the Book. Reported separately so the Book can tell
    /// "they participated here" from "this survived into their life."
    var crossingSignals: Int {
        followedThread + keepsakeEarned
    }

    /// Crossing evidence on its own scale, weighted the same way `rawScore`
    /// weights it. Used for the curation budget that only real-life evidence
    /// can spend.
    var crossingScore: Int {
        keepsakeEarned * Weight.keepsakeCrossing + followedThread * Weight.followedThreadCrossing
    }

    /// Crossing evidence as it stands now rather than as it ever stood. A walk
    /// the reader took because of this family last spring is real and stays in
    /// `crossingScore`; it should not go on buying desk space forever.
    func crossingScore(asOf reference: Date?) -> Int {
        Int(faded(at: reference).crossing.rounded())
    }

    func curationAdjustment(scale: Int, maximum: Int, asOf reference: Date? = nil) -> Int {
        let faded = faded(at: reference)
        guard faded.signals > 0 else { return 0 }
        let confidence = min(Double(scale), faded.signals)
        let weighted = faded.taste * confidence / Double(scale)
        return max(-maximum, min(maximum, Int(weighted.rounded())))
    }

    /// Confidence the desk still has in this family, in faded answers. Used
    /// where exploration should reopen once a settled question has gone stale.
    func settledSignals(asOf reference: Date?) -> Double {
        faded(at: reference).signals
    }

    init() {}

    /// Hand-written so ledgers saved before crossings were counted decode with
    /// zeros instead of failing. (Synthesized `Decodable` ignores property
    /// defaults and demands every key.) `ReaderLearningModel` then replays its
    /// retained events to fill those zeros in.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        surfaced = try container.decodeIfPresent(Int.self, forKey: .surfaced) ?? 0
        kept = try container.decodeIfPresent(Int.self, forKey: .kept) ?? 0
        dismissed = try container.decodeIfPresent(Int.self, forKey: .dismissed) ?? 0
        loved = try container.decodeIfPresent(Int.self, forKey: .loved) ?? 0
        missed = try container.decodeIfPresent(Int.self, forKey: .missed) ?? 0
        acted = try container.decodeIfPresent(Int.self, forKey: .acted) ?? 0
        broughtFromElsewhere = try container.decodeIfPresent(Int.self, forKey: .broughtFromElsewhere) ?? 0
        followedThread = try container.decodeIfPresent(Int.self, forKey: .followedThread) ?? 0
        keepsakeEarned = try container.decodeIfPresent(Int.self, forKey: .keepsakeEarned) ?? 0
        lastUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .lastUpdatedAt)
        fadedTaste = try container.decodeIfPresent(Double.self, forKey: .fadedTaste) ?? 0
        fadedCrossing = try container.decodeIfPresent(Double.self, forKey: .fadedCrossing) ?? 0
        fadedSignals = try container.decodeIfPresent(Double.self, forKey: .fadedSignals) ?? 0
    }
}

struct ReaderLearningDailyDigest: Codable, Equatable {
    var dayID: String
    var learnedAt: Date
    var eventCount: Int
    var strongestType: BookPageType?
    var strongestTag: String?
    var coolingType: BookPageType?
}

enum ReaderLearningInsightKind: String, Codable, Equatable {
    case warmingType
    case coolingType
    case warmingTag
    case timeWindow
    case compounding
}

struct ReaderLearningInsight: Identifiable, Codable, Equatable {
    var id: String
    var kind: ReaderLearningInsightKind
    var line: String
    var evidence: String
    var strength: Int
}

struct ReaderLearningMetrics: Codable, Equatable {
    var tenureDays: Int
    var eventCount: Int
    var meaningfulEventCount: Int
    var kept: Int
    var dismissed: Int
    var loved: Int
    var missed: Int
    var learnedSurfaceCount: Int
    var activeDigestCount: Int

    var positiveRatePercent: Int {
        let total = kept + dismissed + loved + missed
        guard total > 0 else { return 0 }
        return Int(((Double(kept + loved) / Double(total)) * 100).rounded())
    }
}

/// Private, on-device measures of whether Pages become meaningful quickly.
/// These deliberately omit session duration: success is a completed act of
/// attention, not keeping the reader inside the app.
struct ReaderMomentumMetrics: Equatable {
    var opened: Int
    var acted: Int
    var recognized: Int
    var followedThreads: Int
    var keepsakesEarned: Int
    var actionsWithinThirtySeconds: Int
    var medianOpenToActionSeconds: Double?
    /// Captures the reader made without the Book having just put a desk in
    /// front of them.
    var unpromptedCaptures: Int = 0
    /// Captures made in the wake of a freshly surfaced desk.
    var promptedCaptures: Int = 0

    var openToActionRatePercent: Int {
        guard opened > 0 else { return 0 }
        return Int((Double(actionsWithinThirtySeconds) / Double(opened) * 100).rounded())
    }

    /// One leading indicator of transfer into ordinary life, never the Book's
    /// north star by itself. The long-term `ReaderReenchantmentMeasure` must
    /// read this alongside direct state, lived proof, longitudinal change,
    /// counter-signals, and attributable outcomes.
    var unpromptedCaptureRatePercent: Int {
        let total = unpromptedCaptures + promptedCaptures
        guard total > 0 else { return 0 }
        return Int((Double(unpromptedCaptures) / Double(total) * 100).rounded())
    }
}

struct ReaderLearningModel: Codable, Equatable {
    /// 6: Page-local curation refusals became a central model boundary, and
    /// in-Book actions stopped buying the crossing-only score premium.
    /// 7: Taste fades with the reader's answering time instead of standing
    /// forever, and the tables became derived from the retained log rather than a
    /// parallel history that outlived it.
    static let currentVersion = 7
    static let maxEvents = 800

    var version: Int = ReaderLearningModel.currentVersion
    var events: [ReaderLearningEvent] = []
    var sourceAffinities: [String: ReaderLearningAffinity] = [:]
    var typeAffinities: [BookPageType: ReaderLearningAffinity] = [:]
    var tagAffinities: [String: ReaderLearningAffinity] = [:]
    /// Exact-page learning sits below type/source learning. Optional preserves
    /// backward decoding; it is materialized on the first new interaction.
    var contentAffinities: [String: ReaderLearningAffinity]? = nil
    var dailyDigests: [ReaderLearningDailyDigest] = []
    var lastUpdatedAt: Date?

    init() {}

    /// Self-healing decode. A ledger written before crossings were scored is
    /// rebuilt from its own event log on the way in, so every read path gets a
    /// migrated model without each of them having to know about it.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        events = try container.decodeIfPresent([ReaderLearningEvent].self, forKey: .events) ?? []
        sourceAffinities = try container.decodeIfPresent([String: ReaderLearningAffinity].self, forKey: .sourceAffinities) ?? [:]
        typeAffinities = try container.decodeIfPresent([BookPageType: ReaderLearningAffinity].self, forKey: .typeAffinities) ?? [:]
        tagAffinities = try container.decodeIfPresent([String: ReaderLearningAffinity].self, forKey: .tagAffinities) ?? [:]
        contentAffinities = try container.decodeIfPresent([String: ReaderLearningAffinity].self, forKey: .contentAffinities)
        dailyDigests = try container.decodeIfPresent([ReaderLearningDailyDigest].self, forKey: .dailyDigests) ?? []
        lastUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .lastUpdatedAt)

        if version < Self.currentVersion {
            rebuildAffinitiesFromEvents()
            version = Self.currentVersion
        }
    }

    mutating func record(_ event: ReaderLearningEvent) {
        events.append(event)
        if events.count > Self.maxEvents {
            events = Array(events.suffix(Self.maxEvents))
        }

        apply(event)
        lastUpdatedAt = event.occurredAt
        rebuildDailyDigest(for: event.dayID)
    }

    /// Fold one event into the affinity tables without touching the event log,
    /// so a migration can replay history through exactly the same path a live
    /// interaction takes.
    private mutating func apply(_ event: ReaderLearningEvent) {
        guard !event.isMomentumOnly, event.allowsCurationLearning else { return }
        sourceAffinities[event.sourceID, default: ReaderLearningAffinity()].record(event)
        typeAffinities[event.type, default: ReaderLearningAffinity()].record(event)
        let contentKey = event.contentKey ?? event.varietyKey
        var exact = contentAffinities ?? [:]
        exact[contentKey, default: ReaderLearningAffinity()].record(event)
        contentAffinities = exact
        for tag in event.tags.prefix(8) {
            tagAffinities[tag, default: ReaderLearningAffinity()].record(event)
        }
    }

    /// Discard the affinity tables and rebuild them from the retained event
    /// log. Used when the scoring rules change under an existing Book: the
    /// counters a older ledger never kept are recovered rather than left at
    /// zero. Fidelity is bounded by `maxEvents`: crossings older than the
    /// retained window are gone, and the Book relearns them from here.
    mutating func rebuildAffinitiesFromEvents() {
        sourceAffinities = [:]
        typeAffinities = [:]
        tagAffinities = [:]
        contentAffinities = [:]
        for event in events {
            apply(event)
        }
        lastUpdatedAt = events.last?.occurredAt ?? lastUpdatedAt
    }

    /// The moment every faded total is read against: the reader's most recent
    /// answer anywhere in the Book. A family that has gone quiet while the reader
    /// kept answering elsewhere argues progressively less, while a reader who has
    /// simply been away loses nothing: their last session is still the present
    /// as far as taste is concerned.
    private var tasteReference: Date? {
        lastUpdatedAt ?? events.last?.occurredAt
    }

    func scoreAdjustment(for page: SurfacePage) -> Int {
        let asOf = tasteReference
        let source = sourceAffinities[page.sourceID]?.curationAdjustment(scale: 4, maximum: 10, asOf: asOf) ?? 0
        let type = typeAffinities[page.type]?.curationAdjustment(scale: 5, maximum: 12, asOf: asOf) ?? 0
        let currentContent = contentAffinities?[page.curatorContentNoveltyKey]?
            .curationAdjustment(scale: 5, maximum: 10, asOf: asOf) ?? 0
        let priorContent = page.curatorLegacyContentNoveltyKey == page.curatorContentNoveltyKey
            ? 0
            : (contentAffinities?[page.curatorLegacyContentNoveltyKey]?
                .curationAdjustment(scale: 5, maximum: 10, asOf: asOf) ?? 0)
        // Keep the same exact-Page ceiling while retaining older evidence
        // when new events start arriving under the catalogue identity.
        let content = max(-10, min(10, currentContent + priorContent))
        let tag = page.readerLearningTags
            .compactMap { tagAffinities[$0]?.curationAdjustment(scale: 4, maximum: 4, asOf: asOf) }
            .sorted(by: >)
            .prefix(3)
            .reduce(0, +)
        // Shared family learning establishes the broad lane; exact-page
        // learning remains visible above that common baseline so two Pages in
        // the same source/type can still separate. Neither layer may overpower
        // discovery.
        let family = max(-8, min(8, source + type + tag))
        let taste = max(-12, min(12, family + content))
        return max(-12, min(Self.maximumAdjustment, taste + crossingAdjustment(for: page)))
    }

    /// The ceiling on `scoreAdjustment`. The six points above the taste cap of
    /// 12 are reachable only through `crossingAdjustment`: nothing a reader
    /// does inside the Book can buy them.
    static let maximumAdjustment = 18

    /// How strongly the reader's own history argues for a story recipe and the
    /// lane it belongs to.
    ///
    /// The Curator has always made the final pick between the four recipe
    /// variants a Story Page arrives as, but the engine that *builds* those
    /// four never heard what the Curator learned: it narrowed ~35 recipes
    /// using consequence-derived boosts alone. So a recipe the reader reliably
    /// kept, and walked out into their life after, could not improve its odds
    /// of being offered at all. This is the missing return path.
    ///
    /// The recipe is the more specific claim and outweighs its lane.
    ///
    /// As on the desk, the taste terms saturate quickly: four signals is
    /// enough to peg both, so a crossing and a tapped heart would otherwise
    /// end up arguing equally hard. The points above `storyTasteCeiling` are
    /// therefore reachable only through crossings: no amount of admiring a
    /// recipe inside the Book makes it as likely to be offered as one the
    /// reader walked out of the house after.
    static let storyTasteCeiling = 10
    static let storyCrossingHeadroom = 4
    static let storyAffinityCeiling = storyTasteCeiling + storyCrossingHeadroom

    func storyRecipeAffinity(recipeID: String, lane: String) -> Int {
        let asOf = tasteReference
        let recipe = tagAffinities["recipe:\(recipeID)".readerLearningNormalizedTag]
        let laneTag = tagAffinities["lane:\(lane)".readerLearningNormalizedTag]
        let taste = max(-Self.storyTasteCeiling, min(
            Self.storyTasteCeiling,
            (recipe?.curationAdjustment(scale: 4, maximum: 8, asOf: asOf) ?? 0)
                + (laneTag?.curationAdjustment(scale: 5, maximum: 5, asOf: asOf) ?? 0)
        ))
        let crossings = (recipe?.crossingScore(asOf: asOf) ?? 0) + (laneTag?.crossingScore(asOf: asOf) ?? 0)
        let crossing = min(Self.storyCrossingHeadroom, (crossings + 2) / 4)
        return max(-12, min(Self.storyAffinityCeiling, taste + crossing))
    }

    /// How much room exploration should still have for a given recipe.
    ///
    /// A flat jitter treats a recipe the Book has watched the reader answer
    /// twenty times exactly like one it has never shown. Exploration is only
    /// worth its noise while the Book is still ignorant, so the width closes
    /// as real signals accumulate: the Book stops rolling dice about a
    /// question its reader has already answered.
    /// Read against faded signals, so a question the reader answered twenty times
    /// two hundred answers ago reopens rather than staying closed on the strength
    /// of a conversation neither party remembers.
    func storyExplorationWidth(recipeID: String, fullWidth: Int = 5) -> Int {
        let signals = Int(
            (tagAffinities["recipe:\(recipeID)".readerLearningNormalizedTag]?
                .settledSignals(asOf: tasteReference) ?? 0).rounded()
        )
        guard signals > 0 else { return fullWidth }
        return max(1, fullWidth - min(fullWidth - 1, signals))
    }

    /// A curation budget that only real-life evidence can spend.
    ///
    /// The taste caps saturate quickly: two loves is enough to peg a family
    /// at the ceiling, so raising the weight of crossings inside `rawScore`
    /// alone would get flattened before it reached the desk: a family the
    /// reader physically went outside for would rank identically to one they
    /// merely enjoyed looking at. This term sits outside that clamp so the
    /// distinction survives all the way to the desk.
    private func crossingAdjustment(for page: SurfacePage) -> Int {
        let asOf = tasteReference
        let family = (sourceAffinities[page.sourceID]?.crossingScore(asOf: asOf) ?? 0)
            + (typeAffinities[page.type]?.crossingScore(asOf: asOf) ?? 0)
        let familyPoints = min(6, (family + 1) / 2)
        // Whole families share a source and a type: every Story Page does,
        // whichever of the four recipe variants it is, so a family-level
        // score cannot tell one variant from another, and being shared it
        // saturates, hiding the differences underneath it. Where the reader
        // has history with a page's own tags, those decide instead. A recorded
        // tag with no crossings is real evidence too: it says this particular
        // lane or recipe is admired rather than acted on.
        let recordedTagScores = page.readerLearningTags
            .compactMap { tagAffinities[$0]?.crossingScore(asOf: asOf) }
        guard let bestTag = recordedTagScores.max() else { return familyPoints }
        return min(6, (bestTag + 1) / 2)
    }

    func metrics(days: [BookDay] = [], now: Date = Date(), calendar _: Calendar = .current) -> ReaderLearningMetrics {
        let learningEvents = events.filter(\.allowsCurationLearning)
        let firstEventAt = learningEvents.map(\.occurredAt).min()
        // Do not flatten the archive here. `BookPage` is a large value, and
        // relationship snapshots can be requested from an already-deep SwiftUI
        // sheet update. A streaming minimum has the same meaning without a
        // temporary array of every kept Page.
        var firstPageAt: Date?
        for day in days {
            for page in day.pages where firstPageAt == nil || page.createdAt < firstPageAt! {
                firstPageAt = page.createdAt
            }
        }
        let firstTouch = [firstEventAt, firstPageAt].compactMap { $0 }.min()
        // This is elapsed tenure, not a civil-calendar label. Duration arithmetic
        // preserves that meaning (including the first-day floor) without asking
        // ICU to descend through Calendar and time-zone rules. This metric is also
        // read by relationship projection, which can be reached from SwiftUI's
        // already-deep sheet update on older installs.
        let tenureDays = firstTouch.map {
            max(1, Int(max(0, now.timeIntervalSince($0)) / 86_400))
        } ?? 0
        let totals = learningEvents.reduce(into: [ReaderLearningAction: Int]()) { counts, event in
            counts[event.action, default: 0] += 1
        }
        return ReaderLearningMetrics(
            tenureDays: tenureDays,
            eventCount: learningEvents.count,
            meaningfulEventCount: learningEvents.filter {
                switch $0.action {
                case .acted, .broughtFromElsewhere, .followedThread, .keepsakeEarned, .kept, .dismissed, .loved, .missed:
                    return true
                case .surfaced, .opened, .recognized:
                    return false
                }
            }.count,
            kept: totals[.kept] ?? 0,
            dismissed: totals[.dismissed] ?? 0,
            loved: totals[.loved] ?? 0,
            missed: totals[.missed] ?? 0,
            learnedSurfaceCount: sourceAffinities.values.filter { $0.meaningfulSignals > 0 }.count,
            activeDigestCount: dailyDigests.count
        )
    }

    func momentumMetrics() -> ReaderMomentumMetrics {
        let learningEvents = events.filter(\.allowsCurationLearning)
        let openedEvents = learningEvents.filter { $0.action == .opened }
        let actedEvents = learningEvents.filter { $0.action == .acted }
        let recognized = learningEvents.filter { $0.action == .recognized }.count
        let followed = learningEvents.filter { $0.action == .followedThread }.count
        let keepsakes = learningEvents.filter { $0.action == .keepsakeEarned }.count
        var responseTimes: [TimeInterval] = []

        for opened in openedEvents {
            guard let acted = actedEvents.first(where: {
                $0.surfaceID == opened.surfaceID && $0.occurredAt >= opened.occurredAt
            }) else { continue }
            responseTimes.append(acted.occurredAt.timeIntervalSince(opened.occurredAt))
        }
        responseTimes.sort()
        let median: Double?
        if responseTimes.isEmpty {
            median = nil
        } else if responseTimes.count.isMultiple(of: 2) {
            let upper = responseTimes.count / 2
            median = (responseTimes[upper - 1] + responseTimes[upper]) / 2
        } else {
            median = responseTimes[responseTimes.count / 2]
        }

        let surfacedEvents = learningEvents.filter { $0.action == .surfaced }
        var unprompted = 0
        var prompted = 0
        for capture in learningEvents where
            capture.action == .kept
                || capture.action == .keepsakeEarned
                || capture.action == .broughtFromElsewhere {
            let wasPrompted: Bool
            if capture.tags.contains("unprompted-capture") {
                wasPrompted = false
            } else if capture.tags.contains("prompted-capture") {
                wasPrompted = true
            } else if capture.action == .broughtFromElsewhere {
                // The extension has the honest prompt receipt; unrelated app
                // openings must not launder an outside discovery into a reply.
                wasPrompted = false
            } else {
                wasPrompted = surfacedEvents.contains { surfaced in
                    let sameThread = surfaced.surfaceID == capture.surfaceID
                        || (
                            surfaced.contentKey?.nonEmpty != nil
                                && surfaced.contentKey?.nonEmpty == capture.contentKey?.nonEmpty
                        )
                    return sameThread
                        && surfaced.occurredAt <= capture.occurredAt
                        && capture.occurredAt.timeIntervalSince(surfaced.occurredAt) <= Self.unpromptedCaptureWindow
                }
            }
            if wasPrompted { prompted += 1 } else { unprompted += 1 }
        }

        return ReaderMomentumMetrics(
            opened: openedEvents.count,
            acted: actedEvents.count,
            recognized: recognized,
            followedThreads: followed,
            keepsakesEarned: keepsakes,
            actionsWithinThirtySeconds: responseTimes.filter { $0 <= 30 }.count,
            medianOpenToActionSeconds: median,
            unpromptedCaptures: unprompted,
            promptedCaptures: prompted
        )
    }

    /// How long after the Book lays out a desk a capture still counts as
    /// answering that desk rather than arriving on the reader's own initiative.
    static let unpromptedCaptureWindow: TimeInterval = 3600

    /// Native Page interactions can record an `.acted` event without reviving
    /// the removed generic capture box. A Keep is the universal native action;
    /// this gate prevents it from double-counting Pages whose game, choice, or
    /// ritual already recorded an action after opening.
    func needsNativeAction(for surfaceID: String) -> Bool {
        guard let openIndex = events.lastIndex(where: {
            $0.surfaceID == surfaceID && $0.action == .opened
        }) else {
            return false
        }
        return !events[events.index(after: openIndex)...].contains {
            $0.surfaceID == surfaceID && $0.action == .acted
        }
    }

    /// Returns the earlier deliberate encounter that makes today's opening a
    /// genuine return. Mere serving does not begin a thread, and one thread can
    /// earn at most one return receipt per local day.
    func followedThreadOrigin(
        surfaceID: String,
        contentKey: String?,
        now: Date,
        calendar: Calendar = .current
    ) -> ReaderLearningEvent? {
        let todayID = BookDay.id(for: now, calendar: calendar)
        let prior = events.filter { event in
            guard event.occurredAt < now,
                  !calendar.isDate(event.occurredAt, inSameDayAs: now) else {
                return false
            }
            let sameThread = event.surfaceID == surfaceID
                || (
                    contentKey?.nonEmpty != nil
                        && event.contentKey?.nonEmpty == contentKey?.nonEmpty
                )
            guard sameThread else { return false }
            switch event.action {
            case .opened, .acted, .recognized, .broughtFromElsewhere,
                    .followedThread, .keepsakeEarned, .kept, .loved:
                return true
            case .surfaced, .dismissed, .missed:
                return false
            }
        }
        guard let origin = prior.max(by: { $0.occurredAt < $1.occurredAt }) else {
            return nil
        }
        let alreadyRecorded = events.contains {
            $0.action == .followedThread
                && $0.dayID == todayID
                && (
                    $0.surfaceID == surfaceID
                        || (
                            contentKey?.nonEmpty != nil
                                && $0.contentKey?.nonEmpty == contentKey?.nonEmpty
                        )
                )
        }
        return alreadyRecorded ? nil : origin
    }

    func insights(now: Date = Date(), limit: Int = 4) -> [ReaderLearningInsight] {
        var insights: [ReaderLearningInsight] = []
        if let warming = strongestType(warming: true) {
            insights.append(ReaderLearningInsight(
                id: "warming-type-\(warming.type.rawValue)",
                kind: .warmingType,
                line: "\(warming.type.shortTitle) is warming in the margins.",
                evidence: {
                    let positive = warming.affinity.kept + warming.affinity.loved + warming.affinity.crossingSignals
                    let cooling = warming.affinity.dismissed + warming.affinity.missed
                    let crossings = warming.affinity.crossingSignals
                    let base = "\(positive) positive signals, \(cooling) cooling signals."
                    guard crossings > 0 else { return base }
                    return "\(base) \(crossings) of them left the page."
                }(),
                strength: warming.affinity.rawScore
            ))
        }
        if let cooling = strongestType(warming: false) {
            insights.append(ReaderLearningInsight(
                id: "cooling-type-\(cooling.type.rawValue)",
                kind: .coolingType,
                line: "I'm letting \(cooling.type.shortTitle.lowercased()) rest.",
                evidence: "\(cooling.affinity.dismissed + cooling.affinity.missed) cooling signals.",
                strength: abs(cooling.affinity.rawScore)
            ))
        }
        if let tag = strongestTag() {
            insights.append(ReaderLearningInsight(
                id: "warming-tag-\(tag.key)",
                kind: .warmingTag,
                line: "A pattern keeps returning: \(tag.key.replacingOccurrences(of: "-", with: " ")).",
                evidence: "\(tag.affinity.kept + tag.affinity.loved) positive signals taught this tag.",
                strength: tag.affinity.rawScore
            ))
        }
        if let hour = strongestPositiveHour() {
            insights.append(ReaderLearningInsight(
                id: "time-window-\(hour)",
                kind: .timeWindow,
                line: "I'm learning when pages land.",
                evidence: "Positive keeps cluster around \(Self.hourLabel(hour)).",
                strength: 4
            ))
        }
        let metrics = metrics(now: now)
        if metrics.meaningfulEventCount >= 6 {
            insights.append(ReaderLearningInsight(
                id: "compounding-\(metrics.meaningfulEventCount)",
                kind: .compounding,
                line: "This Book is no longer starting from zero.",
                evidence: "\(metrics.meaningfulEventCount) reader decisions now shape curation across \(metrics.learnedSurfaceCount) surfaces.",
                strength: min(20, metrics.meaningfulEventCount)
            ))
        }
        return insights
            .sorted {
                if $0.strength == $1.strength { return $0.id < $1.id }
                return $0.strength > $1.strength
            }
            .prefix(limit)
            .map { $0 }
    }

    func shortSummary(now: Date = Date()) -> String? {
        let metrics = metrics(now: now)
        guard metrics.meaningfulEventCount >= 3 else { return nil }

        var clauses: [String] = []
        if let warming = strongestType(warming: true) {
            clauses.append("\(warming.type.shortTitle) has been landing")
        }
        if let tag = strongestTag() {
            clauses.append("\(tag.key.replacingOccurrences(of: "-", with: " ")) keeps returning")
        }
        if let cooling = strongestType(warming: false) {
            clauses.append("\(cooling.type.shortTitle.lowercased()) wants more quiet")
        }
        if let hour = strongestPositiveHour() {
            clauses.append("pages tend to meet you in the \(Self.hourLabel(hour))")
        }

        guard !clauses.isEmpty else {
            return "\(metrics.meaningfulEventCount) choices have started shaping the next prompts."
        }
        return clauses.prefix(3).joined(separator: "; ") + "."
    }

    func promptLines(now: Date = Date(), limit: Int = 4) -> [String] {
        insights(now: now, limit: limit).map { "\($0.line) \($0.evidence)" }
    }

    func merged(with imported: ReaderLearningModel) -> ReaderLearningModel {
        var merged = ReaderLearningModel()
        for event in (events + imported.events).sorted(by: { $0.occurredAt < $1.occurredAt }) {
            if !merged.events.contains(where: { $0.id == event.id }) {
                merged.record(event)
            }
        }
        return merged
    }

    private mutating func rebuildDailyDigest(for dayID: String) {
        let dayEvents = events.filter {
            $0.dayID == dayID && $0.allowsCurationLearning
        }
        guard !dayEvents.isEmpty else { return }
        let positiveActions: Set<ReaderLearningAction> = [.kept, .loved]
        let negativeActions: Set<ReaderLearningAction> = [.dismissed, .missed]

        let typeScores = dayEvents.reduce(into: [BookPageType: Int]()) { scores, event in
            if positiveActions.contains(event.action) { scores[event.type, default: 0] += 1 }
            if negativeActions.contains(event.action) { scores[event.type, default: 0] -= 1 }
        }
        let tagScores = dayEvents.reduce(into: [String: Int]()) { scores, event in
            for tag in event.tags {
                if positiveActions.contains(event.action) { scores[tag, default: 0] += 1 }
                if negativeActions.contains(event.action) { scores[tag, default: 0] -= 1 }
            }
        }

        let digest = ReaderLearningDailyDigest(
            dayID: dayID,
            learnedAt: dayEvents.map(\.occurredAt).max() ?? Date(),
            eventCount: dayEvents.count,
            strongestType: typeScores.filter { $0.value > 0 }.max { $0.value < $1.value }?.key,
            strongestTag: tagScores.filter { $0.value > 0 }.max { $0.value < $1.value }?.key,
            coolingType: typeScores.filter { $0.value < 0 }.min { $0.value < $1.value }?.key
        )
        dailyDigests.removeAll { $0.dayID == dayID }
        dailyDigests.append(digest)
        dailyDigests = Array(dailyDigests.sorted { $0.learnedAt < $1.learnedAt }.suffix(45))
    }

    private func strongestType(warming: Bool) -> (type: BookPageType, affinity: ReaderLearningAffinity)? {
        typeAffinities
            .filter { _, affinity in
                affinity.meaningfulSignals >= 2 && (warming ? affinity.rawScore > 0 : affinity.rawScore < 0)
            }
            .map { (type: $0.key, affinity: $0.value) }
            .sorted {
                let left = abs($0.affinity.rawScore)
                let right = abs($1.affinity.rawScore)
                if left == right { return $0.type.rawValue < $1.type.rawValue }
                return left > right
            }
            .first
    }

    private func strongestTag() -> (key: String, affinity: ReaderLearningAffinity)? {
        tagAffinities
            .filter { key, affinity in
                affinity.rawScore > 0 && affinity.meaningfulSignals >= 2 && !Self.ignoredInsightTags.contains(key)
            }
            .map { (key: $0.key, affinity: $0.value) }
            .sorted {
                if $0.affinity.rawScore == $1.affinity.rawScore { return $0.key < $1.key }
                return $0.affinity.rawScore > $1.affinity.rawScore
            }
            .first
    }

    private func strongestPositiveHour() -> Int? {
        let counts = events.reduce(into: [Int: Int]()) { counts, event in
            guard event.allowsCurationLearning else { return }
            switch event.action {
            case .kept, .loved:
                counts[event.hour, default: 0] += 1
            default:
                break
            }
        }
        return counts.filter { $0.value >= 2 }.sorted {
            if $0.value == $1.value { return $0.key < $1.key }
            return $0.value > $1.value
        }.first?.key
    }

    private static func hourLabel(_ hour: Int) -> String {
        switch hour {
        case 5..<12: return "morning"
        case 12..<17: return "afternoon"
        case 17..<22: return "evening"
        default: return "night"
        }
    }

    private static let ignoredInsightTags: Set<String> = [
        "book-notices", "literary-continuity", "patterns", "clusters"
    ]
}

enum ReaderAttentionMasteryStage: String, Codable, CaseIterable, Equatable {
    case notice
    case name
    case connect
    case transform

    var title: String { rawValue.uppercased() }

    static func current(for learning: ReaderLearningModel) -> Self {
        let actedSurfaceIDs = Set(learning.events.compactMap { event -> String? in
            switch event.action {
            case .acted, .followedThread, .kept, .loved:
                return event.surfaceID
            default:
                return nil
            }
        })
        switch actedSurfaceIDs.count {
        case 0..<4: return .notice
        case 4..<12: return .name
        case 12..<30: return .connect
        default: return .transform
        }
    }
}

struct MomentaryActionPrompt: Equatable {
    var stage: ReaderAttentionMasteryStage
    var question: String
    var placeholder: String
    var buttonTitle: String
}

struct MomentaryActionOutcome: Equatable {
    var recognitionLine: String
}

/// A replenished published desk window. Slot keys survive cadence-rotated page
/// ids, while resolved slots are continuously replaced from the Curator's
/// already-ranked reserve.
/// The Pages whose leaves the reader has actually had in front of them this
/// session, by Page id. The folio records on every turn; background curation
/// reads it so it never changes a leaf the reader has already met. Kept out
/// of SwiftUI state on purpose: a turn must not re-render the desk.
final class DeskLeafSightings: @unchecked Sendable {
    static let shared = DeskLeafSightings()

    private let lock = NSLock()
    private var ids: Set<String> = []

    func record<S: Sequence>(_ pageIDs: S) where S.Element == String {
        lock.lock(); defer { lock.unlock() }
        // A long session's ids are cheap, but never let the set grow forever.
        if ids.count > 4_000 { ids.removeAll(keepingCapacity: true) }
        ids.formUnion(pageIDs)
    }

    func contains(_ pageID: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return ids.contains(pageID)
    }

    var snapshot: Set<String> {
        lock.lock(); defer { lock.unlock() }
        return ids
    }

    func reset() {
        lock.lock(); defer { lock.unlock() }
        ids.removeAll()
    }
}

struct BookDeskRound: Equatable {
    /// A new bell or session must reach an already published folio too. Hold
    /// the leaf being read, but let timed arrivals use another ordinary chair.
    static func renewingScheduledPages(
        in desk: [SurfacePage],
        from rebuilt: [SurfacePage],
        protecting protectedIDs: Set<String> = [],
        now: Date = Date(),
        capacity: Int = reserveCapacity
    ) -> [SurfacePage] {
        guard capacity > 0 else { return desk }
        var next = desk.filter { page in
            guard page.type == .academyClass, !protectedIDs.contains(page.id),
                  let rawEnd = page.payload.metadata["sessionEndTimestamp"],
                  let end = Double(rawEnd) else { return true }
            return now.timeIntervalSince1970 < end
        }
        for incoming in rebuilt.prefix(capacity) where incoming.hasScheduledCuratorAppearance {
            guard !next.contains(where: { $0.id == incoming.id }) else { continue }
            if let existing = next.firstIndex(where: { $0.type == incoming.type }) {
                guard !protectedIDs.contains(next[existing].id) else { continue }
                next[existing] = incoming
                continue
            }
            if next.count >= capacity {
                guard let victim = next.lastIndex(where: {
                    !protectedIDs.contains($0.id) && !BookCurator.holdsItsChair($0)
                        && $0.payload.metadata["curatorPreparedArtifact"] != "true"
                }) else { continue }
                next.remove(at: victim)
            }
            next.insert(incoming, at: min(BookDeskRound.openingCapacity, next.count))
        }
        // An expired session may have left a vacancy. Ordinary refreshed
        // material can fill it without replacing any surviving encounter.
        var occupiedKeys = Set(next.flatMap(\.curatorDeskExclusionKeys))
        for page in rebuilt where next.count < capacity {
            guard page.curatorDeskExclusionKeys.isDisjoint(with: occupiedKeys) else { continue }
            next.append(page)
            occupiedKeys.formUnion(page.curatorDeskExclusionKeys)
        }
        return next
    }

    /// Source/type slots group many authored scenes together. Background
    /// refresh must not swap their prose or route under a reader. Runtime
    /// access/expiry cleanup and explicit retirement remain authoritative.
    static func refreshingSurvivor(_ current: SurfacePage, with candidate: SurfacePage?) -> SurfacePage {
        if current.payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true" {
            return current
        }
        return candidate ?? current
    }

    /// A monthly story scene that has come due again takes the front of a
    /// published desk, and the scene it was offered before leaves. Nothing else
    /// on the desk is reordered or replaced, except that a full desk gives up
    /// its last leaf. A scene the reader is partway through is never taken.
    static func renewingStoryScene(
        in desk: [SurfacePage],
        from rebuilt: [SurfacePage],
        protecting protectedIDs: Set<String> = [],
        capacity: Int = reserveCapacity
    ) -> [SurfacePage] {
        guard capacity > 0,
              let incoming = rebuilt.first(where: \.isAuthoredStoryScenePage),
              !desk.contains(where: { $0.id == incoming.id }),
              !desk.contains(where: { $0.isAuthoredStoryScenePage && protectedIDs.contains($0.id) })
        else { return desk }
        var next = desk.filter { !$0.isAuthoredStoryScenePage }
        if next.count >= capacity {
            guard let victim = next.lastIndex(where: {
                !protectedIDs.contains($0.id) && !BookCurator.holdsItsChair($0)
                    && $0.payload.metadata["curatorPreparedArtifact"] != "true"
            }) else { return desk }
            next.remove(at: victim)
        }
        next.insert(incoming, at: 0)
        if next.count > capacity { next.removeLast(next.count - capacity) }
        return next
    }

    /// The opening — the Pages the reader meets first, and the only ones the
    /// old three-card desk ever showed at once. It still names the head of the
    /// block for scoring purposes; it is no longer "everything the reader can
    /// see", because the folio publishes the whole block as turnable leaves.
    static let openingCapacity = 3
    /// What the reader can actually reach by turning: the published block, and
    /// the size of each further pull when they ask to go deeper.
    static let reserveCapacity = 9
    /// Ranked material held back for those further pulls. Never displayed whole.
    static let candidateBenchCapacity = 27
    /// Exploration keeps room for siblings from every eligible Page type,
    /// rather than retaining only the families that won the opening sample.
    static var explorationBenchCapacity: Int {
        BookPageType.allCases.count * BookCurator.reserveSiblingsPerType
    }

    enum Resolution: Equatable { case waiting, opened, passed }
    private(set) var resolutions: [String: Resolution] = [:]
    var slotKeys: Set<String> { Set(resolutions.keys) }
    var hasPublishedPages: Bool { !resolutions.isEmpty }
    func isTracking(_ page: SurfacePage) -> Bool { resolutions[page.deskSlotKey] != nil }
    var isTouched: Bool { resolutions.values.contains { $0 != .waiting } }

    mutating func begin(with pages: [SurfacePage]) {
        var keys: [String] = []
        for page in pages where keys.count < Self.reserveCapacity && !keys.contains(page.deskSlotKey) {
            keys.append(page.deskSlotKey)
        }
        resolutions = Dictionary(uniqueKeysWithValues: keys.map { ($0, .waiting) })
    }
    /// Launch enrichment may deepen an untouched desk before the reader acts.
    /// If its logical slots change, track the Pages that are actually visible.
    /// Once any Page has been resolved, the published encounter is frozen.
    mutating func reconcileUntouched(with pages: [SurfacePage]) {
        guard !isTouched else { return }
        begin(with: pages)
    }
    /// Repairs the tracker after a fallback retirement publishes a different
    /// page into an existing desk. Existing answers survive by logical slot;
    /// genuinely new slots enter as waiting. This keeps a recovered desk from
    /// sending its next swipe back through the slow, untracked fallback path.
    mutating func reconcilePublished(with pages: [SurfacePage]) {
        var next: [String: Resolution] = [:]
        for page in pages.prefix(Self.reserveCapacity) where next[page.deskSlotKey] == nil {
            next[page.deskSlotKey] = resolutions[page.deskSlotKey] ?? .waiting
        }
        resolutions = next
    }
    /// Opening one Page does not discard the reserve. The Page remains a
    /// resolved member of the current window until it is kept or sent away,
    /// and every waiting card behind it remains available.
    mutating func openKeepingReserve(_ page: SurfacePage) { resolve(page, as: .opened) }
    mutating func open(_ page: SurfacePage) { resolve(page, as: .opened) }
    mutating func pass(_ page: SurfacePage) { resolve(page, as: .passed) }
    mutating func undoPass(_ page: SurfacePage) {
        guard resolutions[page.deskSlotKey] == .passed else { return }
        resolutions[page.deskSlotKey] = .waiting
    }
    private mutating func resolve(_ page: SurfacePage, as next: Resolution) {
        let key = page.deskSlotKey
        guard let current = resolutions[key], current != .opened else { return }
        if current == .passed && next == .passed { return }
        resolutions[key] = next
    }
}

/// The Book's last, local cupboard. These Pages never compete with a healthy
/// Curator result; they exist only so a new, heavily-disabled, or temporarily
/// underprepared Book can still offer something honest to read or do.
enum BookEvergreenPlayReserve {
    private struct Seed {
        var type: BookPageType
        var prompt: String
        var detail: String
        var body: String? = nil
        var tags: String
        /// Anything the page type needs in order to be a working Page rather
        /// than an empty frame. A Believing without countersigns, or a Quip
        /// without a quip, opens and does nothing.
        var extraMetadata: [String: String] = [:]
    }

    private static let seeds: [Seed] = [
        Seed(type: .souvenir, prompt: "Steal One Sentence From Right Now", detail: "Look up. Grab one exact thing from this minute before it goes — a sound, a smell, what someone just said. Write it in the box below.", tags: "souvenir,noticing,exact-language"),
        Seed(type: .diary, prompt: "The Smallest True Thing", detail: "One sentence in the box below. Make it small and make it true. Don't tidy it up for me.", tags: "journal,truth,ordinary"),
        Seed(type: .mood, prompt: "What Weather Is In The Room?", detail: "Pick the weather that matches how you are, or write your own below. I'm not going to try to clear it up.", tags: "inner-weather,capacity,shelter"),
        Seed(
            type: .affirmations,
            // A Believing page puts the believing itself in the prompt. This
            // seed used to put a *title* there and offer nothing to react to,
            // so the card opened as an empty frame that asked the reader to do
            // all of the work. The premise is sound: a believing the reader
            // may amend is the countersign mechanic with a twist: it simply
            // needs an actual sentence to amend.
            prompt: "You're not behind. You're carrying more than the version of you who made the plan.",
            detail: "That one's mine. Keep it, cross it out, or write the truer one underneath. I'd rather have your sentence than mine.",
            tags: "believing,language,choice",
            extraMetadata: [
                "affirmationKind": "gift",
                "countersigns": "I'll keep it.||Not quite.||We'll see.",
                "placeholder": "The truer version is…",
                "surfaceLabel": "Believing"
            ]
        ),
        Seed(type: .aboutYou, prompt: "One Thing I Should Know", detail: "Tell me something about you in the box below. Odd, dull, inconvenient, whatever. I'd rather know than guess.", tags: "about-you,curiosity,reader-authored"),
        Seed(type: .body, prompt: "Where Is Today Sitting In You?", detail: "Shoulders? Jaw? Stomach? Feet? Write where it's sitting below. I'm not going to diagnose you and you don't have to fix it.", tags: "body,noticing,capacity"),
        Seed(type: .fuel, prompt: "What Would Make The Next Hour Kinder?", detail: "Water, food, a walk, a nap, warmth, fresh air, or something better. Name one below and go and get it.", tags: "fuel,care,next-hour"),
        Seed(
            type: .quotes,
            prompt: "A Sentence Looking For Company",
            detail: "Here's a line off my shelves. Say below whether it has anything to do with your day, or tell me it doesn't.",
            body: "“To see a World in a Grain of Sand and a Heaven in a Wild Flower.”\n\nWilliam Blake",
            tags: "quote,language,reading",
            extraMetadata: [
                "quote": "To see a World in a Grain of Sand and a Heaven in a Wild Flower.",
                "quoteAuthor": "William Blake"
            ]
        ),
        Seed(
            type: .quip,
            prompt: "The Margin Has Something To Add",
            detail: "A bit of Academy nonsense that shoved its way in here. Tell me what you make of it below.",
            body: "The Academy has ruled that every obvious fact must spend one afternoon wearing a false moustache. This is called perspective.",
            tags: "quip,play,academy"
        ),
        Seed(type: .wonderCompass, prompt: "Point Somewhere Slightly Sideways", detail: "Do one small thing differently in the next hour — a new route, a slower look, the other chair. Then come back and write what you noticed.", tags: "wonder-compass,detour,noticing"),
        // Not `.note`. A `.note` Page is a note *written to* the reader by a Cast
        // member: it has no text of its own, asks to be generated ("Let me
        // write"), and arrived as a letter from whoever the Book picked. This
        // card is the opposite, a note the reader writes to tomorrow, so it is a
        // Loose Page: blank, in the reader's hand, kept. (Each seed needs its own
        // Page type, since a type is one desk slot, so it can't share souvenir.)
        Seed(type: .plainPage, prompt: "Leave A Note Where Tomorrow Can Find It", detail: "Write something below for the you who wakes up tomorrow. A warning, a nudge, a kindness. They'll find it.", tags: "tomorrow,note-to-self,reader-authored"),
        Seed(type: .rest, prompt: "A Page With No Ambition", detail: "Nothing is being asked of you here. Sit for one breath, or shut me and go. The Page will keep.", tags: "rest,shelter,no-pressure")
    ]

    /// How long a cupboard Page is kept off the desk once it has been served.
    static let restDays: Double = 3

    /// The cupboard's Pages for this moment.
    ///
    /// It used to be thirteen fixed Pages in a fixed order, so every short desk
    /// was topped up with the same Believing, the same journal prompt and the
    /// same quote, in the same order, on every launch. Now the three families
    /// that have a real catalogue (Believings, Quotes, Journal prompts) draw
    /// from it, the unseen first and then the longest-ago, and the starting
    /// point moves with the two-hour slot. Because the catalogue families
    /// always fall back to the longest-ago, the cupboard can always supply
    /// Pages; it is the other nine seeds that rest.
    ///
    /// - Parameters:
    ///   - history: the reader's served history. Empty means the caller cannot
    ///     say, and nothing is rested.
    ///   - variantsPerCatalogue: how many different Believings, Quotes and
    ///     Journal prompts to offer at once. A single desk wants one of each;
    ///     "Explore deeper" wants enough to fill a pull.
    ///   - restsFixedSeeds: whether the nine fixed seeds are held off the desk
    ///     for `restDays` after being served. Turned off only when recycling.
    static func pages(
        now: Date,
        generation: Int = 0,
        history: [String: SurfaceHistoryRecord] = [:],
        variantsPerCatalogue: Int = 1,
        restsFixedSeeds: Bool = true
    ) -> [SurfacePage] {
        // Two hours, not six: a reader who restarts after an afternoon should
        // not meet the cupboard in the order they met it at lunch.
        let slot = SurfaceCadence.slotID(for: now, hours: 2)
        let generation = max(0, generation)
        let resolved = resolvedSeeds(
            now: now, slot: slot, history: history,
            variants: max(1, variantsPerCatalogue)
        )
        // Slot only, never generation: a Page's identity must not change when
        // the reader dismisses something, or dismissing it brings it back as a
        // stranger. Generation mints another *seating*, not another Page.
        let start = resolved.isEmpty ? 0 : abs(slot.stableHash) % resolved.count
        let rotated = Array(resolved[start...] + resolved[..<start])
        return rotated.enumerated().map { index, entry in
            let seed = entry.seed
            return SurfacePage(
                id: "evergreen-play-\(seed.type.rawValue)-\(slot)-g\(generation)-\(index)",
                type: seed.type,
                // This last-resort shelf is structural, not a disguised return
                // of a source the reader disabled. Normal source settings still
                // govern every ordinary Curator candidate above it.
                sourceID: "evergreen-play-reserve-\(seed.type.rawValue)",
                score: 20 - index,
                reason: "The deeper stacks are still gathering, so I opened my always-ready cupboard.",
                prompt: seed.prompt,
                detail: seed.detail,
                payload: BookPagePayload(
                    headline: seed.prompt,
                    body: seed.body ?? seed.detail,
                    metadata: seed.extraMetadata.merging([
                        "evergreenPlayReserve": "true",
                        // Structural play keeps the Book inexhaustible but is
                        // never allowed to masquerade as a causal assignment
                        // or teach the intimate Curator from emergency use.
                        "curationLearning": "forbidden",
                        // Deliberately free of `generation`. This key is the
                        // identity of the readable Page, and the rest interval
                        // in `allowsAutomaticSurface` is keyed on it, so
                        // folding a rotation counter in meant every dismissal
                        // minted a Page the Book had never seen, and the reader
                        // could not put the same card down. Dismissing it was
                        // what brought it back.
                        "noveltyKey": entry.noveltyKey,
                        "evergreenFixedSeed": entry.isFixed ? "true" : "false",
                        "tags": "\(seed.tags),\(ReaderLearningEvent.curationLearningForbiddenTag)"
                    ]) { _, structural in structural }
                )
            )
        }
        .filter { page in
            guard restsFixedSeeds, page.payload.metadata["evergreenFixedSeed"] == "true",
                  let record = page.curatorContentHistoryRecord(in: history) else { return true }
            return now.timeIntervalSince(record.lastShownAt) >= restDays * 86_400
        }
    }

    private struct ResolvedSeed {
        var seed: Seed
        var noveltyKey: String
        var isFixed: Bool = false
    }

    /// The thirteen seeds, with the three catalogue-backed ones expanded into
    /// `variants` entries each: the ones the reader has not met, then the ones
    /// they met longest ago. The rest keep their index as their identity.
    private static func resolvedSeeds(
        now: Date,
        slot: String,
        history: [String: SurfaceHistoryRecord],
        variants: Int
    ) -> [ResolvedSeed] {
        func shown(_ keys: [String]) -> Date? {
            keys.compactMap { history[$0]?.lastShownAt }.max()
        }
        /// Unseen entries first (the slot decides where in the catalogue they
        /// start, so the same shelf is not read in the same order twice), then
        /// the longest-ago. Never empty while the catalogue is not.
        func choose<T>(
            _ pool: [T], salt: String, shownKeys: (T) -> [String]
        ) -> [T] {
            guard !pool.isEmpty else { return [] }
            let offset = abs("\(slot)|\(salt)".stableHash) % pool.count
            let rotated = (0..<pool.count).map { pool[($0 + offset) % pool.count] }
            let unseen = rotated.filter { shown(shownKeys($0)) == nil }
            let seen = rotated
                .filter { shown(shownKeys($0)) != nil }
                .sorted { (shown(shownKeys($0)) ?? .distantPast) < (shown(shownKeys($1)) ?? .distantPast) }
            return Array((unseen + seen).prefix(variants))
        }
        return seeds.enumerated().flatMap { index, seed -> [ResolvedSeed] in
            let fallback = [ResolvedSeed(seed: seed, noveltyKey: "evergreen-\(index)", isFixed: true)]
            switch seed.type {
            case .affirmations:
                let gifts = AffirmationLibraryRegistry.allAffirmations.filter {
                    !$0.isPact && $0.text.count > 40
                }
                let chosen = choose(gifts, salt: "believing") {
                    ["content:catalogue-affirmations-affirmationID:\($0.id)", "affirmation:\($0.id)", "content:evergreen-play-reserve-affirmations:evergreen-affirmation-\($0.id)"]
                }
                guard !chosen.isEmpty else { return fallback }
                return chosen.map { entry in
                    ResolvedSeed(
                        seed: Seed(
                            type: .affirmations,
                            prompt: entry.text,
                            detail: entry.aside,
                            tags: "believing,\(entry.theme.lowercased())",
                            extraMetadata: [
                                "affirmationID": entry.id,
                                "packID": entry.packID,
                                "affirmationKind": "gift",
                                // An honest hedge is always on offer.
                                "countersigns": (entry.countersigns.contains("We'll see.")
                                    ? entry.countersigns
                                    : entry.countersigns + ["We'll see."]).joined(separator: "||"),
                                "placeholder": entry.placeholder,
                                "surfaceLabel": "Believing",
                                "folioTitle": entry.text
                            ]
                        ),
                        noveltyKey: "evergreen-affirmation-\(entry.id)"
                    )
                }
            case .quotes:
                let chosen = choose(QuoteLibraryRegistry.allQuotes, salt: "quote") {
                    ["content:catalogue-quotes-quoteID:\($0.id)", "content:evergreen-play-reserve-quotes:evergreen-quote-\($0.id)"]
                }
                guard !chosen.isEmpty else { return fallback }
                return chosen.map { quote in
                    ResolvedSeed(
                        seed: Seed(
                            type: .quotes,
                            prompt: seed.prompt,
                            detail: seed.detail,
                            body: "“\(quote.text)”\n\n\(quote.attributionLine)",
                            tags: "quote,language,reading",
                            extraMetadata: [
                                "quote": quote.text,
                                "quoteAuthor": quote.author,
                                "quoteID": quote.id
                            ]
                        ),
                        noveltyKey: "evergreen-quote-\(quote.id)"
                    )
                }
            case .diary:
                let pool = JournalPromptCatalog.entries.filter {
                    !$0.isCastAuthored && $0.context == .none
                        && !$0.question.contains("{") && !$0.deeperQuestion.contains("{")
                }
                let chosen = choose(pool, salt: "journal") {
                    ["content:catalogue-diary-journalPromptID:\($0.id)", "journal:\($0.id)", "content:evergreen-play-reserve-diary:evergreen-journal-\($0.id)"]
                }
                guard !chosen.isEmpty else { return fallback }
                return chosen.map { entry in
                    ResolvedSeed(
                        seed: Seed(
                            type: .diary,
                            prompt: entry.question,
                            detail: entry.deeperQuestion,
                            tags: "journal,journal-page,private,journal-prompt:\(entry.id),journal-family:\(entry.family.rawValue)",
                            extraMetadata: [
                                "journalPromptID": entry.id,
                                "journalFamily": entry.family.rawValue,
                                "journalDeeperQuestion": entry.deeperQuestion,
                                "placeholder": entry.placeholder
                            ]
                        ),
                        noveltyKey: "evergreen-journal-\(entry.id)"
                    )
                }
            default:
                return fallback
            }
        }
    }
}

enum EnchantedSnackFirstBeat: Equatable {
    case momentary(MomentaryActionPrompt)
    case native
}

/// Gives prose-first Pages one immediate act above their deeper material.
/// Pages that already open directly into a game, conversation, reading,
/// transaction, or multi-step ritual keep their native first move.
enum MomentaryAttentionEngine {
    static let pagesWithNativeFirstMove: Set<BookPageType> = [
        .askTheBook, .radio, .gamePage, .bookJump, .faeBargain, .bookFae,
        .pactVerdict, .pactErrand, .spell, .narrativeOS, .academyClass, .tarot,
        .enchantment, .inkrestOfficeHours, .twoReadings, .wordNegotiation,
        .plainPage, .bookOfYou, .mood, .aboutYou, .affirmations, .inventory,
        .marginsAtlas, .calendar, .location, .anchor, .wonderCompass, .elective
    ]

    static func prompt(
        for surface: SurfacePage,
        learning: ReaderLearningModel
    ) -> MomentaryActionPrompt? {
        if case let .momentary(prompt) = firstBeat(for: surface, learning: learning) { return prompt }
        return nil
    }

    static func firstBeat(
        for surface: SurfacePage,
        learning: ReaderLearningModel
    ) -> EnchantedSnackFirstBeat {
        guard !pagesWithNativeFirstMove.contains(surface.type),
              surface.payload.metadata["keptReadback"] != "true",
              !hasSpecializedFirstMove(surface) else {
            return .native
        }
        let stage = ReaderAttentionMasteryStage.current(for: learning)
        switch stage {
        case .notice:
            return .momentary(MomentaryActionPrompt(
                stage: stage,
                question: "What caught first?",
                placeholder: "One word is enough",
                buttonTitle: "Let it catch"
            ))
        case .name:
            return .momentary(MomentaryActionPrompt(
                stage: stage,
                question: "What has the strongest charge?",
                placeholder: "Name the detail",
                buttonTitle: "Give it ink"
            ))
        case .connect:
            return .momentary(MomentaryActionPrompt(
                stage: stage,
                question: "What does this touch in your life?",
                placeholder: "A person, place, memory, or object",
                buttonTitle: "Start the thread"
            ))
        case .transform:
            return .momentary(MomentaryActionPrompt(
                stage: stage,
                question: "What will you carry out of this Page?",
                placeholder: "One small change",
                buttonTitle: "Carry it out"
            ))
        }
    }

    private static func hasSpecializedFirstMove(_ surface: SurfacePage) -> Bool {
        let metadata = surface.payload.metadata
        return ["playfulMissionID", "anchorOffer", "anchorID", "moodChoice", "aboutYouChoice",
                "affirmationCountersign", "preparedRitual", "opensBookShop", "opensPagewright",
                "opensWonderCompassSection", "opensCapture", "opensBeliefMenu"].contains {
            metadata[$0]?.nonEmpty != nil
        }
    }

    static func recognition(
        for rawText: String,
        stage: ReaderAttentionMasteryStage
    ) -> String {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        let clipped = trimmed.count > 90
            ? String(trimmed.prefix(87)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
            : trimmed
        guard !clipped.isEmpty else { return "" }
        switch stage {
        case .notice:
            return "I catch “\(clipped)” before the rest of the Page can explain it."
        case .name:
            return "“\(clipped)” takes ink. The Page knows what you meant."
        case .connect:
            return "“\(clipped)” touches the Page. A thread has started."
        case .transform:
            return "“\(clipped)” leaves the Page with you. I mark the change."
        }
    }
}

struct CalendarEventSignal: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var startsAt: Date
    var endsAt: Date? = nil
    var isAllDay: Bool

    /// EventKit returns overlapping events, including multi-day and all-day
    /// events whose start precedes the requested day. Keep that meaning all
    /// the way to the printed strip. An end exactly at midnight is exclusive.
    func overlaps(_ interval: DateInterval) -> Bool {
        if let endsAt, endsAt > startsAt {
            return startsAt < interval.end && endsAt > interval.start
        }
        return startsAt >= interval.start && startsAt < interval.end
    }

    static func readingWindow(now: Date, horizonDays: Int, calendar: Calendar = .current) -> DateInterval {
        let start = calendar.startOfDay(for: now)
        let days = max(1, min(7, horizonDays))
        let end = calendar.date(byAdding: .day, value: days, to: start)
            ?? start.addingTimeInterval(Double(days) * 86_400)
        return DateInterval(start: start, end: end)
    }
}

extension SurfacePage {
    var isAuthoredStoryScenePage: Bool {
        payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true" && belongsToAuthoredIssue
    }

    var isAuthoredNarrativeOnlyPage: Bool {
        payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true"
            && payload.metadata[MonthlyIssuePageMetadata.interaction] == MonthlyIssueInteractionKind.none.rawValue
    }

    var isStoryPlayablePage: Bool {
        // A chosen path has already answered on this leaf. Do not invent a
        // fresh set of choices or require another choice before keeping it.
        guard payload.metadata["storyResultLeaf"] != "true" else { return false }
        switch type {
        case .narrativeOS:
            if payload.metadata["authoredStoryScene"] == "true" {
                return payload.metadata[MonthlyIssuePageMetadata.interaction]
                    == MonthlyIssueInteractionKind.choice.rawValue
            }
            return true
        case .bookFae:
            return true
        case .academyClass:
            // Event vignettes use the class folio, but their authored prose
            // must not be replaced by the generative classroom turn.
            return payload.metadata["worldEventBeatIDs"] == nil
        case .anchor:
            return payload.metadata["anchorOffer"] != "true" &&
                payload.metadata["anchorID"]?.nonEmpty != nil
        default:
            return false
        }
    }

    /// A rare, must-see moment the Book has earned the right to show: the
    /// first reading, a constellation naming, a sealed or opened wager. These
    /// are pinned above the desk's three lanes and are never evicted.
    var isDeskMilestone: Bool { payload.metadata["milestone"] == "true" }

    /// Timed appearances are owed by their source's calendar, not by taste.
    /// Ordinary prompts and evergreen fallbacks of these types have no bell.
    var hasScheduledCuratorAppearance: Bool {
        switch type {
        case .fuel, .mood:
            return payload.metadata["facultyWindowID"]?.nonEmpty != nil
        case .academyClass:
            return payload.metadata["sessionID"]?.nonEmpty != nil
                && curatorAutomaticRecurrenceHistoryKey != nil
        case .theBleed:
            // A dated edition, morning or evening, is a bell of its own.
            return curatorAutomaticRecurrenceHistoryKey != nil
        case .festival:
            return true
        default:
            return false
        }
    }

    /// What "the same page again" means to a reader: the content identity,
    /// not the surface id (which changes every slot).
    var varietyKey: String {
        // Before the compass family, because two different errands are two
        // different Pages. Every compass card — the run, the step, and each
        // mission — carries `compassFamily`, so filing missions under it made
        // 180 errands share one identity: rest, fatigue and de-duplication all
        // saw a single Page that had been shown constantly.
        if let id = payload.metadata["playfulMissionID"]?.nonEmpty { return "playful-mission:\(id)" }
        if let family = payload.metadata["compassFamily"]?.nonEmpty { return "compass:\(family)" }
        if let id = payload.metadata["pairID"]?.nonEmpty { return "tworeadings:\(id)" }
        if let id = payload.metadata["entityID"]?.nonEmpty { return "cast:\(id)" }
        if let id = payload.metadata["snippetID"]?.nonEmpty { return "snippet:\(id)" }
        if let id = payload.metadata["quipID"]?.nonEmpty { return "quip:\(id)" }
        if let id = payload.metadata["assetName"]?.nonEmpty { return "plate:\(id)" }
        if let id = payload.metadata["packArchetypeID"]?.nonEmpty { return "pack:\(id)" }
        if let id = payload.metadata["constellationID"]?.nonEmpty { return "constellation:\(id)" }
        if payload.metadata["chapterPrimer"] == "true",
           let stage = payload.metadata["primerStage"]?.nonEmpty {
            return "chapter-primer:\(stage)"
        }
        if payload.metadata["chapterBinding"] == "true" { return "chapter-binding" }
        if let id = payload.metadata["sessionID"]?.nonEmpty { return "session:\(id)" }
        if let id = payload.metadata["senderID"]?.nonEmpty { return "sender:\(id)" }
        if let id = payload.metadata["anchorID"]?.nonEmpty { return "anchor:\(id)" }
        if let id = payload.metadata["storyRecipeID"]?.nonEmpty { return "recipe:\(id)" }
        if let id = payload.metadata["journalPromptID"]?.nonEmpty { return "journal:\(id)" }
        if let id = payload.metadata["tarotSpreadID"]?.nonEmpty { return "tarot-spread:\(id)" }
        if let id = payload.metadata["storyFormID"]?.nonEmpty { return "form:\(id)" }
        if let id = payload.metadata["bookJumpID"]?.nonEmpty {
            let action = payload.metadata["bookJumpAction"]?.nonEmpty ?? "step"
            return "bookjump:\(id):\(action)"
        }
        if let id = payload.metadata["bookID"]?.nonEmpty { return "bookjump-book:\(id)" }
        if payload.metadata["firstDoorOrigin"] == "true" { return "first-door-origin" }
        if let id = payload.metadata["firstDoorApprenticeshipDay"]?.nonEmpty { return "first-door-apprenticeship:\(id)" }
        if let id = payload.metadata["tipID"]?.nonEmpty { return "tip:\(id)" }
        // Some dynamic families do not own a named catalog id. Their visible
        // copy is still an individual Page and must not collapse back into the
        // source family for curation or learning.
        return curatorContentNoveltyKey
    }

    /// The identity of the actual readable Page, independent of cadence ids and
    /// source-family rotation. Adapters may provide a semantic `noveltyKey`;
    /// otherwise the reader-visible copy forms a stable local fingerprint.
    var curatorContentNoveltyKey: String {
        // A catalogue entry stays one Page when its host, framing, cadence,
        // or emergency seating changes. Never file the whole type together.
        // Authored monthly atoms retain their own occurrence/content contract.
        if !belongsToAuthoredIssue {
            if type == .illustration, payload.metadata["plateID"] == nil,
               let id = payload.metadata["entityID"]?.nonEmpty {
                return "content:catalogue-illustration-entityID:\(id)"
            }
            for key in ["playfulMissionID", "wickerDareID", "journalPromptID",
                        "affirmationID", "quoteID", "quipID", "snippetID",
                        "enchantmentID", "spellID", "tipID", "plateID", "rememberedPageID"] {
                if let id = payload.metadata[key]?.nonEmpty {
                    return "content:catalogue-\(type.rawValue)-\(key):\(id)"
                }
            }
        }
        return curatorLegacyContentNoveltyKey
    }

    /// Read the prior fingerprint as well, so existing on-device rests survive
    /// adoption of semantic catalogue identities.
    var curatorLegacyContentNoveltyKey: String {
        if let explicit = payload.metadata["noveltyKey"]?.nonEmpty {
            return "content:\(sourceID):\(explicit)"
        }
        let visibleCopy = [
            type.rawValue,
            sourceID,
            prompt,
            detail,
            payload.headline,
            payload.body
        ].joined(separator: "¶")
        return "content:\(sourceID):\(visibleCopy.stableHash)"
    }

    var supplementalStoryVarietyKeys: [String] {
        guard type == .narrativeOS else { return [] }
        var keys: [String] = []
        if let id = payload.metadata["storyFormID"]?.nonEmpty { keys.append("form:\(id)") }
        if let id = payload.metadata["storyGenreID"]?.nonEmpty { keys.append("genre:\(id)") }
        return keys
    }

    func curatorContentHistoryRecord(in history: [String: SurfaceHistoryRecord]) -> SurfaceHistoryRecord? {
        [history[curatorContentNoveltyKey], history[curatorLegacyContentNoveltyKey]]
            .compactMap { $0 }
            .max { $0.lastShownAt < $1.lastShownAt }
    }

    var curatorServedHistoryKeys: [String] {
        var keys = [
            curatorContentNoveltyKey,
            curatorLegacyContentNoveltyKey,
            varietyKey,
            "source:\(sourceID)",
            CuratorVarietyGovernor.typeKey(for: type)
        ]
        if let recurrenceKey = curatorAutomaticRecurrenceHistoryKey {
            keys.append(recurrenceKey)
        }
        // A family that samples a few candidates out of a larger catalogue has
        // to be able to ask "which of mine did you already see?" by id, before
        // it has built a Page whose copy it could fingerprint.
        if let id = payload.metadata["affirmationID"]?.nonEmpty {
            keys.append("affirmation:\(id)")
        }
        // A pact's call-in counts its own asks, so it can let the pact go.
        if let pactPageID = payload.metadata[PactCallIn.pageIDKey]?.nonEmpty {
            keys.append(PactCallIn.historyKey(for: pactPageID))
        }
        if carriesEarnedReaderTrace {
            keys.append(Self.earnedReaderTraceHistoryKey)
        }
        // Any live spine/milestone Page spends today's single forced issue
        // claim, even when ordinary ranking happened to seat it first. This
        // key controls reservation cadence only; it does not retire another
        // atom or pretend that it was delivered.
        if let claimKey = payload.metadata[MonthlyIssuePageMetadata.claimHistoryKey]?.nonEmpty {
            keys.append(claimKey)
        }
        if let missionID = payload.metadata["playfulMissionID"]?.nonEmpty {
            keys.append("playful-mission:\(missionID)")
        }
        keys.append(contentsOf: supplementalStoryVarietyKeys)

        var uniqueKeys: [String] = []
        var seen = Set<String>()
        for key in keys where seen.insert(key).inserted {
            uniqueKeys.append(key)
        }
        return uniqueKeys
    }

    /// A deliberately recurring Page owns a dated occurrence rather than a
    /// one-off piece of prose. The prose may stay reassuringly familiar while
    /// the bell, day, or newspaper edition advances. Recording this key lets a
    /// new occurrence return without allowing the same occurrence to nag.
    var curatorAutomaticRecurrenceHistoryKey: String? {
        guard let slot = payload.metadata["automaticRecurrenceSlot"]?.nonEmpty else {
            return nil
        }
        return "recurrence:\(sourceID):\(slot)"
    }

    /// The Page's job in the loop, allowing an individual Page to correct its
    /// type. One adapter can emit two jobs from one type: the Wonder Compass
    /// source produces both the mission that sends the reader outdoors and the
    /// field-guide card that quotes a book at them, and the desk must be able
    /// to tell those apart when it is looking for a way out.
    var deskJob: DeskJob {
        payload.metadata["deskJob"]?.nonEmpty.flatMap(DeskJob.init(rawValue:)) ?? type.deskJob
    }

    /// How many distinct Pages this Page's family really has, when the family
    /// knows something the candidate pool cannot show.
    ///
    /// Rest is scaled to deck size, and the Curator counts the deck from what
    /// was offered this build. That is right for most adapters and wrong for
    /// the ones that deliberately sample: the compass offers five errands out
    /// of a catalogue of a hundred and eighty, and resting each of the five as
    /// though five were all there were is how a night reader ends up with no
    /// way out at all.
    var declaredDeckSize: Int? {
        payload.metadata["deckSize"].flatMap(Int.init).map { max(1, $0) }
    }

    var curatorDeskExclusionKeys: Set<String> {
        var keys = Set(curatorServedHistoryKeys)
        keys.insert(id)
        return keys
    }

    /// A swipe rests the exact readable idea and its semantic occurrence, not
    /// its whole Page Type or source family. Broad control belongs to explicit
    /// source settings and Belief; otherwise an inexhaustible desk can be
    /// accidentally exhausted one family at a time.
    var curatorDismissalRestKeys: Set<String> {
        var keys: Set<String> = [id, curatorContentNoveltyKey, curatorLegacyContentNoveltyKey]
        if let occurrence = curatorAutomaticRecurrenceHistoryKey {
            keys.insert(occurrence)
        }
        // Variety may be shared by a whole Compass family, sender, or Cast
        // member. It guides ranking, but putting down one Page must never
        // put down the other experiences that share that notation.
        return keys
    }

    /// The desk slot a card logically occupies. Raw ids can't identify a slot:
    /// many adapters rotate a cadence slot (or a raw timestamp) through their
    /// candidate ids, so the same logical card comes back under a fresh id.
    /// The desk's structural rules (one source family, one type) make this
    /// pair unique per desk.
    var deskSlotKey: String {
        "\(sourceID)|\(type.rawValue)"
    }

    /// Pages that commission a concrete action from the reader. This is wider
    /// than `isCompositionPrompt`: a mission and an apprenticeship can otherwise
    /// stack despite asking for two different kinds of effort.
    var isReaderActionCommission: Bool {
        if payload.metadata["curatorActionCommission"] == "true"
            || payload.metadata["playfulMissionID"]?.nonEmpty != nil
            || type == .wickerDare
            || type == .spell
            || payload.metadata["calendarDoorPreview"] == "true" {
            return true
        }
        switch payload.metadata["firstRunStep"] {
        case "calendar-door", "compass-run", "first-mission", "local-brain-setup":
            return true
        default:
            return false
        }
    }

    /// One global history key records when the visible desk last spent
    /// reader-authored evidence. It is intentionally about the encounter, not
    /// a particular source family: Diary quoting an old sentence and Book
    /// Remembered returning it both satisfy the same editorial debt.
    static var earnedReaderTraceHistoryKey: String {
        "desk:earned-reader-trace"
    }

    /// A Page whose visible copy is grounded in something the reader actually
    /// wrote or brought back. Profile facts and generic personalization do not
    /// qualify; the Page must carry a concrete receipt into the encounter.
    var carriesEarnedReaderTrace: Bool {
        let metadata = payload.metadata
        if metadata["earnedReaderTrace"] == "true" { return true }
        if type == .bookRemembered {
            return metadata["rememberedText"]?.nonEmpty != nil
                || metadata["livedQuestReturn"] == "true"
        }
        if type == .diary {
            return metadata["journalEvidencePageID"]?.nonEmpty != nil
                && metadata["journalEvidenceExcerpt"]?.nonEmpty != nil
        }
        if type == .twoReadings {
            return metadata["anchorPageID"]?.nonEmpty != nil
                && metadata["anchorPageText"]?.nonEmpty != nil
        }
        guard type == .bookNotices else { return false }
        if metadata["firstReading"] == "true"
            || metadata["bookAsksSourcePageID"]?.nonEmpty != nil {
            return true
        }
        return metadata["evidencePageIDs"]?.nonEmpty != nil
            && (
                metadata["tinyPatternCards"]?.nonEmpty != nil
                    || metadata["observationKey"]?.nonEmpty != nil
                    || metadata["connectionNarrative"] == "true"
            )
    }

    /// The effort the reader feels in the prose, whether or not an adapter
    /// Whether opening this Page can lead to the reader spending money.
    ///
    /// The reader is asked in onboarding whether money is a boundary - "free by
    /// default", "ask first" - and two separate mechanisms were built to honour
    /// the answer: the capability contract's `cost`, and a direct scoring
    /// demotion. Both keyed off tags `spend`, `shopping`, `purchase` and `paid`,
    /// and **nothing in the app has ever produced any of them**, so a reader who
    /// asked to be kept away from spending was shown the BookShop and the
    /// Bindery ranked exactly as if they were free.
    ///
    /// Derived rather than hand-tagged, because hand-tagging is what drifted:
    /// `opensBookShop` is already the marker every commerce surface sets to say
    /// where it leads, so the two cannot fall out of step again.
    var opensSpending: Bool {
        payload.metadata["opensBookShop"] == "true"
            || payload.metadata["binderyShelf"] == "true"
    }

    /// remembered to mark a formal commission. This keeps a mission from
    /// sharing the desk with a journal question or another imperative card.
    var isReaderFacingAsk: Bool {
        // "Keep this leaf" does not turn a declared reading-only scene into
        // a writing prompt or strip its prose during direct folio Keep.
        if isAuthoredNarrativeOnlyPage { return false }
        if isReaderActionCommission || type.isCompositionPrompt { return true }
        let imperativeOpenings = [
            "keep ", "write ", "find ", "choose ", "name ", "give ",
            "replace ", "use ", "move ", "notice ", "open ", "take ",
            "ask ", "spend ", "visit ", "let ", "look ", "pick ",
            "stand ", "answer ", "log ", "bring ", "turn "
        ]
        let prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let detail = detail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if imperativeOpenings.contains(where: prompt.hasPrefix)
            || imperativeOpenings.contains(where: detail.hasPrefix) {
            return true
        }
        let questionTypes: Set<BookPageType> = [
            .mood,
            .diary,
            .souvenir,
            .body,
            .fuel,
            .aboutYou
        ]
        return prompt.contains("?") && questionTypes.contains(type)
    }

    /// Structural desk budgets read the authored exact-Page contract when one
    /// exists, while preserving legacy markers during the gradual migration.
    var spendsCuratorActionBudget: Bool {
        isReaderActionCommission || pageCapabilities.pressureCost >= 0.75
    }

    /// The rolling-week causal safeguard is narrower than the desk's own errand
    /// spacing. A five-minute mission still counts against the desk's errand
    /// tier, but it must not be counted as one of the week's outward attempts:
    /// that ceiling exists to keep unasked days for the estimator to compare
    /// against, and a mission the reader can do sitting down is not one.
    var spendsHighPressureCausalBudget: Bool {
        pageCapabilities.pressureCost >= 0.75
    }

    var spendsCuratorAskBudget: Bool {
        isReaderFacingAsk || pageCapabilities.asksReader
    }

    /// True when only the id differs: the card the reader sees is unchanged.
    func contentMatches(_ other: SurfacePage) -> Bool {
        type == other.type
            && sourceID == other.sourceID
            && intent == other.intent
            && renderStyle == other.renderStyle
            && score == other.score
            && reason == other.reason
            && prompt == other.prompt
            && detail == other.detail
            && payload == other.payload
    }

    var readerLearningTags: [String] {
        let rawTags = payload.metadata["tags"]?
            .split(separator: ",")
            .map { String($0) } ?? []
        let metadataTags = [
            payload.metadata["illustrationKind"],
            // These all come from `?? ""` sources on the story packet, so they
            // must be emptiness-checked or they emit bare "genre:" noise into
            // the tag affinities.
            payload.metadata["storyGenreID"]?.nonEmpty.map { "genre:\($0)" },
            payload.metadata["storyFormID"]?.nonEmpty.map { "form:\($0)" },
            // A Story Page arrives as one of four recipe variants, so choosing
            // between them is a decision the Curator already makes. Until these
            // three became tags it made that decision blind: it could learn
            // that a reader likes cozy-mystery, but not which recipe, what kind
            // of material the scene was built from, or whether the world was
            // running its own errand or retelling the reader's day.
            payload.metadata["storyRecipeID"]?.nonEmpty.map { "recipe:\($0)" },
            payload.metadata["storyRecipeGroundingKind"]?.nonEmpty.map { "grounding:\($0)" },
            payload.metadata["storyLane"]?.nonEmpty.map { "lane:\($0)" },
            payload.metadata["senderID"].map { "sender:\($0)" },
            payload.metadata["entityID"].map { "entity:\($0)" },
            payload.metadata["anchorID"].map { "anchor:\($0)" },
            payload.metadata["packArchetypeID"].map { "pack:\($0)" }
        ].compactMap { $0 }
        return Array(Set((rawTags + metadataTags).map(\.readerLearningNormalizedTag).filter { !$0.isEmpty })).sorted()
    }
}

/// The three balancing lanes of the home desk. Every page kind belongs to
/// exactly one, so the shelf can guarantee one of each.
enum DeskLane: String, CaseIterable {
    case outward   // the lens: reading your real life, body, and day
    case fiction   // the living Academy world: story, cast, faculty, fae, war
    case other     // play, reference, returns, images, utility
}

/// What a Page *does* in the loop the Book is trying to keep turning:
///
///     a prompt sends the reader into their life; they write one sentence about
///     what happened; the Book makes that sentence into content in the fiction;
///     the fiction sends them back out again.
///
/// `DeskLane` sorts Pages by subject matter, which is why a perfectly balanced
/// desk can still never send the reader anywhere: "outward" holds both the
/// errand that puts them on a harbour wall and the card that reports the
/// weather at them. The job is what the desk actually has to balance.
///
/// The governing rule, which the two axes below implement: **recurrence
/// belongs to the job, rest belongs to the individual Page.** Tarot's failure
/// was never that Tarot recurred — it was that the same card recurred. Errands
/// want the opposite treatment, appearing nearly every session while any single
/// errand rests for weeks.
enum DeskJob: String, CaseIterable {
    /// Sends the reader into their life, and takes the sentence when they come
    /// back. Most of these are the whole round trip on one card: the errand and
    /// the writing are not two Pages.
    case errand
    /// The tools the reader reaches for rather than reads: the logs, the
    /// journal, a loose page. Used several times a day; a tool being reached
    /// for twice is not a repeat.
    case instrument
    /// The Book handing back what the reader already wrote. This is the beat
    /// that closes the loop, so it is timed by evidence — did they feed it —
    /// rather than by a rota.
    case reprise
    /// The meal, and the default: sentence runner, tarot, quotes, radio,
    /// letters, gossip, the Academy performing. This is what the reader opened
    /// a magical book for, so it rotates widely rather than sparingly — the
    /// cure for a play Page that feels repeated is a stranger one, or the same
    /// one back a third time changed, never a longer rest.
    case play
    /// The Center Page. Being offered a surprise quiet moment in the middle of
    /// a day is a gift, so this stays in rotation — rarely, and more readily
    /// when the day is already hard.
    case quiet
}

/// A sentence the reader wrote that the Book has not yet answered.
struct UnansweredKeep: Equatable {
    var pageID: String
    var keptAt: Date
}

/// The loop's last beat.
///
///     A prompt sends the reader into their life. They write one sentence about
///     what happened. The Book takes that sentence and makes it content in the
///     fiction. The fiction sends them back out again.
///
/// The third clause is the one the Curator had no way to schedule. Pages that
/// hand the reader's own material back — `DeskJob.reprise` — surfaced whenever
/// ranking happened to favour them, which meant the reader could write
/// something on Tuesday and meet the Book's answer on Sunday, by which time it
/// reads as the archive talking rather than as the loop closing.
///
/// So a kept sentence opens a debt, and the debt is only live while the
/// sentence is still warm. Nothing new is persisted: the debt is the comparison
/// between the reader's most recent keep and the last time any return reached a
/// desk, and serving one settles it, because serving stamps that kind's history
/// forward past the keep.
enum CuratorReturnBeat {
    /// How long a kept sentence stays a live debt. Three days is long enough to
    /// survive the reader writing at midnight and not opening the Book again
    /// until the weekend, and short enough that the answer still belongs to the
    /// thing that happened.
    static let answerWindowHours = 72.0

    static func unansweredKeep(
        days: [BookDay],
        history: [String: SurfaceHistoryRecord],
        now: Date
    ) -> UnansweredKeep? {
        // Measured in the reader's own sittings rather than in fixed hours: a
        // reader who opens the Book twice a week should not have their sentence
        // go stale before they come back to read the answer.
        let window = ReaderTempo.current(history: history, now: now).answerWindowHours
        let cutoff = now.addingTimeInterval(-window * 3600)
        // The Book's own braid is not the reader writing to the Book.
        let latestKeep = days
            .flatMap(\.pages)
            .filter { page in
                page.type != .bookOfYou
                    && page.readerAuthoredTextForAnalysis?.nonEmpty != nil
                    && page.createdAt >= cutoff
                    && page.createdAt <= now
            }
            .max { $0.createdAt < $1.createdAt }
        guard let latestKeep else { return nil }
        let lastReturn = BookPageType.allCases
            .filter { $0.deskJob == .reprise }
            .compactMap { history[CuratorVarietyGovernor.typeKey(for: $0)]?.lastShownAt }
            .max()
        if let lastReturn, lastReturn >= latestKeep.createdAt { return nil }
        return UnansweredKeep(pageID: latestKeep.id, keptAt: latestKeep.createdAt)
    }
}

/// A floor under being seen.
///
/// The three lanes guarantee the reader their own day and the Academy world
/// every single session. Nothing guaranteed them a page that is *about them*:
/// the reflective pages sit in `.other` and can lose the grab-bag slot to a
/// help tip for weeks at a stretch without any rule being broken.
///
/// So: if no page that reflects the reader has surfaced in a week, the best
/// available one gets first claim on the visible desk: after milestones and
/// finished commissions, which are promises already made, and before ordinary
/// probabilistic composition.
///
/// This is a floor, not a quota. It does nothing in a week where the Book
/// already noticed something out loud, and it can offer nothing when the
/// library is too young to have produced a reflective page at all.
enum CuratorMirrorFloor {
    /// A week: long enough that an active reader hits it only when the desk
    /// genuinely never turned toward them, short enough that "this thing knows
    /// me" survives a quiet stretch.
    static let quietDays = 7

    /// Whether the desk owes the reader a page about themselves.
    ///
    /// The curator already pushes `.marginsAtlas` down when the reader is
    /// tired or over-booked, and pushes `.rest` up; the floor only asks that a
    /// week not pass with nothing about the reader on the desk.
    static func isOwed(
        history: [String: SurfaceHistoryRecord],
        now: Date
    ) -> Bool {
        let cutoff = now.addingTimeInterval(-Double(quietDays) * 86_400)
        let lastMirror = BookPageType.allCases
            .filter(\.reflectsTheReader)
            .compactMap { history[CuratorVarietyGovernor.typeKey(for: $0)]?.lastShownAt }
            .max()
        // Nothing reflective has ever surfaced: the strongest possible case for
        // being owed one. A young library is protected without a guard here:
        // the floor can only promote a candidate the adapters already produced,
        // and their maturity gates decide when that is.
        guard let lastMirror else { return true }
        return lastMirror < cutoff
    }
}

extension BookPageType {
    /// Cards that hand the reader a blank field and ask them to compose an
    /// original sentence. The desk should never present more than one of these
    /// at once, and should stop asking once the reader has written today.
    var isCompositionPrompt: Bool {
        switch self {
        case .mood, .diary, .souvenir, .aboutYou:
            return true
        default:
            return false
        }
    }

    /// Pages whose whole job is to show the reader back to themselves: the
    /// Book's claim to have read them, rather than to have generated something.
    ///
    /// These all land in the `.other` lane, which is correct as far as lane
    /// balance goes (they are neither the reader's day nor the Academy world)
    /// but leaves them competing for one grab-bag slot against help tips, the
    /// inventory, and the shop preview. Lane membership alone therefore
    /// guarantees the reader world content every session and never guarantees
    /// a single page that is about them. `CuratorMirrorFloor` is the floor
    /// under that; this is the set it draws from.
    ///
    /// Deliberately excluded: `.bookOfYou` and `.twoReadings`, which reflect
    /// the reader but sit in the `.fiction` lane and are already surfaced by
    /// lane balance; and `.aboutYou`, which asks a question rather than
    /// returning an answer.
    var reflectsTheReader: Bool {
        switch self {
        case .bookNotices, .neighbours, .bookRemembered, .bookConnections, .marginsAtlas, .bookPocket:
            return true
        default:
            return false
        }
    }

    /// Pages whose subject is the Book itself: its noticing and memory, its
    /// own voice, and its housekeeping.
    ///
    /// Lane membership scatters these across all three lanes — `.bookAside`
    /// and `.bookOfYou` are fiction, `.bookNotices` and `.inventory` are other
    /// — so nothing stopped a shelf from coming back with the Book as the
    /// subject of every card. Session roles made it likelier rather than
    /// rarer: `.livingContinuity` prefers `.bookRemembered` for the Door and
    /// then boosts `.bookNotices` and `.bookConnections` for the Echo.
    ///
    /// A Book that talks about itself twice in one sitting stops sounding like
    /// a character and starts sounding like a feature list, so the Curator
    /// takes one per desk and the reading sequence never lets two sit next to
    /// each other.
    ///
    /// Deliberately excluded: `.welcome`, which is the first-run opening and
    /// must never be crowded out of it; and `.twoReadings`, which is about the
    /// reader's page rather than about the Book.
    var speaksOfItself: Bool {
        switch self {
        // Its noticing and its memory.
        case .bookNotices, .bookRemembered, .bookConnections, .marginsAtlas, .bookPocket:
            return true
        // Its own voice and margins.
        case .bookAside, .bookOfYou, .bookJump, .bookFae:
            return true
        // Its housekeeping: the object and its machinery.
        case .frontMatter, .helpTips, .bindery, .inventory:
            return true
        default:
            return false
        }
    }

    /// The single source of truth for a Page kind's job in the loop. A type
    /// that can hold two jobs (`.wonderCompass` is an errand as a mission and
    /// spice as a field-guide quotation) states the exception per Page through
    /// `metadata["deskJob"]`; see `SurfacePage.deskJob`.
    ///
    /// `default` is `.play`, the spice lane, so any future Page kind arrives as
    /// something the desk may offer and nothing the loop depends on until it is
    /// deliberately given a job.
    var deskJob: DeskJob {
        switch self {
        // Errand: goes out into the reader's actual day and comes back with a
        // sentence. The souvenir, the compass, and the dares all carry their
        // own writing step, which is why they are not filed as instruments.
        case .wonderCompass, .souvenir, .enchantment, .anchor, .pactErrand,
             .wickerDare, .spell, .calendar, .location:
            return .errand
        // Instrument: reached for, not read. These are the only Pages allowed
        // to recur several times in one day. `.weather` belongs here with the
        // logs rather than with the spice: what the sky is doing is a utility
        // the reader checks, not a performance they are shown.
        case .mood, .fuel, .body, .diary, .plainPage, .aboutYou, .askTheBook, .weather:
            return .instrument
        // Reprise: the Book gives the reader's own material back to them.
        case .narrativeOS, .bookNotices, .neighbours, .bookRemembered, .bookConnections,
             .marginsAtlas, .twoReadings, .taleBound, .bookOfYou, .bookPocket,
             .illuminatedPhoto, .bindery:
            return .reprise
        // Quiet: the Center Page, offered as a gift rather than a remedy.
        case .rest:
            return .quiet
        default:
            return .play
        }
    }

    /// The single source of truth for lane membership. `default` is `.other`
    /// so any future page kind (e.g. the coming quotation pages) lands in the
    /// grab-bag lane until it is deliberately reclassified.
    var deskLane: DeskLane {
        switch self {
        // Outward: the reader attends to the actual world / their own day.
        case .wonderCompass, .diary, .mood, .souvenir, .body, .fuel,
             .weather, .todaysSky, .location, .anchor, .pactErrand, .spell,
             .rest, .enchantment, .plainPage, .neighbours:
            return .outward
        // Fiction: the Academy world performs, corresponds, or contends.
        case .narrativeOS, .letter, .gossip, .bookAside, .facultyResearch, .supportGuild,
             .inkrestOfficeHours, .faeBargain, .bookFae, .academyClass,
             .elective, .festival, .twoReadings, .castBond, .bookJump,
             .wordNegotiation, .theBleed, .pactDispatch, .pactVerdict,
             .bookOfYou:
            return .fiction
        // Other: everything else: games, reference, returns, images, tools.
        default:
            return .other
        }
    }

    /// Retained for later phases; derived so lane membership has one home.
    var pointsOutward: Bool { deskLane == .outward }

    /// Private support logs may feed faculty charts, but keeping them should not
    /// visibly warm a named cast member's Belief.
    var suppressesCastBeliefRipple: Bool {
        switch self {
        case .fuel, .mood:
            return true
        default:
            return false
        }
    }
}

/// How far down a sampling adapter should push an entry the reader was shown
/// recently.
///
/// An adapter that offers four candidates out of a catalogue of fifty has to
/// choose *which* four, and a score of "how well does this fit today's sky"
/// picks the same four for as long as the sky holds. The Curator rests each
/// Page it has shown, but it can only rest what it is offered, so the adapter
/// has to rotate its own offer. Unseen entries lose nothing, and a seen one
/// comes back into contention as it ages out.
enum SampledDeckRecency {
    static func penalty(
        lastShown: Date?,
        now: Date,
        restDays: Double,
        maximum: Int = 100
    ) -> Int {
        guard let lastShown else { return 0 }
        let days = max(0, now.timeIntervalSince(lastShown) / 86_400)
        guard days < restDays else { return 0 }
        return Int((Double(maximum) * (1 - days / restDays)).rounded())
    }
}

/// Penalizes what the reader has already seen, on a forgetting curve.
enum CuratorVarietyGovernor {
    static func typeKey(for type: BookPageType) -> String {
        "type:\(type.rawValue)"
    }

    static func fatiguePenalty(
        forKey key: String,
        history: [String: SurfaceHistoryRecord],
        now: Date = Date()
    ) -> Int {
        guard let record = history[key] else { return 0 }
        let hours = now.timeIntervalSince(record.lastShownAt) / 3600
        var penalty: Int
        switch hours {
        case ..<6: penalty = 34
        case ..<24: penalty = 22
        case ..<72: penalty = 10
        case ..<168: penalty = 4
        default: penalty = 0
        }
        if record.recentShowCount >= 3 { penalty += 10 }
        if record.recentShowCount >= 6 { penalty += 12 }
        return penalty
    }

    static func recordingServed(
        keys: [String],
        into history: [String: SurfaceHistoryRecord],
        now: Date = Date()
    ) -> [String: SurfaceHistoryRecord] {
        var updated = history
        for key in keys {
            if var record = updated[key] {
                // A week of quiet resets the habit counter.
                if now.timeIntervalSince(record.lastShownAt) > 7 * 86_400 {
                    record.recentShowCount = 0
                }
                record.recentShowCount += 1
                record.lastShownAt = now
                updated[key] = record
            } else {
                updated[key] = SurfaceHistoryRecord(lastShownAt: now, recentShowCount: 1)
            }
        }
        // Keep enough memory for seasonal ceremony and interpretation rests.
        // The ledger stores tiny counters, not Page prose; four months lets a
        // ninety-day promise remain enforceable without growing forever.
        return updated.filter { now.timeIntervalSince($0.value.lastShownAt) < 121 * 86_400 }
    }
}

/// Freshness is decided before learned taste. A reader's implicit preferences
/// choose among genuinely available Pages; only explicit Belief gives an exact
/// Page permission to return automatically.
enum CuratorNoveltyPolicy {
    /// Retained as a meaningful compatibility landmark: at this Belief an
    /// exact Page's ordinary overnight rest is just under twenty-five hours.
    /// It is no longer a yes/no eligibility threshold.
    static let repeatBeliefThreshold = 45
    static let belovedBeliefThreshold = 80

    static func belief(
        for page: SurfacePage,
        preferences: CuratorSurfacePreferences
    ) -> Int {
        let recordedBelief = preferences.beliefProfile(for: page).belief
        guard let rawStartingBelief = page.payload.metadata["startingPageBelief"],
              let startingBelief = Int(rawStartingBelief) else {
            return recordedBelief
        }
        // Some authored doors intentionally arrive already believed in. Treat
        // that explicit starting Belief exactly like the score path does, so a
        // generated preview is not rejected as an uninvested repeat before it
        // has had a chance to become its actual Page.
        return max(recordedBelief, max(0, min(100, startingBelief)))
    }

    static func isNewContent(
        _ page: SurfacePage,
        history: [String: SurfaceHistoryRecord]
    ) -> Bool {
        page.curatorContentHistoryRecord(in: history) == nil
    }

    static func isNewSource(
        _ page: SurfacePage,
        history: [String: SurfaceHistoryRecord]
    ) -> Bool {
        history["source:\(page.sourceID)"] == nil
    }

    static func isNewType(
        _ page: SurfacePage,
        history: [String: SurfaceHistoryRecord]
    ) -> Bool {
        history[CuratorVarietyGovernor.typeKey(for: page.type)] == nil
    }

    /// How long a Page rests, when the Curator knows how many siblings it has.
    ///
    /// Every rest interval used to be a flat number, which quietly punished
    /// small decks and indulged large ones: a family with three Pages and a
    /// family with a hundred and eighty rested each Page for the same eighteen
    /// hours, so the small deck went silent for a day while the large one
    /// showed its favourite again on Thursday. Measured, the Margins Atlas —
    /// three Pages — took ten to twelve desks a fortnight, and no rest rule
    /// written as a constant could have told the difference.
    ///
    /// The honest interval is the one that lets a family come round its own
    /// deck once: a Page waits for its siblings, and a deck of one waits only
    /// for the day to turn. Belief still shortens the wait, because a Page the
    /// reader loves may come back sooner.
    static func deckAwareBaseHours(
        belief: Int,
        deckSize: Int,
        tempo: ReaderTempo = .assumed
    ) -> Double {
        let believed = Double(max(0, min(100, belief))) / 100
        // A Page waits about one of *this reader's* sittings per sibling in its
        // deck — "wait for your siblings" means nothing until you know how often
        // the reader turns up.
        //
        // Belief lets a Page skip most of that queue, and it has to: Belief is
        // the reader's own investment, and an investment has to buy something
        // they can feel. The first deck-aware version let Belief scale only the
        // appetite while deck size multiplied on top, so a beloved Page in a
        // ten-card family went from waiting eighteen hours to waiting
        // forty-two. That is Belief quietly ceasing to be a lever. At full
        // Belief a Page now returns roughly two and a half times sooner than an
        // uninvested sibling.
        let queue = tempo.appetitePerSiblingHours
            * Double(max(1, deckSize))
            * (1.0 - 0.6 * believed)
        // And under all of it, the discovery-law floor: an exact repeat still
        // owes the reader the better part of a day, however loved it is.
        let floor = 18.0 + (1.0 - believed) * 12.0
        return min(wideningRestCapHours, max(floor, queue))
    }

    /// - Parameter deckSize: how many distinct Pages this Page's family is
    ///   currently offering. `nil` means the caller does not know, and the Page
    ///   falls back to the flat interval.
    static func allowsAutomaticSurface(
        _ page: SurfacePage,
        history: [String: SurfaceHistoryRecord],
        preferences: CuratorSurfacePreferences,
        now: Date,
        deckSize: Int? = nil
    ) -> Bool {
        // Canonical rituals advance by their own clock. A new dated bell or
        // edition is eligible even when its visible wording is intentionally
        // familiar; once served, that exact occurrence stays off the desk.
        if let recurrenceKey = page.curatorAutomaticRecurrenceHistoryKey {
            // The occurrence must not have been served already.
            guard history[recurrenceKey] == nil else { return false }
            // A bell whose prose is deliberately familiar may still advance
            // daily — the morning edition of The Bleed is built on exactly
            // that. But a ritual is allowed to say how long its *content*
            // rests between occurrences, and a daily slot with unchanging copy
            // and no declared rest owns a desk slot every single day: measured,
            // the tarot invitation took fourteen desks in fourteen days with
            // the identical card face. Rituals that declare nothing keep the
            // old behaviour exactly.
            guard let rawRestDays = page.payload.metadata["automaticRepeatRestDays"],
                  let restDays = Double(rawRestDays), restDays > 0,
                  !isNewContent(page, history: history),
                  let record = page.curatorContentHistoryRecord(in: history) else {
                return true
            }
            return now.timeIntervalSince(record.lastShownAt) >= restDays * 86_400
        }
        if isNewContent(page, history: history) { return true }
        guard let record = page.curatorContentHistoryRecord(in: history) else { return true }
        // Instruments are tools, not readings. The reader reaching for the fuel
        // log twice in one day is the Book working, not the Book repeating
        // itself, so these are spaced by the clock instead of rested by
        // content. Composition prompts are included by hand: a blank field
        // asking for today's sentence is a tool whatever job its Page holds —
        // the one-sentence souvenir sends the reader out *and* takes the
        // sentence, so it is an errand that must stay reachable daily.
        if page.deskJob == .instrument || page.type.isCompositionPrompt {
            let spacing = ReaderTempo.current(history: history, now: now).instrumentSpacingHours
            return now.timeIntervalSince(record.lastShownAt) >= spacing * 3600
        }
        // A protected milestone may win its first desk, but it does not own
        // every later desk merely because the reader did not keep it. Rare
        // ceremonies opt into a long resting interval; keeping them still
        // retires them permanently through their adapter's evidence gate.
        if let rawDays = page.payload.metadata["automaticRepeatRestDays"],
           let restDays = Double(rawDays), restDays > 0 {
            return now.timeIntervalSince(record.lastShownAt) >= restDays * 86_400
        }
        if page.isDeskMilestone { return true }
        if isActiveContinuation(page) { return true }
        let belief = belief(for: page, preferences: preferences)
        // Familiar low-Belief content rests longer, but Belief is never an
        // eligibility veto. Even the quietest Page can eventually return.
        let baseCooldownHours = deckSize.map {
            deckAwareBaseHours(
                belief: belief,
                deckSize: $0,
                tempo: ReaderTempo.current(history: history, now: now)
            )
        } ?? (18.0 + (Double(100 - belief) * 0.12))
        // And rest widens each time the Page is shown. A flat cooldown says the
        // fifth showing is as welcome as the first, which is how fourteen Pages
        // came to take fifty-two of a fortnight's hundred and twenty-six slots
        // while a hundred and eighty-five ranked Pages were never shown at all.
        // `recentShowCount` is already persisted, and already resets itself
        // after a week of quiet, so the ladder heals on its own.
        let ordinaryCooldownHours = wideningRestHours(
            base: baseCooldownHours,
            shownCount: record.recentShowCount
        )
        // Interpretive prose becomes stale much faster than a utility card.
        // These are exact-content floors, not type-family bans: a genuinely
        // different Notice or bond may still surface immediately.
        let editorialFloorHours: Double
        switch page.type {
        case .bookNotices:
            editorialFloorHours = 21 * 24
        case .castBond:
            editorialFloorHours = 30 * 24
        default:
            editorialFloorHours = 0
        }
        let cooldownHours = max(ordinaryCooldownHours, editorialFloorHours)
        return now.timeIntervalSince(record.lastShownAt) >= cooldownHours * 3600
    }

    static func adjustment(
        for page: SurfacePage,
        history: [String: SurfaceHistoryRecord],
        preferences: CuratorSurfacePreferences,
        now: Date
    ) -> Int {
        let pageBelief = belief(for: page, preferences: preferences)
        var delta = 0

        if isNewType(page, history: history) {
            delta += 36
        } else if isNewSource(page, history: history) {
            delta += 24
        } else if isNewContent(page, history: history) {
            delta += 14
        }

        delta += patienceBonus(for: page, history: history, now: now)

        // A familiar family still rests between genuinely different Pages.
        // Strong Belief shortens that rest, but never removes the new-type lead.
        if pageBelief < belovedBeliefThreshold {
            delta -= recencyPenalty(
                record: history["source:\(page.sourceID)"],
                now: now,
                sixHour: 16,
                day: 8
            )
            delta -= recencyPenalty(
                record: history[CuratorVarietyGovernor.typeKey(for: page.type)],
                now: now,
                sixHour: 8,
                day: 4
            )
        }
        return delta
    }

    /// The most a Page can earn purely by having waited.
    ///
    /// Sized against the one-shot new-type welcome of 36 points: enough to make
    /// a quiet Page genuinely competitive on some nights, never enough to make
    /// it the favourite. The reader asked for every Page to eventually have its
    /// day *while the strongest still surface more often*, and those two only
    /// hold together if this is a nudge rather than a queue.
    static let patienceCapPoints = 30.0
    /// Points per sitting of waiting. About a dozen sittings to reach the cap.
    static let patiencePointsPerSitting = 2.5

    /// What a Page has earned by waiting for a turn, measured in this reader's
    /// own sittings.
    ///
    /// The Curator punished the recently seen, welcomed the never seen, and had
    /// nothing whatever to say about the long absent. Every penalty decays to
    /// zero within a week, so a Page shown once in March scored exactly like one
    /// shown last Tuesday, and a 54-point sentence runner lost to a 90-point
    /// letter every night for ever. Strong Pages did not merely surface more
    /// often; the quiet ones stopped surfacing at all.
    ///
    /// This is the missing term. It grows while a Page waits, is capped so the
    /// strong still lead, and resets the moment the Page is shown.
    static func patienceBonus(
        for page: SurfacePage,
        history: [String: SurfaceHistoryRecord],
        now: Date
    ) -> Int {
        // An unseen sibling can wait too. Use its type/family's absence when
        // it has no individual receipt; rotating prose must not reset the wait.
        // A family that has never reached the reader can wait too. Otherwise
        // its one-shot novelty welcome stays flat while a larger ungated
        // catalogue keeps outranking it for the whole fortnight.
        let contentRecord = page.curatorContentHistoryRecord(in: history)
        let familyRecord = history["source:\(page.sourceID)"]
        let typeRecord = history[CuratorVarietyGovernor.typeKey(for: page.type)]
        let tempo = ReaderTempo.current(history: history, now: now)
        let sitting = max(1, tempo.hoursBetweenSittings)
        guard let record = contentRecord ?? typeRecord ?? familyRecord else {
            guard let firstKnownSitting = history.values.map(\.lastShownAt).min() else { return 0 }
            let waited = now.timeIntervalSince(firstKnownSitting) / 3600 / sitting
            guard waited > 1 else { return 0 }
            return Int(min(patienceCapPoints, waited * patiencePointsPerSitting))
        }
        let waited = now.timeIntervalSince(record.lastShownAt) / 3600 / sitting
        guard waited > 1 else { return 0 }

        // A family whose wording changes daily would otherwise farm this: its
        // content key looks freshly absent while the family itself is on the
        // desk constantly. Waiting only counts when the *family* has been away
        // too, so the weather card cannot eat the mechanism meant for the
        // sentence runner.
        let familyWaited = familyRecord
            .map { now.timeIntervalSince($0.lastShownAt) / 3600 / sitting } ?? waited
        let typeWaited = typeRecord
            .map { now.timeIntervalSince($0.lastShownAt) / 3600 / sitting } ?? waited
        // And a Page the reader has already been shown many times has been
        // answered. Waiting earns a turn; it does not earn a turn already
        // refused three times.
        let offers = Double(max(0, (contentRecord?.recentShowCount ?? 1) - 1))
        let earned = min(waited, familyWaited, typeWaited) / (1 + offers * 0.75)
        return Int(min(patienceCapPoints, earned * patiencePointsPerSitting))
    }

    /// How long a Page reachable through this gate waits between showings when
    /// the reader keeps meeting it. Doubling per showing, capped, so a page the
    /// reader has seen six times is genuinely gone for a season rather than
    /// merely slightly less likely.
    static let instrumentSpacingHours = 3.5
    static let wideningRestCapHours = 60.0 * 24.0

    static func wideningRestHours(base: Double, shownCount: Int) -> Double {
        let doublings = min(max(0, shownCount - 1), 8)
        return min(wideningRestCapHours, base * pow(2.0, Double(doublings)))
    }

    private static func recencyPenalty(
        record: SurfaceHistoryRecord?,
        now: Date,
        sixHour: Int,
        day: Int
    ) -> Int {
        guard let record else { return 0 }
        let age = now.timeIntervalSince(record.lastShownAt)
        if age < 6 * 3600 { return sixHour }
        if age < 24 * 3600 { return day }
        return 0
    }

    private static func isActiveContinuation(_ page: SurfacePage) -> Bool {
        if page.payload.metadata["curatorContinuation"] == "true" { return true }
        if page.type == .bookJump,
           let action = page.payload.metadata["bookJumpAction"],
           action != BookJumpAction.start.rawValue {
            return true
        }
        return false
    }
}

/// Hour-of-day affinities: the Book reads differently at breakfast than at
/// midnight. Small nudges, never vetoes.
enum CuratorTimeAffinity {
    static func boost(for type: BookPageType, at date: Date, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return boost(for: type, hour: components.hour ?? 0, minute: components.minute ?? 0)
    }

    static func boost(for type: BookPageType, hour: Int) -> Int {
        boost(for: type, hour: hour, minute: 0)
    }

    private static func boost(for type: BookPageType, hour: Int, minute: Int) -> Int {
        if let checkInBoost = dailyCheckInBoost(for: type, hour: hour, minute: minute) {
            return checkInBoost
        }
        switch hour {
        case 5..<11:
            switch type {
            case .weather: return 5
            case .body, .mood: return 4
            case .affirmations: return 3
            case .fuel, .wonderCompass: return 2
            case .narrativeOS, .bookFae, .marginsAtlas, .bookConnections, .bookRemembered, .gossip, .bookJump: return -3
            default: return 0
            }
        case 11..<17:
            switch type {
            case .quip, .quotes, .wonderCompass: return 3
            case .illustration, .aboutYou, .elective: return 2
            case .bookOfYou: return -3
            default: return 0
            }
        case 17..<22:
            switch type {
            case .bookOfYou: return 6
            case .narrativeOS, .bookFae, .marginsAtlas, .bookConnections, .bookRemembered, .bookJump: return 4
            case .diary: return 6
            case .supportGuild, .letter, .fuel: return 3
            case .rest: return 2
            default: return 0
            }
        default:
            switch type {
            case .lore, .rest, .helpTips, .welcome: return 4
            case .packPage, .wordNegotiation: return 3
            case .illustration, .narrativeOS, .bookFae, .marginsAtlas, .bookConnections, .bookRemembered, .bookJump, .radio: return 2
            // Late night the desk should soothe, not assign homework: ease
            // blank-page prompts down so they don't greet a midnight check-in.
            case .diary, .souvenir, .mood, .aboutYou: return -6
            case .body: return -4
            case .wonderCompass: return -4
            default: return 0
            }
        }
    }

    private static func dailyCheckInBoost(for type: BookPageType, hour: Int, minute: Int) -> Int? {
        let minuteOfDay = hour * 60 + minute
        let rotations: [String: (primary: BookPageType, secondary: BookPageType, tertiary: BookPageType)] = [
            "morning": (.mood, .fuel, .souvenir),
            "midday": (.fuel, .souvenir, .mood),
            "evening": (.souvenir, .mood, .fuel)
        ]
        guard let window = DailyCheckInCadence.windows.first(where: { minuteOfDay >= $0.startMinute && minuteOfDay < $0.endMinute }),
              let rotation = rotations[window.id] else {
            return nil
        }
        let elapsed = minuteOfDay - window.startMinute
        let sliceLength = max(1, (window.endMinute - window.startMinute) / 3)
        let active: BookPageType
        switch elapsed / sliceLength {
        case 0:
            active = rotation.primary
        case 1:
            active = rotation.secondary
        default:
            active = rotation.tertiary
        }
        switch type {
        case active:
            return 24
        case rotation.primary, rotation.secondary, rotation.tertiary:
            return -18
        default:
            return nil
        }
    }
}

/// A small, explicit promise that onboarding choices can tip close curation
/// calls without becoming permanent filters. Kept behavior and learned Belief
/// remain stronger evidence; this only gives the first desk a recognizable
/// accent from the shelf the reader asked for.
enum InscriptionCurationAffinity {
    static func boost(
        for page: SurfacePage,
        taste: String?,
        chapter: String?,
        comfort: String?
    ) -> Int {
        var value = tasteBoost(for: page.type, taste: taste)
        value += chapterBoost(for: page.type, chapter: chapter)
        value += comfortBoost(for: page.type, comfort: comfort)
        return value
    }

    private static func tasteBoost(for type: BookPageType, taste: String?) -> Int {
        switch taste?.lowercased() {
        case "letters":
            return [.letter, .gossip, .illustration, .castBond, .supportGuild].contains(type) ? 6 : 0
        case "errands":
            return [.wonderCompass, .enchantment, .pactErrand, .spell, .bookJump].contains(type) ? 6 : 0
        case "cozy":
            return [.mood, .souvenir, .rest, .weather].contains(type) ? 6 : 0
        case "weather-place":
            return [.weather, .todaysSky, .location, .anchor].contains(type) ? 6 : 0
        case "eerie":
            return [.narrativeOS, .bookFae, .theBleed, .letter].contains(type) ? 6 : 0
        case "oddities":
            return [.quip, .lore, .wonderCompass, .wordNegotiation].contains(type) ? 6 : 0
        default:
            return 0
        }
    }

    private static func chapterBoost(for type: BookPageType, chapter: String?) -> Int {
        switch chapter?.lowercased() {
        case "emberheart":
            return [.diary, .aboutYou, .narrativeOS, .enchantment].contains(type) ? 3 : 0
        case "mossbloom":
            return [.weather, .rest, .souvenir, .wonderCompass].contains(type) ? 3 : 0
        case "tidecrest":
            return [.wonderCompass, .quip, .enchantment].contains(type) ? 3 : 0
        case "riddlewind":
            return [.letter, .gossip, .castBond, .supportGuild].contains(type) ? 3 : 0
        case "duskthorn":
            return [.narrativeOS, .bookFae, .theBleed, .wordNegotiation].contains(type) ? 3 : 0
        default:
            return 0
        }
    }

    private static func comfortBoost(for type: BookPageType, comfort: String?) -> Int {
        switch comfort?.lowercased() {
        // Asking for a softer tongue is not asking for a smaller Book: the
        // quiet answer changes how hard I push, never what I bring.
        case "strange":
            return [.narrativeOS, .lore, .wonderCompass, .bookFae].contains(type) ? 2 : 0
        default:
            return 0
        }
    }
}

/// A bounded authorial nudge from the reader's actual day. These signals make
/// context relevant at both stages of hierarchical curation without becoming
/// eligibility gates: an unrelated Page always keeps its ordinary path.
enum CuratorWorldContextAffinity {
    static func boost(for page: SurfacePage, mood: CuratorMood) -> Int {
        var delta = 0
        let pageTags = Set(
            (page.payload.metadata["tags"] ?? "")
                .split(separator: ",")
                .map { String($0).readerLearningNormalizedTag }
                .filter { !$0.isEmpty }
        )

        if mood.hasWeatherContext {
            switch page.type {
            case .weather: delta += 8
            case .todaysSky: delta += 5
            case .wonderCompass, .enchantment: delta += 4
            case .location, .souvenir, .quip: delta += 2
            default: break
            }
            if !pageTags.isDisjoint(with: mood.weatherContextTags) {
                delta += 4
            }

            // Some weather is not background; it is an occasion. Let the Book
            // come to the window with the reader when a storm, snow, or fog is
            // actually present, without making ordinary clear weather feel
            // deficient or turning weather into an eligibility gate.
            let occasionTags: Set<String> = ["storm", "thunder", "snow", "fog"]
            let presentOccasions = mood.weatherContextTags.intersection(occasionTags)
            if !presentOccasions.isEmpty {
                switch page.type {
                case .weather: delta += 6
                case .todaysSky: delta += 4
                case .wonderCompass, .enchantment: delta += 3
                case .radio, .souvenir, .location: delta += 2
                default: break
                }
                if !pageTags.isDisjoint(with: presentOccasions) {
                    delta += 4
                }
            }
        }

        if mood.hasCoarseLocationContext {
            switch page.type {
            case .location: delta += 8
            case .wonderCompass: delta += 5
            case .enchantment, .pactErrand: delta += 4
            case .elective, .souvenir, .plainPage: delta += 2
            default: break
            }
        }
        if let place = mood.currentPlaceContext {
            switch place {
            case .home:
                if [.rest, .diary, .enchantment, .illuminatedPhoto, .bookOfYou].contains(page.type) { delta += 6 }
                if [.wonderCompass, .pactErrand].contains(page.type) { delta -= 2 }
            case .work:
                if [.quip, .rest, .souvenir, .wonderCompass].contains(page.type) { delta += 4 }
                if [.bookOfYou, .facultyResearch].contains(page.type) { delta -= 2 }
            case .cafe, .library:
                if [.quotes, .diary, .lore, .wonderCompass].contains(page.type) { delta += 4 }
            case .harbor, .park, .waterfront, .trail:
                if [.wonderCompass, .weather, .location, .enchantment, .souvenir].contains(page.type) { delta += 5 }
            case .store:
                if [.pactErrand, .wonderCompass, .location, .quip].contains(page.type) { delta += 4 }
            case .transit, .neighborhood:
                if [.wonderCompass, .location, .radio, .souvenir].contains(page.type) { delta += 4 }
            case .indoors:
                if [.enchantment, .illuminatedPhoto, .diary, .rest].contains(page.type) { delta += 3 }
            case .current, .other:
                break
            }
        }
        if mood.hasNearbyPlaces {
            switch page.type {
            case .location, .wonderCompass: delta += 4
            case .elective, .pactErrand, .wickerDare: delta += 3
            default: break
            }
            if page.payload.metadata["nearbyPlaces"]?.nonEmpty != nil {
                delta += 2
            }
        }
        if mood.hasNearbyAnchor {
            switch page.type {
            case .anchor: delta += 12
            case .location, .wonderCompass: delta += 5
            default: break
            }
        }

        if mood.upcomingCalendarEventCount > 0 {
            if page.type == .calendar { delta += 8 }
            if mood.upcomingCalendarEventCount >= 3 {
                let lightPages: Set<BookPageType> = [.calendar, .rest, .body, .fuel, .souvenir, .weather, .quip]
                let heavyPages: Set<BookPageType> = [.narrativeOS, .bookOfYou, .bookJump, .facultyResearch, .marginsAtlas]
                if lightPages.contains(page.type) { delta += 4 }
                if heavyPages.contains(page.type) { delta -= 4 }
            }
        }
        return delta
    }
}

/// Only answers the reader deliberately gave the Book enter this profile.
/// It translates a few known, bounded choices into curation pressure; freeform
/// autobiography remains story material rather than something the algorithm
/// pretends to understand perfectly.
struct ReaderDeclaredCurationProfile: Equatable {
    var leavingHome: String?
    var movementAccess: String?
    var timeBudget: String?
    var moneyBoundary: String?
    var desiredSurprise: String?
    var sensoryDoor: String?
    var favoriteWeather: String?
    var bestTime: String?
    var energyWindow: String?
    var socialEnergy: String?
    var favoritePlaceKind: String?
    var hardTransition: String?
    var wonderEntry: String?
    var onboardingRutContext: String?
    var onboardingAliveContext: String?
    var onboardingMagicSource: String?

    static let empty = ReaderDeclaredCurationProfile()

    static func make(from facts: [SelfFact]) -> ReaderDeclaredCurationProfile {
        func answer(_ questionID: String) -> String? {
            facts
                .filter { $0.questionID == questionID && $0.usePermission != .doNotUse }
                .max { $0.updatedAt < $1.updatedAt }?
                .answer
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
                .nonEmpty
        }
        return ReaderDeclaredCurationProfile(
            leavingHome: answer("leaving-home"),
            movementAccess: answer("movement-access"),
            timeBudget: answer("time-budget"),
            moneyBoundary: answer("money-boundary"),
            desiredSurprise: answer("desired-surprise"),
            sensoryDoor: answer("sensory-door"),
            favoriteWeather: answer("favorite-weather"),
            bestTime: answer("best-time"),
            energyWindow: answer("energy-window"),
            socialEnergy: answer("social-energy"),
            favoritePlaceKind: answer("favorite-kind-of-place"),
            hardTransition: answer("transition-hard"),
            wonderEntry: answer("wonder-entry"),
            onboardingRutContext: answer("onboarding-rut-strongest"),
            onboardingAliveContext: answer("onboarding-most-alive"),
            onboardingMagicSource: answer("onboarding-magic-source")
        )
    }
}

/// Explicit answers are meaningful votes, not permanent boxes. Strongly stated
/// access and spending edges get the largest pressure; tastes get a smaller
/// nudge and still leave room for surprise.
enum CuratorSelfKnowledgeAffinity {
    static func boost(for page: SurfacePage, mood: CuratorMood) -> Int {
        let profile = mood.declaredCuration
        let tags = Set(
            (page.payload.metadata["tags"] ?? "")
                .split(separator: ",")
                .map { String($0).readerLearningNormalizedTag }
                .filter { !$0.isEmpty }
        )
        let outwardTypes: Set<BookPageType> = [.anchor, .location, .pactErrand]
        let indoorTypes: Set<BookPageType> = [.rest, .diary, .enchantment, .illuminatedPhoto, .bookOfYou]
        let heavyTypes: Set<BookPageType> = [.narrativeOS, .bookJump, .facultyResearch, .marginsAtlas]
        let quickTypes: Set<BookPageType> = [.quip, .weather, .todaysSky, .souvenir, .rest, .aboutYou]
        var delta = 0

        if profile.leavingHome == "keep wonder indoors" {
            if indoorTypes.contains(page.type) { delta += 8 }
            if outwardTypes.contains(page.type) { delta -= 12 }
            if tags.contains("outward") || tags.contains("walking") || tags.contains("outing") { delta -= 18 }
        } else if profile.leavingHome == "only when i choose it" {
            if indoorTypes.contains(page.type) { delta += 2 }
            if outwardTypes.contains(page.type) { delta -= 3 }
            if tags.contains("outward") || tags.contains("walking") || tags.contains("outing") { delta -= 6 }
        }

        if let movementAccess = profile.movementAccess,
           ["short distances", "seated options", "no stairs"].contains(movementAccess) {
            if outwardTypes.contains(page.type) { delta -= 3 }
            if tags.contains("walking") || tags.contains("stairs") || tags.contains("long-distance") { delta -= 12 }
            if page.type == .rest || tags.contains("seated") { delta += 4 }
        }

        if profile.timeBudget == "one minute" || profile.timeBudget == "ten minutes" {
            if quickTypes.contains(page.type) { delta += 5 }
            if heavyTypes.contains(page.type) { delta -= 8 }
        }

        if profile.moneyBoundary == "free by default" || profile.moneyBoundary == "ask first" {
            if page.opensSpending
                || tags.contains("spend") || tags.contains("shopping")
                || tags.contains("purchase") || tags.contains("paid") {
                delta -= 14
            }
            if tags.contains("free") { delta += 4 }
        }

        switch profile.desiredSurprise {
        case "a strange fact":
            if [.lore, .quotes, .facultyResearch].contains(page.type) { delta += 4 }
        case "a beautiful place":
            if [.location, .wonderCompass, .weather, .illuminatedPhoto].contains(page.type) { delta += 4 }
        case "a joke":
            if page.type == .quip { delta += 6 }
        case "a message from someone":
            if [.letter, .radio].contains(page.type) { delta += 4 }
        case "a tiny challenge":
            if [.pactErrand, .wonderCompass, .wickerDare].contains(page.type) { delta += 4 }
        default:
            break
        }

        switch profile.sensoryDoor {
        case "sound":
            if page.type == .radio { delta += 4 }
        case "color":
            if [.illuminatedPhoto, .weather, .todaysSky].contains(page.type) { delta += 4 }
        case "texture":
            if [.souvenir, .enchantment].contains(page.type) { delta += 3 }
        case "movement":
            if [.wonderCompass, .anchor].contains(page.type) { delta += 3 }
        default:
            break
        }

        let favoriteWeatherTags = weatherTags(in: profile.favoriteWeather)
        if page.type == .weather, !tags.isDisjoint(with: favoriteWeatherTags) {
            delta += 4
        }

        if isReadersTime(profile.bestTime, hour: mood.hour) {
            if [.wonderCompass, .enchantment, .location, .souvenir].contains(page.type) { delta += 3 }
        }

        // The Inscription's three life questions are causal priors, not causal
        // proof. They tip early close calls toward the doors the reader named
        // while leaving every eligible Page a path to the desk. Later lived
        // outcomes can become stronger evidence; these answers remain the
        // reader's revisable editorial hand.
        delta += onboardingAliveBoost(
            for: page,
            answer: profile.onboardingAliveContext
        )
        delta += onboardingMagicBoost(
            for: page,
            answer: profile.onboardingMagicSource,
            pageTags: tags,
            weatherTags: mood.weatherContextTags
        )
        delta += onboardingRutFit(
            for: page,
            answer: profile.onboardingRutContext
        )

        switch profile.socialEnergy {
        case "usually alone":
            if [.rest, .diary, .souvenir, .wonderCompass].contains(page.type) { delta += 3 }
            if tags.contains("requires-company") { delta -= 8 }
        case "with one person":
            if [.letter, .castBond, .wonderCompass, .souvenir].contains(page.type) { delta += 3 }
        case "with a small group":
            if [.supportGuild, .wonderCompass, .pactErrand].contains(page.type) { delta += 3 }
        default:
            break
        }

        if let favoritePlaceKind = profile.favoritePlaceKind {
            let placeWords = Set(
                favoritePlaceKind
                    .split(whereSeparator: { !$0.isLetter })
                    .map { String($0).readerLearningNormalizedTag }
            )
            if [.location, .anchor, .wonderCompass, .weather].contains(page.type),
               !tags.isDisjoint(with: placeWords) {
                delta += 4
            }
        }

        if profile.hardTransition != nil {
            // Knowing a transition is difficult should make the Book smaller
            // and more immediately usable, never more demanding.
            if quickTypes.contains(page.type) { delta += 2 }
            if heavyTypes.contains(page.type) { delta -= 3 }
        }
        return delta
    }

    private static func onboardingAliveBoost(
        for page: SurfacePage,
        answer: String?
    ) -> Int {
        switch answer {
        case "making something":
            return [.enchantment, .illuminatedPhoto, .plainPage, .souvenir].contains(page.type) ? 5 : 0
        case "outside somewhere":
            return [.wonderCompass, .location, .anchor, .weather, .todaysSky].contains(page.type) ? 5 : 0
        case "with people i love":
            return [.letter, .castBond, .supportGuild, .radio, .gossip].contains(page.type) ? 5 : 0
        case "moving my body":
            return [.wonderCompass, .anchor, .location].contains(page.type) ? 5 : 0
        case "learning something":
            return [.lore, .quotes, .facultyResearch, .theBleed].contains(page.type) ? 5 : 0
        case "alone and unhurried":
            return [.rest, .diary, .souvenir, .weather].contains(page.type) ? 5 : 0
        case "helping someone":
            return [.supportGuild, .letter, .pactErrand, .castBond].contains(page.type) ? 5 : 0
        case "lost in a story":
            return [.narrativeOS, .bookFae, .lore, .bookJump].contains(page.type) ? 5 : 0
        default:
            return 0
        }
    }

    private static func onboardingMagicBoost(
        for page: SurfacePage,
        answer: String?,
        pageTags: Set<String>,
        weatherTags: Set<String>
    ) -> Int {
        switch answer {
        case "music landing just right":
            return page.type == .radio ? 7 : 0
        case "wild weather":
            var value = [.weather, .todaysSky, .wonderCompass, .enchantment, .radio].contains(page.type) ? 6 : 0
            if !pageTags.isDisjoint(with: weatherTags) { value += 5 }
            return value
        case "places with a charge":
            return [.location, .anchor, .wonderCompass, .enchantment].contains(page.type) ? 6 : 0
        case "strange coincidences":
            return [.bookConnections, .bookNotices, .theBleed, .lore].contains(page.type) ? 6 : 0
        case "tiny beautiful details":
            return [.wonderCompass, .illuminatedPhoto, .souvenir, .bookNotices].contains(page.type) ? 6 : 0
        case "making someone laugh":
            return [.quip, .letter, .radio, .gossip].contains(page.type) ? 6 : 0
        case "dreams and imagination":
            return [.narrativeOS, .bookFae, .illustration, .lore].contains(page.type) ? 6 : 0
        case "people i love":
            return [.letter, .castBond, .supportGuild, .souvenir].contains(page.type) ? 6 : 0
        default:
            return 0
        }
    }

    private static func onboardingRutFit(
        for page: SurfacePage,
        answer: String?
    ) -> Int {
        switch answer {
        case "work swallows the day":
            if [.quip, .rest, .souvenir, .wonderCompass].contains(page.type) { return 3 }
            if [.facultyResearch, .bookOfYou].contains(page.type) { return -2 }
        case "my phone eats the edges":
            return [.wonderCompass, .todaysSky, .weather, .location].contains(page.type) ? 3 : 0
        case "chores all blur together":
            return [.enchantment, .quip, .souvenir, .wonderCompass].contains(page.type) ? 3 : 0
        case "i'm tired before i begin":
            if [.rest, .weather, .quip, .souvenir].contains(page.type) { return 4 }
            if [.bookJump, .facultyResearch, .marginsAtlas].contains(page.type) { return -4 }
        case "my days feel the same":
            return [.wonderCompass, .enchantment, .quip, .bookNotices].contains(page.type) ? 3 : 0
        case "i keep waiting for later":
            return [.wonderCompass, .souvenir, .enchantment].contains(page.type) ? 3 : 0
        default:
            break
        }
        return 0
    }

    private static func weatherTags(in answer: String?) -> Set<String> {
        guard let answer else { return [] }
        var tags: Set<String> = []
        if answer.contains("rain") { tags.insert("rain") }
        if answer.contains("thunder") || answer.contains("storm") { tags.insert("storm") }
        if answer.contains("snow") { tags.insert("snow") }
        if answer.contains("fog") || answer.contains("mist") { tags.insert("fog") }
        if answer.contains("sun") { tags.insert("sun") }
        if answer.contains("wind") { tags.insert("wind") }
        return tags
    }

    private static func isReadersTime(_ answer: String?, hour: Int) -> Bool {
        switch answer {
        case "early morning": return (5..<10).contains(hour)
        case "the middle of the day": return (11..<15).contains(hour)
        case "dusk": return (17..<21).contains(hour)
        case "late night": return hour >= 21 || hour < 2
        default: return false
        }
    }
}

/// Everything the curator should feel before ranking: the clock, the
/// narrative temperature, what was recently served, and the shape of the
/// real day outside the Book.
enum CuratorReaderStateAffinity {
    static func boost(
        for page: SurfacePage,
        state: ReaderCurrentState,
        reading: ReaderReenchantmentMetrics
    ) -> Int {
        var delta = 0

        if let capacity = state.capacity {
            let lightDoors: Set<BookPageType> = [
                .rest, .weather, .todaysSky, .quip, .souvenir, .aboutYou
            ]
            let longDoors: Set<BookPageType> = [
                .narrativeOS, .bookJump, .facultyResearch, .bookConnections,
                .marginsAtlas, .supportGuild, .bookOfYou
            ]
            if capacity <= 3 {
                if lightDoors.contains(page.type) { delta += 7 }
                if longDoors.contains(page.type) { delta -= 10 }
            } else if capacity >= 8, longDoors.contains(page.type) {
                delta += 4
            }
        }

        if let aliveness = state.aliveness {
            if aliveness <= 3 {
                if [.rest, .mood, .weather, .radio].contains(page.type) { delta += 5 }
                if [.wonderCompass, .todaysSky, .enchantment, .quip].contains(page.type) { delta += 3 }
            } else if aliveness >= 8,
                      [.wonderCompass, .location, .narrativeOS, .letter, .souvenir].contains(page.type) {
                delta += 4
            }
        }

        if let wonder = state.wonder {
            if wonder <= 3,
               [.weather, .location, .todaysSky, .wonderCompass, .enchantment, .quip].contains(page.type) {
                // When wonder is scarce, prefer doors with something concrete
                // outside the reader rather than another abstract diagnosis.
                delta += 6
            } else if wonder >= 8,
                      [.souvenir, .diary, .narrativeOS, .bookOfYou, .illustration].contains(page.type) {
                delta += 4
            }
        }

        if let hiddenMagic = state.hiddenMagic, hiddenMagic >= 7,
           [.souvenir, .diary, .illustration, .bookNotices, .bookRemembered].contains(page.type) {
            delta += 4
        }

        switch reading.direction {
        case .dimming:
            if [.wonderCompass, .weather, .todaysSky, .location, .enchantment, .quip].contains(page.type) {
                delta += 6
            }
            if [.bookConnections, .marginsAtlas, .facultyResearch].contains(page.type) {
                delta -= 5
            }
        case .holding:
            if [.bookRemembered, .souvenir, .wonderCompass].contains(page.type) {
                delta += 3
            }
        case .brightening:
            if [.wonderCompass, .location, .letter, .souvenir, .narrativeOS].contains(page.type) {
                delta += 4
            }
        case .notEnoughEvidence:
            break
        }
        return delta
    }
}

struct CuratorMood {
    var hour: Int = 12
    var surfaceHistory: [String: SurfaceHistoryRecord] = [:]
    var narrativeHeat: Int = 0
    var hasFreshEntityMemory: Bool = false
    var minutesToNextCalendarEvent: Int?
    var upcomingCalendarEventCount: Int = 0
    var hasWeatherContext = false
    var weatherContextTags: Set<String> = []
    var hasCoarseLocationContext = false
    var currentPlaceContext: CompassPlaceContext?
    var hasNearbyPlaces = false
    var hasNearbyAnchor = false
    var distressActive: Bool = false
    var greyLevel: Int = 0
    /// Routine is presumed to be ordinary weather. This pressure can shape the
    /// desk silently even when there is not enough evidence to warn the reader.
    var rutPressure: Int = 0
    var mayNameRut: Bool = false
    var reshelvedSourceIDs: Set<String> = []
    var pactWar: PactWarState = PactWarState()
    var almanacBoosts: [BookPageType: Int] = [:]
    var isFirstHours: Bool = false
    var keptPageCount: Int = 0
    var composedTypesToday: Set<BookPageType> = []
    /// A sentence the reader wrote that the Book still owes an answer to. See
    /// `CuratorReturnBeat`.
    var unansweredKeep: UnansweredKeep?
    /// The reader's role, composed with their epithet and hands. Curation
    /// weight is the role plus the hands: what draws them, and what they do
    /// about it once they have it, so the hands question the Book asks during
    /// onboarding changes the desk rather than only the prose.
    var readerRole: ComposedRole?
    var rutWonderEntry: String?
    var onboardingTaste: String?
    var onboardingChapter: String?
    var onboardingComfort: String?
    var declaredCuration: ReaderDeclaredCurationProfile = .empty
    var readerCurrentState: ReaderCurrentState = .unknown
    var readerReenchantmentReading: ReaderReenchantmentMetrics = .unwritten

    /// See `BookSourceInputs.deckRound`.
    var deckRound: Int = 0
    var excludedContentKeys: Set<String> = []

    static let neutral = CuratorMood()

    static func make(inputs: BookSourceInputs, distressActive: Bool = false, now: Date = Date(), calendar: Calendar = .current) -> CuratorMood {
        let recentEvents = (inputs.narrative?.recentEventCount ?? 0)
        let freshMemory = (inputs.narrative?.entityMemories ?? [])
            .contains { now.timeIntervalSince($0.createdAt) < 48 * 3600 }
        let nextEventMinutes = inputs.calendarEvents
            .filter { !$0.isAllDay && $0.startsAt > now }
            .map { Int($0.startsAt.timeIntervalSince(now) / 60) }
            .min()
        let upcomingEventCount = inputs.calendarEvents.filter {
            !$0.isAllDay
                && $0.startsAt > now
                && $0.startsAt <= now.addingTimeInterval(12 * 3600)
        }.count
        let weatherTags = Set(
            RadioPageContext.weatherTags(
                weather: inputs.weather,
                enchanted: inputs.enchantedWeather
            ).map(\.readerLearningNormalizedTag)
        )
        let rut = NothingTide.rutAssessment(
            inputs: inputs,
            distressActive: distressActive,
            now: now,
            calendar: calendar
        )
        let storyGrey = NothingTide.greyLevel(
            readerRutPressure: rut.mayNameRut ? rut.pressure : 0,
            narrativeHeat: recentEvents,
            distressActive: distressActive,
            celebrationGreyShift: Almanac.greyShift(on: now, hemisphere: inputs.hemisphere)
                + BookJumpEngine.greyShift(state: inputs.bookJump, now: now)
                + RadioStationRegistry.greyShift(state: inputs.radio, now: now)
                + (inputs.faeState.activeGifts.contains { $0.effect == .quieting } ? -1 : 0)
                + inputs.nothingGreyOffset
        )
        return CuratorMood(
            hour: calendar.component(.hour, from: now),
            surfaceHistory: inputs.surfaceHistory,
            narrativeHeat: recentEvents,
            hasFreshEntityMemory: freshMemory,
            minutesToNextCalendarEvent: nextEventMinutes,
            upcomingCalendarEventCount: upcomingEventCount,
            hasWeatherContext: inputs.weather != nil || inputs.enchantedWeather != nil,
            weatherContextTags: weatherTags,
            hasCoarseLocationContext: inputs.currentLocationLabel?.nonEmpty != nil,
            currentPlaceContext: inputs.currentPlaceContext,
            hasNearbyPlaces: !inputs.nearbyPlaces.isEmpty,
            hasNearbyAnchor: inputs.nearbyAnchor != nil,
            distressActive: distressActive,
            greyLevel: storyGrey,
            rutPressure: rut.pressure,
            mayNameRut: rut.mayNameRut,
            reshelvedSourceIDs: FaeGiftEffects.reshelvedSourceIDs(
                state: inputs.faeState,
                surfaceHistory: inputs.surfaceHistory,
                now: now
            ),
            pactWar: inputs.pactWar,
            almanacBoosts: Almanac.surfaceBoosts(on: now, hemisphere: inputs.hemisphere)
                .merging(BookJumpEngine.surfaceBoosts(state: inputs.bookJump, now: now)) { $0 + $1 }
                .merging(RadioStationRegistry.surfaceBoosts(state: inputs.radio, unlockedPackIDs: inputs.ownedPackIDs)) { $0 + $1 }
                .merging(RadioStationRegistry.heldSurfaceBoosts(state: inputs.radio)) { $0 + $1 },
            isFirstHours: firstHoursActive(inputs: inputs, now: now),
            keptPageCount: inputs.keptPageCount,
            composedTypesToday: composedCompositionTypes(in: inputs.days, on: now, calendar: calendar),
            unansweredKeep: CuratorReturnBeat.unansweredKeep(
                days: inputs.days,
                history: inputs.surfaceHistory,
                now: now
            ),
            readerRole: ReaderRoleRegistry.currentRole(from: inputs.selfFacts),
            rutWonderEntry: onboardingAnswer("wonder-entry", in: inputs.selfFacts),
            onboardingTaste: onboardingAnswer("onboarding-taste", in: inputs.selfFacts),
            onboardingChapter: onboardingAnswer("onboarding-drawn-chapter", in: inputs.selfFacts),
            onboardingComfort: onboardingAnswer("onboarding-comfort-boundary", in: inputs.selfFacts),
            declaredCuration: ReaderDeclaredCurationProfile.make(from: inputs.selfFacts),
            readerCurrentState: inputs.readerStatePulses.currentState(now: now),
            readerReenchantmentReading: ReaderReenchantmentMeasure.reading(
                pulses: inputs.readerStatePulses,
                aliveness: inputs.readerAliveness,
                longGame: inputs.bookInterior.longGame,
                learning: inputs.readerLearning,
                days: inputs.days,
                now: now,
                calendar: calendar
            ),
            deckRound: inputs.deckRound,
            excludedContentKeys: inputs.shownContentKeys
        )
    }

    private static func onboardingAnswer(_ questionID: String, in facts: [SelfFact]) -> String? {
        facts.first {
            $0.questionID == questionID && $0.usePermission != .doNotUse
        }?.answer.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
    }

    /// Which blank-page prompts the reader has already answered today, so the
    /// desk doesn't keep asking for a page they've already written.
    private static func composedCompositionTypes(in days: [BookDay], on date: Date, calendar: Calendar) -> Set<BookPageType> {
        var types: Set<BookPageType> = []
        for day in days {
            for page in day.pages where page.type.isCompositionPrompt {
                if calendar.isDate(page.createdAt, inSameDayAs: date) {
                    types.insert(page.type)
                }
            }
        }
        return types
    }

    func allows(_ page: SurfacePage) -> Bool {
        if RutInterventionPolicy.namesTheRut(page), !mayNameRut {
            return false
        }
        // Curation may prefer an orientation page, but age and kept-page
        // counts never lock a content family. Evidence requirements above
        // still stop the Book making a claim it cannot support.
        return true
    }

    func allowsTypeRefresh(for page: SurfacePage, now: Date = Date()) -> Bool {
        if page.hasScheduledCuratorAppearance { return true }
        guard let record = surfaceHistory[CuratorVarietyGovernor.typeKey(for: page.type)] else {
            return true
        }
        let cooldown = Self.slowDeskTypes.contains(page.type)
            ? Self.slowDeskRefreshCooldown
            : Self.typeRefreshCooldown
        return now.timeIntervalSince(record.lastShownAt) >= cooldown
    }

    func adjustment(for page: SurfacePage, now: Date = Date()) -> Int {
        var delta = CuratorTimeAffinity.boost(for: page.type, at: now)
        delta += CuratorWorldContextAffinity.boost(for: page, mood: self)
        delta += CuratorSelfKnowledgeAffinity.boost(for: page, mood: self)
        delta += CuratorReaderStateAffinity.boost(
            for: page,
            state: readerCurrentState,
            reading: readerReenchantmentReading
        )

        if isFirstHours {
            delta += Self.firstHoursOrientationBoosts[page.type] ?? 0
        }

        delta -= CuratorVarietyGovernor.fatiguePenalty(forKey: page.varietyKey, history: surfaceHistory, now: now)
        delta -= quietReflectionPenalty(for: page, now: now)

        // Don't nag for writing the reader has already done today: a page they
        // already wrote drops hard, and once they've composed anything the
        // remaining blank-page prompts lean back so the desk can reward instead.
        if page.type.isCompositionPrompt {
            if composedTypesToday.contains(page.type) {
                delta -= 30
            } else if !composedTypesToday.isEmpty {
                delta -= 12
            }
        }

        // A warm Reshelving gift pulls one resting kind of page back to the front.
        if reshelvedSourceIDs.contains(page.sourceID) {
            delta += 16
        }

        // A Talisman that holds a shelf (Controlled+) shapes its timing.
        delta += PactWarEffects.shelfBoost(for: page.type, state: pactWar)

        // The Almanac leans the feast's themes forward.
        delta += almanacBoosts[page.type] ?? 0
        delta += wonderCompassFocusBoost(for: page)
        delta += ReaderRoleRegistry.scoreBoost(for: page, role: readerRole)
        delta += InscriptionCurationAffinity.boost(
            for: page,
            taste: onboardingTaste,
            chapter: onboardingChapter,
            comfort: onboardingComfort
        )
        delta += RutInterventionPolicy.scoreBoost(
            for: page,
            pressure: rutPressure,
            preferredDoor: rutWonderEntry
        )

        // Narrative heat: a field full of fresh events favors story-bearing
        // pages; a cold field favors pages that gather new material.
        if narrativeHeat >= 6, Self.storyBearingTypes.contains(page.type) {
            delta += min(8, narrativeHeat / 2)
        } else if narrativeHeat == 0, Self.materialGatheringTypes.contains(page.type) {
            delta += 4
        }
        if hasFreshEntityMemory, ["cast", "location"].contains(page.payload.metadata["illustrationKind"]) {
            delta += 4
        }

        // The Rut's tide: when the grey is up, its pages step forward
        // and material-gathering pages get a small lantern. At grey zero
        // Routine pages stay in the deep stacks: reward by absence.
        if greyLevel >= 1 {
            if page.payload.metadata["packArchetypeID"] == "the-nothing-stirs" || page.payload.metadata["packArchetypeID"] == "grey-margin" {
                delta += 6 + greyLevel * 4
            }
            if [.diary, .souvenir, .mood].contains(page.type) {
                delta += greyLevel * 2
            }
        } else if page.payload.metadata["packArchetypeID"] == "the-nothing-stirs" {
            delta -= 10
        }

        // A real-world hinge approaching: keep the desk light.
        if let minutes = minutesToNextCalendarEvent, minutes <= 45 {
            if Self.heavyBeforeAnEventTypes.contains(page.type) {
                delta -= 12
            }
            if page.type == .calendar {
                delta += 10
            }
        }
        return delta
    }

    private func wonderCompassFocusBoost(for page: SurfacePage) -> Int {
        guard page.type == .wonderCompass else { return 0 }
        if page.payload.metadata["playfulMissionID"]?.nonEmpty != nil {
            return 12
        }
        if page.payload.metadata["compassStep"] == CompassRunStep.notice.rawValue,
           page.payload.metadata["compassMode"] == "standalone" {
            return 8
        }
        return 0
    }

    // Held still rather than rebuilt. `adjustment` is read for every candidate
    // on every desk build, and a Set literal inside it is an allocation per
    // reading.
    private static let storyBearingTypes: Set<BookPageType> = [.narrativeOS, .bookFae, .gossip, .letter, .illustration, .supportGuild]
    private static let materialGatheringTypes: Set<BookPageType> = [.diary, .mood, .aboutYou, .souvenir]
    private static let heavyBeforeAnEventTypes: Set<BookPageType> = [
        .narrativeOS, .bookFae, .marginsAtlas, .bookConnections, .bookRemembered,
        .gossip, .facultyResearch, .letter, .supportGuild, .bookOfYou, .bookJump
    ]

    private static let firstHoursDuration: TimeInterval = 6 * 3600
    private static let typeRefreshCooldown: TimeInterval = 30 * 60
    private static let slowDeskRefreshCooldown: TimeInterval = 72 * 3600
    /// Types whose *kind* rests for days rather than minutes, because each is
    /// essentially one card: seeing the radio or the inventory again is seeing
    /// the same thing again.
    ///
    /// `.quip` used to be in here and is not any more. A Loose Remark has a
    /// catalogue and its own `quip:<id>` identity, so the type recurring with
    /// different words is not a repeat at all — content rest already handles
    /// the only repetition that matters, and now does it with the reader's
    /// tempo and Belief folded in. The 72-hour ban was written for a
    /// three-card desk where a returning kind was visible at a glance; on a
    /// nine-leaf block it just meant the reader stopped meeting quips.
    static let slowDeskTypes: Set<BookPageType> = [.radio, .inventory, .helpTips, .creatorNote]

    private static let firstHoursOrientationBoosts: [BookPageType: Int] = [
        .helpTips: 18,
        .welcome: 16,
        .lore: 10,
        .mood: 10,
        .fuel: 10,
        .body: 8,
        .weather: 8,
        .souvenir: 8,
        .wonderCompass: 6,
        .narrativeOS: 4,
        .calendar: 4,
        .quip: 3,
        .rest: 3
    ]

    private static func firstHoursActive(inputs: BookSourceInputs, now: Date) -> Bool {
        let pageDates = inputs.days.flatMap(\.pages).map(\.createdAt)
        let selfFactDates = inputs.selfFacts.map(\.createdAt)
        let firstTouch = (pageDates + selfFactDates).min()
        guard let firstTouch else {
            return inputs.days.isEmpty
                && inputs.selfFacts.isEmpty
                && inputs.surfaceHistory.isEmpty
                && inputs.body == nil
                && inputs.weather == nil
                && inputs.enchantedWeather == nil
                && inputs.narrative == nil
        }
        return now.timeIntervalSince(firstTouch) < firstHoursDuration
    }

    private func quietReflectionPenalty(for page: SurfacePage, now: Date) -> Int {
        let quietTypes: Set<BookPageType> = [.marginsAtlas, .bookConnections, .bookRemembered, .bookNotices, .neighbours]
        guard quietTypes.contains(page.type) else { return 0 }

        var penalty = 4
        let sourceKeys = ["source:\(page.sourceID)", page.varietyKey]
        let recentRecords = sourceKeys.compactMap { surfaceHistory[$0] }
        let recentHours = recentRecords.map { now.timeIntervalSince($0.lastShownAt) / 3600 }
        if recentHours.contains(where: { $0 < 24 }) {
            penalty += 24
        } else if recentHours.contains(where: { $0 < 72 }) {
            penalty += 14
        } else if recentHours.contains(where: { $0 < 168 }) {
            penalty += 6
        }
        if recentRecords.contains(where: { $0.recentShowCount >= 2 }) {
            penalty += 8
        }
        return penalty
    }
}

/// The curator fights Routine mainly by changing what it offers, not by
/// repeatedly telling the reader they are in trouble. Naming Pages require
/// corroboration; small doors into attention get a standing quiet advantage.
enum RutInterventionPolicy {
    private static let namingArchetypes: Set<String> = [
        "the-nothing-stirs", "grey-margin"
    ]

    static func namesTheRut(_ page: SurfacePage) -> Bool {
        guard let id = page.payload.metadata["packArchetypeID"] else { return false }
        return namingArchetypes.contains(id)
    }

    static func scoreBoost(
        for page: SurfacePage,
        pressure: Int,
        preferredDoor: String? = nil
    ) -> Int {
        guard pressure > 0 else { return 0 }
        if namesTheRut(page) {
            return pressure >= 2 ? 4 + pressure * 2 : 0
        }
        var isPerspectiveDoor = page.type == .wonderCompass
            || page.type == .anchor
            || page.type == .quip
            || page.type == .todaysSky
            || page.type == .enchantment
            || page.payload.metadata["playfulMissionID"]?.nonEmpty != nil
            || page.payload.metadata["variant"] == "grey-edge"
        let preference = preferredDoor?.lowercased() ?? ""
        let matchesPreferredDoor: Bool
        if preference.contains("pocket") || preference.contains("adventure") {
            matchesPreferredDoor = page.type == .anchor || page.type == .wonderCompass
        } else if preference.contains("making") || preference.contains("make") {
            matchesPreferredDoor = page.type == .enchantment || page.type == .wonderCompass
        } else if preference.contains("people") {
            matchesPreferredDoor = page.type == .letter || page.type == .castBond
        } else if preference.contains("color") {
            matchesPreferredDoor = page.type == .enchantment || page.type == .todaysSky || page.type == .wonderCompass
        } else if preference.contains("quiet") || preference.contains("looking out") {
            matchesPreferredDoor = page.type == .todaysSky || page.type == .anchor || page.type == .wonderCompass
        } else if preference.contains("odd") || preference.contains("detail") {
            matchesPreferredDoor = page.type == .quip || page.type == .wonderCompass
        } else {
            matchesPreferredDoor = false
        }
        isPerspectiveDoor = isPerspectiveDoor || matchesPreferredDoor
        guard isPerspectiveDoor else { return 0 }
        return min(12, 2 + pressure * 2 + (matchesPreferredDoor ? 3 : 0))
    }
}


extension BookPageType {
    /// Pages the moon lights.
    ///
    /// A souvenir is a scrap of a day the reader decided to keep, and a keepsake
    /// is exactly the sort of thing that catches moonlight. A list rather than a
    /// single case so the family can grow without the folio learning anything
    /// new about Page types.
    var isLitByTheMoon: Bool {
        switch self {
        case .souvenir, .bookPocket:
            return true
        default:
            return false
        }
    }
}
