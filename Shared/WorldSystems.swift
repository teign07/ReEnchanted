import Foundation

// MARK: - The Grey's claim on living memory

enum GreyPageThreatStatus: String, Codable, Equatable {
    case marked
    case fading
    case rescued
    case erased
}

struct GreyPageThreat: Identifiable, Codable, Equatable {
    var id: String
    var pageID: String
    var pageTitle: String
    var pageExcerpt: String
    var markedAt: Date
    var deadline: Date?
    var status: GreyPageThreatStatus
    var resolvedAt: Date?
    var rescueLine: String?
    /// The Curse's Inkbones throw that marked this Page (docs/the-knock-plan.md
    /// §7.2), when it was a throw and not the Book going rote.
    var curseRoll: Int? = nil

    var isActive: Bool { status == .marked || status == .fading }
}

struct GreyPageThreatLedger: Codable, Equatable {
    var threats: [GreyPageThreat] = []
    var lastMarkedAt: Date?

    static let empty = GreyPageThreatLedger()

    var activeThreat: GreyPageThreat? {
        threats.first(where: \.isActive)
    }

    var erasedPageIDs: Set<String> {
        Set(threats.filter { $0.status == .erased }.map(\.pageID))
    }
}

enum GreyPageThreatEngine {
    static let sourceID = "grey-page-threat"
    static let rescueWindow: TimeInterval = 72 * 3_600
    static let markCooldown: TimeInterval = 7 * 86_400
    static let minimumPageAge: TimeInterval = 2 * 86_400
    static let minimumKeptPages = 8

    /// Reconciles only the living-memory ledger. The supplied archive Pages are
    /// evidence and candidates; this engine never mutates or deletes them.
    @discardableResult
    static func reconcile(
        ledger: inout GreyPageThreatLedger,
        pages: [BookPage],
        mayThreaten: Bool,
        distressActive: Bool,
        protectedPageIDs: Set<String> = [],
        curseRoll: Int? = nil,
        preferredPageID: String? = nil,
        now: Date = Date()
    ) -> [String] {
        guard !distressActive else { return [] }
        var changes: [String] = []

        for index in ledger.threats.indices
        where ledger.threats[index].status == .fading {
            guard let deadline = ledger.threats[index].deadline, now > deadline else { continue }
            ledger.threats[index].status = .erased
            ledger.threats[index].resolvedAt = now
            changes.append("erased:\(ledger.threats[index].id)")
        }

        guard ledger.activeThreat == nil,
              mayThreaten,
              pages.count >= minimumKeptPages else {
            return changes
        }
        if let lastMarkedAt = ledger.lastMarkedAt,
           now.timeIntervalSince(lastMarkedAt) < markCooldown {
            return changes
        }

        let previouslyClaimed = Set(ledger.threats.map(\.pageID))
        let eligible = pages
            .filter { now.timeIntervalSince($0.createdAt) >= minimumPageAge }
            .filter { !protectedPageIDs.contains($0.id) }
            .filter { !previouslyClaimed.contains($0.id) }
            .filter {
                $0.sourceID != sourceID
                    && $0.type != .welcome
                    && $0.type != .helpTips
                    && $0.type != .rest
            }
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
                return $0.id < $1.id
            }
        // The Curse goes after the Page it nearly had, when that one's fair game.
        guard let page = eligible.first(where: { $0.id == preferredPageID }) ?? eligible.first else { return changes }

        let title = page.promptText.trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty ?? page.type.title
        let excerptSource = page.archivePreviewText
            ?? page.userInput.nonEmpty
            ?? page.playerReply.nonEmpty
            ?? page.promptText
        let threat = GreyPageThreat(
            id: "grey-page-\(page.id)",
            pageID: page.id,
            pageTitle: String(title.prefix(120)),
            pageExcerpt: String(excerptSource.prefix(240)),
            markedAt: now,
            deadline: nil,
            status: curseRoll == nil ? .marked : .fading,
            resolvedAt: nil,
            rescueLine: nil,
            curseRoll: curseRoll
        )
        var marked = threat
        // A Page the Curse threw for starts fading at once: the Grey Knock
        // tells the reader, and the rescue window is open from that moment.
        if curseRoll != nil { marked.deadline = now.addingTimeInterval(rescueWindow) }
        ledger.threats.append(marked)
        ledger.lastMarkedAt = now
        changes.append("marked:\(threat.id)")
        return changes
    }

    @discardableResult
    static func activate(
        threatID: String,
        in ledger: inout GreyPageThreatLedger,
        now: Date = Date()
    ) -> GreyPageThreat? {
        guard let index = ledger.threats.firstIndex(where: { $0.id == threatID }) else { return nil }
        if ledger.threats[index].status == .marked {
            ledger.threats[index].status = .fading
            ledger.threats[index].deadline = now.addingTimeInterval(rescueWindow)
        }
        return ledger.threats[index]
    }

    /// A Page that went out of the Book's memory comes back when the reader
    /// returns to it: a ribbon, or a sentence. The archive never lost it.
    @discardableResult
    static func reink(pageID: String, line: String?, in ledger: inout GreyPageThreatLedger, now: Date = Date()) -> Bool {
        guard let index = ledger.threats.lastIndex(where: { $0.pageID == pageID && $0.status == .erased }) else { return false }
        ledger.threats[index].status = .rescued
        ledger.threats[index].resolvedAt = now
        ledger.threats[index].rescueLine = line?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        return true
    }

    @discardableResult
    static func resolve(
        threatID: String,
        rescued: Bool,
        line: String?,
        in ledger: inout GreyPageThreatLedger,
        now: Date = Date()
    ) -> GreyPageThreat? {
        guard let index = ledger.threats.firstIndex(where: { $0.id == threatID }),
              ledger.threats[index].isActive else { return nil }
        ledger.threats[index].status = rescued ? .rescued : .erased
        ledger.threats[index].resolvedAt = now
        ledger.threats[index].rescueLine =
            line?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        return ledger.threats[index]
    }
}

enum BookFamiliarityRutEngine {
    enum Phase: String, Equatable {
        case clear
        case familiar
        case rote
    }

    struct Assessment: Equatable {
        var phase: Phase
        var flatteningScore: Int
        var evidence: [String]

        var mayThreaten: Bool { phase == .rote }
    }

    /// Continued exposure is only the prerequisite. It cannot become the
    /// accusation. The later Grey requires at least two independent signs that
    /// the reader's use has become flatter while use remains active.
    static func assess(
        pages: [BookPage],
        readerLearning: ReaderLearningModel,
        attentionProbes: AttentionProbeLedger,
        selfFacts: [SelfFact] = [],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Assessment {
        let ordered = pages.sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
        let braids = ordered.filter { $0.type == .bookOfYou }
        guard let firstBraid = braids.first,
              braids.count >= 24,
              now.timeIntervalSince(firstBraid.createdAt) >= 42 * 86_400 else {
            return Assessment(phase: .clear, flatteningScore: 0, evidence: [])
        }

        let recentCutoff = now.addingTimeInterval(-21 * 86_400)
        let recentBraids = braids.filter { $0.createdAt >= recentCutoff }
        guard recentBraids.count >= 6 else {
            // Time away is not Grey evidence. Without sustained exposure there
            // is nothing here to diagnose and nothing to punish.
            return Assessment(
                phase: .familiar,
                flatteningScore: 0,
                evidence: ["continued-exposure-not-established"]
            )
        }

        var score = 0
        var evidence: [String] = []

        let souvenirs = ordered.compactMap { page -> BookPage? in
            guard page.type == .souvenir,
                  let readerText = page.readerAuthoredTextForAnalysis else { return nil }
            var attributable = page
            attributable.userInput = readerText
            attributable.playerReply = ""
            return attributable
        }
        if readerLanguageFlattened(in: souvenirs) {
            score += 2
            evidence.append("reader-language-flattened")
        }

        if sessionsBecameClockwork(
            pages: ordered,
            now: now,
            calendar: calendar
        ) {
            score += 1
            evidence.append("session-hours-became-uniform")
        }

        if knockResponsesBecameReflexive(attentionProbes) {
            score += 1
            evidence.append("knock-latency-became-reflexive")
        }

        if correctionWentQuiet(
            readerLearning: readerLearning,
            recentBraids: recentBraids,
            now: now
        ) {
            score += 1
            evidence.append("previous-correction-went-quiet")
        }

        if plainPageWentUntouched(pages: ordered, now: now) {
            score += 1
            evidence.append("formerly-used-plain-page-went-untouched")
        }

        if memoryOfBookWentGrey(selfFacts) {
            score += 2
            evidence.append("memory-of-the-book-went-grey")
        }

        return Assessment(
            phase: score >= 3 && evidence.count >= 2 ? .rote : .familiar,
            flatteningScore: score,
            evidence: evidence
        )
    }

    private static func readerLanguageFlattened(in souvenirs: [BookPage]) -> Bool {
        guard souvenirs.count >= 16 else { return false }
        let early = Array(souvenirs.prefix(8))
        let recent = Array(souvenirs.suffix(8))
        let earlyWords = early.map { words(in: $0.reflectiveMaterial ?? "") }
        let recentWords = recent.map { words(in: $0.reflectiveMaterial ?? "") }
        let earlyMean = Double(earlyWords.reduce(0) { $0 + $1.count }) / 8
        let recentMean = Double(recentWords.reduce(0) { $0 + $1.count }) / 8
        let earlyTokens = earlyWords.flatMap { $0 }
        let recentTokens = recentWords.flatMap { $0 }
        guard earlyTokens.count >= 40, recentTokens.count >= 24 else { return false }
        let earlyDiversity = Double(Set(earlyTokens).count) / Double(earlyTokens.count)
        let recentDiversity = Double(Set(recentTokens).count) / Double(recentTokens.count)
        return recentMean <= earlyMean * 0.68
            || recentDiversity <= earlyDiversity * 0.72
    }

    private static func sessionsBecameClockwork(
        pages: [BookPage],
        now: Date,
        calendar: Calendar
    ) -> Bool {
        let authored = pages.filter {
            $0.hasReaderContribution
                && $0.createdAt >= now.addingTimeInterval(-45 * 86_400)
        }
        let distinctDays = Set(authored.map { BookDay.id(for: $0.createdAt, calendar: calendar) })
        guard authored.count >= 18, distinctDays.count >= 10 else { return false }
        let hours = Dictionary(grouping: authored) {
            calendar.component(.hour, from: $0.createdAt)
        }
        let dominantTwoHourCount = (0..<24).map { hour in
            (hours[hour]?.count ?? 0) + (hours[(hour + 1) % 24]?.count ?? 0)
        }.max() ?? 0
        return Double(dominantTwoHourCount) / Double(authored.count) >= 0.78
    }

    private static func knockResponsesBecameReflexive(
        _ ledger: AttentionProbeLedger
    ) -> Bool {
        let samples = ledger.receipts
            .filter { $0.cycle == ledger.currentCycle }
            .suffix(20)
        guard samples.count >= 15 else { return false }
        let latencies = samples.map {
            max(0, $0.answeredAt.timeIntervalSince($0.scheduledAt))
        }
        let mean = latencies.reduce(0, +) / Double(latencies.count)
        let variance = latencies.reduce(0) { partial, latency in
            partial + pow(latency - mean, 2)
        } / Double(latencies.count)
        return mean <= 10 && sqrt(variance) <= 4
    }

    private static func correctionWentQuiet(
        readerLearning: ReaderLearningModel,
        recentBraids: [BookPage],
        now: Date
    ) -> Bool {
        guard recentBraids.count >= 10 else { return false }
        let corrections = readerLearning.events.filter {
            $0.type == .bookOfYou && ($0.action == .missed || $0.tags.contains("braid-missed-me"))
        }
        guard !corrections.isEmpty else { return false }
        return corrections.allSatisfy {
            now.timeIntervalSince($0.occurredAt) > 60 * 86_400
        }
    }

    private static func plainPageWentUntouched(
        pages: [BookPage],
        now: Date
    ) -> Bool {
        let plainPages = pages.filter { $0.type == .plainPage }
        guard plainPages.count >= 2 else { return false }
        let recentCutoff = now.addingTimeInterval(-45 * 86_400)
        let recentAuthored = pages.filter {
            $0.hasReaderContribution && $0.createdAt >= recentCutoff
        }
        return recentAuthored.count >= 15
            && !plainPages.contains(where: { $0.createdAt >= recentCutoff })
    }

    private static func memoryOfBookWentGrey(_ selfFacts: [SelfFact]) -> Bool {
        let recent = selfFacts
            .filter { $0.questionID.hasPrefix("book-memory-probe-") }
            .sorted { $0.updatedAt < $1.updatedAt }
            .suffix(3)
        guard recent.count >= 2 else { return false }
        let greyAnswers = recent.filter { fact in
            let answer = fact.answer.lowercased()
            return answer.contains("familiar")
                || answer.contains("can't name")
                || answer.contains("cannot name")
                || answer == "nothing"
                || answer.contains("remember nothing")
        }
        return greyAnswers.count >= 2
    }

    private static func words(in text: String) -> [String] {
        text.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { $0.count >= 2 }
    }
}


/// Words supplied with a recording. Cue times are seconds in that exact audio
/// file, never estimated from word count. Untimed text remains readable.
struct RadioReadAlong: Codable, Equatable {
    struct Cue: Codable, Equatable {
        var start: Double
        var end: Double
        var text: String
    }

    var text: String
    var cues: [Cue] = []

    var hasValidTiming: Bool {
        guard !cues.isEmpty else { return false }
        var previousEnd = 0.0
        for cue in cues {
            guard cue.start.isFinite, cue.end.isFinite,
                  cue.start >= previousEnd, cue.end > cue.start,
                  !cue.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            previousEnd = cue.end
        }
        // A partial alignment must not hide the rest of a transcript.
        let normalize: (String) -> String = { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        return normalize(cues.map(\.text).joined(separator: " ")) == normalize(text)
    }

    func activeCueIndex(at seconds: Double) -> Int? {
        guard seconds.isFinite, hasValidTiming else { return nil }
        return cues.firstIndex { $0.start <= seconds && seconds < $0.end }
    }

    /// A malformed cue sheet falls back to its complete text, without a false
    /// highlight or a truncated transcript.
    var readableLines: [String] {
        if hasValidTiming { return cues.map(\.text) }
        return text.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    init(text: String, cues: [Cue] = []) {
        self.text = text
        self.cues = cues
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        text = try values.decode(String.self, forKey: .text)
        cues = try values.decodeIfPresent([Cue].self, forKey: .cues) ?? []
    }
}

struct RadioTrack: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var artist: String
    var assetName: String?
    var durationSeconds: Int?
    var moodTags: [String]
    /// Optional authoring hooks for alive curation. Existing catalogs decode
    /// without them; future stations can favor or gate tracks by world state.
    var weight: Int? = nil
    var conditions: RadioBanter.Conditions? = nil
    /// A short, authored, non-lyric trace which may tint later fiction.
    var meaning: RadioTrackMeaning? = nil
    /// Display only. Lyrics never enter the narrative-meaning prompt path.
    var lyrics: RadioReadAlong? = nil

    var resolvedWeight: Int { max(1, weight ?? 1) }
}

struct RadioTrackMeaning: Codable, Equatable {
    var themeTags: [String]?
    var imageTags: [String]?
    var ordinaryLifeCue: String?

    func sanitized() -> RadioTrackMeaning {
        RadioTrackMeaning(
            themeTags: Self.clean(tags: themeTags, limit: 4, characterLimit: 48),
            imageTags: Self.clean(tags: imageTags, limit: 4, characterLimit: 48),
            ordinaryLifeCue: Self.clean(line: ordinaryLifeCue, characterLimit: 160)
        )
    }

    private static func clean(tags: [String]?, limit: Int, characterLimit: Int) -> [String]? {
        let values = (tags ?? []).compactMap { clean(line: $0, characterLimit: characterLimit) }
        return values.isEmpty ? nil : Array(values.prefix(limit))
    }

    private static func clean(line: String?, characterLimit: Int) -> String? {
        guard let line else { return nil }
        let controls = CharacterSet.controlCharacters.union(.newlines)
        let cleaned = line.components(separatedBy: controls).joined(separator: " ")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let bounded = String(cleaned.prefix(characterLimit)).trimmingCharacters(in: .whitespaces)
        return bounded.isEmpty ? nil : bounded
    }
}

struct RadioTrackPlayReceipt: Codable, Equatable {
    var stationID: String
    var trackID: String
    var startedAt: Date
}

struct RadioNarrativeEcho: Equatable {
    var stationID: String
    var trackID: String
    var startedAt: Date
    var meaning: RadioTrackMeaning
}

enum RadioNarrativeEchoPrompt {
    static func section(_ echo: RadioNarrativeEcho?) -> String {
        guard let echo else { return "" }
        let images = (echo.meaning.imageTags ?? []).prefix(1).joined(separator: ", ")
        let themes = (echo.meaning.themeTags ?? []).prefix(2).joined(separator: ", ")
        let cue = echo.meaning.ordinaryLifeCue ?? ""
        let trace = [images, themes, cue].filter { !$0.isEmpty }.joined(separator: "; ")
        guard !trace.isEmpty else { return "" }
        return """


        RECENT SONG TRACE. AUTHORED NON-LYRIC ATMOSPHERE, NOT EVIDENCE:
        \(trace)
        It may lend at most one image, motion, or cadence only when the lived material already invites it. Never quote or reconstruct lyrics; never name the song, artist, or station; never infer what the reader liked, felt, chose, or did. It can't own the title, moral, or ending.
        """
    }
}

struct RadioStationEffect: Codable, Equatable {
    var pageType: BookPageType
    var boost: Int
    var reason: String
}

/// A spoken DJ break between songs. Audio-backed (via `assetName`, resolved the
/// same way tracks are) with a `caption` fallback so the dial still "talks" as
/// text when no audio is bundled yet. Categories let the playout clock rotate so
/// you never hear two sponsor reads back to back; `conditions` let a clip wait
/// for the right world-state (dusk, the grey rising, a festival, a long streak)
/// so the station feels alive instead of shuffled.
struct RadioBanter: Codable, Equatable, Identifiable {
    enum Category: String, Codable, CaseIterable {
        case stationID      // callsign / "you're listening to…"
        case transition     // song-to-song hand-off (may reference track names)
        case sponsor        // fae brand read
        case gossip         // The Bleed / cast rumor
        case news           // world-state "current events"
        case network        // cross-station hand-off
    }

    /// All-optional gate. A banter only plays when every set condition is met,
    /// so authoring is additive: leave a field nil to "don't care."
    struct Conditions: Codable, Equatable {
        /// Restrict to parts of the day: "dawn", "day", "dusk", "night".
        var timeOfDay: [String]?
        /// Only when Routine's grey is at/above this 0–100 pressure.
        var minGrey: Int?
        /// Only when the grey is at/below this (bright-day lines).
        var maxGrey: Int?
        /// Only during an active festival window.
        var festivalOnly: Bool?
        /// Only after the reader has listened this many distinct days.
        var minListeningDays: Int?
        /// Calendar weekday numbers (1 = Sunday ... 7 = Saturday).
        var weekdays: [Int]?
        /// Calendar months (1 = January ... 12 = December).
        var months: [Int]?
        /// Calendar week numbers (1 ... 53, using the reader's current calendar).
        var weeksOfYear: [Int]?
        /// Inclusive absolute opening instant for a one-off broadcast window.
        var startsAt: Date?
        /// Exclusive absolute closing instant for a one-off broadcast window.
        var endsAt: Date?
        /// Require at least one of these page types in the recent kept-page window.
        var pageTypes: [BookPageType]?
        /// Minimum recent kept pages among `pageTypes`, or across all recent pages
        /// if `pageTypes` is nil.
        var minRecentPagesOfType: Int?
        /// Require at least one recently kept page from any of these sources.
        var sourceIDs: [String]?
        /// Require at least one recently kept page carrying any of these tags.
        var sourceTags: [String]?
        /// Minimum number of pages kept today.
        var minKeptToday: Int?
        /// Require at least one current weather tag such as "rain", "cold", or "bright".
        var weatherTags: [String]?
        /// Require that the most recent kept page is one of these types.
        var lastKeptPageTypes: [BookPageType]?
        /// Only while one of these world events is active (e.g. the Dictionary
        /// Rebellion). Gates banters to a content-pack season. Missing live event
        /// state keeps these banters silent rather than leaking them early.
        var activeWorldEventIDs: [String]?
        /// Only during one of these phases of the scoped active world event.
        /// When event IDs are also supplied, both must belong to the same event.
        var worldEventPhases: [String]?

        init(
            timeOfDay: [String]? = nil,
            minGrey: Int? = nil,
            maxGrey: Int? = nil,
            festivalOnly: Bool? = nil,
            minListeningDays: Int? = nil,
            weekdays: [Int]? = nil,
            months: [Int]? = nil,
            weeksOfYear: [Int]? = nil,
            startsAt: Date? = nil,
            endsAt: Date? = nil,
            pageTypes: [BookPageType]? = nil,
            minRecentPagesOfType: Int? = nil,
            sourceIDs: [String]? = nil,
            sourceTags: [String]? = nil,
            minKeptToday: Int? = nil,
            weatherTags: [String]? = nil,
            lastKeptPageTypes: [BookPageType]? = nil,
            activeWorldEventIDs: [String]? = nil,
            worldEventPhases: [String]? = nil
        ) {
            self.timeOfDay = timeOfDay
            self.minGrey = minGrey
            self.maxGrey = maxGrey
            self.festivalOnly = festivalOnly
            self.minListeningDays = minListeningDays
            self.weekdays = weekdays
            self.months = months
            self.weeksOfYear = weeksOfYear
            self.startsAt = startsAt
            self.endsAt = endsAt
            self.pageTypes = pageTypes
            self.minRecentPagesOfType = minRecentPagesOfType
            self.sourceIDs = sourceIDs
            self.sourceTags = sourceTags
            self.minKeptToday = minKeptToday
            self.weatherTags = weatherTags
            self.lastKeptPageTypes = lastKeptPageTypes
            self.activeWorldEventIDs = activeWorldEventIDs
            self.worldEventPhases = worldEventPhases
        }

        var isUnconditional: Bool {
            timeOfDay == nil && minGrey == nil && maxGrey == nil
                && festivalOnly == nil && minListeningDays == nil && weekdays == nil
                && months == nil && weeksOfYear == nil && startsAt == nil && endsAt == nil
                && pageTypes == nil && minRecentPagesOfType == nil
                && sourceIDs == nil && sourceTags == nil && minKeptToday == nil
                && weatherTags == nil && lastKeptPageTypes == nil
                && activeWorldEventIDs == nil && worldEventPhases == nil
        }
    }

    /// Where a song-bound transition sits relative to its track.
    enum Placement: String, Codable {
        case intro   // plays right BEFORE the bound song ("Coming up, Folktronica…")
        case outro   // plays right AFTER the bound song ("That was Mossy Footsteps…")
    }

    var id: String
    var category: Category
    /// Spoken-audio asset (e.g. "DJ_thornwave_id_03"); nil = caption-only.
    var assetName: String?
    /// Text shown in the status line and used as the spoken fallback.
    var caption: String
    var conditions: Conditions?
    /// Relative likelihood within its category (default 1). Higher = more often.
    var weight: Int?
    /// If set, this break is bound to a specific song (a `RadioTrack.id`) and
    /// only plays adjacent to it. Used for song-aware transitions.
    var trackID: String? = nil
    /// For a bound break, whether it leads into the song (`intro`) or follows it
    /// (`outro`). nil + a `trackID` means "either side is fine."
    var placement: Placement? = nil
    /// Optional inline transcript for radio packs; bundled recordings also
    /// carry cue sheets alongside their audio.
    var transcript: RadioReadAlong? = nil

    var resolvedWeight: Int { max(1, weight ?? 1) }
    var isBound: Bool { trackID != nil }

    /// Imported DJ batches sometimes arrive with only production placeholders.
    /// This is intentionally a label, not an invented transcript.
    var readerFacingCaption: String {
        if let transcript, !transcript.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return transcript.text
        }
        let lowered = caption.lowercased()
        if lowered.contains("unscheduled ") || lowered.contains("audio-backed clip") {
            return "A local station break is playing. Its words haven't been transcribed yet."
        }
        return caption
    }

    /// Is this break allowed to play given the song that just ended and the one
    /// queued next? Unbound breaks are always allowed; bound ones must sit on the
    /// correct side of their song.
    func placementFits(justFinishedTrackID: String?, upcomingTrackID: String?) -> Bool {
        guard let trackID else { return true }
        switch placement {
        case .intro: return trackID == upcomingTrackID
        case .outro: return trackID == justFinishedTrackID
        case nil:    return trackID == justFinishedTrackID || trackID == upcomingTrackID
        }
    }
}

/// Live world snapshot the banter selector reads to decide what's appropriate
/// right now. Built by the app from existing systems (NothingTide, festival
/// windows, the clock, the listening streak): pure data, no app types.
struct RadioPageContext: Equatable {
    var keptToday: Int
    var recentPageTypeCounts: [BookPageType: Int]
    var recentSourceIDs: Set<String>
    var recentTags: Set<String>
    var lastKeptPageType: BookPageType?
    var weatherTags: Set<String>
    /// Recent significant fictional facts. These are generated locally from
    /// signed consequence receipts, never from reader prose or inferred mood.
    var storyConsequenceEchoes: [StoryConsequenceReceipt]

    init(
        keptToday: Int = 0,
        recentPageTypeCounts: [BookPageType: Int] = [:],
        recentSourceIDs: Set<String> = [],
        recentTags: Set<String> = [],
        lastKeptPageType: BookPageType? = nil,
        weatherTags: Set<String> = [],
        storyConsequenceEchoes: [StoryConsequenceReceipt] = []
    ) {
        self.keptToday = keptToday
        self.recentPageTypeCounts = recentPageTypeCounts
        self.recentSourceIDs = Set(recentSourceIDs.map(Self.normalize))
        self.recentTags = Set(recentTags.map(Self.normalize))
        self.lastKeptPageType = lastKeptPageType
        self.weatherTags = Set(weatherTags.map(Self.normalize))
        self.storyConsequenceEchoes = storyConsequenceEchoes
    }

    var recentKeptCount: Int {
        recentPageTypeCounts.values.reduce(0, +)
    }

    func recentCount(matching types: [BookPageType]?) -> Int {
        guard let types, !types.isEmpty else { return recentKeptCount }
        return types.reduce(0) { total, type in total + (recentPageTypeCounts[type] ?? 0) }
    }

    func hasRecentSource(in sourceIDs: [String]) -> Bool {
        sourceIDs.map(Self.normalize).contains { recentSourceIDs.contains($0) }
    }

    func hasRecentTag(in tags: [String]) -> Bool {
        tags.map(Self.normalize).contains { recentTags.contains($0) }
    }

    func hasWeatherTag(in tags: [String]) -> Bool {
        tags.map(Self.normalize).contains { weatherTags.contains($0) }
    }

    static func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Every weather tag the Book can ever hand downstream.
    ///
    /// The vocabulary used to live only inside `weatherTags` as a run of `add`
    /// calls, which meant nothing else could check a weather key against it —
    /// anything keyed to `weather:brimstone` looked exactly as valid as
    /// `weather:rain`. `testTheWeatherVocabularyMatchesWhatIsActuallyProduced`
    /// pins this to what the function really emits.
    static let knownWeatherTags: Set<String> = [
        "storm", "rain", "snow", "fog", "wind", "cloud", "bright", "frost", "hot", "cold"
    ]

    static func weatherTags(
        weather: WeatherSourceSignal?,
        enchanted: EnchantedWeatherSignal? = nil
    ) -> Set<String> {
        let text = [
            weather?.phrase,
            weather?.forecast,
            weather?.conditionSymbolName,
            weather?.currentTemperature,
            enchanted?.summary,
            enchanted?.enchantified,
            enchanted?.symbolName
        ].compactMap { $0?.lowercased() }.joined(separator: " ")
        guard !text.isEmpty else { return [] }

        var tags = Set<String>()
        func add(_ tag: String, when words: [String]) {
            if words.contains(where: { text.contains($0) }) {
                tags.insert(tag)
            }
        }
        add("storm", when: ["storm", "thunder", "bolt"])
        add("rain", when: ["rain", "drizzle", "shower"])
        add("snow", when: ["snow", "sleet", "ice", "freezing"])
        add("fog", when: ["fog", "mist", "haze"])
        add("wind", when: ["wind", "gust", "breez"])
        add("cloud", when: ["cloud", "overcast"])
        add("bright", when: ["clear", "sun", "bright"])
        // Frost is its own tag rather than a shade of snow: the Firsts family
        // will only claim a first frost when the forecast actually said so.
        add("frost", when: ["frost", "freezing", "ice"])
        add("hot", when: ["hot", "heat", "warm"])
        add("cold", when: ["cold", "chill", "freez", "snow", "ice"])
        // Hot and cold read the thermometer, not its digits. They used to
        // fire on any "8"/"9" or "1"/"2"/"3" anywhere in the text, so 73° was
        // cold and 38° was hot *and* cold.
        if let fahrenheit = fahrenheit(from: weather?.currentTemperature) {
            if fahrenheit >= hotFahrenheit { tags.insert("hot") }
            if fahrenheit <= coldFahrenheit { tags.insert("cold") }
        }
        return tags
    }

    static let hotFahrenheit = 80.0
    static let coldFahrenheit = 45.0

    /// "73°F", "23°C", "23 °C": the formatter follows the reader's locale.
    static func fahrenheit(from text: String?) -> Double? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let number = text.prefix { $0.isNumber || $0 == "-" || $0 == "−" || $0 == "." || $0 == "," }
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(number) else { return nil }
        return text.uppercased().contains("C") && !text.uppercased().contains("F") ? value * 9 / 5 + 32 : value
    }
}

/// Live world snapshot the banter selector reads to decide what's appropriate
/// right now. Built by the app from existing systems (NothingTide, festival
/// windows, the clock, the listening streak, recent kept pages, weather) -
/// pure data, no app services.
struct RadioWorldContext: Equatable {
    /// "dawn" | "day" | "dusk" | "night"
    var timeOfDay: String
    /// The Rut's grey pressure, 0–100.
    var grey: Int
    var festivalActive: Bool
    /// Distinct days the active station has been heard.
    var listeningDays: Int
    /// Calendar weekday number (1 = Sunday ... 7 = Saturday), when known.
    var weekday: Int?
    /// Calendar month number (1 = January ... 12 = December), when known.
    var month: Int?
    /// Calendar week number (1 ... 53), when known.
    var weekOfYear: Int?
    /// The exact instant represented by this snapshot, for one-off date windows.
    var now: Date?
    /// Recent kept-page and weather summary for prerecorded reactive DJ clips.
    var pageContext: RadioPageContext
    /// IDs of world events active right now, so banters can gate to a content-pack
    /// season (e.g. ["dictionary-rebellion"]).
    var activeWorldEventIDs: [String]
    /// Resolved events preserve event-to-phase identity, preventing a phase from
    /// one active event from accidentally opening a banter scoped to another.
    var activeWorldEvents: [ResolvedWorldEvent]
    /// The current session score, when one exists. Radio remains fully alive
    /// without it and receives only bounded Page motifs, never reader prose.
    var experienceProgram: BookExperienceProgram?

    init(
        timeOfDay: String = "day",
        grey: Int = 0,
        festivalActive: Bool = false,
        listeningDays: Int = 0,
        weekday: Int? = nil,
        month: Int? = nil,
        weekOfYear: Int? = nil,
        now: Date? = nil,
        pageContext: RadioPageContext = RadioPageContext(),
        activeWorldEventIDs: [String] = [],
        activeWorldEvents: [ResolvedWorldEvent] = [],
        experienceProgram: BookExperienceProgram? = nil
    ) {
        self.timeOfDay = timeOfDay
        self.grey = grey
        self.festivalActive = festivalActive
        self.listeningDays = listeningDays
        self.weekday = weekday
        self.month = month
        self.weekOfYear = weekOfYear
        self.now = now
        self.pageContext = pageContext
        self.activeWorldEventIDs = Array(Set(activeWorldEventIDs + activeWorldEvents.map(\.id))).sorted()
        self.activeWorldEvents = activeWorldEvents
        self.experienceProgram = experienceProgram
    }

    /// Convenience: derive the time-of-day band from a date.
    static func band(for date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<8:   return "dawn"
        case 8..<17:  return "day"
        case 17..<21: return "dusk"
        default:      return "night"
        }
    }

    func satisfies(_ conditions: RadioBanter.Conditions?) -> Bool {
        guard let conditions else { return true }
        if let times = conditions.timeOfDay, !times.contains(timeOfDay) { return false }
        if let minGrey = conditions.minGrey, grey < minGrey { return false }
        if let maxGrey = conditions.maxGrey, grey > maxGrey { return false }
        if conditions.festivalOnly == true, !festivalActive { return false }
        if let minDays = conditions.minListeningDays, listeningDays < minDays { return false }
        if let weekdays = conditions.weekdays {
            guard let weekday, weekdays.contains(weekday) else { return false }
        }
        if let months = conditions.months, !months.isEmpty {
            guard let month, months.contains(month) else { return false }
        }
        if let weeks = conditions.weeksOfYear, !weeks.isEmpty {
            guard let weekOfYear, weeks.contains(weekOfYear) else { return false }
        }
        if let startsAt = conditions.startsAt {
            guard let now, now >= startsAt else { return false }
        }
        if let endsAt = conditions.endsAt {
            guard let now, now < endsAt else { return false }
        }
        if let pageTypes = conditions.pageTypes, !pageTypes.isEmpty,
           pageContext.recentCount(matching: pageTypes) == 0 {
            return false
        }
        if let minimum = conditions.minRecentPagesOfType,
           pageContext.recentCount(matching: conditions.pageTypes) < minimum {
            return false
        }
        if let sourceIDs = conditions.sourceIDs, !sourceIDs.isEmpty,
           !pageContext.hasRecentSource(in: sourceIDs) {
            return false
        }
        if let tags = conditions.sourceTags, !tags.isEmpty,
           !pageContext.hasRecentTag(in: tags) {
            return false
        }
        if let minimum = conditions.minKeptToday, pageContext.keptToday < minimum {
            return false
        }
        if let tags = conditions.weatherTags, !tags.isEmpty,
           !pageContext.hasWeatherTag(in: tags) {
            return false
        }
        if let lastTypes = conditions.lastKeptPageTypes, !lastTypes.isEmpty {
            guard let last = pageContext.lastKeptPageType, lastTypes.contains(last) else { return false }
        }
        let hasEventScope = conditions.activeWorldEventIDs?.isEmpty == false
            || conditions.worldEventPhases?.isEmpty == false
        if hasEventScope {
            if conditions.worldEventPhases?.isEmpty == false {
                let matchingEvent = activeWorldEvents.contains { event in
                    let eventMatches = conditions.activeWorldEventIDs.map { wanted in
                        wanted.isEmpty || wanted.contains { Self.matches($0, event.id) }
                    } ?? true
                    let phaseMatches = conditions.worldEventPhases.map { wanted in
                        wanted.isEmpty
                            || wanted.contains { Self.matches($0, event.phase.id) || Self.matches($0, event.phase.title) }
                    } ?? true
                    return eventMatches && phaseMatches
                }
                if !matchingEvent { return false }
            } else if let eventIDs = conditions.activeWorldEventIDs,
                      !eventIDs.contains(where: { wanted in
                          activeWorldEventIDs.contains { Self.matches(wanted, $0) }
                      }) {
                return false
            }
        }
        return true
    }

    private static func matches(_ left: String, _ right: String) -> Bool {
        RadioPageContext.normalize(left) == RadioPageContext.normalize(right)
    }
}

/// How a station comes to be reachable at all.
///
/// `RadioStation.unlockRule` has been a free-form string since the receiver was
/// built, written on every station and read by nothing — including on the one
/// station whose whole character is that it is not supposed to be listed. This
/// reads it, and stays a string on the wire so that authored packs, sealed
/// copies and older fixtures keep decoding exactly as they did.
enum RadioUnlockRule: String, Equatable, Sendable {
    /// On the dial for everybody.
    case core
    /// Arrives with a bought folio.
    case soundPack = "sound-pack"
    /// Present on the receiver, absent from every list, and locking only on the
    /// exact dial step. Findable by being told the number, and no other way.
    case hiddenFrequency = "hidden-frequency"
}

struct RadioStation: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var frequency: Double
    var subtitle: String
    var hostEntityID: String?
    var packID: String?
    var unlockRule: String
    var moodTags: [String]
    var signalLine: String
    var tracks: [RadioTrack]
    var interludeTitles: [String]
    /// Optional audio bed that can be inserted between playout items for stations
    /// whose format depends on atmosphere, such as hidden pirate static.
    var interstitialAssetName: String? = nil
    var interstitialTitle: String? = nil
    var effects: [RadioStationEffect]
    /// Rich DJ breaks. Optional + defaulted so existing stations and older
    /// `.reenchantedradio.json` packs (which predate banters) still decode.
    var banters: [RadioBanter]? = nil

    /// An unrecognised rule reads as `.core`, so a user pack inventing a word
    /// gets a listed station rather than one that silently vanishes.
    var rule: RadioUnlockRule {
        RadioUnlockRule(rawValue: unlockRule) ?? .core
    }

    var displayFrequency: String {
        String(format: "%.1f", frequency)
    }

    var hostDisplayName: String {
        guard let hostEntityID else { return "Station DJ" }
        return NarrativePackRegistry.entities.first { $0.id == hostEntityID }?.name ?? "Station DJ"
    }

    /// Banters if authored; otherwise synthesize lightweight ones from the
    /// legacy `interludeTitles` so the playout clock always has something to say.
    var resolvedBanters: [RadioBanter] {
        if let banters, !banters.isEmpty { return banters }
        return interludeTitles.enumerated().map { index, line in
            RadioBanter(
                id: "\(id)-interlude-\(index)",
                category: .transition,
                assetName: nil,
                caption: line,
                conditions: nil,
                weight: nil
            )
        }
    }

    var isCore: Bool {
        packID == nil
    }

    /// A one-line "what's playing" descriptor for generation atmosphere.
    var atmosphereLine: String {
        "\(title) (\(displayFrequency)): \(subtitle)"
    }
}

/// Shared prompt fragment so any generated narrative page can be faintly
/// colored by the tuned station without naming it. Pure-local; no model call.
enum RadioAtmosphere {
    static func promptSection(_ line: String?) -> String {
        guard let line, !line.isEmpty else { return "" }
        return """


        WHAT'S PLAYING:
        \(line)
        Let the station faintly color the tone, imagery, and rhythm of this page, never as a thesis. Don't name the station or mention a radio unless a kept page already did.
        """
    }
}

struct RadioStationPack: Codable, Equatable, Identifiable {
    var id: String
    var displayName: String
    var stations: [RadioStation]
    /// Songs a pack adds to or takes off stations that already exist,
    /// bundled or delivered. Optional: older packs and apps ignore it.
    var stationEdits: [RadioStationEdit]? = nil
}

extension RadioStationPack {
    /// `stations` may be left out, so a month can ship a pack that only edits.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        displayName = try values.decode(String.self, forKey: .displayName)
        stations = try values.decodeIfPresent([RadioStation].self, forKey: .stations) ?? []
        stationEdits = try values.decodeIfPresent([RadioStationEdit].self, forKey: .stationEdits)
    }
}

/// One station's songs, changed for as long as the pack carrying this is
/// installed. A monthly pack retires after residue, and the station goes back
/// to how it was; to keep a song off the air, the next month repeats the edit.
struct RadioStationEdit: Codable, Equatable {
    var stationID: String
    /// Added after the removals. A track with an id the station already has
    /// replaces it, so a month can also re-gate or re-weight an existing song.
    var addTracks: [RadioTrack]? = nil
    var removeTrackIDs: [String]? = nil

    /// The station with this edit applied. Removals that would leave it with
    /// no songs at all are ignored: a silent station is worse than a stale one.
    func applied(to station: RadioStation) -> RadioStation {
        guard station.id == stationID else { return station }
        var edited = station
        let removing = Set(removeTrackIDs ?? [])
        let kept = station.tracks.filter { !removing.contains($0.id) }
        edited.tracks = kept.isEmpty && (addTracks ?? []).isEmpty ? station.tracks : kept
        for track in addTracks ?? [] {
            if let index = edited.tracks.firstIndex(where: { $0.id == track.id }) {
                edited.tracks[index] = track
            } else {
                edited.tracks.append(track)
            }
        }
        return edited
    }
}

/// Accumulated listening for one station: the substrate that lets a station
/// become a remembered companion (a listening constellation) and earn
/// held-station effects.
struct StationListening: Codable, Equatable {
    var dayKeys: [String] = []
    var sessions: Int = 0
    var firstHeardAt: Date?
    var lastHeardAt: Date?

    var daysHeard: Int { dayKeys.count }
}

struct RadioPlaybackState: Codable, Equatable {
    var activeStationID: String?
    var startedAt: Date?
    var lastTunedAt: Date?
    var lastTrackID: String?
    var tuningNoise: Double
    // Optional so older saved states (without this key) still decode.
    var listening: [String: StationListening]?
    /// Recently played banter ids (newest last), so the selector avoids
    /// repeating a break the reader just heard. Optional for back-compat.
    var recentBanterIDs: [String]?
    /// Songs heard in the current station run (newest last). Once every
    /// available song has played, the next recording starts a fresh run.
    /// Optional so older saves continue to decode.
    var recentTrackIDs: [String]?

    /// How many recent banters to remember. This is deliberately large enough
    /// to hold a station's authored catalog: banter selection behaves like a
    /// shuffled bag, so freely eligible clips are exhausted before one returns.
    /// Context- and song-bound clips can still enter whenever their gate opens.
    static let banterHistoryLimit = 256

    static let off = RadioPlaybackState()

    init(
        activeStationID: String? = nil,
        startedAt: Date? = nil,
        lastTunedAt: Date? = nil,
        lastTrackID: String? = nil,
        tuningNoise: Double = 0,
        listening: [String: StationListening]? = nil,
        recentBanterIDs: [String]? = nil,
        recentTrackIDs: [String]? = nil
    ) {
        self.activeStationID = activeStationID
        self.startedAt = startedAt
        self.lastTunedAt = lastTunedAt
        self.lastTrackID = lastTrackID
        self.tuningNoise = max(0, min(1, tuningNoise))
        self.listening = listening
        self.recentBanterIDs = recentBanterIDs
        self.recentTrackIDs = recentTrackIDs
    }

    /// Record a banter as just played, trimming the ring buffer.
    mutating func recordBanter(_ banterID: String) {
        var history = recentBanterIDs ?? []
        history.removeAll { $0 == banterID }
        history.append(banterID)
        if history.count > RadioPlaybackState.banterHistoryLimit {
            history.removeFirst(history.count - RadioPlaybackState.banterHistoryLimit)
        }
        recentBanterIDs = history
    }

    mutating func recordTrack(_ trackID: String, historyLimit: Int = 3) {
        var history = recentTrackIDs ?? []
        history.removeAll { $0 == trackID }
        history.append(trackID)
        let limit = max(1, historyLimit)
        if history.count > limit {
            history.removeFirst(history.count - limit)
        }
        recentTrackIDs = history
        lastTrackID = trackID
    }

    mutating func recordTrack(_ trackID: String, stationTrackIDs: [String]) {
        let validIDs = Set(stationTrackIDs)
        guard !validIDs.isEmpty else {
            recordTrack(trackID)
            return
        }

        var run = (recentTrackIDs ?? []).filter { validIDs.contains($0) }
        if validIDs.isSubset(of: Set(run)) {
            run = []
        }

        run.removeAll { $0 == trackID }
        run.append(trackID)
        recentTrackIDs = run
        lastTrackID = trackID
    }

    /// Record that the reader is listening to a station today (idempotent per day).
    mutating func recordListening(stationID: String, now: Date = Date(), calendar: Calendar = .current) {
        let key = BookDay.id(for: now, calendar: calendar)
        var map = listening ?? [:]
        var entry = map[stationID] ?? StationListening()
        entry.sessions += 1
        if entry.firstHeardAt == nil { entry.firstHeardAt = now }
        entry.lastHeardAt = now
        if !entry.dayKeys.contains(key) { entry.dayKeys.append(key) }
        map[stationID] = entry
        listening = map
    }

    /// Distinct days a station has been heard.
    func daysHeard(stationID: String) -> Int {
        listening?[stationID]?.daysHeard ?? 0
    }

    var isTuned: Bool {
        activeStationID?.isEmpty == false
    }
}

enum RadioStationRegistry {
    static let userPackFileSuffix = ".reenchantedradio.json"

    static func narrativeEcho(
        receipt: RadioTrackPlayReceipt?,
        unlockedPackIDs: Set<String> = PackEntitlements.ownedPackIDs,
        now: Date = Date()
    ) -> RadioNarrativeEcho? {
        guard let receipt,
              now.timeIntervalSince(receipt.startedAt) >= 0,
              now.timeIntervalSince(receipt.startedAt) <= 24 * 60 * 60,
              let station = station(id: receipt.stationID, unlockedPackIDs: unlockedPackIDs),
              let track = station.tracks.first(where: { $0.id == receipt.trackID }),
              let meaning = track.meaning?.sanitized(),
              meaning.themeTags != nil || meaning.imageTags != nil || meaning.ordinaryLifeCue != nil else { return nil }
        return RadioNarrativeEcho(stationID: station.id, trackID: track.id, startedAt: receipt.startedAt, meaning: meaning)
    }

    private static let authoredBundledMeanings: [String: RadioTrackMeaning] = {
        func meaning(_ themes: [String], _ image: String, _ cue: String) -> RadioTrackMeaning {
            RadioTrackMeaning(themeTags: themes, imageTags: [image], ordinaryLifeCue: cue)
        }
        return [
            "fae-fi-mossy-footsteps": meaning(
                ["unnoticed paths", "soft adventure"],
                "damp green between paving stones",
                "Notice the tiniest path underfoot."
            ),
            "fae-fi-folktronica": meaning(
                ["old and new", "handmade play"],
                "wooden rhythm beside blinking circuitry",
                "Find where something handmade and something humming share a table."
            ),
            "fae-fi-ink-hands": meaning(
                ["making", "traces"],
                "smudged fingertips beside a half-finished note",
                "Notice what your hands have quietly changed."
            ),
            "fae-fi-art-of-the-glint": meaning(
                ["second sight", "found beauty"],
                "a brief flash on an ordinary edge",
                "Let one reflected spark interrupt the obvious."
            ),
            "fae-fi-crushed-pixies": meaning(
                ["aftermath", "resilient mischief"],
                "bright dust beside a scuffed shoe",
                "Look for what stayed bright after a small mess."
            ),
            "fae-fi-fae-fi": meaning(
                ["unofficial signals", "playful wonder"],
                "radio static caught in clover",
                "Listen for the room's faintest unofficial broadcast."
            ),
            "fae-fi-mossy-groove": meaning(
                ["patient growth", "unhurried play"],
                "moss keeping the shape of a stone",
                "Find a green thing keeping time without hurry."
            ),
            "fae-fi-to-the-adventure": meaning(
                ["beginnings", "small courage"],
                "a coat pocket waiting beside the door",
                "Let one familiar route contain an unplanned turn."
            ),
            "fae-fi-pages-rising": meaning(
                ["readiness", "unfinished possibility"],
                "loose paper lifting in a window draft",
                "Notice which unfinished thing wants your hand."
            ),
            "fae-fi-look-twice": meaning(
                ["ordinary wonder", "second sight"],
                "a familiar object seen sideways",
                "Let one commonplace thing earn a second look."
            ),
            "fae-fi-too-much-world": meaning(
                ["ordinary aliveness", "bittersweet attention"],
                "a grocery list trembling under a windshield",
                "Choose one small ordinary thing and let it be enough of the world for a moment."
            ),
            "fae-fi-little-side-quest": meaning(
                ["curiosity", "embodied attention"],
                "a pavement crack wandering off without a map",
                "Take ten steps the way you do not usually go and keep one true detail."
            ),
            "mothlight-the-page-came-through": meaning(
                ["arrival", "quiet messages"],
                "folded paper waiting under a door",
                "Notice what reached you without ceremony."
            ),
            "mothlight-fae-dust": meaning(
                ["dusk", "fading wonder"],
                "dust turning visible in the last light",
                "Look where evening makes a small thing newly visible."
            ),
            "mothlight-lost-candy": meaning(
                ["sweet memory", "small losses"],
                "a wrapper at the bottom of a pocket",
                "Notice one small thing carrying a whole afternoon."
            ),
            "mothlight-in-the-story": meaning(
                ["presence", "ordinary narrative"],
                "a chair left at an unexpected angle",
                "Let one ordinary scene have a beginning and a turn."
            ),
            "mothlight-noticing-text-flowers": meaning(
                ["language", "close attention"],
                "hand lettering curling around a shop sign",
                "Read one nearby sign as if each word was deliberately planted."
            ),
            "mothlight-tales-end": meaning(
                ["closure", "what remains"],
                "a bookmark resting after the last page",
                "Notice what lingers after something has properly ended."
            ),
            "mothlight-book-jumping": meaning(
                ["curiosity", "detours"],
                "a finger keeping two pages open",
                "Let one nearby title lead you somewhere unplanned."
            ),
            "mothlight-porchlight-fading": meaning(
                ["home", "parting light"],
                "a porch light entering the blue hour",
                "Watch one familiar light change the space around it."
            ),
            "mothlight-afternoon-chapters": meaning(
                ["ordinary time", "gentle pause"],
                "a rectangle of sun crossing a table",
                "Give the next ten minutes one concrete chapter detail."
            ),
            "mothlight-astonishing": meaning(
                ["ordinary wonder", "bittersweet presence"],
                "dust turning gold in a window",
                "Look at one ordinary thing as if it will not be here forever."
            ),
            "mothlight-the-longer-road": meaning(
                ["slow attention", "ordinary wonder"],
                "lamplight finding puddles on the longer way home",
                "Take the longer road when you can, and notice one thing it gives back."
            ),
            "mothlight-steal-it-back": meaning(
                ["particular noticing", "reclaimed time"],
                "rain beading on the glass of a passing taxi",
                "Write one true detail before this particular hour slips away."
            ),
            "thornwave-bramble-bass": meaning(
                ["boundaries", "contained energy"],
                "a hedge holding the noise of the street",
                "Notice one boundary that has a rhythm of its own."
            ),
            "thornwave-nocturnal-faerie-lounge": meaning(
                ["night company", "shelter"],
                "condensation on a late glass",
                "Find the coziest honest corner of the evening."
            ),
            "thornwave-whispering-shadows": meaning(
                ["ambiguity", "patient attention"],
                "a shadow changing shape across a wall",
                "Let one dim object remain unexplained for a minute."
            ),
            "thornwave-long-titles-in-the-dark": meaning(
                ["naming", "mystery"],
                "spine lettering disappearing into low light",
                "Read one ordinary label as if it's hiding something."
            ),
            "thornwave-duskthorn-rising": meaning(
                ["fierce beauty", "change at dusk"],
                "a thorn silhouette against the lowering light",
                "Notice what becomes clearer as the light lowers."
            ),
            "thornwave-no-conflict-no-story": meaning(
                ["friction", "choice"],
                "two objects competing for the same hook",
                "Name the smallest tension in the room without solving it."
            ),
            "thornwave-magic-margins": meaning(
                ["peripheral wonder", "annotations"],
                "a handwritten note beside a receipt",
                "Look at the edge of one page or plan, not its center."
            ),
            "thornwave-velvet-arrears": meaning(
                ["obligation", "soft menace"],
                "a velvet pouch holding an overdue coin",
                "Notice one postponed thing by its physical trace."
            ),
            "thornwave-goblin-market": meaning(
                ["barter", "strange value"],
                "mismatched coins beside a handwritten price",
                "Ask what one ordinary object would demand in trade."
            ),
            "thornwave-mossy-night": meaning(
                ["night growth", "stillness"],
                "wet green holding to stone after dark",
                "Find one living texture that night almost hides."
            ),
            "thornwave-whos-writing": meaning(
                ["authorship", "fate and agency"],
                "a pen paused where two shadows meet on the page",
                "Choose the next line of one unfinished thing with your own hand."
            ),
            "thornwave-wicker-dares": meaning(
                ["harmless defiance", "waking from routine"],
                "a red coat waiting behind the sensible ones",
                "Choose one harmless inch outside your usual line and take it without explaining."
            ),
            "the-bleed-intercept": meaning(
                ["interruption", "hidden messages"],
                "a red tuning needle between stations",
                "Notice one stray phrase or signal that does not quite belong."
            )
        ]
    }()

    private static func authoredBundledMeaning(for track: RadioTrack) -> RadioTrackMeaning {
        authoredBundledMeanings[track.id] ?? RadioTrackMeaning(
            themeTags: Array(track.moodTags.prefix(3)),
            imageTags: ["one concrete detail held in passing light"],
            ordinaryLifeCue: "Let one small ordinary detail keep its own strange pace."
        )
    }

    static let coreStations: [RadioStation] = [
        RadioStation(
            id: "fae-fi",
            title: "Fae-Fi",
            frequency: 88.3,
            subtitle: "Sun-dappled beats and dandelion synths from faeries who have plainly had too much nectar.",
            hostEntityID: "penny-blackletter",
            packID: nil,
            unlockRule: "core",
            moodTags: ["fae", "lo-fi", "bright", "playful", "daydream"],
            signalLine: "The signal arrives giggling, tasting of clover honey and warm afternoons.",
            tracks: [
                RadioTrack(
                    id: "fae-fi-mossy-footsteps",
                    title: "Mossy Footsteps",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiMossyFootsteps",
                    durationSeconds: 121,
                    moodTags: ["bright", "playful"]
                ),
                RadioTrack(
                    id: "fae-fi-folktronica",
                    title: "Folktronica",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiFolktronica",
                    durationSeconds: 116,
                    moodTags: ["bright", "playful", "folktronica"]
                ),
                RadioTrack(
                    id: "fae-fi-ink-hands",
                    title: "Ink Hands",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiInkHands",
                    durationSeconds: 117,
                    moodTags: ["bright", "playful", "ink"]
                ),
                RadioTrack(
                    id: "fae-fi-art-of-the-glint",
                    title: "Art of the Glint",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiArtOfTheGlint",
                    durationSeconds: 96,
                    moodTags: ["bright", "playful", "glint"]
                ),
                RadioTrack(
                    id: "fae-fi-crushed-pixies",
                    title: "Crushed Pixies",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiCrushedPixies",
                    durationSeconds: 134,
                    moodTags: ["bright", "playful", "pixies"]
                ),
                RadioTrack(
                    id: "fae-fi-fae-fi",
                    title: "Fae Fi",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiFaeFi",
                    durationSeconds: 185,
                    moodTags: ["bright", "playful", "wonder", "signal"]
                ),
                RadioTrack(
                    id: "fae-fi-mossy-groove",
                    title: "Mossy Groove",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiMossyGroove",
                    durationSeconds: 146,
                    moodTags: ["bright", "playful"]
                ),
                RadioTrack(
                    id: "fae-fi-to-the-adventure",
                    title: "To the Adventure",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiToTheAdventure",
                    durationSeconds: 126,
                    moodTags: ["bright", "playful", "adventure"]
                ),
                RadioTrack(
                    id: "fae-fi-pages-rising",
                    title: "Pages Rising",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiPagesRising",
                    durationSeconds: 94,
                    moodTags: ["bright", "playful", "pages"]
                ),
                RadioTrack(
                    id: "fae-fi-look-twice",
                    title: "Look Twice",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiLookTwice",
                    durationSeconds: 249,
                    moodTags: ["bright", "playful", "wonder", "ordinary"]
                ),
                RadioTrack(
                    id: "fae-fi-too-much-world",
                    title: "Too Much World",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiTooMuchWorld",
                    durationSeconds: 354,
                    moodTags: ["bright", "ordinary", "wonder", "bittersweet"]
                ),
                RadioTrack(
                    id: "fae-fi-little-side-quest",
                    title: "Little Side Quest",
                    artist: "Fae-Fi",
                    assetName: "RadioFaeFiLittleSideQuest",
                    durationSeconds: 232,
                    moodTags: ["bright", "playful", "curious", "adventure"]
                )
            ],
            interludeTitles: [
                "A pixie remixes a birdsong without asking the bird.",
                "Someone trades a perfect afternoon for one more loop."
            ],
            effects: [
                RadioStationEffect(pageType: .wonderCompass, boost: 8, reason: "Fae-Fi makes small adventures easier to notice."),
                RadioStationEffect(pageType: .souvenir, boost: 8, reason: "Bright loops help catch one true particular."),
                RadioStationEffect(pageType: .festival, boost: 6, reason: "The station is always a little in a feasting mood.")
            ],
            // DJ'd by Penny Blackletter. Drop matching audio (any of m4a/mp3/wav)
            // into the RadioAudio bundle folder or Documents/RadioPacks; until
            // then the captions play as on-screen breaks. See
            // docs/RadioDJBanters.md for the full scripts.
            banters: [
                RadioBanter(
                    id: "faefi-id-01", category: .stationID,
                    assetName: "DJ_faefi_id_01",
                    caption: "You've reached Fae-Fi. Eighty-eight point three on the Academy band. I keep the records here. Today's record is: the pixies are fine, the pixies are too fine, please send help. Anyway. Music.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "faefi-id-02", category: .stationID,
                    assetName: "DJ_faefi_id_02",
                    caption: "This is Penny Blackletter, and against my professional judgment, Fae-Fi (eighty-eight three) sun-dappled beats from faeries who have plainly had too much nectar. I'm taking notes. For The Bleed. It's mostly exclamation points.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "faefi-id-03", category: .stationID,
                    assetName: "DJ_faefi_id_03",
                    caption: "Fae-Fi, eighty-eight point three. One honest detail can save a day. Today's, filed for the record: the light came back. Here's a song about it.",
                    conditions: nil, weight: nil
                ),
                // Song-bound transitions. An OUTRO plays right after its song;
                // an INTRO plays right before its song. Record the audio to the
                // matching assetName and it slots into the correct seam.
                RadioBanter(
                    id: "faefi-outro-mossyfootsteps", category: .transition,
                    assetName: "DJ_faefi_transition_mossyfootsteps_outro",
                    caption: "That was \"Mossy Footsteps.\" I checked: there was no one there. There is never anyone there. I've started a folder.",
                    conditions: nil, weight: nil,
                    trackID: "fae-fi-mossy-footsteps", placement: .outro
                ),
                RadioBanter(
                    id: "faefi-intro-folktronica", category: .transition,
                    assetName: "DJ_faefi_transition_folktronica_intro",
                    caption: "Coming up: \"Folktronica.\" A bird wrote the hook. The bird has filed a complaint. I've filed the complaint. We're all very busy here.",
                    conditions: nil, weight: nil,
                    trackID: "fae-fi-folktronica", placement: .intro
                ),
                RadioBanter(
                    id: "faefi-outro-mossygroove", category: .transition,
                    assetName: "DJ_faefi_transition_mossygroove_outro",
                    caption: "You just heard \"Mossy Groove.\" A patch of clover is dancing and will not stop, and I've, regrettably, transcribed all of it.",
                    conditions: nil, weight: nil,
                    trackID: "fae-fi-mossy-groove", placement: .outro
                ),
                RadioBanter(
                    id: "faefi-sponsor-thistledown", category: .sponsor,
                    assetName: "DJ_faefi_sponsor_01",
                    caption: "Fae-Fi runs on dandelion synths and Thistledown & Co., purveyors of pocket-sized weather. Caught in the grey? A Thistledown sunbeam fits in any coat. That part, I checked. It's true.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "faefi-sponsor-cloverhoney", category: .sponsor,
                    assetName: "DJ_faefi_sponsor_02",
                    caption: "Today's brightness is brought to you by the Clover Honey Collective. Their slogan arrived far too polished, so I rewrote it: the afternoon's only as warm as you bothered to taste. Ask at the Goblin Market for the jar that hums. It does hum. I've the recording.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dawn", "day"]), weight: nil
                ),
                RadioBanter(
                    id: "faefi-gossip-tuesday", category: .gossip,
                    assetName: "DJ_faefi_gossip_01",
                    caption: "You get this before the edition goes to press: somebody in your year traded a perfectly good Tuesday for one more loop of this exact song. Filed under \"evidence the music is working.\" Flawless decision. No notes.",
                    conditions: RadioBanter.Conditions(weekdays: [3]), weight: nil
                ),
                RadioBanter(
                    id: "faefi-gossip-window", category: .gossip,
                    assetName: "DJ_faefi_gossip_02",
                    caption: "From my desk at The Bleed: the Wonder Compass has pointed at the same window all week. I don't print speculation. But if it's your window… that's not speculation. That's a fact you've been avoiding. Go see.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "faefi-news-grey", category: .news,
                    assetName: "DJ_faefi_news_01",
                    caption: "Filed this morning, off Today's Sky: the grey lost three feet of ground. Cause (and I checked twice) somebody noticed one true particular and wrote it down. That's the whole arithmetic of this place. Here's a song.",
                    conditions: RadioBanter.Conditions(maxGrey: 60),
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-news-festival", category: .news,
                    assetName: "DJ_faefi_news_02",
                    caption: "Festival weather incoming; the Academy's in a feasting mood. I'll be the one in the corner, cataloguing joy as it happens, which is, I'm told, not the point of joy. Bring a souvenir. Catch one real thing. Don't tell the grey where you keep it.",
                    conditions: RadioBanter.Conditions(festivalOnly: true),
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-pages-souvenir-cluster", category: .gossip,
                    assetName: "DJ_faefi_pages_souvenir_01",
                    caption: "Production note from Fae-Fi: the receiver is picking up a run of souvenirs. Tiny true things, properly filed. Penny Blackletter approves this extremely irresponsible form of journalism.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.souvenir],
                        minRecentPagesOfType: 2
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "faefi-pages-wonder-morning", category: .news,
                    assetName: "DJ_faefi_pages_wonder_morning_01",
                    caption: "Morning bulletin: the Wonder Compass is bright enough to annoy the furniture. If you kept one of its pages, congratulations. The day now has a suspiciously useful hinge.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dawn", "day"],
                        pageTypes: [.wonderCompass],
                        minRecentPagesOfType: 1
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "faefi-weather-bright", category: .news,
                    assetName: "DJ_faefi_weather_bright_01",
                    caption: "Weather desk says bright. My desk says suspiciously bright. Either way, Fae-Fi recommends catching one real detail before the afternoon spends it all.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dawn", "day"],
                        weatherTags: ["bright"]
                    ),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-pages-souvenir-collector", category: .gossip,
                    assetName: "DJ_faefi_pages_souvenir_02",
                    caption: "Three souvenirs in a week. I'm not saying you're building a case file, but the evidence is starting to look deliberate.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.souvenir],
                        minRecentPagesOfType: 3
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "faefi-weather-bright-morning", category: .news,
                    assetName: "DJ_faefi_weather_bright_morning_02",
                    caption: "Filed under obvious: the sun is out, the band is clean, and somewhere a dandelion synth just got ideas.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dawn", "day"],
                        weatherTags: ["bright"]
                    ),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-source-wonder-compass-morning", category: .news,
                    assetName: "DJ_faefi_source_wonder_compass_02",
                    caption: "Heavy Wonder Compass traffic this morning. Somebody's been practicing the looking. Let it go to your feet, not your head.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dawn", "day"],
                        sourceIDs: ["wonder-compass"]
                    ),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-pages-kept-today-busy", category: .news,
                    assetName: "DJ_faefi_pages_kept_today_busy_01",
                    caption: "Four pages kept before lunch. At this rate I'm going to need a bigger drawer. Slow down, or don't. I'll keep filing.",
                    conditions: RadioBanter.Conditions(minKeptToday: 4),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-festival-mandatory-brightness", category: .stationID,
                    assetName: "DJ_faefi_festival_window_01",
                    caption: "The almanac says it's a festival, and it's rarely wrong, which is annoying. Brightness is mandatory. Resistance will be noted.",
                    conditions: RadioBanter.Conditions(festivalOnly: true),
                    weight: 5
                ),
                RadioBanter(
                    id: "faefi-pages-body-fuel-care", category: .gossip,
                    assetName: "DJ_faefi_pages_body_fuel_care_01",
                    caption: "A couple of body and fuel pages in the recent file. Unglamorous. Also the truest things you've logged all week. Drink some water.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.body, .fuel],
                        minRecentPagesOfType: 2
                    ),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-listening-streak-loyal", category: .stationID,
                    assetName: "DJ_faefi_listening_streak_01",
                    caption: "Several days you've come back to this frequency. People call it habit. I file it under loyalty. The bright stuff remembers who showed up.",
                    conditions: RadioBanter.Conditions(minListeningDays: 4),
                    weight: 4
                ),
                RadioBanter(
                    id: "faefi-pages-illuminated-photo", category: .gossip,
                    assetName: "DJ_faefi_pages_illuminated_photo_01",
                    caption: "Someone's been gilding their own photographs. Gold leaf around an ordinary Tuesday. That's the whole trick. That's the entire grimoire.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.illuminatedPhoto],
                        minRecentPagesOfType: 1
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "faefi-class-glint", category: .news,
                    assetName: "DJ_faefi_class_glint_01",
                    caption: "Field note from Wing Four (the Glint Hall. Professor Boggle held up three ordinary objects under a lamp and asked which one changed the instant you described it exactly. That's the whole of Notice) the North direction. The Rut turns the world to wallpaper, and one specific, odd detail rips it down. I've filed it under \"doctrine disguised as a pun.\" Attend if you can. Bring something dull to look at.",
                    conditions: RadioBanter.Conditions(pageTypes: [.academyClass], minRecentPagesOfType: 1),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-club-marginalia", category: .gossip,
                    assetName: "DJ_faefi_club_marginalia_01",
                    caption: "The Marginalia Guild meets in the Corridor of Whispered Secrets, and I'll admit it's the one club I'd join twice. You annotate a book together and leave notes for whoever opens it next: sometimes fifty years next. The best conversation I ever had was with a stranger who read the same volume in 1974 and wrote one true thing in the margin. So leave a note. Someone not yet born is going to need it.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-talisman-wind-cipher", category: .news,
                    assetName: "DJ_faefi_talisman_wind_cipher_01",
                    caption: "Records request came back on the Wind Cipher: the Riddlewind talisman, which is, regrettably, my own Chapter's. It rearranges itself the moment two people look at it together, and it goes restless when it's left alone. Its whole belief is four words: life is a story we write together. Sentimental. Also, infuriatingly, true. I checked. Twice.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-cast-soren", category: .gossip,
                    assetName: "DJ_faefi_cast_soren_01",
                    caption: "Soren Ng left another clue in the stacks: a diagram, no signature, naturally, somewhere only patient people look. He trusts a map more than a declaration, and he leaves it unfinished on purpose so you become part of it. A map is an invitation, he says. Not an answer. I'd file a complaint about the lack of labels, but I suspect that's the point. Go find it.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-cast-wispwood", category: .gossip,
                    assetName: "DJ_faefi_cast_wispwood_01",
                    caption: "Sighting from the Spark Annex: Professor Wispwood apologized to a chipped mug before enchanting it. Out loud. Listed its visible facts first, then let it answer. Basic Enchantments, they call it. Everything Speaks, Everything's Poetry. The doctrine is just courtesy: ordinary matter answers when your attention turns polite. Try it on something you've stopped seeing. Mind the sparks in her sleeves.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-cast-gwendolyn", category: .news,
                    assetName: "DJ_faefi_cast_gwendolyn_01",
                    caption: "Gwendolyn Mythwright filed another impossible animal this morning, stamped like an overdue library form. She writes letters to fog. The fog, I'm told, has not yet replied. But she believes the improbable gets kinder the moment it's written down: that evidence makes wonder less lonely. If you kept a letter recently, she'd like a copy. For the archive. Obviously.",
                    conditions: RadioBanter.Conditions(pageTypes: [.letter], minRecentPagesOfType: 1),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-lore-compass-run", category: .news,
                    assetName: "DJ_faefi_lore_compass_run_01",
                    caption: "For the new readers, filed plainly: a Compass Run is four directions and one sentence. Notice to the North, Embark to the East, Sense to the South, Write to the West, and Rest at the Center, which isn't a direction at all but the ground the other four stand on. You walk one small adventure, then bind a single true souvenir line at the end. That's it. That's the magic. Embarrassingly repeatable.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-tip-belief", category: .news,
                    assetName: "DJ_faefi_tip_belief_01",
                    caption: "Grey's up at the edges this morning. Routine's been chewing on the unnoticed hours again. Here's the only counter-spell that's ever worked, and yes, I audited it: notice one true particular and write it down. Belief planted, grey pushed back. One detail. That's the whole arithmetic of this place. Plant one before lunch and prove me right. I do enjoy being right.",
                    conditions: RadioBanter.Conditions(minGrey: 30),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-club-compass-society", category: .gossip,
                    assetName: "DJ_faefi_club_compass_society_01",
                    caption: "Word from the Secret Garden of Prose: the Compass Society met again, Zara Finch holding it together by sheer attention, as ever. They read their one-sentence souvenirs aloud, and no one mocks a sentence in that room. Apparently saying it out loud makes it more real. I resisted the theory on principle. Then I tested it. Reader: it's real. If you've kept a souvenir, consider that your invitation.",
                    conditions: RadioBanter.Conditions(pageTypes: [.souvenir], minRecentPagesOfType: 1),
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-network-band", category: .network,
                    assetName: "DJ_faefi_network_band_01",
                    caption: "For the record, the whole dial, filed in order: eighty-eight three, me, against my will. Ninety point nine, Euphony at Mothlight. One-oh-three seven, Wicker on Thornwave. And if you can hear Villanelle's Bindery at ninety-nine three, or Melisande's Market at one-oh-five one, you've gone properly nocturnal. Spin the dial. Somebody's playing your weather.",
                    conditions: nil,
                    weight: 2
                ),
                // Unscheduled Penny breaks imported from the July 7 ElevenLabs
                // batch. They are deliberately ungated so they can run anywhere
                // in Fae-Fi's normal DJ cadence.
                RadioBanter(
                    id: "faefi-penny-banter-01", category: .stationID,
                    assetName: "DJ_faefi_penny_banter_01",
                    caption: "You're back on Fae-Fi, frequency nine and three-quarters-ish, where we keep the static warm and the sentences warmer. Today's spell is called specific is terrific. A vague sentence is a locked door. I had a good coffee. Locked. The coffee was hot, still locked, but now we can hear someone breathing inside. The coffee tasted smoky and the mug warmed both my hands like it was trying to apologize for Monday. Open. Specific details are how memory knows where to live. Your brain is very rude. It throws away anything labeled nice, fun, or pretty unless you pin it down by the sleeve and say, No. This one. Not just bird. Bluejay. Not just dinner. Garlic hitting hot oil. Not just walk. The puddle shaped like a sleeping cat. So tonight, take one boring sentence and make it less boring. I went outside. Fine. Useful. A pebble. Now give it a jewel. I went outside and the cold air bit my cheeks awake. There, now it has teeth. Penny's rule, if your sentence could belong to anyone, sharpen it until it belongs to you.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-02", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_02",
                    caption: "Hey there, little paper ghosts! Penny Blackletter here, broadcasting from the ink-stained booth at Fae-Fi, where the kettle is haunted, the moon is underlining things, and every sentence is a tiny door. Tonight's lesson. You do not need to journal. There. Did your shoulders drop? Good. We are not filling three pages before breakfast. We are not buying a leather notebook and immediately fearing it. We are not becoming a writer in the alarming hat and candle sense. We are stealing. One sentence. That's all. Not today was nice. That's fog. That's soup without salt. That will vanish by Thursday. Try this instead. The blue jay looked like a piece of hard candy against the grey sky. See? Now the moment has a hook. The future you can hang a coat on it. Your assignment should you accept the quill. Before you sleep, write one sentence from today with a color, a sound, a smell, or a texture in it. One sentence, steal it before time eats it.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-03", category: .news,
                    assetName: "DJ_faefi_penny_banter_03",
                    caption: "Hello, inklings! Penny Blackletter here, teaching dangerous sentence magic between songs. Tonight's trick, Cross the Wires. Your senses are not school children. They do not have to stay in their own little lines. A sound can have a color. A smell can have a temperature. A taste can have a shape. The rain smelled fresh is perfectly legal. But legal is not always alive. Try the rain smelled green and silver. Now the caveman in your brain stops filing and starts looking. The fire was warm. Fine. The fire sounded orange. Better. Stranger. Stickier. The soup smelled loud. Ridiculous? Absolutely. Memorable? Also absolutely. When you cross two senses, you create a tiny spark. The brain pauses, confused, and in that pause, the moment gets branded deeper. So here's your practice. Take one plain sentence. The room was quiet. Now cross the wires. The room was so quiet it felt soft. There you are. That's not a room anymore. That's a place your future self can enter.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-04", category: .network,
                    assetName: "DJ_faefi_penny_banter_04",
                    caption: "This is Penny Blackletter on Fae-Fi, broadcasting from beneath the old library, where the lamps gossip and the commas keep multiplying. Today we take you out of the center of the sentence. Most beginners write like this, I saw the moon, I found a stone, I sat on a bench. Perfectly fine, also slightly dead. No offense to your bench. Now give the world the verb. The moon followed me home. The stone waited in the river until my hand finally arrived. The bench caught me like it had been saving that patch of shade all afternoon. Hear the difference? In the first version, the world is scenery. In the second, the world has opinions. This is how you write a sentence that feels enchanted without lying. You're not saying the bench literally has a secret life. You're saying, I was awake enough to feel a relationship. Try it now. Plain sentence. I drink tea. World with a verb sentence. The tea climbed into my chest and lit one small lamp. That's the spell. Give the world the pen. Let it write back.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-05", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_05",
                    caption: "Welcome back to Fae-Fi sentence thieves. Penny Blackletter here with the alchemists formula. Ready? Cross a sense. Give the world the verb. That's it. Two ingredients. Tiny cauldron. Plain sentence. The old book smelled nice. Cross a sense. The old book smelled golden. Give the world the verb. The old book breathed gold dust when I opened it. Now we have a sentence with lungs. Plain sentence. The traffic was bad. Cross a sense. The traffic felt gray. Give the world the verb. The traffic pressed its fat gray thumb against the windshield, but the radio slipped one bright song through the crack. Now that commute isn't deleted. It survived. You're not trying to be fancy. You're trying to be findable. A good souvenir sentence is a little trail of breadcrumbs back to your own life. So tonight's spellwork. Take one thing from today. A cup. A cloud. A receipt. A cat's paw. A weird smell in the hallway. Cross one wire. Give one object a verb. Do not explain it. Don't defend it. Just let it glow in the jar.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-06", category: .news,
                    assetName: "DJ_faefi_penny_banter_06",
                    caption: "Did you hear that? The tiny goblin in your pocket wants you to post the moment before you've lived it. Penny Blackletter here, declaring a gentle but ironclad law of Fae-Fi, the 24-hour embargo. You may take the photo, you may write the sentence, you may grin privately like someone with a secret acorn, but you may not post it for 24 hours. Why? Because the second you start wondering how the moment will look to other people, you stop being inside it. You leave the tavern and start designing the tavern poster. Experience first. Broadcast later. Let the memory cure like wet concrete. Make it yours before you make it public. Carry it around for one day like a warm coin in your pocket. No likes, no comments, no little hearts turning your private wonder into a public performance. Tomorrow, if you still want to share it, share it. But tonight, write the line. Close the app. Stay enchanted.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-07", category: .stationID,
                    assetName: "DJ_faefi_penny_banter_07",
                    caption: "This is Fae-Fi for the tired ones. The ones listening from kitchens, parked cars, laundry rooms, and beds they meant to leave 20 minutes ago. Penny Blackletter here with a note from your future self. Make the jar. Or the notes folder. Or the text thread. Or the receipt box. The vessel doesn't matter. The saving does. Because someday the gray will come back. It does that. It knocks like it pays rent. And on that day, your brain will say, nothing good ever happens. This is when you open the jar. You read, the garlic hit the oil and the whole kitchen smelled like someone loved me. You read the garbage truck rumbled past like a dragon clearing its throat. You read a kid in a blue tutu danced in the cereal aisle like the store was Broadway. And suddenly the gray has a problem. Evidence. Your own handwriting. Your own life. Proof that color has happened here before and can happen here again. A souvenir is not just a memory, it's a lantern you build on a better day for the self who has to walk home in the dark.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-08", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_08",
                    caption: "Penny Blackletter here, live from Fae-Fi, where we're currently rescuing dinner conversations from the swamp of FINE. You know the loop. How was your day? Fine. What did you do? Nothing. And there it is. Two humans, full of storms and jokes and tiny miracles, exchanging weather reports from behind glass. A one-sentence souvenir breaks the glass. Instead of, fine, try. I saw a dog refuse to cross a puddle with the dignity of a disappointed prince. Now there's a door the other person can enter. They can laugh. They can ask what kind of dog. They can tell you about the squirrel they saw losing an argument with a trash can. This is how connection begins again. Not with a grand confession. not with perfect vulnerability, with one specific picture handed across the table. So here's tonight's social spell. Bring one sentence to someone you love, not advice, not a report, a moment. Offer it like a match. See what lights.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-09", category: .news,
                    assetName: "DJ_faefi_penny_banter_09",
                    caption: "A reminder from your local ink witch. Your first sentence is allowed to be ugly. In fact, it probably should be. First drafts are field mice, nervous, tiny, darting under furniture. Let them be mice. Write, the bird was pretty. Good, you caught the mouse. Now look again. What kind of pretty? Blue? sharp, ridiculous, too bright for the weather. Try, the bird was so blue it looked illegal. There, now the mouse has a little hat. Don't demand poetry from the first sentence. Ask it questions. What color was it? What did it sound like? What did it remind me of? What did the world do? The sentence will answer if you don't scare it. Catch the mouse first. Give it a hat second.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-10", category: .network,
                    assetName: "DJ_faefi_penny_banter_10",
                    caption: "This is Penny Blackletter, Spinning. Today's lesson is simple. Time is a dragon. It eats Mondays. It eats weekends. It eats the smell of your coffee, the look on your partner's face, the exact joke that made you laugh until your stomach hurt. It's not evil. It's only hungry. But you have a knife. One sentence. That's the blade. When you write, the orange street light turned the rain into falling pennies. You cut that moment free. When you write, Amanda laughed so hard she had to hold the table. You pull that laugh from the dragon's teeth. When you write, the cat's paw rested on my wrist like a tiny warm question. You rescue the ordinary before it becomes invisible. This is not homework. This is a heist. So sharpen your little sentence. Slip it into your pocket. Walk away whistling. The dragon can have plenty. But not this. Not this one.",
                    conditions: nil,
                    weight: 3
                ),
                // Unscheduled Penny breaks imported from the July 11
                // ElevenLabs batch. These are ordinary, ungated Fae-Fi
                // breaks and join the same random rotation as the prior set.
                RadioBanter(
                    id: "faefi-penny-banter-11", category: .stationID,
                    assetName: "DJ_faefi_penny_banter_11",
                    caption: "Penny Blackletter here, Fae-Fi 88.3. This is your reminder that the nearest miracle probably isn't far away. It may be a mug. It may be a sock. It may be a house plant surviving under, frankly, suspicious management. Look at one ordinary thing near you and ask. I wonder how long it's been helping me. There, that's it. The book accepts tiny evidence.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-12", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_12",
                    caption: "Tiny mission. Find three things that are the same color, not matching. Matching is for curtains and cowards, just related. Three blues, three yellows, three greens pretending not to know each other. When you find them, say, ah, a committee. Now you've discovered a color conspiracy. Please report findings to your nearest window, notebook, or willing spoon.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-13", category: .news,
                    assetName: "DJ_faefi_penny_banter_13",
                    caption: "Some, I wonder, questions are too large before breakfast. I wonder what I'm doing with my life. Absolutely not, denied. Return later with snacks. Try smaller. I wonder what sound the room is making under the music. I wonder what the light is touching first. I wonder which object near me has the best shadow. Small questions are not lesser magic. They’re magic that fits through the door.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-14", category: .network,
                    assetName: "DJ_faefi_penny_banter_14",
                    caption: "Attention listener one object near you has gone unthanked for too long could be your chair could be your shoes could be the charger currently keeping civilization from collapse choose one look at it for two seconds and say silently or aloud good work little accomplice there you've improved labor relations with the material world, Fae-Fi approves.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-15", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_15",
                    caption: "Field assignment, find the weirdest texture within arm's reach, not the prettiest, the weirdest, ribbed cardboard, sweater fuzz, crumbly napkin edge, the mysterious rubber button on the remote, touch it like you are meeting a tiny animal, then write one sentence, it felt like, That's all. Wonder enters through the fingertips more often than people admit.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-16", category: .news,
                    assetName: "DJ_faefi_penny_banter_16",
                    caption: "If you have a window nearby, congratulations, you own a live painting that changes without asking permission. Look through it and ask. I wonder what moved while I wasn't watching. A branch? A cloud? A shadow? A neighbor's curtain? The world is constantly editing itself. You're allowed to catch one revision.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-17", category: .stationID,
                    assetName: "DJ_faefi_penny_banter_17",
                    caption: "If you have a window nearby, congratulations, you own a live painting that changes without asking permission. Look through it and ask. I wonder what moved while I wasn't watching. A branch? A cloud? A shadow? A neighbor's curtain? The world is constantly editing itself. You're allowed to catch one revision.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-18", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_18",
                    caption: "Penny Blackletter with a sanctioned pocket inspection. Check one pocket, bag, drawer, or couch crack. Find the most boring thing there. Receipt, coin, wrapper, hair tie, mystery screw. Now ask, what tiny journey brought you here? That receipt used to be a tree. Then it was a transaction. then evidence, then trash, then a fossil. Respect the paperwork.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-19", category: .news,
                    assetName: "DJ_faefi_penny_banter_19",
                    caption: "Listen underneath the music for three seconds. What did you hear? Fridge hum? Traffic hiss? A vent pretending to be the ocean? Your own sleeve moving. Excellent. The room was broadcasting the whole time. Fae-Fi was merely interrupting.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-20", category: .network,
                    assetName: "DJ_faefi_penny_banter_20",
                    caption: "One sentence. Three seconds of attention. That's the deal. Look at something ordinary and finish this. I never noticed. I never noticed the mug has a chip shaped like Maine. I never noticed the floor creaks after I stop moving. I never noticed the lamp makes my hand look golden. There. A souvenir. No gift shop required.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-21", category: .gossip,
                    assetName: "DJ_faefi_penny_banter_21",
                    caption: "New mission. Pretend you're a friendly spy sent to prove this room is secretly alive. Gather three clues. A blinking light. A leaning stack of books. A plant reaching for the window like it has somewhere to be. Don't solve the case. Just collect evidence. Wonder loves an unfinished investigation.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-penny-banter-22", category: .news,
                    assetName: "DJ_faefi_penny_banter_22",
                    caption: "Declare a festival for one small thing, the festival of clean socks, the festival of finding the pen, the festival of water tasting better than expected, duration, 12 seconds, required ritual, notice the thing, optional ritual, nod respectfully. Not every festival needs tents, Some only need permission.",
                    conditions: nil, weight: 3
                ),
                RadioBanter(
                    id: "faefi-psa-timetable", category: .news,
                    assetName: "DJ_faefi_psa_timetable_01",
                    caption: "Public notice from the records desk, since someone has to keep it straight. The Academy runs on bells: morning classes at nine, afternoon classes at one, and clubs gather at seven, lamps up. Five days of classes, a Saturday field run, and a Sunday that opens in another book entirely. It's all chalked on the board by the Inkworks. I keep the master copy. Naturally.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-curriculum", category: .news,
                    assetName: "DJ_faefi_psa_curriculum_01",
                    caption: "For new readers wondering what's actually taught here: the whole curriculum is one compass. North is Notice (Boggle's Art of the Glint, finding the one odd detail. East is Embark) Momort's Wayfinding, crossing a small threshold on purpose. South is Sense (Euphony's Synesthetic Resonance, reading a room through the body. West is Write) Villanelle's Ink-Binding, one true sentence that keeps. And the Center is Rest. Stonebrook's Quiet Hours. Not a direction. The ground the other four stand on. Filed, cross-referenced, and only mildly poetic.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-week-grid", category: .news,
                    assetName: "DJ_faefi_psa_week_grid_01",
                    caption: "The week, for the record, as briefly as I can manage. Mondays: the Glint, then Ink-Binding. Tuesdays: Wayfinding, then Resonance. Wednesdays: the Glint again, then Quiet Hours. Thursdays: Wayfinding, then Ink-Binding. Fridays: Resonance, then Basic Enchantments. Saturdays we run the full Compass in the field. Sundays open in the Vault of Doors, with Book Jumping. Clubs after dark. Don't make me repeat it. I'll only be more accurate.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-clubs", category: .news,
                    assetName: "DJ_faefi_psa_clubs_01",
                    caption: "Evening notice: the clubs are gathering: seven bells, lamps up. The Compass Society reads souvenirs aloud in the Secret Garden, where no one mocks a sentence. The Marginalia Guild annotates in the Corridor of Whispered Secrets, leaving notes for readers fifty years out. The Inkwright Society writes, shares, and burns it. And the Book Jumpers argue about what counts as a door. Find the room that fits your week. Tell them the records desk sent you.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-bleed-editions", category: .news,
                    assetName: "DJ_faefi_psa_bleed_editions_01",
                    caption: "Reminder from your editor, which is me: The Bleed runs two editions. The Morning paper lands before one bell (weather, the day's hinges, what the Book noticed overnight, and a column off one of your own shelves. The Evening edition sets after four) tomorrow's shape, tonight's margins, a fresh column. The quiet afternoon between them belongs to you. That part's intentional. Read both. There may be a quiz. There won't be. But there could be.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-office-hours", category: .news,
                    assetName: "DJ_faefi_psa_office_hours_01",
                    caption: "A notice I file gladly: the support faculty keep their doors open. Dr. Inkrest holds office hours for difficult pages (no appointment, just a chair, a lamp, and the time to name a hard thing slowly. Dr. Vellum takes the body's evidence) fuel, rest, recovery, and turns it into one small experiment with no shame attached. Neither will rush you. It's almost unnerving. If the day's gone heavy, that's what the doors are for.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-todays-sky", category: .news,
                    assetName: "DJ_faefi_psa_todays_sky_01",
                    caption: "Daily service note: Today's Sky posts each morning: the moon's phase and sign, the weather drawing in, and the nearest thing the heavens are up to. It's the one forecast that reads the inner weather as much as the outer. I check it before I file anything. The sky, annoyingly, is usually right.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-festivals-wheel", category: .news,
                    assetName: "DJ_faefi_psa_festivals_wheel_01",
                    caption: "Since readers keep asking what we celebrate: the Academy keeps the eight feasts of the Wheel. Imbolc, the First Stir, when the dark first turns. Ostara and Mabon, the two Rebalancings at the equinoxes. Beltane's Greenfire and Litha's Longest Day in the bright half. Lughnasadh, the First Harvest. And in the dark half. Samhain, the Thinning, and Yule, the Darkest Class, taught by candlelight. Eight feasts, one turning year. I keep the calendar. The calendar, for once, keeps itself.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "faefi-psa-moons-showers", category: .news,
                    assetName: "DJ_faefi_psa_moons_showers_01",
                    caption: "Also on the calendar, for the record: the moons and the falling stars. Every Full Moon is a Luminous Gathering: classes cancelled after sunset, everyone out reading by moonlight. Every New Moon, the Quiet Hours: candles only, the words holding their breath. And twice a year the ceiling goes clear for the meteors: the Perseids in August, the Falling Letters; the Geminids in December, the Winter Stars, when hot chocolate turns up in your hands unasked. I haven't determined who delivers it. The investigation remains open.",
                    conditions: nil,
                    weight: nil
                )
            ]
        ),
        RadioStation(
            id: "mothlight-beats",
            title: "Mothlight Beats",
            frequency: 90.9,
            subtitle: "Dusk-soft loops for the ache of lovely things ending, lit by wings against the lamp.",
            hostEntityID: "professor-eleanor-euphony",
            packID: nil,
            unlockRule: "core",
            moodTags: ["fae", "lo-fi", "wistful", "bittersweet", "memory", "dusk"],
            signalLine: "The static flutters at the glass like it remembers being a summer you lost.",
            tracks: [
                RadioTrack(
                    id: "mothlight-the-page-came-through",
                    title: "The Page Came Through",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightThePageCameThrough",
                    durationSeconds: 245,
                    moodTags: ["wistful", "memory"]
                ),
                RadioTrack(
                    id: "mothlight-fae-dust",
                    title: "Fae Dust",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightFaeDust",
                    durationSeconds: 93,
                    moodTags: ["wistful", "dusk"]
                ),
                RadioTrack(
                    id: "mothlight-lost-candy",
                    title: "Lost Candy",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightLostCandy",
                    durationSeconds: 102,
                    moodTags: ["wistful", "memory", "sweet"]
                ),
                RadioTrack(
                    id: "mothlight-in-the-story",
                    title: "In the Story",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightInTheStory",
                    durationSeconds: 136,
                    moodTags: ["wistful", "memory", "story"]
                ),
                RadioTrack(
                    id: "mothlight-noticing-text-flowers",
                    title: "Noticing Text Flowers",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightNoticingTextFlowers",
                    durationSeconds: 132,
                    moodTags: ["wistful", "memory", "text"]
                ),
                RadioTrack(
                    id: "mothlight-tales-end",
                    title: "Tale's End",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightTalesEnd",
                    durationSeconds: 144,
                    moodTags: ["wistful", "memory", "ending"]
                ),
                RadioTrack(
                    id: "mothlight-book-jumping",
                    title: "Book Jumping",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightBookJumping",
                    durationSeconds: 130,
                    moodTags: ["wistful", "memory", "book"]
                ),
                RadioTrack(
                    id: "mothlight-porchlight-fading",
                    title: "Porchlight, Fading",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightPorchlightFading",
                    durationSeconds: 120,
                    moodTags: ["wistful", "memory"]
                ),
                RadioTrack(
                    id: "mothlight-afternoon-chapters",
                    title: "Afternoon Chapters",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightAfternoonChapters",
                    durationSeconds: 152,
                    moodTags: ["wistful", "memory"]
                ),
                RadioTrack(
                    id: "mothlight-astonishing",
                    title: "Astonishing",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightAstonishing",
                    durationSeconds: 352,
                    moodTags: ["wistful", "memory", "ordinary", "wonder"]
                ),
                RadioTrack(
                    id: "mothlight-the-longer-road",
                    title: "The Longer Road",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightTheLongerRoad",
                    durationSeconds: 234,
                    moodTags: ["wistful", "memory", "ordinary", "wonder"]
                ),
                RadioTrack(
                    id: "mothlight-steal-it-back",
                    title: "Steal It Back",
                    artist: "Mothlight Beats",
                    assetName: "RadioMothlightStealItBack",
                    durationSeconds: 325,
                    moodTags: ["wistful", "memory", "ordinary", "wonder"]
                )
            ],
            interludeTitles: [
                "A moth circles a light that went out an hour ago.",
                "Something hums the long way home."
            ],
            effects: [
                RadioStationEffect(pageType: .bookRemembered, boost: 10, reason: "Mothlight Beats coaxes old pages back into the light."),
                RadioStationEffect(pageType: .mood, boost: 7, reason: "The station listens for the bittersweet inner weather."),
                RadioStationEffect(pageType: .diary, boost: 6, reason: "Wistful loops draw the day's quieter pages out.")
            ],
            // DJ'd by Professor Eleanor Euphony. Drop matching audio into the
            // RadioAudio bundle folder; captions play until the files land.
            banters: [
                RadioBanter(
                    id: "mothlight-id-01", category: .stationID,
                    assetName: "DJ_mothlight_id_01",
                    caption: "…there. Now the room's in tune. This is Mothlight Beats, ninety point nine. Professor Euphony, holding the lamp for the ache of lovely things ending.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-id-02", category: .stationID,
                    assetName: "DJ_mothlight_id_02",
                    caption: "You're listening in the key of dusk. Mothlight, ninety point nine on the Academy band. I hear what you walked in carrying. We'll set it to music and it'll weigh less.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-id-03", category: .stationID,
                    assetName: "DJ_mothlight_id_03",
                    caption: "Mothlight Beats. The static remembers being a summer you lost: listen, it's a minor seventh. Stay in it with me a while.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-outro-thepagecamethrough", category: .transition,
                    assetName: "DJ_mothlight_transition_thepagecamethrough_outro",
                    caption: "That was \"The Page Came Through\"… they always do, in the end. The ones you thought were gone. Here's something to let settle on you.",
                    conditions: nil, weight: nil,
                    trackID: "mothlight-the-page-came-through", placement: .outro
                ),
                RadioBanter(
                    id: "mothlight-outro-faedust", category: .transition,
                    assetName: "DJ_mothlight_transition_faedust_outro",
                    caption: "\"Fae Dust,\" just then: yes, that itch behind your eyes is on purpose. Breathe. Mothlight has you.",
                    conditions: nil, weight: nil,
                    trackID: "mothlight-fae-dust", placement: .outro
                ),
                RadioBanter(
                    id: "mothlight-sponsor-porchlightmoth", category: .sponsor,
                    assetName: "DJ_mothlight_sponsor_01",
                    caption: "Mothlight glows by the grace of Porchlight & Moth, keepers of the lamp left on: for everyone you're still waiting up for. Find them at dusk, where the diary opens. Their bell rings in B-flat. I checked. Of course I checked.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-sponsor-theremembering", category: .sponsor,
                    assetName: "DJ_mothlight_sponsor_02",
                    caption: "Tonight's hush is held by The Remembering, a small shop in the Book Remembered. Bring them a page you thought you'd lost. They'll coax it back into the light: no charge. They simply like to hear it ring again.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-gossip-innerweather", category: .gossip,
                    assetName: "DJ_mothlight_gossip_01",
                    caption: "Penny's edition posted early tonight. She files it dry, so let me sing it: somebody's inner weather finally broke into rain. And where you come from, that's not a storm. That's how the garden gets watered. If it's you: it's allowed. It resolves.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-gossip-inkrestlamp", category: .gossip,
                    assetName: "DJ_mothlight_gossip_02",
                    caption: "A note carried in on the dusk: Dr. Inkrest left her office lamp on past hours again. If the day sat heavy as a low note, her door is the kind that opens. No appointment. Just weather, and a chair, and a lamp.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "mothlight-pages-memory-cluster", category: .gossip,
                    assetName: "DJ_mothlight_pages_memory_01",
                    caption: "I'm hearing several old pages close together. Not a haunting. A harmony. The Book remembers in chords when you give it enough notes.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.bookRemembered, .diary, .mood],
                        minRecentPagesOfType: 3
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "mothlight-pages-last-mood-night", category: .gossip,
                    assetName: "DJ_mothlight_pages_mood_night_01",
                    caption: "The last page you kept had weather inside it. That's not weakness. That's instrumentation. Stay with the note until it tells you where it resolves.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        lastKeptPageTypes: [.mood, .diary]
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-weather-rain", category: .news,
                    assetName: "DJ_mothlight_weather_rain_01",
                    caption: "Rain on the signal tonight. The roof is playing percussion, the lamp is keeping time, and every page you kept has softer edges.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        weatherTags: ["rain", "storm"]
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-pages-kept-today", category: .news,
                    assetName: "DJ_mothlight_pages_kept_today_01",
                    caption: "You've kept enough pages today for me to start humming under my breath. That's usually when the quiet ones come back. Leave the lamp on.",
                    conditions: RadioBanter.Conditions(minKeptToday: 4),
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-weather-rain-dusk", category: .news,
                    assetName: "DJ_mothlight_weather_rain_dusk_02",
                    caption: "Rain at dusk has a key signature. Minor, but a warm minor: the kind that holds you instead of dropping you. Let it play a while.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        weatherTags: ["rain"]
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-pages-memory-chord", category: .gossip,
                    assetName: "DJ_mothlight_pages_memory_cluster_02",
                    caption: "Old pages resonating together: three of them, the same note from different rooms. Not nostalgia. A chord your year is trying to complete.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.bookRemembered, .diary, .mood],
                        minRecentPagesOfType: 3
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "mothlight-pages-last-mood-warm", category: .gossip,
                    assetName: "DJ_mothlight_pages_last_mood_night_02",
                    caption: "The last page you kept is still warm. The feeling in it isn't asking to be fixed. Some things only want to be heard out to their natural end.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        lastKeptPageTypes: [.mood, .diary]
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-weather-fog-listen", category: .news,
                    assetName: "DJ_mothlight_weather_fog_01",
                    caption: "Fog tonight. Every edge sanded down to a hum. Don't strain to see through it. Fog is the world asking you to listen instead.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        weatherTags: ["fog"]
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-pages-letter-duet", category: .gossip,
                    assetName: "DJ_mothlight_pages_letter_01",
                    caption: "Someone's been keeping letters. Affection arranged for strings. If one arrives tonight, read it slow. Correspondence is a duet across time.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.letter, .illustration],
                        minRecentPagesOfType: 2
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-pages-kept-today-hum", category: .news,
                    assetName: "DJ_mothlight_pages_kept_today_gentle_01",
                    caption: "You've kept a good handful of pages today. I'm beginning to hum: that low, contented frequency a thing makes when it's being tended.",
                    conditions: RadioBanter.Conditions(minKeptToday: 4),
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-grey-keep-the-lamp", category: .news,
                    assetName: "DJ_mothlight_grey_gentle_01",
                    caption: "There's a greyness pressing on the band tonight. I won't pretend it away. But I'll keep the lamp on and the songs warm, and we'll wait it out together.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        minGrey: 35,
                        maxGrey: 70
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "mothlight-class-resonance", category: .news,
                    assetName: "DJ_mothlight_class_resonance_01",
                    caption: "Come to the Resonance Chamber some afternoon. Wing Three, where I ring a single glass bell and dim one lamp, and the whole room changes color without a wall ever moving. That's Synesthetic Resonance. The South direction. Sense. We practice hearing a colour, then naming the real evidence underneath it. The senses are serious instruments, you know. Bring yours. They're already tuned: you've only stopped listening.",
                    conditions: RadioBanter.Conditions(pageTypes: [.academyClass], minRecentPagesOfType: 1),
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-class-quiet-hours", category: .gossip,
                    assetName: "DJ_mothlight_class_quiet_hours_01",
                    caption: "Professor Stonebrook turned the hourglass on its side again tonight and let the unmoving sand become the entire lesson. Quiet Hours. The Center. Rest is not absence: it's the nervous system sorting the day so that tomorrow can happen at all. A pause chosen before collapse chooses it for you. If you've been running on the last of the light... his door is open. So is mine. Stay inside this song a while first.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-talisman-tide-glass", category: .news,
                    assetName: "DJ_mothlight_talisman_tide_glass_01",
                    caption: "My own Chapter's talisman came up tonight: the Tide Glass. Salt-bright, unpredictable, Tidecrest through and through. Consult it and it shows you a different hour every time. It forgets your plans on purpose. The day is unfinished. This moment isn't. Let it bite the thread here.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-talisman-moss-clasp", category: .gossip,
                    assetName: "DJ_mothlight_talisman_moss_clasp_01",
                    caption: "They say the Moss Clasp (Mossbloom's quiet talisman) grows one new leaf whenever someone is truly listened to. Not spoken at. Listened to. It's older than its setting, and slow to act even when acting would be kind, because it trusts that the larger story is already being written. Someone, somewhere, is growing it a leaf right now, just by being heard. Be that for someone tonight.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-cast-inkrest", category: .gossip,
                    assetName: "DJ_mothlight_cast_inkrest_01",
                    caption: "Dr. Inkrest sets the chairs out before the feelings arrive: did you know that? She seats a hard page near a lamp before she asks it to speak a single word. A difficult feeling isn't a verdict in that office. It's a page. And a page can be named, and seated, and revised one hour at a time. If today sat heavy as a low note, her office hours just happen. No appointment. Just weather, a chair, and the lamp.",
                    conditions: RadioBanter.Conditions(pageTypes: [.inkrestOfficeHours, .mood, .diary], minRecentPagesOfType: 1),
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-cast-serenity", category: .gossip,
                    assetName: "DJ_mothlight_cast_serenity_01",
                    caption: "Serenity Brown swept through the Chamber today, left before the serious plan was finished, and somehow turned the detour into a rescue. She makes the loveliest chord in any room: the kind of laughter that changes its colour. Her whole creed is four words: joy is not a distraction. From magic, she means. From anything. If the day's gone solemn on you, she'd tell you to abandon the plan and go look at the sea. So would I.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-lore-book-remembered", category: .news,
                    assetName: "DJ_mothlight_lore_book_remembered_01",
                    caption: "The Book Remembered stirred tonight: an old page surfaced, one you were sure had gone quiet for good. That's how it works: give the Book enough notes and it begins to remember in chords. The quiet ones come back when the harmony is finally full enough to hold them. Don't reach for it. Just leave the lamp on and let it come the rest of the way. It always does, in the end.",
                    conditions: RadioBanter.Conditions(pageTypes: [.bookRemembered], minRecentPagesOfType: 1),
                    weight: 3
                ),
                // Unscheduled Euphony breaks imported from the July 7 ElevenLabs
                // batch. They are deliberately ungated so they can run anywhere
                // in Mothlight Beats' normal DJ cadence.
                RadioBanter(
                    id: "mothlight-euphony-banter-01", category: .stationID,
                    assetName: "DJ_mothlight_euphony_banter_01",
                    caption: "Here’s a sentence spell for tired people. Look at your coffee. Don't write what it is. Write what it feels like it's trying to remember. My coffee smelled like yesterday trying again. That's enough. A sentence does not have to be clever. It only has to leave a fingerprint.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-02", category: .gossip,
                    assetName: "DJ_mothlight_euphony_banter_02",
                    caption: "Hello, little lanterns. Professor Euphony here. Tiny lesson. Do not write. The lamp was yellow. Too obedient. Write. The lamp tasted like warm toast. That's synesthetic sentence writing. One sense borrows another sense's hat. Try it with the nearest light. What does it taste like? music to help your sentence writing.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-03", category: .news,
                    assetName: "DJ_mothlight_euphony_banter_03",
                    caption: "Today's assignment. Pick one ugly, useful thing near you. A chair, a charger, a receipt, a sock. Now give it one beautiful job. The chair held the room together like a quiet uncle. There, that's writing. Noticing plus surprise. Nothing more dramatic than that.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-04", category: .network,
                    assetName: "DJ_mothlight_euphony_banter_04",
                    caption: "Professor Euphony, with your minute of weather. Not outside weather, inside weather. Try this. My mood isn't sad. It's blue laundry left in the basket. See? More useful. Sad is a label. Blue laundry has weight. Blue laundry has a smell. Blue laundry can be picked up.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-05", category: .stationID,
                    assetName: "DJ_mothlight_euphony_banter_05",
                    caption: "If your phone is glowing at you right now, give it a sentence. Not a judgement, not a lecture, a sentence. The phone lit my hand like a tiny aquarium. Now you've noticed it, that's the beginning of freedom. Not the whole thing, just the beginning.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-06", category: .gossip,
                    assetName: "DJ_mothlight_euphony_banter_06",
                    caption: "Simple spell. Look at the sink. Write one sentence that makes it stranger than it was. The sink smelled like spoons and old rain. Good. The sink sounded tired of holding everyone's rinsed-off day. Also good. The kitchen is full of witnesses. Be polite. Take their statements.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-07", category: .news,
                    assetName: "DJ_mothlight_euphony_banter_07",
                    caption: "For grief, keep the sentence small. Don't try to explain the whole ocean. Name one cup of water. The empty chair was louder than the television. That's enough. A true sentence can be a candle. It doesn't have to be the sun. Back to the music, gently.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-08", category: .network,
                    assetName: "DJ_mothlight_euphony_banter_08",
                    caption: "A grocery store is an orchestra pretending to be errands. Listen. Freezers, hum, carts, clatter. Someone's keys jingle like pocket weather. Try this sentence. The cereal aisle buzzed yellow. That's it. No pilgrimage required. Wonder accepts coupons.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-09", category: .stationID,
                    assetName: "DJ_mothlight_euphony_banter_09",
                    caption: "Look at your hands for three seconds, not symbolically, actually. Now write, my hands look like maps that had forgiven me. Or simpler, my knuckles felt like little hills. Both work. You're not making literature, you're making contact.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-10", category: .gossip,
                    assetName: "DJ_mothlight_euphony_banter_10",
                    caption: "If a sentence feels dead, give it one sense. If it still feels dead, give it the wrong sense. The room was quiet, fine. The room was quiet like gray bread, awake. The wrong sense is often the right door.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-11", category: .news,
                    assetName: "DJ_mothlight_euphony_banter_11",
                    caption: "Before this next song ends, steal one thing from the day, not money, a detail, the blue light under the door, the spoon clicking the bowl, the way your sleeve smelled like outside. Put it in one sentence, that sentence is a souvenir, small enough to carry, strong enough to prove You were here.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-euphony-banter-12", category: .network,
                    assetName: "DJ_mothlight_euphony_banter_12",
                    caption: "A moth doesn't review the lamp. It doesn't say derivative, overly bright, lacks nuance. It simply goes. So today, don't review the moment. Approach it. Write one sentence from inside the light. That is all. Professor Euphony, leaving the porch light on.",
                    conditions: nil,
                    weight: 3
                ),
                // Unscheduled Professor Euphony breaks imported from the July
                // 11 ElevenLabs batch. All are ordinary, ungated Mothlight
                // breaks and belong to the normal random DJ rotation.
                RadioBanter(id: "mothlight-euphony-banter-13", category: .stationID, assetName: "DJ_mothlight_euphony_banter_13", caption: "Good evening, little lanterns. Professor Euphony here, on Mothlight Beats. Before the next song begins, listen to the room you're in, not the music, under the music. A hum, a creak, a breath, a far-off engine, the tiny electric insect of a charger. ask. I wonder what note this room is holding. You don't have to answer correctly. You only have to listen like the room's been waiting.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-14", category: .gossip, assetName: "DJ_mothlight_euphony_banter_14", caption: "Tiny exercise. Look at the nearest light, lamp, window, phone, street light, refrigerator glow at an hour when nobody needs to explain themselves. Now ask, what texture is this light? Is it velvet, dust, warm bread, thin paper, a spoon left in tea? The light was bright is information. The light felt like yellow flannel is a little door. Step through gently.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-15", category: .news, assetName: "DJ_mothlight_euphony_banter_15", caption: "If the whole day feels too large, choose one detail, only one, the edge of the cup, the sock around your ankle, the small click your jaw makes, the way the blanket is warmer where your hands been. Ask, I wonder what I would miss about this if it disappeared. That question isn't sadness, it's attention putting its hand on the world.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-16", category: .network, assetName: "DJ_mothlight_euphony_banter_16", caption: "Feelings are difficult when they arrive as names. Sad. Tired. Fine. Fine is especially suspicious. So try temperature instead. Ask what temperature am I? Maybe you’re lukewarm soup. Maybe you’re cold window glass. Maybe you're a kettle just before it sings. That's enough. A feeling with a temperature is easier to hold and much easier to write down.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-17", category: .stationID, assetName: "DJ_mothlight_euphony_banter_17", caption: "Find one ordinary sound. A fan. A faucet. A car passing. Someone moving in another room. Now give it the wrong sense. What colour is it? The fan sounded grey-blue. The faucet sounded silver. The car passed in a long brown ribbon. This isn't nonsense, this is your attention learning to braid.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-18", category: .gossip, assetName: "DJ_mothlight_euphony_banter_18", caption: "If there's a cup near you, regard it, this cup's had a full life. It's held heat, fingerprints, thirst, maybe lipstick, maybe soup, maybe one very bad decision involving microwave tea. Ask, I wonder what this cup remembers about me. Then write one sentence. The cup remembered my hands by their warmth. There. A small archive. No password required.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-19", category: .news, assetName: "DJ_mothlight_euphony_banter_19", caption: "Today's mission is sleeve weather. Touch your sleeve, cuff, blanket or shirt. Don't judge it. Report the weather. Fuzzy with a chance of lint. Cool cotton after sunset. Static gathering in the west. Warm from the animal of you. The body is always living somewhere. Sometimes the fastest way back is through fabric.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-20", category: .network, assetName: "DJ_mothlight_euphony_banter_20", caption: "Look for a shadow near you, not a dramatic one, a small one, under a mug, behind a chair, along the wall, beneath your own hand. Now ask. I wonder what this shadow is protecting. Maybe nothing. Maybe the floor from too much certainty. Maybe the object's secret life. Maybe your right to be unfinished. Shadows aren't always warnings, sometimes they’re little pockets.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-21", category: .stationID, assetName: "DJ_mothlight_euphony_banter_21", caption: "If there's a bag, basket, pile, or cluttered corner near you, don't call it a mess yet. First, call it evidence. Evidence that someone ate, someone carried, someone tried, someone came home. Ask. I wonder what care is hiding inside this A receipt can be a fossil, a wrapper can be proof of survival, a sock can be a flag planted by the tired.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-22", category: .gossip, assetName: "DJ_mothlight_euphony_banter_22", caption: "Try this with me. Take three quiet breaths. On the first, notice one sound. On the second, notice one texture. On the third, notice one bit of light. Now put them in a sentence. The room hummed, the blanket scratched, and the lamp made gold on my knuckles. Not poetry. Proof. You were here.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-23", category: .news, assetName: "DJ_mothlight_euphony_banter_23", caption: "Quiet is not empty. Quiet has a flavour. Listen for it. Is this quiet, minty, dusty, metallic, like a milky way bar? Write, the quiet tasted like and then trust the strange answer. The first strange answer is often the one that came from the body.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-24", category: .network, assetName: "DJ_mothlight_euphony_banter_24", caption: "Look at your hand. Just one. The back of it. The palm. The knuckles. The small places time has been signing its name. Ask. I wonder what my hand did for me without being thanked. Held a cup. Opened a door. Found a pocket. Reached for someone. Stayed. There's wonder in loyalty, especially the kind attached to your own wrist.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-25", category: .stationID, assetName: "DJ_mothlight_euphony_banter_25", caption: "Find the smallest glow near you, not the grand light, the little one, a charger dot, a clock number, the seam of light under a door, the tiny blue tooth of a device pretending it is asleep. Ask, I wonder why this small light feels so brave. Perhaps because darkness is large And still, there it is, unimpressed, doing its one little job.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-26", category: .gossip, assetName: "DJ_mothlight_euphony_banter_26", caption: "Smell the air just once. Not dramatically, we aren't summoning anything dangerous. What is there? Dust, soap, dinner, rain, fabric, old paper, warm electronics, yourself. Now ask, I wonder what memory this smell is almost opening. Don't force the door, just notice the handle. Sometimes that's the whole enchantment.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-27", category: .news, assetName: "DJ_mothlight_euphony_banter_27", caption: "A useful sentence doesn't need to explain your life, it only needs to catch one living thread. Try this shape. The blank felt like blank. The blanket felt like a low cello note. The sink felt like old rain. The lamp felt like a peach-coloured promise. too much, possibly. But the grey is allergic to specificity. Be specific.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-28", category: .network, assetName: "DJ_mothlight_euphony_banter_28", caption: "If you're near a window, look at it. A window isn't just something you see through, it's an instrument for mixing worlds. Inside. Comfort. Outside. Wild. Your reflection, trying to join both. Ask. I wonder what the window’s composing with my face and the weather. You don't have to be beautiful for this. You only have to appear.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-29", category: .stationID, assetName: "DJ_mothlight_euphony_banter_29", caption: "For tired people, the mission is smaller. Don't get up. Do not improve. Do not become a radiant citizen of morning. Just notice one thing touching you. Chair, sock, air, blanket, floor. Ask. I wonder what's holding me up right now. Sometimes wonder isn't a spark, sometimes it's support.", conditions: nil, weight: 3),
                RadioBanter(id: "mothlight-euphony-banter-30", category: .gossip, assetName: "DJ_mothlight_euphony_banter_30", caption: "The moment you're in has edges. You can find them. One edge is sound, one edge is light, one edge is the feeling of your body against the world. Touch the edge nearest you, table, sleeve, cup, knee, wall. Ask, I wonder where I end and the room begins. There. Not an answer. A doorway. Mothlight Beats will hold it open for a song or two.", conditions: nil, weight: 3),
                RadioBanter(
                    id: "mothlight-psa-samhain", category: .news,
                    assetName: "DJ_mothlight_psa_samhain_01",
                    caption: "A note for the calendar's quietest night: Samhain (the Thinning) comes at the turn of October, when the wall between the kept and the lost goes thin. The Book remembers more than usual then. Name someone you've lost, and one thing they left in your keeping. The veil is thin. Be honest. It isn't a sad feast. It's a held one.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-psa-yule-newmoon", category: .news,
                    assetName: "DJ_mothlight_psa_yule_newmoon_01",
                    caption: "For the dark half of the year, two quiet feasts worth keeping. Yule (the Darkest Class) held by candlelight on the longest night, taught honestly, the fireplaces crowded. And every New Moon, the Listening: candles only, the Academy gone contemplative-dark. Both ask the same small thing: name one thing that survives the dark with you, and keep it where the candle can reach. The light always comes back. These feasts simply sit with you until it does.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-psa-resonance-class", category: .news,
                    assetName: "DJ_mothlight_psa_resonance_class_01",
                    caption: "A standing invitation, for the record: Synesthetic Resonance meets twice a week (Tuesday afternoons at one bell, and Friday mornings at nine) in the Resonance Chamber, Wing Three. We practice the South direction. Sense. Hearing a colour, then naming the real evidence beneath it. The senses are serious instruments, and yours are only out of practice. Come tune the room with me. Bring nothing: you already carry everything it needs.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "mothlight-psa-quiet-hours", category: .news,
                    assetName: "DJ_mothlight_psa_quiet_hours_01",
                    caption: "Quiet Hours sits on the Wednesday timetable (Professor Stonebrook, the Still Room, one bell in the afternoon. It's the only class that teaches the Center. Rest. Not absence) the nervous system sorting the day so that tomorrow can happen. He turns the hourglass on its side and lets the still sand do the talking. If you've been running on the last of the light, that's the room. No one there will ask you to perform being fine.",
                    conditions: nil,
                    weight: 3
                )
            ]
        ),
        RadioStation(
            id: "thornwave",
            title: "Thornwave",
            frequency: 103.7,
            subtitle: "Bramble bass, broken-glass garage, and bargains struck in the low end after midnight.",
            hostEntityID: "wicker-eddies",
            packID: nil,
            unlockRule: "core",
            moodTags: ["fae", "trip-hop", "future-garage", "dark", "night", "thorn"],
            signalLine: "The bass moves like something with antlers stepping between the trees.",
            tracks: [
                RadioTrack(
                    id: "thornwave-bramble-bass",
                    title: "Bramble Bass",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveBrambleBass",
                    durationSeconds: 162,
                    moodTags: ["dark", "night"]
                ),
                RadioTrack(
                    id: "thornwave-nocturnal-faerie-lounge",
                    title: "Nocturnal Faerie Lounge",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveNocturnalFaerieLounge",
                    durationSeconds: 123,
                    moodTags: ["dark", "night"]
                ),
                RadioTrack(
                    id: "thornwave-whispering-shadows",
                    title: "Whispering Shadows",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveWhisperingShadows",
                    durationSeconds: 129,
                    moodTags: ["dark", "night", "shadow"]
                ),
                RadioTrack(
                    id: "thornwave-long-titles-in-the-dark",
                    title: "Long Titles in the Dark",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveLongTitlesInTheDark",
                    durationSeconds: 212,
                    moodTags: ["dark", "night", "smooth", "jazz"]
                ),
                RadioTrack(
                    id: "thornwave-duskthorn-rising",
                    title: "Duskthorn Rising",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveDuskthornRising",
                    durationSeconds: 240,
                    moodTags: ["dark", "night", "thorn", "rising"]
                ),
                RadioTrack(
                    id: "thornwave-no-conflict-no-story",
                    title: "No Conflict, No Story",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveNoConflictNoStory",
                    durationSeconds: 245,
                    moodTags: ["dark", "night", "story", "conflict"]
                ),
                RadioTrack(
                    id: "thornwave-magic-margins",
                    title: "Magic Margins",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveMagicMargins",
                    durationSeconds: 264,
                    moodTags: ["dark", "night", "margins", "magic"]
                ),
                RadioTrack(
                    id: "thornwave-velvet-arrears",
                    title: "Velvet Arrears",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveVelvetArrears",
                    durationSeconds: 233,
                    moodTags: ["dark", "night", "velvet", "bargain"]
                ),
                RadioTrack(
                    id: "thornwave-goblin-market",
                    title: "Goblin Market",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveGoblinMarket",
                    durationSeconds: 158,
                    moodTags: ["dark", "night", "market", "bargain"]
                ),
                RadioTrack(
                    id: "thornwave-mossy-night",
                    title: "Mossy Night",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveMossyNight",
                    durationSeconds: 193,
                    moodTags: ["dark", "night", "moss", "fae"]
                ),
                RadioTrack(
                    id: "thornwave-whos-writing",
                    title: "Who's Writing?",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveWhosWriting",
                    durationSeconds: 163,
                    moodTags: ["dark", "night", "story", "questioning"]
                ),
                RadioTrack(
                    id: "thornwave-wicker-dares",
                    title: "Wicker Dares",
                    artist: "Thornwave",
                    assetName: "RadioThornwaveWickerDares",
                    durationSeconds: 281,
                    moodTags: ["dark", "night", "daring", "restless"]
                )
            ],
            interludeTitles: [
                "A thorn taps the rhythm against the window from outside.",
                "The drop sounds like a door you should not open, opening."
            ],
            effects: [
                RadioStationEffect(pageType: .bookFae, boost: 10, reason: "Thornwave is the dark fae's own frequency."),
                RadioStationEffect(pageType: .narrativeOS, boost: 8, reason: "The low end pulls story-bearing pages forward after dark."),
                RadioStationEffect(pageType: .gossip, boost: 6, reason: "Rumor travels well under a bassline this deep.")
            ],
            // Worked example of the banter system: DJ'd by Wicker Eddies.
            // Audio assets follow the DJ_<station>_<type>_NN naming from
            // docs/RadioDJBanters.md; captions double as the spoken fallback.
            banters: [
                RadioBanter(
                    id: "thornwave-id-01", category: .stationID,
                    assetName: "DJ_thornwave_id_01",
                    caption: "Thornwave. One-oh-three point seven, after dark. Wicker Eddies, here to test whether anything you believe survives the bassline. Most of it won't. The stuff that does? That's the real magic. Stay tuned.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-id-02", category: .stationID,
                    assetName: "DJ_thornwave_id_02",
                    caption: "You found Thornwave: one-oh-three seven, the frequency the dark fae kept for themselves. I puncture false magic for sport. This station isn't false. Felt that in your chest, didn't you. Good.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-id-03", category: .stationID,
                    assetName: "DJ_thornwave_id_03",
                    caption: "It's the hour rumors travel best, so I'm exactly where I belong. Wicker, on Thornwave. Keep your name to yourself. I collect those.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-outro-bramble-bass", category: .transition,
                    assetName: "DJ_thornwave_transition_bramble_bass_outro",
                    caption: "That was \"Bramble Bass.\" No theatrics, no glamour: just a thing that's actually true at a hundred and three point seven. Rare. Coming up, \"Nocturnal Faerie Lounge.\" Last call at the only bar the grey won't enter.",
                    conditions: nil, weight: nil,
                    trackID: "thornwave-bramble-bass", placement: .outro
                ),
                RadioBanter(
                    id: "thornwave-outro-nocturnal-faerie-lounge", category: .transition,
                    assetName: "DJ_thornwave_transition_nocturnal_faerie_lounge_outro",
                    caption: "\"Nocturnal Faerie Lounge,\" just now. Somebody in that crowd is making a deal they'll keep for thirty years. I'd talk them out of it (testing it, you understand), but the song's too good. Here's more.",
                    conditions: nil, weight: nil,
                    trackID: "thornwave-nocturnal-faerie-lounge", placement: .outro
                ),
                RadioBanter(
                    id: "thornwave-intro-bramble-bass", category: .transition,
                    assetName: "DJ_thornwave_transition_bramble_bass_intro",
                    caption: "The drop sounds like a door you were warned about, opening. I've never met a warning I didn't want to test. So: after this, let's open it. \"Bramble Bass.\"",
                    conditions: nil, weight: nil,
                    trackID: "thornwave-bramble-bass", placement: .intro
                ),
                RadioBanter(
                    id: "thornwave-sponsor-bramblewine", category: .sponsor,
                    assetName: "DJ_thornwave_sponsor_01",
                    caption: "Thornwave runs on favors owed and Bramblewine: aged in the dark, priced in the morning. One sip and the night belongs to you; two, and you belong to it. I've read the small print. There's always small print. That's the only honest thing at the Goblin Market: they tell you, then watch you not listen.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "thornwave-sponsor-goblin-market", category: .sponsor,
                    assetName: "DJ_thornwave_sponsor_02",
                    caption: "Tonight's low end is sponsored by the Goblin Market. Open after hours. No refunds. All bargains binding. Tell Melisande over on one-oh-five that Wicker sent you, and she'll overcharge you with a straight face. Respect her for it. I do.",
                    conditions: nil, weight: nil
                ),
                RadioBanter(
                    id: "thornwave-gossip-pact", category: .gossip,
                    assetName: "DJ_thornwave_gossip_01",
                    caption: "Penny wouldn't print this (too unproven for the record) so I'll say it, because I prefer my truths a little dangerous: a pact came due this week. Somebody paid. The grey leaned one shade closer to whoever let it. Don't be that somebody. Plant the Belief. I'll wait. I'm patient when it matters.",
                    conditions: RadioBanter.Conditions(minGrey: 40),
                    weight: 2
                ),
                RadioBanter(
                    id: "thornwave-gossip-unwritten", category: .gossip,
                    assetName: "DJ_thornwave_gossip_02",
                    caption: "Rumor under the bassline. There's a chapter in this building nobody can jump into: yours, the Unwritten one. Everybody wants a look. They'd test it, pick it apart, like I'd. Don't let us. Write it yourself first.",
                    conditions: nil,
                    weight: 2
                ),
                RadioBanter(
                    id: "thornwave-news-nothing", category: .news,
                    assetName: "DJ_thornwave_news_01",
                    caption: "Tonight's reading off Today's Sky: Routine made a move at the edges. We held. We always hold: barely, on purpose, which is the only kind of holding worth anything. Believe something out loud. I dare you. That's not mockery. That's the assignment.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        minGrey: 35
                    ),
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-news-pact-dispatch", category: .news,
                    assetName: "DJ_thornwave_news_02",
                    caption: "Pact Dispatch is busy tonight. Three bargains struck, two already regretted, one that'll change a life. I can usually tell which is which: it's my whole talent. Tonight? Can't call it. That's how you know it's real. More Thornwave, after this.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-pages-story-night", category: .gossip,
                    assetName: "DJ_thornwave_pages_story_night_01",
                    caption: "You've been keeping story pages. Thornwave noticed. Stories can follow you home, and you keep going back in anyway. Respect.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        pageTypes: [.narrativeOS, .gamePage, .bookJump],
                        minRecentPagesOfType: 2
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-pages-fae-bargain", category: .gossip,
                    assetName: "DJ_thornwave_pages_bargain_01",
                    caption: "A bargain page crossed the wire. Read the small print twice. Then read the silence after it. That's where they hide the expensive part.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.faeBargain, .pactDispatch],
                        minRecentPagesOfType: 1
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-weather-storm-grey", category: .news,
                    assetName: "DJ_thornwave_weather_storm_grey_01",
                    caption: "Storm pressure on the band and grey at the edges. Good. False magic hates bad weather. Real magic keeps its footing.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        minGrey: 35,
                        weatherTags: ["rain", "storm", "wind"]
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-pages-gossip", category: .gossip,
                    assetName: "DJ_thornwave_pages_gossip_01",
                    caption: "Gossip pages in the margins. Careful. A rumor is just a spell wearing someone else's coat.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.gossip, .theBleed],
                        minRecentPagesOfType: 1
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "thornwave-pages-moonwrite", category: .gossip,
                    assetName: nil,
                    caption: "When the moon comes full, the Academy does the one thing it almost never does: cancels class after sunset. The Luminous Gathering. Everyone spills into the courtyard to read by moonlight, and strangers actually speak to each other. The sentences glow. I've watched it happen and failed to find the trick. So write your souvenir under a full moon some night (they call it Moonwrite) and watch the page light up. Believe it out loud. I dare you. The moon's already holding still for you.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        pageTypes: [.souvenir],
                        minRecentPagesOfType: 1
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-pages-fae-bargain-fineprint", category: .gossip,
                    assetName: "DJ_thornwave_pages_bargain_02",
                    caption: "So you've been taking meetings with the Fae. They always keep their word: that's the good news and the bad news. Read the small print. It's where the music lives.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.faeBargain, .pactDispatch],
                        minRecentPagesOfType: 1
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-weather-storm-grey-pressure", category: .news,
                    assetName: "DJ_thornwave_weather_storm_grey_02",
                    caption: "Storm on the band, grey at the edges, that delicious pressure before something decides to happen. The Rut of Routine loves weather like this. So do I, but I'm only here for the bassline.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        minGrey: 35,
                        weatherTags: ["storm", "rain", "wind"]
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-pages-story-night-choice", category: .gossip,
                    assetName: "DJ_thornwave_pages_story_night_02",
                    caption: "A story's been moving through your pages after dark. Something with a door in it. Free tip, no strings, and I rarely say that: the choice you skip is also a choice.",
                    conditions: RadioBanter.Conditions(
                        timeOfDay: ["dusk", "night"],
                        pageTypes: [.narrativeOS, .bookJump, .gamePage],
                        minRecentPagesOfType: 2
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-pages-gossip-leverage", category: .gossip,
                    assetName: "DJ_thornwave_pages_gossip_02",
                    caption: "The Bleed's been chatty and so has the Loom. I don't traffic in rumor: I traffic in leverage, which is rumor that's grown up. Secrets are just bargains not yet offered.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.gossip, .castBond],
                        minRecentPagesOfType: 2
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "thornwave-time-after-midnight", category: .stationID,
                    assetName: "DJ_thornwave_time_after_midnight_01",
                    caption: "Past the hour sensible people sleep, which makes you my favorite company. Nothing good gets decided after midnight, they say. Wrong. Nothing safe does. Different word.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["night"]),
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-grey-high-keep-the-door", category: .news,
                    assetName: "DJ_thornwave_grey_high_pressure_01",
                    caption: "The grey's gone heavy. The Rut's leaning on the door, polite as ever. Here's the thing: it only opens from your side. Keep the music up. Hand off the latch.",
                    conditions: RadioBanter.Conditions(
                        minGrey: 55,
                        maxGrey: 85
                    ),
                    weight: 5
                ),
                RadioBanter(
                    id: "thornwave-pages-anchor-impressed", category: .gossip,
                    assetName: "DJ_thornwave_pages_anchor_resist_01",
                    caption: "You've been dropping anchors. Naming things. Holding ground. Building a self Routine can't argue with. I'd be insulted if I weren't quietly impressed. Don't tell anyone.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.anchor, .enchantment],
                        minRecentPagesOfType: 1
                    ),
                    weight: 4
                ),
                RadioBanter(
                    id: "thornwave-talisman-dusk-thorn", category: .news,
                    assetName: "DJ_thornwave_talisman_dusk_thorn_01",
                    caption: "Let's talk about my Chapter's talisman, since no one else will at this hour. The Dusk Thorn. Duskthorn. It only draws blood from a story that's already gone numb, never from a living one. Its belief is four words, and I happen to agree with every one of them: no conflict, no story. The grey wants your days smooth and quiet and forgettable. The Thorn wants them to cost something. So do I. That's not cruelty. That's plot.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: 4
                ),
                RadioBanter(
                    id: "thornwave-talisman-ember-seal", category: .gossip,
                    assetName: "DJ_thornwave_talisman_ember_seal_01",
                    caption: "Emberheart's talisman is the Ember Seal: warm, insistent, bright at the edges, and impatient with waiting, which is the most honest thing in this building. It leaves faint scorch marks on your hesitations. Good. You should be able to see where you flinched. Its doctrine is the only line of Academy scripture I'd actually sign: you are the author, the protagonist, and the pen. So stop waiting for permission that was never coming. Write the next line yourself.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-class-book-jumping", category: .gossip,
                    assetName: "DJ_thornwave_class_book_jumping_01",
                    caption: "You've been jumping into stories. Permancer's class: the Vault of Doors. He'll teach you that a genre is weather, not wallpaper, and that every door you open owes a return. All true. He lays out three bookmarks and rejects the prettiest one because it has no exit protocol. Me? I've never met a door I needed a bookmark to walk back through. That's the difference between us, and the reason he's right and I'm interesting. Keep the bookmark. For now.",
                    conditions: RadioBanter.Conditions(pageTypes: [.bookJump], minRecentPagesOfType: 1),
                    weight: 4
                ),
                RadioBanter(
                    id: "thornwave-cast-finn", category: .gossip,
                    assetName: "DJ_thornwave_cast_finn_01",
                    caption: "Finn Bridges chalked another challenge in red this week. Clean line, no theatrics: prove it by moving, don't cheapen the effort. He respects Momort's class most on the days it stops sounding like an escape route and starts sounding like discipline. I like Finn. He's one of the few who tests himself harder than I'd bother to. If he's marked a line for you, reader: don't argue it. Cross it. He'll respect that more than winning.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-cast-damien", category: .gossip,
                    assetName: "DJ_thornwave_cast_damien_01",
                    caption: "A word about one of my own. Damien Nights still stands at my shoulder when the crew organizes, but his eyes keep drifting to you, reader. He keeps a pressed trail leaf hidden in a book. A man doesn't hide something gentle unless he's deciding which side he's on. I taught him doubt should protect something, not merely wound it. Looks like he was listening. Good. I'd rather lose him to the truth than keep him for the theatre.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["night"]),
                    weight: 4
                ),
                RadioBanter(
                    id: "thornwave-cast-thorne", category: .news,
                    assetName: "DJ_thornwave_cast_thorne_01",
                    caption: "The Headmistress is awake. Seraphina Thorne: unseelie, elegant, watchful, speaks as if every building is listening, which, in her case, they are. She keeps the Academy's doors from admitting they're tests. Believes beauty is a form of governance. She'd keep you safe by keeping you in the dark and call it mercy. I respect her more than I trust her. You should hold the same arithmetic. Wonder is only worth anything if it's allowed to stay a little dangerous.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-club-inkwright", category: .gossip,
                    assetName: "DJ_thornwave_club_inkwright_01",
                    caption: "The Inkwright Society met in the Bibliophonic Hall tonight. Serious notebooks, no mascots. They write, they share (honest first, kind second) and then they burn it. Each meeting ends with a piece read aloud and set alight, the smoke going up into the library ceiling to be absorbed as words. Theatrical. I approve, obviously. The writing there is meant. If you've something true and dangerous to say, that's the only room in the building that can hold it.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-network-grey", category: .network,
                    assetName: "DJ_thornwave_network_grey_01",
                    caption: "One thing the whole band agrees on, and we agree on almost nothing: this is the sound the grey can't get into. ReEnchanted Radio. Keep believing out loud: it's the only thing that's ever worked, and I've spent my whole life trying to prove otherwise. Spin on.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: 2
                ),
                // Unscheduled Wicker breaks imported from the July 7 ElevenLabs
                // batch. They are deliberately ungated so they can run anywhere
                // in Thornwave's normal DJ cadence.
                RadioBanter(
                    id: "thornwave-wicker-banter-01", category: .stationID,
                    assetName: "DJ_thornwave_wicker_banter_01",
                    caption: "Wicker Eddies here, broadcasting on Thornwave. A sentence without pressure is just furniture. The kitchen was quiet. Fine, lovely, dead on arrival. Try this. The kitchen was quiet, but the dishes knew I was avoiding them. There, now the room has teeth. Your assignment is simple. one boring sentence and add the word but. The laundry was folded, but. The porch light was on, but. The phone buzzed, but. But is where the story enters with wet boots.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-02", category: .gossip,
                    assetName: "DJ_thornwave_wicker_banter_02",
                    caption: "Most people look at an object and ask what is it? Amateurs. Ask what it wants. The unopened envelope wants to ruin dinner. The laundry basket wants an empire. The chair by the door wants someone to admit they're tired. Don't be ridiculous, obviously. Be usefully, ridiculous. A motive makes the room wake up and start lying to you. That's where the fun begins.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-03", category: .news,
                    assetName: "DJ_thornwave_wicker_banter_03",
                    caption: "Today's trick, pick something small and make it the villain, not a dragon, not a curse, the spoon, the sock, the e-mail. The little red notification dot sitting there like it owns your nervous system. Try this. The notification dot glared from the corner of the screen, tiny and legally evil. See? No cape required. Most villains are smaller than you think. They simply know where to stand. Fight them.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-04", category: .network,
                    assetName: "DJ_thornwave_wicker_banter_04",
                    caption: "An errand is not boring. An errand is a quest with fluorescent lighting and worse snacks. The trick is stakes, not fake stakes, tiny stakes. If I get the groceries before the third song ends, the couch loses. If I find one strange label in this aisle, the mission succeeds. If I speak kindly to the cashier, the kingdom survives another hour. Absurd? Yes. Useful? Also yes. A bored brain needs a wager. Give it one.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-05", category: .gossip,
                    assetName: "DJ_thornwave_wicker_banter_05",
                    caption: "Every scene has a thorn. Find it. The room is clean, except for the cup no one moved. The walk is pleasant, except for the wind being personally rude. The conversation is fine, except for the thing everyone is stepping around. Don't start with meaning. Start with irritation. Wonder is very noble, but irritation? Irritation points. Follow the thorn. It knows where the story is hiding.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-06", category: .news,
                    assetName: "DJ_thornwave_wicker_banter_06",
                    caption: "Weather is never just weather on Thornwave. Rain is someone tapping the glass. Fog is the street refusing to finish its sentence. Wind is the house reading your mail. Today, give the weather one suspicious verb. Not the rain fell. The rain inspected the roof. Not the wind blew. The wind tried every door. There. Now the sky’s entered the scene. Do be polite, it may be listening.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-07", category: .stationID,
                    assetName: "DJ_thornwave_wicker_banter_07",
                    caption: "No conflict, no story. Yes, I know. Terrible news. But conflict doesn't require shouting. Conflict can be very small. A person wants to rest. The sink wants attention. The blanket wants custody. The phone wants the thumb back. Write this. I wanted X, but Y wanted Z. I wanted quiet, but the refrigerator wanted a solo. Simple, petty, alive. That's the size of most real stories.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-08", category: .gossip,
                    assetName: "DJ_thornwave_wicker_banter_08",
                    caption: "Reality is useful, but it's rarely well lit. So here's a better lie. This is not a messy desk. This is an archaeological site. This is not a bad hair day. This is a weather event. This is not procrastination. This is a dragon guarding the first sentence. Don't believe the lie completely. That would be embarrassing. Use the lie like a lantern. Hold it near the boring thing. See what moves.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-09", category: .news,
                    assetName: "DJ_thornwave_wicker_banter_09",
                    caption: "A room becomes interesting, the moment it accuses you of something. The hallway waited. Better. The hallway waited like it knew I had forgotten why I came in. The laundry sat there. Better. The laundry sat there with the patience of a disappointed judge. Tonight's exercise, let the room have an opinion. Rooms are excellent gossips. They remember where you put things. They remember what you avoided. They remember who left first.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-10", category: .network,
                    assetName: "DJ_thornwave_wicker_banter_10",
                    caption: "A door is never just a door. A door is a decision wearing hinges. Open it and the scene changes. Ignore it and the scene changes anyway. Try this sentence. The door looked ordinary, which was exactly how it got away with everything. Use that on anything. The mug looked ordinary. The email looked ordinary. The Tuesday looked ordinary. That's where they hide the trap door.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-11", category: .gossip,
                    assetName: "DJ_thornwave_wicker_banter_11",
                    caption: "Gossip has a terrible reputation because people use it badly. Properly handled, gossip is pattern recognition in a nicer coat. Ask, what changed? Who noticed? Who is pretending not to notice? The plant has moved closer to the window. The mug is on the wrong side of the sink. The coat is still on the chair. Someone in this house has surrendered to gravity. There, no cruelty required, just evidence with eyebrows.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-12", category: .news,
                    assetName: "DJ_thornwave_wicker_banter_12",
                    caption: "Choose one object near you. Now assume it knows too much. The charger knows how late you stayed up. The mirror knows which face you practiced. The pillow knows what you didn't say. Now write one sentence. The pillow kept my secrets badly. I woke with them still on my cheek. Not bad. A little dramatic, yes. But drama is just attention in a wild outfit.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-13", category: .stationID,
                    assetName: "DJ_thornwave_wicker_banter_13",
                    caption: "Beware the couch. The couch is not furniture. The couch is a velvet swamp with cup holders. It doesn't hate you. It simply prefers you horizontal and obedient. So make a wager. If I stand up before the ad, I win. That's all, no life overhaul, no productivity sermon, one tiny duel with upholstery. Thornwave believes in manageable enemies. Start with the couch.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-14", category: .gossip,
                    assetName: "DJ_thornwave_wicker_banter_14",
                    caption: "Bad first sentences aren't failures. They're decoys. Write the boring version first. The room was messy. Good. There's the corpse. Now revive it. The room was messy in a way that suggested several objects had formed a union. See? You didn't become a better person. You simply refused the first answer. That's craft. That's mischief. That's most of magic, frankly.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-15", category: .news,
                    assetName: "DJ_thornwave_wicker_banter_15",
                    caption: "An omen is just an ordinary detail placed at a rude angle. Ahem. The crow landed on the fence. Fine. The crow landed on the fence exactly when I decided not to answer the message. Now the crow has paperwork. Today, take one detail and attach it to one decision. The light flickered when I reached for my keys. The kettle clicked off when I changed my mind. The dog licked me when I opened my email. Coincidence? Obviously. Useful. Extremely.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-16", category: .network,
                    assetName: "DJ_thornwave_wicker_banter_16",
                    caption: "Don't wait for a grand adventure. Make the small thing epic and keep a straight face. The trash bag tore. No. The trash bag betrayed the kingdom at the bottom of the stairs. The printer jammed. No. The printer demanded tribute and took page seven hostage. This isn't escapism. This is scale adjustment. The day already has battles. Name them properly.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-17", category: .gossip,
                    assetName: "DJ_thornwave_wicker_banter_17",
                    caption: "Every scene wants something. Even a quiet one. The lamp wants to be useful. The blanket wants you back. The sink wants absolution. The window wants your face turned toward it for once. Ask the room, what do you want from me? Then answer badly. Bad answers are often more honest. The window wants me to stop calling this nothing. There. A little thorn. Keep it.",
                    conditions: nil,
                    weight: 3
                ),
                RadioBanter(
                    id: "thornwave-wicker-banter-18", category: .news,
                    assetName: "DJ_thornwave_wicker_banter_18",
                    caption: "Here's the whole Thornwave method. Thing, pressure, choice. The phone glowed. Thing, the phone glowed like it knew I was weak. Pressure, I turned it face down before it could make its case. Choice. That's a story. Small enough for a grocery line, sharp enough to cut the gray. Wicker Eddies, Thornwave 103.7 Don't behave too well, it ruins the prose.",
                    conditions: nil,
                    weight: 3
                ),
                // Unscheduled Wicker breaks imported from the July 11 batch.
                // These are ordinary, ungated Thornwave breaks.
                RadioBanter(id: "thornwave-wicker-banter-19", category: .stationID, assetName: "DJ_thornwave_wicker_banter_19", caption: "Wicker Eddies here. Thornwave is live, which is more than can be said for most Tuesdays. Here's the lesson. The grey loves a day with no friction. Wake, work, scroll, sleep, repeat. Perfectly smooth. Perfectly forgettable. So add a splinter. Ask. What's trying to make this moment boring. Then pick a fight with it. Not a heroic fight, a petty one. Stand up before the chorus ends. Open the window for 30 seconds. Drink the water before the phone wins. There. Conflict. Interest. Blood in the sentence.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-20", category: .gossip, assetName: "DJ_thornwave_wicker_banter_20", caption: "No story starts until something wants something. A room wants quiet. A phone wants your thumb. A sink wants forgiveness. You want five minutes without being hunted by chores. Good, now we have a scene. Ask, what do I want right now? And what's in the way? Don't be noble. I want tea, but the kettle is across the room. Excellent. That's enough plot for one song.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-21", category: .news, assetName: "DJ_thornwave_wicker_banter_21", caption: "An errand's only boring if you obey its official story. Milk, bread, toothpaste. Ah, tedious. Counter-proposal. You're entering a fluorescent kingdom to retrieve white potion, sliced grain, and mint armour for your teeth. Ridiculous? Obviously. Effective? Annoyingly. Tonight's mission, rename one boring task before you do it. not laundry, textile rebellion, not dishes, porcelain amnesty, not taking out the trash, escorting the evidence off the premises, then music.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-22", category: .network, assetName: "DJ_thornwave_wicker_banter_22", caption: "You don't need to burn down your life to be free. Please don't. Paperwork is dreadful. Try a smaller rebellion. Take the long way to the kitchen. Wear the good socks for no audience. Eat breakfast from the wrong bowl. Put the pen in the cup where it doesn't belong. And let civilization tremble. Freedom isn't always a door kicked open. Sometimes it's moving one inch off the script. I love this next song. Listen like this is the only time you'll hear it in just this way, in just this moment.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-23", category: .stationID, assetName: "DJ_thornwave_wicker_banter_23", caption: "Every ordinary moment has a thorn. Find it. The blanket is warm, but your foot is cold. The room is quiet, but the notification is waiting. The tea is perfect, but you forgot to sit down for it. Ask, where is the little pressure? Not the catastrophe, the little pressure. That's where attention gathers. That's where the story still has a pulse.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-24", category: .gossip, assetName: "DJ_thornwave_wicker_banter_24", caption: "Beware the couch. The couch isn't furniture. The couch is a velvet swamp with excellent public relations. It says, stay. It says, later. It says, you can become a person tomorrow. Today's duel. Before this track ends, touch the floor with both feet. That's it. No speech. No transformation montage. Just feet on floor. A rebellion so small, the couch may not notice until it's too late. Ready? Let's do this.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-25", category: .news, assetName: "DJ_thornwave_wicker_banter_25", caption: "Attention isn't found, it's stolen back. The world has pick pockets, notifications, worry, habit. The grey little machine that says nothing to see here, disagree. Look at one thing near you for five full seconds. A cup, a door, your own hand. Make eye contact with reality until it gets uncomfortable. There, you've committed petty theft against routine. Thornwave applauds. Let's celebrate with this wicked tune.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-26", category: .network, assetName: "DJ_thornwave_wicker_banter_26", caption: "The room you're in is not neutral. It's trying to become either memory or fog. Those are the stakes. Memory or fog. All the time. So choose one detail and make it survive. The scratch on the table. The weird painting on the wall. The shadow under the chair. Name it. The chair cast a shadow like a secret it was tired of keeping. Now the room’s lost its chance to vanish completely. Do the same with this next song.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-27", category: .stationID, assetName: "DJ_thornwave_wicker_banter_27", caption: "The boring thing is lying, always. The receipt says it's a receipt. False, it's a tiny white fossil of hunger and money. The sock says it's a sock. False, it is a foot-shaped flag of survival. The mug says it's a mug. False, it's a hand-warmed well. Tonight's prompt. I wonder what this boring thing is pretending not to be, ask politely, then don't believe the first answer.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-28", category: .gossip, assetName: "DJ_thornwave_wicker_banter_28", caption: "Conflict doesn't have to mean cruelty. Let's be very clear. A story doesn't need someone bleeding in the hallway. Though, that certainly gets attention. Conflict can be… I want to rest, but the dishes exist. I want to text back, but fear has my sleeve. I want to go outside, but the door feels heavier than usual. There. Human. Interesting. Alive. Disbelief prefers numbness. I prefer a problem small enough to touch.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-29", category: .news, assetName: "DJ_thornwave_wicker_banter_29", caption: "The phone wants the throne. It wants your eyes. Your thumb. Your small scraps of panic. Your boredom especially. Delicious stuff. Tonight's rebellion. Turn it face down for one song. Not forever. Forever is dramatic and usually doomed. One song. Two if you feel determined. Let the tiny king sulk in the dark. Look up and notice what rushes in to replace it. That's where the story was waiting.", conditions: nil, weight: 3),
                // Unscheduled Wicker breaks imported from the later July 11
                // batch. These are ordinary, ungated Thornwave breaks.
                RadioBanter(id: "thornwave-wicker-banter-30", category: .network, assetName: "DJ_thornwave_wicker_banter_30", caption: "Make it interesting. That's not shallow advice. That's survival. Routine wins by sanding the edges off everything. Interesting keeps belief moving. Interesting gives attention somewhere to go. Interesting says, no, this moment isn't disposable. So add one rule. Step only on the shadows. Count red things. give every passing car a secret. Walk to the sink like you were arriving late to a duel. Congratulations, you've made a scene. That's life.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-31", category: .stationID, assetName: "DJ_thornwave_wicker_banter_31", caption: "The enemy isn't the errand. The enemy is the blur. The errand may be dull, fine. But the blur is worse. The blur eats the whole day and leaves you with nothing worth remembering. So before the next task swallows you, choose one detail to keep. One sound, one color, one ridiculous object, one strange little sentence. A day with one kept detail has resisted erasure, like this song.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-32", category: .gossip, assetName: "DJ_thornwave_wicker_banter_32", caption: "Here's a sentence shape for a small rebellion. I was supposed to blank, but I blanked instead. I was supposed to scroll, but I watched the steam rise. I was supposed to hurry, but I touched the brick wall. I was supposed to be efficient, but I made the spoon a character. Efficiency will survive the insult. Your life, however, may become briefly visible. Worth it.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-33", category: .news, assetName: "DJ_thornwave_wicker_banter_33", caption: "Gravity has opinions. It wants you down. The bed agrees. The chair agrees. The floor is neutral, but complicit. So make a tiny argument. Roll your shoulders. Lift your chin. Stand for 10 seconds. Stretch one hand like you're reaching for a crown no one authorized. You don't need to feel powerful first. Sometimes the body signs the treaty before the mind arrives. Let's use your ears.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-34", category: .network, assetName: "DJ_thornwave_wicker_banter_34", caption: "Take one harmless wrong turn. Not while driving into a lake, please. I'm wicked, not liable. But in a room, on a walk, in a grocery aisle, choose the less automatic path. Ask, I wonder what the script of the day didn't want me to see. That's the secret of Thornwave, not chaos, counter-pattern, one small refusal of the obvious route, like this song, independent and alive.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-35", category: .stationID, assetName: "DJ_thornwave_wicker_banter_35", caption: "Pick an object near you. Now let it disagree with you. You say, this is just a spoon. The spoon says, I've touched more soups than you've had opinions. You say, this is just a lamp. The lamp says, I kept watch while you forgot yourself. Good. Now the world is talking back. That's not madness. That's craft. Hm, usually.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-36", category: .gossip, assetName: "DJ_thornwave_wicker_banter_36", caption: "A secret duskthorn rule, no charge. Don't remove the thorn too quickly. The thorn tells you where you're alive, the annoying sound, the unfinished chore, the feeling you keep stepping over, the wish you've been calling impractical. Don't worship discomfort, that's tedious, but don't waste it either. Ask, what's this trying to make me notice? Then steal the answer and run.", conditions: nil, weight: 3),
                RadioBanter(id: "thornwave-wicker-banter-37", category: .news, assetName: "DJ_thornwave_wicker_banter_37", caption: "Tiny stakes are still stakes. Will you look up from the screen? Will you taste the first sip? Will you say the kind thing before embarrassment edits you? Will you go outside for one breath of weather? Routine says these choices don't matter. How convenient for routine? Tonight, choose one tiny stake and act like it counts. That's how belief learns the road back.", conditions: nil, weight: 3),
                RadioBanter(
                    id: "thornwave-psa-clubs-night", category: .news,
                    assetName: "DJ_thornwave_psa_clubs_night_01",
                    caption: "It's after the bells, which means the clubs are awake (seven to ten, lamps up, doors open. The Compass Society reads souvenirs aloud like confessions, and no one in that garden mocks a sentence) more discipline than most of you manage. The Inkwright Society writes it true, then burns it; the smoke goes up into the library ceiling. The Marginalia Guild leaves threats to future readers, lovingly. And the Book Jumpers argue about doors until someone finds the one with a way back. Pick a room. Or don't. But the doors only open at this hour.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-psa-beltane", category: .news,
                    assetName: "DJ_thornwave_psa_beltane_01",
                    caption: "One feast even I won't make fun of: Beltane. The Greenfire. The first of May, when the courtyard goes reckless with bloom and the vines climb the shelves with tiny books for leaves. The bees in the Compass Rose are helpful and, frankly, a little drunk. Find the most alive green thing near you and talk to it like it can hear you. It can. That isn't me going soft: it's just true, and true is the only thing I deal in. Greenfire. Don't miss it.",
                    conditions: nil,
                    weight: nil
                ),
                RadioBanter(
                    id: "thornwave-psa-fullmoon", category: .news,
                    assetName: "DJ_thornwave_psa_fullmoon_01",
                    caption: "When the moon comes full, the Academy does the one thing it almost never does: cancels class after sunset. The Luminous Gathering. Everyone spills into the courtyard to read by moonlight, and strangers actually speak to each other. The sentences glow. I've watched it happen and failed to find the trick. So write your souvenir under a full moon some night (they call it Moonwrite) and watch the page light up. Believe it out loud. I dare you. The moon's already holding still for you.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["dusk", "night"]),
                    weight: nil
                )
            ]
        ),
        RadioStation(
            id: "the-bleed",
            title: "The Bleed // Unauthorized",
            frequency: 97.3,
            subtitle: "An unlisted transmission leaking through the Academy band without permission or plausible innocence.",
            hostEntityID: "penny-blackletter",
            packID: nil,
            unlockRule: "hidden-frequency",
            moodTags: ["pirate", "gossip", "secret", "margins", "intercept"],
            signalLine: "The static parts around a voice that was not cleared for broadcast.",
            tracks: [
                RadioTrack(
                    id: "the-bleed-intercept",
                    title: "Intercept 97.3",
                    artist: "Unknown Correspondent",
                    assetName: "RadioTheBleedPirateSignal",
                    durationSeconds: 137,
                    moodTags: ["pirate", "gossip", "intercept"]
                )
            ],
            interludeTitles: [],
            interstitialAssetName: "RadioFreeMarginStatic",
            interstitialTitle: "Radio Free Margin Static",
            effects: [
                RadioStationEffect(pageType: .gossip, boost: 12, reason: "The Bleed puts unauthorized truths into circulation."),
                RadioStationEffect(pageType: .narrativeOS, boost: 8, reason: "A compromised signal wakes the machinery behind the margins."),
                RadioStationEffect(pageType: .bookFae, boost: 5, reason: "Book Fae notice frequencies the Academy refuses to list.")
            ],
            banters: [
                RadioBanter(
                    id: "bleed-pages-gossip-cluster", category: .network,
                    assetName: "DJ_bleed_pages_gossip_01",
                    caption: "Unauthorized pattern detected: multiple gossip-bearing pages, recently kept. The official station calls this coincidence. The official station is lying.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.gossip, .theBleed],
                        minRecentPagesOfType: 2
                    ),
                    weight: 6
                ),
                RadioBanter(
                    id: "bleed-pages-story-grey", category: .network,
                    assetName: "DJ_bleed_pages_story_grey_01",
                    caption: "Hidden-band advisory: story pages plus rising grey make a door-shaped shadow. If you hear knocking from the wrong side, do not answer in your own name.",
                    conditions: RadioBanter.Conditions(
                        minGrey: 35,
                        pageTypes: [.narrativeOS, .bookJump, .gamePage],
                        minRecentPagesOfType: 2
                    ),
                    weight: 6
                ),
                RadioBanter(
                    id: "bleed-time-after-midnight", category: .network,
                    assetName: "DJ_bleed_time_after_midnight_01",
                    caption: "This is not a station ID. After midnight, IDs become handles. Handles become hooks. Stay anonymous, reader.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["night"]),
                    weight: 3
                ),
                RadioBanter(
                    id: "bleed-rant-02", category: .network,
                    assetName: "DJ_bleed_rant_02",
                    caption: "Unauthorized transmission continuing. If the Academy says the margin is blank, check whose hand is covering the ink. Static is not silence. Static is a crowd of facts waiting for one reader with nerve enough to tune between the approved numbers.",
                    conditions: nil,
                    weight: 4
                ),
                RadioBanter(
                    id: "bleed-cast-crew", category: .network,
                    assetName: "DJ_bleed_cast_crew_01",
                    caption: "Unauthorized intercept. The faction the Academy won't name on the record: Wicker's crew. Blackwood keeps its memory; Nights keeps its doubt. Watch which one cracks first: the broker, or the believer. You didn't get this from a station. You didn't get this at all.",
                    conditions: RadioBanter.Conditions(
                        pageTypes: [.illustration, .castBond, .gossip],
                        minRecentPagesOfType: 2
                    ),
                    weight: 6
                ),
                RadioBanter(
                    id: "bleed-talisman-contraband", category: .network,
                    assetName: "DJ_bleed_talisman_contraband_01",
                    caption: "Hidden-band advisory. Five talismans, one per Chapter, and the Academy lists them like heirlooms. Thorn for conflict. Ember for authorship. Cipher for the work we do together. Glass for the unplanned. Clasp for what you receive. The Academy lists them like heirlooms, which is how a useful thing gets left in a case. The grey is up: pick one up and use it. Quietly.",
                    conditions: RadioBanter.Conditions(minGrey: 35),
                    weight: 5
                ),
                RadioBanter(
                    id: "bleed-lore-unwritten", category: .network,
                    assetName: "DJ_bleed_lore_unwritten_01",
                    caption: "Off the record, off the band: there's a chapter in this building no one can jump into, no one can assign, no one can grade. Yours. The Unwritten one. Everybody wants a look. Don't sign your name in anyone else's book. Write it from the inside. That's the only lock that holds.",
                    conditions: nil,
                    weight: 4
                ),
                RadioBanter(
                    id: "bleed-cast-thorne", category: .network,
                    assetName: "DJ_bleed_cast_thorne_01",
                    caption: "This is not a station ID. The Headmistress monitors this frequency. Thorne hears the whole band, and she keeps doors from admitting they're tests. If a threshold opens easy tonight, ask who left it open, and what it's measuring. Stay anonymous, reader. Stay awake.",
                    conditions: RadioBanter.Conditions(timeOfDay: ["night"]),
                    weight: 4
                )
            ]
        ),
        RadioStation(
            id: OverheadSky.stationID,
            title: "Overhead",
            frequency: 100.1,
            subtitle: "No DJ and no records. Whatever is over your roof right now picks up the lute and plays.",
            hostEntityID: nil,
            packID: nil,
            unlockRule: "core",
            moodTags: ["weather", "live", "sky", "lute"],
            signalLine: "The signal smells of whatever is happening outside.",
            tracks: [],
            interludeTitles: [],
            effects: []
        )
    ]

    private static let bundledPacksWithoutMeanings: [RadioStationPack] = [
        RadioStationPack(
            id: "core-radio-pack",
            displayName: "Core Radio Pack",
            stations: coreStations
        )
    ]

    static let bundledPacks: [RadioStationPack] = {
        bundledPacksWithoutMeanings.map { pack in
            var enrichedPack = pack
            enrichedPack.stations = pack.stations.map { station in
                var enrichedStation = station
                enrichedStation.tracks = station.tracks.map { track in
                    var enrichedTrack = track
                    enrichedTrack.meaning = track.meaning ?? authoredBundledMeaning(for: track)
                    return enrichedTrack
                }
                return enrichedStation
            }
            return enrichedPack
        }
    }()

    static func userPacks(fileManager: FileManager = .default) -> [RadioStationPack] {
        let decoder = ContentPackFileLocator.decoder()
        return ContentPackFileLocator.decodedPacks(suffix: userPackFileSuffix, fileManager: fileManager) { data in
            guard var pack = try? decoder.decode(RadioStationPack.self, from: data) else {
                return nil
            }
            pack.stations = pack.stations.map { station in
                var station = station
                station.packID = station.packID ?? pack.id
                return station
            }
            return pack
        }
    }

    /// Frequencies that exist on the receiver but are intentionally absent
    /// from preset buttons, station lists, and generated dial instructions.
    static let hiddenStationIDs: Set<String> = ["the-bleed"]

    /// The hidden station the Book is willing to whisper a number about.
    ///
    /// The hiding already worked: `stations` drops it from every list and
    /// `tunedStation` only locks it on the exact dial step. What it never had
    /// was a way of being *found* — a reader would have to land on one step out
    /// of two hundred with no reason to look. So the secret stays a secret and
    /// the lead becomes the reward: the Book hands the number to a reader whose
    /// wear ledger says they go looking without being sent.
    ///
    /// Nothing unlocks. Knowing where to point the dial is the whole prize,
    /// which is also the only version of this an unauthorized transmission
    /// would put up with.
    static var rumouredStation: RadioStation? {
        hiddenStationIDs
            .compactMap { station(id: $0) }
            .filter { $0.rule == .hiddenFrequency }
            .min { $0.frequency < $1.frequency }
    }

    /// One fresh catalogue for a single projection. Includes hidden stations
    /// for exact-frequency tuning; preset lists still filter them below.
    static func availableStations(unlockedPackIDs: Set<String>) -> [RadioStation] {
        let delivered = userPacks()
        let edits = delivered
            .filter { PackEntitlements.owns($0.id, in: unlockedPackIDs) }
            .flatMap { $0.stationEdits ?? [] }
        return catalogStations(in: bundledPacks + delivered, unlockedPackIDs: unlockedPackIDs)
            .map { station in edits.reduce(station) { $1.applied(to: $0) } }
    }

    private static let bundledStationIDs = Set(bundledPacksWithoutMeanings.lazy.flatMap(\.stations).map(\.id))

    private static func catalogStations(in packs: [RadioStationPack], unlockedPackIDs: Set<String>) -> [RadioStation] {
        packs
            .flatMap(\.stations)
            .filter { station in
                station.packID.map { PackEntitlements.owns($0, in: unlockedPackIDs) } ?? true
            }
            .map { station in
                // Only bundled catalogues receive this authored baseline. User
                // packs must explicitly provide meaning before they can echo.
                guard bundledStationIDs.contains(station.id),
                      station.tracks.contains(where: { $0.meaning == nil }) else { return station }
                var enriched = station
                enriched.tracks = station.tracks.map { track in
                    var authored = track
                    authored.meaning = track.meaning ?? authoredBundledMeaning(for: track)
                    return authored
                }
                return enriched
            }
    }

    /// Listed presets only. Hidden frequencies remain resolvable by ID and by
    /// landing on their exact dial step through `nearestStation`.
    static func stations(unlockedPackIDs: Set<String> = []) -> [RadioStation] {
        stations(in: availableStations(unlockedPackIDs: unlockedPackIDs))
    }

    static func stations(in available: [RadioStation]) -> [RadioStation] {
        available.filter { !hiddenStationIDs.contains($0.id) }
    }

    static func station(id: String?, unlockedPackIDs: Set<String> = []) -> RadioStation? {
        guard let id else { return nil }
        return station(id: id, in: availableStations(unlockedPackIDs: unlockedPackIDs))
    }

    static func station(id: String?, in available: [RadioStation]) -> RadioStation? {
        guard let id else { return nil }
        return available.first { $0.id == id }
    }

    static func nearestStation(to frequency: Double, unlockedPackIDs: Set<String> = []) -> RadioStation? {
        let available = availableStations(unlockedPackIDs: unlockedPackIDs)
        if let hidden = available.first(where: {
            hiddenStationIDs.contains($0.id) && abs($0.frequency - frequency) < 0.051
        }) {
            return hidden
        }
        return available
            .filter { !hiddenStationIDs.contains($0.id) }
            .min { abs($0.frequency - frequency) < abs($1.frequency - frequency) }
    }

    /// A station only "locks" when the dial is close enough to the frequency.
    /// Hidden pirate frequencies require the exact dial step; listed stations
    /// have a little analog forgiveness.
    static func tunedStation(to frequency: Double, unlockedPackIDs: Set<String> = []) -> RadioStation? {
        tunedStation(to: frequency, in: availableStations(unlockedPackIDs: unlockedPackIDs))
    }

    static func tunedStation(to frequency: Double, in available: [RadioStation]) -> RadioStation? {
        if let hidden = available.first(where: {
            hiddenStationIDs.contains($0.id) && abs($0.frequency - frequency) < 0.051
        }) {
            return hidden
        }
        guard let nearest = available
            .filter({ !hiddenStationIDs.contains($0.id) })
            .min(by: { abs($0.frequency - frequency) < abs($1.frequency - frequency) }),
              abs(nearest.frequency - frequency) < 0.35 else {
            return nil
        }
        return nearest
    }

    /// How close the dial sits to a broadcast it has not caught yet, from 0
    /// (open band) to 1 (right at the edge of a station's capture). Drives the
    /// static between stations: the whistle falls and almost-words rise as a
    /// station nears. Hidden stations bleed through over a narrower reach.
    static func staticProximity(at frequency: Double, in available: [RadioStation]) -> Double {
        available.reduce(0) { closest, station in
            let hidden = hiddenStationIDs.contains(station.id)
            let capture = hidden ? 0.051 : 0.35
            let reach = hidden ? 0.45 : 1.6
            let distance = abs(station.frequency - frequency)
            let proximity = 1 - (distance - capture) / reach
            return max(closest, min(1, max(0, proximity)))
        }
    }

    /// The tuned station's atmosphere line, for coloring generated prose.
    static func atmosphereLine(
        state: RadioPlaybackState,
        unlockedPackIDs: Set<String> = [],
        worldEvents: [ResolvedWorldEvent] = []
    ) -> String? {
        let stationLine = station(id: state.activeStationID, unlockedPackIDs: unlockedPackIDs)?.atmosphereLine
        let eventLine = worldEvents.radioAtmosphereLine
        switch (stationLine, eventLine) {
        case let (station?, event?):
            return "\(station) | \(event)"
        case let (station?, nil):
            return station
        case let (nil, event?):
            return event
        case (nil, nil):
            return nil
        }
    }

    /// Days of distinct listening before a station can begin forming a
    /// constellation. The companion-style "you and X keep meeting" thread.
    static let listeningNoticeDays = 3

    /// Continuity signals for stations the reader keeps returning to. Fed into
    /// the constellation keeper so a beloved station becomes a named companion.
    static func listeningSignals(
        state: RadioPlaybackState,
        unlockedPackIDs: Set<String> = [],
        now: Date = Date()
    ) -> [LiteraryContinuitySignal] {
        (state.listening ?? [:]).compactMap { stationID, entry -> LiteraryContinuitySignal? in
            guard entry.daysHeard >= listeningNoticeDays,
                  let station = station(id: stationID, unlockedPackIDs: unlockedPackIDs) else {
                return nil
            }
            let strength = min(96, 42 + entry.daysHeard * 6 + min(entry.sessions, 8))
            return LiteraryContinuitySignal(
                id: "radio-listening-\(stationID)",
                kind: .listening,
                subjectID: "radio:\(stationID)",
                subjectName: station.title,
                line: "You and \(station.title) keep meeting: \(entry.daysHeard) days on the dial now.",
                evidencePageIDs: [],
                relatedEntityIDs: station.hostEntityID.map { [$0] } ?? [],
                tags: ["radio", "listening", "station:\(stationID)"],
                firstSeenAt: entry.firstHeardAt ?? now,
                lastSeenAt: entry.lastHeardAt ?? now,
                strength: strength
            )
        }
        .sorted { $0.strength > $1.strength }
    }

    /// Distinct days a station must be heard, while it stays the tuned station,
    /// before it grants its signature held effect (real stakes beyond curation).
    static let heldEffectDays = 4

    /// The station currently tuned AND heard enough distinct days to have earned
    /// its held effect. Nil otherwise.
    static func heldStationID(state: RadioPlaybackState) -> String? {
        guard let id = state.activeStationID, state.isTuned,
              state.daysHeard(stationID: id) >= heldEffectDays else {
            return nil
        }
        return id
    }

    /// Held-station effect on Routine's tide: Thornwave lets the grey lean
    /// nearer (a dark-fae bargain), Fae-Fi's brightness pushes it back. Always
    /// distress-safe because NothingTide forces grey to 0 under distress.
    static func greyShift(state: RadioPlaybackState, now: Date = Date()) -> Int {
        switch heldStationID(state: state) {
        case "thornwave": return 1
        case "fae-fi": return -1
        default: return 0
        }
    }

    /// Held-station effect on curation beyond the base station boosts: Mothlight
    /// Beats, held, becomes a long memory: old pages return more readily.
    static func heldSurfaceBoosts(state: RadioPlaybackState) -> [BookPageType: Int] {
        switch heldStationID(state: state) {
        case "mothlight-beats": return [.bookRemembered: 8]
        default: return [:]
        }
    }

    static func surfaceBoosts(state: RadioPlaybackState, unlockedPackIDs: Set<String> = []) -> [BookPageType: Int] {
        guard let station = station(id: state.activeStationID, unlockedPackIDs: unlockedPackIDs) else {
            return [:]
        }
        return station.effects.reduce(into: [:]) { result, effect in
            result[effect.pageType, default: 0] += effect.boost
        }
    }

    static func currentInterlude(state: RadioPlaybackState, unlockedPackIDs: Set<String> = [], now: Date = Date()) -> String? {
        guard state.activeStationID != nil else { return nil }
        return currentInterlude(state: state, in: availableStations(unlockedPackIDs: unlockedPackIDs), now: now)
    }

    static func currentInterlude(state: RadioPlaybackState, in available: [RadioStation], now: Date = Date()) -> String? {
        guard let station = station(id: state.activeStationID, in: available),
              !station.interludeTitles.isEmpty else {
            return nil
        }
        let seedDate = state.lastTunedAt ?? state.startedAt ?? now
        let slot = Int(now.timeIntervalSince(seedDate) / 900)
        let index = abs(station.id.stableHash + slot) % station.interludeTitles.count
        return station.interludeTitles[index]
    }

    // MARK: - Alive playout curation

    /// Pick a song without walking catalog order. The selector honors optional
    /// world gates, cools recently heard tracks, avoids immediate repeats, and
    /// uses weighted rendezvous scoring so adding a track does not reshuffle the
    /// whole catalog into a new disguised sequence.
    static func curatedTrack(
        station: RadioStation,
        previousTrackID: String?,
        recentTrackIDs: [String] = [],
        playTurn: Int,
        context: RadioWorldContext,
        sessionSeed: String,
        now: Date = Date()
    ) -> RadioTrack? {
        guard !station.tracks.isEmpty else { return nil }
        let contextual = station.tracks.filter { context.satisfies($0.conditions) }
        let unconditional = station.tracks.filter {
            $0.conditions == nil || $0.conditions?.isUnconditional == true
        }
        // A contextual catalog must never leak a gated future track merely
        // because no current gate matched. Fall back to ordinary station music.
        let eligible = contextual.isEmpty
            ? (unconditional.isEmpty ? station.tracks : unconditional)
            : contextual
        let recent = Set(recentTrackIDs)
        let fresh = eligible.filter { $0.id != previousTrackID && !recent.contains($0.id) }
        let nonRepeating = eligible.filter { $0.id != previousTrackID }
        let pool = !fresh.isEmpty ? fresh : !nonRepeating.isEmpty ? nonRepeating : eligible
        let slot = Int(now.timeIntervalSince1970 / 1_800)
        return pool.min { left, right in
            aliveScore(
                seed: "\(sessionSeed)|track|\(station.id)|\(previousTrackID ?? "start")|\(playTurn)|\(slot)|\(context.timeOfDay)|\(left.id)",
                weight: Double(left.resolvedWeight)
                    * experienceTrackMultiplier(left, context: context)
            ) < aliveScore(
                seed: "\(sessionSeed)|track|\(station.id)|\(previousTrackID ?? "start")|\(playTurn)|\(slot)|\(context.timeOfDay)|\(right.id)",
                weight: Double(right.resolvedWeight)
                    * experienceTrackMultiplier(right, context: context)
            )
        }
    }

    /// DJ cadence breathes: usually one or two songs between breaks, with a
    /// song-bound transition more likely to speak. Two quiet songs force the
    /// next eligible break, so randomness never becomes a silent station.
    static func shouldBanter(
        songsSinceLastBanter: Int,
        state: RadioPlaybackState,
        context: RadioWorldContext,
        justFinishedTrackID: String?,
        upcomingTrackID: String?,
        unlockedPackIDs: Set<String> = [],
        additionalBanters: [RadioBanter] = [],
        owedBanterIDs: Set<String> = [],
        now: Date = Date()
    ) -> Bool {
        guard songsSinceLastBanter > 0,
              let station = station(id: state.activeStationID, unlockedPackIDs: unlockedPackIDs) else {
            return false
        }
        let banters = station.resolvedBanters + additionalBanters
        guard !banters.isEmpty || !context.pageContext.storyConsequenceEchoes.isEmpty else { return false }
        if songsSinceLastBanter >= 2 { return true }
        // A break the reader has never heard speaks at the very next seam.
        if banters.contains(where: {
            owedBanterIDs.contains($0.id)
                && context.satisfies($0.conditions)
                && $0.placementFits(justFinishedTrackID: justFinishedTrackID, upcomingTrackID: upcomingTrackID)
        }) { return true }
        let hasBoundMoment = banters.contains {
            $0.isBound
                && context.satisfies($0.conditions)
                && $0.placementFits(
                    justFinishedTrackID: justFinishedTrackID,
                    upcomingTrackID: upcomingTrackID
                )
        }
        let hasAttendedFocus = context.experienceProgram?.focusCue.map {
            $0.stage != .displayed && $0.stage != .dismissed
        } ?? false
        let probability = hasBoundMoment ? 0.82 : hasAttendedFocus ? 0.70 : 0.58
        let session = state.startedAt?.timeIntervalSince1970 ?? now.timeIntervalSince1970
        let slot = Int(now.timeIntervalSince1970 / 300)
        let roll = stableUnit("\(station.id)|cadence|\(session)|\(slot)|\(state.lastTrackID ?? "none")")
        return roll < probability
    }

    /// Pick the next DJ break from the whole eligible catalog. The persisted
    /// history turns the catalog into a randomly scored bag: eligible clips are
    /// exhausted before a repeat, while category cooling, world state, and
    /// song-bound placement keep the order from becoming a fixed pattern.
    static func nextBanter(
        state: RadioPlaybackState,
        context: RadioWorldContext,
        unlockedPackIDs: Set<String> = [],
        additionalBanters: [RadioBanter] = [],
        owedBanterIDs: Set<String> = [],
        justFinishedTrackID: String? = nil,
        upcomingTrackID: String? = nil,
        now: Date = Date()
    ) -> RadioBanter? {
        guard let station = station(id: state.activeStationID, unlockedPackIDs: unlockedPackIDs) else {
            return nil
        }
        var extendedStation = station
        if !additionalBanters.isEmpty {
            extendedStation.banters = station.resolvedBanters + additionalBanters
        }
        return nextBanter(
            station: extendedStation,
            state: state,
            context: context,
            owedBanterIDs: owedBanterIDs,
            justFinishedTrackID: justFinishedTrackID,
            upcomingTrackID: upcomingTrackID,
            now: now
        )
    }

    /// Pure-station form used by pack validation and simulations before a
    /// station has been installed in the global registry.
    static func nextBanter(
        station: RadioStation,
        state: RadioPlaybackState,
        context: RadioWorldContext,
        owedBanterIDs: Set<String> = [],
        justFinishedTrackID: String? = nil,
        upcomingTrackID: String? = nil,
        now: Date = Date()
    ) -> RadioBanter? {
        let all = station.resolvedBanters + consequenceBanters(
            station: station,
            receipts: context.pageContext.storyConsequenceEchoes,
            now: now
        )
        guard !all.isEmpty else { return nil }

        // Eligible = world conditions satisfied AND (for song-bound transitions)
        // sitting on the correct side of the right song.
        let eligible = all.filter {
            context.satisfies($0.conditions)
                && $0.placementFits(justFinishedTrackID: justFinishedTrackID, upcomingTrackID: upcomingTrackID)
        }
        guard !eligible.isEmpty else { return nil }

        let recentIDs = state.recentBanterIDs ?? []
        let recent = Set(recentIDs)
        let seedDate = state.lastTunedAt ?? state.startedAt ?? now
        let slot = Int(now.timeIntervalSince(seedDate) / 900)

        // A break the reader has never heard (a month's first appearance) goes
        // ahead of the whole bag. Once it has aired it is an ordinary entry.
        let owed = eligible.filter { owedBanterIDs.contains($0.id) }
        if let first = owed.min(by: { $0.id < $1.id }) { return first }

        let fresh = eligible.filter { !recent.contains($0.id) }
        var pool = !fresh.isEmpty
            ? fresh
            : eligible.filter { $0.id != recentIDs.last }
        if pool.isEmpty { pool = eligible }

        let recentCategories = Set(recentIDs.suffix(2).compactMap { id in
            all.first(where: { $0.id == id })?.category
        })
        let categoryFresh = pool.filter { !recentCategories.contains($0.category) }
        if !categoryFresh.isEmpty { pool = categoryFresh }

        let session = seedDate.timeIntervalSince1970
        return pool.min { left, right in
            aliveScore(
                seed: "\(station.id)|banter|\(session)|\(slot)|\(justFinishedTrackID ?? "none")|\(upcomingTrackID ?? "none")|\(left.id)",
                weight: banterCurationWeight(left, state: state, context: context, now: now)
            ) < aliveScore(
                seed: "\(station.id)|banter|\(session)|\(slot)|\(justFinishedTrackID ?? "none")|\(upcomingTrackID ?? "none")|\(right.id)",
                weight: banterCurationWeight(right, state: state, context: context, now: now)
            )
        }
    }

    private static func consequenceBanters(
        station: RadioStation,
        receipts: [StoryConsequenceReceipt],
        now: Date
    ) -> [RadioBanter] {
        receipts
            .filter {
                $0.significance >= .turn &&
                    $0.createdAt <= now &&
                    now.timeIntervalSince($0.createdAt) <= StoryConsequenceLedger.radioEchoLifetime &&
                    $0.radioEchoLine != nil
            }
            .sorted {
                if $0.significance == $1.significance { return $0.createdAt > $1.createdAt }
                return $0.significance > $1.significance
            }
            .prefix(4)
            .compactMap { receipt in
                guard let line = receipt.radioEchoLine else { return nil }
                let caption: String
                switch station.id {
                case "thornwave":
                    caption = "Wicker has been asked not to announce this, which is why he is announcing it: \(line)"
                case "fae-fi":
                    caption = "A bright little correction from the Stacks: \(line)"
                case "mothlight-beats":
                    caption = "From the late shelves, where consequences keep their own hours: \(line)"
                default:
                    caption = "A note has crossed the Academy wire: \(line)"
                }
                return RadioBanter(
                    id: "consequence-banter:\(receipt.id):\(station.id)",
                    category: receipt.significance == .rupture ? .gossip : .news,
                    assetName: nil,
                    caption: String(caption.prefix(320)),
                    conditions: nil,
                    weight: receipt.significance == .rupture ? 8 : 5
                )
            }
    }

    private static func banterCurationWeight(
        _ banter: RadioBanter,
        state: RadioPlaybackState,
        context: RadioWorldContext,
        now: Date
    ) -> Double {
        var weight = Double(banter.resolvedWeight)
        switch banter.category {
        case .stationID:
            weight *= (state.recentBanterIDs?.isEmpty ?? true) ? 2.2 : 0.65
        case .transition:
            if banter.isBound { weight *= 2.1 }
        case .sponsor:
            weight *= 0.72
        case .gossip:
            if context.timeOfDay == "dusk" || context.timeOfDay == "night" || context.grey >= 35 {
                weight *= 1.45
            }
        case .news:
            if Calendar.current.component(.minute, from: now) < 12 || context.festivalActive {
                weight *= 1.75
            }
        case .network:
            weight *= 1.1
        }
        if let conditions = banter.conditions {
            if conditions.pageTypes != nil || conditions.lastKeptPageTypes != nil {
                weight *= 1.75
            }
            if conditions.weatherTags != nil {
                weight *= 1.35
            }
            if conditions.minKeptToday != nil || conditions.sourceTags != nil || conditions.sourceIDs != nil {
                weight *= 1.25
            }
            if conditions.timeOfDay != nil && !conditions.isUnconditional {
                weight *= 1.1
            }
        }
        if let program = context.experienceProgram {
            let function = program.nextBroadcastFunction
            let hasPersonalGate = banter.conditions.map {
                $0.pageTypes != nil || $0.lastKeptPageTypes != nil
                    || $0.sourceIDs != nil || $0.sourceTags != nil
            } ?? false
            if program.nextBroadcastIsAutonomous {
                switch banter.category {
                case .stationID, .news, .network, .gossip:
                    weight *= 1.9
                case .transition:
                    weight *= 1.15
                case .sponsor:
                    weight *= 1.0
                }
                if hasPersonalGate { weight *= 0.45 }
            } else {
                let terms = program.radioAffinityTerms
                let overlap = experienceWords(for: banter).intersection(terms).count
                weight *= 1 + min(4.0, Double(overlap)) * 0.52
                if let focus = program.focusCue {
                    if banter.conditions?.pageTypes?.contains(focus.type) == true {
                        weight *= 2.1
                    }
                    if banter.conditions?.sourceIDs?
                        .map(RadioPageContext.normalize)
                        .contains(RadioPageContext.normalize(focus.sourceID)) == true {
                        weight *= 2.25
                    }
                }
                switch function {
                case .stationNative:
                    break
                case .establish:
                    if banter.category == .stationID || banter.category == .transition {
                        weight *= 1.35
                    }
                case .resonate:
                    if hasPersonalGate || banter.isBound { weight *= 1.4 }
                case .complicate:
                    if banter.category == .gossip || banter.category == .news {
                        weight *= 1.55
                    }
                case .afterimage:
                    if banter.category == .transition || banter.isBound { weight *= 1.5 }
                case .release:
                    if banter.category == .stationID || banter.category == .network {
                        weight *= 1.6
                    }
                    if hasPersonalGate { weight *= 0.6 }
                }
            }
        }
        return weight
    }

    private static func experienceTrackMultiplier(
        _ track: RadioTrack,
        context: RadioWorldContext
    ) -> Double {
        guard let program = context.experienceProgram else { return 1 }
        if program.nextBroadcastIsAutonomous { return 1 }
        let terms = program.radioAffinityTerms
        let overlap = experienceWords(for: track).intersection(terms).count
        var multiplier = 1 + min(5.0, Double(overlap)) * 0.58
        switch program.nextBroadcastFunction {
        case .stationNative:
            return 1
        case .establish:
            multiplier *= experienceWords(for: track)
                .isDisjoint(with: ["arrival", "opening", "light", "morning", "threshold"]) ? 1 : 1.35
        case .resonate:
            if overlap > 0 { multiplier *= 1.25 }
        case .complicate:
            multiplier *= experienceWords(for: track)
                .isDisjoint(with: ["strange", "wild", "dark", "mystery", "storm", "mischief"]) ? 1 : 1.55
        case .afterimage:
            multiplier *= experienceWords(for: track)
                .isDisjoint(with: ["memory", "glow", "dream", "tender", "home", "echo"]) ? 1 : 1.55
        case .release:
            if overlap > 0 {
                multiplier *= 0.55
            }
            multiplier *= experienceWords(for: track)
                .isDisjoint(with: ["quiet", "air", "rest", "instrumental", "ambient", "open"]) ? 1 : 1.7
        }
        return max(0.2, multiplier)
    }

    private static func experienceWords(for track: RadioTrack) -> Set<String> {
        experienceWords(in:
            track.moodTags
                + (track.meaning?.themeTags ?? [])
                + (track.meaning?.imageTags ?? [])
                + [track.meaning?.ordinaryLifeCue ?? ""]
        )
    }

    private static func experienceWords(for banter: RadioBanter) -> Set<String> {
        var values = [banter.category.rawValue, banter.caption]
        if let conditions = banter.conditions {
            values += conditions.pageTypes?.map(\.rawValue) ?? []
            values += conditions.lastKeptPageTypes?.map(\.rawValue) ?? []
            values += conditions.sourceIDs ?? []
            values += conditions.sourceTags ?? []
            values += conditions.weatherTags ?? []
        }
        return experienceWords(in: values)
    }

    private static func experienceWords(in values: [String]) -> Set<String> {
        Set(values.flatMap { value in
            value.lowercased()
                .split { character in
                    !character.isLetter && !character.isNumber
                }
                .map(String.init)
                .filter { $0.count > 2 }
        })
    }

    private static func aliveScore(seed: String, weight: Double) -> Double {
        -log(max(stableUnit(seed), 0.000_001)) / max(weight, 0.05)
    }

    private static func stableUnit(_ seed: String) -> Double {
        let bucket = UInt(bitPattern: seed.stableHash) % 9_007_199_254_740_991
        return Double(bucket + 1) / 9_007_199_254_740_992.0
    }
}

struct BodySourceSignal: Equatable {
    struct Metric: Codable, Equatable, Identifiable {
        var id: String
        var label: String
        var value: String
        var unit: String
        var kind: String
        var observedAt: Date?

        init(id: String, label: String, value: String, unit: String = "", kind: String = "quantity", observedAt: Date? = nil) {
            self.id = id
            self.label = label
            self.value = value
            self.unit = unit
            self.kind = kind
            self.observedAt = observedAt
        }

        var displayText: String {
            [label, value, unit].filter { !$0.isEmpty }.joined(separator: " ")
        }
    }

    var status: String
    var score: Int
    var phrase: String
    var metrics: [Metric] = []
    /// Last night: first fell asleep, last woke. Not a metric, because metrics
    /// are shown and prompted as text.
    var sleepStart: Date? = nil
    var sleepEnd: Date? = nil
    /// Daylight, workouts, mindful minutes, a logged mood, surrounding sound
    /// and stairs: for noticing, kept off `metrics` for the same reason.
    var extras: BodyExtras? = nil
    var lastWorkoutEndedAt: Date? = nil

    var isAvailable: Bool {
        !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct WeatherSourceSignal: Equatable {
    var phrase: String
    var source: String
    var currentTemperature: String?
    var forecast: String?
    var conditionSymbolName: String
    /// The same sky, in the form the paper can draw.
    ///
    /// Optional because this signal is also built from a phrase alone — by the
    /// fakes, by tests, and by anything reconstructing a reading it did not
    /// fetch. Only a live forecast carries the measured precipitation, wind,
    /// and observation time the leaf needs, and a sky the Book cannot vouch
    /// for should not be wetting the page. See `Shared/SkyOnTheLeaf.swift`.
    ///
    /// Carries the next several hours as well as the moment it was read, so
    /// the leaf can follow the weather between reads.
    var skyOutlook: PaperSkyOutlook?
    /// The same reading as numbers, for noticing. Only a live forecast has it.
    var measurements: WeatherMeasurements?
    /// The sea, the air and the aurora at the same reading, for noticing.
    /// Each absent where it doesn't apply (inland, outside Europe for pollen).
    var sea: SeaReading?
    var air: AirReading?
    var kpIndex: Double?

    /// The sky as measured when this was read.
    var sky: PaperSky? { skyOutlook?.current }

    var isAvailable: Bool {
        !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    init(
        phrase: String,
        source: String,
        currentTemperature: String? = nil,
        forecast: String? = nil,
        conditionSymbolName: String? = nil,
        skyOutlook: PaperSkyOutlook? = nil,
        measurements: WeatherMeasurements? = nil
    ) {
        self.phrase = phrase
        self.source = source
        self.measurements = measurements
        self.currentTemperature = currentTemperature ?? Self.extractTemperature(from: phrase)
        self.forecast = forecast ?? Self.extractForecast(from: phrase)
        self.conditionSymbolName = conditionSymbolName ?? Self.symbolName(for: phrase)
        self.skyOutlook = skyOutlook
    }

    private static func extractTemperature(from phrase: String) -> String? {
        guard let range = phrase.range(of: #"[-+]?\d{1,3}\s?°?\s?[FC]?"#, options: .regularExpression) else {
            return nil
        }
        let value = String(phrase[range]).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private static func extractForecast(from phrase: String) -> String? {
        let lowered = phrase.lowercased()
        let markers = ["forecast:", "later:", "tonight:", "tomorrow:"]
        for marker in markers {
            guard let range = lowered.range(of: marker) else { continue }
            let start = phrase.index(phrase.startIndex, offsetBy: lowered.distance(from: lowered.startIndex, to: range.upperBound))
            let value = phrase[start...].trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        return nil
    }

    private static func symbolName(for phrase: String) -> String {
        let lowered = phrase.lowercased()
        if lowered.contains("storm") || lowered.contains("thunder") {
            return "cloud.bolt.rain"
        }
        if lowered.contains("snow") || lowered.contains("sleet") || lowered.contains("ice") {
            return "snowflake"
        }
        if lowered.contains("rain") || lowered.contains("drizzle") || lowered.contains("shower") {
            return "cloud.rain"
        }
        if lowered.contains("fog") || lowered.contains("mist") || lowered.contains("haze") {
            return "cloud.fog"
        }
        if lowered.contains("wind") || lowered.contains("gust") || lowered.contains("breez") {
            return "wind"
        }
        if lowered.contains("cloud") || lowered.contains("overcast") {
            return "cloud"
        }
        if lowered.contains("clear") || lowered.contains("sun") || lowered.contains("bright") {
            return "sun.max"
        }
        return "cloud.sun"
    }
}

struct EnchantedWeatherSignal: Equatable {
    var summary: String
    var enchantified: String
    var selector: String
    var symbolName: String
}

struct MoonPhase: Equatable {
    var name: String
    var symbolName: String
    var illuminatedFraction: Double
    var ageDays: Double
    var enchantedLine: String
}

/// Pure local astronomy: close enough for a storybook (within a few hours
/// of the true phase), no network or location required.
enum MoonPhaseCalendar {
    static let synodicMonthDays = 29.530588853

    private static let referenceNewMoon: Date = {
        // 2000-01-06 18:14 UTC, a well-known new moon epoch.
        var components = DateComponents()
        components.year = 2000
        components.month = 1
        components.day = 6
        components.hour = 18
        components.minute = 14
        components.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: components) ?? Date(timeIntervalSince1970: 947182440)
    }()

    /// The next calendar day (after the given date) that reads as a New Moon -
    /// when the Goblin Market opens.
    static func nextNewMoon(after date: Date = Date(), calendar: Calendar = .current) -> Date {
        var probe = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: date) ?? date)
        for _ in 0..<35 {
            if phase(on: probe).name == "New Moon" { return probe }
            probe = calendar.date(byAdding: .day, value: 1, to: probe) ?? probe
        }
        return probe
    }

    /// The next calendar day (after the given date) that reads as a Full Moon -
    /// when the Luminous Gathering is kept.
    static func nextFullMoon(after date: Date = Date(), calendar: Calendar = .current) -> Date {
        var probe = calendar.startOfDay(for: calendar.date(byAdding: .day, value: 1, to: date) ?? date)
        for _ in 0..<35 {
            if phase(on: probe).name == "Full Moon" { return probe }
            probe = calendar.date(byAdding: .day, value: 1, to: probe) ?? probe
        }
        return probe
    }

    static func phase(on date: Date = Date()) -> MoonPhase {
        let elapsed = date.timeIntervalSince(referenceNewMoon) / 86_400
        let age = elapsed.truncatingRemainder(dividingBy: synodicMonthDays)
        let normalizedAge = age < 0 ? age + synodicMonthDays : age
        let cyclePosition = normalizedAge / synodicMonthDays
        let illumination = (1 - cos(2 * Double.pi * cyclePosition)) / 2
        let index = Int((cyclePosition * 8).rounded()) % 8

        let (name, symbolName, line): (String, String, String)
        switch index {
        case 0:
            (name, symbolName, line) = (
                "New Moon",
                "moonphase.new.moon",
                "The moon is a held breath tonight, a page before the first word."
            )
        case 1:
            (name, symbolName, line) = (
                "Waxing Crescent",
                "moonphase.waxing.crescent",
                "A thin silver paring of moon is just beginning to write itself."
            )
        case 2:
            (name, symbolName, line) = (
                "First Quarter",
                "moonphase.first.quarter",
                "Half the moon is lit tonight, like a door left ajar."
            )
        case 3:
            (name, symbolName, line) = (
                "Waxing Gibbous",
                "moonphase.waxing.gibbous",
                "The moon is fattening toward full, gathering light like gossip."
            )
        case 4:
            (name, symbolName, line) = (
                "Full Moon",
                "moonphase.full.moon",
                "The moon is full. Every margin of the night is annotated."
            )
        case 5:
            (name, symbolName, line) = (
                "Waning Gibbous",
                "moonphase.waning.gibbous",
                "The moon is giving its light back now, a little each night."
            )
        case 6:
            (name, symbolName, line) = (
                "Last Quarter",
                "moonphase.last.quarter",
                "Half-lit and leaving: the moon keeps only what matters."
            )
        default:
            (name, symbolName, line) = (
                "Waning Crescent",
                "moonphase.waning.crescent",
                "The last sliver of moon hangs like a closing parenthesis."
            )
        }

        return MoonPhase(
            name: name,
            symbolName: symbolName,
            illuminatedFraction: illumination,
            ageDays: normalizedAge,
            enchantedLine: line
        )
    }
}

enum AnchorKind: String, Codable, CaseIterable, Equatable {
    case notice = "NOTICE"
    case embark = "EMBARK"
    case sense = "SENSE"
    case write = "WRITE"
    case rest = "REST"

    var title: String {
        switch self {
        case .notice: return "Notice"
        case .embark: return "Embark"
        case .sense: return "Sense"
        case .write: return "Write"
        case .rest: return "Rest"
        }
    }
}

struct AnchorRecord: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var latitude: Double
    var longitude: Double
    var radiusMeters: Double
    var kind: AnchorKind
    var belief: Int
    var created: String
    var weather: String
    var moon: String
    var season: String
    var playerWords: String
    var academyEcho: String
    var outerStacksRoom: String
    var fae: String
    var miniStory: String
    var localRule: String
    var visitCount: Int
    var lastVisited: String
    /// A reader-confirmed factual receipt for the real place beneath this
    /// Anchor. Older saves decode without one; the Outer Stacks remain usable
    /// from the reader's own name and words alone.
    var place: AnchorPlaceIdentity? = nil
    /// The room's chosen emotional weather, kept so later Anchors can avoid
    /// unconsciously rebuilding the same atmosphere.
    var emotionalRegister: String? = nil

    var storyName: String {
        guard let place, !place.usesRealNameInStory else { return name }
        let kind = place.category.nonEmpty ?? "place"
        return "this \(kind) Anchor"
    }

    func distanceMeters(to latitude: Double, longitude: Double) -> Double {
        AnchorMath.distanceMeters(
            fromLatitude: self.latitude,
            longitude: self.longitude,
            toLatitude: latitude,
            longitude: longitude
        )
    }

    func checkedIn(on date: Date, calendar: Calendar = .current, beliefGiven: Int = AnchorRegistry.checkInBeliefReward) -> AnchorRecord {
        var updated = self
        updated.visitCount += 1
        updated.belief += max(0, beliefGiven)
        updated.lastVisited = AnchorRegistry.visitDateFormatter.string(from: date)
        return updated
    }
}

/// Factual Apple Maps context that the reader explicitly accepted while
/// anchoring. It is evidence for the fiction, never permission to invent facts
/// about a business, its workers, or its history.
struct AnchorPlaceIdentity: Codable, Equatable {
    var name: String
    var category: String
    /// Apple's taxonomy key for this place, when Maps supplied one. This is
    /// what the Book reasons about; `category` is what it prints.
    var categoryKey: String? = nil
    var locality: String
    var latitude: Double
    var longitude: Double
    var matchDistanceMeters: Double
    var usesRealNameInStory: Bool
    var source: String = "Apple Maps"

    var promptLine: String {
        let town = locality.nonEmpty.map { ", \($0)" } ?? ""
        let displayName = usesRealNameInStory ? name : "(real name veiled)"
        return "\(displayName): \(category)\(town), \(Int(matchDistanceMeters.rounded()))m from the GPS reading"
    }
}

enum AnchorTurnBuilder {
    static func turn(anchor: AnchorRecord, visitMode: String, slotKey: String) -> StoryTurn {
        let roomName = anchor.storyName.nonEmpty ?? "This Anchor Room"
        let keeper = anchor.fae.nonEmpty ?? roomName
        let rule = anchor.localRule.nonEmpty ?? "the room won't open further until it's noticed with care"
        let isFirstVisit = visitMode == "FIRST_VISIT"
        let candidates: [StoryTurnKind] = isFirstVisit
            ? [.revealWant, .factLearned, .realNoticing]
            : [.relationshipShift, .factLearned, .revealWant]
        let turnKind = candidates[abs("\(slotKey)-anchor-turn".stableHash) % candidates.count]

        let want = isFirstVisit
            ? "to show the reader what \(roomName) has been waiting to have noticed"
            : "to show the reader it kept its small story since visit \(anchor.visitCount)"
        let obstacle = isFirstVisit
            ? "\(rule) before the threshold will trust a stranger"
            : "\(rule), and memory asks for proof that the reader returned with attention"

        let statement: String
        if isFirstVisit {
            statement = "\(roomName) reveals what it has been holding, and the reader is no longer a stranger to it."
        } else {
            statement = "\(roomName)'s small story takes its next real step, and it shows the reader it remembered them."
        }

        let landings: [String: String] = [
            "slice-of-life": "The room trusts the reader with one more exact, kept detail; the bond warms a notch.",
            "progress-arc": "\(keeper) reveals the next piece of what it guards, and the room's story moves a step deeper into the stacks.",
            "surprise": "Something beside this place gives under the reader's attention, stirs, and may call back later."
        ]

        return StoryTurn(
            kind: turnKind,
            character: keeper,
            want: want,
            obstacle: obstacle,
            statement: statement,
            register: .quiet,
            landings: landings
        )
    }
}

enum AnchorMiniStory {
    static let maxLength = 240

    static func advanced(previous: String, landing: String) -> String {
        let cleanLanding = landing.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanLanding.isEmpty else {
            return previous.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let prior = previous.bookPreviewSentenceLimit(1).trimmingCharacters(in: .whitespacesAndNewlines)
        let combined = prior.isEmpty
            ? cleanLanding
            : "\(cleanLanding) Before that, \(prior)"
        return clipped(combined)
    }

    static func landing(from metadata: [String: String], tags: [String]) -> String? {
        // Keeping the opening visit is not consent to one of its paths.
        guard let role = selectedChoiceRole(from: tags) else { return nil }
        if metadata["storyResultLeaf"] == "true", let result = metadata["storyResultText"]?.nonEmpty {
            // The closing paragraph holds the generated payoff. Remember what
            // actually happened rather than the earlier, generic planned turn.
            return result.components(separatedBy: "\n\n").last(where: { $0.nonEmpty != nil }) ?? result
        }
        let keyedLanding = metadata[metadataKey(for: role)]?.nonEmpty
        return keyedLanding
            ?? metadata["storyTurnStatement"]?.nonEmpty
            ?? metadata["storyResultText"]?.nonEmpty
            ?? metadata["storyResult\(resultSuffix(for: role))"]?.nonEmpty
    }

    private static func selectedChoiceRole(from tags: [String]) -> String? {
        tags
            .first { $0.hasPrefix("choice:") }
            .map { String($0.dropFirst("choice:".count)) }
            .flatMap(normalizedRole)
    }

    private static func normalizedRole(_ raw: String) -> String? {
        let compact = raw.lowercased().filter { $0.isLetter || $0.isNumber }
        switch compact {
        case "sliceoflife": return "slice-of-life"
        case "progressarc": return "progress-arc"
        case "surprise": return "surprise"
        default: return nil
        }
    }

    private static func metadataKey(for role: String) -> String {
        switch role {
        case "slice-of-life": return "storyTurnLandingSliceOfLife"
        case "progress-arc": return "storyTurnLandingProgressArc"
        default: return "storyTurnLandingSurprise"
        }
    }

    private static func resultSuffix(for role: String) -> String {
        switch role {
        case "slice-of-life": return "SliceOfLife"
        case "progress-arc": return "ProgressArc"
        default: return "Surprise"
        }
    }

    private static func clipped(_ value: String) -> String {
        let normalized = value
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard normalized.count > maxLength else { return normalized }
        let end = normalized.index(normalized.startIndex, offsetBy: maxLength - 1)
        return String(normalized[..<end]).trimmingCharacters(in: .whitespacesAndNewlines) + "..."
    }
}

struct AnchorPlaceDraft: Equatable {
    var name: String
    var words: String
    var kind: AnchorKind
    var latitude: Double
    var longitude: Double
    var place: AnchorPlaceIdentity? = nil
}

struct AnchorProximity: Codable, Equatable {
    var anchor: AnchorRecord
    var distanceMeters: Double

    var isInsideRadius: Bool {
        distanceMeters <= anchor.radiusMeters
    }

    var nextVisitCount: Int {
        anchor.visitCount + 1
    }

    var visitMode: String {
        anchor.visitCount == 0 ? "FIRST_VISIT" : "RETURN_VISIT"
    }
}

enum AnchorRegistry {
    static let proximityRadiusMeters = 200.0
    static let checkInBeliefReward = 2

    /// Anchors that no longer exist in the player's world. Stored ledgers may
    /// still contain them, so they are filtered out on load.
    static let retiredAnchorIDs: Set<String> = ["archive-of-fermentation"]

    /// Ships empty: every Anchor belongs to a player's save, never to the
    /// binary. Local anchors arrive by anchoring places in the world or
    /// by dropping a local-anchors.json into the Documents folder.
    static let defaultAnchors: [AnchorRecord] = []


    static let visitDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func nearestAnchor(to latitude: Double, longitude: Double, anchors: [AnchorRecord]) -> AnchorProximity? {
        anchors
            .map { AnchorProximity(anchor: $0, distanceMeters: $0.distanceMeters(to: latitude, longitude: longitude)) }
            .filter(\.isInsideRadius)
            .min { $0.distanceMeters < $1.distanceMeters }
    }

    static func currentSeason(for date: Date, calendar: Calendar = .current) -> String {
        let month = calendar.component(.month, from: date)
        switch month {
        case 3...5: return "Mud Season"
        case 6...8: return "Gold Season"
        case 9...11: return "Stick Season"
        default: return "Deep Winter"
        }
    }
}

/// Anchors the vault lost but the archive still remembers.
///
/// A kept Outer Stacks visit carries its Anchor's id, the reader's name for
/// the place (the Page's prompt), the room, its keeper and rule. Pages kept
/// near the place carry its coordinates. That's enough to stand the door back
/// up when the vault forgot it. The reader's anchoring words and the Maps
/// receipt aren't on any Page, so a rebuilt Anchor goes without them rather
/// than inventing them.
enum AnchorRecovery {
    /// What a visit Page says when the room hadn't been written. Not a room.
    static let placeholderRoom = "The room hasn't fully written itself yet, but the threshold is present."
    static let placeholderMiniStory = "This Anchor has a small story already in motion."

    static func recovered(from days: [BookDay], missingFrom ledger: [AnchorRecord]) -> [AnchorRecord] {
        let known = Set(ledger.map(\.id))
        var visits: [String: [BookPage]] = [:]
        var nearby: [String: [BookPage]] = [:]
        for page in days.flatMap(\.pages) {
            if let id = page.metadata?["anchorID"]?.nonEmpty, !known.contains(id),
               !AnchorRegistry.retiredAnchorIDs.contains(id) {
                visits[id, default: []].append(page)
            }
            if let id = page.context?.nearbyAnchorID?.nonEmpty, !known.contains(id) {
                nearby[id, default: []].append(page)
            }
        }
        return visits.keys.sorted().compactMap { id in
            let kept = (visits[id] ?? []).sorted { $0.createdAt < $1.createdAt }
            guard let first = kept.first, let last = kept.last,
                  let name = first.promptText.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
                    ?? first.metadata?["anchorName"]?.nonEmpty,
                  let fix = (kept + (nearby[id] ?? [])).lazy.compactMap({ page -> (Double, Double)? in
                      guard let latitude = page.context?.latitude,
                            let longitude = page.context?.longitude else { return nil }
                      return (latitude, longitude)
                  }).first
            else { return nil }
            // The newest visit knows the room as it is now: mini-stories move.
            let latest = last.metadata ?? [:]
            func fact(_ key: String, skipping placeholder: String? = nil) -> String {
                let value = latest[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                return value == placeholder ? "" : value
            }
            return AnchorRecord(
                id: id,
                name: name,
                latitude: fix.0,
                longitude: fix.1,
                radiusMeters: Double(latest["radiusMeters"] ?? "") ?? AnchorRegistry.proximityRadiusMeters,
                kind: AnchorKind(rawValue: latest["anchorKind"] ?? "") ?? .notice,
                belief: 10,
                created: AnchorRegistry.visitDateFormatter.string(from: first.createdAt),
                weather: "",
                moon: "",
                season: first.metadata?["seasonShift"] ?? "",
                playerWords: "",
                academyEcho: fact("anchorAcademyEcho"),
                outerStacksRoom: fact("room", skipping: placeholderRoom),
                fae: fact("fae"),
                miniStory: fact("entityMemories", skipping: placeholderMiniStory),
                localRule: fact("localRule"),
                visitCount: kept.count,
                lastVisited: AnchorRegistry.visitDateFormatter.string(from: last.createdAt),
                emotionalRegister: fact("anchorEmotionalRegister").nonEmpty
            )
        }
    }
}

enum AnchorDoorbells {
    struct Bell: Equatable {
        var anchorID: String
        var anchorName: String
        var latitude: Double
        var longitude: Double
        var radiusMeters: Double
        var title: String
        var body: String
        var keepPrompt: String
        var tags: [String]
    }

    static let maxArmed = 4
    static let rearmDays = 3

    static func plan(anchors: [AnchorRecord], lastArmed: [String: Date], now: Date) -> [Bell] {
        anchors.sorted {
            if $0.visitCount == $1.visitCount {
                if $0.belief == $1.belief { return $0.id < $1.id }
                return $0.belief > $1.belief
            }
            return $0.visitCount > $1.visitCount
        }
        .filter { anchor in
            guard let armed = lastArmed[anchor.id] else { return true }
            return now.timeIntervalSince(armed) >= Double(rearmDays) * 86_400
        }
        .prefix(maxArmed)
        .map { anchor in
            let text = "\(anchor.name) \(anchor.kind.rawValue) \(anchor.playerWords)".lowercased()
            let publicMissions = PlayfulMissionRegistry.coreMissions.filter { $0.tags.contains("public") }
            let mission = PlayfulMissionRegistry.placeMission(matching: text)
                ?? publicMissions[abs(anchor.id.stableHash) % publicMissions.count]
            return Bell(
                anchorID: anchor.id, anchorName: anchor.name,
                latitude: anchor.latitude, longitude: anchor.longitude,
                radiusMeters: max(anchor.radiusMeters, 150),
                title: "The \(anchor.name) door is lit",
                body: "You're near a page I keep open. \(mission.prompt)",
                keepPrompt: mission.proofPrompt,
                tags: mission.tags + ["anchor:\(anchor.id)", "doorbell"]
            )
        }
    }
}

enum AnchorMath {
    static func distanceMeters(
        fromLatitude latitude1: Double,
        longitude longitude1: Double,
        toLatitude latitude2: Double,
        longitude longitude2: Double
    ) -> Double {
        let earthRadius = 6_371_000.0
        let phi1 = latitude1 * .pi / 180
        let phi2 = latitude2 * .pi / 180
        let deltaPhi = (latitude2 - latitude1) * .pi / 180
        let deltaLambda = (longitude2 - longitude1) * .pi / 180
        let a = sin(deltaPhi / 2) * sin(deltaPhi / 2)
            + cos(phi1) * cos(phi2) * sin(deltaLambda / 2) * sin(deltaLambda / 2)
        return earthRadius * 2 * atan2(sqrt(a), sqrt(1 - a))
    }
}

/// A quest a character has asked of the player, tucked into the Book's
/// flyleaf. Enchantify's Inside Cover rules: at most five active at a time;
/// completed by a real-world sense act or enchantment plus proof.
struct UnwrittenElective: Codable, Identifiable, Equatable {
    var id: String
    var characterID: String
    var characterName: String
    var title: String
    var ask: String
    var whyItMatters: String
    var practiceShape: String
    var createdAt: Date
    var completedAt: Date?
    /// A clean ending chosen in the flyleaf. Resting a quest frees its slot
    /// without manufacturing proof or letting it count as completion.
    var releasedAt: Date? = nil
    var proof: String?
    var proofPhotoURL: String? = nil
    var proofLocationSummary: String? = nil
    var targetPlaceName: String? = nil
    var targetLatitude: Double? = nil
    var targetLongitude: Double? = nil
    var targetRadiusMeters: Double? = nil
    /// Present only when the quest is a favor asked by the Book itself. This
    /// lets the favor's promise resolve from the same proof Page as every other
    /// flyleaf quest without inventing a parallel quest system.
    var bookFavorID: String? = nil

    var isActive: Bool { completedAt == nil && releasedAt == nil }
    var isReleased: Bool { releasedAt != nil }

    static let maxActive = 5
    static let completionBeliefReward = BeliefEconomyPolicy.electiveCompletionReward
}

struct AcademySession: Equatable {
    enum Kind: String {
        case classSession = "class"
        case club
    }

    var id: String
    var kind: Kind
    var name: String
    var leader: String
    var leaderEntityID: String?
    var room: String
    var companions: [String]
    var teaches: String
    var style: String
    var subjectThreadID: String
}

struct AcademyLessonModule: Equatable {
    var id: String
    var sessionID: String
    var title: String
    var realSubject: String
    var concept: String
    var lectureBeats: [String]
    var demonstration: String
    var interactionPrompt: String
    var realWorldPractice: String
    /// Where the lesson sits in its room's year, from 1 (see `AcademyCurriculum`).
    var number: Int? = nil
    /// How this lesson teaches: "A real experiment", "The common trap".
    var mode: String? = nil
    /// The leader's own words at the board: the part that does the teaching.
    var lecture: String? = nil
    /// The lesson made small enough to try in two minutes, for a reader who wasn't in the room.
    var twoMinutes: String? = nil
    /// The course reading the lesson is drawn from.
    var reading: String? = nil
    /// This lesson's own worksheet, when it isn't the room's standing one.
    var practice: AcademyActivity? = nil
}

/// The hands-on portion of an Academy meeting.  Lessons keep their teaching
/// shape, but each session can now hand the reader one practice that belongs
/// to that room rather than a generic story choice.
struct AcademyActivity: Equatable {
    enum Kind: String, Equatable, Hashable {
        case compassRun
        case evidenceLog
        case thresholdPlan
        case sensoryScore
        case sentenceWorkshop
        case restCheckIn
        case enchantmentCasting
        case landingProtocol
        case souvenirCircle
        case marginalNote
        case workshopNote
        case doorProtocol
    }

    struct Field: Equatable, Identifiable {
        var id: String
        var label: String
        var placeholder: String
    }

    var id: String
    var sessionID: String
    var kind: Kind
    var title: String
    var invitation: String
    var actionTitle: String
    var fields: [Field]

    var isCompassRun: Bool { kind == .compassRun }

    /// A worksheet a month's lesson brought with it (see `AcademyCurriculum`), rather than the
    /// room's standing one. Its boxes are the whole exercise, so it gets a plain card, not the
    /// room's own staged card, which is written for the standing worksheet.
    var isLessonOwn: Bool { AcademyActivityRegistry.activities[sessionID]?.id != id }
}

/// Registry rather than prompt-only copy: this gives every class and club a
/// durable interaction contract, and makes a completed practice able to return
/// to the session which assigned it.
enum AcademyActivityRegistry {
    static let activities: [String: AcademyActivity] = [
        "art-of-the-glint": AcademyActivity(
            id: "glint-evidence-log", sessionID: "art-of-the-glint", kind: .evidenceLog,
            title: "The Glint Ledger",
            invitation: "Boggle wants facts before magic. Pick one ordinary object near you and write down three true things about it.",
            actionTitle: "Bring the evidence back",
            fields: [
                .init(id: "fact-one", label: "First fact", placeholder: "Something you can see, hear, or touch about it"),
                .init(id: "fact-two", label: "Second fact", placeholder: "Another plain fact — not what you think it means"),
                .init(id: "fact-three", label: "Third fact", placeholder: "The weirdest small detail on it")
            ]
        ),
        "wayfinding-kineticism": AcademyActivity(
            id: "wayfinding-threshold-plan", sessionID: "wayfinding-kineticism", kind: .thresholdPlan,
            title: "Mark a Threshold",
            invitation: "Momort won't sign off on a trip with no way back, or one with nothing good in it. Plan one small crossing — small enough that you'll actually finish it.",
            actionTitle: "Mark this crossing",
            fields: [
                .init(id: "threshold", label: "Where it starts", placeholder: "The door, the corner, the first step out"),
                .init(id: "destination", label: "Where it goes", placeholder: "Somewhere you'd genuinely be glad to end up"),
                // The Adventure Recipe's Delight: the bribe that gets you off the sofa.
                .init(id: "delight", label: "What you'll take for the road", placeholder: "A song, a snack, the good coat — only for this"),
                .init(id: "return", label: "How you get back", placeholder: "How this ends and you come home")
            ]
        ),
        "synesthetic-resonance": AcademyActivity(
            id: "resonance-sensory-score", sessionID: "synesthetic-resonance", kind: .sensoryScore,
            title: "Score the Room",
            invitation: "Euphony wants the room itself, not what you think about it. Answer the three boxes from where you're sitting.",
            actionTitle: "Let the room answer",
            fields: [
                .init(id: "sound", label: "One sound", placeholder: "Something you can hear right now"),
                .init(id: "color", label: "Its colour", placeholder: "If that sound had a colour, which one"),
                .init(id: "body", label: "One thing your body's doing", placeholder: "Cold hands, tight jaw, held breath, slumped back")
            ]
        ),
        "ink-binding": AcademyActivity(
            id: "ink-binding-workshop", sessionID: "ink-binding", kind: .sentenceWorkshop,
            title: "The Souvenir Workshop",
            invitation: "Villanelle wants one true sentence, then one word in it swapped for a more exact one.",
            actionTitle: "Submit the revision",
            fields: [
                .init(id: "sentence", label: "The sentence", placeholder: "One real moment from today. Don't explain it, just say it"),
                .init(id: "revision", label: "The word you changed", placeholder: "Old word → better word")
            ]
        ),
        "quiet-hours": AcademyActivity(
            id: "quiet-hours-check-in", sessionID: "quiet-hours", kind: .restCheckIn,
            title: "A Small Stop",
            invitation: "Put the page down for a minute if you can. Afterwards Stonebrook asks one question and that's it.",
            actionTitle: "Return from the pause",
            fields: [.init(id: "clarity", label: "What got clearer?", placeholder: "One sentence. \"Nothing\" is a real answer")]
        ),
        "basic-enchantments": AcademyActivity(
            id: "basic-enchantments-spellbook", sessionID: "basic-enchantments", kind: .enchantmentCasting,
            title: "Open the Spellbook",
            invitation: "Wispwood has laid out all fourteen Enchantments. Pick one, point your camera at something real, and cast it.",
            actionTitle: "Choose an Enchantment", fields: []
        ),
        "book-jumping": AcademyActivity(
            id: "book-jumping-landing-protocol", sessionID: "book-jumping", kind: .landingProtocol,
            title: "Set the Bookmark",
            invitation: "Permancer won't open a page until you've written down where you land and how you leave. Three boxes, then you're in.",
            actionTitle: "Set the protocol",
            fields: [
                .init(id: "door", label: "The way in", placeholder: "What you're stepping into"),
                .init(id: "weather", label: "What it feels like in there", placeholder: "Spooky, funny, grim, tender — the mood of the place"),
                .init(id: "exit", label: "The way out", placeholder: "What ends it and puts you back in your chair")
            ]
        ),
        "compass-running": AcademyActivity(
            id: "compass-running-field-loop", sessionID: "compass-running", kind: .compassRun,
            title: "Take the Field Gate",
            invitation: "Stonebrook has set out a full Compass Run — five short stops, North to Center. Set how far you're willing to go, do it, and bring back one true sentence.",
            actionTitle: "Begin the Compass Run", fields: []
        ),
        "compass-society": AcademyActivity(
            id: "compass-society-circle", sessionID: "compass-society", kind: .souvenirCircle,
            title: "The Souvenir Circle",
            invitation: "Nobody performs in this circle. Write one true sentence, and the question a kind listener would ask you about it.",
            actionTitle: "Read to the circle",
            fields: [
                .init(id: "souvenir", label: "Your sentence", placeholder: "One small thing you actually noticed today"),
                .init(id: "question", label: "The question back", placeholder: "Something a listener could ask about one detail in it")
            ]
        ),
        "marginalia-guild": AcademyActivity(
            id: "marginalia-future-note", sessionID: "marginalia-guild", kind: .marginalNote,
            title: "Write to a Future Reader",
            invitation: "Find a line worth keeping and write an honest note next to it. Clever is optional. Honest isn't.",
            actionTitle: "Leave the note",
            fields: [
                .init(id: "line", label: "The line you're answering", placeholder: "Copy it out, or just describe it"),
                .init(id: "note", label: "Your note in the margin", placeholder: "Say it so a stranger reading this later could answer you back")
            ]
        ),
        "inkwright-society": AcademyActivity(
            id: "inkwright-workshop-note", sessionID: "inkwright-society", kind: .workshopNote,
            title: "Find the Living Line",
            invitation: "Bring one line that's alive, and one question that could make it grow. No fixing anyone's writing here.",
            actionTitle: "Offer the workshop note",
            fields: [
                .init(id: "line", label: "The line", placeholder: "A line of your own writing, or something you heard today"),
                .init(id: "question", label: "Your question about it", placeholder: "Say what it did to you first, then ask where it could go")
            ]
        ),
        "book-jumpers": AcademyActivity(
            id: "book-jumpers-door-protocol", sessionID: "book-jumpers", kind: .doorProtocol,
            title: "Choose a Spine, Then a Door",
            invitation: "The club picks one book off the shelf, then settles the way in, the landing spot, and the way home before anybody jumps.",
            actionTitle: "Put it to the group",
            fields: [
                .init(id: "door", label: "What's the way into this book?", placeholder: "The exact scene or moment you'd step through"),
                .init(id: "landing", label: "Where do you land?", placeholder: "The first safe spot inside it"),
                .init(id: "return", label: "What gets everyone out?", placeholder: "The thing that ends the visit and sends you back")
            ]
        )
    ]

    /// The room's worksheet, or the lesson's own when the lesson brings one.
    static func activity(for sessionID: String, lessonID: String? = nil) -> AcademyActivity? {
        lessonID.flatMap { AcademyCurriculum.lesson(id: $0)?.practice } ?? activities[sessionID]
    }
}

/// The contract for the page that receives a completed Academy practice.
/// Keeping this separate from the original lesson prompt prevents a return
/// from becoming a second performance of the same classroom scene.
struct AcademyActivityDebrief: Equatable {
    var activityTitle: String
    var outcome: String

    init?(metadata: [String: String]) {
        let outcome = (metadata["academyActivityOutcome"] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !outcome.isEmpty else { return nil }
        self.activityTitle = (metadata["academyActivityTitle"] ?? "the Academy practice")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.outcome = outcome
    }

    var promptSection: String {
        """
        THIS IS A PRACTICE RETURN, NOT A REPEATED LESSON.
        The reader completed “\(activityTitle)” and submitted the following answer. This answer is source-of-truth:

        READER'S COMPLETED PRACTICE:
        \(outcome)

        RESPONSE CONTRACT: (Begin after the original classroom scene. Don't restage its entrance, demonstration, lecture, or question.) The leader must respond to at least one exact word, image, choice, or sensory detail from the submitted answer. Quote or name that detail so the reader can tell their answer was read. (Let the lesson advance by applying its concept to that exact detail. Don't merely praise, summarize, or repeat the form labels.) A companion may react, but the reader's submitted answer remains the cause of this new beat.. End with one genuinely new observation or question shaped by the answer. Don't assign the same practice again.
        """
    }

    /// A small lexical gate for generated debriefs. The prompt requires one
    /// exact detail, so a response with no overlap has not yet received the
    /// reader's work and should be repaired before it is shown.
    func isAcknowledged(in prose: String) -> Bool {
        let haystack = prose.lowercased()
        let anchors = anchorTerms
        guard !anchors.isEmpty else { return true }
        return anchors.contains { haystack.contains($0) }
    }

    var anchorTerms: [String] {
        let generic = Set([
            "about", "after", "and", "answer", "became", "before", "book", "chosen", "class",
            "color", "completed", "detail", "evidence", "field", "lesson", "moment", "one",
            "practice", "reader", "response", "room", "same", "sentence", "sound", "stance", "the",
            "thing", "this", "three", "what", "when", "where", "with", "your"
        ])
        let values = outcome
            .components(separatedBy: .newlines)
            .map { line in
                line.split(separator: ":", maxSplits: 1).last.map(String.init) ?? line
            }
            .joined(separator: " ")
        let terms = values.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .filter { $0.count >= 3 && !generic.contains($0) }
        return Array(Set(terms)).sorted { left, right in
            if left.count == right.count { return left < right }
            return left.count > right.count
        }
    }
}

/// Builds a committed Turn for a Class or Club page. The change is social and
/// rides ALONGSIDE the lesson, never replacing it: classes stay quiet and keep
/// teaching their concept, while clubs (no curriculum to protect) lean into the
/// relationship moving. This is what keeps the leader from being a mouthpiece
/// and classmates from being wallpaper.
enum AcademyTurnBuilder {
    static func turn(
        session: AcademySession,
        lesson: AcademyLessonModule?,
        isClub: Bool,
        slotKey: String
    ) -> StoryTurn {
        let leader = session.leader
        let classmate = session.companions.first ?? "another student"
        let subject = lesson?.realSubject.nonEmpty ?? session.teaches

        let candidates: [StoryTurnKind] = isClub
            ? [.relationshipShift, .changeOfHeart, .revealWant]
            : [.revealWant, .factLearned, .relationshipShift]
        let turnKind = candidates[abs("\(slotKey)-academy-turn".stableHash) % candidates.count]

        let want = isClub
            ? "to pull the reader deeper into \(session.name)'s orbit"
            : "to make \(subject) actually land for the reader, not just be recited"
        let obstacle = isClub
            ? "\(classmate) is hanging back, not sure the reader belongs yet"
            : "the lesson keeps threatening to flatten into a lecture"

        var statement: String
        switch turnKind {
        case .relationshipShift:
            statement = "What sits between the reader and \(isClub ? classmate : leader) shifts by one honest notch."
        case .changeOfHeart:
            statement = "\(leader) changes how they read the reader, and treats them differently by the end."
        case .revealWant:
            statement = "\(leader) reveals why \(subject) actually matters to them, personally."
        case .factLearned:
            statement = "One concrete thing about \(subject) clicks for the reader that didn't before."
        default:
            statement = "Something small but real changes between the reader and \(leader)."
        }
        if !isClub {
            statement += " The lesson's point still lands."
        }

        let landings: [String: String] = [
            "slice-of-life": "A quiet personal beat: \(leader) lets one human thing show, and the reader sees the teacher, not the lecture.",
            "progress-arc": isClub
                ? "\(classmate) decides the reader belongs, and \(session.name) pulls them a step further in."
                : "The concept of \(subject) is demonstrated for real, carried by \(leader)'s own stake in it.",
            "surprise": "\(classmate) reveals something sideways (about \(subject), the room, or \(leader)) that recolors the session."
        ]

        return StoryTurn(
            kind: turnKind,
            character: leader,
            want: want,
            obstacle: obstacle,
            statement: statement,
            register: isClub ? .active : .quiet,
            landings: landings
        )
    }
}

/// The Academy's canonical weekly rhythm, ported from Enchantify's
/// school-life schedule: morning class 9-11, afternoon class 1-3, clubs 7-10.
enum AcademyScheduleRegistry {
    static let classes: [String: AcademySession] = [
        "art-of-the-glint": AcademySession(
            id: "art-of-the-glint", kind: .classSession,
            name: "The Art of the Glint", leader: "Professor Lydia Boggle", leaderEntityID: "lydia-boggle",
            room: "Wing 4: The Glint Hall",
            companions: ["Zara Finch", "Aria Silverthorn", "Wilbur \"Wordplay\" Lexi"],
            teaches: "Notice (North): the Rut turns the world into wallpaper; one specific, odd detail rips the wallpaper down. Everything in the room is alive if you pay it the courtesy of noticing.",
            style: "playful, specific, concrete, with puns that conceal serious doctrine",
            subjectThreadID: "notice-north"
        ),
        "wayfinding-kineticism": AcademySession(
            id: "wayfinding-kineticism", kind: .classSession,
            name: "Wayfinding & Kineticism", leader: "Professor Kyle Momort", leaderEntityID: "professor-kyle-momort",
            room: "Wing 2: The Momentum Yard",
            companions: ["Finn Bridges", "Lara Rourck"],
            teaches: "Embark (East): breaking routine, micro-adventures, the Leap of Ink. Momort teaches it slightly corrupted: escape routes rather than arrivals; the true East is a threshold crossed with intention.",
            style: "brisk, charismatic, a little too fond of exits",
            subjectThreadID: "embark-east"
        ),
        "synesthetic-resonance": AcademySession(
            id: "synesthetic-resonance", kind: .classSession,
            name: "Synesthetic Resonance", leader: "Professor Eleanor Euphony", leaderEntityID: "professor-eleanor-euphony",
            room: "Wing 3: The Resonance Chamber",
            companions: ["Aria Silverthorn", "Elio"],
            teaches: "Sense (South): hearing colors, smelling the history of a room, the Heartbeat of the Stone. Full sensory presence as the solar moment of experience.",
            style: "lush, attentive, hears what the room is humming",
            subjectThreadID: "sense-south"
        ),
        "ink-binding": AcademySession(
            id: "ink-binding", kind: .classSession,
            name: "Ink-Binding", leader: "Professor Vivian Villanelle", leaderEntityID: "professor-vivian-villanelle",
            room: "The Inkworks",
            companions: ["Zara Finch", "Ellie Moons"],
            teaches: "Write (West): distilling an entire experience into a single permanent magical sentence. What is written is kept; what isn't written dissolves.",
            style: "exacting, lyrical, kind",
            subjectThreadID: "write-west"
        ),
        "quiet-hours": AcademySession(
            id: "quiet-hours", kind: .classSession,
            name: "Quiet Hours", leader: "Professor Cedric Stonebrook", leaderEntityID: "professor-cedric-stonebrook",
            room: "The Still Room",
            companions: ["whoever needs it that day"],
            teaches: "Rest (Center): integration and the Permission to Stop. Not a direction: the ground from which all directions emerge.",
            style: "slow, grounded, speaks in almost-koans",
            subjectThreadID: "rest-center"
        ),
        "basic-enchantments": AcademySession(
            id: "basic-enchantments", kind: .classSession,
            name: "Basic Enchantments", leader: "Professor Luna Wispwood", leaderEntityID: "professor-luna-wispwood",
            room: "The Spark Annex",
            companions: ["Finn Bridges", "Wilbur \"Wordplay\" Lexi"],
            teaches: "Casting text-based enchantments on ordinary subjects: Everything Speaks, Everything's Poetry, and how to let an object answer through close attention.",
            style: "scattered, sparking, delighted by accidents",
            subjectThreadID: "everyday-enchantments"
        ),
        "book-jumping": AcademySession(
            id: "book-jumping", kind: .classSession,
            name: "Book Jumping", leader: "Professor Permancer", leaderEntityID: "professor-permancer",
            room: "The Vault of Doors",
            companions: ["Zara Finch", "Orion Blackthorn"],
            teaches: "Entering and exiting stories safely: landing without tearing the page, reading the weather of a narrative before stepping in, and always knowing where your bookmark is.",
            style: "precise, adventurous, fiercely safety-minded",
            subjectThreadID: "book-jumping"
        ),
        "compass-running": AcademySession(
            id: "compass-running", kind: .classSession,
            name: "Compass Running", leader: "Professor Cedric Stonebrook", leaderEntityID: "professor-cedric-stonebrook",
            room: "The Open Field Gate",
            companions: ["the whole motley Saturday crew"],
            teaches: "Full N-E-S-W compass runs in the field: constraints first, magic after, one small adventure with a souvenir sentence at the end.",
            style: "practical, weathered, quietly encouraging",
            subjectThreadID: "compass-running"
        )
    ]

    static let clubs: [String: AcademySession] = [
        "compass-society": AcademySession(
            id: "compass-society", kind: .club,
            name: "The Compass Society", leader: "Zara Finch (de facto anchor)", leaderEntityID: "zara-finch",
            room: "The Secret Garden of Prose",
            companions: ["Zara Finch", "Lara Rourck", "Elio (47 Compass Runs, won't explain the 47th)"],
            teaches: "Members read their One-Sentence Souvenirs aloud with real reverence. No one mocks a sentence here. Sharing a souvenir makes it more real.",
            style: "warm, literary, slightly emotionally intense",
            subjectThreadID: "compass-society"
        ),
        "marginalia-guild": AcademySession(
            id: "marginalia-guild", kind: .club,
            name: "The Marginalia Guild", leader: "Professor Lydia Boggle (officially)", leaderEntityID: "lydia-boggle",
            room: "The Corridor of Whispered Secrets",
            companions: ["Ellie Moons", "a second-year six months deep in one mythology volume"],
            teaches: "Annotating books together and leaving notes for future readers: the best conversations are held with someone who read the same book fifty years ago and wrote something true in the margin.",
            style: "playful, curious, surprisingly deep",
            subjectThreadID: "marginalia-guild"
        ),
        "inkwright-society": AcademySession(
            id: "inkwright-society", kind: .club,
            name: "The Inkwright Society", leader: "Professor Maxwell Thorne (no relation to the Headmistress, observing)", leaderEntityID: nil,
            room: "The Bibliophonic Hall",
            companions: ["Finn Bridges", "Emberheart students with serious notebooks"],
            teaches: "Write, share, workshop: honest first, kind second. Each meeting ends with a burning: a piece read aloud, then ritually burned, its smoke becoming words absorbed into the library ceiling.",
            style: "intense, creative, committed: the writing here is meant",
            subjectThreadID: "inkwright-society"
        ),
        "book-jumpers": AcademySession(
            id: "book-jumpers", kind: .club,
            name: "The Book Jumpers", leader: "Professor Permancer", leaderEntityID: "professor-permancer",
            room: "The Vault of Doors",
            companions: ["Zara Finch", "Orion Blackthorn"],
            teaches: "Short, controlled jumps into well-mapped stories. Half the meeting is planning the landing; the other half is arguing about what counts as a door.",
            style: "adventurous, giddy, strictly rule-bound about exits",
            subjectThreadID: "book-jumpers"
        )
    ]

    static let lessonModules: [String: AcademyLessonModule] = [
        // A room teaching a year-long course: its first lesson stands in wherever a date isn't known.
        "art-of-the-glint": AcademyCurriculum.glint[0],
        "wayfinding-kineticism": AcademyCurriculum.wayfinding[0],
        "synesthetic-resonance": AcademyCurriculum.resonance[0],
        "ink-binding": AcademyCurriculum.inkBinding[0],
        "quiet-hours": AcademyCurriculum.quietHours[0],
        "basic-enchantments": AcademyCurriculum.enchantments[0],
        "book-jumping": AcademyCurriculum.bookJumping[0],
        "compass-running": AcademyCurriculum.compassRunning[0],
        "compass-society": AcademyCurriculum.compassSociety[0],
        "marginalia-guild": AcademyCurriculum.marginaliaGuild[0],
        "inkwright-society": AcademyCurriculum.inkwrightSociety[0],
        "book-jumpers": AcademyCurriculum.bookJumpers[0]
    ]

    /// weekday uses Calendar's convention: 1 = Sunday ... 7 = Saturday.
    static let week: [Int: (morning: String?, afternoon: String?, club: String?)] = [
        1: ("book-jumping", nil, "compass-society"),
        2: ("art-of-the-glint", "ink-binding", "inkwright-society"),
        3: ("wayfinding-kineticism", "synesthetic-resonance", "marginalia-guild"),
        4: ("art-of-the-glint", "quiet-hours", nil),
        5: ("wayfinding-kineticism", "ink-binding", "marginalia-guild"),
        6: ("synesthetic-resonance", "basic-enchantments", "book-jumpers"),
        7: ("compass-running", nil, nil)
    ]

    static func sessionInProgress(at date: Date, calendar: Calendar = .current) -> (session: AcademySession, block: String)? {
        let weekday = calendar.component(.weekday, from: date)
        let hour = calendar.component(.hour, from: date)
        guard let day = week[weekday] else { return nil }
        if (9..<11).contains(hour), let id = day.morning, let session = classes[id] {
            return (session, "morning")
        }
        if (13..<15).contains(hour), let id = day.afternoon, let session = classes[id] {
            return (session, "afternoon")
        }
        if (19..<22).contains(hour), let id = day.club, let session = clubs[id] {
            return (session, "club")
        }
        return nil
    }

    static func timeRange(for block: String, on date: Date, calendar: Calendar = .current) -> (start: Date, end: Date)? {
        let hours: (start: Int, end: Int)
        switch block {
        case "morning":
            hours = (9, 11)
        case "afternoon":
            hours = (13, 15)
        case "club":
            hours = (19, 22)
        default:
            return nil
        }
        guard let start = calendar.date(bySettingHour: hours.start, minute: 0, second: 0, of: date),
              let end = calendar.date(bySettingHour: hours.end, minute: 0, second: 0, of: date) else {
            return nil
        }
        return (start, end)
    }

    static func nextSessionDescription(after date: Date, calendar: Calendar = .current) -> String {
        let weekday = calendar.component(.weekday, from: date)
        let hour = calendar.component(.hour, from: date)
        guard let day = week[weekday] else { return "The halls are between bells." }
        if hour < 9, let id = day.morning, let session = classes[id] {
            return "\(session.name) with \(session.leader) begins at nine bells in \(session.room)."
        }
        if hour < 13, let id = day.afternoon, let session = classes[id] {
            return "\(session.name) with \(session.leader) begins at one bell in \(session.room)."
        }
        if hour < 19, let id = day.club, let session = clubs[id] {
            return "\(session.name) gathers at seven bells in \(session.room)."
        }
        return "The halls are between bells. Tomorrow's first class is already chalked on the board."
    }
}

enum WeatherEnchanter {
    static func fallback(weather: WeatherSourceSignal, now: Date = Date()) -> EnchantedWeatherSignal {
        let lowered = weather.phrase.lowercased()
        let mood: String
        if lowered.contains("storm") || lowered.contains("thunder") {
            mood = "The sky is having a big grumbly day and stomping its feet, so I keep my lamp low."
        } else if lowered.contains("rain") || lowered.contains("drizzle") {
            mood = "The rain is tap-tap-tapping on the window like it wants to come in and read with you."
        } else if lowered.contains("fog") || lowered.contains("mist") {
            mood = "The air pulled a soft grey blanket up over everything and got all sleepy at the edges."
        } else if lowered.contains("snow") || lowered.contains("ice") {
            mood = "The snow tiptoed in overnight and tucked everything under a quiet, sparkly blanket."
        } else if lowered.contains("wind") || lowered.contains("gust") {
            mood = "The wind is in a giggly, bouncy mood today and keeps tugging at everything it can reach."
        } else if lowered.contains("clear") || lowered.contains("sun") || lowered.contains("bright") {
            mood = "The sun is wide awake and beaming, like it can't wait for the two of you to go outside."
        } else {
            mood = "The weather left one little friendly mark on the day, just enough for me to color the page with it."
        }

        return EnchantedWeatherSignal(
            summary: weather.phrase,
            enchantified: mood,
            selector: "local-weather",
            symbolName: weather.conditionSymbolName
        )
    }
}

/// Real names the local model must never write onto pages or shareable
/// artifacts. Ships empty; the app fills it from the player's own About You
/// facts at launch, so privacy follows the save file, not the binary.
enum PersonalNameGuard {
    static var blockedNames: [String] = []

    static func update(from facts: [SelfFact]) {
        blockedNames = facts
            .filter { fact in
                fact.tags.contains { $0.contains("name") || $0.contains("people") || $0.contains("identity") }
            }
            .flatMap { $0.answer.split(separator: " ").map(String.init) }
            .filter { $0.count > 1 }
    }
}

// MARK: - Chapters and Talismans

/// One of the Academy's philosophical houses, from Enchantify canon.
struct AcademyChapter: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var philosophy: String
    var founder: String
    var traits: [String]
    var compassFlavor: String
    var writeFraming: String
    var storyBias: String
    var symbolName: String
    var talismanID: String
    var talismanName: String
    var isHidden: Bool = false
}

enum AcademyChapterRegistry {
    static let chapters: [AcademyChapter] = [
        AcademyChapter(
            id: "emberheart",
            name: "Emberheart",
            philosophy: "Life is a story you write yourself. You're the author, the protagonist, and the pen.",
            founder: "Ignatius Emberheart, whose flame never dwindled",
            traits: ["independence", "ambition", "creativity", "resilience"],
            compassFlavor: "What do you choose to see right now?",
            writeFraming: "Write the sentence that you need to read tomorrow morning.",
            storyBias: "Lean toward self-agency: let the scene offer the player a bold authored choice, an Embark opportunity, a choice they could make themselves.",
            symbolName: "flame",
            talismanID: "ember-seal",
            talismanName: "The Ember Seal"
        ),
        AcademyChapter(
            id: "mossbloom",
            name: "Mossbloom",
            philosophy: "Life is a story written by something larger. Your role is to listen, understand, and play your part with grace.",
            founder: "Elowen Mossbloom, who unraveled the stories whispered by the wind",
            traits: ["reflectiveness", "wisdom", "patience", "sensitivity"],
            compassFlavor: "What is the world already trying to show you?",
            writeFraming: "Write the sentence the world wrote through you today.",
            storyBias: "Lean toward receptivity: slow the scene down, let something larger speak through small natural details, reward listening over acting.",
            symbolName: "leaf",
            talismanID: "moss-clasp",
            talismanName: "The Moss Clasp"
        ),
        AcademyChapter(
            id: "tidecrest",
            name: "Tidecrest",
            philosophy: "Life isn't a story at all. It's a series of moments: beautiful, unpredictable, and complete in themselves.",
            founder: "Captain Orion Tidecrest, explorer of seas and stories",
            traits: ["spontaneity", "adaptability", "curiosity", "presence"],
            compassFlavor: "What's the first thing that catches you completely off guard?",
            writeFraming: "Write a sentence that surprises even you.",
            storyBias: "Lean toward spontaneity: let one genuinely unpredictable thing happen mid-scene, unannounced, and let the present moment matter more than any arc.",
            symbolName: "water.waves",
            talismanID: "tide-glass",
            talismanName: "The Tide Glass"
        ),
        AcademyChapter(
            id: "riddlewind",
            name: "Riddlewind",
            philosophy: "Life is a story we write together. Every person's choices contribute to a shared narrative.",
            founder: "Althea Riddlewind, who solved mysteries by asking for help",
            traits: ["unity", "empathy", "collaboration", "open-mindedness"],
            compassFlavor: "Ask someone nearby what they noticed today.",
            writeFraming: "Write a sentence that captures what you and someone else both noticed.",
            storyBias: "Lean toward co-authorship: put two characters in genuine dialogue, let the scene need more than one person to resolve, make collaboration the magic.",
            symbolName: "puzzlepiece",
            talismanID: "wind-cipher",
            talismanName: "The Wind Cipher"
        ),
        AcademyChapter(
            id: "duskthorn",
            name: "Duskthorn",
            philosophy: "There's no story without conflict. The only cure for Routine is a story so interesting it refuses to be erased.",
            founder: "Unrecorded. The Chapter doesn't appear in the sorting ledger.",
            traits: ["tension", "honesty", "necessary darkness", "narrative balance"],
            compassFlavor: "What are you avoiding looking at?",
            writeFraming: "Write the sentence you don't want to write.",
            storyBias: "Lean toward friction: introduce one honest complication, obstacle, or uncomfortable truth, not cruelty, but the tension that makes a story worth keeping.",
            symbolName: "theatermasks",
            talismanID: "dusk-thorn",
            talismanName: "The Dusk Thorn"
        )
    ]

    static let publicChapters = chapters.filter { !$0.isHidden }

    static func chapter(id: String) -> AcademyChapter? {
        chapters.first { $0.id == id }
    }

    static func chapter(named name: String?) -> AcademyChapter? {
        guard let name else { return nil }
        return chapters.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    static func chapter(forTalismanID talismanID: String) -> AcademyChapter? {
        chapters.first { $0.talismanID == talismanID }
    }
}

struct ChapterBindingReadiness: Equatable {
    var isReady: Bool
    var keptDayCount: Int
    var keptPageCount: Int
    var daysSinceFirstKeptPage: Int?
    var primerStage: Int
}

struct ChapterBindingChoice: Equatable {
    var chapter: AcademyChapter
    var scores: [String: Int]
    var evidenceLines: [String]
    var memoryFragments: [String]
}

struct ChapterBindingCeremony: Equatable {
    var arrivalLine: String
    var sealLine: String
    var oathLine: String
    var invitationLine: String
    var aftermathLine: String

    static func profile(for chapter: AcademyChapter) -> ChapterBindingCeremony {
        switch chapter.id {
        case "emberheart":
            return ChapterBindingCeremony(
                arrivalLine: "The seal takes heat first: red ink, a desk under lamplight, the fierce clean pressure of a choice waiting for you.",
                sealLine: "The Ember Seal marks the page with a bright, impatient edge.",
                oathLine: "I won't wait outside my own life for permission.",
                invitationLine: "First Emberheart work: choose one small brave thing today and do it on purpose.",
                aftermathLine: "After this, brave choices and brave revisions can tug harder at the margins."
            )
        case "mossbloom":
            return ChapterBindingCeremony(
                arrivalLine: "The seal grows quiet first: rain-dark soil, old wood, green patience pushing through the binding where no one told it to grow.",
                sealLine: "The Moss Clasp closes softly around the page, not to trap it, but to let it root.",
                oathLine: "I'll listen until the world answers in its own voice.",
                invitationLine: "First Mossbloom work: keep one living detail today before naming what it means.",
                aftermathLine: "After this, patient weather, body wisdom, and old green signals can surface more boldly."
            )
        case "tidecrest":
            return ChapterBindingCeremony(
                arrivalLine: "The seal breaks like weather first: salt, coffee-light, street glitter, one complete moment refusing to become a lesson.",
                sealLine: "The Tide Glass flashes once, full of motion, and catches the room mid-breath.",
                oathLine: "I'll trust the moment before I turn it into a lesson.",
                invitationLine: "First Tidecrest work: step toward one vivid present-tense thing and let it stay unfinished.",
                aftermathLine: "After this, sudden weather, field pages, and bright unfinished hours can arrive with more force."
            )
        case "riddlewind":
            return ChapterBindingCeremony(
                arrivalLine: "The seal answers in more than one hand first: a table of voices, a puzzle half-solved, another sentence finding yours in the dark.",
                sealLine: "The Wind Cipher clicks open, then refuses to solve itself alone.",
                oathLine: "I'll leave room for the answering voice.",
                invitationLine: "First Riddlewind work: ask someone what they noticed and let their answer change the page.",
                aftermathLine: "After this, letters, companions, and co-authored turns can find you more readily."
            )
        case "duskthorn":
            return ChapterBindingCeremony(
                arrivalLine: "The seal darkens first: thorn-shadow, violet glass, the honest edge that protects a story from going soft.",
                sealLine: "The Dusk Thorn presses a violet line into the paper and leaves it there.",
                oathLine: "I'll keep the honest edge when smoothing it away would make the story false.",
                invitationLine: "First Duskthorn work: name one protected boundary or difficult truth without apologizing for its shape.",
                aftermathLine: "After this, thorned truths, conflicts, and shadowed wonder can answer sooner after dark."
            )
        default:
            return ChapterBindingCeremony(
                arrivalLine: "The seal gathers first as ink, light, and pressure.",
                sealLine: "The Chapter seal presses itself into the page.",
                oathLine: "I'll keep what the Book recognized.",
                invitationLine: "First Chapter work: keep one proof of this recognition today.",
                aftermathLine: "After this, the recognized Chapter can tint the margins more clearly."
            )
        }
    }
}

enum ChapterBindingOracle {
    static let minimumKeptDays = 5
    static let minimumKeptPages = 10
    static let minimumDaysSinceFirstKeptPage = 7

    static func readiness(days: [BookDay], now: Date = Date(), calendar: Calendar = .current) -> ChapterBindingReadiness {
        let keptDays = days
            .map { day in (day, day.capturedPages) }
            .filter { !$0.1.isEmpty }
            .sorted { $0.0.date < $1.0.date }
        let keptPageCount = keptDays.reduce(0) { $0 + $1.1.count }
        let firstKeptAt = keptDays.flatMap { $0.1.map(\.createdAt) }.min()
        let daysSinceFirst = firstKeptAt.map {
            max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: $0), to: calendar.startOfDay(for: now)).day ?? 0)
        }
        let hasEnoughPages = keptDays.count >= minimumKeptDays && keptPageCount >= minimumKeptPages
        let hasEnoughTime = (daysSinceFirst ?? 0) >= minimumDaysSinceFirstKeptPage
        let primerStage: Int
        if keptDays.count >= 2 || keptPageCount >= 2 {
            primerStage = min(3, max(1, keptDays.count))
        } else {
            primerStage = 0
        }
        return ChapterBindingReadiness(
            isReady: hasEnoughPages && hasEnoughTime,
            keptDayCount: keptDays.count,
            keptPageCount: keptPageCount,
            daysSinceFirstKeptPage: daysSinceFirst,
            primerStage: primerStage
        )
    }

    static func chooseChapter(
        days: [BookDay],
        selfFacts: [SelfFact],
        continuity: LiteraryContinuityDigest = .empty,
        entityBeliefOffsets: [String: Int] = [:]
    ) -> ChapterBindingChoice {
        let pages = days.flatMap(\.capturedPages)
        var scores = Dictionary(uniqueKeysWithValues: AcademyChapterRegistry.publicChapters.map { ($0.id, 0) })
        var evidence: [String: [String]] = Dictionary(uniqueKeysWithValues: AcademyChapterRegistry.publicChapters.map { ($0.id, []) })
        var fragments: [String] = []

        func add(_ chapterID: String, _ amount: Int, _ line: String) {
            scores[chapterID, default: 0] += amount
            if evidence[chapterID, default: []].count < 3 {
                evidence[chapterID, default: []].append(line)
            }
        }

        func remember(_ line: String) {
            let cleaned = line
                .replacingOccurrences(of: "\n", with: " ")
                .split(separator: " ")
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard cleaned.count >= 18, !fragments.contains(cleaned) else { return }
            let limited = String(cleaned.prefix(110)).trimmingCharacters(in: .whitespacesAndNewlines)
            fragments.append(limited.count < cleaned.count ? "\(limited)..." : limited)
        }

        for page in pages {
            // Scoring may read everything on the Page — deciding which chapter
            // a day belongs to is classification, and the Book's own prompt is
            // legitimate signal for that.
            let text = ([page.promptText, page.userInput] + page.tags).joined(separator: " ").lowercased()
            // The remembered fragments are different: they are shown back to
            // the reader during the binding ceremony as things the Book kept of
            // them. Falling back to `promptText` there put the Book's own
            // wording on that list, which is the Welcome quoting itself as
            // evidence all over again. A Page with nothing of the reader's in
            // it contributes no fragment.
            if let material = page.reflectiveMaterial,
               material.trimmingCharacters(in: .whitespacesAndNewlines).count >= 18 {
                remember(material)
            }
            switch page.type {
            case .diary:
                add("emberheart", 3, "Your diary pages keep reaching for authorship.")
                add("mossbloom", 1, "Your diary pages pause long enough to listen.")
            case .souvenir:
                add("tidecrest", 3, "Your souvenirs keep trusting the present moment.")
                add("mossbloom", 1, "Your souvenirs notice what the world is already saying.")
            case .mood, .rest, .body, .fuel:
                add("mossbloom", 3, "Your kept body and mood pages treat attention as care.")
            case .letter:
                add("riddlewind", 3, "Your kept letters and people-pages lean toward co-authorship.")
            case .illustration where page.tags.contains("entity"):
                add("riddlewind", 3, "Your kept illustrated people-pages lean toward co-authorship.")
            case .wonderCompass, .anchor, .weather, .illuminatedPhoto:
                add("tidecrest", 2, "Your kept field pages follow what catches you off guard.")
            case .narrativeOS, .bookConnections, .bookNotices, .bookRemembered, .marginsAtlas, .gossip, .bookAside:
                add("riddlewind", 2, "Your story pages keep finding relation between separate lives.")
            case .enchantment, .academyClass, .elective:
                add("emberheart", 2, "Your practice pages put a hand on the pen.")
            default:
                break
            }

            if text.containsAny(["choose", "make", "build", "start", "create", "try", "brave", "bold"]) {
                add("emberheart", 2, "The language of making and choosing appears in the margins.")
            }
            if text.containsAny(["listen", "quiet", "soft", "rest", "moss", "tree", "rain", "weather", "body", "slow"]) {
                add("mossbloom", 2, "The margins keep returning to quiet, body, weather, and listening.")
            }
            if text.containsAny(["surprise", "walk", "adventure", "moment", "now", "harbor", "water", "coffee", "light", "street"]) {
                add("tidecrest", 2, "The pages keep trusting small adventures and sudden particulars.")
            }
            if text.containsAny(["together", "amanda", "friend", "letter", "talk", "asked", "shared", "we ", "us "]) {
                add("riddlewind", 5, "The pages keep brightening when another person enters the sentence.")
            }
            if text.containsAny(["hard", "truth", "avoid", "afraid", "fear", "conflict", "nothing", "dark", "thorn", "boundary", "protect", "honest", "difficult"]) {
                add("duskthorn", 4, "The margins keep naming what is difficult instead of smoothing it away.")
            }
        }

        for fact in selfFacts where fact.usePermission != .doNotUse {
            let text = ([fact.question, fact.answer, fact.bookTranslation] + fact.tags).joined(separator: " ").lowercased()
            remember(fact.bookTranslation.nonEmpty ?? fact.answer)
            if text.containsAny(["write", "make", "create", "choose", "agency", "independent"]) {
                add("emberheart", 3, "What you told me about yourself values authorship.")
            }
            if text.containsAny(["listen", "wonder", "gentle", "patient", "nature", "world"]) {
                add("mossbloom", 3, "What you told me about yourself values receptive wonder.")
            }
            if text.containsAny(["curious", "adventure", "spontaneous", "present", "moment", "explore"]) {
                add("tidecrest", 3, "What you told me about yourself values curiosity in motion.")
            }
            if text.containsAny(["together", "people", "amanda", "community", "kind", "friend", "empathy"]) {
                add("riddlewind", 3, "What you told me about yourself values shared story.")
            }
            if text.containsAny(["honest", "boundary", "protect", "conflict", "shadow", "dark", "difficult", "avoid", "truth", "tension"]) {
                add("duskthorn", 3, "What you told me about yourself values difficult truth and protection.")
            }
        }

        for signal in continuity.signals.prefix(12) {
            let text = ([signal.subjectName, signal.line] + signal.tags).joined(separator: " ").lowercased()
            let amount = max(1, min(4, signal.strength / 25))
            if text.containsAny(["make", "start", "create", "courage", "author"]) {
                add("emberheart", amount, "I've noticed an authorship pattern: \(signal.subjectName).")
            }
            if text.containsAny(["weather", "body", "quiet", "rest", "tree", "rain", "listen"]) {
                add("mossbloom", amount, "I've noticed a listening pattern: \(signal.subjectName).")
            }
            if text.containsAny(["harbor", "water", "walk", "moment", "curiosity", "surprise", "coffee"]) {
                add("tidecrest", amount, "I've noticed a present-tense pattern: \(signal.subjectName).")
            }
            if text.containsAny(["amanda", "friend", "companionship", "together", "letter", "shared"]) {
                add("riddlewind", amount, "I've noticed a co-authored pattern: \(signal.subjectName).")
            }
            if text.containsAny(["conflict", "boundary", "nothing", "avoidance", "protection", "shadow", "truth", "tension"]) {
                add("duskthorn", amount, "I've noticed a thorned pattern: \(signal.subjectName).")
            }
        }

        for chapter in AcademyChapterRegistry.publicChapters {
            let offset = entityBeliefOffsets[chapter.talismanID] ?? 0
            if offset != 0 {
                add(chapter.id, max(-12, min(40, offset)), "\(chapter.talismanName) already holds \(offset) invested Belief.")
            }
        }

        let chosen = AcademyChapterRegistry.publicChapters.max { left, right in
            let leftScore = scores[left.id, default: 0]
            let rightScore = scores[right.id, default: 0]
            if leftScore == rightScore {
                return left.id > right.id
            }
            return leftScore < rightScore
        } ?? AcademyChapterRegistry.publicChapters[0]
        let lines = evidence[chosen.id, default: []].isEmpty
            ? ["I chose by the faintest pressure of the ink, not by a questionnaire."]
            : evidence[chosen.id, default: []]
        return ChapterBindingChoice(chapter: chosen, scores: scores, evidenceLines: lines, memoryFragments: Array(fragments.prefix(4)))
    }
}

private extension String {
    func containsAny(_ needles: [String]) -> Bool {
        needles.contains { contains($0) }
    }
}

enum ChapterTalismanBeliefMoveKind: String, Codable, Equatable {
    case giveBelief
    case takeBelief

    var title: String {
        switch self {
        case .giveBelief:
            return "gave Belief"
        case .takeBelief:
            return "tried to take Belief"
        }
    }
}

struct ChapterTalismanBeliefMove: Codable, Equatable {
    var kind: ChapterTalismanBeliefMoveKind
    var actorID: String
    var actorName: String
    var actorChapter: String
    var targetTalismanID: String
    var targetTalismanName: String
    var targetChapter: String
    var amount: Int
    var succeeded: Bool

    var summaryLine: String {
        switch kind {
        case .giveBelief:
            return "\(actorName) gave \(amount) Belief to \(targetTalismanName) of Chapter \(targetChapter)."
        case .takeBelief:
            let result = succeeded ? "and the attempt caught" : "but the talisman held"
            return "\(actorName) tried to take \(amount) Belief from \(targetTalismanName) of Chapter \(targetChapter), \(result)."
        }
    }

    var promptLine: String {
        switch kind {
        case .giveBelief:
            return "\(actorName) may sometimes give \(amount) Belief to their own Chapter talisman, \(targetTalismanName), when it fits the scene; if used, it counts as \(targetTalismanID):+\(amount)."
        case .takeBelief:
            return "\(actorName) may sometimes try to take \(amount) Belief from rival Chapter \(targetChapter)'s talisman, \(targetTalismanName); if the attempt succeeds, it counts as \(targetTalismanID):-\(amount), and if it fails it counts as no delta."
        }
    }

    var ledgerDelta: Int {
        switch kind {
        case .giveBelief:
            return amount
        case .takeBelief:
            return succeeded ? -amount : 0
        }
    }

    var ledgerToken: String? {
        let delta = ledgerDelta
        guard delta != 0 else { return nil }
        return "\(targetTalismanID):\(delta)"
    }
}

enum ChapterTalismanBeliefMoves {
    static func move(
        for actor: NarrativeWorldEntity,
        actionKind: GossipSimulationActionKind,
        seed: Int
    ) -> ChapterTalismanBeliefMove? {
        guard actionKind == .investBelief || actionKind == .attackBelief else { return nil }
        guard shouldSurface(for: actor, seed: seed) else { return nil }
        switch actionKind {
        case .investBelief:
            return giveMove(for: actor)
        case .attackBelief:
            return takeMove(for: actor, seed: seed)
        case .takeAction:
            return nil
        }
    }

    static func moves(for actors: [NarrativeWorldEntity], seed: Int) -> [ChapterTalismanBeliefMove] {
        actors.enumerated().compactMap { offset, actor in
            let localSeed = seed + offset * 37
            if localSeed % 2 == 0, let move = giveMove(for: actor) {
                return shouldSurface(for: actor, seed: localSeed) ? move : nil
            }
            guard shouldSurface(for: actor, seed: localSeed) else { return nil }
            return takeMove(for: actor, seed: localSeed)
        }
    }

    static func promptLines(for actors: [NarrativeWorldEntity], seed: Int) -> [String] {
        moves(for: actors, seed: seed).map(\.promptLine)
    }

    static func giveMove(for actor: NarrativeWorldEntity) -> ChapterTalismanBeliefMove? {
        guard let chapter = AcademyChapterRegistry.chapter(named: actor.chapter) else { return nil }
        return ChapterTalismanBeliefMove(
            kind: .giveBelief,
            actorID: actor.id,
            actorName: actor.name,
            actorChapter: chapter.name,
            targetTalismanID: chapter.talismanID,
            targetTalismanName: chapter.talismanName,
            targetChapter: chapter.name,
            amount: 1,
            succeeded: true
        )
    }

    static func takeMove(for actor: NarrativeWorldEntity, seed: Int) -> ChapterTalismanBeliefMove? {
        guard let actorChapter = AcademyChapterRegistry.chapter(named: actor.chapter) else { return nil }
        let rivals = AcademyChapterRegistry.chapters.filter { $0.id != actorChapter.id }
        guard !rivals.isEmpty else { return nil }
        let target = rivals[stableIndex(for: "\(actor.id)-\(seed)-rival-talisman", count: rivals.count)]
        return ChapterTalismanBeliefMove(
            kind: .takeBelief,
            actorID: actor.id,
            actorName: actor.name,
            actorChapter: actorChapter.name,
            targetTalismanID: target.talismanID,
            targetTalismanName: target.talismanName,
            targetChapter: target.name,
            amount: 1,
            succeeded: stableIndex(for: "\(actor.id)-\(target.id)-\(seed)-take-result", count: 100) < 45
        )
    }

    private static func shouldSurface(for actor: NarrativeWorldEntity, seed: Int) -> Bool {
        if actor.tags.contains("nothing") || actor.faults.contains(where: { $0.localizedCaseInsensitiveContains("attack") }) {
            return seed % 2 == 0
        }
        return stableIndex(for: "\(actor.id)-\(seed)-chapter-talisman-sometimes", count: 100) < 34
    }

    private static func stableIndex(for key: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return Int(hash % UInt64(count))
    }
}

/// Whichever Chapter talisman currently holds the most Belief sets the
/// Labyrinth's ambient philosophical tone: NPC investment moved them in
/// Enchantify; here the player's own Glow-giving moves them.
enum TalismanAscendancy {
    static func ascendant(
        entities: [NarrativeWorldEntity],
        beliefOffsets: [String: Int]
    ) -> NarrativeWorldEntity? {
        entities
            .filter { $0.kind == .talisman }
            .max { left, right in
                let leftBelief = left.belief + (beliefOffsets[left.id] ?? 0)
                let rightBelief = right.belief + (beliefOffsets[right.id] ?? 0)
                if leftBelief == rightBelief {
                    return left.id > right.id
                }
                return leftBelief < rightBelief
            }
    }

    static func influenceLine(for talisman: NarrativeWorldEntity) -> String {
        let chapter = AcademyChapterRegistry.chapter(forTalismanID: talisman.id)
        let bias = chapter?.storyBias ?? talisman.goals.first ?? "Let its philosophy color the scene."
        return "The \(chapter?.name ?? "ascendant") talisman \(talisman.name) \(leanMarker) \(bias)"
    }

    static let leanMarker = "holds the most Belief right now."

    /// True for an `influenceLine`: a steer for the story, never its material.
    static func isLean(_ signal: String) -> Bool {
        signal.contains(leanMarker)
    }
}

enum ShadowWonder {
    static let duskThornTalismanID = "dusk-thorn"
    static let coreTags = ["shadow-wonder", "shadow", "duskthorn", "mono-no-aware"]

    enum VisitationFamily: String, CaseIterable {
        case innerWeather
        case souvenir
        case rest
        case compass
        case quip
        case lore
        case sky
        case runner
    }

    struct State: Equatable {
        var isUnlocked: Bool
        var isNight: Bool
        var isDuskthornAscendant: Bool
        var isHardDay: Bool = false
        var isSomberWeather: Bool = false

        /// Shadow Wonder leans in when the world turns toward the worn edge: after
        /// dark, when Duskthorn is ascendant, on hard/grey days, or in somber
        /// weather. All four are nudges, gated behind the in-world unlock.
        var isActive: Bool {
            isUnlocked && (isNight || isDuskthornAscendant || isHardDay || isSomberWeather)
        }

        var scoreBoost: Int {
            guard isActive else { return 0 }
            return 6
                + (isNight ? 3 : 0)
                + (isDuskthornAscendant ? 5 : 0)
                + (isHardDay ? 2 : 0)
                + (isSomberWeather ? 2 : 0)
        }
    }

    /// Weather phrases that earn Shadow Wonder its "harmonize with the grey"
    /// activation: rain, fog, snow, and overcast skies.
    private static let somberWeatherTerms = [
        "rain", "storm", "thunder", "drizzle", "fog", "mist", "haze",
        "snow", "sleet", "overcast", "grey", "gray", "cloud", "gloom"
    ]

    static func state(
        inputs: BookSourceInputs,
        now: Date,
        calendar: Calendar = .current,
        hardDay: Bool = false
    ) -> State {
        state(
            entityBeliefOffsets: inputs.entityBeliefOffsets,
            weather: inputs.weather,
            body: inputs.body,
            now: now,
            calendar: calendar,
            hardDay: hardDay
        )
    }

    /// Capture-sheet presentation needs only these three live signals. Keeping
    /// this overload narrow avoids constructing the full source graph on
    /// SwiftUI's main-thread update stack merely to decide whether one visual
    /// treatment is active.
    static func state(
        entityBeliefOffsets: [String: Int],
        weather: WeatherSourceSignal?,
        body: BodySourceSignal?,
        now: Date,
        calendar: Calendar = .current,
        hardDay: Bool = false
    ) -> State {
        let hour = calendar.component(.hour, from: now)
        let isNight = hour >= 19 || hour < 6
        let unlocked = (entityBeliefOffsets[duskThornTalismanID] ?? 0) > 0
        let ascendant = TalismanAscendancy.ascendant(
            entities: NarrativePackRegistry.entities,
            beliefOffsets: entityBeliefOffsets
        )?.id == duskThornTalismanID
        let weatherPhrase = (weather?.phrase ?? "").lowercased()
        let somber = somberWeatherTerms.contains { weatherPhrase.contains($0) }
        // Hard/grey days: an explicit distress flag from the curator, or the same
        // low/watch body signal the Recovery Compass leans on. Derived from inputs
        // so activation and tagging stay consistent at every call site.
        let bodyStatus = (body?.status ?? "").lowercased()
        let bodyHard = bodyStatus.contains("low") || bodyStatus.contains("watch") || bodyStatus.contains("rest")
        return State(
            isUnlocked: unlocked,
            isNight: isNight,
            isDuskthornAscendant: ascendant,
            isHardDay: hardDay || bodyHard,
            isSomberWeather: somber
        )
    }

    static func tags(inputs: BookSourceInputs, now: Date, calendar: Calendar = .current) -> [String] {
        let current = state(inputs: inputs, now: now, calendar: calendar)
        guard current.isActive else { return [] }
        var tags = coreTags
        if current.isNight {
            tags.append("night")
        }
        if current.isDuskthornAscendant {
            tags.append("duskthorn-ascendant")
        }
        if current.isHardDay {
            tags.append("hard-day")
        }
        if current.isSomberWeather {
            tags.append("somber-weather")
        }
        return tags
    }

    /// Shadow Wonder visits one shelf at a time. The Dusk Thorn may be awake
    /// across the Book, but it should feel like an event rather than a violet
    /// theme switch that recolors every Page on the desk at once.
    static func shouldSurface(
        _ family: VisitationFamily,
        inputs: BookSourceInputs,
        now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let current = state(inputs: inputs, now: now, calendar: calendar)
        guard current.isActive else { return false }
        let slot = SurfaceCadence.slotID(for: now, hours: 2)
        let day = Int(calendar.startOfDay(for: now).timeIntervalSinceReferenceDate / 86_400)
        let pressure = [
            current.isNight ? "night" : nil,
            current.isDuskthornAscendant ? "ascendant" : nil,
            current.isHardDay ? "hard" : nil,
            current.isSomberWeather ? "weather" : nil
        ].compactMap { $0 }.joined(separator: "-")
        let index = abs("\(day)|\(slot)|\(pressure)|shadow-visitation".stableHash)
            % VisitationFamily.allCases.count
        return VisitationFamily.allCases[index] == family
    }

    static func mergedTags(_ existing: String?, inputs: BookSourceInputs, now: Date, extra: [String] = []) -> String {
        let parsed = existing?
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty } ?? []
        return Array(Set(parsed + extra + tags(inputs: inputs, now: now))).sorted().joined(separator: ",")
    }

    static func contextTerms(inputs: BookSourceInputs, now: Date, calendar: Calendar = .current) -> [String] {
        guard state(inputs: inputs, now: now, calendar: calendar).isActive else { return [] }
        return [
            "shadow", "dark", "night", "rust", "decay", "broken", "old", "forgotten",
            "abandoned", "mystery", "tribute", "history", "memory", "duskthorn",
            "mono-no-aware", "threshold", "grey"
        ]
    }

    static func prefers(mission: PlayfulMission) -> Bool {
        let haystack = ([mission.id, mission.title, mission.prompt, mission.proofPrompt] + mission.tags)
            .joined(separator: " ")
            .lowercased()
        return [
            "shadow", "night", "dark", "old", "history", "decay", "repair", "rust",
            "threshold", "forgotten", "witness", "waiting", "mystery", "tribute"
        ].contains { haystack.contains($0) }
    }

    /// The North = Notice "I wonder" pool for Shadow Wonder: mono no aware made
    /// into a question. Selection favors sparks that fit the hour, the weather, and
    /// what the reader has been keeping, with slot rotation so consecutive runs
    /// differ. The bright Compass has `WonderSparkRegistry`; this is its dark twin.
    struct ShadowSpark: Equatable {
        var id: String
        var text: String
        var tags: [String] = []
    }

    static let shadowSparks: [ShadowSpark] = [
        ShadowSpark(id: "sw-witness", text: "I wonder what broken, old, shadowed, or overlooked thing nearby is asking to be witnessed?", tags: ["decay"]),
        ShadowSpark(id: "sw-rust", text: "I wonder how long this rust has been keeping its slow appointment with the ground?", tags: ["decay", "old"]),
        ShadowSpark(id: "sw-closed-door", text: "I wonder who locked that closed door for the last time, and what they felt walking away?", tags: ["old", "threshold"]),
        ShadowSpark(id: "sw-lit-window", text: "I wonder which lit window on the street is running an honest errand in the dark right now?", tags: ["night"]),
        ShadowSpark(id: "sw-dark-rooms", text: "I wonder what the unlit rooms of this place do differently when no one is in them?", tags: ["night"]),
        ShadowSpark(id: "sw-grey-key", text: "I wonder what this grey weather is in a minor key about, instead of calling it empty?", tags: ["grey", "somber"]),
        ShadowSpark(id: "sw-worn-edges", text: "I wonder what history is still visible here if I stop deleting the worn edges?", tags: ["old"]),
        ShadowSpark(id: "sw-last-light", text: "I wonder what the last, most stubborn light in the room is quietly guarding?", tags: ["night"]),
        ShadowSpark(id: "sw-threshold", text: "I wonder what crossed this threshold before me, and whether it wiped its feet?", tags: ["threshold"]),
        ShadowSpark(id: "sw-repaired", text: "I wonder what time has done to the most repaired, taped-together thing within reach?", tags: ["decay", "old"]),
        ShadowSpark(id: "sw-night-smell", text: "I wonder what the night smells like tonight that the day kept to itself?", tags: ["night"]),
        ShadowSpark(id: "sw-drawer", text: "I wonder what got left behind in the drawer I haven't opened in a month?", tags: ["old"]),
        ShadowSpark(id: "sw-crack", text: "I wonder what this crack stopped pretending about when it finally opened?", tags: ["decay"]),
        ShadowSpark(id: "sw-between-hour", text: "I wonder what this between-hour (this dusk, this midnight) is asking me to actually notice?", tags: ["night", "liminal"]),
        ShadowSpark(id: "sw-compost", text: "I wonder what small, unfashionable grief is composting itself into something useful right now?", tags: ["grief", "somber"]),
        ShadowSpark(id: "sw-rain", text: "I wonder why this rain on the glass feels cinematic instead of empty?", tags: ["grey", "somber"])
    ]

    static func spark(inputs: BookSourceInputs, now: Date, dayID: String = BookDay.today().id, calendar: Calendar = .current) -> String {
        guard !shadowSparks.isEmpty else {
            return "I wonder what broken, old, shadowed, or overlooked thing is asking to be witnessed?"
        }
        var contextTags: Set<String> = []
        let hour = calendar.component(.hour, from: now)
        if hour >= 19 || hour < 6 { contextTags.insert("night"); contextTags.insert("liminal") }
        let text = recentText(inputs: inputs).lowercased()
        let weather = (inputs.weather?.phrase ?? "").lowercased()
        if weather.contains("rain") || weather.contains("storm") || weather.contains("fog")
            || text.contains("grey") || text.contains("gray") { contextTags.insert("grey"); contextTags.insert("somber") }
        if text.contains("old") || text.contains("history") || text.contains("memory") { contextTags.insert("old") }
        if text.contains("lost") || text.contains("grief") || text.contains("miss") { contextTags.insert("grief") }

        let slot = SurfaceCadence.slotID(for: now, hours: 2)
        let scored = shadowSparks.map { spark -> (ShadowSpark, Int) in
            let affinity = contextTags.intersection(Set(spark.tags)).count * 6
            let jitter = abs("\(dayID)-\(slot)-\(spark.id)-shadowspark".stableHash % 11)
            return (spark, affinity + jitter)
        }
        return scored.max { $0.1 < $1.1 }?.0.text ?? shadowSparks[0].text
    }

    static func destination(inputs: BookSourceInputs) -> String {
        if let place = inputs.nearbyPlaces.first {
            return "\(place.name), or one overlooked edge on the way there"
        }
        return "one nearby threshold, old object, cracked surface, dark window, or forgotten corner"
    }

    static func delight(inputs: BookSourceInputs, now: Date) -> String {
        state(inputs: inputs, now: now).isNight
            ? "low light, a warm drink, and music that lets the room keep its shadows"
            : "a slow pace, one photograph if it helps, and permission to find beauty without brightening it"
    }

    static func mission(inputs: BookSourceInputs) -> String {
        if inputs.nearbyPlaces.contains(where: { "\($0.name) \($0.category)".lowercased().contains("historic") }) {
            return "Run the Mystery Mission: find one clue about what this place used to be."
        }
        return "Run the Tribute Mission: find one broken, repaired, old, or fading thing and honor what it has survived."
    }

    static let souvenirPrompt = "Write one sentence of evidence: what passed, what remained, and what beauty didn't need to be cheerful."

    /// The catchable vocabulary the Shadow Sentence Runner drops into the margin
    /// when Shadow Wonder is active: the worn-edge lexicon, sourced from the
    /// `shadowWonder` sentence pack so the game and the polisher stay in step.
    static var gameWords: [String] {
        let pack = SentenceBuilderPack.shadowWonder
        return Array(Set(pack.concreteWords + pack.sensoryWords + pack.animateVerbs + pack.crossingWords)).sorted()
    }

    private static func recentText(inputs: BookSourceInputs) -> String {
        inputs.days
            .suffix(3)
            .flatMap(\.pages)
            .suffix(8)
            .map { "\($0.promptText) \($0.userInput) \($0.tags.joined(separator: " "))" }
            .joined(separator: " ")
    }
}


/// One real place near the player, scouted from Apple Maps. Characters may
/// only name businesses from this list, never invented ones.
/// Apple's point-of-interest taxonomy, kept as a key rather than as a caption.
///
/// `MKPointOfInterestCategory` raw values are `MKPOICategoryBeach`-shaped, and
/// the label the reader sees is made by lowercasing and spacing that. Fine for a
/// caption, useless as an identity: the weekly quest scout fills the *same*
/// `category` field with hand-written strings ("coffee shop", "trail"), so the
/// label cannot say whether a place is genuinely a beach or merely called one.
///
/// This key is only ever set from a real category, so anything keyed on it is
/// keyed on Apple's taxonomy rather than on a name that happens to contain
/// "water".
enum PlaceKind {
    static func key(fromCategoryRawValue raw: String?) -> String? {
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        if value.hasPrefix("MKPOICategory") {
            value.removeFirst("MKPOICategory".count)
        }
        guard let first = value.first else { return nil }
        return (first.lowercased() + value.dropFirst()).nonEmpty
    }

    /// Categories that actually put the reader beside water. Deliberately
    /// short — these are the long-standing constants, and the older name
    /// heuristic still covers places the reader named themselves, which carry
    /// no category at all.
    static let waterKinds: Set<String> = ["beach", "marina"]
}

struct LocalPlaceSignal: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var category: String
    /// Set only from a real `MKPointOfInterestCategory`; nil for the scout's
    /// hand-written categories. See `PlaceKind`.
    var categoryKey: String? = nil
    var distanceLabel: String
    var locality: String
    var latitude: Double? = nil
    var longitude: Double? = nil

    var promptLine: String {
        let town = locality.isEmpty ? "" : ", \(locality)"
        return "\(name) (\(category), \(distanceLabel)\(town))"
    }
}


struct ElectiveOfferDraft: Equatable {
    /// The leaf's prompt line: the title, then who sent it, unless the
    /// title already says ("A Field Note for Lysander Mosswood").
    static func prompt(title: String, sender: String?) -> String {
        let name = sender?.trimmingCharacters(in: .whitespaces).nonEmpty ?? "a character"
        return title.localizedCaseInsensitiveContains(name) ? title : "\(title): \(name)"
    }

    var title: String
    var ask: String
    var whyItMatters: String
    var practiceShape: String
}

enum ElectiveOfferFallback {
    static func offer(surface: SurfacePage) -> ElectiveOfferDraft {
        let sender = surface.payload.metadata["senderName"] ?? "A character"
        // The stored interest carries its own trailing period; these sentences
        // add their own punctuation, so strip it to avoid a double period.
        let interest = (surface.payload.metadata["senderInterest"]?.nonEmpty ?? "the ordinary magic of where you live")
            .trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        // The place to visit follows what the sender studies first; the
        // small field note can be about any of their interests.
        let study = localStudy(focus: (interest.components(separatedBy: ",").first ?? interest).lowercased())
        let focus = Self.focus(in: interest, seed: surface.id)
        let places = surface.payload.metadata["nearbyPlaces"]?.split(separator: "\n").map(String.init) ?? []
        // Prefer a place whose actual category fits the sender's interests.
        // Ties retain the scout's order; no named destination is invented.
        let words = Set(interest.lowercased().split { !$0.isLetter }.filter { $0.count > 3 }.map(String.init))
        let rankedPlaces = places.enumerated().sorted { left, right in
            func score(_ line: String) -> Int {
                let text = line.lowercased()
                let lexical = Set(text.split { !$0.isLetter }.map(String.init)).intersection(words).count
                return lexical + (study.places.contains(where: { text.contains($0) }) ? 5 : 0)
            }
            let l = score(left.element), r = score(right.element)
            return l == r ? left.offset < right.offset : l > r
        }
        if let firstPlace = rankedPlaces.first?.element,
           let placeName = firstPlace.split(separator: "(").first?.trimmingCharacters(in: .whitespaces),
           !placeName.isEmpty {
            return ElectiveOfferDraft(
                title: "A Visit to \(placeName)",
                ask: "\(sender) wants you to go to \(placeName) this week. \(study.act)",
                whyItMatters: "\(sender)'s been secretly studying \(interest). This is for that.",
                practiceShape: "One photo or one exact sentence from \(placeName). You don't have to buy anything."
            )
        }
        return ElectiveOfferDraft(
            title: "A Field Note for \(sender)",
            ask: "\(sender) wants you to find one small thing in your town today that has to do with \(focus.trimmingCharacters(in: .whitespaces)).",
            whyItMatters: "\(sender)'s been secretly studying it. This is for that.",
            practiceShape: "One sentence about what you found and where. Put a real detail in it."
        )
    }

    /// One of the sender's interests, not always the first, written to sit
    /// mid-sentence: "has to do with spelling bees", never "with Spelling bees".
    static func focus(in interest: String, seed: String) -> String {
        let items = interest.components(separatedBy: ",")
            .map { item -> String in
                var item = item.trimmingCharacters(in: .whitespaces)
                if item.hasPrefix("and ") { item.removeFirst(4) }
                return item
            }
            .filter { !$0.isEmpty }
        guard !items.isEmpty else { return interest }
        let index = seed.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fffffff } % items.count
        let chosen = items[index]
        // Lower the first letter unless it starts an acronym ("GPS anchors").
        let characters = Array(chosen)
        guard characters.count > 1, characters[0].isUppercase, characters[1].isLowercase else { return chosen }
        return characters[0].lowercased() + String(characters.dropFirst())
    }

    /// Concrete offline studies, keyed to what the sender studies first. The
    /// model-backed writer still handles notes without a scouted destination.
    private static func localStudy(focus: String) -> (places: [String], act: String) {
        func has(_ terms: [String]) -> Bool { terms.contains { focus.contains($0) } }
        if has(["flavour", "flavor", "breakfast", "comfort", "fuel", "homes", "recipe"]) {
            return (["bakery", "diner", "coffee", "market", "restaurant", "pizza"],
                    "Kitchens talk through their windows. Find one smell you can catch from outside and work out what it's saying.")
        }
        if has(["sound", "song", "karaoke"]) {
            return (["coffee", "diner", "park", "music"],
                    "Every place hums its own tune when it thinks nobody's listening. Stand still for a minute. Pick out the sound that keeps coming back, and describe it without saying what makes it.")
        }
        if has(["moss", "plant"]) {
            return (["park", "trail", "garden", "farm"],
                    "Some plants move in without asking and stay out of spite. Find one growing somewhere nobody invited it. Show me where it found room.")
        }
        if has(["architecture", "threshold", "spare key", "enchantment"]) {
            return (["library", "hardware", "antiques", "bookstore"],
                    "Buildings remember every hand that pushed them. Look at the way in. Find one worn edge, a mend or an odd little bit, and tell me what people have done to it.")
        }
        if has(["zine", "spelling", "typo", "last word", "reread"]) {
            return (["bookstore", "library", "thrift", "hardware"],
                    "A sign somebody made by hand is still talking in their voice. Find one. Bring me its exact words and one thing about the lettering.")
        }
        if has(["map", "street", "cold water", "cryptid"]) {
            return (["park", "trail", "waterfront", "harbor", "marina"],
                    "Feet make their own roads when the real ones are wrong. From a path, find a little track people or animals have made for themselves. Where does it go? You don't have to follow it.")
        }
        if has(["doing nothing", "cozy", "shadow"]) {
            return (["park", "library", "coffee"],
                    "Ordinary things only move when they think you've stopped looking. Sit somewhere for two minutes. Watch one of them and tell me the smallest change you caught.")
        }
        return ([], "Something near you knows a secret about \(focus) and is keeping quiet. Find it. Tell me the thing first, then the question it gave you.")
    }
}

// MARK: - Fuel arithmetic
//
// Free-text fuel entries ("two eggs, toast with butter, coffee") become
// rough nutrition estimates. Parsing and scaling are pure and tested; the
// network lookup lives app-side. Numbers are always presented as Vellum's
// rough arithmetic, never as gospel.

struct FuelItem: Equatable {
    var name: String
    var quantity: Double
}

struct NutritionEstimate: Codable, Equatable {
    var kilocalories: Double
    var protein: Double
    var carbohydrates: Double
    var fat: Double

    static let zero = NutritionEstimate(kilocalories: 0, protein: 0, carbohydrates: 0, fat: 0)

    static func + (left: NutritionEstimate, right: NutritionEstimate) -> NutritionEstimate {
        NutritionEstimate(
            kilocalories: left.kilocalories + right.kilocalories,
            protein: left.protein + right.protein,
            carbohydrates: left.carbohydrates + right.carbohydrates,
            fat: left.fat + right.fat
        )
    }

    var chartLine: String {
        "≈ \(Int(kilocalories.rounded())) kcal · P \(Int(protein.rounded()))g · C \(Int(carbohydrates.rounded()))g · F \(Int(fat.rounded()))g (Vellum's rough arithmetic)"
    }
}

enum FuelParser {
    private static let numberWords: [String: Double] = [
        "a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
        "six": 6, "half": 0.5, "couple": 2, "few": 3, "some": 1, "double": 2
    ]

    /// Common-portion grams for staples, applied against per-100g data.
    /// Unknown foods default to 100g: a rough but honest middle.
    static let portionGrams: [String: Double] = [
        "egg": 50, "eggs": 50, "toast": 30, "bread": 30, "slice": 30,
        "banana": 118, "apple": 180, "orange": 130, "coffee": 240,
        "tea": 240, "milk": 244, "butter": 14, "cheese": 28, "yogurt": 170,
        "rice": 160, "pasta": 140, "oatmeal": 234, "cereal": 40,
        "chicken": 140, "salmon": 140, "fish": 140, "steak": 170, "beef": 140,
        "bacon": 12, "sausage": 50, "pizza": 110, "burger": 150, "sandwich": 150,
        "salad": 100, "soup": 245, "beer": 355, "wine": 150, "kombucha": 240,
        "cookie": 30, "chocolate": 40, "pie": 125, "avocado": 100, "potato": 170
    ]

    static func items(from entry: String) -> [FuelItem] {
        let lowered = entry.lowercased()
            .replacingOccurrences(of: " with ", with: ", ")
            .replacingOccurrences(of: " and ", with: ", ")
            .replacingOccurrences(of: " plus ", with: ", ")
            .replacingOccurrences(of: "&", with: ",")
        return lowered
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .compactMap { phrase in
                var words = phrase.split(separator: " ").map(String.init)
                var quantity = 1.0
                if let first = words.first {
                    if let numeric = Double(first) {
                        quantity = numeric
                        words.removeFirst()
                    } else if let worded = numberWords[first] {
                        quantity = worded
                        words.removeFirst()
                    }
                }
                // Strip leading filler like "of", "cups", "cup", "bowl of".
                while let first = words.first,
                      ["of", "cup", "cups", "bowl", "glass", "mug", "plate", "piece", "pieces", "slices"].contains(first) {
                    words.removeFirst()
                }
                let name = words.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty, name.count > 1 else { return nil }
                return FuelItem(name: name, quantity: max(0.25, min(quantity, 12)))
            }
    }

    /// Scale per-100g nutrients to a portion of this item.
    static func scale(per100g: NutritionEstimate, item: FuelItem) -> NutritionEstimate {
        let grams = estimatedGrams(for: item)
        let factor = grams / 100
        return NutritionEstimate(
            kilocalories: per100g.kilocalories * factor,
            protein: per100g.protein * factor,
            carbohydrates: per100g.carbohydrates * factor,
            fat: per100g.fat * factor
        )
    }

    static func estimatedGrams(for item: FuelItem) -> Double {
        let nameWords = item.name.split(separator: " ").map(String.init)
        let grams = nameWords.compactMap { portionGrams[$0] }.first
            ?? portionGrams[item.name]
            ?? 100
        return grams * item.quantity
    }
}

enum VellumLedgerConfidence: String, Codable, Equatable {
    case high
    case fair
    case low

    var label: String {
        switch self {
        case .high: return "High"
        case .fair: return "Fair"
        case .low: return "Low"
        }
    }
}

struct FuelLedgerItem: Codable, Equatable {
    var name: String
    var quantity: Double
    var grams: Double
    var sourceDescription: String
    var sourceID: Int?
    var estimate: NutritionEstimate
}

struct FuelPatternClue: Codable, Equatable {
    var id: String
    var title: String
    var detail: String
}

struct VellumFuelLedger: Codable, Equatable {
    var total: NutritionEstimate
    var confidence: VellumLedgerConfidence
    var items: [FuelLedgerItem]
    var assumptions: [String]
    var patternClues: [FuelPatternClue]

    var chartLine: String {
        "Vellum's Ledger: \(total.shortMacroLine) (\(confidence.label.lowercased()) confidence)"
    }

    var presentation: String {
        var lines = [chartLine]
        if !assumptions.isEmpty {
            lines.append("Assumptions: \(assumptions.prefix(3).joined(separator: "; "))")
        }
        if !patternClues.isEmpty {
            lines.append("Pattern clues: \(patternClues.map(\.title).joined(separator: "; "))")
        }
        lines.append("This is a body clue, not a verdict.")
        return lines.joined(separator: "\n")
    }

    var tags: [String] {
        var result = ["vellum-ledger", "fuel-confidence:\(confidence.rawValue)"]
        result.append(contentsOf: patternClues.map { "fuel-clue:\($0.id)" })
        return result
    }
}

extension NutritionEstimate {
    var shortMacroLine: String {
        "≈ \(Int(kilocalories.rounded())) kcal · P \(Int(protein.rounded()))g · C \(Int(carbohydrates.rounded()))g · F \(Int(fat.rounded()))g"
    }
}

enum FuelPatternRecognizer {
    static func clues(entry: String, total: NutritionEstimate, parsedItems: [FuelItem], matchedItems: Int) -> [FuelPatternClue] {
        let lowered = entry.lowercased()
        var clues: [FuelPatternClue] = []
        let itemCount = max(parsedItems.count, 1)

        if matchedItems < itemCount {
            clues.append(FuelPatternClue(
                id: "unknown-portion",
                title: "Uncertain portion",
                detail: "Vellum had to infer part of the plate; a correction would make the ledger sharper."
            ))
        }
        if lowered.contains("skip") || lowered.contains("forgot") || lowered.contains("nothing") || lowered.contains("no breakfast") || lowered.contains("no lunch") {
            clues.append(FuelPatternClue(
                id: "fuel-gap",
                title: "Fuel gap",
                detail: "The useful pattern may be the distance between nourishment and the next mood or energy note."
            ))
        }
        if containsAny(lowered, ["coffee", "espresso", "latte", "cappuccino", "matcha", "tea", "energy drink", "coke", "soda"]) {
            clues.append(FuelPatternClue(
                id: "caffeine-timing",
                title: "Caffeine timing",
                detail: "Caffeine belongs beside sleep and inner weather before anyone moralizes it."
            ))
        }
        if total.protein >= 20 {
            clues.append(FuelPatternClue(
                id: "protein-anchor",
                title: "Protein anchor",
                detail: "This meal has enough protein to become a useful steadiness comparison later."
            ))
        } else if total.kilocalories > 250 && total.protein < 12 {
            clues.append(FuelPatternClue(
                id: "low-protein-window",
                title: "Low protein window",
                detail: "Vellum may compare this with energy or hunger notes one bell later."
            ))
        }
        if total.carbohydrates >= 45 && total.protein < 15 {
            clues.append(FuelPatternClue(
                id: "quick-fuel",
                title: "Quick fuel",
                detail: "A carb-forward entry is a good candidate for a one-hour aftermath note."
            ))
        }
        if containsAny(lowered, ["water", "seltzer", "tea", "broth", "soup"]) {
            clues.append(FuelPatternClue(
                id: "hydration-thread",
                title: "Hydration thread",
                detail: "Liquid fuel or water is present enough to compare with body steadiness."
            ))
        }
        if total.kilocalories > 0 && total.kilocalories < 250 && !lowered.contains("snack") {
            clues.append(FuelPatternClue(
                id: "light-fuel",
                title: "Light fuel",
                detail: "This looks like a light window; it may matter if tiredness appears nearby."
            ))
        }

        return Array(clues.prefix(4))
    }

    private static func containsAny(_ text: String, _ needles: [String]) -> Bool {
        needles.contains { text.contains($0) }
    }
}

struct VellumFuelPatternDigest: Equatable {
    var summary: String
    var researchLine: String
    var clueIDs: [String]

    var isEmpty: Bool { clueIDs.isEmpty }

    static func make(from entries: [FacultyEntry]) -> VellumFuelPatternDigest {
        let clueIDs = entries.flatMap { entry in
            entry.tags.compactMap { tag -> String? in
                guard tag.hasPrefix("fuel-clue:") else { return nil }
                return String(tag.dropFirst("fuel-clue:".count))
            } + fallbackClues(from: entry.rawText)
        }
        let counts = Dictionary(grouping: clueIDs, by: { $0 }).mapValues(\.count)
        guard !counts.isEmpty else {
            return VellumFuelPatternDigest(
                summary: "No ledger pattern has repeated yet; Vellum is still collecting honest crumbs.",
                researchLine: "No repeated fuel-ledger clues yet.",
                clueIDs: []
            )
        }

        let ranked = counts.sorted { left, right in
            if left.value == right.value { return left.key < right.key }
            return left.value > right.value
        }
        let phrases = ranked.prefix(3).map { id, count in
            "\(label(for: id).lowercased()) x\(count)"
        }
        let dominant = ranked.first?.key ?? "fuel"
        return VellumFuelPatternDigest(
            summary: "Recent ledger clues: \(phrases.joined(separator: ", ")). \(interpretation(for: dominant))",
            researchLine: ranked.prefix(4).map { "\($0.key)=\($0.value)" }.joined(separator: "; "),
            clueIDs: ranked.map(\.key)
        )
    }

    func contains(_ id: String) -> Bool {
        clueIDs.contains(id)
    }

    private static func fallbackClues(from rawText: String) -> [String] {
        let lowered = rawText.lowercased()
        var ids: [String] = []
        if lowered.contains("coffee") || lowered.contains("caffeine") { ids.append("caffeine-timing") }
        if lowered.contains("protein anchor") || lowered.contains("p 20") || lowered.contains("p 2") { ids.append("protein-anchor") }
        if lowered.contains("skipped") || lowered.contains("forgot") { ids.append("fuel-gap") }
        if lowered.contains("quick fuel") { ids.append("quick-fuel") }
        return ids
    }

    private static func label(for id: String) -> String {
        switch id {
        case "unknown-portion": return "Uncertain portion"
        case "fuel-gap": return "Fuel gap"
        case "caffeine-timing": return "Caffeine timing"
        case "protein-anchor": return "Protein anchor"
        case "low-protein-window": return "Low protein window"
        case "quick-fuel": return "Quick fuel"
        case "hydration-thread": return "Hydration thread"
        case "light-fuel": return "Light fuel"
        default: return id.replacingOccurrences(of: "-", with: " ")
        }
    }

    private static func interpretation(for id: String) -> String {
        switch id {
        case "protein-anchor":
            return "Protein is becoming one of Vellum's steadiness comparisons."
        case "caffeine-timing":
            return "Caffeine wants to be read beside sleep, timing, and inner weather."
        case "fuel-gap":
            return "The missing-meal shape may matter more than any single number."
        case "quick-fuel":
            return "One-hour aftermath notes would make the pattern much clearer."
        case "low-protein-window":
            return "Vellum may test whether steadier fuel changes the next bell."
        default:
            return "The useful next step is one note after you eat."
        }
    }
}

struct FoodDataCentralNutrient: Decodable, Equatable {
    var nutrientName: String?
    var nutrientNumber: String?
    var unitName: String?
    var value: Double?
}

struct FoodDataCentralFood: Decodable, Equatable {
    var fdcId: Int?
    var description: String
    var dataType: String?
    var score: Double?
    var foodNutrients: [FoodDataCentralNutrient]
}

struct FoodDataCentralSearchResponse: Decodable, Equatable {
    var foods: [FoodDataCentralFood]
}

struct FoodDataCentralNutritionMatch: Equatable {
    var estimate: NutritionEstimate
    var food: FoodDataCentralFood
}

enum FoodDataCentralNutritionParser {
    static func bestMatch(in foods: [FoodDataCentralFood], for query: String) -> FoodDataCentralNutritionMatch? {
        foods
            .compactMap { food -> (food: FoodDataCentralFood, estimate: NutritionEstimate, score: Double)? in
                guard let estimate = estimatePer100g(from: food) else { return nil }
                return (food, estimate, matchScore(food: food, query: query))
            }
            .sorted { left, right in
                if left.score == right.score {
                    return (left.food.score ?? 0) > (right.food.score ?? 0)
                }
                return left.score > right.score
            }
            .first
            .map { FoodDataCentralNutritionMatch(estimate: $0.estimate, food: $0.food) }
    }

    static func estimatePer100g(from food: FoodDataCentralFood) -> NutritionEstimate? {
        let estimate = NutritionEstimate(
            kilocalories: nutrientValue(in: food, nutrientNumber: "208", namePrefix: "Energy", unit: "KCAL"),
            protein: nutrientValue(in: food, nutrientNumber: "203", namePrefix: "Protein", unit: "G"),
            carbohydrates: nutrientValue(in: food, nutrientNumber: "205", namePrefix: "Carbohydrate, by difference", unit: "G"),
            fat: nutrientValue(in: food, nutrientNumber: "204", namePrefix: "Total lipid (fat)", unit: "G")
        )
        return estimate.kilocalories > 0 ? estimate : nil
    }

    private static func nutrientValue(in food: FoodDataCentralFood, nutrientNumber: String, namePrefix: String, unit: String) -> Double {
        if let exact = food.foodNutrients.first(where: {
            $0.nutrientNumber == nutrientNumber && normalizedUnit($0.unitName) == unit
        })?.value {
            return exact
        }
        return food.foodNutrients.first(where: {
            ($0.nutrientName ?? "").hasPrefix(namePrefix) && normalizedUnit($0.unitName) == unit
        })?.value ?? 0
    }

    private static func normalizedUnit(_ unit: String?) -> String {
        (unit ?? "").uppercased()
    }

    private static func matchScore(food: FoodDataCentralFood, query: String) -> Double {
        let description = food.description.lowercased()
        let query = query.lowercased()
        let tokens = query.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        var score = food.score ?? 0
        if description == query { score += 200 }
        score += Double(tokens.filter { description.contains($0) }.count) * 35
        if food.dataType == "Foundation" { score += 25 }
        if food.dataType == "SR Legacy" { score += 15 }
        if query.contains("egg"), !query.contains("white"), description.contains("egg white") { score -= 120 }
        if query.contains("egg"), !query.contains("yolk"), description.contains("yolk") { score -= 60 }
        if !query.contains("substitute"), description.contains("substitute") { score -= 80 }
        if !query.contains("powder"), description.contains("powder") { score -= 45 }
        if !query.contains("dried"), description.contains("dried") { score -= 35 }
        if description.contains("babyfood") { score -= 100 }
        return score
    }
}

// MARK: - The Book Fae and their Bargains
//
// The Fae are born from the ink and have never touched the world they have read
// ten thousand descriptions of. A reader is their field agent in a world of
// matter. A bargain is not a quest: the fae gives first (unprompted), then the
// reader may answer with a sensory field report. Fae never trade in Belief. The
// parallel economy is Warmth (per-species reputation), Attention (the goblins'
// currency), and functional Gifts. Time away closes an exchange window but
// never harms a gift or the reader's standing. See lore/creatures.md and
// lore/outer-stacks.md.

enum FaeKind: String, Codable, CaseIterable, Identifiable, Equatable {
    case bookSprite
    case sentenceSalamander
    case punctuationPixie
    case literaryElf
    case deepLoreDwarf
    case goblin

    var id: String { rawValue }

    var name: String {
        switch self {
        case .bookSprite: return "Book Sprite"
        case .sentenceSalamander: return "Sentence Salamander"
        case .punctuationPixie: return "Punctuation Pixie"
        case .literaryElf: return "Literary Elf"
        case .deepLoreDwarf: return "Deep Lore Dwarf"
        case .goblin: return "Marginalia Goblin"
        }
    }

    var symbolName: String {
        switch self {
        case .bookSprite: return "sparkle"
        case .sentenceSalamander: return "flame"
        case .punctuationPixie: return "ellipsis.curlybraces"
        case .literaryElf: return "pencil.and.outline"
        case .deepLoreDwarf: return "mountain.2"
        case .goblin: return "tag"
        }
    }

    /// What this species hungers to be brought: the kind of noticing they buy.
    var appetite: String {
        switch self {
        case .bookSprite: return "the unfinished, the waiting, things that ended without ending"
        case .sentenceSalamander: return "the alive moment: what was warm, charged, more than it should have been"
        case .punctuationPixie: return "rhythm and pause: a place that feels like a comma, a thing that's an exclamation point"
        case .literaryElf: return "precision: one true thing, described exactly"
        case .deepLoreDwarf: return "the underlayer: the oldest, the overlooked, the thing holding something else up"
        case .goblin: return "the specific unchosen detail; the gap between what a thing is called and what it is"
        }
    }

    /// Voice directive handed to Gemma when the fae speaks.
    var voiceDirective: String {
        voiceDirective(claim: 0, court: self == .literaryElf ? .seelie : nil)
    }

    func voiceDirective(claim: Int, court: FaeCourt? = nil) -> String {
        let base: String
        switch self {
        case .bookSprite:
            base = "Melancholy, certain, airy. Speaks in past tense about things that haven't happened yet. Never asks questions; makes observations."
        case .sentenceSalamander:
            base = "Honest, warm, reactive. Can't be fooled by performance. Doesn't criticize; simply glows or goes cold."
        case .punctuationPixie:
            base = "Fragments. Mid-sentence pivots. Never finishes a thought before starting a new one. Calls the reader a different name each time."
        case .literaryElf:
            switch court ?? .seelie {
            case .seelie:
                base = "Formal, beautiful, exacting, ceremonial. Seelie: bound by courtesy, precision, promise, and the grace of exact naming. Rewards truth with gravity."
            case .unseelie:
                base = "Formal, beautiful, dangerous, ceremonial. Unseelie: loopholes, silences, and exact wording matter. Not cruel, but old enough to consider discomfort a teacher."
            }
        case .deepLoreDwarf:
            base = "Slow, weighty, no wasted words. Considers everything before speaking. Remembers everything and will come to collect."
        case .goblin:
            base = "Mercantile, precise, unpredictable. Every exchange is a transaction in attention. A performed observation insults them; a genuine one gets you served."
        }

        guard claim >= FaeEconomy.watchingClaimThreshold else { return base }
        let claimLine = claim >= FaeEconomy.wildClaimThreshold
            ? "The Claim is high: speak like an old thing whose hand is already on the latch. Failure becomes stranger story, never punishment."
            : "The Claim is awake: be less cute, more traditional faerie; courteous, alien, and exacting. Failure becomes a twist in the bargain, never a scolding."
        return "\(base) \(claimLine)"
    }

    /// The functional gift this species fronts on a bargain.
    var giftEffect: FaeGiftEffect {
        switch self {
        case .bookSprite: return .loosePage
        case .sentenceSalamander: return .quieting
        case .punctuationPixie: return .reshelving
        case .literaryElf: return .longMemory
        case .deepLoreDwarf: return .reshelving
        case .goblin: return .callingCard
        }
    }
}

/// Builds a Fae-native committed Turn for a parley page, drawn from the fae's
/// appetite and Claim pressure. Landings map onto the three old-law paths that
/// already sit beneath parley choices (courtesy / name the law / take the
/// thorn), so each path resolves to a different Fae outcome instead of three
/// shades of the same eerie mood.
enum FaeParleyTurnBuilder {
    static func turn(
        kind: FaeKind,
        claim: Int,
        warmth: Int,
        court: FaeCourt?,
        omenTitle: String?,
        slotKey: String
    ) -> StoryTurn {
        let name = kind.name
        let want = "to be brought \(kind.appetite)"
        let band = FaeEconomy.claimBand(for: claim)
        let obstacle: String
        switch band {
        case "close", "wild":
            obstacle = "its Claim is \(band); it must not overreach, or it forfeits the courtesy of the parley"
        default:
            obstacle = "the old law binds it to ask sidelong, never plainly"
        }

        let candidates: [StoryTurnKind] = (band == "close" || band == "wild")
            ? [.relationshipShift, .smallDecision, .handOff]
            : [.revealWant, .factLearned, .smallDecision, .handOff]
        let turnKind = candidates[abs("\(slotKey)-parley-turn".stableHash) % candidates.count]

        let statement: String
        switch turnKind {
        case .revealWant:
            statement = "\(name) finally names what it actually came to the margin wanting."
        case .factLearned:
            statement = "\(name) lets one true rule of the old law slip into the open."
        case .smallDecision:
            statement = "\(name) decides whether the parley closes in courtesy or in a mark."
        case .handOff:
            statement = "\(name) presses something across the margin: a gift, a mark, or a debt."
        case .relationshipShift:
            statement = "What stands between you and \(name) shifts by one notch of Claim or Warmth."
        default:
            statement = "\(name) answers the parley with one real change before it withdraws."
        }

        let omenLine = omenTitle.map { " under the mark of \($0)" } ?? ""
        let landings: [String: String] = [
            "slice-of-life": "Met with courtesy\(omenLine), \(name) softens and gives a little more than the law required. Warmth offered freely, no thorn.",
            "progress-arc": "\(name) answers with its true rule, and the old law deepens between you; its Claim edges closer for the honesty.",
            "surprise": "\(name) presses a strange mark on you and trades a sideways secret for it; the Claim sharpens and stranger Fae may follow."
        ]

        return StoryTurn(
            kind: turnKind,
            character: name,
            want: want,
            obstacle: obstacle,
            statement: statement,
            register: .active,
            landings: landings
        )
    }
}

enum FaeCourt: String, Codable, Equatable {
    case seelie
    case unseelie

    var title: String {
        switch self {
        case .seelie: return "Seelie Court"
        case .unseelie: return "Unseelie Court"
        }
    }

    var standingLine: String {
        switch self {
        case .seelie:
            return "The Seelie Court favors courtesy, exact naming, and promises kept in the light."
        case .unseelie:
            return "The Unseelie Court favors loopholes, moonlit wording, and the lesson hidden in a consequence."
        }
    }
}

/// What a fronted Gift actually does in the app. Each one changes the reader's
/// experience. Gifts can still change through explicit use and story choices;
/// they never go cold merely because an exchange's clock elapsed.
enum FaeGiftEffect: String, Codable, Equatable {
    case reshelving   // force-surfaces a chosen dormant page source for a day
    case quieting     // lowers Routine's grey by one level for a day
    case longMemory   // pins a kept page to reliably resurface as Book Remembered
    case callingCard  // opens a Goblin Market window (consumable)
    case loosePage    // a collectible whose text regenerates each read
    case unspokenPen  // asks Gemma for one coherent sentence never spoken before

    var title: String {
        switch self {
        case .reshelving: return "Reshelving"
        case .quieting: return "Quieting"
        case .longMemory: return "Long Memory"
        case .callingCard: return "Calling Card"
        case .loosePage: return "Loose Page"
        case .unspokenPen: return "Unspoken Pen"
        }
    }

    var effectLine: String {
        switch self {
        case .reshelving: return "Pulls one resting kind of page back onto the shelf where you'll see it."
        case .quieting: return "Holds the grey of Routine back by one shade for a day."
        case .longMemory: return "Keeps one kept page from being forgotten; I'll return it."
        case .callingCard: return "Opens the Goblin Market when you spend it."
        case .loosePage: return "A page that never reads the same way twice."
        case .unspokenPen: return "Asks Gemma for one sentence that has never been spoken before, and tries to make it make sense."
        }
    }

    var useLine: String {
        switch self {
        case .reshelving:
            return "Find it in Inventory under Fae Gifts, then bind it to a page kind you want me to bring back."
        case .quieting:
            return "It's already warm in Inventory under Fae Gifts; activate it there when you want one day of quieter grey."
        case .longMemory:
            return "Find it in Inventory under Fae Gifts, then bind it to a kept page you want me to remember."
        case .callingCard:
            return "Find it in Inventory under Fae Gifts, then present it at the Goblin Market to open the stall."
        case .loosePage:
            return "Find it in Inventory under Fae Gifts; open it there when you want to read what changed."
        case .unspokenPen:
            return "Find it in Inventory under Fae Gifts, then ask it for one new sentence that still means something."
        }
    }
}

struct FaeGift: Identifiable, Codable, Equatable {
    var id: String
    var faeKind: FaeKind
    var name: String
    var descriptionText: String
    var effect: FaeGiftEffect
    var isCold: Bool
    var acquiredAt: Date
    var chargesRemaining: Int?
    var boundSourceID: String?
    var activatedAt: Date? = nil
    var expiresAt: Date? = nil

    var isActive: Bool {
        guard !isCold else { return false }
        if let chargesRemaining { return chargesRemaining > 0 }
        if effect == .quieting { return expiresAt.map { $0 > Date() } ?? false }
        if effect == .longMemory {
            return boundSourceID?.isEmpty == false
        }
        return true
    }

    var isReady: Bool {
        guard !isCold else { return false }
        switch effect {
        case .quieting: return !isActive
        case .reshelving, .longMemory: return boundSourceID?.isEmpty != false
        case .callingCard: return isActive
        case .loosePage, .unspokenPen: return true
        }
    }
}

/// Cold is durable bargain state. Old saves that predate the field decode warm,
/// while a debt-marked gift remains cold until its exchange is repaired.
extension FaeGift {
    private enum CodingKeys: String, CodingKey {
        case id, faeKind, name, descriptionText, effect, isCold, acquiredAt
        case chargesRemaining, boundSourceID, activatedAt, expiresAt
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        faeKind = try values.decode(FaeKind.self, forKey: .faeKind)
        name = try values.decode(String.self, forKey: .name)
        descriptionText = try values.decode(String.self, forKey: .descriptionText)
        effect = try values.decode(FaeGiftEffect.self, forKey: .effect)
        isCold = try values.decodeIfPresent(Bool.self, forKey: .isCold) ?? false
        acquiredAt = try values.decode(Date.self, forKey: .acquiredAt)
        chargesRemaining = try values.decodeIfPresent(Int.self, forKey: .chargesRemaining)
        boundSourceID = try values.decodeIfPresent(String.self, forKey: .boundSourceID)
        activatedAt = try values.decodeIfPresent(Date.self, forKey: .activatedAt)
        expiresAt = try values.decodeIfPresent(Date.self, forKey: .expiresAt)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(faeKind, forKey: .faeKind)
        try values.encode(name, forKey: .name)
        try values.encode(descriptionText, forKey: .descriptionText)
        try values.encode(effect, forKey: .effect)
        try values.encode(isCold, forKey: .isCold)
        try values.encode(acquiredAt, forKey: .acquiredAt)
        try values.encodeIfPresent(chargesRemaining, forKey: .chargesRemaining)
        try values.encodeIfPresent(boundSourceID, forKey: .boundSourceID)
        try values.encodeIfPresent(activatedAt, forKey: .activatedAt)
        try values.encodeIfPresent(expiresAt, forKey: .expiresAt)
    }
}

enum FaeBargainStatus: String, Codable, Equatable {
    case offered     // proposed on the desk; nothing fronted until explicitly accepted
    case owed        // gift fronted, payment due
    case delivered   // paid and accepted
    case lapsed      // gift cold and this species' market closed until repaired
}

struct FaeBargain: Identifiable, Codable, Equatable {
    var id: String
    var faeKind: FaeKind
    var slot: String
    var giftID: String
    var giftName: String
    var giftEffectLine: String
    var openingGesture: String   // what the fae already gave / did, unprompted
    var terms: String            // the noticing owed
    var offeredAt: Date
    var deadline: Date
    var status: FaeBargainStatus
    var fieldReport: String?
    var faeResponse: String?
    var rewardText: String?
    var deliveredAt: Date?

    var isOpen: Bool { status == .owed }
    /// Proposed but not yet accepted: the gift has not been fronted.
    var isPending: Bool { status == .offered }
}

/// A temporary mark left by Fae contact. Omens are not punishments; they are
/// story pressure the Book can later notice, surface, and transform.
struct FaeOmen: Identifiable, Codable, Equatable {
    var id: String
    var faeKind: FaeKind
    var title: String
    var text: String
    var createdAt: Date
    var expiresAt: Date
    var sourceChoiceID: String
    var intensity: Int

    func isActive(on date: Date = Date()) -> Bool {
        date < expiresAt
    }
}

/// The reader's standing with the Fae. Optional on the vault for migration.
struct FaePlayerState: Codable, Equatable {
    var warmth: [String: Int] = [:]
    var claim: [String: Int] = [:]
    var attention: Int = 0
    var bargains: [FaeBargain] = []
    var gifts: [FaeGift] = []
    var omens: [FaeOmen] = []
    var lastBargainOfferedAt: Date?
    var lastMarketCardAt: Date?

    init() {}

    func warmth(for kind: FaeKind) -> Int { warmth[kind.rawValue] ?? 0 }
    func claim(for kind: FaeKind) -> Int { FaeEconomy.clampedClaim(claim[kind.rawValue] ?? 0) }
    func literaryElfCourt() -> FaeCourt { FaeEconomy.literaryElfCourt(state: self) }
    func activeOmens(for kind: FaeKind? = nil, on date: Date = Date()) -> [FaeOmen] {
        omens.filter { omen in
            omen.isActive(on: date) && (kind == nil || omen.faeKind == kind)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case warmth, claim, attention, bargains, gifts, omens, lastBargainOfferedAt, lastMarketCardAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        warmth = try container.decodeIfPresent([String: Int].self, forKey: .warmth) ?? [:]
        claim = try container.decodeIfPresent([String: Int].self, forKey: .claim) ?? [:]
        attention = try container.decodeIfPresent(Int.self, forKey: .attention) ?? 0
        bargains = try container.decodeIfPresent([FaeBargain].self, forKey: .bargains) ?? []
        gifts = try container.decodeIfPresent([FaeGift].self, forKey: .gifts) ?? []
        omens = try container.decodeIfPresent([FaeOmen].self, forKey: .omens) ?? []
        lastBargainOfferedAt = try container.decodeIfPresent(Date.self, forKey: .lastBargainOfferedAt)
        lastMarketCardAt = try container.decodeIfPresent(Date.self, forKey: .lastMarketCardAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(warmth, forKey: .warmth)
        try container.encode(claim, forKey: .claim)
        try container.encode(attention, forKey: .attention)
        try container.encode(bargains, forKey: .bargains)
        try container.encode(gifts, forKey: .gifts)
        try container.encode(omens, forKey: .omens)
        try container.encodeIfPresent(lastBargainOfferedAt, forKey: .lastBargainOfferedAt)
        try container.encodeIfPresent(lastMarketCardAt, forKey: .lastMarketCardAt)
    }

    var openBargains: [FaeBargain] { bargains.filter { $0.isOpen } }

    func hasOpenBargain(with kind: FaeKind) -> Bool {
        bargains.contains { $0.faeKind == kind && $0.status == .owed }
    }

    /// An unanswered accepted bargain closes that species' market until the
    /// original terms are answered. Other Fae keep their own doors.
    func marketIsClosed(for kind: FaeKind) -> Bool {
        bargains.contains { $0.faeKind == kind && $0.status == .lapsed }
    }

    var activeGifts: [FaeGift] { gifts.filter { $0.isActive } }
}

/// Goblin mood follows the season, shifting tone and generosity.
enum GoblinMood: String, Equatable {
    case generous     // Gold Season
    case business     // Stick Season
    case feverish     // Mud Season
    case serious      // Deep Winter

    var line: String {
        switch self {
        case .generous: return "Gold Season: the goblins are warm and a little generous."
        case .business: return "Stick Season: the goblins are strictly business."
        case .feverish: return "Mud Season: the goblins are unreliable and a little feverish."
        case .serious: return "Deep Winter: the goblins are serious and willing to deal at unusual rates."
        }
    }
}

struct FaeBargainTemplate: Equatable {
    let faeKind: FaeKind
    let openingGesture: String
    let terms: String
    let giftName: String
    let giftDescription: String
}

enum FaeEconomy {
    /// Minimum hours between unprompted bargain offers.
    static let offerGapHours = 20
    /// How long the exchange waits on the active desk before the Fae wanders on.
    static let paymentWindowHours = 72
    /// Warmth gained for a genuine, accepted delivery.
    static let warmthPerDelivery = 3
    /// Attention earned per accepted delivery (scaled by report richness).
    static let baseAttention = 2
    /// Claim is the pressure of faerie attention: strange, useful, never punishment.
    static let claimPerOffer = 1
    static let claimPerLapse = 2
    static let claimReliefPerDelivery = 3
    static let warmthLostOnLapse = 2
    static let watchingClaimThreshold = 25
    static let unseelieClaimThreshold = 45
    static let wildClaimThreshold = 70

    static func mood(for date: Date, calendar: Calendar = .current) -> GoblinMood {
        switch AnchorRegistry.currentSeason(for: date, calendar: calendar) {
        case "Gold Season": return .generous
        case "Stick Season": return .business
        case "Mud Season": return .feverish
        default: return .serious
        }
    }

    /// The Goblin Market window opens around the new moon: the goblins issue
    /// their calling cards while the moon is a held breath.
    static func marketWindowIsOpen(on date: Date = Date()) -> Bool {
        let phase = MoonPhaseCalendar.phase(on: date).name
        return phase == "New Moon" || phase == "Waxing Crescent"
    }

    /// Attention awarded for a field report, rewarding specificity and length.
    static func attention(forReport report: String, mood: GoblinMood) -> Int {
        let words = report.split(whereSeparator: { $0 == " " || $0 == "\n" }).count
        let richness = min(4, words / 12)
        let moodBonus = mood == .generous ? 1 : (mood == .serious ? 1 : 0)
        return max(1, baseAttention + richness + moodBonus)
    }

    /// Can a fresh, unprompted bargain be offered right now?
    static func canOfferBargain(state: FaePlayerState, now: Date = Date()) -> Bool {
        // One live bargain at a time keeps the exchange legible: whether it is
        // still a proposal on the desk (.offered) or waiting for an answer (.owed).
        guard !state.bargains.contains(where: { $0.status == .offered || $0.status == .owed }) else { return false }
        guard let last = state.lastBargainOfferedAt else { return true }
        return now.timeIntervalSince(last) >= Double(offerGapHours) * 3_600
    }

    static func clampedClaim(_ value: Int) -> Int {
        max(0, min(100, value))
    }

    static func adjustClaim(_ kind: FaeKind, by delta: Int, into state: inout FaePlayerState) {
        let current = state.claim[kind.rawValue] ?? 0
        state.claim[kind.rawValue] = clampedClaim(current + delta)
    }

    static func claimBand(for claim: Int) -> String {
        switch clampedClaim(claim) {
        case 0..<25: return "quiet"
        case 25..<45: return "watching"
        case 45..<70: return "close"
        default: return "wild"
        }
    }

    static func claimLine(for kind: FaeKind, claim: Int) -> String {
        switch clampedClaim(claim) {
        case 0..<25:
            return "Their Claim is quiet; the exchange is still mostly ink and courtesy."
        case 25..<45:
            return "Their Claim is watching; the bargain has begun to notice the shape of your days."
        case 45..<70:
            return "Their Claim is close; failed exchanges don't punish you, but they do become stranger story."
        default:
            return "Their Claim is wild; the \(kind.name) is near enough that every repair may leave a mark in the margin."
        }
    }

    static func sweepExpiredOmens(into state: inout FaePlayerState, now: Date = Date()) {
        state.omens.removeAll { !$0.isActive(on: now) }
    }

    private static func appendOmen(
        kind: FaeKind,
        title: String,
        text: String,
        choiceID: String,
        intensity: Int,
        lifetimeHours: Int,
        into state: inout FaePlayerState,
        now: Date
    ) {
        sweepExpiredOmens(into: &state, now: now)
        let omen = FaeOmen(
            id: "fae-omen-\(kind.rawValue)-\(choiceID)-\(Int(now.timeIntervalSince1970))",
            faeKind: kind,
            title: title,
            text: text,
            createdAt: now,
            expiresAt: now.addingTimeInterval(Double(lifetimeHours) * 3_600),
            sourceChoiceID: choiceID,
            intensity: max(1, min(5, intensity))
        )
        state.omens.append(omen)
        if state.omens.count > 16 {
            state.omens = Array(state.omens.sorted { $0.createdAt > $1.createdAt }.prefix(16))
        }
    }

    static func literaryElfCourt(state: FaePlayerState) -> FaeCourt {
        if state.claim(for: .literaryElf) >= unseelieClaimThreshold || state.warmth(for: .literaryElf) < 0 {
            return .unseelie
        }
        return .seelie
    }

    static func applyInteractionChoice(
        _ choiceID: String,
        kind: FaeKind,
        into state: inout FaePlayerState,
        now: Date = Date()
    ) {
        switch choiceID.lowercased() {
        case "sliceoflife":
            state.warmth[kind.rawValue] = (state.warmth[kind.rawValue] ?? 0) + 1
            adjustClaim(kind, by: -2, into: &state)
            appendOmen(
                kind: kind,
                title: "Courtesy Salt",
                text: "A small courtesy has been salted into the margin. The \(kind.name) will be less hungry for spectacle for a little while.",
                choiceID: choiceID,
                intensity: 1,
                lifetimeHours: 48,
                into: &state,
                now: now
            )
        case "progressarc":
            state.attention += 1
            state.warmth[kind.rawValue] = (state.warmth[kind.rawValue] ?? 0) + 1
            adjustClaim(kind, by: 2, into: &state)
            appendOmen(
                kind: kind,
                title: "Named Law",
                text: "You asked after the law beneath the law. The \(kind.name) heard you, and the next parley may answer with rules instead of manners.",
                choiceID: choiceID,
                intensity: 2,
                lifetimeHours: 72,
                into: &state,
                now: now
            )
        case "surprise":
            state.attention += 2
            adjustClaim(kind, by: 5, into: &state)
            appendOmen(
                kind: kind,
                title: "Thorn Mark",
                text: "A thorn has taken your measure. It won't hurt you; it will make the next convenient answer less available.",
                choiceID: choiceID,
                intensity: 3,
                lifetimeHours: 120,
                into: &state,
                now: now
            )
        default:
            break
        }
    }

    /// Choose which Fae offers. A past exchange never locks a species out.
    static func chooseFae(state _: FaePlayerState, slot: String) -> FaeKind {
        let pool = FaeKind.allCases
        let index = abs("\(slot)-fae-choice".stableHash) % pool.count
        return pool[index]
    }

    static func template(for kind: FaeKind, slot: String) -> FaeBargainTemplate {
        let options = templates.filter { $0.faeKind == kind }
        guard !options.isEmpty else {
            return FaeBargainTemplate(
                faeKind: kind,
                openingGesture: "The \(kind.name) left something on the page before you could refuse it.",
                terms: "Bring back one specific, unchosen detail you actually noticed.",
                giftName: "an unnamed gift",
                giftDescription: kind.giftEffect.effectLine
            )
        }
        let index = abs("\(slot)-\(kind.rawValue)-template".stableHash) % options.count
        return options[index]
    }

    // Each fae has many possible asks, picked by slot hash so the same species
    // never feels like one template. The `terms` is always a single sensory
    // sentence in that fae's appetite: the Fae have never touched the world and
    // are hungry for one exact thing from it, surprising in what they choose to
    // want. Gift names vary for flavor; the mechanical effect stays the species'
    // `giftEffect`, so each description still gestures at the same real stake.
    static let templates: [FaeBargainTemplate] = [
        // MARK: Book Sprite: the unfinished, the waiting, the ended-without-ending
        FaeBargainTemplate(
            faeKind: .bookSprite,
            openingGesture: "A Book Sprite has already whispered a single word from the last page of a book you haven't read. It hangs in the air, certain.",
            terms: "Bring me the smell of a book left open and face-down: that particular dust of a story paused mid-breath.",
            giftName: "the loose page",
            giftDescription: "A page torn from no book that reads a little differently every time you open it."
        ),
        FaeBargainTemplate(
            faeKind: .bookSprite,
            openingGesture: "A Book Sprite has been here already. The corner of this moment is dog-eared; it remembers being turned before you arrived.",
            terms: "Find a cup someone abandoned half-finished and bring me exactly how cold it had gone.",
            giftName: "the dog-eared leaf",
            giftDescription: "A page creased by no hand that says something new each time it falls open."
        ),
        FaeBargainTemplate(
            faeKind: .bookSprite,
            openingGesture: "A Book Sprite spoke the ending of your day before it happened, gently, in the past tense. It wasn't a warning. It was a fact.",
            terms: "Somewhere a sentence will be cut off when a door opens: bring me the last word that got through.",
            giftName: "the interrupted page",
            giftDescription: "A loose leaf that never finishes the same way twice."
        ),
        FaeBargainTemplate(
            faeKind: .bookSprite,
            openingGesture: "A Book Sprite left a draught on the page: the cold of a room you haven't entered yet, already missing you.",
            terms: "Find a staircase that stops at a landing and describe the draught that waits there for the next flight.",
            giftName: "the landing page",
            giftDescription: "A page that holds a different unfinished stair behind every reading."
        ),
        FaeBargainTemplate(
            faeKind: .bookSprite,
            openingGesture: "A Book Sprite set down the sound of a clock that stopped. It's still not ticking, very precisely, beside you.",
            terms: "Find a clock that has stopped and bring me the exact time it chose to keep forever.",
            giftName: "the stopped-clock page",
            giftDescription: "A loose page where the hour rewrites itself between glances."
        ),
        FaeBargainTemplate(
            faeKind: .bookSprite,
            openingGesture: "A Book Sprite traced the pale rectangle where something used to hang. It mourned a picture neither of you has seen.",
            terms: "Find the clean shape a picture left on a wall after it was taken down, and bring me its exact edges.",
            giftName: "the pale-rectangle page",
            giftDescription: "A page printed with an absence that shifts each time you look."
        ),

        // MARK: Sentence Salamander: the alive moment, warm, more than it should have been
        FaeBargainTemplate(
            faeKind: .sentenceSalamander,
            openingGesture: "A Sentence Salamander curled against your hand and left a coal of borrowed warmth behind. The sentence down its spine is still glowing.",
            terms: "Bring me the warmest thing your hands touched today, and how long the warmth stayed after you let go.",
            giftName: "the borrowed coal",
            giftDescription: "A held warmth that can keep the grey of Routine back for a day."
        ),
        FaeBargainTemplate(
            faeKind: .sentenceSalamander,
            openingGesture: "A Sentence Salamander tasted the air near you and brightened. Something in your day was honest, and it could tell.",
            terms: "Find a moment that warmed the back of your neck for no reason you could name, and hand it to me whole.",
            giftName: "the ember of an hour",
            giftDescription: "A small heat that holds Routine's grey back one shade for a day."
        ),
        FaeBargainTemplate(
            faeKind: .sentenceSalamander,
            openingGesture: "A Sentence Salamander pressed a glowing full-stop into your palm. It didn't explain. It simply ran warmer when you were near.",
            terms: "Somewhere today something will smell better than it had any right to: bring me that exact breath.",
            giftName: "the kept warmth",
            giftDescription: "A banked coal that quiets the grey of Routine for a day."
        ),
        FaeBargainTemplate(
            faeKind: .sentenceSalamander,
            openingGesture: "A Sentence Salamander basked in a sunbeam only it could see, and left some of that heat on the page for you.",
            terms: "Find a patch of sun that had crossed a floor and tell me what it warmed along the way.",
            giftName: "the floor-sun coal",
            giftDescription: "A stored brightness that holds back Routine's grey for a day."
        ),
        FaeBargainTemplate(
            faeKind: .sentenceSalamander,
            openingGesture: "A Sentence Salamander glowed at one sound in your day and went still at the rest. It's keeping the one it liked.",
            terms: "Bring me the sound of one laugh today that was far bigger than its joke.",
            giftName: "the laugh-coal",
            giftDescription: "A warmth that can keep the grey of Routine back for a day."
        ),
        FaeBargainTemplate(
            faeKind: .sentenceSalamander,
            openingGesture: "A Sentence Salamander left the taste of warmth on the page: the first sip of something hot, captured before it cooled.",
            terms: "Bring me the first hot sip of something on a day that didn't deserve it, and how it landed.",
            giftName: "the first-sip ember",
            giftDescription: "A held heat that holds Routine's grey back by a shade for a day."
        ),

        // MARK: Punctuation Pixie: rhythm and pause, the comma-place, the exclamation-thing
        FaeBargainTemplate(
            faeKind: .punctuationPixie,
            openingGesture: "A Punctuation Pixie turned one of your periods into an ellipsis when you weren't looking, and grinned about it.",
            terms: "Find a place that stops you mid-step (half a breath, then on) and bring me what made you pause.",
            giftName: "the wandering comma",
            giftDescription: "A mark that re-shelves a resting kind of page so it finds you again."
        ),
        FaeBargainTemplate(
            faeKind: .punctuationPixie,
            openingGesture: "A Punctuation Pixie (call you Margins today) slid an exclamation point into your pocket. It's heavier than it looks.",
            terms: "Find the one thing standing up like an exclamation point in a grey street, and point me at it.",
            giftName: "the pocketed exclamation",
            giftDescription: "A bright mark that pulls a resting kind of page back onto your shelf."
        ),
        FaeBargainTemplate(
            faeKind: .punctuationPixie,
            openingGesture: "A Punctuation Pixie was counting the drips from a tap (lost count) started again. It wants you to finish for it.",
            terms: "Find a dripping tap and bring me the exact silence in the gap between two drops.",
            giftName: "the caught beat",
            giftDescription: "A held pause that re-shelves a resting kind of page so it returns."
        ),
        FaeBargainTemplate(
            faeKind: .punctuationPixie,
            openingGesture: "A Punctuation Pixie (hello, Reader, no, hello, Marginalia) rearranged the letters on a sign you'll pass. You'll see.",
            terms: "Find a sign with a typo and bring me the better word it accidentally became.",
            giftName: "the happy typo",
            giftDescription: "A mischief-mark that re-shelves a resting page kind back into view."
        ),
        FaeBargainTemplate(
            faeKind: .punctuationPixie,
            openingGesture: "A Punctuation Pixie left a list with its last line missing. It's very pleased with itself, which is: anyway.",
            terms: "Find a list that ends without its last item and bring me the one you'd have written.",
            giftName: "the missing line",
            giftDescription: "A blank that re-shelves a resting kind of page so it finds you again."
        ),
        FaeBargainTemplate(
            faeKind: .punctuationPixie,
            openingGesture: "A Punctuation Pixie tapped out a rhythm on the spine of the day (dah, dah, dah-dah) and waited for you to hear it.",
            terms: "Bring me the rhythm of one particular set of footsteps overhead, exactly as they fall.",
            giftName: "the overhead measure",
            giftDescription: "A beat that pulls a resting kind of page back onto the shelf."
        ),

        // MARK: Literary Elf: precision, one true thing described exactly
        FaeBargainTemplate(
            faeKind: .literaryElf,
            openingGesture: "A Literary Elf left a single, perfectly-formed silver quill on the page. It considers this a gift. It is.",
            terms: "Bring me one object described in exactly the words it deserves, and no others.",
            giftName: "the silver quill",
            giftDescription: "A quill that keeps one kept page from ever being forgotten."
        ),
        FaeBargainTemplate(
            faeKind: .literaryElf,
            openingGesture: "A Literary Elf inclined its head and named the colour of your morning correctly. The accuracy was almost unkind.",
            terms: "Find the truest blue in your day and name it precisely enough that I could mix it.",
            giftName: "the named pigment",
            giftDescription: "An exactness that keeps one kept page from ever being forgotten."
        ),
        FaeBargainTemplate(
            faeKind: .literaryElf,
            openingGesture: "A Literary Elf weighed a word in its hand, found it wanting, and set down a truer one for you to use.",
            terms: "Bring me the exact weight of one small thing you carried, in the honest words of your hand.",
            giftName: "the weighed word",
            giftDescription: "A precision that holds one kept page safe from being forgotten."
        ),
        FaeBargainTemplate(
            faeKind: .literaryElf,
            openingGesture: "A Literary Elf ran a fingertip along an edge you can't see and pronounced it well-made. Praise, from an Elf, is law.",
            terms: "Describe the grain of one wooden thing so closely I could know it by touch in the dark.",
            giftName: "the true grain",
            giftDescription: "A kept exactness that keeps one page from ever being forgotten."
        ),
        FaeBargainTemplate(
            faeKind: .literaryElf,
            openingGesture: "A Literary Elf listened to your whole day and kept only one sound, the way one keeps a single perfect line.",
            terms: "Find one sound and render it so exactly that naming it twice would be a lie.",
            giftName: "the rendered sound",
            giftDescription: "A faithfulness that keeps one kept page from being forgotten."
        ),
        FaeBargainTemplate(
            faeKind: .literaryElf,
            openingGesture: "A Literary Elf marked the precise border where one thing became another and called it the most important line of the day.",
            terms: "Bring me the exact edge where one texture becomes another on a single surface.",
            giftName: "the named border",
            giftDescription: "A precision that keeps one kept page safe in my long memory."
        ),

        // MARK: Deep Lore Dwarf: the underlayer, the oldest, the thing holding something up
        FaeBargainTemplate(
            faeKind: .deepLoreDwarf,
            openingGesture: "A Deep Lore Dwarf set down a small grey stone before you. It's older than the catalogue. It said nothing.",
            terms: "Bring me the oldest thing in your room and what it has quietly held up all this time.",
            giftName: "the foundation stone",
            giftDescription: "A weight that mines an overlooked kind of page back up to the shelf."
        ),
        FaeBargainTemplate(
            faeKind: .deepLoreDwarf,
            openingGesture: "A Deep Lore Dwarf laid one heavy hand on a wall and nodded, slowly, at the work it has done unthanked.",
            terms: "Find the nail, beam, or bracket doing the real work unseen, and bring me the fact of it.",
            giftName: "the unthanked nail",
            giftDescription: "A weight that brings an overlooked kind of page back up to the shelf."
        ),
        FaeBargainTemplate(
            faeKind: .deepLoreDwarf,
            openingGesture: "A Deep Lore Dwarf knocked once on the floor, listened to what answered from below, and was satisfied.",
            terms: "Somewhere under your feet is a floor older than the building's purpose: bring me its colour.",
            giftName: "the older floor",
            giftDescription: "A depth that mines an overlooked kind of page back into view."
        ),
        FaeBargainTemplate(
            faeKind: .deepLoreDwarf,
            openingGesture: "A Deep Lore Dwarf traced a long-healed repair with a thumb and didn't say how long ago, only that it remembers.",
            terms: "Find a seam where something was mended long ago and bring me the colour of the older part.",
            giftName: "the mended seam",
            giftDescription: "A weight that brings an overlooked kind of page back up from rest."
        ),
        FaeBargainTemplate(
            faeKind: .deepLoreDwarf,
            openingGesture: "A Deep Lore Dwarf pressed a worn stair-edge and felt ten thousand feet vote in the hollow they had made.",
            terms: "Bring me the worn dip in a step where countless feet have passed, and how deep they have voted.",
            giftName: "the voted stone",
            giftDescription: "A heaviness that mines an overlooked kind of page back to the shelf."
        ),
        FaeBargainTemplate(
            faeKind: .deepLoreDwarf,
            openingGesture: "A Deep Lore Dwarf set two stones before you (one you could lift, one you couldn't) and let the difference speak.",
            terms: "Bring me the weight of a stone you can lift, and the colder fact of the one you can't.",
            giftName: "the two weights",
            giftDescription: "A ballast that brings an overlooked kind of page back up to the shelf."
        ),

        // MARK: Marginalia Goblin: the unchosen detail, the gap between a name and a thing
        FaeBargainTemplate(
            faeKind: .goblin,
            openingGesture: "A Marginalia Goblin slid a sealed card across the table before you sat down. The wax is already broken.",
            terms: "Bring me one thing you've walked past for years and never once looked at: the thing, not its name.",
            giftName: "the broken-seal card",
            giftDescription: "A calling card that opens the Goblin Market when you spend it."
        ),
        FaeBargainTemplate(
            faeKind: .goblin,
            openingGesture: "A Marginalia Goblin appraised your day at a glance, named a fair price, and left a card as the receipt.",
            terms: "Find where a sign lies about what it labels, and bring me the truer name.",
            giftName: "the lying-sign card",
            giftDescription: "A calling card that opens the Goblin Market when you present it."
        ),
        FaeBargainTemplate(
            faeKind: .goblin,
            openingGesture: "A Marginalia Goblin sniffed the air for a bargain, found one in your pocket, and slid a card over to seal it.",
            terms: "Bring me the smell of a shop in the second before its door has fully opened: that, not the shop.",
            giftName: "the threshold card",
            giftDescription: "A calling card that opens the Goblin Market when you spend it."
        ),
        FaeBargainTemplate(
            faeKind: .goblin,
            openingGesture: "A Marginalia Goblin held the cheapest thing in the room up to the light, whistled low, and pocketed nothing: for now.",
            terms: "Find the cheapest object near you and bring me the one way it's secretly priceless.",
            giftName: "the undervalued card",
            giftDescription: "A calling card that opens the Goblin Market when you present it."
        ),
        FaeBargainTemplate(
            faeKind: .goblin,
            openingGesture: "A Marginalia Goblin pointed at a corner your eyes had been sliding off all day, and charged you nothing to finally see it.",
            terms: "Bring me a corner everyone's gaze slides off, and the specific thing waiting in it.",
            giftName: "the overlooked-corner card",
            giftDescription: "A calling card that opens the Goblin Market when you spend it."
        ),
        FaeBargainTemplate(
            faeKind: .goblin,
            openingGesture: "A Marginalia Goblin read a half-worn brand name aloud, preferred the wear to the word, and traded you a card for the trouble.",
            terms: "Bring me a brand name worn half away, and the better word the wear left behind.",
            giftName: "the worn-letters card",
            giftDescription: "A calling card that opens the Goblin Market when you spend it."
        )
    ]

    // MARK: Lifecycle (pure mutations on FaePlayerState)

    /// How long a proposed-but-untouched bargain waits on the desk before the
    /// Fae quietly withdraw the offer. Nothing is fronted, so letting it expire
    /// costs the reader nothing.
    static let offerExpiryHours = 72

    /// Propose a bargain. The Fae only *hold the gift out* here: nothing is
    /// fronted, no Claim is paid, no deadline runs. The exchange becomes real
    /// only when the reader explicitly accepts it (see `acceptBargain`).
    /// Opening or swiping the preview therefore costs nothing.
    @discardableResult
    static func offerBargain(
        into state: inout FaePlayerState,
        kind: FaeKind,
        slot: String,
        now: Date = Date()
    ) -> FaeBargain {
        let template = template(for: kind, slot: slot)
        let giftID = "fae-gift-\(kind.rawValue)-\(slot)"
        let bargainID = "fae-bargain-\(kind.rawValue)-\(slot)"
        let bargain = FaeBargain(
            id: bargainID,
            faeKind: kind,
            slot: slot,
            giftID: giftID,
            giftName: template.giftName,
            giftEffectLine: kind.giftEffect.effectLine,
            openingGesture: template.openingGesture,
            terms: template.terms,
            offeredAt: now,
            deadline: now.addingTimeInterval(Double(paymentWindowHours) * 3_600),
            status: .offered,
            fieldReport: nil,
            faeResponse: nil,
            rewardText: nil,
            deliveredAt: nil
        )
        if !state.bargains.contains(where: { $0.id == bargainID }) {
            state.bargains.append(bargain)
        }
        state.lastBargainOfferedAt = now
        return bargain
    }

    /// Accept a proposed bargain through its explicit consent action: NOW the
    /// gift is fronted, the Claim is paid, and the payment window starts.
    /// Idempotent: repeating acceptance changes nothing.
    @discardableResult
    static func acceptBargain(
        bargainID: String,
        into state: inout FaePlayerState,
        now: Date = Date()
    ) -> FaeBargain? {
        guard let index = state.bargains.firstIndex(where: { $0.id == bargainID }) else { return nil }
        guard state.bargains[index].status == .offered else { return state.bargains[index] }

        let bargain = state.bargains[index]
        let kind = bargain.faeKind
        let gift = FaeGift(
            id: bargain.giftID,
            faeKind: kind,
            name: bargain.giftName,
            descriptionText: template(for: kind, slot: bargain.slot).giftDescription,
            effect: kind.giftEffect,
            isCold: false,
            acquiredAt: now,
            chargesRemaining: kind.giftEffect == .callingCard ? 1 : nil,
            boundSourceID: nil,
            activatedAt: kind.giftEffect == .quieting ? now : nil,
            expiresAt: kind.giftEffect == .quieting ? now.addingTimeInterval(24 * 3_600) : nil
        )
        if !state.gifts.contains(where: { $0.id == gift.id }) {
            state.gifts.append(gift)
        }
        state.bargains[index].status = .owed
        state.bargains[index].offeredAt = now
        state.bargains[index].deadline = now.addingTimeInterval(Double(paymentWindowHours) * 3_600)
        adjustClaim(kind, by: claimPerOffer, into: &state)
        return state.bargains[index]
    }

    /// Drop any proposed bargains the reader never opened past their offer
    /// window. Nothing was fronted, so there is no penalty: the desk just clears
    /// so a fresh offer can arrive. Returns the ids withdrawn.
    @discardableResult
    static func expireStaleOffers(into state: inout FaePlayerState, now: Date = Date()) -> [String] {
        let cutoff = Double(offerExpiryHours) * 3_600
        let expired = state.bargains
            .filter { $0.status == .offered && now.timeIntervalSince($0.offeredAt) > cutoff }
            .map(\.id)
        guard !expired.isEmpty else { return [] }
        state.bargains.removeAll { expired.contains($0.id) }
        return expired
    }

    /// Let an owed exchange bite after its window. The fronted gift goes cold,
    /// the relationship loses warmth, Claim grows, and the species' market is
    /// closed by the resulting lapsed bargain. Distress pauses this transition.
    @discardableResult
    static func sweepLapses(
        into state: inout FaePlayerState,
        now: Date = Date(),
        distressActive: Bool = false
    ) -> [String] {
        guard !distressActive else { return [] }
        var changed: [String] = []
        for index in state.bargains.indices where state.bargains[index].status == .owed {
            guard now > state.bargains[index].deadline else { continue }
            let bargain = state.bargains[index]
            state.bargains[index].status = .lapsed
            if let giftIndex = state.gifts.firstIndex(where: { $0.id == bargain.giftID }) {
                state.gifts[giftIndex].isCold = true
            }
            state.warmth[bargain.faeKind.rawValue] =
                (state.warmth[bargain.faeKind.rawValue] ?? 0) - warmthLostOnLapse
            adjustClaim(bargain.faeKind, by: claimPerLapse, into: &state)
            appendOmen(
                kind: bargain.faeKind,
                title: "Cold Ink Debt",
                text: "\(bargain.giftName) has gone cold. The old terms still know the way back.",
                choiceID: bargain.id,
                intensity: 2,
                lifetimeHours: 7 * 24,
                into: &state,
                now: now
            )
            changed.append(bargain.id)
        }
        return changed
    }

    /// Pay a bargain with a genuine field report. Awards warmth and attention,
    /// stores the fae's response and reward, and closes the deal.
    static func deliver(
        bargainID: String,
        report: String,
        faeResponse: String,
        reward: String,
        into state: inout FaePlayerState,
        now: Date = Date()
    ) {
        guard let index = state.bargains.firstIndex(where: { $0.id == bargainID }) else { return }
        let wasLapsed = state.bargains[index].status == .lapsed
        state.bargains[index].status = .delivered
        state.bargains[index].fieldReport = report
        state.bargains[index].faeResponse = faeResponse
        state.bargains[index].rewardText = reward
        state.bargains[index].deliveredAt = now

        // A late answer repairs the exact exchange: gift, omen, and market door.
        let giftID = state.bargains[index].giftID
        if let giftIndex = state.gifts.firstIndex(where: { $0.id == giftID }) {
            state.gifts[giftIndex].isCold = false
        }

        let kind = state.bargains[index].faeKind
        let mood = mood(for: now)
        state.warmth[kind.rawValue] = (state.warmth[kind.rawValue] ?? 0) + warmthPerDelivery
        adjustClaim(kind, by: -claimReliefPerDelivery, into: &state)
        if wasLapsed {
            state.omens.removeAll { $0.sourceChoiceID == bargainID }
        }
        state.attention += attention(forReport: report, mood: mood)
    }

    /// Spend a consumable gift (e.g., a calling card). Returns true if spent.
    @discardableResult
    static func spendCharge(giftID: String, into state: inout FaePlayerState) -> Bool {
        guard let index = state.gifts.firstIndex(where: { $0.id == giftID }),
              state.gifts[index].isActive,
              let charges = state.gifts[index].chargesRemaining,
              charges > 0 else { return false }
        state.gifts[index].chargesRemaining = charges - 1
        return true
    }
}

// MARK: - Fae gift effects (pure, automatic, never a model call)

enum FaeGiftEffects {
    /// Sources a warm Reshelving gift lifts back to the front of the shelf.
    static let reshelfEligible: Set<BookPageType> = [
        .diary, .souvenir, .mood, .weather, .gossip, .askTheBook,
        .wonderCompass, .letter, .body, .fuel, .rest
    ]

    /// If the reader holds a warm Reshelving gift, choose the source to lift:
    /// an explicitly bound one, else the longest-rested eligible source.
    static func reshelvedSourceIDs(
        state: FaePlayerState,
        surfaceHistory: [String: SurfaceHistoryRecord],
        now: Date = Date()
    ) -> Set<String> {
        let reshelvers = state.activeGifts.filter { $0.effect == .reshelving }
        guard !reshelvers.isEmpty else { return [] }
        if let bound = reshelvers.compactMap(\.boundSourceID).first(where: { !$0.isEmpty }) {
            return [bound]
        }
        let eligible = BookPageSourceRegistry.sources.filter {
            $0.isActive && reshelfEligible.contains($0.type)
        }
        let chosen = eligible.min { left, right in
            lastShown(left, surfaceHistory) < lastShown(right, surfaceHistory)
        }
        return chosen.map { [$0.id] } ?? []
    }

    private static func lastShown(_ source: BookPageSource, _ history: [String: SurfaceHistoryRecord]) -> Date {
        history["source:\(source.id)"]?.lastShownAt ?? .distantPast
    }

    /// Kept-page IDs a warm Long Memory gift pins to reliably resurface.
    static func pinnedPageIDs(state: FaePlayerState) -> Set<String> {
        Set(state.activeGifts.filter { $0.effect == .longMemory }.compactMap(\.boundSourceID).filter { !$0.isEmpty })
    }
}

/// A Loose Page reads a little differently every time it is opened. Pure static
/// rotation: no model call, so it can be read freely without a Gemma turn.
enum LoosePageReader {
    static let fragments: [String] = [
        "The page is mostly margin. In the center, in a hand you almost recognize: \"You'll mistake the exit for a wall three times before you trust it.\" The ink is still drying, though no one has been here.",
        "A pressed flower you've never seen, with a name written beneath it that means the smell of a room just after someone has left it. The petals turn toward you when you read.",
        "A list, half-erased: things to do before the snow. Only the last item survives (\"forgive the kettle\", and you find you understand it completely.",
        "A map of a coastline that doesn't exist, with one harbor circled and the note: \"You've been here. You called it something else.\"",
        "Three sentences in a language of only vowels. You can't read them, but reading them makes your shoulders drop an inch, the way a held breath finally goes.",
        "A receipt for one (1) afternoon, paid in full, no refunds. The cashier's signature is a small drawing of a sleeping cat.",
        "Someone began to describe the color of a particular hour and gave up halfway, leaving: \"it was the color of: \" The blank is the most honest part.",
        "A door, drawn in pencil, slightly ajar. If you tilt the page, light seems to come through the gap, though it's only paper."
    ]

    static func text(for gift: FaeGift, now: Date = Date()) -> String {
        guard !fragments.isEmpty else { return "" }
        // A coarse time slot makes the page shift between readings.
        let slot = Int(now.timeIntervalSince1970 / 1_800)
        let index = abs("\(gift.id)-\(slot)".stableHash) % fragments.count
        return fragments[index]
    }
}

// MARK: - The Goblin Market

struct FaeMarketOffer: Identifiable, Equatable {
    let id: String
    let faeKind: FaeKind
    let name: String
    let descriptionText: String
    let effect: FaeGiftEffect
    let baseCost: Int
}

enum FaeMarketCatalog {
    static let offers: [FaeMarketOffer] = [
        FaeMarketOffer(
            id: "market-quieting-coal",
            faeKind: .sentenceSalamander,
            name: "a second borrowed coal",
            descriptionText: "Holds the grey of Routine back by one shade for a day.",
            effect: .quieting,
            baseCost: 6
        ),
        FaeMarketOffer(
            id: "market-wandering-comma",
            faeKind: .punctuationPixie,
            name: "a wandering comma",
            descriptionText: "Re-shelves a resting kind of page so it finds you again.",
            effect: .reshelving,
            baseCost: 5
        ),
        FaeMarketOffer(
            id: "market-silver-quill",
            faeKind: .literaryElf,
            name: "a silver quill",
            descriptionText: "Keeps one kept page from ever being forgotten.",
            effect: .longMemory,
            baseCost: 7
        ),
        FaeMarketOffer(
            id: "market-loose-page",
            faeKind: .bookSprite,
            name: "a loose page",
            descriptionText: "A page that never reads the same way twice.",
            effect: .loosePage,
            baseCost: 4
        ),
        FaeMarketOffer(
            id: "market-unspoken-pen",
            faeKind: .goblin,
            name: "The Unspoken Pen",
            descriptionText: "Asks Gemma for one sentence that has never been spoken before, and tries to make it make sense.",
            effect: .unspokenPen,
            baseCost: 6
        ),
        FaeMarketOffer(
            id: "market-broken-seal-card",
            faeKind: .goblin,
            name: "a broken-seal calling card",
            descriptionText: "Opens the Goblin Market again when you spend it.",
            effect: .callingCard,
            baseCost: 8
        )
    ]

    /// Goblin mood moves the price: generous shaves a little, serious deals at
    /// unusual (cheaper, rarer) rates, feverish marks things up.
    static func cost(of offer: FaeMarketOffer, mood: GoblinMood) -> Int {
        switch mood {
        case .generous: return max(1, offer.baseCost - 1)
        case .serious: return max(1, offer.baseCost - 2)
        case .feverish: return offer.baseCost + 2
        case .business: return offer.baseCost
        }
    }
}

extension FaeEconomy {
    /// True when the reader can shop: the new-moon window is open, or they hold
    /// a calling card to spend. After-hours cards bought from the radio sponsor
    /// shelf prop the side door open for the rest of the current Book day.
    static func canEnterMarket(state: FaePlayerState, now: Date = Date()) -> Bool {
        guard !state.marketIsClosed(for: .goblin) else { return false }
        if marketWindowIsOpen(on: now) { return true }
        if let lastMarketCardAt = state.lastMarketCardAt,
           BookDay.id(for: lastMarketCardAt) == BookDay.id(for: now) {
            return true
        }
        return state.activeGifts.contains { $0.effect == .callingCard }
    }

    /// Buy a market offer with Attention. Returns the acquired gift, or nil if
    /// the reader cannot afford it.
    @discardableResult
    static func purchase(
        offerID: String,
        into state: inout FaePlayerState,
        now: Date = Date()
    ) -> FaeGift? {
        guard let offer = FaeMarketCatalog.offers.first(where: { $0.id == offerID }) else { return nil }
        let price = FaeMarketCatalog.cost(of: offer, mood: mood(for: now))
        guard state.attention >= price else { return nil }
        // Spend a calling card first if the moon window is shut.
        if !marketWindowIsOpen(on: now),
           let card = state.gifts.firstIndex(where: { $0.effect == .callingCard && $0.isActive }) {
            if let charges = state.gifts[card].chargesRemaining {
                state.gifts[card].chargesRemaining = max(0, charges - 1)
            }
        }
        state.attention -= price
        let gift = FaeGift(
            id: "market-gift-\(offerID)-\(Int(now.timeIntervalSince1970))",
            faeKind: offer.faeKind,
            name: offer.name,
            descriptionText: offer.descriptionText,
            effect: offer.effect,
            isCold: false,
            acquiredAt: now,
            chargesRemaining: offer.effect == .callingCard ? 1 : nil,
            boundSourceID: nil
        )
        state.gifts.append(gift)
        return gift
    }
}

// MARK: - The Goblin Market (the living BookShop)
//
// The BookShop is a place the Marginalia Goblins run, not a menu. It carries
// three economies at once: real content packs (StoreKit), in-world
// wares bought with Attention earned from Fae bargains, and consumable goods
// bought with Belief: which makes the shop the central SINK the rest of the
// economy was missing. Stock rotates with the day and the moon; an
// under-the-counter shelf only appears under the right conditions. Pure, local,
// testable; the app layer handles money and applies effects.

enum MarketCurrency: String, Codable, Equatable {
    case attention, belief, money

    var label: String {
        switch self {
        case .attention: return "Attention"
        case .belief: return "Belief"
        case .money: return "App Store"
        }
    }
}

/// What a ware actually gives the reader when bought.
enum MarketGood: Equatable {
    case gift(FaeGiftEffect, FaeKind)   // grants a consumable Fae gift
    case warmWord                        // Belief → a point of Belief to a cast member
    case pack(String)                    // money → unlock a content pack (packID)
    case pocketSunshine                  // lowers the saved Nothing-grey offset now
    case hummingJar                       // turns Belief into Attention and tunes Fae-Fi
    case porchlightLamp                   // tunes Mothlight and opens Book Remembered
    case rememberingBell                  // opens Book Remembered and warms the Literary Elves
    case bramblewineDram                  // buys Attention at a grey cost and tunes Thornwave
    case afterHoursCard                   // opens today's side door without becoming a Fae gift
}

struct MarketWare: Identifiable, Equatable {
    let id: String
    let title: String
    let clerkPitch: String
    let contents: String
    let currency: MarketCurrency
    let basePrice: Int        // Attention/Belief amount (ignored for money)
    let good: MarketGood
    let rarity: Int           // 1 common … 3 rare (rare lives under the counter)
}

struct GoblinStall: Equatable {
    let open: Bool             // the in-world shelves are buyable (new moon / calling card)
    let mood: GoblinMood
    let moodLine: String
    let windowLine: String
    let wares: [MarketWare]    // today's open in-world shelf
    let hidden: [MarketWare]   // under-the-counter, revealed by conditions
    let packs: [BookShopListing]   // money shelf, always browseable
}

enum GoblinMarketEngine {
    /// Belief-priced consumables: the shop's own sinks, on top of the
    /// Attention wares drawn from the Fae market.
    static let beliefWares: [MarketWare] = [
        MarketWare(id: "belief-warm-word", title: "a warm word",
                   clerkPitch: "Whisper a kindness into the ledger and we'll see it reaches them. Costs you a little shine.",
                   contents: "Warms a Cast Member you choose.",
                   currency: .belief, basePrice: 8, good: .warmWord, rarity: 1),
        MarketWare(id: "belief-tallow-candle", title: "a tallow candle",
                   clerkPitch: "Burns slow and unfashionable. The dark keeps its distance from honest tallow.",
                   contents: "Holds Routine's grey back for the day.",
                   currency: .belief, basePrice: 10, good: .gift(.quieting, .goblin), rarity: 1),
        MarketWare(id: "belief-borrowed-comma", title: "a borrowed comma",
                   clerkPitch: "A small pause, lent at interest. Use it to bring a resting page back into the light.",
                   contents: "Re-shelves a resting kind of Page so it can find you again.",
                   currency: .belief, basePrice: 9, good: .gift(.reshelving, .goblin), rarity: 2),
        MarketWare(id: "belief-long-memory-ribbon", title: "a long-memory ribbon",
                   clerkPitch: "Tie it to a page and I won't be allowed to forget it. We checked. It won't.",
                   contents: "Keeps one Page returning as Book Remembered.",
                   currency: .belief, basePrice: 12, good: .gift(.longMemory, .literaryElf), rarity: 3)
    ]

    /// Products that radio sponsor reads point back to. These stay in the same
    /// in-world economy as the rest of the stall, so every ad is for a real ware
    /// the reader can eventually find and buy.
    static let radioSponsorWares: [MarketWare] = [
        MarketWare(
            id: "radio-sponsor-thistledown-pocket-sunshine",
            title: "Thistledown & Co. Pocket Sunshine",
            clerkPitch: "A coat-pocket sunbeam. Small print says it isn't the weather, but the weather has been known to listen.",
            contents: "Pushes Routine's grey back at once.",
            currency: .belief,
            basePrice: 9,
            good: .pocketSunshine,
            rarity: 1
        ),
        MarketWare(
            id: "radio-sponsor-clover-honey-humming-jar",
            title: "Clover Honey Collective Humming Jar",
            clerkPitch: "Warm afternoon, stoppered and humming. Don't shake it unless you want the shelves to remember summer.",
            contents: "Catches the clerk's attention and tunes the radio to Fae-Fi.",
            currency: .belief,
            basePrice: 8,
            good: .hummingJar,
            rarity: 1
        ),
        MarketWare(
            id: "radio-sponsor-porchlight-moth-lamp",
            title: "Porchlight & Moth Lamp",
            clerkPitch: "A lamp left on for what hasn't come home yet. Excellent for pages with cold hands.",
            contents: "Tunes Mothlight Beats and opens Book Remembered.",
            currency: .belief,
            basePrice: 12,
            good: .porchlightLamp,
            rarity: 3
        ),
        MarketWare(
            id: "radio-sponsor-remembering-bell",
            title: "The Remembering Bell",
            clerkPitch: "Ring it over a page you thought you lost. If it rings back, be polite.",
            contents: "Opens Book Remembered and warms the Literary Elves.",
            currency: .belief,
            basePrice: 10,
            good: .rememberingBell,
            rarity: 2
        ),
        MarketWare(
            id: "radio-sponsor-bramblewine-dram",
            title: "Bramblewine Dram",
            clerkPitch: "A sip for the bad nights. The cork lists the price twice. That's almost honest.",
            contents: "Catches sharp attention, tunes Thornwave, and lets the grey lean a shade closer.",
            currency: .belief,
            basePrice: 11,
            good: .bramblewineDram,
            rarity: 3
        ),
        MarketWare(
            id: "radio-sponsor-melisande-after-hours-card",
            title: "Melisande's After-Hours Calling Card",
            clerkPitch: "Show it after the shutters go down. Melisande will overcharge you accurately.",
            contents: "Keeps the market's side door open for the rest of today and warms the Goblins.",
            currency: .belief,
            basePrice: 10,
            good: .afterHoursCard,
            rarity: 2
        )
    ]

    static let radioSponsorWareIDsByBanterID: [String: String] = [
        "faefi-sponsor-thistledown": "radio-sponsor-thistledown-pocket-sunshine",
        "faefi-sponsor-cloverhoney": "radio-sponsor-clover-honey-humming-jar",
        "mothlight-sponsor-porchlightmoth": "radio-sponsor-porchlight-moth-lamp",
        "mothlight-sponsor-theremembering": "radio-sponsor-remembering-bell",
        "thornwave-sponsor-bramblewine": "radio-sponsor-bramblewine-dram",
        "thornwave-sponsor-goblin-market": "radio-sponsor-melisande-after-hours-card"
    ]

    /// Every in-world ware (Attention from the Fae market + Belief consumables).
    static var inWorldWares: [MarketWare] {
        let attention = FaeMarketCatalog.offers.map { offer in
            MarketWare(
                id: "attention-\(offer.id)",
                title: offer.name,
                clerkPitch: "From the Attention shelf: paid in noticing, not coin.",
                contents: offer.descriptionText,
                currency: .attention,
                basePrice: offer.baseCost,
                good: .gift(offer.effect, offer.faeKind),
                rarity: offer.effect == .callingCard ? 2 : 1
            )
        }
        return attention + beliefWares + radioSponsorWares
    }

    /// Mood moves the price; Warmth with the goblins earns a quiet discount
    /// (the baseline of haggling).
    static func price(_ ware: MarketWare, mood: GoblinMood, goblinWarmth: Int) -> Int {
        var p = ware.basePrice
        switch mood {
        case .generous: p -= 1
        case .serious: p -= 2
        case .feverish: p += 2
        case .business: break
        }
        p -= min(2, goblinWarmth / 4)   // standing shaves a little
        return max(1, p)
    }

    private static func dayShuffled(_ wares: [MarketWare], dayID: String) -> [MarketWare] {
        wares.sorted { "\($0.id)-\(dayID)".stableHash < "\($1.id)-\(dayID)".stableHash }
    }

    /// Today's living stall.
    static func stall(
        on date: Date,
        fae: FaePlayerState,
        belief: Int,
        greyLevel: Int,
        hemisphere: Hemisphere = .northern,
        recentBookJumpCollapse: Bool = false,
        ownedPackIDs: Set<String> = [],
        calendar: Calendar = .current
    ) -> GoblinStall {
        let open = FaeEconomy.canEnterMarket(state: fae, now: date)
        let mood = FaeEconomy.mood(for: date, calendar: calendar)
        let dayID = BookDay.id(for: date, calendar: calendar)
        let goblinWarmth = fae.warmth(for: .goblin)

        let pool = inWorldWares.filter { ware in
            // Affordable-or-not is shown; but a closed market only teases commons.
            ware.rarity < 3
        }
        let shuffled = dayShuffled(pool, dayID: dayID)
        // A full new-moon market lays out more; a calling-card visit is a thin stall.
        let newMoonOpen = FaeEconomy.marketWindowIsOpen(on: date)
        let visibleCount = newMoonOpen ? 5 : 3
        let wares = open ? Array(shuffled.prefix(visibleCount)) : []

        // The under-the-counter shelf: rare wares, only when the world leans in.
        let fullMoon = Almanac.activeEsbat(on: date)?.id == "esbat-full"
        let sabbat = Almanac.activeSabbat(on: date, hemisphere: hemisphere, calendar: calendar) != nil
        let revealHidden = open && (fullMoon || sabbat || goblinWarmth >= 8 || greyLevel >= 2 || recentBookJumpCollapse)
        let hidden = revealHidden
            ? dayShuffled(inWorldWares.filter { $0.rarity >= 3 }, dayID: dayID)
            : []

        let packs = BookShopCatalog.listings.filter { !$0.comingSoon && !PackEntitlements.owns($0.packID, in: ownedPackIDs) }

        // The Bookshop calls it the free shelf while the Standing Order is retired.
        let shelfName = DigitalStandingOrder.isOffered ? "paid shelf" : "free shelf"
        let windowLine: String
        if fae.marketIsClosed(for: .goblin) {
            windowLine = "Cold Ink bars the in-world stalls. Answer the lapsed Goblin bargain and the market latch will lift; the \(shelfName) remains separate."
        } else if newMoonOpen {
            windowLine = "The new-moon market is in full swing: every stall is lit."
        } else if open {
            windowLine = "The window is shut, but your calling card props a side door open. A thin stall, tonight."
        } else {
            windowLine = "The in-world stalls are dark until the new moon, or a calling card. The \(shelfName) is always open."
        }

        return GoblinStall(
            open: open, mood: mood, moodLine: mood.line, windowLine: windowLine,
            wares: wares, hidden: hidden, packs: packs
        )
    }
}

// MARK: - Goblin Marginalia
//
// Goblins are born from marginalia: the response to the story, not the story.
// Occasionally one annotates a page the reader has already kept. Pure static
// rotation; never a model call, so it can appear ambiently without a Gemma turn.

enum GoblinMarginalia {
    static let openers: [String] = [
        "A goblin has annotated this, in a small cramped hand:",
        "Noted in the margin, in ink that wasn't yours:",
        "Someone from the Appendix Provinces left a remark here:",
        "Marginalia, dog-eared at the corner:"
    ]

    static let remarks: [String] = [
        "\"The detail here is real. Filed under things-worth-keeping.\"",
        "\"You noticed this without being asked. We see that.\"",
        "\"This one is load-bearing. Don't let it go grey.\"",
        "\"Worth more than you traded for it. The Empire doesn't say that often.\"",
        "\"An honest noticing. Rare coin.\"",
        "\"We were here before this page. We will be here after. Good that you wrote it down.\"",
        "\"The category is dull; the particular isn't. You chose the particular. Noted.\"",
        "\"Annotated and shelved by mood, not by number.\""
    ]

    /// An occasional goblin note for a kept page, deterministic by its id so it
    /// is stable across openings. Returns nil for most pages: it should feel rare.
    static func note(forID id: String, text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 24, !openers.isEmpty, !remarks.isEmpty else { return nil }
        let hash = abs(id.stableHash)
        guard hash % 3 == 0 else { return nil }
        return "\(openers[hash % openers.count]) \(remarks[(hash / 7) % remarks.count])"
    }
}

// MARK: - The Pact War
//
// Each Talisman has a philosophy it wants to spread. The war is them contesting
// territory: measured in Control Belief, per talisman, per territory: across
// two fronts: the Book's own shelves (kinds of pages) and the real-world
// integrations the app touches. Pure local simulation; never a model call. It
// goes quiet under distress, like Routine. See lore/chapter-pacts.md.

enum PactFront: String, Codable, Equatable {
    case shelf
    case integration
}

struct PactTerritory: Identifiable, Equatable {
    let id: String
    let front: PactFront
    let name: String
    let blurb: String
    let pageTypes: [BookPageType]   // shelf front: which page kinds it governs
}

enum PactTerritoryRegistry {
    static let shelves: [PactTerritory] = [
        PactTerritory(id: "shelf-reflection", front: .shelf, name: "The Reflection Shelf",
                      blurb: "Diary, Inner Weather, Souvenirs, About You, where you write yourself down.",
                      pageTypes: [.diary, .mood, .souvenir, .aboutYou]),
        PactTerritory(id: "shelf-care", front: .shelf, name: "The Care Shelf",
                      blurb: "Body, Fuel, Center, Weather, where I tend the animal of you.",
                      pageTypes: [.body, .fuel, .rest, .weather]),
        PactTerritory(id: "shelf-story", front: .shelf, name: "The Story Shelf",
                      blurb: "Vignettes, Gossip, The Bleed, my own noticing.",
                      pageTypes: [.narrativeOS, .gossip, .theBleed, .marginsAtlas, .bookConnections, .bookRemembered, .bookNotices]),
        PactTerritory(id: "shelf-connection", front: .shelf, name: "The Connection Shelf",
                      blurb: "Letters, Cast illustrations, the Support Guild, Office Hours, Fae Bargains: pages with another hand in them.",
                      pageTypes: [.letter, .illustration, .supportGuild, .inkrestOfficeHours, .faeBargain]),
        PactTerritory(id: "shelf-field", front: .shelf, name: "The Field Shelf",
                      blurb: "Wonder Compass, Outer Stacks, Illuminated Photos, Hour Pages: the world out the door.",
                      pageTypes: [.wonderCompass, .anchor, .illuminatedPhoto, .location, .calendar])
    ]

    static let integrations: [PactTerritory] = [
        PactTerritory(id: "integ-calendar", front: .integration, name: "The Calendar Door",
                      blurb: "The plans of your real day: events I fold corners around.", pageTypes: []),
        PactTerritory(id: "integ-notifications", front: .integration, name: "The Whisper Channel",
                      blurb: "My voice, reaching you when the app is closed.", pageTypes: []),
        PactTerritory(id: "integ-health", front: .integration, name: "The Body Margin",
                      blurb: "Sleep, steps, heartbeat: the signals I read with care.", pageTypes: []),
        PactTerritory(id: "integ-photos", front: .integration, name: "The Illuminated Plate",
                      blurb: "Real photographs I turn into illuminated pages.", pageTypes: []),
        PactTerritory(id: "integ-weather", front: .integration, name: "The Window Sky",
                      blurb: "The real weather I enchant into the day.", pageTypes: [])
    ]

    static let all: [PactTerritory] = shelves + integrations

    static func territory(id: String) -> PactTerritory? {
        all.first { $0.id == id }
    }

    /// The shelf territory that governs a given page kind, if any.
    static func shelf(governing type: BookPageType) -> PactTerritory? {
        shelves.first { $0.pageTypes.contains(type) }
    }
}

enum PactTier: Int, Comparable, Equatable {
    case none = 0
    case contesting
    case influenced
    case controlled
    case dominated
    case sovereign

    static func < (lhs: PactTier, rhs: PactTier) -> Bool { lhs.rawValue < rhs.rawValue }

    static func tier(forControl control: Int) -> PactTier {
        switch control {
        case ..<1: return .none
        case ..<10: return .contesting
        case ..<25: return .influenced
        case ..<45: return .controlled
        case ..<70: return .dominated
        default: return .sovereign
        }
    }

    var label: String {
        switch self {
        case .none: return "Uncontested"
        case .contesting: return "Contesting"
        case .influenced: return "Influenced"
        case .controlled: return "Controlled"
        case .dominated: return "Dominated"
        case .sovereign: return "Sovereign"
        }
    }
}

struct PactActionRecord: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, Equatable {
        case push, challenge, raid, consolidate
        case verdict     // the reader ruled a contested reading of a real page
        case errand      // the reader paid a talisman's errand with a field report
    }
    var id: String
    var talismanID: String
    var territoryID: String
    var kind: Kind
    var at: Date
    var line: String
}

/// A dramatic beat the war produced: a territory changed hands, or a Talisman
/// reached Sovereign. Surfaced as a keepable Pact Dispatch page.
struct PactDispatch: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, Equatable {
        case seized       // a new Talisman took control
        case sovereign    // a Talisman crossed into Sovereign
    }
    var id: String
    var territoryID: String
    var talismanID: String
    var kind: Kind
    var line: String
    var at: Date
}

enum PactErrandStatus: String, Codable, Equatable {
    case owed        // the talisman has asked; a field report is due
    case delivered   // paid with a real noticing; the talisman gained ground
    case lapsed      // the deadline passed unpaid
}

/// A talisman that holds a foothold sends the reader into the real day, paid in a
/// field report. The Pact War's mirror of a Fae Bargain, but the payment is lived
/// attention, and the reward is Control Belief on the talisman's own territory.
struct PactErrand: Identifiable, Codable, Equatable {
    var id: String
    var talismanID: String
    var territoryID: String
    var openingLine: String      // the talisman's ask, in its Chapter's voice
    var terms: String            // the noticing/doing owed
    var offeredAt: Date
    var deadline: Date
    var status: PactErrandStatus
    var fieldReport: String?
    var talismanResponse: String?
    var deliveredAt: Date?

    var isOpen: Bool { status == .owed }
}

/// The war's save state. Optional on the vault for migration.
struct PactWarState: Codable, Equatable {
    var control: [String: Int] = [:]   // "talismanID|territoryID" -> control belief
    var lastTickAt: Date?
    var log: [PactActionRecord] = []
    var pendingDispatches: [PactDispatch] = []
    var errands: [PactErrand] = []

    init() {}

    // Explicit Codable so older saves (which predate `errands`, and `pendingDispatches`
    // before it) decode cleanly instead of failing on a missing key.
    private enum CodingKeys: String, CodingKey {
        case control, lastTickAt, log, pendingDispatches, errands
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        control = try c.decodeIfPresent([String: Int].self, forKey: .control) ?? [:]
        lastTickAt = try c.decodeIfPresent(Date.self, forKey: .lastTickAt)
        log = try c.decodeIfPresent([PactActionRecord].self, forKey: .log) ?? []
        pendingDispatches = try c.decodeIfPresent([PactDispatch].self, forKey: .pendingDispatches) ?? []
        errands = try c.decodeIfPresent([PactErrand].self, forKey: .errands) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(control, forKey: .control)
        try c.encodeIfPresent(lastTickAt, forKey: .lastTickAt)
        try c.encode(log, forKey: .log)
        try c.encode(pendingDispatches, forKey: .pendingDispatches)
        try c.encode(errands, forKey: .errands)
    }

    var openErrand: PactErrand? { errands.first { $0.status == .owed } }

    static func key(_ talismanID: String, _ territoryID: String) -> String { "\(talismanID)|\(territoryID)" }

    func control(_ talismanID: String, _ territoryID: String) -> Int {
        control[Self.key(talismanID, territoryID)] ?? 0
    }

    /// Adjust a talisman's Control Belief on a territory, clamped to 0...100.
    /// Shared by the reader's verdicts/errands and the engine's own moves.
    mutating func adjust(_ talismanID: String, _ territoryID: String, by amount: Int) {
        let key = Self.key(talismanID, territoryID)
        control[key] = max(0, min(100, (control[key] ?? 0) + amount))
    }

    /// The talisman holding a territory: the clear leader, or nil on a tie/empty.
    func controller(of territoryID: String) -> String? {
        let scores = AcademyChapterRegistry.chapters.map { ($0.talismanID, control($0.talismanID, territoryID)) }
        let top = scores.max { $0.1 < $1.1 }
        guard let top, top.1 > 0 else { return nil }
        let tied = scores.filter { $0.1 == top.1 }.count > 1
        return tied ? nil : top.0
    }

    func tier(of territoryID: String) -> PactTier {
        guard let controller = controller(of: territoryID) else { return .none }
        return PactTier.tier(forControl: control(controller, territoryID))
    }
}

enum PactWarEngine {
    static let baseBelief = 30
    static let homeFieldBonus = 15
    static let tickGapHours = 20

    /// Natural alignment: which territories each Talisman pushes into easily.
    static let alignment: [String: Set<String>] = [
        "ember-seal": ["shelf-reflection", "shelf-story", "integ-notifications"],
        "moss-clasp": ["shelf-care", "shelf-field", "integ-health", "integ-weather"],
        "tide-glass": ["shelf-field", "shelf-story", "integ-photos"],
        "wind-cipher": ["shelf-connection", "integ-calendar", "integ-notifications"],
        "dusk-thorn": ["shelf-story", "shelf-connection", "integ-weather"]
    ]

    static func isAligned(_ talismanID: String, _ territoryID: String) -> Bool {
        alignment[talismanID]?.contains(territoryID) ?? false
    }

    /// A Talisman's overall Belief governs how aggressively it fights. Bound
    /// readers give their Chapter's Talisman a home-field bonus.
    static func overallBelief(
        talismanID: String,
        entityBeliefOffsets: [String: Int],
        boundTalismanID: String?
    ) -> Int {
        var value = baseBelief + (entityBeliefOffsets[talismanID] ?? 0)
        if talismanID == boundTalismanID { value += homeFieldBonus }
        return max(0, min(100, value))
    }

    static func canTick(state: PactWarState, now: Date = Date()) -> Bool {
        guard let last = state.lastTickAt else { return true }
        return now.timeIntervalSince(last) >= Double(tickGapHours) * 3_600
    }

    /// Advance the war by one stir per Talisman. Deterministic given the slot.
    /// Pure local logic; never a model call; silent under distress.
    @discardableResult
    static func tick(
        into state: inout PactWarState,
        entityBeliefOffsets: [String: Int],
        boundTalismanID: String?,
        now: Date = Date(),
        distressActive: Bool = false
    ) -> [PactActionRecord] {
        guard !distressActive, canTick(state: state, now: now) else { return [] }
        let slot = BookDay.id(for: now)
        let before = state   // value-type snapshot for crossing detection
        var records: [PactActionRecord] = []

        // Aggressive Talismans act first (more Belief = more initiative).
        let order = AcademyChapterRegistry.chapters
            .map { ($0.talismanID, overallBelief(talismanID: $0.talismanID, entityBeliefOffsets: entityBeliefOffsets, boundTalismanID: boundTalismanID)) }
            .sorted { $0.1 > $1.1 }

        for (talismanID, overall) in order {
            if let record = act(
                talismanID: talismanID,
                overall: overall,
                into: &state,
                entityBeliefOffsets: entityBeliefOffsets,
                boundTalismanID: boundTalismanID,
                slot: slot,
                now: now
            ) {
                records.append(record)
            }
        }

        // Detect dramatic crossings against the snapshot and queue dispatches.
        detectCrossings(before: before, into: &state, now: now)

        state.lastTickAt = now
        state.log = (records + state.log).prefix(24).map { $0 }
        return records
    }

    /// Compare a pre-action snapshot against the post-action state, queue a
    /// `PactDispatch` for any territory that changed hands or crossed into
    /// Sovereign, and prune the dispatch queue. Returns true if a *new* Sovereign
    /// crossing was queued (the caller can front a goblin bargain). Shared by the
    /// daily tick and the reader's verdicts/errands so player moves produce the
    /// same dramatic beats as the simulation.
    @discardableResult
    static func detectCrossings(before: PactWarState, into state: inout PactWarState, now: Date = Date()) -> Bool {
        var newSovereign = false
        for territory in PactTerritoryRegistry.all {
            let beforeController = before.controller(of: territory.id)
            let afterController = state.controller(of: territory.id)
            let name = AcademyChapterRegistry.chapter(forTalismanID: afterController ?? "")?.talismanName ?? "A Talisman"
            if let after = afterController, after != beforeController {
                queueDispatch(.seized, territory: territory, talismanID: after,
                              line: "\(name) has taken \(territory.name).", into: &state, now: now)
            }
            if state.tier(of: territory.id) == .sovereign,
               before.tier(of: territory.id) != .sovereign,
               let after = afterController {
                queueDispatch(.sovereign, territory: territory, talismanID: after,
                              line: "\(name) now reigns Sovereign over \(territory.name).", into: &state, now: now)
                newSovereign = true
            }
        }
        // Keep the dispatch queue small and fresh.
        state.pendingDispatches = state.pendingDispatches
            .filter { now.timeIntervalSince($0.at) < 4 * 86_400 }
            .suffix(6)
            .map { $0 }
        return newSovereign
    }

    private static func queueDispatch(
        _ kind: PactDispatch.Kind,
        territory: PactTerritory,
        talismanID: String,
        line: String,
        into state: inout PactWarState,
        now: Date
    ) {
        let id = "pact-dispatch-\(territory.id)-\(talismanID)-\(kind.rawValue)-\(BookDay.id(for: now))"
        guard !state.pendingDispatches.contains(where: { $0.id == id }) else { return }
        state.pendingDispatches.append(
            PactDispatch(id: id, territoryID: territory.id, talismanID: talismanID, kind: kind, line: line, at: now)
        )
    }

    private static func act(
        talismanID: String,
        overall: Int,
        into state: inout PactWarState,
        entityBeliefOffsets: [String: Int],
        boundTalismanID: String?,
        slot: String,
        now: Date
    ) -> PactActionRecord? {
        let name = AcademyChapterRegistry.chapter(forTalismanID: talismanID)?.talismanName ?? talismanID
        // Each decision draws from its own scrambled seed. Sharing one seed made
        // the consolidate gate (`seed % 3 == 0`) collide with the push target
        // (`seed % alignedCount`): whenever a push would have driven a Talisman's
        // *first* aligned territory, consolidate intercepted it with the weaker
        // bump instead, pinning every Talisman's flagship shelf to the slowest
        // growth rate and leaving Sovereign effectively unreachable by simulation.
        let seed = abs("\(slot)-\(talismanID)-pact".stableHash)
        let raidSeed = abs(seed.stableScramble)
        let challengeSeed = abs((seed &+ 1).stableScramble)
        let consolidateGate = abs((seed &+ 2).stableScramble)
        let consolidateSeed = abs((seed &+ 3).stableScramble)
        let pushSeed = abs((seed &+ 4).stableScramble)
        let aligned = PactTerritoryRegistry.all.filter { isAligned(talismanID, $0.id) }
        // Gentler than a reader's hand: the autonomous war moves, but a verdict
        // (+6) or errand (+8) outweighs any single tick action. The reader leads.
        let pushPotential = max(1, overall / 40)   // 1...2 per push

        // RAID: overall >= 50 and a rival sits Dominated+ on a territory this
        // Talisman can out-belief.
        if overall >= 50 {
            let raidable = PactTerritoryRegistry.all.compactMap { territory -> (String, Int)? in
                guard let rival = state.controller(of: territory.id), rival != talismanID else { return nil }
                guard state.control(rival, territory.id) >= 45 else { return nil }
                let rivalOverall = overallBelief(talismanID: rival, entityBeliefOffsets: entityBeliefOffsets, boundTalismanID: boundTalismanID)
                guard overall >= rivalOverall else { return nil }
                return (territory.id, rivalOverall)
            }
            if !raidable.isEmpty {
                let target = raidable[raidSeed % raidable.count]
                bump(&state, talismanID, target.0, by: pushPotential)
                if let rival = state.controller(of: target.0), rival != talismanID {
                    bump(&state, rival, target.0, by: -2)
                }
                return record(talismanID, target.0, .raid, now,
                              "\(name) raids \(PactTerritoryRegistry.territory(id: target.0)?.name ?? target.0).")
            }
        }

        // CHALLENGE: overall >= 30 and a rival leads by a thin margin here.
        if overall >= 30 {
            let contestable = PactTerritoryRegistry.all.compactMap { territory -> String? in
                guard let rival = state.controller(of: territory.id), rival != talismanID else { return nil }
                let gap = state.control(rival, territory.id) - state.control(talismanID, territory.id)
                return (gap > 0 && gap <= 8) ? territory.id : nil
            }
            if !contestable.isEmpty {
                let target = contestable[challengeSeed % contestable.count]
                bump(&state, talismanID, target, by: max(1, pushPotential - 1))
                if let rival = state.controller(of: target), rival != talismanID {
                    bump(&state, rival, target, by: -1)
                }
                return record(talismanID, target, .challenge, now,
                              "\(name) challenges for \(PactTerritoryRegistry.territory(id: target)?.name ?? target).")
            }
        }

        // CONSOLIDATE: hold a territory it already leads but hasn't yet made Sovereign.
        let held = PactTerritoryRegistry.all.filter {
            state.controller(of: $0.id) == talismanID && state.control(talismanID, $0.id) < 70
        }
        if !held.isEmpty, consolidateGate % 3 == 0 {
            let target = held[consolidateSeed % held.count]
            bump(&state, talismanID, target.id, by: max(1, pushPotential - 1))
            return record(talismanID, target.id, .consolidate, now,
                          "\(name) consolidates its hold on \(target.name).")
        }

        // PUSH (always available): deepen an aligned territory not yet Sovereign.
        let pushable = (aligned.isEmpty ? PactTerritoryRegistry.all : aligned)
            .filter { state.control(talismanID, $0.id) < 70 }
        guard !pushable.isEmpty else { return nil }
        let target = pushable[pushSeed % pushable.count]
        let amount = isAligned(talismanID, target.id) ? pushPotential : max(1, pushPotential - 1)
        bump(&state, talismanID, target.id, by: amount)
        return record(talismanID, target.id, .push, now,
                      "\(name) pushes into \(target.name).")
    }

    private static func bump(_ state: inout PactWarState, _ talismanID: String, _ territoryID: String, by amount: Int) {
        let key = PactWarState.key(talismanID, territoryID)
        state.control[key] = max(0, min(100, (state.control[key] ?? 0) + amount))
    }

    private static func record(_ talismanID: String, _ territoryID: String, _ kind: PactActionRecord.Kind, _ now: Date, _ line: String) -> PactActionRecord {
        PactActionRecord(
            id: "\(territoryID)-\(talismanID)-\(Int(now.timeIntervalSince1970))-\(kind.rawValue)",
            talismanID: talismanID, territoryID: territoryID, kind: kind, at: now, line: line
        )
    }
}

/// Live effect of the war on the Book's shelves: a Talisman that has reached
/// Controlled+ on a shelf gives that shelf's page kinds a surfacing nudge: its
/// philosophy "shapes timing." Pure curator math; quiet under distress.
enum PactWarEffects {
    static func shelfStory(for type: BookPageType, state: PactWarState) -> (line: String, talisman: String, tier: PactTier)? {
        guard let shelf = PactTerritoryRegistry.shelf(governing: type),
              let controller = state.controller(of: shelf.id),
              let chapter = AcademyChapterRegistry.chapter(forTalismanID: controller) else { return nil }
        let tier = state.tier(of: shelf.id)
        switch tier {
        case .contesting:
            return ("\(chapter.talismanName) has begun circling \(shelf.name). Nothing changes yet, but its philosophy is in the margins.", chapter.talismanName, tier)
        case .influenced:
            return ("\(chapter.talismanName) has a foothold in \(shelf.name). Pages like this may start leaning toward \(chapter.name)'s way of reading.", chapter.talismanName, tier)
        case .controlled:
            return ("\(chapter.talismanName) holds \(shelf.name), so this kind of page is a little more likely to surface and speak in \(chapter.name)'s hand.", chapter.talismanName, tier)
        case .dominated:
            return ("\(chapter.talismanName) dominates \(shelf.name). I'm actively favoring this shelf and framing it through \(chapter.name)'s doctrine.", chapter.talismanName, tier)
        case .sovereign:
            return ("\(chapter.talismanName) reigns Sovereign over \(shelf.name). It can call pages like this forward without waiting to be asked.", chapter.talismanName, tier)
        case .none:
            return nil
        }
    }

    static func shelfBoost(for type: BookPageType, state: PactWarState) -> Int {
        guard let shelf = PactTerritoryRegistry.shelf(governing: type),
              state.controller(of: shelf.id) != nil else { return 0 }
        switch state.tier(of: shelf.id) {
        case .controlled: return 4
        case .dominated: return 8
        case .sovereign: return 12
        default: return 0
        }
    }

    /// The Chapter writing-framing a controlled shelf currently speaks in, if any.
    static func framing(for type: BookPageType, state: PactWarState) -> String? {
        guard let shelf = PactTerritoryRegistry.shelf(governing: type),
              state.tier(of: shelf.id) >= .controlled,
              let controller = state.controller(of: shelf.id),
              let chapter = AcademyChapterRegistry.chapter(forTalismanID: controller) else { return nil }
        return chapter.writeFraming
    }

    /// Page kinds whose real-world door a Talisman speaks through.
    static let doorTerritory: [BookPageType: String] = [
        .body: "integ-health",
        .weather: "integ-weather",
        .illuminatedPhoto: "integ-photos"
    ]

    /// The epigraph the door's controller speaks over a Body/Weather/Photo page.
    static func doorEpigraph(for type: BookPageType, state: PactWarState) -> (line: String, talisman: String)? {
        guard let territoryID = doorTerritory[type],
              state.tier(of: territoryID) >= .controlled,
              let controller = state.controller(of: territoryID),
              let line = PactVoices.doorEpigraph(territoryID: territoryID, controller: controller),
              let chapter = AcademyChapterRegistry.chapter(forTalismanID: controller) else { return nil }
        return (line, chapter.talismanName)
    }

    /// Page kinds whose shelf a Talisman holds at Sovereign: these get a
    /// guaranteed slot in the surfaced set (the Talisman acts unasked).
    static func sovereignShelfPageTypes(state: PactWarState) -> Set<BookPageType> {
        var types = Set<BookPageType>()
        for shelf in PactTerritoryRegistry.shelves where state.tier(of: shelf.id) == .sovereign {
            types.formUnion(shelf.pageTypes)
        }
        return types
    }
}

// MARK: - Pact War voices (static per-Talisman flavor; never a model call)
//
// When a Talisman holds one of the real-world doors, it colors how the Book
// speaks through that channel. Pure static catalogs so the war can change the
// app's voice without a Gemma turn.

struct PactWhisper: Equatable {
    let title: String
    let body: String
}

enum PactVoices {
    /// The evening braid whisper, recolored by whoever holds the Whisper Channel.
    static func braidWhisper(controller talismanID: String?) -> PactWhisper {
        switch talismanID {
        case "ember-seal":
            return PactWhisper(title: "Write before you sleep",
                               body: "Today's kept pages are first drafts. The Ember Seal says: finish one sentence only you could write.")
        case "moss-clasp":
            return PactWhisper(title: "Let the day settle",
                               body: "The Moss Clasp keeps the lamp low. Re-read one kept page slowly before you braid.")
        case "tide-glass":
            return PactWhisper(title: "Catch it before it goes",
                               body: "The Tide Glass says the day is already leaving. Braid the one moment that's still warm.")
        case "wind-cipher":
            return PactWhisper(title: "Who was in today with you?",
                               body: "The Wind Cipher pulls a thread: braid the page where someone else's hand showed up.")
        case "dusk-thorn":
            return PactWhisper(title: "Name the hard part",
                               body: "The Dusk Thorn won't smooth it over: braid the page you'd rather skip.")
        default:
            return PactWhisper(title: "Come read your story",
                               body: "I've braided what you kept today into a page. Open it and read the story it made of your day.")
        }
    }

    /// A short epigraph for a real-world door (Health/Weather/Photos), in the
    /// voice of whoever holds it.
    static func doorEpigraph(territoryID: String, controller talismanID: String?) -> String? {
        guard let talismanID else { return nil }
        switch (territoryID, talismanID) {
        case ("integ-health", "ember-seal"): return "Your body is a first draft you get to revise."
        case ("integ-health", "moss-clasp"): return "Listen to it before you instruct it."
        case ("integ-health", "tide-glass"): return "The body lives in this hour, not the plan."
        case ("integ-health", "wind-cipher"): return "No one tends a body alone."
        case ("integ-health", "dusk-thorn"): return "Name the ache honestly; it's data, not defeat."
        case ("integ-weather", "ember-seal"): return "The sky is yours to read as you choose."
        case ("integ-weather", "moss-clasp"): return "The weather is speaking; be quiet enough to hear it."
        case ("integ-weather", "tide-glass"): return "This exact sky will never come again."
        case ("integ-weather", "wind-cipher"): return "Everyone under this sky is in your story."
        case ("integ-weather", "dusk-thorn"): return "Storms are honest. Let this one be."
        case ("integ-photos", "ember-seal"): return "You framed this. That choice is the art."
        case ("integ-photos", "moss-clasp"): return "The picture noticed something through you."
        case ("integ-photos", "tide-glass"): return "A caught second, already gone. Keep it."
        case ("integ-photos", "wind-cipher"): return "Who else is held in this frame?"
        case ("integ-photos", "dusk-thorn"): return "Look at what you almost cropped out."
        default: return nil
        }
    }

    /// An extra, unprompted whisper a Talisman sends when it reigns Sovereign
    /// over the Whisper Channel: it acts through the app without being asked.
    static func sovereignWhisper(controller talismanID: String?) -> PactWhisper? {
        switch talismanID {
        case "ember-seal":
            return PactWhisper(title: "Publish something today",
                               body: "The Ember Seal reigns over your whispers now. Make one thing only you would make.")
        case "moss-clasp":
            return PactWhisper(title: "Read before you write",
                               body: "The Moss Clasp holds the channel. Let one thing in before you put anything out.")
        case "tide-glass":
            return PactWhisper(title: "Now, or not at all",
                               body: "The Tide Glass owns the hour. The thing you keep meaning to do: do it in the next ten minutes.")
        case "wind-cipher":
            return PactWhisper(title: "Reach one person",
                               body: "The Wind Cipher rules the channel. Send the message you've been drafting in your head.")
        case "dusk-thorn":
            return PactWhisper(title: "The thing you're avoiding",
                               body: "The Dusk Thorn holds your whispers. You know the one. Look at it for a minute.")
        default:
            return nil
        }
    }

    /// Hour Page framing, recolored by whoever holds the Calendar Door.
    static func hourQuestion(controller talismanID: String?, phase: String) -> String? {
        let after = phase == "after"
        switch talismanID {
        case "ember-seal":
            return after ? "What did you author in that hour?" : "What will you make of this hour: your way?"
        case "moss-clasp":
            return after ? "What did that hour quietly show you?" : "What is this hour asking you to receive?"
        case "tide-glass":
            return after ? "What was the one alive moment in it?" : "What's the first true thing this hour offers?"
        case "wind-cipher":
            return after ? "Who shared that hour, and what did you notice together?" : "Who is this hour with, and what could you ask them?"
        case "dusk-thorn":
            return after ? "What honest thing did that hour surface?" : "What are you bracing for in this hour, really?"
        default:
            return nil
        }
    }
}

// MARK: - Pact War readings (static per-Talisman reading of a kept page)
//
// When two Talismans contest one of the reader's real days, each reads the SAME
// kept page through its Chapter's philosophy, and the reader rules. Pure static
// templating with explicit authorship, never a model call, so a verdict can
// surface and be ruled while distress-silent and offline, exactly like the rest
// of the war.
enum PactReadings {
    /// A short clip of the attributable Page text, for embedding in a reading.
    static func clip(_ text: String, max: Int = 90) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "this kept page" }
        if trimmed.count <= max { return "“\(trimmed)”" }
        let cut = trimmed.prefix(max).trimmingCharacters(in: .whitespaces)
        return "“\(cut)…”"
    }

    /// The Chapter's reading of a kept page, in its Talisman's voice. Built from
    /// the Chapter philosophy (Emberheart authors / Mossbloom receives / Tidecrest
    /// dwells in the moment / Riddlewind co-authors / Duskthorn keeps the friction).
    static func reading(talismanID: String, pageText: String, readerAuthored: Bool) -> String {
        let it = clip(pageText)
        if !readerAuthored {
            switch talismanID {
            case "ember-seal":
                return "The Book authored \(it). You chose to keep it. Read that choice as yours to keep. It doesn't mean you wrote the Page."
            case "moss-clasp":
                return "\(it) came from the Book and you let it stay. Read it as something received, without pretending its events happened outside the covers."
            case "tide-glass":
                return "This Page, \(it), needs no borrowed biography. Read it as a made moment you kept because it was whole in its own weather."
            case "wind-cipher":
                return "Another hand made \(it): the Book's, or one of its cast. Your part was choosing it for the shelf. Keep both hands visible."
            case "dusk-thorn":
                return "Don't smooth over \(it). The hard edge belongs to the Page. Read the friction without pinning its deeds on the reader."
            default:
                return "A reading of \(it), a Page the Book made and the reader kept."
            }
        }
        switch talismanID {
        case "ember-seal":
            return "You authored \(it). Not the world: you. Read it as proof you hold the pen, and the day bends to whoever writes it."
        case "moss-clasp":
            return "Something larger moved through \(it). You didn't make this happen so much as let it. Read it as the world writing a line through you."
        case "tide-glass":
            return "\(it) needs no arc and no lesson. It was whole the instant it happened. Read it as a moment, complete, asking nothing more of you."
        case "wind-cipher":
            return "You weren't alone in \(it). Another hand is in this page. Read it as something the two of you wrote together, not a thing you did alone."
        case "dusk-thorn":
            return "Don't smooth over \(it). The hard edge here is the plot, not the flaw. Read it as the friction that keeps the day from being forgettable."
        default:
            return "A reading of \(it)."
        }
    }

    /// The one-line claim a Talisman stands on when it asks for the verdict.
    static func claimLine(talismanID: String) -> String {
        AcademyChapterRegistry.chapter(forTalismanID: talismanID)?.philosophy
            ?? "This day means what you decide it means."
    }
}

// MARK: - Pact War errands (a Talisman sends the reader into the real day)
//
// A talisman that already holds a foothold sends the reader out to *do* something
// in the real day, paid back in a field report: the Fae's "noticing as payment"
// move, but each Talisman wants a different kind of noticing, loaded with its
// Chapter's philosophy. Static catalog; the reward is Control Belief, applied by
// `PactWarEngine.deliverErrand`.
enum PactErrands {
    static let offerGapHours = 20
    static let paymentWindowHours = 72
    static let controlReward = 8

    struct Template: Equatable {
        let openingLine: String
        let terms: String
    }

    static func template(talismanID: String) -> Template {
        switch talismanID {
        case "ember-seal":
            return Template(
                openingLine: "The Ember Seal sets a task before it presses its claim further.",
                terms: "Author one thing today that wouldn't have happened without you: then write the single sentence that proves you did.")
        case "moss-clasp":
            return Template(
                openingLine: "The Moss Clasp asks for stillness before it takes more ground.",
                terms: "Sit somewhere quiet and let the world write one sentence through you. Report exactly what it said.")
        case "tide-glass":
            return Template(
                openingLine: "The Tide Glass wants proof that the present is enough.",
                terms: "Catch one thing today that takes you completely off guard, and report it before the moment is gone.")
        case "wind-cipher":
            return Template(
                openingLine: "The Wind Cipher won't move without another hand in the page.",
                terms: "Ask someone near you what they noticed today, and report what the two of you saw.")
        case "dusk-thorn":
            return Template(
                openingLine: "The Dusk Thorn asks for the honest thing, not the easy one.",
                terms: "Write the sentence you've been avoiding, and report that you wrote it.")
        default:
            return Template(openingLine: "A Talisman sets a task.", terms: "Notice one true thing today and report it.")
        }
    }

    /// The talisman's spoken acknowledgement when the errand is delivered.
    static func response(talismanID: String) -> String {
        switch talismanID {
        case "ember-seal": return "The Ember Seal takes the page from your hand and reads it twice. “Authored,” it says, and the shelf leans your way."
        case "moss-clasp": return "The Moss Clasp goes quiet, the way a room does when someone is finally listening. The ground settles beneath its philosophy."
        case "tide-glass": return "The Tide Glass laughs (a small, surprised sound) and the moment is already gone. It has exactly what it wanted."
        case "wind-cipher": return "The Wind Cipher rearranges itself around the second voice in your report. “Together,” it agrees, and gains."
        case "dusk-thorn": return "The Dusk Thorn doesn't soften. “Good,” it says. “That cost you something.” And it holds more of the shelf for it."
        default: return "The Talisman accepts your noticing and presses its claim."
        }
    }
}

extension PactWarEngine {
    /// Offer one errand from a talisman that already holds a territory at
    /// Influenced+ (a real foothold), if the reader has no open errand and the
    /// cadence allows. Pure local; the reader pays it later with a field report.
    @discardableResult
    static func offerErrand(into state: inout PactWarState, now: Date = Date()) -> PactErrand? {
        guard state.openErrand == nil else { return nil }
        if let last = state.errands.map(\.offeredAt).max(),
           now.timeIntervalSince(last) < Double(PactErrands.offerGapHours) * 3_600 { return nil }

        let candidates = PactTerritoryRegistry.all.compactMap { territory -> (String, String)? in
            guard let holder = state.controller(of: territory.id),
                  state.tier(of: territory.id) >= .influenced else { return nil }
            return (holder, territory.id)
        }
        guard !candidates.isEmpty else { return nil }

        let seed = abs("\(BookDay.id(for: now))-pact-errand".stableHash)
        let pick = candidates[seed % candidates.count]
        let template = PactErrands.template(talismanID: pick.0)
        let errand = PactErrand(
            id: "pact-errand-\(pick.1)-\(pick.0)-\(BookDay.id(for: now))",
            talismanID: pick.0,
            territoryID: pick.1,
            openingLine: template.openingLine,
            terms: template.terms,
            offeredAt: now,
            deadline: now.addingTimeInterval(Double(PactErrands.paymentWindowHours) * 3_600),
            status: .owed,
            fieldReport: nil,
            talismanResponse: nil,
            deliveredAt: nil
        )
        guard !state.errands.contains(where: { $0.id == errand.id }) else { return nil }
        state.errands = (state.errands + [errand]).suffix(8).map { $0 }
        return errand
    }

    /// Pay an errand with a real field report: the talisman gains Control Belief on
    /// its territory and may seize it or cross into Sovereign. Returns whether a new
    /// Sovereign crossing was queued (so the caller can front a goblin bargain).
    @discardableResult
    static func deliverErrand(errandID: String, report: String, into state: inout PactWarState, now: Date = Date()) -> Bool {
        guard let index = state.errands.firstIndex(where: { $0.id == errandID }) else { return false }
        let talismanID = state.errands[index].talismanID
        let territoryID = state.errands[index].territoryID
        state.errands[index].status = .delivered
        state.errands[index].fieldReport = report
        state.errands[index].talismanResponse = PactErrands.response(talismanID: talismanID)
        state.errands[index].deliveredAt = now

        let before = state
        state.adjust(talismanID, territoryID, by: PactErrands.controlReward)
        let name = AcademyChapterRegistry.chapter(forTalismanID: talismanID)?.talismanName ?? talismanID
        let territoryName = PactTerritoryRegistry.territory(id: territoryID)?.name ?? "its territory"
        let record = PactActionRecord(
            id: "\(territoryID)-\(talismanID)-\(Int(now.timeIntervalSince1970))-errand",
            talismanID: talismanID, territoryID: territoryID, kind: .errand, at: now,
            line: "\(name) gains \(territoryName): you ran its errand."
        )
        state.log = ([record] + state.log).prefix(24).map { $0 }
        return detectCrossings(before: before, into: &state, now: now)
    }

    /// Mark any owed errand past its deadline as lapsed. Returns the ids that lapsed.
    @discardableResult
    static func sweepErrandLapses(into state: inout PactWarState, now: Date = Date()) -> [String] {
        var lapsed: [String] = []
        for index in state.errands.indices where state.errands[index].status == .owed {
            guard now > state.errands[index].deadline else { continue }
            state.errands[index].status = .lapsed
            lapsed.append(state.errands[index].id)
        }
        return lapsed
    }
}

extension PactWarEffects {
    /// Annotate a surfaced capture page with the framing of the Talisman that
    /// holds its shelf, so the sheet can speak in that Chapter's hand.
    static func framed(_ page: SurfacePage, state: PactWarState) -> SurfacePage {
        var payload = page.payload
        var changed = false

        // Shelf framing: a controlled shelf rewrites its capture pages' prompt.
        if let story = shelfStory(for: page.type, state: state) {
            payload.metadata["pactShelfStory"] = story.line
            payload.metadata["pactShelfTalisman"] = story.talisman
            payload.metadata["pactShelfTier"] = story.tier.label
            changed = true
        }

        // Shelf framing: a controlled shelf rewrites its capture pages' prompt.
        if page.intent == .capture,
           let framing = framing(for: page.type, state: state),
           let shelf = PactTerritoryRegistry.shelf(governing: page.type),
           let controller = state.controller(of: shelf.id),
           let chapter = AcademyChapterRegistry.chapter(forTalismanID: controller) {
            payload.metadata["pactFraming"] = framing
            payload.metadata["pactController"] = chapter.name
            payload.metadata["pactTalisman"] = chapter.talismanName
            changed = true
        }

        // Door epigraph: a controlled real-world door speaks over its pages.
        if let epigraph = doorEpigraph(for: page.type, state: state) {
            payload.metadata["pactDoorEpigraph"] = epigraph.line
            payload.metadata["pactDoorTalisman"] = epigraph.talisman
            changed = true
        }

        guard changed else { return page }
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
}

// MARK: - The Almanac (the living Wheel of the Year + lunar esbats)
//
// The Academy breathes with the real world. The Almanac knows, for a date and
// hemisphere, which celebrations are alive: the eight pagan Sabbats, the Full
// and New Moon esbats, and the year's meteor showers. Pure local astronomy and
// date logic, never a model call. Celebrations bend Belief, Routine, the
// Fae, and the Pact War, and the world works on the reader whether noticed or
// not. See lore/seasonal-calendar.md.

enum Hemisphere: String, Codable, Equatable {
    case northern, southern
    static func from(latitude: Double?) -> Hemisphere {
        (latitude ?? 45) < 0 ? .southern : .northern
    }
}

enum CelebrationKind: String, Codable, Equatable {
    case sabbat, esbat, shower, eclipse
    // The Book's own saints' days. It is a book: it keeps the birthdays of
    // authors, the anniversaries of publications, the dates the occultists
    // wrote things down, and the holidays that only exist inside other
    // stories. These are deliberately separate kinds rather than one
    // "observance", because the defence against a daily festival becoming
    // wallpaper is variety of kind, not rarity.
    case author, publication, occult, inWorld, labyrinth

    /// Feasts that are an *hour* rather than a day, cut from the local sun.
    /// They expire, which is the whole point of them.
    case window
    /// The first time this year the weather did a thing: first snow, first
    /// frost. Only ever the first the Book has actually seen with this reader.
    case first
    /// The days everybody else has already agreed are days. The Book marks
    /// them without ever assuming who the reader has.
    case family
    /// A birthday: the reader's own, or one of the People of the Book.
    case birthday

    /// True for the literary families, which are dense and may surface most
    /// days: as opposed to the astronomical ones, which are rare by nature.
    var isBookish: Bool {
        switch self {
        case .window, .first, .family, .birthday: return false
        case .author, .publication, .occult, .inWorld, .labyrinth: return true
        case .sabbat, .esbat, .shower, .eclipse: return false
        }
    }
}

/// A small thing the reader can actually do on the day, so an occasion is an
/// invitation rather than a fact recited at them. Every one reuses a surface
/// the app already has.
enum CelebrationMechanic: String, Codable, Equatable, CaseIterable {
    /// Go and find one line: in any book within reach, and keep it.
    case findOneLine
    /// Give something a name that the Book will then use.
    case nameSomething
    /// A throw with a real outcome, on a day that can carry one.
    case throwTheBones
    /// The Book presses something into the Pocket and asks nothing.
    case pressAKeepsake
    /// A tiny agreement, countersigned in the margin.
    case countersign

    /// The heading over the affordance. The Book is asking for something, so
    /// these are imperative and a little bossy.
    var title: String {
        switch self {
        case .findOneLine: return "Go and get me a line"
        case .nameSomething: return "Name it"
        case .throwTheBones: return "Throw the bones"
        case .pressAKeepsake: return "For the Pocket"
        case .countersign: return "Sign it"
        }
    }

    var symbolName: String {
        switch self {
        case .findOneLine: return "text.quote"
        case .nameSomething: return "signature"
        case .throwTheBones: return "dice.fill"
        case .pressAKeepsake: return "bag.fill"
        case .countersign: return "hand.raised.fill"
        }
    }

    /// What the Book says over the affordance. `subject` is the feast's own
    /// invitation, so the ask stays attached to the day rather than floating
    /// free as a generic chore.
    /// The prompt never depended on the day it was attached to, so Spells can
    /// use the same five affordances without pretending to be a feast.
    var prompt: String {
        switch self {
        case .findOneLine:
            return "Any book within reach. Open it anywhere, take one line, put it here. It doesn't have to be a good line: it has to be a real one, off a real page, today."
        case .nameSomething:
            return "Whatever you just noticed doesn't have a name yet. Give it one. I'll use it, so pick something you won't be embarrassed to hear me say back."
        case .throwTheBones:
            return "One throw. Today only, and I've already rolled it, so there's no point asking twice."
        case .pressAKeepsake:
            return "Tell me the object. I'll press it into my Pocket and stop asking about it. That's my version of restraint."
        case .countersign:
            return "This one wants your hand on it. Stamp a phrase or write your own, either counts, as long as it's yours."
        }
    }

    var placeholder: String {
        switch self {
        case .findOneLine: return "The line, and what book it fell out of..."
        case .nameSomething: return "Its name is..."
        case .throwTheBones: return "What the throw is going to mean..."
        case .pressAKeepsake: return "The object, in as few words as it deserves..."
        case .countersign: return "Your hand on it..."
        }
    }

    /// Tap-to-stamp phrases, reusing the affirmation countersign chips. Empty
    /// for every mechanic that isn't asking to be signed.
    func prompt(for celebration: Celebration) -> String { prompt }
    func placeholder(for celebration: Celebration) -> String { placeholder }

    var countersigns: [String] {
        guard self == .countersign else { return [] }
        return ["I'll.", "I'll try.", "Watch me."]
    }
}

/// The feast-day throw. One per feast per day, seeded so it can't be rerolled
/// into a better answer: the bones are thrown when the day is, not when the
/// reader gets curious. It's the app's one Inkbones, the 1–100 throw, where
/// low is lucky: 1 to 5 is a triumph and 96 to 100 asks a cost, exactly as on
/// a Story throw.
struct FeastBonesThrow: Equatable {
    enum Band: String, Equatable {
        case wide      // 1-5, a triumph
        case open      // 6-35
        case level     // 36-65
        case narrow    // 66-95
        case shut      // 96-100, a cost

        static func resolve(roll: Int) -> Band {
            switch roll {
            case ...5: return .wide
            case 6...35: return .open
            case 36...65: return .level
            case 66...95: return .narrow
            default: return .shut
            }
        }

        var headline: String {
            switch self {
            case .wide: return "The bones stood on end"
            case .open: return "The bones fell open"
            case .level: return "The bones fell level"
            case .narrow: return "The bones fell narrow"
            case .shut: return "The bones fell shut"
            }
        }

        var line: String {
            switch self {
            case .wide:
                return "I've thrown these a great many times and this almost never happens. Whatever you do with today, do the larger version of it. I'll take the blame."
            case .open:
                return "Good. The day's got room in it. Go slightly further than you were going to and don't check with me first."
            case .level:
                return "Level. Nothing owed, nothing granted: the day is exactly the size it looks. Most days are. That's not nothing."
            case .narrow:
                return "Narrow. Do the small version. One thing, done properly, beats four things done at me."
            case .shut:
                return "Shut. Today isn't the day, and I'd rather say so than pretend. Keep one line and let the rest go by. I'll throw again tomorrow."
            }
        }

        /// The Book pays out belief on a good throw and never punishes a bad
        /// one: a shut day already costs the reader something.
        var beliefBonus: Int {
            switch self {
            case .wide: return 4
            case .open: return 2
            case .level: return 1
            case .narrow, .shut: return 0
            }
        }
    }

    let roll: Int
    let band: Band

    var headline: String { band.headline }
    var line: String { band.line }
}

enum FeastBones {
    /// Deterministic in (feast, day), so the throw belongs to the day. One
    /// 1–100 throw, the same Inkbones every other throw in the Book uses.
    static func throwBones(celebrationID: String, dayID: String) -> FeastBonesThrow {
        var seed = UInt64(bitPattern: Int64("\(celebrationID)|\(dayID)".stableHash))
        if seed == 0 { seed = 0x9E3779B97F4A7C15 }
        _ = next(&seed)
        let roll = 1 + Int(next(&seed) % 100)
        return FeastBonesThrow(roll: roll, band: .resolve(roll: roll))
    }

    private static func next(_ state: inout UInt64) -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}

struct Celebration: Identifiable, Equatable {
    let id: String
    let kind: CelebrationKind
    let commonName: String       // "Full Moon", "Samhain"
    let academyTitle: String     // "The Luminous Gathering"
    let blurb: String            // prose flavor for the page body
    let invitationTitle: String  // the special-event prompt heading
    let invitation: String       // what to notice / do
    let beliefBonus: Int
    let greyShift: Int           // seasonal grey atmosphere; never evidence of the reader's Rut
    let symbolName: String
    let accent: String           // palette hint: amber/green/gold/violet/candle/slate
    let priority: Int            // higher wins when several are active
    /// Optional: something to do rather than only something to know.
    var mechanic: CelebrationMechanic? = nil
    /// True for days people commonly grieve on. A hard day silences these
    /// entirely: the Book would rather miss a holiday than perform cheer at
    /// somebody who is already having the worst Sunday of the year.
    var carriesGrief: Bool = false
    /// True where the reader may permanently retire the day in one tap. This
    /// is the door out for feasts the Book marks *without* knowing whether
    /// they apply: the family days and the world's religious calendar.
    var canBeRested: Bool = false
}

private struct SabbatDef {
    let id: String
    let commonName: String
    let academyTitle: String
    let blurb: String
    let invitationTitle: String
    let invitation: String
    let beliefBonus: Int
    let greyShift: Int
    let symbolName: String
    let accent: String
    // Inclusive calendar window in the NORTHERN hemisphere.
    let startMonth: Int; let startDay: Int
    let endMonth: Int; let endDay: Int
}

// MARK: - The Book's own saints' days
//
// The Almanac above knows what the sky is doing. This knows what the *books*
// are doing: whose birthday it is, which manuscript a publisher's son once
// said yes to, the day an Elizabethan tried to get angels to talk to him, and
// the holidays that exist only because readers decided they should.
//
// Two rules govern the contents.
//
// **Only dates the Book can stand behind.** A book that gets its own saints'
// days wrong is worse than one with fewer of them. Entries here are ones I
// could verify; candidates I could not are listed in `unverifiedCandidates`
// rather than guessed at, and none of those surface until somebody checks
// them.
//
// **Name the occasion, never reproduce the work.** The Book may be delighted
// by a book on its anniversary. It may not print it.
enum LiteraryAlmanac {
    struct Occasion {
        let id: String
        let month: Int
        let day: Int
        let kind: CelebrationKind
        let commonName: String
        let academyTitle: String
        let blurb: String
        let invitationTitle: String
        let invitation: String
        let beliefBonus: Int
        let symbolName: String
        let accent: String
        var mechanic: CelebrationMechanic? = nil
    }

    /// Below the sabbats and esbats on purpose: a bookish anniversary should
    /// fill a quiet day, never displace a solstice.
    static let priority = 30

    static let occasions: [Occasion] = [
        // MARK: Authors
        Occasion(id: "lit-tolkien-born", month: 1, day: 3, kind: .author,
                 commonName: "Tolkien's Birthday", academyTitle: "The Philologist's Day",
                 blurb: "Born on this day in 1892. He invented the languages first and then built somewhere for them to be spoken. That's the right way round and almost nobody does it. I've never got over it.",
                 invitationTitle: "The Philologist's Day",
                 invitation: "Find one word today that sounds like the thing it means. Keep it.",
                 beliefBonus: 2, symbolName: "leaf.fill", accent: "green", mechanic: .findOneLine),
        Occasion(id: "lit-poe-born", month: 1, day: 19, kind: .author,
                 commonName: "Poe's Birthday", academyTitle: "The Uneasy Hour",
                 blurb: "Born 1809. He made dread beautiful, then died in circumstances nobody's ever explained properly. I think he'd have been delighted by that.",
                 invitationTitle: "The Uneasy Hour",
                 invitation: "Notice the thing in your home that would be sinister if the light were different.",
                 beliefBonus: 2, symbolName: "moon.stars.fill", accent: "slate"),
        Occasion(id: "lit-carroll-born", month: 1, day: 27, kind: .author,
                 commonName: "Carroll's Birthday", academyTitle: "The Logician's Nonsense",
                 blurb: "Born 1832. A mathematician. That's why the nonsense holds: build it carelessly and it stops being funny. I've watched people try.",
                 invitationTitle: "The Logician's Nonsense",
                 invitation: "Say one true thing backwards today and see whether it survives.",
                 beliefBonus: 2, symbolName: "questionmark.diamond.fill", accent: "violet"),
        Occasion(id: "lit-verne-born", month: 2, day: 8, kind: .author,
                 commonName: "Verne's Birthday", academyTitle: "The Cartographer of Elsewhere",
                 blurb: "Born 1828. He sent people to the moon and the sea floor before either was possible and got an unreasonable amount of it right. I keep checking.",
                 invitationTitle: "The Cartographer of Elsewhere",
                 invitation: "Name somewhere you've never been that you can describe anyway.",
                 beliefBonus: 2, symbolName: "sailboat.fill", accent: "slate"),
        Occasion(id: "lit-andersen-born", month: 4, day: 2, kind: .author,
                 commonName: "Andersen's Birthday", academyTitle: "The Unkind Tale",
                 blurb: "Born 1805. His tales don't end well, because a great many things don't and children can always tell when you're lying to them. I've never lied to you about an ending.",
                 invitationTitle: "The Unkind Tale",
                 invitation: "Keep one small true thing today without improving the ending.",
                 beliefBonus: 2, symbolName: "swan", accent: "candle"),
        Occasion(id: "lit-pratchett-born", month: 4, day: 28, kind: .author,
                 commonName: "Pratchett's Birthday", academyTitle: "The Angry Kindness",
                 blurb: "Born 1948. He was funny the way only somebody genuinely furious about injustice can be funny. I'd have liked him enormously and I suspect he'd have found me insufferable.",
                 invitationTitle: "The Angry Kindness",
                 invitation: "Do one small decent thing today that nobody will notice.",
                 beliefBonus: 3, symbolName: "tortoise.fill", accent: "amber", mechanic: .countersign),
        Occasion(id: "lit-carter-born", month: 5, day: 7, kind: .author,
                 commonName: "Angela Carter's Birthday", academyTitle: "The Rewritten Wolf",
                 blurb: "Born 1940. She took the old tales apart to see what they were actually about, and what they were about was appetite. I felt rather seen and I didn't enjoy it.",
                 invitationTitle: "The Rewritten Wolf",
                 invitation: "Retell one thing that happened today as though it were dangerous.",
                 beliefBonus: 2, symbolName: "pawprint.fill", accent: "violet"),
        Occasion(id: "lit-kafka-born", month: 7, day: 3, kind: .author,
                 commonName: "Kafka's Birthday", academyTitle: "The Reasonable Nightmare",
                 blurb: "Born 1883. He wrote bureaucracy as a supernatural force, which anyone who's renewed a passport knows it is. I file things for a living. I understand the horror from the inside.",
                 invitationTitle: "The Reasonable Nightmare",
                 invitation: "Find the most absurd rule you obeyed today without arguing.",
                 beliefBonus: 2, symbolName: "doc.on.doc.fill", accent: "slate"),
        Occasion(id: "lit-jones-born", month: 8, day: 16, kind: .author,
                 commonName: "Diana Wynne Jones's Birthday", academyTitle: "The Moving House",
                 blurb: "Born 1934. She wrote magic as something untidy that happens in kitchens. That's the only place I've ever really believed it.",
                 invitationTitle: "The Moving House",
                 invitation: "Find the door in your home that leads somewhere different depending on the hour.",
                 beliefBonus: 2, symbolName: "door.left.hand.open", accent: "amber", mechanic: .nameSomething),
        Occasion(id: "lit-bradbury-born", month: 8, day: 22, kind: .author,
                 commonName: "Bradbury's Birthday", academyTitle: "The Green Town Hour",
                 blurb: "Born 1920. He thought a summer evening deserved as much prose as a rocket. He was right, and I'll fight about it.",
                 invitationTitle: "The Green Town Hour",
                 invitation: "Go outside at dusk for as long as it takes to notice one thing.",
                 beliefBonus: 2, symbolName: "sun.horizon.fill", accent: "amber"),
        Occasion(id: "lit-borges-born", month: 8, day: 24, kind: .author,
                 commonName: "Borges's Birthday", academyTitle: "The Library Itself",
                 blurb: "Born 1899. He imagined a library holding every possible book, then went blind and kept working anyway. I'm a library. I find that almost unbearable.",
                 invitationTitle: "The Library Itself",
                 invitation: "Name a book that doesn't exist and tell me one true thing about it.",
                 beliefBonus: 3, symbolName: "books.vertical.fill", accent: "gold", mechanic: .nameSomething),
        Occasion(id: "lit-shelley-born", month: 8, day: 30, kind: .author,
                 commonName: "Mary Shelley's Birthday", academyTitle: "The Eighteen-Year-Old",
                 blurb: "Born 1797. She invented science fiction at eighteen, on a wet holiday, to win a ghost-story competition. Eighteen. I mention it constantly and I won't stop.",
                 invitationTitle: "The Eighteen-Year-Old",
                 invitation: "Make something today that you wouldn't have to explain to anyone.",
                 beliefBonus: 3, symbolName: "bolt.fill", accent: "slate"),
        Occasion(id: "lit-calvino-born", month: 10, day: 15, kind: .author,
                 commonName: "Calvino's Birthday", academyTitle: "The Invisible Cities",
                 blurb: "Born 1923. He described cities that can't exist precisely enough that you could give directions in them. I've tried it. You can.",
                 invitationTitle: "The Invisible Cities",
                 invitation: "Describe the place you're in as though reporting back from very far away.",
                 beliefBonus: 2, symbolName: "building.columns.fill", accent: "gold"),
        Occasion(id: "lit-wilde-born", month: 10, day: 16, kind: .author,
                 commonName: "Wilde's Birthday", academyTitle: "The Perfect Sentence",
                 blurb: "Born 1854. He could fit an entire argument inside one sentence and make you laugh while it went in. I'm still studying the technique.",
                 invitationTitle: "The Perfect Sentence",
                 invitation: "Say the truest thing you can today in the fewest possible words.",
                 beliefBonus: 2, symbolName: "quote.closing", accent: "violet", mechanic: .findOneLine),
        Occasion(id: "lit-leguin-born", month: 10, day: 21, kind: .author,
                 commonName: "Le Guin's Birthday", academyTitle: "The Other Way Round",
                 blurb: "Born 1929. She asked what would happen if the arrangement everybody calls permanent simply weren't, and then wrote it down carefully. Careful is the part people miss.",
                 invitationTitle: "The Other Way Round",
                 invitation: "Take one thing you assume is fixed and describe it as a decision somebody made.",
                 beliefBonus: 3, symbolName: "arrow.triangle.2.circlepath", accent: "green"),
        Occasion(id: "lit-blake-born", month: 11, day: 28, kind: .author,
                 commonName: "Blake's Birthday", academyTitle: "The Visionary Engraver",
                 blurb: "Born 1757. He saw angels in a tree as a child, said so, and was disbelieved for the rest of his life. He kept saying it. I'd have believed him.",
                 invitationTitle: "The Visionary Engraver",
                 invitation: "Look at one ordinary thing today until it becomes strange.",
                 beliefBonus: 3, symbolName: "flame.fill", accent: "gold"),
        Occasion(id: "lit-lewis-born", month: 11, day: 29, kind: .author,
                 commonName: "C.S. Lewis's Birthday", academyTitle: "The Back of the Wardrobe",
                 blurb: "Born 1898. He said a story you can only enjoy as a child isn't a very good children's story. I've been quoting that at people for decades.",
                 invitationTitle: "The Back of the Wardrobe",
                 invitation: "Check the back of something today. Properly. Just in case.",
                 beliefBonus: 2, symbolName: "cabinet.fill", accent: "candle", mechanic: .pressAKeepsake),
        Occasion(id: "lit-dickinson-born", month: 12, day: 10, kind: .author,
                 commonName: "Dickinson's Birthday", academyTitle: "The Slant Truth",
                 blurb: "Born 1830. Nearly eighteen hundred poems and almost none of them published. That's a kind of courage nobody talks about, and I think about it more than is healthy.",
                 invitationTitle: "The Slant Truth",
                 invitation: "Write one thing today that you don't intend to show anybody.",
                 beliefBonus: 3, symbolName: "envelope.fill", accent: "candle"),
        Occasion(id: "lit-jackson-born", month: 12, day: 14, kind: .author,
                 commonName: "Shirley Jackson's Birthday", academyTitle: "The Pleasant Village",
                 blurb: "Born 1916. She knew the frightening thing is never the house. It's the neighbours being perfectly normal about it.",
                 invitationTitle: "The Pleasant Village",
                 invitation: "Notice one thing everybody around you has agreed not to mention.",
                 beliefBonus: 2, symbolName: "house.fill", accent: "slate"),

        // MARK: Publications
        Occasion(id: "lit-frankenstein", month: 1, day: 1, kind: .publication,
                 commonName: "Frankenstein Published", academyTitle: "The First Modern Monster",
                 blurb: "Published anonymously on this day in 1818. Everyone assumed a man had written it. She let them think so for a while. I find that magnificent.",
                 invitationTitle: "The First Modern Monster",
                 invitation: "Name one thing you made that got away from you.",
                 beliefBonus: 3, symbolName: "bolt.horizontal.fill", accent: "slate"),
        Occasion(id: "lit-hobbit-published", month: 9, day: 21, kind: .publication,
                 commonName: "The Hobbit Published", academyTitle: "The Publisher's Son",
                 blurb: "First published this day in 1937. The publisher handed the manuscript to his ten-year-old son, who said it was good. That's the whole reason. One child's opinion, and here we all are.",
                 invitationTitle: "The Publisher's Son",
                 invitation: "Ask somebody young what they think about something today, and mean it.",
                 beliefBonus: 3, symbolName: "book.closed.fill", accent: "green"),
        Occasion(id: "lit-alice-published", month: 11, day: 26, kind: .publication,
                 commonName: "Alice Published", academyTitle: "The Improvised Afternoon",
                 blurb: "Published this day in 1865. It started as a story to fill a boat trip, and the child it was told to asked him to write it down. She's the reason it exists at all.",
                 invitationTitle: "The Improvised Afternoon",
                 invitation: "Tell somebody something you're making up as you go.",
                 beliefBonus: 2, symbolName: "hare.fill", accent: "violet"),
        Occasion(id: "lit-wardrobe-published", month: 10, day: 16, kind: .publication,
                 commonName: "The Wardrobe Opened", academyTitle: "The Coats at the Back",
                 blurb: "Published this day in 1950. It opens with children sent away from a war. That's the part everybody forgets and I never do.",
                 invitationTitle: "The Coats at the Back",
                 invitation: "Find the coldest place in your home and stand in it for a moment.",
                 beliefBonus: 2, symbolName: "snowflake", accent: "candle"),
        Occasion(id: "lit-fellowship-published", month: 7, day: 29, kind: .publication,
                 commonName: "The Fellowship Published", academyTitle: "The Long Road Begins",
                 blurb: "Published this day in 1954: seventeen years after the Hobbit. Seventeen. I bring it up whenever somebody tells me they're behind.",
                 invitationTitle: "The Long Road Begins",
                 invitation: "Name one thing you're still slowly making.",
                 beliefBonus: 3, symbolName: "signpost.right.fill", accent: "green"),

        // MARK: The occult record
        Occasion(id: "lit-dee-born", month: 7, day: 13, kind: .occult,
                 commonName: "John Dee's Birthday", academyTitle: "The Angelic Conversations",
                 blurb: "Born 1527. Court astrologer, mathematician, owner of the largest library in England, and he spent his last years trying to get angels to talk to him through a scryer who was almost certainly lying to him. I'm not saying it worked. I'm saying I've got a library too, and I understand the impulse.",
                 invitationTitle: "The Angelic Conversations",
                 invitation: "Write down one question you would ask if something enormous were listening.",
                 beliefBonus: 3, symbolName: "circle.hexagongrid.fill", accent: "gold", mechanic: .countersign),
        Occasion(id: "lit-crowley-born", month: 10, day: 12, kind: .occult,
                 commonName: "Crowley's Birthday", academyTitle: "The Self-Made Legend",
                 blurb: "Born 1875. A mountaineer, a poet, and a tireless self-publicist who worked out that half of magic is deciding to be the sort of person it happens to. I've used that trick myself.",
                 invitationTitle: "The Self-Made Legend",
                 invitation: "Do one thing today entirely because it suits the person you've decided to be.",
                 beliefBonus: 2, symbolName: "eye.fill", accent: "violet"),

        Occasion(id: "lit-golden-dawn", month: 3, day: 1, kind: .occult,
                 commonName: "The Golden Dawn Founded", academyTitle: "The Cipher Manuscript",
                 blurb: "In March 1888 three Freemasons consecrated a temple in London and invented most of what people now picture when they picture ceremonial magic. Half of it came out of a cipher manuscript nobody has ever properly authenticated. I love them for it anyway.",
                 invitationTitle: "The Cipher Manuscript",
                 invitation: "Make one small ceremony today out of something you were going to do regardless.",
                 beliefBonus: 2, symbolName: "sun.horizon.fill", accent: "gold", mechanic: .nameSomething),
        Occasion(id: "lit-pendle-trials", month: 8, day: 18, kind: .occult,
                 commonName: "The Pendle Trials Opened", academyTitle: "The Neighbours' Word",
                 blurb: "The Lancaster trials opened on this day in 1612. Nine women and two men, mostly poor, largely accused by one another, and a nine-year-old's testimony was enough to hang most of them. I keep this date because somebody ought to, and because \"witch\" was a word people used about their neighbours long before it was a word about magic.",
                 invitationTitle: "The Neighbours' Word",
                 invitation: "Notice one thing you believe today only because somebody else said it first.",
                 beliefBonus: 2, symbolName: "figure.stand", accent: "slate"),
        Occasion(id: "lit-mediums-act", month: 6, day: 22, kind: .occult,
                 commonName: "The Witchcraft Act Repealed", academyTitle: "The Last Prosecution",
                 blurb: "On this day in 1951 Parliament repealed the Witchcraft Act, which had been used to prosecute a medium as recently as the war, and replaced it with a law about fraud. Britain stopped legislating against witches and started legislating against liars. I'd call that progress, narrowly.",
                 invitationTitle: "The Last Prosecution",
                 invitation: "Say one thing out loud today that would have got you into trouble a century ago.",
                 beliefBonus: 2, symbolName: "scroll.fill", accent: "candle"),
        Occasion(id: "lit-clarke-born", month: 11, day: 1, kind: .author,
                 commonName: "Susanna Clarke's Birthday", academyTitle: "The Footnote",
                 blurb: "Born 1959. She wrote a thousand pages of English magic with footnotes, took ten years over it, and the footnotes are the best part. I'm a book with strong opinions about footnotes, so understand that this is the highest praise I have.",
                 invitationTitle: "The Footnote",
                 invitation: "Find today's footnote: the small aside that turns out to be the actual story.",
                 beliefBonus: 3, symbolName: "text.book.closed.fill", accent: "violet", mechanic: .findOneLine),

        // MARK: Holidays that exist because readers made them
        Occasion(id: "lit-tolkien-reading-day", month: 3, day: 25, kind: .inWorld,
                 commonName: "Tolkien Reading Day", academyTitle: "The Day the Ring Went In",
                 blurb: "Readers picked this date because it's the day the Ring went in. A holiday for something that happened in a book. I'd like it on the record that I approve enormously.",
                 invitationTitle: "The Day the Ring Went In",
                 invitation: "Read one page of anything out loud today, even badly.",
                 beliefBonus: 3, symbolName: "flame.fill", accent: "amber", mechanic: .findOneLine),
        Occasion(id: "lit-towel-day", month: 5, day: 25, kind: .inWorld,
                 commonName: "Towel Day", academyTitle: "The Preparedness",
                 blurb: "Readers carry a towel today for a man who wrote that knowing where yours is proves you've got your affairs in order. Decades of it now. Nobody organised this. It just kept happening.",
                 invitationTitle: "The Preparedness",
                 invitation: "Find the one object you own that means you're prepared for something.",
                 beliefBonus: 2, symbolName: "bag.fill", accent: "slate", mechanic: .pressAKeepsake),
        Occasion(id: "lit-bloomsday", month: 6, day: 16, kind: .inWorld,
                 commonName: "Bloomsday", academyTitle: "One Ordinary Day",
                 blurb: "People walk a real city today following a made-up man through one unremarkable Thursday. A whole holiday because a single ordinary day was worth that much attention. You can see why I'm fond of it.",
                 invitationTitle: "One Ordinary Day",
                 invitation: "Follow one hour of today as closely as if somebody were going to write it down.",
                 beliefBonus: 4, symbolName: "figure.walk", accent: "gold", mechanic: .findOneLine),
        Occasion(id: "lit-hobbit-day", month: 9, day: 22, kind: .inWorld,
                 commonName: "Hobbit Day", academyTitle: "The Shared Birthday",
                 blurb: "Bilbo and Frodo's birthday. In the Shire the one having the birthday gives the presents. That's a better arrangement than ours and I won't be argued with.",
                 invitationTitle: "The Shared Birthday",
                 invitation: "Give something small to somebody today for no occasion of theirs.",
                 beliefBonus: 3, symbolName: "gift.fill", accent: "green", mechanic: .throwTheBones)
    ]

    // MARK: Days somebody simply decided on
    //
    // National Cookie Day exists because a person decided it should. So does
    // Talk Like a Pirate Day, which two men invented during a racquetball
    // game. The Book finds this the single most human thing about humans and
    // is not remotely above joining in.
    static let inventedDays: [Occasion] = [
        Occasion(id: "day-pi", month: 3, day: 14, kind: .labyrinth,
                 commonName: "Pi Day", academyTitle: "The Number That Won't Stop",
                 blurb: "Somebody noticed the date looked like a number and built a holiday on it. The number itself has been going for as long as there have been circles and shows no sign of finishing. I find that steadying.",
                 invitationTitle: "The Number That Won't Stop",
                 invitation: "Find one round thing today and appreciate it properly.",
                 beliefBonus: 1, symbolName: "circle.dashed", accent: "slate"),
        Occasion(id: "day-star-wars", month: 5, day: 4, kind: .labyrinth,
                 commonName: "May the Fourth", academyTitle: "The Pun That Became A Holiday",
                 blurb: "An entire observance built on a pun. Millions of people, every year, because of a pun. I want you to understand that this is the species that also invented the sonnet.",
                 invitationTitle: "The Pun That Became A Holiday",
                 invitation: "Make the worst joke available to you today and commit to it entirely.",
                 beliefBonus: 1, symbolName: "sparkles", accent: "gold"),
        Occasion(id: "day-pirate", month: 9, day: 19, kind: .labyrinth,
                 commonName: "Talk Like a Pirate Day", academyTitle: "The Racquetball Incident",
                 blurb: "Two men invented this during a racquetball game and it escaped. I have no position on pirates. I'd simply like the record to show what date it is and that I said nothing further.",
                 invitationTitle: "The Racquetball Incident",
                 invitation: "Say one entirely ordinary sentence today in a voice that isn't yours.",
                 beliefBonus: 1, symbolName: "flag.fill", accent: "amber", mechanic: .throwTheBones),
        Occasion(id: "day-cookie", month: 12, day: 4, kind: .labyrinth,
                 commonName: "National Cookie Day", academyTitle: "There Was A Meeting",
                 blurb: "It's National Cookie Day. Somebody decided this. There was presumably a meeting, an agenda, possibly a vote. I think about that meeting more than I should.",
                 invitationTitle: "There Was A Meeting",
                 invitation: "Eat something today that serves no purpose whatsoever.",
                 beliefBonus: 1, symbolName: "birthday.cake.fill", accent: "amber", mechanic: .pressAKeepsake),
        Occasion(id: "day-sparrow", month: 3, day: 20, kind: .labyrinth,
                 commonName: "World Sparrow Day", academyTitle: "The Unremarkable Bird",
                 blurb: "A whole day for the bird nobody looks at. Somebody noticed they were vanishing from cities and decided the least they could do was make people say the name once a year.",
                 invitationTitle: "The Unremarkable Bird",
                 invitation: "Find the most ordinary living thing near you and give it thirty seconds.",
                 beliefBonus: 2, symbolName: "bird.fill", accent: "green"),
        Occasion(id: "day-book", month: 4, day: 23, kind: .labyrinth,
                 commonName: "World Book Day", academyTitle: "My Birthday, Essentially",
                 blurb: "A day for books. I'm not going to pretend to be objective about this one. Do what you like; I'll be over here being enormously pleased.",
                 invitationTitle: "My Birthday, Essentially",
                 invitation: "Open something you haven't opened in a while and read one page of it.",
                 beliefBonus: 3, symbolName: "books.vertical.fill", accent: "gold", mechanic: .findOneLine),
        Occasion(id: "day-mistake", month: 3, day: 8, kind: .labyrinth,
                 commonName: "Be Nasty Day", academyTitle: "The Ill-Advised Observance",
                 blurb: "This exists. Somebody registered it. I'm mentioning it only so you can appreciate that the same calendar contains this and World Book Day, and nobody is checking.",
                 invitationTitle: "The Ill-Advised Observance",
                 invitation: "Be conspicuously kind to somebody today, purely out of spite.",
                 beliefBonus: 1, symbolName: "face.smiling", accent: "violet")
    ]

    /// Candidates the Book would like but cannot yet stand behind: I could not
    /// verify the exact day. They do not surface. Somebody with a reference
    /// shelf should date them and move them up.
    static let unverifiedCandidates: [String] = [
        // No recorded day: the sources give "Antwerp, 1564, written in twelve
        // days" and nothing finer.
        "The publication of Dee's Monas Hieroglyphica (1564)",
        // Catalogues list 1 January 1968, which is the placeholder booksellers
        // use for a year-only record rather than a publication date. Needs a
        // bibliography, not a search engine.
        "The publication of Le Guin's A Wizard of Earthsea (1968)"
    ]

    static func occasions(on date: Date, calendar: Calendar = .current) -> [Occasion] {
        let parts = calendar.dateComponents([.month, .day], from: date)
        guard let month = parts.month, let day = parts.day else { return [] }
        return (occasions + inventedDays).filter { $0.month == month && $0.day == day }
    }

    static func celebrations(on date: Date, calendar: Calendar = .current) -> [Celebration] {
        occasions(on: date, calendar: calendar).map { occasion in
            Celebration(
                id: occasion.id, kind: occasion.kind,
                commonName: occasion.commonName, academyTitle: occasion.academyTitle,
                blurb: occasion.blurb, invitationTitle: occasion.invitationTitle,
                invitation: occasion.invitation, beliefBonus: occasion.beliefBonus,
                // A bookish anniversary is warmth, never weather: it must not
                // move the grey, which answers only to the reader's own record.
                greyShift: 0,
                symbolName: occasion.symbolName, accent: occasion.accent,
                priority: priority, mechanic: occasion.mechanic
            )
        }
    }
}

// MARK: - Occasions the reader made without noticing
//
// Fairy tales do not treat every Tuesday as interchangeable. They care about
// the first snow, the third night, the seventh time, the anniversary of a
// promise. None of those are dates: they are *shapes in a record*, and the
// only record that can produce them is the reader's own.
//
// Where `LiteraryAlmanac` knows what the books are doing and `Almanac` knows
// what the sky is doing, this knows what the reader has done. Everything here
// is derived from kept pages: nothing is inferred, nothing is invented, and an
// occasion the reader did not actually earn never appears.
//
// Two rules hold throughout:
//
// **No streaks.** A tally pauses; it never breaks. Seven can take a year. The
// moment a number could be *lost*, the Book is running a habit tracker, and it
// is not one.
//
// **A missed occasion is never mentioned as missed.** The Book marks what
// happened. It never marks the absence.
/// A coarse reader coordinate, carried only so the Book can work out what the
/// local sun is doing. It never enters a Page, is never stored beside kept
/// prose, and is rounded before it gets here: the Windows need a latitude, not
/// an address.
struct ReaderCoordinate: Equatable, Codable {
    var latitude: Double
    var longitude: Double

    /// Roughly a tenth of a degree: about seven miles. Enough for sunset to
    /// the minute, useless for finding anybody.
    func coarse() -> ReaderCoordinate {
        ReaderCoordinate(
            latitude: (latitude * 10).rounded() / 10,
            longitude: (longitude * 10).rounded() / 10
        )
    }

    var isPlausible: Bool {
        latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180
            && !(latitude == 0 && longitude == 0)
    }
}

/// Where the sun actually is, from the NOAA solar position equations. Pure
/// arithmetic, no network, no Core Location: it takes a date and a coordinate
/// and hands back times. Accurate to well under a minute at ordinary
/// latitudes, which is all a feast day needs.
enum SolarClock {
    /// Sun elevations worth naming, in degrees above the horizon.
    enum Elevation {
        /// The usual sunrise/sunset definition: the sun's upper limb on the
        /// horizon, allowing for refraction.
        static let horizon = -0.833
        /// The top of the golden hour: low, warm, everything gilded.
        static let goldenHour = 6.0
        /// Civil twilight, and the far edge of the blue hour.
        static let civil = -6.0
        /// The start of the blue hour proper, just after the sun is gone.
        static let blueHour = -4.0
    }

    /// The moment the sun crosses `elevation` on the way down, on the local day
    /// containing `date`. Nil inside the polar day or polar night, where the
    /// crossing never happens: the Book simply says nothing there.
    static func descending(
        through elevation: Double,
        on date: Date,
        at coordinate: ReaderCoordinate,
        calendar: Calendar = .current
    ) -> Date? {
        crossing(elevation: elevation, on: date, at: coordinate, calendar: calendar, morning: false)
    }

    /// The matching moment on the way up.
    static func ascending(
        through elevation: Double,
        on date: Date,
        at coordinate: ReaderCoordinate,
        calendar: Calendar = .current
    ) -> Date? {
        crossing(elevation: elevation, on: date, at: coordinate, calendar: calendar, morning: true)
    }

    static func sunset(on date: Date, at coordinate: ReaderCoordinate, calendar: Calendar = .current) -> Date? {
        descending(through: Elevation.horizon, on: date, at: coordinate, calendar: calendar)
    }

    static func sunrise(on date: Date, at coordinate: ReaderCoordinate, calendar: Calendar = .current) -> Date? {
        ascending(through: Elevation.horizon, on: date, at: coordinate, calendar: calendar)
    }

    /// The top of the day: when the sun is due south (or due north) and as
    /// high as it is going to get. Always defined, even inside the polar night.
    static func solarNoon(on date: Date, at coordinate: ReaderCoordinate, calendar: Calendar = .current) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        let century = julianCentury(forNoonUTCOn: startOfDay, calendar: calendar)
        let minutes = solarNoonMinutesUTC(century: century, longitude: coordinate.longitude)
        return utcMidnight(ofLocalDay: startOfDay, calendar: calendar).addingTimeInterval(minutes * 60)
    }

    // MARK: The equations

    private static func crossing(
        elevation: Double,
        on date: Date,
        at coordinate: ReaderCoordinate,
        calendar: Calendar,
        morning: Bool
    ) -> Date? {
        let startOfDay = calendar.startOfDay(for: date)
        let century = julianCentury(forNoonUTCOn: startOfDay, calendar: calendar)
        let declination = solarDeclination(century: century)
        // The zenith angle the elevation corresponds to.
        let zenith = 90.0 - elevation
        let latitude = radians(coordinate.latitude)
        let declinationRadians = radians(declination)

        let cosHourAngle = (cos(radians(zenith)) - sin(latitude) * sin(declinationRadians))
            / (cos(latitude) * cos(declinationRadians))
        // Out of range means the sun never reaches that elevation today: the
        // polar day above, the polar night below. Both are honest silences.
        guard cosHourAngle >= -1, cosHourAngle <= 1 else { return nil }

        let hourAngle = degrees(acos(cosHourAngle))
        let noonMinutes = solarNoonMinutesUTC(century: century, longitude: coordinate.longitude)
        let offset = hourAngle * 4
        let minutes = morning ? noonMinutes - offset : noonMinutes + offset
        return utcMidnight(ofLocalDay: startOfDay, calendar: calendar).addingTimeInterval(minutes * 60)
    }

    /// Minutes after UTC midnight at which the sun crosses the local meridian.
    private static func solarNoonMinutesUTC(century: Double, longitude: Double) -> Double {
        720 - 4 * longitude - equationOfTime(century: century)
    }

    /// The instant of 00:00 UTC on the same calendar date as the reader's local
    /// day. Solar times come out in UTC minutes, so they are added to this.
    private static func utcMidnight(ofLocalDay startOfDay: Date, calendar: Calendar) -> Date {
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let components = calendar.dateComponents([.year, .month, .day], from: startOfDay)
        var utcComponents = DateComponents()
        utcComponents.year = components.year
        utcComponents.month = components.month
        utcComponents.day = components.day
        return utcCalendar.date(from: utcComponents) ?? startOfDay
    }

    private static func julianCentury(forNoonUTCOn startOfDay: Date, calendar: Calendar) -> Double {
        let noonUTC = utcMidnight(ofLocalDay: startOfDay, calendar: calendar).addingTimeInterval(12 * 3600)
        let julianDay = noonUTC.timeIntervalSince1970 / 86_400 + 2_440_587.5
        return (julianDay - 2_451_545.0) / 36_525.0
    }

    private static func solarDeclination(century t: Double) -> Double {
        let obliquity = radians(correctedObliquity(century: t))
        let apparentLongitude = radians(apparentSolarLongitude(century: t))
        return degrees(asin(sin(obliquity) * sin(apparentLongitude)))
    }

    private static func geometricMeanLongitude(century t: Double) -> Double {
        var value = 280.46646 + t * (36000.76983 + t * 0.0003032)
        value.formTruncatingRemainder(dividingBy: 360)
        return value < 0 ? value + 360 : value
    }

    private static func geometricMeanAnomaly(century t: Double) -> Double {
        357.52911 + t * (35999.05029 - 0.0001537 * t)
    }

    private static func orbitEccentricity(century t: Double) -> Double {
        0.016708634 - t * (0.000042037 + 0.0000001267 * t)
    }

    private static func equationOfCenter(century t: Double) -> Double {
        let m = radians(geometricMeanAnomaly(century: t))
        return sin(m) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(2 * m) * (0.019993 - 0.000101 * t)
            + sin(3 * m) * 0.000289
    }

    private static func apparentSolarLongitude(century t: Double) -> Double {
        let trueLongitude = geometricMeanLongitude(century: t) + equationOfCenter(century: t)
        return trueLongitude - 0.00569 - 0.00478 * sin(radians(125.04 - 1934.136 * t))
    }

    private static func correctedObliquity(century t: Double) -> Double {
        let mean = 23 + (26 + ((21.448 - t * (46.815 + t * (0.00059 - t * 0.001813)))) / 60) / 60
        return mean + 0.00256 * cos(radians(125.04 - 1934.136 * t))
    }

    /// How far ahead or behind a sundial the clock runs today, in minutes.
    private static func equationOfTime(century t: Double) -> Double {
        let obliquity = radians(correctedObliquity(century: t))
        let y = pow(tan(obliquity / 2), 2)
        let l0 = radians(geometricMeanLongitude(century: t))
        let m = radians(geometricMeanAnomaly(century: t))
        let e = orbitEccentricity(century: t)

        let value = y * sin(2 * l0)
            - 2 * e * sin(m)
            + 4 * e * y * sin(m) * cos(2 * l0)
            - 0.5 * y * y * sin(4 * l0)
            - 1.25 * e * e * sin(2 * m)
        return degrees(value) * 4
    }

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }
    private static func degrees(_ radians: Double) -> Double { radians * 180 / .pi }
}

/// Feasts that are an hour, not a day. Everything here is cut from the local
/// sun, so it needs a coordinate and goes quiet without one. These outrank the
/// bookish days because they expire: an author's birthday keeps until midnight,
/// the blue hour does not.
enum WindowAlmanac {
    static let priority = 55

    /// How wide a window has to still be open for the Book to mention it. A
    /// window with four minutes left is a taunt, not an invitation.
    static let minimumRemaining: TimeInterval = 8 * 60

    static func celebrations(
        at now: Date = Date(),
        coordinate: ReaderCoordinate?,
        calendar: Calendar = .current
    ) -> [Celebration] {
        guard let coordinate, coordinate.isPlausible else { return [] }
        var found: [Celebration] = []

        if let gilding = gilding(at: now, coordinate: coordinate, calendar: calendar) { found.append(gilding) }
        if let blue = blueHour(at: now, coordinate: coordinate, calendar: calendar) { found.append(blue) }
        if let first = firstLight(at: now, coordinate: coordinate, calendar: calendar) { found.append(first) }
        if let turn = theTurn(at: now, coordinate: coordinate, calendar: calendar) { found.append(turn) }
        if let dusk = earliestDusk(at: now, coordinate: coordinate, calendar: calendar) { found.append(dusk) }
        if let dawn = latestDawn(at: now, coordinate: coordinate, calendar: calendar) { found.append(dawn) }

        return found
    }

    // MARK: The windows

    /// The hour before sunset: the sun between six degrees up and gone.
    private static func gilding(at now: Date, coordinate: ReaderCoordinate, calendar: Calendar) -> Celebration? {
        guard let start = SolarClock.descending(through: SolarClock.Elevation.goldenHour, on: now, at: coordinate, calendar: calendar),
              let end = SolarClock.sunset(on: now, at: coordinate, calendar: calendar),
              isOpen(now: now, start: start, end: end) else { return nil }

        return Celebration(
            id: "window-gilding",
            kind: .window,
            commonName: "The Golden Hour",
            academyTitle: "The Gilding",
            blurb: "For the next little while the light comes in sideways and makes everything look like it matters. It does this every single day and almost nobody goes outside for it. The light isn't doing anything special. It's just low. That's the whole trick, and it still works on me.",
            invitationTitle: "The Gilding",
            invitation: "Go and stand in it before it's gone. Then tell me one thing it made look better than it is.",
            beliefBonus: 4,
            greyShift: -2,
            symbolName: "sun.horizon.fill",
            accent: "gold",
            priority: priority,
            mechanic: .pressAKeepsake
        )
    }

    /// After the sun is gone but before the dark: the sky goes a blue you can't
    /// photograph properly and everybody stops noticing within ten years.
    private static func blueHour(at now: Date, coordinate: ReaderCoordinate, calendar: Calendar) -> Celebration? {
        guard let start = SolarClock.descending(through: SolarClock.Elevation.blueHour, on: now, at: coordinate, calendar: calendar),
              let end = SolarClock.descending(through: SolarClock.Elevation.civil, on: now, at: coordinate, calendar: calendar),
              isOpen(now: now, start: start, end: end) else { return nil }

        return Celebration(
            id: "window-blue",
            kind: .window,
            commonName: "The Blue Hour",
            academyTitle: "The Blue Hour",
            blurb: "The sun's under the edge and the sky has gone a blue that no camera has ever got right. It lasts about twenty minutes. Painters used to schedule their lives around this and now it happens over car parks with nobody watching.",
            invitationTitle: "The Blue Hour",
            invitation: "Look up now, not in a minute. Then tell me what colour it actually was, in your own words, not the word blue.",
            beliefBonus: 4,
            greyShift: -2,
            symbolName: "moon.haze.fill",
            accent: "violet",
            priority: priority,
            mechanic: .nameSomething
        )
    }

    /// The same gold at the other end, which fewer people have seen.
    private static func firstLight(at now: Date, coordinate: ReaderCoordinate, calendar: Calendar) -> Celebration? {
        guard let start = SolarClock.sunrise(on: now, at: coordinate, calendar: calendar),
              let end = SolarClock.ascending(through: SolarClock.Elevation.goldenHour, on: now, at: coordinate, calendar: calendar),
              isOpen(now: now, start: start, end: end) else { return nil }

        return Celebration(
            id: "window-first-light",
            kind: .window,
            commonName: "First Light",
            academyTitle: "The First Light",
            blurb: "You're up. The sun's only just up. This is the same gold as the evening one except almost nobody is awake to spend it. That makes it the cheaper and better of the two.",
            invitationTitle: "The First Light",
            invitation: "Find the first thing the sun has got to this morning. Something it's lying across that it won't be lying across in an hour.",
            beliefBonus: 4,
            greyShift: -2,
            symbolName: "sunrise.fill",
            accent: "amber",
            priority: priority,
            mechanic: .findOneLine
        )
    }

    /// Solar noon: the actual top of the day, which almost never falls at
    /// twelve o'clock and is a small scandal once you notice.
    private static func theTurn(at now: Date, coordinate: ReaderCoordinate, calendar: Calendar) -> Celebration? {
        let noon = SolarClock.solarNoon(on: now, at: coordinate, calendar: calendar)
        let start = noon.addingTimeInterval(-10 * 60)
        let end = noon.addingTimeInterval(10 * 60)
        guard isOpen(now: now, start: start, end: end) else { return nil }

        let clockNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now) ?? now
        let drift = Int((noon.timeIntervalSince(clockNoon) / 60).rounded())
        let driftLine: String
        if abs(drift) <= 2 {
            driftLine = "and today, unusually, it's happening almost exactly when the clock says it should"
        } else if drift > 0 {
            driftLine = "and today it's \(drift) minutes late, because clocks are a committee decision and the sun was never consulted"
        } else {
            driftLine = "and today it's \(abs(drift)) minutes early, because clocks are a committee decision and the sun was never consulted"
        }

        return Celebration(
            id: "window-turn",
            kind: .window,
            commonName: "Solar Noon",
            academyTitle: "The Turn",
            blurb: "Right now the sun is as high as it's going to get today. This is the actual middle of the day: \(driftLine). From here everything is downhill and toward the evening, and I mean that cheerfully.",
            invitationTitle: "The Turn",
            invitation: "Find your shadow. It's the shortest it will be all day. Stand in the middle of the day for a second and tell me where you were standing.",
            beliefBonus: 2,
            greyShift: -1,
            symbolName: "sun.max.fill",
            accent: "gold",
            priority: priority - 10,
            mechanic: nil
        )
    }

    /// The earliest sunset of the year, which arrives well before the solstice
    /// and surprises almost everybody who checks.
    private static func earliestDusk(at now: Date, coordinate: ReaderCoordinate, calendar: Calendar) -> Celebration? {
        guard isExtreme(on: now, coordinate: coordinate, calendar: calendar, earliest: true, sunset: true) else { return nil }
        return Celebration(
            id: "window-earliest-dusk",
            kind: .window,
            commonName: "The Earliest Sunset",
            academyTitle: "The Earliest Dusk",
            blurb: "Today the sun goes down earlier than on any other day of the year, and the shortest day is still weeks away. Everybody assumes those are the same date. They aren't, they never were, and the reason involves the Earth's orbit being slightly the wrong shape. From tonight the evenings start getting longer while the days are still getting shorter. Nobody tells you this. I'm telling you.",
            invitationTitle: "The Earliest Dusk",
            invitation: "Mark where the dark starts tonight. It's the deepest it gets, and from here the evening begins handing minutes back.",
            beliefBonus: 5,
            greyShift: -1,
            symbolName: "sunset.fill",
            accent: "slate",
            priority: priority,
            mechanic: .countersign
        )
    }

    /// And the matching scandal at the other end, in early January.
    private static func latestDawn(at now: Date, coordinate: ReaderCoordinate, calendar: Calendar) -> Celebration? {
        guard isExtreme(on: now, coordinate: coordinate, calendar: calendar, earliest: false, sunset: false) else { return nil }
        return Celebration(
            id: "window-latest-dawn",
            kind: .window,
            commonName: "The Latest Sunrise",
            academyTitle: "The Latest Dawn",
            blurb: "This is the latest the sun comes up all year, and the shortest day was weeks ago. The mornings have been quietly getting worse the whole time the evenings were getting better. From tomorrow they both improve together. If this winter has felt like it was still winning, that's because until this morning it was.",
            invitationTitle: "The Latest Dawn",
            invitation: "This is the bottom of the mornings. Keep one line from the dark bit: you won't have to write this one again for a year.",
            beliefBonus: 5,
            greyShift: -1,
            symbolName: "sunrise",
            accent: "slate",
            priority: priority,
            mechanic: .countersign
        )
    }

    // MARK: Helpers

    private static func isOpen(now: Date, start: Date, end: Date) -> Bool {
        guard end > start else { return false }
        return now >= start && end.timeIntervalSince(now) >= minimumRemaining
    }

    /// Whether today holds the local extreme of sunrise or sunset time within a
    /// three-week neighbourhood. Twenty-one solar solves, which is arithmetic,
    /// not work.
    private static func isExtreme(
        on date: Date,
        coordinate: ReaderCoordinate,
        calendar: Calendar,
        earliest: Bool,
        sunset: Bool
    ) -> Bool {
        func localMinutes(_ offset: Int) -> Double? {
            guard let day = calendar.date(byAdding: .day, value: offset, to: date) else { return nil }
            let moment = sunset
                ? SolarClock.sunset(on: day, at: coordinate, calendar: calendar)
                : SolarClock.sunrise(on: day, at: coordinate, calendar: calendar)
            guard let moment else { return nil }
            return moment.timeIntervalSince(calendar.startOfDay(for: day)) / 60
        }

        guard let today = localMinutes(0) else { return false }
        for offset in -10...10 where offset != 0 {
            guard let other = localMinutes(offset) else { return false }
            if earliest, other < today { return false }
            if !earliest, other > today { return false }
        }
        return true
    }
}

/// The days everybody else has already agreed are days.
///
/// The Book marks these for every reader, because a day that only arrives once
/// you have proved you deserve it isn't a holiday. What it never does is assume
/// the relationship. It does not tell anyone to ring their mother. It knows
/// that for a great many people these are the hardest days of the year, and it
/// says so plainly rather than performing cheer at them.
///
/// Three things keep that promise honest:
///   1. the invitation is answerable whether the person is alive, dead,
///      estranged, never-met, or the reader themselves;
///   2. a hard day silences them (`carriesGrief` + the distress guard);
///   3. one tap rests any of them forever, and the Book never asks again.
enum FamilyAlmanac {
    /// Below the sky and the Firsts, above the bookish days. These matter, but
    /// a solstice is still a solstice.
    static let priority = 45

    private struct HolidayDef {
        let id: String
        let commonName: String
        let academyTitle: String
        let blurb: String
        let invitationTitle: String
        let invitation: String
        let beliefBonus: Int
        let symbolName: String
        let accent: String
        let mechanic: CelebrationMechanic?
        /// Whether this day is one people commonly grieve on. All four of the
        /// family days are; Valentine's is here for absence as much as loss.
        let carriesGrief: Bool
        /// Resolves the date in a given year for the reader's region.
        let resolve: (Int, Locale, Calendar) -> DateComponents?
    }

    // MARK: Date resolution
    //
    // These are floating dates in most regions and fixed in a few, so each one
    // resolves against the reader's own region rather than an American default.

    private static func nthWeekday(_ n: Int, _ weekday: Int, month: Int, year: Int, calendar: Calendar) -> DateComponents? {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.weekday = weekday
        components.weekdayOrdinal = n
        guard let date = calendar.date(from: components) else { return nil }
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    private static func lastWeekday(_ weekday: Int, month: Int, year: Int, calendar: Calendar) -> DateComponents? {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.weekday = weekday
        components.weekdayOrdinal = -1
        guard let date = calendar.date(from: components) else { return nil }
        return calendar.dateComponents([.year, .month, .day], from: date)
    }

    private static func region(_ locale: Locale) -> String {
        locale.region?.identifier ?? "US"
    }

    /// Mothering Sunday in the UK and Ireland is the fourth Sunday of Lent,
    /// which moves with Easter. Everywhere else that keeps a Mother's Day, the
    /// commonest date by far is the second Sunday in May.
    private static func mothersDay(year: Int, locale: Locale, calendar: Calendar) -> DateComponents? {
        switch region(locale) {
        case "GB", "IE":
            guard let easter = easterSunday(year: year, calendar: calendar),
                  let mothering = calendar.date(byAdding: .day, value: -21, to: easter) else { return nil }
            return calendar.dateComponents([.year, .month, .day], from: mothering)
        case "NO", "RU":
            return nil  // Different enough that a wrong guess is worse than silence.
        case "FR":
            // Last Sunday in May, unless that is Pentecost, in which case June.
            return lastWeekday(1, month: 5, year: year, calendar: calendar)
        case "AR", "ZA":
            return nil
        default:
            return nthWeekday(2, 1, month: 5, year: year, calendar: calendar)
        }
    }

    private static func fathersDay(year: Int, locale: Locale, calendar: Calendar) -> DateComponents? {
        switch region(locale) {
        case "DE", "AT":
            return nil  // Ascension Day, and tangled up with something else entirely.
        case "IT", "ES", "PT":
            var components = DateComponents()
            components.year = year; components.month = 3; components.day = 19
            return components
        case "AU", "NZ":
            return nthWeekday(1, 1, month: 9, year: year, calendar: calendar)
        default:
            return nthWeekday(3, 1, month: 6, year: year, calendar: calendar)
        }
    }

    private static func thanksgiving(year: Int, locale: Locale, calendar: Calendar) -> DateComponents? {
        switch region(locale) {
        case "US":
            return nthWeekday(4, 5, month: 11, year: year, calendar: calendar)
        case "CA":
            return nthWeekday(2, 2, month: 10, year: year, calendar: calendar)
        default:
            return nil
        }
    }

    /// Anonymous Gregorian computus. Needed only for Mothering Sunday, but it
    /// has to be right, so it is the full algorithm rather than a table.
    static func easterSunday(year: Int, calendar: Calendar = .current) -> Date? {
        let a = year % 19
        let b = year / 100
        let c = year % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return calendar.date(from: components)
    }

    // MARK: The days

    private static let holidays: [HolidayDef] = [
        HolidayDef(
            id: "family-mothers",
            commonName: "Mother's Day",
            academyTitle: "The Day About Mothers",
            blurb: "Today is the one about mothers. I'm not going to guess what that word does to you: for some people it's brunch, and for some people it's the worst Sunday of the year, and I have no way of telling which you are and no business assuming. So I'll only say that it's today, and that whatever you're carrying, you're carrying it on the same day as an enormous number of other people.",
            invitationTitle: "The Day About Mothers",
            invitation: "Keep one true thing about being mothered, or not being, or doing the mothering yourself. Any of those counts. So does writing that today is hard.",
            beliefBonus: 3, symbolName: "heart.circle", accent: "candle",
            mechanic: nil, carriesGrief: true,
            resolve: { year, locale, calendar in mothersDay(year: year, locale: locale, calendar: calendar) }
        ),
        HolidayDef(
            id: "family-fathers",
            commonName: "Father's Day",
            academyTitle: "The Day About Fathers",
            blurb: "The one about fathers. Same rules as the other one: I don't know what you've got, whether he's here, whether he was ever much use, whether you're one and worrying about it. Today just is the day, and the world has put up signs about it, so I'd rather mention it than let you walk into them unwarned.",
            invitationTitle: "The Day About Fathers",
            invitation: "One true line about fathers: yours, or the idea of them, or the job of being one. Absence is a legitimate answer and I'll keep it just the same.",
            beliefBonus: 3, symbolName: "heart.circle", accent: "slate",
            mechanic: nil, carriesGrief: true,
            resolve: { year, locale, calendar in fathersDay(year: year, locale: locale, calendar: calendar) }
        ),
        HolidayDef(
            id: "family-valentines",
            commonName: "Valentine's Day",
            academyTitle: "The Day About Love",
            blurb: "Valentine's Day. The shops have been shouting about it for a fortnight. It's supposedly about romantic love specifically, which strikes me as an enormous waste of a perfectly good day: there are at least five other kinds and most of them are more reliable. I'm not going to ask whether you've got somebody. I'm going to ask something better.",
            invitationTitle: "The Day About Love",
            invitation: "Name one thing you love that can't love you back. A place, a song, a bridge, a dead author, a particular sandwich. I'm serious. Those count and they always have.",
            beliefBonus: 3, symbolName: "heart.fill", accent: "gold",
            mechanic: .nameSomething, carriesGrief: true,
            resolve: { year, _, _ in
                var components = DateComponents()
                components.year = year; components.month = 2; components.day = 14
                return components
            }
        ),
        HolidayDef(
            id: "family-thanksgiving",
            commonName: "Thanksgiving",
            academyTitle: "The Day About the Table",
            blurb: "Thanksgiving. A day built entirely around sitting at a table with people you didn't choose and eating more than is sensible. For some people that's the best day of the year and for some it's an endurance event, and both of those are the correct response to the same afternoon.",
            invitationTitle: "The Day About the Table",
            invitation: "One thing at today's table worth keeping: a dish, a sentence somebody said, the moment you went outside for air. If you're not at a table, tell me where you are instead. That's the more interesting answer anyway.",
            beliefBonus: 3, symbolName: "fork.knife", accent: "amber",
            mechanic: .findOneLine, carriesGrief: true,
            resolve: { year, locale, calendar in thanksgiving(year: year, locale: locale, calendar: calendar) }
        )
    ]

    static func celebrations(
        on date: Date = Date(),
        locale: Locale = .current,
        restedIDs: Set<String> = [],
        calendar: Calendar = .current
    ) -> [Celebration] {
        let today = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = today.year else { return [] }

        return holidays.compactMap { holiday -> Celebration? in
            // The reader's permanent door out. Asked once, honoured forever.
            guard !restedIDs.contains(holiday.id) else { return nil }
            guard let resolved = holiday.resolve(year, locale, calendar) else { return nil }
            guard resolved.month == today.month, resolved.day == today.day else { return nil }

            return Celebration(
                id: holiday.id,
                kind: .family,
                commonName: holiday.commonName,
                academyTitle: holiday.academyTitle,
                blurb: holiday.blurb,
                invitationTitle: holiday.invitationTitle,
                invitation: holiday.invitation,
                beliefBonus: holiday.beliefBonus,
                // Deliberately zero. These days are neither wonder nor grey;
                // they are simply true, and the Book does not lean on them.
                greyShift: 0,
                symbolName: holiday.symbolName,
                accent: holiday.accent,
                priority: priority,
                mechanic: holiday.mechanic,
                carriesGrief: holiday.carriesGrief,
                canBeRested: true
            )
        }
    }
}

/// Everything the Book could mark today, from every almanac it keeps, ranked.
///
/// The sky-only `Almanac` stays the base layer because grey shift and surface
/// boosts must not depend on the archive. This is the layer above it: the same
/// astronomical days plus the ones that need evidence, a coordinate, the
/// weather, the reader's people, or the world's other calendars.
enum FeastdayComposer {
    /// Everything the composer needs that a date alone cannot supply.
    struct Context {
        var days: [BookDay] = []
        var hemisphere: Hemisphere = .northern
        var coordinate: ReaderCoordinate?
        var currentWeatherTags: Set<String> = []
        var readerBirthday: ReaderBirthday?
        var people: PeopleLedger = PeopleLedger()
        var restedIDs: Set<String> = []
        var locale: Locale = .current
        /// Whether today already looks hard. Days that carry grief stand down
        /// rather than performing cheer at somebody having the worst of them.
        var distressActive: Bool = false

        static let empty = Context()
    }

    static func celebrations(
        on date: Date = Date(),
        context: Context,
        calendar: Calendar = .current
    ) -> [Celebration] {
        var found: [Celebration] = []

        // The reader's own people first: they outrank the sky.
        found += PersonalOccasions.celebrations(
            on: date,
            readerBirthday: context.readerBirthday,
            people: context.people,
            days: context.days,
            restedIDs: context.restedIDs,
            calendar: calendar
        )
        // Hours cut from the local sun. Perishable, so they rank high.
        found += WindowAlmanac.celebrations(
            at: date,
            coordinate: context.coordinate,
            calendar: calendar
        )
        // The sky's own calendar, plus the bookish days.
        found += Almanac.celebrations(
            on: date,
            hemisphere: context.hemisphere,
            calendar: calendar
        )
        // Firsts, which need both the live weather and the archive.
        found += FirstsAlmanac.celebrations(
            days: context.days,
            currentWeatherTags: context.currentWeatherTags,
            now: date,
            hemisphere: context.hemisphere,
            calendar: calendar
        )
        // The days everybody else has agreed are days.
        found += FamilyAlmanac.celebrations(
            on: date,
            locale: context.locale,
            restedIDs: context.restedIDs,
            calendar: calendar
        )
        found += WorldFeastAlmanac.celebrations(
            on: date,
            restedIDs: context.restedIDs,
            calendar: calendar
        )
        // What the reader themselves has done. This layer had no way to reach
        // the desk before the composer existed.
        found += ReaderOccasions.celebrations(
            days: context.days,
            now: date,
            calendar: calendar
        )

        // A rested id is rested wherever it came from.
        found = found.filter { !context.restedIDs.contains($0.id) }

        return found.sorted { $0.priority > $1.priority }
    }

    /// The single headline feast for today, if there is one.
    static func active(
        on date: Date = Date(),
        context: Context,
        calendar: Calendar = .current
    ) -> Celebration? {
        celebrations(on: date, context: context, calendar: calendar).first
    }
}

/// Birthdays: the reader's own, and the People of the Book.
///
/// These outrank everything else on the calendar. A solstice happens to
/// everybody; today happens to one person, and the Book would rather mark that
/// than a poet's publication anniversary.
///
/// The Book only ever knows a birthday because the reader gave it one, typed
/// in, or carried across from a contact they deliberately picked. It never
/// reads an address book, never infers a year, and never mentions an age.
enum PersonalOccasions {
    /// The top of the whole almanac, above the sabbats at 100. Nothing the sky
    /// or the world's calendars can do outranks the reader's own day.
    static let readerPriority = 120
    /// A person the reader wrote into the Book also outranks the sky. The
    /// Book cares more about somebody real than about its own mythology.
    static let peoplePriority = 105

    static func celebrations(
        on date: Date = Date(),
        readerBirthday: ReaderBirthday?,
        people: PeopleLedger = PeopleLedger(),
        days: [BookDay] = [],
        restedIDs: Set<String> = [],
        calendar: Calendar = .current
    ) -> [Celebration] {
        var found: [Celebration] = []

        if let birthday = readerBirthday,
           birthday.falls(on: date, calendar: calendar),
           !restedIDs.contains("birthday-reader") {
            found.append(readersOwn(on: date, days: days, calendar: calendar))
        }

        for thread in people.threads {
            // A thread the reader pressed to rest stays quiet, birthday or not.
            guard !thread.resting else { continue }
            guard let birthday = thread.relationship?.birthday,
                  birthday.falls(on: date, calendar: calendar) else { continue }
            let id = "birthday-person:\(thread.id)"
            guard !restedIDs.contains(id) else { continue }
            found.append(person(thread: thread, id: id))
        }

        return found
    }

    // MARK: The reader's own

    private static func readersOwn(on date: Date, days: [BookDay], calendar: Calendar) -> Celebration {
        // How many of these the Book has actually been present for. It says
        // "the first one I've been here for" honestly, or nothing.
        let kept = days.flatMap(\.capturedPages)
        let earliest = kept.map(\.createdAt).min()
        let yearsWatched: Int
        if let earliest {
            yearsWatched = max(0, calendar.dateComponents([.year], from: earliest, to: date).year ?? 0)
        } else {
            yearsWatched = 0
        }

        let standing: String
        switch yearsWatched {
        case 0:
            standing = "This is the first one of yours I've been around for, and I've been waiting for it since the night you picked me up."
        case 1:
            standing = "Second one of these I've been here for. I remember the last one. I have it written down. That's the entire advantage of being me."
        default:
            standing = "That's \(yearsWatched) of these I've been here for now. I've got all of them written down. I'm not going to read them out unless you ask, but I could, and we both know it."
        }

        return Celebration(
            id: "birthday-reader",
            kind: .birthday,
            commonName: "Your Birthday",
            academyTitle: "The Day You Turned Up",
            blurb: "It's your birthday. \(standing)\n\nEverybody else will do the cake and the noise and the being sung at. That's fine, and I can't help with it, being a book. What I can do is the other thing: the bit where somebody notices what this specific year was actually like, rather than how old it made you. Nobody is going to ask you that today. So I'll.",
            invitationTitle: "The Day You Turned Up",
            invitation: "One thing from this year that you'd have been surprised to hear about last birthday. Good or bad. Surprising is the only requirement.",
            beliefBonus: 6,
            greyShift: -3,
            symbolName: "birthday.cake.fill",
            accent: "gold",
            priority: readerPriority,
            mechanic: .pressAKeepsake,
            // Birthdays are hard for a great many people, and the Book has no
            // way of knowing which kind this one is.
            carriesGrief: true,
            canBeRested: true
        )
    }

    // MARK: Somebody else's

    private static func person(thread: PersonThread, id: String) -> Celebration {
        let name = thread.name
        return Celebration(
            id: id,
            kind: .birthday,
            commonName: "\(name)'s Birthday",
            academyTitle: "\(name)'s Day",
            blurb: "It's \(name)'s birthday. You told me about them, so I've been keeping the date. That's the one genuinely useful thing about having a book that never forgets anything.\n\nI'm not going to tell you to ring them. You know whether to ring them. I'm only making sure the day doesn't get past you unnoticed, because that's the specific way these things go wrong, not deliberately, just quietly, on an ordinary Tuesday.",
            invitationTitle: "\(name)'s Day",
            invitation: "One true thing about \(name). Not a birthday message: those are for them. This one's for the archive.",
            beliefBonus: 4,
            greyShift: -1,
            symbolName: "person.crop.circle.badge.checkmark",
            accent: "amber",
            priority: peoplePriority,
            mechanic: .nameSomething,
            carriesGrief: true,
            canBeRested: true
        )
    }
}

// MARK: - The world's own calendar
//
// The Book is a book. It has read about every tradition that ever bothered to
// write down when its days were, and it finds all of them interesting: the
// enormous ones a billion people keep, and the one where a Spanish town throws
// tomatoes at itself for an hour.
//
// Three rules govern what is here.
//
// First: the Book never assumes the reader's faith. It marks these the way it
// marks a meteor shower: as a thing the world is doing, which the reader is
// welcome to look at. It does not wish anybody a happy anything on the
// assumption that it is theirs.
//
// Second: the dates are computed, not guessed. The lunar and lunisolar feasts
// resolve through Foundation's own Islamic, Hebrew, Chinese, Persian, Coptic
// and Ethiopic calendars, and the Christian moveable feasts through the
// computus. Two Hindu feasts that no bundled calendar can express carry a
// verified table instead, and go quiet past its last year rather than inventing
// a date for somebody's holiday.
//
// Third: any of it can be rested forever in one tap.
enum WorldFeastAlmanac {
    /// Below the family days and the Firsts; above the bookish ones. A billion
    /// people keeping a fast outranks an author's birthday.
    static let priority = 42

    /// What tradition a day belongs to, so the reader can see the Book is
    /// keeping a whole world's calendar rather than one culture's.
    enum Tradition: String, CaseIterable {
        case islamic, jewish, christian, orthodox, hindu, buddhist, sikh
        case persian, eastAsian, ethiopian, shinto, folk

        var label: String {
            switch self {
            case .islamic: return "Islamic"
            case .jewish: return "Jewish"
            case .christian: return "Christian"
            case .orthodox: return "Orthodox Christian"
            case .hindu: return "Hindu"
            case .buddhist: return "Buddhist"
            case .sikh: return "Sikh"
            case .persian: return "Persian"
            case .eastAsian: return "East Asian"
            case .ethiopian: return "Ethiopian"
            case .shinto: return "Japanese"
            case .folk: return "the world's odder corners"
            }
        }
    }

    /// How a feast decides whether today is its day.
    private enum Rule {
        /// A day in one of the world's other calendars.
        case otherCalendar(Calendar.Identifier, month: Int, day: Int)
        /// A fixed Gregorian date.
        case fixed(month: Int, day: Int)
        /// An offset in days from Easter Sunday (negative is before).
        case fromEaster(Int)
        /// An offset in days from Orthodox (Julian-computus) Easter.
        case fromOrthodoxEaster(Int)
        /// The nth weekday of a month; -1 for the last.
        case nthWeekday(n: Int, weekday: Int, month: Int)
        /// A verified lookup table, keyed by Gregorian year.
        case table([Int: (month: Int, day: Int)])
    }

    private struct FeastDef {
        let id: String
        let tradition: Tradition
        let rule: Rule
        let commonName: String
        let academyTitle: String
        let blurb: String
        let invitationTitle: String
        let invitation: String
        let beliefBonus: Int
        let symbolName: String
        let accent: String
        var mechanic: CelebrationMechanic? = nil
        /// A handful of these are days of mourning or fasting rather than
        /// celebration. The Book lowers its voice for those and a hard day
        /// silences them entirely.
        var carriesGrief: Bool = false
    }

    // MARK: The days themselves

    private static let feasts: [FeastDef] = [

        // MARK: Islamic
        FeastDef(id: "world-ramadan", tradition: .islamic,
                 rule: .otherCalendar(.islamicUmmAlQura, month: 9, day: 1),
                 commonName: "The First Day of Ramadan",
                 academyTitle: "The Month of Restraint",
                 blurb: "Ramadan starts today. For a month, something like a quarter of everyone alive won't eat or drink while the sun is up, on purpose, together. Whatever else you think about it, consider the coordination: a billion people all getting hungry at the same time and calling it a good idea. I've never once managed to give up anything for a month.",
                 invitationTitle: "The Month of Restraint",
                 invitation: "Name one thing you'd find genuinely hard to go without for a day. Not a vice. Something small you've never once thought about.",
                 beliefBonus: 3, symbolName: "moon.stars.fill", accent: "violet",
                 mechanic: .nameSomething),
        FeastDef(id: "world-eid-fitr", tradition: .islamic,
                 rule: .otherCalendar(.islamicUmmAlQura, month: 10, day: 1),
                 commonName: "Eid al-Fitr",
                 academyTitle: "The Breaking of the Fast",
                 blurb: "Eid al-Fitr. A month of going without ends this morning, all at once, everywhere, and the correct response is new clothes, an enormous amount of food, and giving money away before breakfast. I approve of a holiday whose first rule is that nobody may celebrate until the poorest person has been sorted out.",
                 invitationTitle: "The Breaking of the Fast",
                 invitation: "Something tastes best when you've gone without it. Keep one thing today that you'd appreciate more if it had been taken away for a month.",
                 beliefBonus: 4, symbolName: "moon.circle.fill", accent: "gold",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-eid-adha", tradition: .islamic,
                 rule: .otherCalendar(.islamicUmmAlQura, month: 12, day: 10),
                 commonName: "Eid al-Adha",
                 academyTitle: "The Greater Feast",
                 blurb: "Eid al-Adha, the bigger of the two. It remembers a man asked to give up the thing he loved most, and it's kept by dividing meat three ways: family, neighbours, and people with none. A festival with a distribution algorithm built into it. I think that's rather good design.",
                 invitationTitle: "The Greater Feast",
                 invitation: "Give one thing away today, however small, to somebody who didn't ask. Then tell me what it was.",
                 beliefBonus: 4, symbolName: "hands.and.sparkles.fill", accent: "green",
                 mechanic: .countersign),
        FeastDef(id: "world-hijri-new-year", tradition: .islamic,
                 rule: .otherCalendar(.islamicUmmAlQura, month: 1, day: 1),
                 commonName: "Islamic New Year",
                 academyTitle: "The Hijri New Year",
                 blurb: "A new year opens in the Hijri calendar, and I want you to notice where it counts from. Not a birth. Not a founding. From the day a group of people packed up and walked out of a city that had turned on them. Fourteen hundred years counted from a departure. I've never got over that and I don't intend to.",
                 invitationTitle: "The Hijri New Year",
                 invitation: "Count one thing in your own life from the day you left something rather than the day you arrived. Tell me how long it's been.",
                 beliefBonus: 3, symbolName: "arrow.triangle.turn.up.right.circle.fill", accent: "slate"),
        FeastDef(id: "world-ashura", tradition: .islamic,
                 rule: .otherCalendar(.islamicUmmAlQura, month: 1, day: 10),
                 commonName: "Ashura",
                 academyTitle: "The Tenth Day",
                 blurb: "Ashura. Kept as a fast by some and as deep public mourning by others, for a grandson killed at Karbala more than thirteen centuries ago. A grief that has been carried, deliberately and out loud, for over a thousand years. People are extraordinary at not forgetting when they decide not to.",
                 invitationTitle: "The Tenth Day",
                 invitation: "Name one thing your family or your people have decided to keep remembering. It doesn't have to be large.",
                 beliefBonus: 2, symbolName: "drop.fill", accent: "slate",
                 mechanic: nil, carriesGrief: true),
        FeastDef(id: "world-mawlid", tradition: .islamic,
                 rule: .otherCalendar(.islamicUmmAlQura, month: 3, day: 12),
                 commonName: "Mawlid",
                 academyTitle: "The Birthday",
                 blurb: "Mawlid: the Prophet's birthday, kept with poetry recitals, street lights, and sweets handed to strangers. There's been an argument running for eight hundred years about whether celebrating it at all is permitted. Eight centuries. Nobody has won. I find the persistence magnificent.",
                 invitationTitle: "The Birthday",
                 invitation: "Recite something today. Out loud, to nobody. Then tell me what you picked and whether you felt ridiculous.",
                 beliefBonus: 3, symbolName: "lamp.desk.fill", accent: "green",
                 mechanic: .findOneLine),

        // MARK: Jewish
        FeastDef(id: "world-rosh-hashanah", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 1, day: 1),
                 commonName: "Rosh Hashanah",
                 academyTitle: "The Head of the Year",
                 blurb: "Rosh Hashanah. A new year that opens not with fireworks but with a ram's horn and ten days set aside for going round apologising properly to the people you've wronged. An entire year built to begin with an audit. Apples and honey afterwards, which strikes me as the correct order of operations.",
                 invitationTitle: "The Head of the Year",
                 invitation: "One thing you'd like to do differently, written plainly, with no promises attached. Promises are for later in the ten days.",
                 beliefBonus: 4, symbolName: "horn.blast.fill", accent: "gold",
                 mechanic: .countersign),
        FeastDef(id: "world-yom-kippur", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 1, day: 10),
                 commonName: "Yom Kippur",
                 academyTitle: "The Day of Atonement",
                 blurb: "Yom Kippur, the most serious day of the Jewish year. No food, no work, no distractions, and one rule I think about constantly: for what you did to another person, God's forgiveness isn't available. You have to go and ask them. There's no shortcut and there never was.",
                 invitationTitle: "The Day of Atonement",
                 invitation: "There's one you haven't said. Keep the words if you must. Write only who they belong to.",
                 beliefBonus: 3, symbolName: "book.closed.fill", accent: "candle",
                 mechanic: nil, carriesGrief: true),
        FeastDef(id: "world-sukkot", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 1, day: 15),
                 commonName: "Sukkot",
                 academyTitle: "The Festival of Booths",
                 blurb: "Sukkot begins. For a week people build a deliberately flimsy hut in the garden and eat in it: the roof has to be thin enough to see stars through. A yearly reminder that permanent housing is a recent and temporary opinion. I live in a binding and I take the point.",
                 invitationTitle: "The Festival of Booths",
                 invitation: "Eat one meal today somewhere that isn't a table. Outside if you can. Tell me where you sat.",
                 beliefBonus: 3, symbolName: "tent.fill", accent: "green",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-hanukkah", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 3, day: 25),
                 commonName: "Hanukkah",
                 academyTitle: "The Festival of Lights",
                 blurb: "Hanukkah starts tonight. Eight nights, one more candle each night, in the darkest stretch of the year, and here is the rule I can't stop turning over: the light has to go where people passing outside can see it. It isn't for the room. It was never for the room. Somebody worked out that a small light kept private is only warmth, and put it in the window instead.",
                 invitationTitle: "The Festival of Lights",
                 invitation: "Put one light in a window tonight. Any light. Then tell me who could see it from outside.",
                 beliefBonus: 4, symbolName: "flame.fill", accent: "gold",
                 mechanic: .countersign),
        FeastDef(id: "world-purim", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 7, day: 14),
                 commonName: "Purim",
                 academyTitle: "The Costume Day",
                 blurb: "Purim. That's Jewish carnival and by far the loudest day on the calendar. Costumes, noisemakers to drown out the villain's name whenever it's read out, food parcels to neighbours, and a long tradition of getting cheerfully drunk. A holiday whose central instruction is to make a racket at the right moment.",
                 invitationTitle: "The Costume Day",
                 invitation: "Be somebody else for ten minutes today. A voice, a walk, a hat. Tell me who you were and whether anybody noticed.",
                 beliefBonus: 4, symbolName: "theatermasks.fill", accent: "violet",
                 mechanic: .throwTheBones),
        FeastDef(id: "world-passover", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 8, day: 15),
                 commonName: "Passover",
                 academyTitle: "The Night of Questions",
                 blurb: "Passover begins. The whole evening is built around a child asking why tonight is different from every other night, and the adults being obliged to answer with the entire story. A dinner that can't legally proceed until somebody asks a question. If I'd designed a holiday, it would have been this one.",
                 invitationTitle: "The Night of Questions",
                 invitation: "Ask somebody a real question today: one you don't know the answer to. Write down what they said.",
                 beliefBonus: 4, symbolName: "questionmark.bubble.fill", accent: "amber",
                 mechanic: .findOneLine),
        FeastDef(id: "world-shavuot", tradition: .jewish,
                 rule: .otherCalendar(.hebrew, month: 10, day: 6),
                 commonName: "Shavuot",
                 academyTitle: "The All-Night Study",
                 blurb: "Shavuot. The custom is to stay up the entire night reading, together, arguing about the text until dawn. An all-nighter, as a religious observance, with snacks. There's also cheesecake, for reasons nobody agrees on. This is my favourite holiday and I want that on the record.",
                 invitationTitle: "The All-Night Study",
                 invitation: "Stay up half an hour past when you meant to, reading something. Anything. Tell me what kept you.",
                 beliefBonus: 4, symbolName: "book.pages.fill", accent: "candle",
                 mechanic: .findOneLine),

        // MARK: Christian
        FeastDef(id: "world-christmas", tradition: .christian,
                 rule: .fixed(month: 12, day: 25),
                 commonName: "Christmas",
                 academyTitle: "The Midwinter Feast",
                 blurb: "Christmas. Whatever it's to you (the story, the family, the enormous meal, or simply the strange national silence when the roads empty) a very large number of people have agreed to stop on the same day near the bottom of the year. The stopping is the part I'd defend. Everything else is negotiable.",
                 invitationTitle: "The Midwinter Feast",
                 invitation: "One thing from today worth keeping. The quiet bit, not the loud bit. I already know about the loud bit.",
                 beliefBonus: 4, symbolName: "gift.fill", accent: "green",
                 mechanic: .pressAKeepsake, carriesGrief: true),
        FeastDef(id: "world-epiphany", tradition: .christian,
                 rule: .fixed(month: 1, day: 6),
                 commonName: "Epiphany",
                 academyTitle: "The Twelfth Night",
                 blurb: "Twelfth Night. Everything must come down today or the bad luck moves in, and I'd like it noted that this is still Christmas (the twelfth day of it) and everyone stopped a week and a half ago. In some countries the presents only turn up now, brought by three astronomers who got famously lost. I've never been early to anything either and I take enormous comfort in them.",
                 invitationTitle: "The Twelfth Night",
                 invitation: "Take one thing down today. Anything that has been up too long. Tell me what the wall looked like underneath.",
                 beliefBonus: 3, symbolName: "star.circle.fill", accent: "gold"),
        FeastDef(id: "world-ash-wednesday", tradition: .christian,
                 rule: .fromEaster(-46),
                 commonName: "Ash Wednesday",
                 academyTitle: "The Smudge",
                 blurb: "Ash Wednesday. People go to work with a thumbprint of ash on their foreheads and a reminder that they're dust and going back to it. In the middle of a workday. On the train. I find the sheer public matter-of-factness of it more startling than anything else on the calendar.",
                 invitationTitle: "The Smudge",
                 invitation: "Name one thing you're going to leave alone for a while. Not forever. Just for a while, starting today.",
                 beliefBonus: 3, symbolName: "circle.dotted", accent: "slate",
                 mechanic: .countersign),
        FeastDef(id: "world-good-friday", tradition: .christian,
                 rule: .fromEaster(-2),
                 commonName: "Good Friday",
                 academyTitle: "The Quiet Friday",
                 blurb: "Good Friday. The bells stop, the churches are stripped down to bare stone, and across a great deal of the world everything simply shuts. A day built to be empty on purpose. I'm made of noise and I find it enormously strange, and I'd rather you noticed it happening than let a scheduled national silence go past unremarked.",
                 invitationTitle: "The Quiet Friday",
                 invitation: "Find the quietest half hour of your day and don't fill it. Tell me afterwards what turned up in it.",
                 beliefBonus: 3, symbolName: "bell.slash.fill", accent: "slate",
                 mechanic: nil, carriesGrief: true),
        FeastDef(id: "world-easter", tradition: .christian,
                 rule: .fromEaster(0),
                 commonName: "Easter",
                 academyTitle: "The Turning",
                 blurb: "Easter, the moveable one, the feast that drags half the calendar about behind it. And I'll tell you the thing I like best: its date is the first full moon after the spring equinox. That means the largest day in the Western religious year is still, underneath everything, being scheduled by the moon. They never managed to get the moon out of it. I check every year to make sure.",
                 invitationTitle: "The Turning",
                 invitation: "Find one thing that has come back that you'd written off. A plant, a habit, a person, a feeling. Keep it.",
                 beliefBonus: 4, symbolName: "sun.and.horizon.fill", accent: "gold",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-mardi-gras", tradition: .christian,
                 rule: .fromEaster(-47),
                 commonName: "Shrove Tuesday",
                 academyTitle: "The Last Tuesday",
                 blurb: "Shrove Tuesday. Mardi Gras, Carnival, Pancake Day, depending on where you are and how far your town is willing to go. The logic is identical everywhere: tomorrow the fasting starts, so tonight the pantry has to be emptied. I want it on the record that half the greatest parties in human history exist because somebody had eggs going off.",
                 invitationTitle: "The Last Tuesday",
                 invitation: "Use something up today that you've been saving. The good candle, the last of the nice thing. Saving it isn't working.",
                 beliefBonus: 3, symbolName: "party.popper.fill", accent: "violet",
                 mechanic: .throwTheBones),
        FeastDef(id: "world-pentecost", tradition: .christian,
                 rule: .fromEaster(49),
                 commonName: "Pentecost",
                 academyTitle: "The Day of Languages",
                 blurb: "Pentecost. The story is that a room full of people suddenly found they could each be understood by everyone else, in their own language, all at once. Of every miracle on offer that's the one I'd have picked. I'd give up a great deal to be understood exactly as I meant it, once.",
                 invitationTitle: "The Day of Languages",
                 invitation: "Say one thing today that you usually can't get across. Write down whether it landed.",
                 beliefBonus: 3, symbolName: "flame.circle.fill", accent: "amber",
                 mechanic: .findOneLine),
        FeastDef(id: "world-all-saints", tradition: .christian,
                 rule: .fixed(month: 11, day: 1),
                 commonName: "All Saints' Day",
                 academyTitle: "The Day of the Named",
                 blurb: "All Saints': the day for everybody who got a name and a story kept about them. Tomorrow is All Souls'. That's for everybody else: the unremembered, the ordinary dead, the vast majority. I think about the ratio of those two days rather a lot.",
                 invitationTitle: "The Day of the Named",
                 invitation: "Name one person nobody else would think to name today. Say what they were good at.",
                 beliefBonus: 3, symbolName: "sparkles", accent: "candle",
                 mechanic: .nameSomething, carriesGrief: true),

        // MARK: Orthodox
        FeastDef(id: "world-orthodox-christmas", tradition: .orthodox,
                 rule: .otherCalendar(.coptic, month: 4, day: 29),
                 commonName: "Orthodox Christmas",
                 academyTitle: "The Later Christmas",
                 blurb: "Christmas again, thirteen days late, for everyone still keeping the old calendar. Russia, Serbia, Ethiopia, Georgia, the Copts. And here is the bit I can't leave alone: the two dates are drifting apart. A day every century or so. Around 2100 this slides to the eighth of January and nobody alive has noticed it coming. I have. I've been watching it my whole life.",
                 invitationTitle: "The Later Christmas",
                 invitation: "Keep something today that everybody else has already finished with. The world moved on last week. Be contrary.",
                 beliefBonus: 3, symbolName: "snowflake.circle.fill", accent: "candle"),
        FeastDef(id: "world-orthodox-easter", tradition: .orthodox,
                 rule: .fromOrthodoxEaster(0),
                 commonName: "Orthodox Easter",
                 academyTitle: "The Midnight Fire",
                 blurb: "Orthodox Easter: often weeks after the Western one, because it's still measured on the old calendar. It's kept at midnight, in the dark, with everyone holding an unlit candle until one flame arrives and is passed hand to hand through the whole church. Whatever you make of the theology, that's superb staging.",
                 invitationTitle: "The Midnight Fire",
                 invitation: "Pass something on today that was given to you. A recipe, a line, a piece of advice. Tell me what it was and who has it now.",
                 beliefBonus: 4, symbolName: "flame.fill", accent: "gold",
                 mechanic: .findOneLine),

        // MARK: Hindu (verified table; silent past its last year)
        FeastDef(id: "world-diwali", tradition: .hindu,
                 rule: .table([
                     2026: (11, 8), 2027: (10, 29), 2028: (10, 17), 2029: (11, 5),
                     2030: (10, 26), 2031: (11, 14), 2032: (11, 2), 2033: (10, 22),
                     2034: (11, 9), 2035: (10, 30)
                 ]),
                 commonName: "Diwali",
                 academyTitle: "The Festival of Lights",
                 blurb: "Diwali. Rows of small oil lamps set along every wall and windowsill and step, on the darkest night of the lunar month, by something approaching a billion people. Not one big light. Hundreds of tiny ones, placed by hand, each of which would be nothing alone. I don't need to explain why I like this.",
                 invitationTitle: "The Festival of Lights",
                 invitation: "Light something small tonight and put it somewhere it will be seen. Then tell me what it lit up that you hadn't looked at properly.",
                 beliefBonus: 5, symbolName: "flame.fill", accent: "gold",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-holi", tradition: .hindu,
                 rule: .table([
                     2026: (3, 4), 2027: (3, 22), 2028: (3, 10), 2029: (2, 28),
                     2030: (3, 19), 2031: (3, 9), 2032: (3, 27), 2033: (3, 16),
                     2034: (3, 5), 2035: (3, 24)
                 ]),
                 commonName: "Holi",
                 academyTitle: "The Colour Riot",
                 blurb: "Holi. An entire day on which it isn't merely permitted but expected that you throw fistfuls of coloured powder at strangers, and on which the ordinary rules about who may speak to whom are suspended. Winter is over and everyone comes out of their house to be ruined. I'd be catastrophically bad at this and I'd go anyway.",
                 invitationTitle: "The Colour Riot",
                 invitation: "Find the loudest colour within a hundred yards of you and tell me exactly where it is. Don't tidy it up. Don't say 'red'.",
                 beliefBonus: 5, symbolName: "paintpalette.fill", accent: "violet",
                 mechanic: .nameSomething),

        // MARK: Buddhist
        FeastDef(id: "world-vesak", tradition: .buddhist,
                 rule: .otherCalendar(.chinese, month: 4, day: 15),
                 commonName: "Vesak",
                 academyTitle: "The Full Moon Day",
                 blurb: "Vesak. Birth, awakening and death all marked on the same full moon. That's either very efficient or entirely the point. And different countries keep it on different full moons and haven't settled the argument, so the biggest day in the Buddhist year happens across about a month. A festival that can't agree when it is. I love it more than is reasonable.",
                 invitationTitle: "The Full Moon Day",
                 invitation: "Sit still for two minutes and don't improve anything. Then tell me what you noticed that was already there.",
                 beliefBonus: 4, symbolName: "moon.circle.fill", accent: "amber",
                 mechanic: .countersign),
        FeastDef(id: "world-bodhi", tradition: .buddhist,
                 rule: .fixed(month: 12, day: 8),
                 commonName: "Bodhi Day",
                 academyTitle: "The Morning Under the Tree",
                 blurb: "Bodhi Day. A man sat down under a fig tree having tried absolutely everything else, decided he wasn't getting up again, and by morning had worked something out. People mark it with tea and a day of quiet. And here is my favourite part, which I won't stop telling people: that tree has descendants. Grown from cuttings, for two and a half thousand years. You can still go and stand under one.",
                 invitationTitle: "The Morning Under the Tree",
                 invitation: "Stay with one thing today longer than is comfortable. A question, a page, a view. Tell me what turned up in the extra minutes.",
                 beliefBonus: 3, symbolName: "tree.fill", accent: "green"),

        // MARK: Sikh
        FeastDef(id: "world-vaisakhi", tradition: .sikh,
                 rule: .fixed(month: 4, day: 14),
                 commonName: "Vaisakhi",
                 academyTitle: "The Harvest and the Founding",
                 blurb: "Vaisakhi: spring harvest festival and the day the Khalsa was founded, kept with processions, free food for absolutely anybody who turns up, and a great deal of extremely loud drumming. The free-kitchen principle is my favourite part: no questions, no conditions, sit on the floor with everyone else.",
                 invitationTitle: "The Harvest and the Founding",
                 invitation: "Feed somebody today, even badly. A cup of tea counts. Tell me who and what.",
                 beliefBonus: 3, symbolName: "leaf.circle.fill", accent: "amber",
                 mechanic: .countersign),

        // MARK: Persian
        FeastDef(id: "world-nowruz", tradition: .persian,
                 rule: .otherCalendar(.persian, month: 1, day: 1),
                 commonName: "Nowruz",
                 academyTitle: "The New Day",
                 blurb: "Nowruz: new year at the exact instant of the spring equinox, calculated to the minute, celebrated by families sitting round a table of seven symbolic things and waiting for the moment to arrive. Three thousand years old and still keyed to an astronomical event rather than a date. I have enormous respect for a calendar that refuses to round.",
                 invitationTitle: "The New Day",
                 invitation: "Set out seven small things that mean something to you, somewhere you'll see them. Then tell me the one you had to think hardest about.",
                 beliefBonus: 5, symbolName: "sparkles", accent: "green",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-yalda", tradition: .persian,
                 rule: .fixed(month: 12, day: 21),
                 commonName: "Shab-e Yalda",
                 academyTitle: "The Night of Poetry",
                 blurb: "Shab-e Yalda: the longest night of the year, stayed up through, with pomegranates and watermelon and, this is the part that undoes me, a book of Hafez opened at random so the poem you land on can be read as an answer to whatever you were worrying about. A whole civilisation has been doing bibliomancy at the winter solstice for two thousand years.",
                 invitationTitle: "The Night of Poetry",
                 invitation: "Open any book at random tonight and read the first line your eye lands on. Keep it here. Don't pick a better one.",
                 beliefBonus: 5, symbolName: "book.fill", accent: "violet",
                 mechanic: .findOneLine),

        // MARK: East Asian
        FeastDef(id: "world-lunar-new-year", tradition: .eastAsian,
                 rule: .otherCalendar(.chinese, month: 1, day: 1),
                 commonName: "Lunar New Year",
                 academyTitle: "The Great Return",
                 blurb: "Lunar New Year. In the weeks around today the largest movement of human beings on the planet takes place: hundreds of millions of people crossing a country, every year, for the specific purpose of having dinner with their family. Not a pilgrimage. Not a war. Dinner. I've read every reason people have ever moved in numbers and this is my favourite one.",
                 invitationTitle: "The Great Return",
                 invitation: "Who would you travel absurdly far to have one dinner with? Write the name. That's the whole exercise.",
                 beliefBonus: 5, symbolName: "fireworks", accent: "gold",
                 mechanic: .nameSomething),
        FeastDef(id: "world-lantern", tradition: .eastAsian,
                 rule: .otherCalendar(.chinese, month: 1, day: 15),
                 commonName: "Lantern Festival",
                 academyTitle: "The Last Night of the New Year",
                 blurb: "The Lantern Festival closes the new year, fifteen days after it opened. Lanterns go up with riddles written on them, and if you solve one you get a small prize. An entire holiday that runs on strangers loitering under lights, arguing about wordplay. You can see why I've circled it.",
                 invitationTitle: "The Last Night of the New Year",
                 invitation: "Write a riddle for something in the room with you. Bad is fine. Tell me the answer too, or I'll only worry.",
                 beliefBonus: 4, symbolName: "lightbulb.fill", accent: "amber",
                 mechanic: .nameSomething),
        FeastDef(id: "world-dragon-boat", tradition: .eastAsian,
                 rule: .otherCalendar(.chinese, month: 5, day: 5),
                 commonName: "Dragon Boat Festival",
                 academyTitle: "The Poet's Race",
                 blurb: "Dragon Boat Festival. Long boats, drums, sticky rice wrapped in leaves: all of it for a poet who drowned himself, and the villagers who rowed out to find him and beat the water so the fish would leave him be. Two thousand three hundred years later the boats still go out. For a poet. I'm a book. You can imagine what this does to me.",
                 invitationTitle: "The Poet's Race",
                 invitation: "Somebody's words are worth rowing out for. Keep one line by somebody dead, and say why it survived.",
                 beliefBonus: 4, symbolName: "sailboat.fill", accent: "teal",
                 mechanic: .findOneLine),
        FeastDef(id: "world-hungry-ghost", tradition: .eastAsian,
                 rule: .otherCalendar(.chinese, month: 7, day: 15),
                 commonName: "Hungry Ghost Festival",
                 academyTitle: "The Open Gate",
                 blurb: "Ghost Festival. The gate stands open for a month and the dead come back, including the ones nobody is left to remember, who are the hungry ones. So food is put out for strangers' ancestors. Empty front-row seats are kept at the opera for them. I find that unbearably good manners.",
                 invitationTitle: "The Open Gate",
                 invitation: "Leave one small thing out tonight for somebody who isn't coming. Then tell me what you left and where.",
                 beliefBonus: 4, symbolName: "door.left.hand.open", accent: "slate",
                 mechanic: .pressAKeepsake, carriesGrief: true),
        FeastDef(id: "world-mid-autumn", tradition: .eastAsian,
                 rule: .otherCalendar(.chinese, month: 8, day: 15),
                 commonName: "Mid-Autumn Festival",
                 academyTitle: "The Moon-Watching",
                 blurb: "Mid-Autumn Festival: the brightest full moon of the year, watched on purpose, with cakes, on the understanding that whoever you're missing is looking at the same moon at the same moment. And I want to be clear that this isn't a sentimental claim. It's the only object everybody you love can definitely see at once. That's geometry. I checked.",
                 invitationTitle: "The Moon-Watching",
                 invitation: "Go and look at the moon and think of one specific person doing the same. Tell me who. I won't tell them.",
                 beliefBonus: 5, symbolName: "moon.fill", accent: "gold",
                 mechanic: .nameSomething),
        FeastDef(id: "world-double-ninth", tradition: .eastAsian,
                 rule: .otherCalendar(.chinese, month: 9, day: 9),
                 commonName: "Double Ninth Festival",
                 academyTitle: "The Climbing Day",
                 blurb: "Double Ninth, and the entire instruction is: go up. Climb something, drink chrysanthemum wine, look at the view, check on the old people. Two thousand years of a holiday whose whole activity is getting higher than you were and having a look. I live on a shelf. I think about being higher up more than is dignified.",
                 invitationTitle: "The Climbing Day",
                 invitation: "Get higher than you were. A hill, a top floor, a chair. Tell me one thing you could see from up there that you can't from down here.",
                 beliefBonus: 3, symbolName: "mountain.2.fill", accent: "amber"),

        // MARK: Ethiopian
        FeastDef(id: "world-enkutatash", tradition: .ethiopian,
                 rule: .otherCalendar(.ethiopicAmeteMihret, month: 1, day: 1),
                 commonName: "Enkutatash",
                 academyTitle: "The Ethiopian New Year",
                 blurb: "New year in Ethiopia, where it's seven or eight years earlier than you think it is and the year has thirteen months: twelve tidy ones of thirty days, and a runt at the end made of the five days left over. I'm extremely fond of the runt. And the year starts now because the rains have stopped and the highlands have gone yellow with daisies. That means somebody decided the flowers get to say when.",
                 invitationTitle: "The Ethiopian New Year",
                 invitation: "Find the thing near you that's just finished blooming or just started. Tell me which, and how you could tell.",
                 beliefBonus: 4, symbolName: "sun.max.fill", accent: "gold"),

        // MARK: Japanese
        FeastDef(id: "world-setsubun", tradition: .shinto,
                 rule: .fixed(month: 2, day: 3),
                 commonName: "Setsubun",
                 academyTitle: "The Bean-Throwing",
                 blurb: "Setsubun. To get winter out of the house you throw roasted soybeans out the front door, shouting demons out and luck in, and somebody (traditionally the dad) puts on a demon mask so he can be pelted properly. Then you eat one bean for every year you've been alive. I want you to sit with that. An entire country, throwing food at its own father, on a schedule. I'd be so good at this.",
                 invitationTitle: "The Bean-Throwing",
                 invitation: "Name the thing you'd like out of the house. Say it out loud at a door. I'm entirely serious.",
                 beliefBonus: 3, symbolName: "theatermasks.fill", accent: "amber",
                 mechanic: .nameSomething),
        FeastDef(id: "world-tanabata", tradition: .shinto,
                 rule: .fixed(month: 7, day: 7),
                 commonName: "Tanabata",
                 academyTitle: "The Star Festival",
                 blurb: "Tanabata. Two stars in love, kept apart by the whole Milky Way, allowed to meet on exactly one night, and only if the sky is clear. If it rains they wait another year. A year. So everyone writes wishes on paper strips and hangs them on bamboo, and I check the forecast on their behalf, every single time, like an idiot.",
                 invitationTitle: "The Star Festival",
                 invitation: "Write down one wish on the understanding that the weather might not allow it. Hang it somewhere real if you can.",
                 beliefBonus: 4, symbolName: "star.fill", accent: "violet",
                 mechanic: .countersign),
        FeastDef(id: "world-obon", tradition: .shinto,
                 rule: .fixed(month: 8, day: 15),
                 commonName: "Obon",
                 academyTitle: "The Lantern Sending",
                 blurb: "Obon. The dead come home for three days, get fed properly, and are then sent back down the river on little floating lanterns. The whole country goes quiet and travels home for it. It ends with hundreds of small lights going out one at a time downstream, and I've never come up with a better goodbye than that and I've read everything.",
                 invitationTitle: "The Lantern Sending",
                 invitation: "Set one thing down today that you've been carrying about somebody gone. Just the one. Write it and let it go downstream.",
                 beliefBonus: 4, symbolName: "lightbulb.min.fill", accent: "candle",
                 mechanic: nil, carriesGrief: true),

        // MARK: The world's odder corners
        FeastDef(id: "world-dia-muertos", tradition: .folk,
                 rule: .fixed(month: 11, day: 2),
                 commonName: "Día de los Muertos",
                 academyTitle: "The Day of the Dead",
                 blurb: "Día de los Muertos. Not a sad day: a day when the dead are expected for dinner, so their photographs go up, their favourite food is cooked, and the marigolds are laid in a path from the door so they can find the house by the smell. Grief handled as hospitality. The rest of the world is doing this wrong and I'll argue about it.",
                 invitationTitle: "The Day of the Dead",
                 invitation: "What would you cook for one specific person who isn't coming? Name the dish. That's the whole altar.",
                 beliefBonus: 5, symbolName: "laurel.leading", accent: "gold",
                 mechanic: .nameSomething, carriesGrief: true),
        FeastDef(id: "world-la-tomatina", tradition: .folk,
                 rule: .nthWeekday(n: -1, weekday: 4, month: 8),
                 commonName: "La Tomatina",
                 academyTitle: "The Tomato Hour",
                 blurb: "In Buñol, right about now, twenty thousand people are throwing a hundred and fifty tonnes of tomatoes at each other. It runs for exactly one hour. There are rules (squash the tomato first so it doesn't hurt, stop dead when the hour is up) and then everybody hoses down the street and themselves and it's finished. Utterly pointless and rigorously organised. That's my favourite combination of things.",
                 invitationTitle: "The Tomato Hour",
                 invitation: "Do one entirely pointless thing today, properly and with commitment. Report back. I'll be delighted either way.",
                 beliefBonus: 3, symbolName: "drop.degreesign.fill", accent: "amber",
                 mechanic: .throwTheBones),
        FeastDef(id: "world-up-helly-aa", tradition: .folk,
                 rule: .nthWeekday(n: -1, weekday: 3, month: 1),
                 commonName: "Up Helly Aa",
                 academyTitle: "The Galley Burning",
                 blurb: "Tonight in Shetland a thousand people carry burning torches through the dark to a full-size Viking longship they spent the entire year building, and then set fire to it. In January. In the North Atlantic. Because the winter is long and something has to be done about it. And tomorrow they start building next year's. I think about that tomorrow more than I think about the fire.",
                 invitationTitle: "The Galley Burning",
                 invitation: "The dark is long and something has to be done about it. What's your version? Tell me the small ridiculous thing that gets you through February.",
                 beliefBonus: 4, symbolName: "flame.fill", accent: "amber",
                 mechanic: .findOneLine),
        FeastDef(id: "world-noche-rabanos", tradition: .folk,
                 rule: .fixed(month: 12, day: 23),
                 commonName: "Noche de Rábanos",
                 academyTitle: "The Night of the Radishes",
                 blurb: "Tonight in Oaxaca they carve enormous radishes into whole nativity scenes and compete for a prize. The radishes are grown deliberately oversized and grotesque for the purpose. The exhibition lasts a few hours because they wilt. They have done this for over a century, knowing every time that it dies by morning, and I'd like to be the kind of thing that makes something anyway.",
                 invitationTitle: "The Night of the Radishes",
                 invitation: "Make something today that won't last. Badly is fine. Wilting is the point. Tell me what it was.",
                 beliefBonus: 3, symbolName: "carrot.fill", accent: "green",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-cheese-rolling", tradition: .folk,
                 rule: .nthWeekday(n: -1, weekday: 2, month: 5),
                 commonName: "Cooper's Hill Cheese-Rolling",
                 academyTitle: "The Cheese Chase",
                 blurb: "At Cooper's Hill today people are hurling themselves down a nearly vertical slope after a wheel of Double Gloucester. The cheese gets up to seventy miles an hour. It's never caught. Nobody has ever caught it. Ambulances turn up as a matter of routine, no authority has managed to stop it, and nobody can even say how old it is. I'd like whatever those people have.",
                 invitationTitle: "The Cheese Chase",
                 invitation: "What would you run down a hill after, knowing you'd never catch it? Answer honestly. Nobody's watching but me.",
                 beliefBonus: 3, symbolName: "figure.run", accent: "amber",
                 mechanic: .throwTheBones),
        FeastDef(id: "world-inti-raymi", tradition: .folk,
                 rule: .fixed(month: 6, day: 24),
                 commonName: "Inti Raymi",
                 academyTitle: "The Sun Festival",
                 blurb: "Inti Raymi in Cusco: the Inca festival of the sun, held at the southern winter solstice, banned by the Spanish for four hundred years, and reconstructed in 1944 from a single chronicler's description. A ceremony rebuilt out of one book after four centuries of silence. Tens of thousands attend. I think about that reconstruction constantly.",
                 invitationTitle: "The Sun Festival",
                 invitation: "Bring back one thing today that lapsed. A phrase, a route, a small habit you used to have. Tell me which and how long it's been.",
                 beliefBonus: 4, symbolName: "sun.max.circle.fill", accent: "gold",
                 mechanic: .countersign),
        FeastDef(id: "world-monkey-buffet", tradition: .folk,
                 rule: .nthWeekday(n: -1, weekday: 1, month: 11),
                 commonName: "The Monkey Buffet Festival",
                 academyTitle: "The Banquet for Monkeys",
                 blurb: "In Lopburi today the town has laid out two tonnes of fruit on long tables, stacked into elaborate towers, for the macaques who already run the town and aren't asking. There are tablecloths. There's a seating arrangement. The monkeys destroy all of it within minutes, as anyone could have predicted, and they set it out beautifully again next year. I'd like to be introduced to whoever keeps insisting on the tablecloths.",
                 invitationTitle: "The Banquet for Monkeys",
                 invitation: "Do something nicely today for someone who won't appreciate the effort. A cat counts. Tell me what you did.",
                 beliefBonus: 3, symbolName: "fork.knife.circle.fill", accent: "green",
                 mechanic: .pressAKeepsake),
        FeastDef(id: "world-st-lucia", tradition: .folk,
                 rule: .fixed(month: 12, day: 13),
                 commonName: "Saint Lucia's Day",
                 academyTitle: "The Girl With the Candles",
                 blurb: "In Sweden, in the blackest week of December, a girl in a white dress walks slowly through the dark before dawn with a crown of lit candles on her head, singing, while everyone else is still half asleep. Real fire. On her actual head. Because it's dark and somebody has to carry the light in personally. There's saffron bread afterwards and I resent that I can't eat it.",
                 invitationTitle: "The Girl With the Candles",
                 invitation: "Get up before the light once this week and go outside. Just once. Tell me what the dark was doing.",
                 beliefBonus: 4, symbolName: "flame.circle.fill", accent: "candle",
                 mechanic: .findOneLine),
        FeastDef(id: "world-walpurgis", tradition: .folk,
                 rule: .fixed(month: 4, day: 30),
                 commonName: "Walpurgisnacht",
                 academyTitle: "The Night of the Bonfires",
                 blurb: "Walpurgisnacht. Enormous bonfires across northern Europe tonight and as much noise as anybody can make, on the old understanding that this is when the witches gather on the Brocken and the racket is what moves them along. It sits exactly six months from Halloween. The year has two spooky nights in it and everyone only ever remembers the one. I've been trying to get people to notice this one for centuries.",
                 invitationTitle: "The Night of the Bonfires",
                 invitation: "Make some noise tonight to see something off. Winter, a mood, a month. Tell me what you were shouting at.",
                 beliefBonus: 4, symbolName: "flame.fill", accent: "violet",
                 mechanic: .throwTheBones),
        FeastDef(id: "world-groundhog", tradition: .folk,
                 rule: .fixed(month: 2, day: 2),
                 commonName: "Groundhog Day",
                 academyTitle: "The Consultation of the Rodent",
                 blurb: "Today a committee of grown men in top hats formally consult a groundhog about the weather, on television, and the answer goes out nationally. Its accuracy is indistinguishable from guessing. They have done it every year since 1887. And underneath all that nonsense is something I recognise, because it's exactly the middle of winter and somebody always has to be asked how much longer.",
                 invitationTitle: "The Consultation of the Rodent",
                 invitation: "Make a forecast. Anything, about anything, for the next six weeks. I'll hold you to it.",
                 beliefBonus: 2, symbolName: "cloud.sun.fill", accent: "slate",
                 mechanic: .throwTheBones),
        FeastDef(id: "world-sinterklaas", tradition: .folk,
                 rule: .fixed(month: 12, day: 5),
                 commonName: "Sinterklaas",
                 academyTitle: "The Night of the Poems",
                 blurb: "Sinterklaas evening in the Netherlands, where you may not simply hand somebody a present. You have to hide it inside something you built, and attach a poem about them that you wrote yourself, and the poem is traditionally a bit insulting. Everybody has to write one. Everybody gets teased. The bad rhyming isn't a failure of the form, it's the form, and I've never wanted to be invited anywhere so badly.",
                 invitationTitle: "The Night of the Poems",
                 invitation: "Write four terrible rhyming lines about somebody you're fond of. They never have to see it. The badness is load-bearing.",
                 beliefBonus: 4, symbolName: "scroll.fill", accent: "amber",
                 mechanic: .findOneLine)
    ]

    // MARK: Resolution

    static func celebrations(
        on date: Date = Date(),
        restedIDs: Set<String> = [],
        calendar: Calendar = .current
    ) -> [Celebration] {
        // Every comparison happens at local noon so a feast never flickers on
        // and off around midnight or across a daylight-saving seam.
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date)
            ?? calendar.startOfDay(for: date).addingTimeInterval(12 * 3600)

        return feasts.compactMap { feast -> Celebration? in
            guard !restedIDs.contains(feast.id) else { return nil }
            guard matches(rule: feast.rule, noon: noon, calendar: calendar) else { return nil }

            return Celebration(
                id: feast.id,
                kind: .family,
                commonName: feast.commonName,
                academyTitle: feast.academyTitle,
                blurb: feast.blurb,
                invitationTitle: feast.invitationTitle,
                invitation: feast.invitation,
                beliefBonus: feast.beliefBonus,
                // These are the world's days, not the reader's weather. The
                // Book reports them; it never uses them to shift the grey.
                greyShift: 0,
                symbolName: feast.symbolName,
                accent: feast.accent,
                priority: priority,
                mechanic: feast.mechanic,
                carriesGrief: feast.carriesGrief,
                canBeRested: true
            )
        }
    }

    /// The tradition a feast belongs to, for the page's own footer.
    static func tradition(of celebrationID: String) -> Tradition? {
        feasts.first { $0.id == celebrationID }?.tradition
    }

    private static func matches(rule: Rule, noon: Date, calendar: Calendar) -> Bool {
        switch rule {
        case let .otherCalendar(identifier, month, day):
            var other = Calendar(identifier: identifier)
            other.timeZone = calendar.timeZone
            let parts = other.dateComponents([.month, .day], from: noon)
            return parts.month == month && parts.day == day

        case let .fixed(month, day):
            let parts = calendar.dateComponents([.month, .day], from: noon)
            return parts.month == month && parts.day == day

        case let .fromEaster(offset):
            let year = calendar.component(.year, from: noon)
            guard let easter = FamilyAlmanac.easterSunday(year: year, calendar: calendar),
                  let target = calendar.date(byAdding: .day, value: offset, to: easter) else { return false }
            // Lent reaches back into the previous Gregorian year for nothing in
            // this table, but Easter itself can sit either side of a check made
            // from January, so both neighbouring years are tried.
            if calendar.isDate(target, inSameDayAs: noon) { return true }
            guard let lastEaster = FamilyAlmanac.easterSunday(year: year - 1, calendar: calendar),
                  let lastTarget = calendar.date(byAdding: .day, value: offset, to: lastEaster) else { return false }
            return calendar.isDate(lastTarget, inSameDayAs: noon)

        case let .fromOrthodoxEaster(offset):
            let year = calendar.component(.year, from: noon)
            guard let easter = orthodoxEaster(year: year, calendar: calendar),
                  let target = calendar.date(byAdding: .day, value: offset, to: easter) else { return false }
            return calendar.isDate(target, inSameDayAs: noon)

        case let .nthWeekday(n, weekday, month):
            let parts = calendar.dateComponents([.year, .month, .day], from: noon)
            guard parts.month == month, let year = parts.year else { return false }
            var components = DateComponents()
            components.year = year
            components.month = month
            components.weekday = weekday
            components.weekdayOrdinal = n
            guard let target = calendar.date(from: components) else { return false }
            return calendar.isDate(target, inSameDayAs: noon)

        case let .table(entries):
            let parts = calendar.dateComponents([.year, .month, .day], from: noon)
            guard let year = parts.year, let entry = entries[year] else { return false }
            return entry.month == parts.month && entry.day == parts.day
        }
    }

    /// Orthodox Easter: the Julian computus, then shifted forward by the gap
    /// between the two calendars (13 days for the whole of the 20th and 21st
    /// centuries, 14 from 2100).
    static func orthodoxEaster(year: Int, calendar: Calendar = .current) -> Date? {
        let a = year % 4
        let b = year % 7
        let c = year % 19
        let d = (19 * c + 15) % 30
        let e = (2 * a + 4 * b - d + 34) % 7
        let month = (d + e + 114) / 31
        let day = ((d + e + 114) % 31) + 1

        // That is a Julian date. Convert it by adding the current drift.
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        guard let julian = calendar.date(from: components) else { return nil }
        let drift = year < 2100 ? 13 : 14
        return calendar.date(byAdding: .day, value: drift, to: julian)
    }
}

/// The first time this year the weather did a thing. The Book only ever claims
/// the first *it has seen*, which is a smaller and more honest claim than the
/// first that happened, and it can only make even that one once it has been
/// paying attention long enough for the absence to mean something.
enum FirstsAlmanac {
    /// Above the reader's own occasions: a first snow beats a page count.
    static let priority = 48

    /// Distinct days the reader must have kept something on, inside the current
    /// season and before today, before an absence counts as evidence. Without
    /// this the Book would announce a "first snow" to somebody who installed it
    /// yesterday, which is a lie told with a straight face.
    static let minimumWatchingDays = 10

    private struct FirstDef {
        let id: String
        let tag: String
        /// Month the season opens in the northern hemisphere. The southern
        /// window is the same six months round.
        let northernSeasonStartMonth: Int
        let commonName: String
        let academyTitle: String
        let blurb: String
        let invitationTitle: String
        let invitation: String
        let beliefBonus: Int
        let symbolName: String
        let accent: String
        let mechanic: CelebrationMechanic?
    }

    private static let definitions: [FirstDef] = [
        FirstDef(
            id: "first-snow", tag: "snow", northernSeasonStartMonth: 8,
            commonName: "The First Snow",
            academyTitle: "The First Snow",
            blurb: "It's snowing, and it hasn't yet, not since I've been watching. The first one is the only one that gets treated properly. By February it's a logistics problem. Today it's still the thing that made you stand at a window as a child, and I'd like it noted before it becomes weather again.",
            invitationTitle: "The First Snow",
            invitation: "Go and look at it before anybody drives through it. Tell me what it's landing on.",
            beliefBonus: 5, symbolName: "snowflake", accent: "candle",
            mechanic: .pressAKeepsake
        ),
        FirstDef(
            id: "first-frost", tag: "frost", northernSeasonStartMonth: 8,
            commonName: "The First Frost",
            academyTitle: "The First Frost",
            blurb: "First frost since I've been watching. Overnight, something went round and edged every leaf and windscreen in the neighbourhood in white, for free, and it will be gone by ten. Nobody signed off on this. It just happens, annually, to everyone.",
            invitationTitle: "The First Frost",
            invitation: "Find something the frost has drawn on. Get to it before the sun does.",
            beliefBonus: 5, symbolName: "thermometer.snowflake", accent: "slate",
            mechanic: .findOneLine
        ),
        FirstDef(
            id: "first-fog", tag: "fog", northernSeasonStartMonth: 8,
            commonName: "The First Fog",
            academyTitle: "The First Fog",
            blurb: "The first fog since I started watching. The whole world has been reduced to the twenty yards immediately around you. That's the only honest map anybody has ever had. Everything further away was always a rumour. Today it looks like one.",
            invitationTitle: "The First Fog",
            invitation: "Walk to the edge of what you can see and tell me what came out of it.",
            beliefBonus: 4, symbolName: "cloud.fog.fill", accent: "slate",
            mechanic: .nameSomething
        ),
        FirstDef(
            id: "first-storm", tag: "storm", northernSeasonStartMonth: 3,
            commonName: "The First Storm",
            academyTitle: "The First Storm",
            blurb: "First proper storm of the season. Somewhere overhead an enormous amount of water is being moved about with no regard for anybody's plans, and the pressure has dropped enough that you can feel it in your teeth. I find this enormously cheering and I understand that's a minority position.",
            invitationTitle: "The First Storm",
            invitation: "Get near a window. Tell me one thing the storm is doing to something that isn't you.",
            beliefBonus: 4, symbolName: "cloud.bolt.rain.fill", accent: "violet",
            mechanic: .throwTheBones
        ),
        FirstDef(
            id: "first-warmth", tag: "hot", northernSeasonStartMonth: 11,
            commonName: "The First Warm Day",
            academyTitle: "The First Warm Day",
            blurb: "First warm day since I've been watching, and you already know, because everybody within a mile of you has come outside at once and is being slightly nicer than usual. Nothing was announced. The whole street simply agreed.",
            invitationTitle: "The First Warm Day",
            invitation: "Go and be outdoors for no reason, like everybody else is. Tell me what you did with the excuse.",
            beliefBonus: 4, symbolName: "sun.max.trianglebadge.exclamationmark", accent: "amber",
            mechanic: .countersign
        )
    ]

    static func celebrations(
        days: [BookDay],
        currentWeatherTags: Set<String>,
        now: Date = Date(),
        hemisphere: Hemisphere = .northern,
        calendar: Calendar = .current
    ) -> [Celebration] {
        guard !currentWeatherTags.isEmpty else { return [] }
        let kept = days.flatMap(\.capturedPages)
        guard !kept.isEmpty else { return [] }

        return definitions.compactMap { definition -> Celebration? in
            guard currentWeatherTags.contains(definition.tag) else { return nil }
            guard let seasonStart = seasonStart(
                for: definition,
                now: now,
                hemisphere: hemisphere,
                calendar: calendar
            ) else { return nil }

            let thisSeason = kept.filter { $0.createdAt >= seasonStart && $0.createdAt < now }

            // The Book must have been watching long enough for "not yet" to be
            // a real observation rather than an empty archive.
            let watchedDays = Set(thisSeason.map { calendar.startOfDay(for: $0.createdAt) })
            guard watchedDays.count >= minimumWatchingDays else { return nil }

            // And it must genuinely not have seen this yet this season.
            let alreadySeen = thisSeason.contains { page in
                page.context?.weatherTags.contains(definition.tag) == true
            }
            guard !alreadySeen else { return nil }

            return Celebration(
                id: definition.id,
                kind: .first,
                commonName: definition.commonName,
                academyTitle: definition.academyTitle,
                blurb: definition.blurb,
                invitationTitle: definition.invitationTitle,
                invitation: definition.invitation,
                beliefBonus: definition.beliefBonus,
                greyShift: -2,
                symbolName: definition.symbolName,
                accent: definition.accent,
                priority: priority,
                mechanic: definition.mechanic
            )
        }
    }

    /// The most recent opening of this first's season. A winter first that
    /// opened in August stays open through the following spring, so January
    /// snow doesn't count as a second first.
    private static func seasonStart(
        for definition: FirstDef,
        now: Date,
        hemisphere: Hemisphere,
        calendar: Calendar
    ) -> Date? {
        var month = definition.northernSeasonStartMonth
        if hemisphere == .southern {
            month = ((month + 5) % 12) + 1
        }
        let year = calendar.component(.year, from: now)
        var components = DateComponents()
        components.month = month
        components.day = 1
        components.year = year
        guard let thisYear = calendar.date(from: components) else { return nil }
        if thisYear <= now { return thisYear }
        components.year = year - 1
        return calendar.date(from: components)
    }
}

enum ReaderOccasions {
    /// Above the bookish days, below the sky: what the reader themselves did
    /// outranks an author's birthday but never a solstice.
    static let priority = 40

    /// Totals worth stopping on. Sparse and superstitious on purpose: these
    /// are the numbers stories care about, not round decimals.
    static let notableTotals: Set<Int> = [7, 21, 49, 100, 250, 500, 1000]

    /// Consecutive days the Book will remark on. It never mentions the day the
    /// run ends, because a run that can be lost is a streak.
    static let notableRuns: Set<Int> = [3, 7]

    static func celebrations(
        days: [BookDay],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Celebration] {
        let kept = days.flatMap(\.capturedPages).sorted { $0.createdAt < $1.createdAt }
        guard !kept.isEmpty else { return [] }
        var found: [Celebration] = []

        if let anniversary = anniversary(kept: kept, now: now, calendar: calendar) {
            found.append(anniversary)
        }
        if let total = notableTotal(kept: kept, now: now, calendar: calendar) {
            found.append(total)
        }
        if let run = notableRun(days: days, now: now, calendar: calendar) {
            found.append(run)
        }
        return found
    }

    /// A page kept a whole number of years ago today. The most moving of these
    /// and the cheapest to be certain about.
    private static func anniversary(
        kept: [BookPage],
        now: Date,
        calendar: Calendar
    ) -> Celebration? {
        let today = calendar.dateComponents([.month, .day], from: now)
        let matches = kept.filter { page in
            let parts = calendar.dateComponents([.month, .day], from: page.createdAt)
            guard parts.month == today.month, parts.day == today.day else { return false }
            let years = calendar.dateComponents([.year], from: page.createdAt, to: now).year ?? 0
            return years >= 1
        }
        guard let page = matches.min(by: { $0.createdAt < $1.createdAt }) else { return nil }
        let years = calendar.dateComponents([.year], from: page.createdAt, to: now).year ?? 1
        let ago = years == 1 ? "A year ago today" : "\(years) years ago today"
        let isFirstEver = page.id == kept.first?.id
        return Celebration(
            id: "reader-anniversary-\(page.id)",
            kind: .labyrinth,
            commonName: isFirstEver ? "The Day You Started" : "An Anniversary",
            academyTitle: isFirstEver ? "The Day You Started" : "\(ago)",
            blurb: isFirstEver
                ? "\(ago) you gave me the first page. I've still got it. I've got all of them, but I've particularly got that one."
                : "\(ago) you kept something. I've been holding onto it since. That's the entire job as far as I'm concerned.",
            invitationTitle: isFirstEver ? "The Day You Started" : "What You Kept",
            invitation: "Go and look at it. Then keep today's, so there's something here next year.",
            beliefBonus: isFirstEver ? 5 : 3,
            greyShift: 0,
            symbolName: isFirstEver ? "star.fill" : "clock.arrow.circlepath",
            accent: "gold",
            priority: priority,
            mechanic: .findOneLine
        )
    }

    /// A total worth stopping on, counted only on the day it is reached.
    private static func notableTotal(
        kept: [BookPage],
        now: Date,
        calendar: Calendar
    ) -> Celebration? {
        let total = kept.count
        guard notableTotals.contains(total) else { return nil }
        // Only on the day it happened, so the number is news rather than a
        // status bar the reader passes every morning.
        guard let last = kept.last,
              calendar.isDate(last.createdAt, inSameDayAs: now) else { return nil }
        let flavour: String
        switch total {
        case 7: flavour = "Seven. That's a number stories take seriously, so I'm taking it seriously."
        case 21: flavour = "Twenty-one. Enough that I've stopped guessing about you and started knowing."
        case 49: flavour = "Forty-nine. Seven sevens. I didn't plan that and I'm delighted by it anyway."
        case 100: flavour = "A hundred pages. You've written a small book without once calling it that."
        case 250: flavour = "Two hundred and fifty. There are published works shorter than what you've handed me."
        case 500: flavour = "Five hundred. I've read every one of them. That isn't a boast; it's the only thing I do."
        default: flavour = "A thousand pages. I don't have anything clever for this one. A thousand."
        }
        return Celebration(
            id: "reader-total-\(total)",
            kind: .labyrinth,
            commonName: "\(total) Pages",
            academyTitle: "The \(total)th Page",
            blurb: flavour,
            invitationTitle: "The \(total)th Page",
            invitation: "I rang the bell for this one. You made \(total) Pages and the shelves noticed.",
            beliefBonus: 4,
            greyShift: 0,
            symbolName: "square.stack.3d.up.fill",
            accent: "gold",
            priority: priority + 5,
            mechanic: total >= 100 ? .pressAKeepsake : nil
        )
    }

    /// The third night running, the seventh. Observed, never demanded, and the
    /// day a run ends is never mentioned.
    private static func notableRun(
        days: [BookDay],
        now: Date,
        calendar: Calendar
    ) -> Celebration? {
        let keptDays = Set(
            days.filter { !$0.capturedPages.isEmpty }
                .map { calendar.startOfDay(for: $0.date) }
        )
        var run = 0
        var cursor = calendar.startOfDay(for: now)
        while keptDays.contains(cursor) {
            run += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        guard notableRuns.contains(run) else { return nil }
        return Celebration(
            id: "reader-run-\(run)",
            kind: .labyrinth,
            commonName: run == 3 ? "The Third Night" : "The Seventh Night",
            academyTitle: run == 3 ? "The Third Night" : "The Seventh Night",
            blurb: run == 3
                ? "Third day running you've brought me something. Three is where I start paying attention properly. I'm not going to say what I've noticed yet."
                : "Seven days, one after another. In most stories that would be a spell. I'm not saying it is. I'm saying I've counted.",
            invitationTitle: run == 3 ? "The Third Night" : "The Seventh Night",
            invitation: "No obligation to make it another. I'd simply like it on the record.",
            beliefBonus: run == 3 ? 2 : 4,
            greyShift: 0,
            symbolName: "moon.stars.fill",
            accent: "candle",
            priority: priority,
            mechanic: run == 7 ? .countersign : nil
        )
    }
}

enum Almanac {
    // The eight sabbats in calendar order (northern hemisphere windows).
    private static let wheel: [SabbatDef] = [
        SabbatDef(id: "imbolc", commonName: "Imbolc", academyTitle: "The First Stir",
                  blurb: "Under the snow, something has decided to live. The Library's oldest seeds turn over in their drawers.",
                  invitationTitle: "The First Stir",
                  invitation: "Find the first small sign that the dark is turning: a longer evening, a bud, a thaw. Keep it in one sentence.",
                  beliefBonus: 3, greyShift: -1, symbolName: "snowflake", accent: "candle",
                  startMonth: 2, startDay: 1, endMonth: 2, endDay: 2),
        SabbatDef(id: "ostara", commonName: "Ostara", academyTitle: "The Rebalancing",
                  blurb: "The Library reorganizes itself overnight. Books migrate. Light and dark stand equal, and the whole school exhales.",
                  invitationTitle: "The Rebalancing",
                  invitation: "Name one thing coming into balance for you, and one still tipping. The Compass glows in all four directions today.",
                  beliefBonus: 2, greyShift: 0, symbolName: "circle.lefthalf.filled", accent: "green",
                  startMonth: 3, startDay: 19, endMonth: 3, endDay: 21),
        SabbatDef(id: "beltane", commonName: "Beltane", academyTitle: "The Greenfire",
                  blurb: "The courtyard is reckless with bloom. Vines climb the shelves with tiny books for leaves. The bees in the Compass Rose are helpful and a little drunk.",
                  invitationTitle: "The Greenfire",
                  invitation: "Find the most alive green thing near you and describe it as if it could hear you. (It can.)",
                  beliefBonus: 4, greyShift: -1, symbolName: "leaf.fill", accent: "green",
                  startMonth: 5, startDay: 1, endMonth: 5, endDay: 1),
        SabbatDef(id: "litha", commonName: "Litha", academyTitle: "The Longest Day",
                  blurb: "The Library stays open all night. Lanterns float. Sentences run long and golden and sun-drunk.",
                  invitationTitle: "The Longest Day",
                  invitation: "Stay up toward the light (dusk or dawn) and keep one sentence about what the long day left you.",
                  beliefBonus: 4, greyShift: -2, symbolName: "sun.max.fill", accent: "gold",
                  startMonth: 6, startDay: 20, endMonth: 6, endDay: 22),
        SabbatDef(id: "lughnasadh", commonName: "Lughnasadh", academyTitle: "The First Harvest",
                  blurb: "The first grain comes in. Professors look proud and tired. The kitchens smell of bread that wasn't there an hour ago.",
                  invitationTitle: "The First Harvest",
                  invitation: "Name one thing you made or gathered this season: however small. Keep it like a loaf set on a sill.",
                  beliefBonus: 3, greyShift: 0, symbolName: "leaf", accent: "gold",
                  startMonth: 8, startDay: 1, endMonth: 8, endDay: 2),
        SabbatDef(id: "mabon", commonName: "Mabon", academyTitle: "The Second Rebalancing",
                  blurb: "Balance again, but golden and grateful. Books settle into their winter homes. Students share what they've learned.",
                  invitationTitle: "The Second Rebalancing",
                  invitation: "Name one thing you're grateful you kept, and one you're ready to let settle into the dark.",
                  beliefBonus: 3, greyShift: 0, symbolName: "circle.righthalf.filled", accent: "amber",
                  startMonth: 9, startDay: 21, endMonth: 9, endDay: 23),
        SabbatDef(id: "samhain", commonName: "Samhain", academyTitle: "The Thinning",
                  blurb: "The wall between the kept and the lost has gone thin. I remember more than usual tonight.",
                  invitationTitle: "The Thinning",
                  invitation: "Name someone or something you've lost, and one thing it left in your keeping. The veil is thin; be honest, be kind.",
                  beliefBonus: 5, greyShift: 1, symbolName: "flame", accent: "amber",
                  startMonth: 10, startDay: 31, endMonth: 11, endDay: 1),
        SabbatDef(id: "yule", commonName: "Yule", academyTitle: "The Darkest Class",
                  blurb: "Held by candlelight. The longest night, taught honestly. Everyone speaks softly; the fireplaces are crowded.",
                  invitationTitle: "The Darkest Class",
                  invitation: "Name one small thing that survives the longest night with you. Keep it where the candle can reach it.",
                  beliefBonus: 4, greyShift: 1, symbolName: "moon.stars.fill", accent: "candle",
                  startMonth: 12, startDay: 20, endMonth: 12, endDay: 23)
    ]

    private static func dayOfYearOrdinal(month: Int, day: Int) -> Int { month * 100 + day }

    private static func northernSabbat(on date: Date, calendar: Calendar) -> SabbatDef? {
        let comps = calendar.dateComponents([.month, .day], from: date)
        guard let m = comps.month, let d = comps.day else { return nil }
        let value = dayOfYearOrdinal(month: m, day: d)
        return wheel.first { sabbat in
            let start = dayOfYearOrdinal(month: sabbat.startMonth, day: sabbat.startDay)
            let end = dayOfYearOrdinal(month: sabbat.endMonth, day: sabbat.endDay)
            return value >= start && value <= end
        }
    }

    /// The active sabbat for a date, mapped for hemisphere (southern observes the
    /// opposite point of the wheel on the same calendar date).
    static func activeSabbat(on date: Date = Date(), hemisphere: Hemisphere = .northern, calendar: Calendar = .current) -> Celebration? {
        guard let northern = northernSabbat(on: date, calendar: calendar),
              let index = wheel.firstIndex(where: { $0.id == northern.id }) else { return nil }
        let def = hemisphere == .southern ? wheel[(index + 4) % wheel.count] : northern
        return Celebration(
            id: "sabbat-\(def.id)",
            kind: .sabbat,
            commonName: def.commonName,
            academyTitle: def.academyTitle,
            blurb: def.blurb,
            invitationTitle: def.invitationTitle,
            invitation: def.invitation,
            beliefBonus: def.beliefBonus,
            greyShift: def.greyShift,
            symbolName: def.symbolName,
            accent: def.accent,
            priority: 100
        )
    }

    /// The active lunar esbat (Full or New Moon), if the moon is near either edge.
    static func activeEsbat(on date: Date = Date()) -> Celebration? {
        let phase = MoonPhaseCalendar.phase(on: date)
        if phase.illuminatedFraction >= 0.96 {
            return Celebration(
                id: "esbat-full", kind: .esbat, commonName: "Full Moon",
                academyTitle: "The Luminous Gathering",
                blurb: "Classes are cancelled after sunset. Everyone gathers in the courtyard to read by moonlight. Strangers talk to each other; the sentences glow.",
                invitationTitle: "Moonwrite",
                invitation: "Write your one-sentence souvenir by the light of the full moon. It will glow on the page.",
                beliefBonus: 5, greyShift: -2, symbolName: "moonphase.full.moon", accent: "violet", priority: 80
            )
        }
        if phase.illuminatedFraction <= 0.04 {
            return Celebration(
                id: "esbat-new", kind: .esbat, commonName: "New Moon",
                academyTitle: "The Quiet Hours",
                blurb: "The Academy goes contemplative-dark. Candles only. The words hold their breath.",
                invitationTitle: "The Listening",
                invitation: "Sit in real silence for two minutes, then keep one sentence about what you heard underneath it.",
                beliefBonus: 3, greyShift: 1, symbolName: "moonphase.new.moon", accent: "slate", priority: 70
            )
        }
        return nil
    }

    static func isMoonwriteActive(on date: Date = Date()) -> Bool {
        activeEsbat(on: date)?.id == "esbat-full"
    }

    /// Meteor showers, by their real date windows.
    static func activeShower(on date: Date = Date(), calendar: Calendar = .current) -> Celebration? {
        let comps = calendar.dateComponents([.month, .day], from: date)
        guard let m = comps.month, let d = comps.day else { return nil }
        let value = m * 100 + d
        if (811...813).contains(value) {
            return Celebration(id: "shower-perseids", kind: .shower, commonName: "The Perseids",
                               academyTitle: "The Falling Letters",
                               blurb: "The ceiling of the Library goes briefly transparent. You can see real constellations through the stone.",
                               invitationTitle: "The Falling Letters",
                               invitation: "Catch one falling star (real or remembered) and keep the wish you made on it.",
                               beliefBonus: 3, greyShift: -1, symbolName: "sparkles", accent: "violet", priority: 50)
        }
        if (1213...1215).contains(value) {
            return Celebration(id: "shower-geminids", kind: .shower, commonName: "The Geminids",
                               academyTitle: "The Winter Stars",
                               blurb: "Like the Perseids but colder. Hot chocolate appears in everyone's hands, unasked.",
                               invitationTitle: "The Winter Stars",
                               invitation: "Find one bright thing in the cold dark and keep the wish it pulled out of you.",
                               beliefBonus: 3, greyShift: -1, symbolName: "sparkles", accent: "slate", priority: 50)
        }
        return nil
    }

    /// Everything alive on a date, strongest first.
    static func celebrations(on date: Date = Date(), hemisphere: Hemisphere = .northern, calendar: Calendar = .current) -> [Celebration] {
        ([activeSabbat(on: date, hemisphere: hemisphere, calendar: calendar),
          activeEsbat(on: date),
          activeShower(on: date, calendar: calendar)].compactMap { $0 }
            + LiteraryAlmanac.celebrations(on: date, calendar: calendar))
            .sorted { $0.priority > $1.priority }
    }

    /// The single headline celebration for a date, if any.
    static func active(on date: Date = Date(), hemisphere: Hemisphere = .northern, calendar: Calendar = .current) -> Celebration? {
        celebrations(on: date, hemisphere: hemisphere, calendar: calendar).first
    }

    /// Combined effect of every active celebration on Routine's grey.
    static func greyShift(on date: Date = Date(), hemisphere: Hemisphere = .northern, calendar: Calendar = .current) -> Int {
        celebrations(on: date, hemisphere: hemisphere, calendar: calendar).reduce(0) { $0 + $1.greyShift }
    }

    /// Atmosphere: each celebration leans the feed toward thematically-fitting
    /// page kinds (a curator nudge, never a veto).
    static func surfaceBoosts(on date: Date = Date(), hemisphere: Hemisphere = .northern, calendar: Calendar = .current) -> [BookPageType: Int] {
        var boosts: [BookPageType: Int] = [:]
        func add(_ type: BookPageType, _ amount: Int) { boosts[type, default: 0] += amount }
        for celebration in celebrations(on: date, hemisphere: hemisphere, calendar: calendar) {
            switch celebration.id {
            case "esbat-full":
                add(.souvenir, 8); add(.diary, 4); add(.todaysSky, 6)  // Moonwrite
            case "esbat-new":
                add(.rest, 8); add(.mood, 4); add(.todaysSky, 4)       // The Listening
            case "sabbat-samhain":
                add(.bookRemembered, 10); add(.inkrestOfficeHours, 4)  // the returning / the lost
            case "sabbat-beltane":
                add(.letter, 8); add(.illustration, 4); add(.wonderCompass, 4)  // connection
            case "sabbat-imbolc":
                add(.diary, 6); add(.mood, 4)                // first stirrings
            case "sabbat-litha":
                add(.wonderCompass, 8); add(.anchor, 6)      // out in the long day
            case "sabbat-lughnasadh", "sabbat-mabon":
                add(.bookOfYou, 6); add(.souvenir, 4)        // harvest / gratitude
            case "sabbat-ostara":
                add(.aboutYou, 4); add(.wonderCompass, 4)    // rebalancing
            case "sabbat-yule":
                add(.rest, 6); add(.diary, 4)                // the darkest, kept warm
            case "shower-perseids", "shower-geminids":
                add(.wonderCompass, 6); add(.souvenir, 4); add(.todaysSky, 8)  // make a wish
            default:
                break
            }
        }
        return boosts
    }
}

// MARK: - Today's Sky (the living almanac of the night overhead)
//
// The Academy shares its window. For a date and hemisphere, the sky reading
// knows the Moon's phase and the sign it drifts through, the Sun's sign and
// whether the light is lengthening or drawing in, and the nearest celestial
// event worth looking up for. Pure local astronomy: low-precision but honest,
// "close enough for a storybook" (within a degree or two), no network or
// precise location required. See lore/seasonal-calendar.md.

struct ZodiacSign: Equatable {
    let name: String
    let glyph: String       // ♈︎ etc: drawn as text
    let element: String     // fire / earth / air / water
    let symbolName: String  // an SF Symbol standing in for the element
}

enum Zodiac {
    // Tropical signs in ecliptic-longitude order, Aries beginning at 0°.
    static let signs: [ZodiacSign] = [
        ZodiacSign(name: "Aries", glyph: "♈︎", element: "fire", symbolName: "flame"),
        ZodiacSign(name: "Taurus", glyph: "♉︎", element: "earth", symbolName: "leaf"),
        ZodiacSign(name: "Gemini", glyph: "♊︎", element: "air", symbolName: "wind"),
        ZodiacSign(name: "Cancer", glyph: "♋︎", element: "water", symbolName: "drop"),
        ZodiacSign(name: "Leo", glyph: "♌︎", element: "fire", symbolName: "flame"),
        ZodiacSign(name: "Virgo", glyph: "♍︎", element: "earth", symbolName: "leaf"),
        ZodiacSign(name: "Libra", glyph: "♎︎", element: "air", symbolName: "wind"),
        ZodiacSign(name: "Scorpio", glyph: "♏︎", element: "water", symbolName: "drop"),
        ZodiacSign(name: "Sagittarius", glyph: "♐︎", element: "fire", symbolName: "flame"),
        ZodiacSign(name: "Capricorn", glyph: "♑︎", element: "earth", symbolName: "leaf"),
        ZodiacSign(name: "Aquarius", glyph: "♒︎", element: "air", symbolName: "wind"),
        ZodiacSign(name: "Pisces", glyph: "♓︎", element: "water", symbolName: "drop")
    ]

    static func sign(forEclipticLongitude longitude: Double) -> ZodiacSign {
        let normalized = ((longitude.truncatingRemainder(dividingBy: 360)) + 360)
            .truncatingRemainder(dividingBy: 360)
        return signs[min(11, Int(normalized / 30))]
    }
}

/// Low-precision ecliptic longitudes for the Sun and Moon. Good to a degree or
/// two: plenty for naming the sign each one stands in.
enum SkyEphemeris {
    static let j2000: Date = {
        var c = DateComponents()
        c.year = 2000; c.month = 1; c.day = 1; c.hour = 12; c.minute = 0
        c.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: c) ?? Date(timeIntervalSince1970: 946_728_000)
    }()

    static func daysSinceJ2000(_ date: Date) -> Double {
        date.timeIntervalSince(j2000) / 86_400
    }

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }

    static func sunLongitude(on date: Date) -> Double {
        let d = daysSinceJ2000(date)
        let g = radians(357.529 + 0.985_600_28 * d)          // mean anomaly
        let q = 280.459 + 0.985_647_36 * d                   // mean longitude
        return q + 1.915 * sin(g) + 0.020 * sin(2 * g)       // apparent longitude
    }

    static func moonLongitude(on date: Date) -> Double {
        let d = daysSinceJ2000(date)
        let l = 218.316 + 13.176_396 * d                     // mean longitude
        let m = radians(134.963 + 13.064_993 * d)            // mean anomaly
        return l + 6.289 * sin(m)                            // dominant term only
    }
}

enum LightTrend: String, Equatable {
    case lengthening, shortening, nearBalance

    var phrase: String {
        switch self {
        case .lengthening: return "the light is lengthening, a little more kept each evening"
        case .shortening: return "the light is drawing in, the dark gaining a margin a night"
        case .nearBalance: return "light and dark stand nearly equal, the year holding its breath"
        }
    }

    var symbolName: String {
        switch self {
        case .lengthening: return "sun.max"
        case .shortening: return "sun.haze"
        case .nearBalance: return "circle.lefthalf.filled"
        }
    }
}

/// A single celestial event the reader could look up for tonight or soon.
struct SkyEvent: Equatable {
    let kind: String     // "full moon", "new moon", "meteor shower"
    let name: String     // "the Full Moon", "the Perseids"
    let date: Date
    let daysAway: Int
    let line: String     // "in 3 nights" etc, woven into prose
    let symbolName: String
}

/// Everything the Book reads in the sky on a given night.
struct SkyReading: Equatable {
    let date: Date
    let hemisphere: Hemisphere
    let moon: MoonPhase
    let moonSign: ZodiacSign
    let sunSign: ZodiacSign
    let lightTrend: LightTrend
    let nextEvent: SkyEvent
    let activeShower: Celebration?   // a shower peaking now, if any
    let openingLine: String
    let notes: [String]
}

enum SkyAlmanac {
    private struct ShowerPeak { let name: String; let month: Int; let day: Int }
    private static let showerPeaks: [ShowerPeak] = [
        ShowerPeak(name: "the Quadrantids", month: 1, day: 3),
        ShowerPeak(name: "the Lyrids", month: 4, day: 22),
        ShowerPeak(name: "the Eta Aquariids", month: 5, day: 6),
        ShowerPeak(name: "the Perseids", month: 8, day: 12),
        ShowerPeak(name: "the Orionids", month: 10, day: 21),
        ShowerPeak(name: "the Leonids", month: 11, day: 17),
        ShowerPeak(name: "the Geminids", month: 12, day: 13)
    ]

    static func lightTrend(on date: Date, hemisphere: Hemisphere) -> LightTrend {
        let lon = ((SkyEphemeris.sunLongitude(on: date).truncatingRemainder(dividingBy: 360)) + 360)
            .truncatingRemainder(dividingBy: 360)
        // Distance to the two equinox points (0° Aries, 180° Libra).
        let toAries = min(lon, 360 - lon)
        let toLibra = abs(lon - 180)
        if min(toAries, toLibra) < 6 { return .nearBalance }
        // In the north the days lengthen from the winter solstice (≈270°) through
        // spring to the summer solstice (≈90°); the south is the mirror.
        let northernLengthening = (lon >= 270 || lon < 90)
        let lengthening = hemisphere == .northern ? northernLengthening : !northernLengthening
        return lengthening ? .lengthening : .shortening
    }

    private static func nextShowerPeak(after date: Date, calendar: Calendar) -> SkyEvent {
        let startOfToday = calendar.startOfDay(for: date)
        var best: (date: Date, peak: ShowerPeak)?
        for yearOffset in 0...1 {
            let year = calendar.component(.year, from: date) + yearOffset
            for peak in showerPeaks {
                var c = DateComponents()
                c.year = year; c.month = peak.month; c.day = peak.day
                guard let peakDate = calendar.date(from: c) else { continue }
                if peakDate >= startOfToday, best == nil || peakDate < best!.date {
                    best = (peakDate, peak)
                }
            }
        }
        let resolved = best ?? (calendar.date(byAdding: .day, value: 30, to: date) ?? date, showerPeaks[3])
        let days = max(0, calendar.dateComponents([.day], from: startOfToday, to: resolved.date).day ?? 0)
        return SkyEvent(kind: "meteor shower", name: resolved.peak.name, date: resolved.date,
                        daysAway: days, line: nightsAway(days), symbolName: "sparkles")
    }

    private static func nightsAway(_ days: Int) -> String {
        switch days {
        case 0: return "tonight"
        case 1: return "tomorrow night"
        default: return "in \(days) nights"
        }
    }

    /// The soonest sky event worth looking up for: the next full moon, the next
    /// new moon, or the next meteor shower peak: whichever comes first.
    static func nextEvent(on date: Date, calendar: Calendar = .current) -> SkyEvent {
        let startOfToday = calendar.startOfDay(for: date)
        let full = MoonPhaseCalendar.nextFullMoon(after: date, calendar: calendar)
        let new = MoonPhaseCalendar.nextNewMoon(after: date, calendar: calendar)
        let shower = nextShowerPeak(after: date, calendar: calendar)

        let fullDays = max(0, calendar.dateComponents([.day], from: startOfToday, to: full).day ?? 0)
        let newDays = max(0, calendar.dateComponents([.day], from: startOfToday, to: new).day ?? 0)

        let fullEvent = SkyEvent(kind: "full moon", name: "the Full Moon", date: full,
                                 daysAway: fullDays, line: nightsAway(fullDays),
                                 symbolName: "moonphase.full.moon")
        let newEvent = SkyEvent(kind: "new moon", name: "the New Moon", date: new,
                                daysAway: newDays, line: nightsAway(newDays),
                                symbolName: "moonphase.new.moon")

        return [fullEvent, newEvent, shower].min(by: { $0.date < $1.date }) ?? shower
    }

    private static let openers: [String] = [
        "I turn a page toward the window.",
        "Look up: the Library shares its ceiling tonight.",
        "The Academy keeps a window open for you.",
        "Tonight the margins reach all the way to the stars.",
        "I read the sky aloud."
    ]

    static func reading(on date: Date = Date(), hemisphere: Hemisphere = .northern, calendar: Calendar = .current) -> SkyReading {
        let moon = MoonPhaseCalendar.phase(on: date)
        let moonSign = Zodiac.sign(forEclipticLongitude: SkyEphemeris.moonLongitude(on: date))
        let sunSign = Zodiac.sign(forEclipticLongitude: SkyEphemeris.sunLongitude(on: date))
        let trend = lightTrend(on: date, hemisphere: hemisphere)
        let event = nextEvent(on: date, calendar: calendar)
        let shower = Almanac.activeShower(on: date, calendar: calendar)

        let dayIndex = Int(date.timeIntervalSince1970 / 86_400)
        let opener = openers[((dayIndex % openers.count) + openers.count) % openers.count]

        let pct = Int((moon.illuminatedFraction * 100).rounded())
        var notes: [String] = [
            "The Moon is \(moon.name.lowercased()) (\(pct)% lit) drifting through \(moonSign.name) (\(moonSign.element)). \(moon.enchantedLine)",
            "The Sun keeps court in \(sunSign.name); \(trend.phrase).",
            "Next overhead: \(event.name), \(event.line)."
        ]
        if let shower {
            notes.append("\(shower.commonName) are falling now: \(shower.invitation)")
        }

        return SkyReading(
            date: date, hemisphere: hemisphere, moon: moon, moonSign: moonSign,
            sunSign: sunSign, lightTrend: trend, nextEvent: event, activeShower: shower,
            openingLine: opener, notes: notes
        )
    }
}

// MARK: - The Book's returning greeting
//
// Each time a returning reader opens the app (after the opening movie, not the
// first run), the Book greets them by name with a rotating opener and one
// remembered line. Live world-state belongs in the hero subtitle; this overlay
// is for being known, welcomed, and gently invited back into noticing.

struct BookGreetingContext: Equatable {
    var name: String
    var rememberedFactLines: [String]
    var recentKeptLines: [String]
    var keptPageCount: Int
    var quietDays: Int
    var seed: Int
    var relationship: BookRelationshipSnapshot
    var interior: BookInteriorState

    init(
        name: String,
        rememberedFactLines: [String] = [],
        recentKeptLines: [String] = [],
        keptPageCount: Int = 0,
        quietDays: Int = 0,
        seed: Int = 0,
        relationship: BookRelationshipSnapshot = .firstOpening,
        interior: BookInteriorState = .unawakened
    ) {
        self.name = name
        self.rememberedFactLines = rememberedFactLines
        self.recentKeptLines = recentKeptLines
        self.keptPageCount = keptPageCount
        self.quietDays = quietDays
        self.seed = seed
        self.relationship = relationship
        self.interior = interior
    }
}

struct BookGreeting: Equatable {
    var greeting: String   // "Hello, bj. I'm so glad you're back."
    var line: String       // one remembered line / affirmation / wonder prompt
}

struct WorldChargeContext: Equatable {
    var keptToday: Int
    var availablePages: Int
    var resurfacedPages: Int
    var weatherPhrase: String?
    var enchantedWeatherLine: String?
    var moonName: String
    var celebrationTitle: String?
    var greyLevel: Int
    var hour: Int
    var seed: Int
    var openBargainFae: String?
    var pactLine: String?
    var tunedStationTitle: String?
    var recentPageTypes: [BookPageType]
    var hasBookOfYou: Bool
    var quietDays: Int
    var ascendantTalismanName: String?
    var boundTalismanName: String?
    var castActionLine: String?
    var relationshipLine: String?
    var beliefMovementLine: String?
    var readerBelief: Int
    var bookRelationship: BookRelationshipSnapshot
    var bookInterior: BookInteriorState

    init(
        keptToday: Int = 0,
        availablePages: Int = 0,
        resurfacedPages: Int = 0,
        weatherPhrase: String? = nil,
        enchantedWeatherLine: String? = nil,
        moonName: String,
        celebrationTitle: String? = nil,
        greyLevel: Int = 0,
        hour: Int = 12,
        seed: Int = 0,
        openBargainFae: String? = nil,
        pactLine: String? = nil,
        tunedStationTitle: String? = nil,
        recentPageTypes: [BookPageType] = [],
        hasBookOfYou: Bool = false,
        quietDays: Int = 0,
        ascendantTalismanName: String? = nil,
        boundTalismanName: String? = nil,
        castActionLine: String? = nil,
        relationshipLine: String? = nil,
        beliefMovementLine: String? = nil,
        readerBelief: Int = 0,
        bookRelationship: BookRelationshipSnapshot = .firstOpening,
        bookInterior: BookInteriorState = .unawakened
    ) {
        self.keptToday = keptToday
        self.availablePages = availablePages
        self.resurfacedPages = resurfacedPages
        self.weatherPhrase = weatherPhrase
        self.enchantedWeatherLine = enchantedWeatherLine
        self.moonName = moonName
        self.celebrationTitle = celebrationTitle
        self.greyLevel = greyLevel
        self.hour = hour
        self.seed = seed
        self.openBargainFae = openBargainFae
        self.pactLine = pactLine
        self.tunedStationTitle = tunedStationTitle
        self.recentPageTypes = recentPageTypes
        self.hasBookOfYou = hasBookOfYou
        self.quietDays = quietDays
        self.ascendantTalismanName = ascendantTalismanName
        self.boundTalismanName = boundTalismanName
        self.castActionLine = castActionLine
        self.relationshipLine = relationshipLine
        self.beliefMovementLine = beliefMovementLine
        self.readerBelief = readerBelief
        self.bookRelationship = bookRelationship
        self.bookInterior = bookInterior
    }
}

/// What the Book says when the cover opens: the line under "I'm awake",
/// and what it answers when the reader knocks. The epigraph, fact, edge and
/// encouragement lines this once also composed were never shown and were
/// removed (2026-09-27): aphorisms, dashboard labels and wellness copy.
struct BookOpenVoice: Equatable {
    var heroLine: String
    var knockLine: String
}

enum WorldChargeComposer {
    static func compose(_ context: WorldChargeContext) -> String {
        if let interiorLine = BookInteriorVoice.homeLine(for: context.bookInterior, seed: context.seed) {
            return interiorLine
        }
        if let relationshipLine = BookRelationshipVoice.openingLine(for: context.bookRelationship) {
            return relationshipLine
        }
        // Said as the Book, about what it has noticed: never an order, never
        // the machinery's name. At most two sentences, because this sits under
        // "I'm awake" every time the cover opens.
        let pageWord = context.availablePages == 1 ? "Page is" : "Pages are"
        let keptWord = context.keptToday == 1 ? "thing" : "things"
        let returnedWord = context.resurfacedPages == 1 ? "Page" : "Pages"
        let liveLines = [
            context.celebrationTitle?.nonEmpty.map { "The world's keeping \($0) today. I've been waiting for it." },
            context.relationshipLine?.nonEmpty.map { "Something happened between the cast: \($0.bookPreviewSentenceLimit(1))" },
            context.castActionLine?.nonEmpty.map { "While you were out: \($0.bookPreviewSentenceLimit(1))" },
            context.beliefMovementLine?.nonEmpty.map { "Something shifted while you were gone: \($0.bookPreviewSentenceLimit(1))" },
            context.ascendantTalismanName?.nonEmpty.map { "\($0) is pushing on my spine today. I can feel it." },
            context.tunedStationTitle?.nonEmpty.map { "I can still hear \($0) in my pages. I've been humming." },
            context.enchantedWeatherLine?.nonEmpty.map { "The sky's been writing on me: \($0.bookPreviewSentenceLimit(1))" },
            context.weatherPhrase?.nonEmpty.map { weatherLine(for: $0, seed: context.seed) },
            context.greyLevel >= 2 ? "The grey's been sniffing round the desk. I don't like it." : nil,
            context.openBargainFae?.nonEmpty.map { "A \($0) is still holding the corner of a page. It wants its bargain." },
            context.pactLine?.nonEmpty.map { "\($0.bookPreviewSentenceLimit(1)) I'm keeping an eye on the map." },
            context.availablePages > 0 ? "\(context.availablePages) \(pageWord) waiting for you. One of them is showing off." : nil,
            context.keptToday > 0 ? "You've kept \(context.keptToday) \(keptWord) today. I've been reading them." : nil,
            context.resurfacedPages > 0 ? "\(context.resurfacedPages) old \(returnedWord) climbed back up to see you." : nil,
            context.moonName != "New Moon" ? "The \(context.moonName) is in my corner tonight. I drew it myself." : nil
        ].compactMap { $0?.nonEmpty }

        if !liveLines.isEmpty {
            return liveLines[abs(context.seed) % liveLines.count]
        }

        return timeLine(hour: context.hour, seed: context.seed)
    }

    private static func weatherLine(for phrase: String, seed: Int) -> String {
        let lowered = phrase.lowercased()
        let lines: [String]
        if lowered.contains("rain") || lowered.contains("drizzle") || lowered.contains("shower") {
            lines = [
                "It's raining. I can hear it on my cover.",
                "Rain! Everything smells like old paper when it rains."
            ]
        } else if lowered.contains("snow") || lowered.contains("sleet") || lowered.contains("ice") {
            lines = [
                "It's snowing. The whole world's gone white, like a new page.",
                "Snow! Go and look at it for me. I can't see out."
            ]
        } else if lowered.contains("fog") || lowered.contains("mist") || lowered.contains("haze") {
            lines = [
                "Fog. Half the world's gone missing. I want to know where it went.",
                "It's foggy out. Anything could be hiding in it."
            ]
        } else if lowered.contains("wind") || lowered.contains("gust") || lowered.contains("breez") {
            lines = [
                "It's windy. Something out there keeps turning pages.",
                "The wind's being very rude today. I like it."
            ]
        } else if lowered.contains("sun") || lowered.contains("clear") || lowered.contains("bright") {
            lines = [
                "It's bright out. The light's landing on everything it can find.",
                "Sunshine. I'm getting warm, and I didn't even move."
            ]
        } else {
            lines = [
                "I can feel the weather through my cover.",
                "The sky's up to something today. I can tell."
            ]
        }
        return lines[abs(seed) % lines.count]
    }

    private static func timeLine(hour: Int, seed: Int) -> String {
        let lines: [String]
        switch hour {
        case 5..<11:
            lines = [
                "Good morning. The day hasn't decided what it is yet.",
                "It's early. I've been awake for ages."
            ]
        case 17..<21:
            lines = [
                "It's getting dark. This is my favourite bit.",
                "The day's putting its shoes away."
            ]
        case 21..., ..<5:
            lines = [
                "It's late. Everything's gone quiet except me.",
                "Night. The room's gone very quiet. I'm listening to it."
            ]
        default:
            lines = [
                "Something ordinary is up to something. I can tell.",
                "I'm awake, and I've got opinions."
            ]
        }
        return lines[abs(seed) % lines.count]
    }
}

enum BookOpenVoiceComposer {
    static func compose(_ context: WorldChargeContext) -> BookOpenVoice {
        BookOpenVoice(
            heroLine: WorldChargeComposer.compose(context),
            knockLine: knockLine(for: context)
        )
    }

    /// A knock gets one line back. Half the time it's the Book's usual answer
    /// for its mood, half the time an aside: the quips, which are the Book at
    /// its funniest and were sitting in a field nothing displayed.
    private static func knockLine(for context: WorldChargeContext) -> String {
        if let interiorLine = BookInteriorVoice.knockLine(for: context.bookInterior, seed: context.seed) {
            return interiorLine
        }
        let aside = context.seed.isMultiple(of: 2)
        if context.bookRelationship != .firstOpening {
            if aside, let quip = stanceQuip(context.bookRelationship.stance) {
                return quip
            }
            return BookRelationshipVoice.knockLine(
                for: context.bookRelationship,
                seed: context.seed / 2
            )
        }
        if let talisman = context.ascendantTalismanName?.nonEmpty, context.seed % 4 == 0 {
            return "\(talisman) knocks back from inside the binding."
        }
        if let relationship = context.relationshipLine?.nonEmpty, context.seed % 4 == 1 {
            return "Somebody answers from inside: \(relationship.bookPreviewSentenceLimit(1))"
        }
        if context.greyLevel >= 2 {
            return aside
                ? "The grey's been asked to wait outside. It's doing a terrible job."
                : "The cover taps twice. The grey heard you. Good."
        }
        if aside, context.openBargainFae?.nonEmpty != nil {
            return "A Fae bargain is basically a receipt with opinions."
        }
        if aside, context.moonName == "Full Moon" {
            return "Full moon rules: everything gets a little dramatic and denies it."
        }
        if aside, context.availablePages >= 3 {
            return "A whole pile of Pages at once. The desk is pretending this is normal."
        }
        if context.keptToday > 0, !aside {
            return "Something under today's kept page knocks back."
        }
        return pick([
            "Knock knock. The nearest Page is pretending it was already awake.",
            "The cover warms under your hand.",
            "A shelf somewhere answers with one careful creak.",
            "I knock back. Twice. Showing off.",
            "The margins have excellent posture today.",
            "Somewhere, a bookmark is taking credit.",
            "I've checked the ordinary. Suspiciously alive.",
            "Nobody tell the index how much is happening."
        ], seed: context.seed, salt: 73)
    }

    /// The asides for each of the Book's moods.
    private static func stanceQuip(_ stance: BookStance) -> String? {
        switch stance {
        case .contrite: return "My paper's asked for a seat at the editors' table. It's thirsty. Fair."
        case .protective: return "I've shut one window and left six open."
        case .mischievous: return "The index has filed an objection. It was alphabetized beautifully."
        case .hushed: return "Even the footnotes have taken their shoes off."
        case .intent: return "A thread is moving. I'm pretending not to stare."
        case .pleased: return "I'm not looking smug. This is a typographical illusion."
        case .curious: return nil
        }
    }

    private static func pick(_ values: [String], seed: Int, salt: Int) -> String {
        guard !values.isEmpty else { return "" }
        return values[abs(seed + salt) % values.count]
    }
}

enum BookGreetingComposer {
    static let openers: [String] = [
        "Hello, {name}. I'm so glad you're back.",
        "Welcome back, {name}.",
        "There you are, {name}. I kept your place. It took no effort at all.",
        "{name}. The ink kept its place for you.",
        "Back again, {name}? Good.",
        "Oh: {name}. Right on time."
    ]

    static func compose(_ context: BookGreetingContext) -> BookGreeting {
        let name = context.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "friend" : context.name
        let opener = BookRelationshipVoice.greetingOpener(
            name: name,
            relationship: context.relationship,
            seed: context.seed
        ) ?? openers[abs(context.seed) % openers.count]
            .replacingOccurrences(of: "{name}", with: name)

        let lines = rememberedLines(for: context)
        let line = lines[abs(context.seed / 3) % lines.count]
        return BookGreeting(greeting: opener, line: line)
    }

    private static func rememberedLines(for context: BookGreetingContext) -> [String] {
        var lines: [String] = []
        if let interiorLine = BookInteriorVoice.homeLine(for: context.interior, seed: context.seed) {
            lines.append(interiorLine)
        }
        if let relationshipLine = BookRelationshipVoice.openingLine(for: context.relationship) {
            lines.append(relationshipLine)
        }
        lines.append(contentsOf: context.recentKeptLines.compactMap { line in
            line.nonEmpty.map { "I remember this from your margins: \"\($0.bookPreviewSentenceLimit(1))\"" }
        })
        lines.append(contentsOf: context.rememberedFactLines.compactMap { line in
            line.nonEmpty.map { "I remember this about you: \($0.bookPreviewSentenceLimit(1))" }
        })

        if context.keptPageCount > 0 {
            lines.append("I have \(context.keptPageCount) kept fragment\(context.keptPageCount == 1 ? "" : "s") of you in my margins. None of them were wasted.")
            lines.append("You've already taught me how to look for small bright things.")
        }
        if context.quietDays >= 2 {
            lines.append("You were gone a while. The shelf survived it. Barely.")
        }

        lines.append(contentsOf: [
            "You're becoming easier for wonder to find.",
            "I wonder what ordinary thing will recognize you first today?",
            "I wonder what small detail is trying to become a souvenir?",
            "Nothing here needs you to be impressive. Specific is enough.",
            "I've noticed: you come back. That counts."
        ])
        return lines
    }
}

enum BookAfterglow {
    /// When the Reader came here of their own accord, receiving the thing
    /// is the whole exchange. A photo or recording needs no typed caption.
    static func reply(to page: BookPage, input: String) -> (acknowledgment: String, invitation: String?) {
        let kept = keptLine(pageID: page.id)
        if page.type == .plainPage, page.metadata?["readerOpened"] == "true",
           !page.tags.contains("first-week-practice") {
            if input.isEmpty {
                switch (page.hasReaderPhotograph, page.hasReaderAudioRecording) {
                case (true, true): return ("I've tucked the sound behind the picture. They fit.", nil)
                case (true, false): return ("I've made a little window in my paper for this one.", nil)
                case (false, true): return ("A sound, in a Book. I folded the corner over so it can't get out.", nil)
                default: break
                }
            }
            return (kept, nil)
        }
        guard page.type != .bookRemembered, page.type != .rest,
              KeepEcho.mayRecall(page), !BookTodayDoorstep.isHeavy(page),
              ReaderShelf.of(page) == .light else { return (kept, nil) }
        return (kept, line(for: input, pageType: page.type, pageID: page.id))
    }

    /// The first half of the slip after a keep, when no Cast member answers.
    /// It never names the Page's kind ("the you page"); the Page is right there.
    static func keptLine(pageID: String) -> String {
        let lines = [
            "Kept. It's in the margin now.",
            "Kept. I put it with today's.",
            "In it goes.",
            "Kept. I'll read it again tonight.",
            "Mine now. Well, ours."
        ]
        return lines[Int(KeepMarginalia.seed(for: pageID) % UInt64(lines.count))]
    }

    /// The second half: something to take back out into the day.
    static func line(for input: String, pageType: BookPageType, pageID: String) -> String {
        let seed = KeepMarginalia.seed(for: pageID)
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let word = KeepMarginalia.featuredWord(in: trimmed) {
            let lines = [
                "Go and see if there's any more \u{201C}\(word)\u{201D} out there.",
                "Take \u{201C}\(word)\u{201D} outside with you. See if it holds.",
                "\u{201C}\(word.capitalized)\u{201D} is my favourite word today. Say it to somebody."
            ]
            return lines[Int(seed % UInt64(lines.count))]
        }

        let lines = [
            "Now go and look at something. I'll wait.",
            "There's more of today out there. Go and get some.",
            "Look up. Something out there's been waiting for you to notice it."
        ]
        let offset = pageType.rawValue.count
        return lines[Int((seed >> 8) + UInt64(offset)) % lines.count]
    }
}

// MARK: - Belief Economy

struct BeliefEconomyState: Codable, Equatable {
    var lastDailyTickDayID: String?
    var keepRewardKeys: Set<String> = []
    var dismissalCounts: [String: Int] = [:]
    var recentMovements: [BeliefEconomyMovement] = []

    mutating func remember(_ movements: [BeliefEconomyMovement]) {
        guard !movements.isEmpty else { return }
        recentMovements = Array((movements + recentMovements).prefix(16))
    }

    mutating func prune(keepingDayIDs dayIDs: Set<String>) {
        keepRewardKeys = Set(keepRewardKeys.filter { key in
            guard let dayID = key.split(separator: "|").first.map(String.init) else { return false }
            return dayIDs.contains(dayID)
        })
        dismissalCounts = dismissalCounts.filter { key, _ in
            guard let dayID = key.split(separator: "|").first.map(String.init) else { return false }
            return dayIDs.contains(dayID)
        }
    }
}

struct BeliefEconomyMovement: Codable, Equatable, Identifiable {
    enum TargetKind: String, Codable, Equatable {
        case reader
        case entity
        case pageSource
    }

    enum Reason: String, Codable, Equatable {
        case dailyTide
        case highGlowSettled
        case neglectedGlowSettled
        case sourceKept
        case sourceDismissed
        case castSpent
    }

    var id: String
    var targetKind: TargetKind
    var targetID: String
    var targetName: String
    var delta: Int
    var reason: Reason
    var note: String
    var createdAt: Date

    init(
        targetKind: TargetKind,
        targetID: String,
        targetName: String,
        delta: Int,
        reason: Reason,
        note: String,
        createdAt: Date
    ) {
        self.targetKind = targetKind
        self.targetID = targetID
        self.targetName = targetName
        self.delta = delta
        self.reason = reason
        self.note = note
        self.createdAt = createdAt
        self.id = "\(BookDay.id(for: createdAt))|\(targetKind.rawValue)|\(targetID)|\(reason.rawValue)|\(delta)"
    }
}

struct BeliefEconomyDailyContext {
    var now: Date
    var days: [BookDay]
    var entities: [NarrativeWorldEntity]
    var entityBelief: [String: Int]
    var pageBelief: [String: Int]
    var readerBelief: Int
    var events: [NarrativeEvent]
    var state: BeliefEconomyState
}

struct BeliefEconomyDailyResult: Equatable {
    var state: BeliefEconomyState
    var readerDelta: Int
    var entityDeltas: [String: Int]
    var pageDeltas: [String: Int]
    var movements: [BeliefEconomyMovement]

    static func unchanged(state: BeliefEconomyState) -> BeliefEconomyDailyResult {
        BeliefEconomyDailyResult(state: state, readerDelta: 0, entityDeltas: [:], pageDeltas: [:], movements: [])
    }
}

/// A deliberate request for the local scribe to turn a waiting possibility into
/// fiction. Costs belong to the whole readable experience, never to individual
/// model calls inside a Story Page or parley.
enum BeliefGenerationKind: String, Codable, CaseIterable, Equatable {
    case storyPage
    case letter
    case note
    case faeParley
    case gossip
    case enchantment

    var cost: Int {
        switch self {
        case .storyPage: return 5
        case .letter: return 3
        case .note: return 1
        case .faeParley: return 6
        case .gossip: return 2
        case .enchantment: return 4
        }
    }

    var title: String {
        switch self {
        case .storyPage: return "Vignette"
        case .letter: return "Letter"
        case .note: return "Note"
        case .faeParley: return "Fae Parley"
        case .gossip: return "Gossip Page"
        case .enchantment: return "Enchantment"
        }
    }
}

/// The reader's wallet policy. Page-source and entity Glow remain separate:
/// keeping any Page can still teach the curator what the reader wants more of,
/// even when that keep does not mint spendable Belief.
enum BeliefEconomyPolicy {
    static let compassRunReward = 6
    static let electiveCompletionReward = 3

    static let generationPaidKey = "beliefGenerationPaid"
    static let generationKindKey = "beliefGenerationKind"
    static let generationCostKey = "beliefGenerationCost"

    /// What the Book says the first time the reader turns Belief into fiction.
    ///
    /// The economy was correct and invisible. A new Book opens at 30 Belief -
    /// enough for six Story Pages, so the law that matters most (the Book
    /// cannot dream without something lived to dream from) was unlearnable in
    /// exactly the week that sets a reader's expectations. Lowering the opening
    /// balance would fix the lesson by making the first week poorer, which is
    /// the wrong trade. Naming the law at the moment it first applies costs the
    /// reader nothing and teaches it in one sentence.
    static func generationSpendLine(for kind: BeliefGenerationKind, isFirstSpend: Bool) -> String {
        guard isFirstSpend else {
            return "\(kind.cost) Belief went into this \(kind.title)."
        }
        return "\(kind.cost) Belief went into this \(kind.title). Your stories run on your own noticing. Keep something you spot out there and you'll earn more."
    }

    static func generationKind(for surface: SurfacePage) -> BeliefGenerationKind? {
        let metadata = surface.payload.metadata
        guard metadata[generationPaidKey] != "true" else { return nil }

        switch surface.type {
        case .narrativeOS:
            return metadata["storyScene"]?.nonEmpty == nil ? .storyPage : nil
        case .letter:
            return metadata["letterProse"]?.nonEmpty == nil ? .letter : nil
        case .note:
            return metadata["noteProse"]?.nonEmpty == nil ? .note : nil
        case .bookFae:
            return metadata["storyScene"]?.nonEmpty == nil ? .faeParley : nil
        case .gossip, .bookAside:
            return metadata["gossipProse"]?.nonEmpty == nil ? .gossip : nil
        default:
            return nil
        }
    }

    /// The hard capacity of the reader's Belief wallet. Glow is how that
    /// spendable balance presents in the story world; the balance is still
    /// earned from lived attention and spent on fiction.
    static let readerCeiling = 100

    /// Above this the reader's own wallet is full. Further noticing is not
    /// discarded: it starts warming the world instead.
    static let readerOverflowFloor = BeliefEconomyEngine.readerSoftCeiling

    /// How a minted point of Belief is divided between the reader's gauge and
    /// the world.
    ///
    /// A capped gauge used to mean that a reader who lives hard simply stops
    /// earning: every keep past 100 was silently discarded, so the incentive to
    /// keep noticing flattened exactly for the readers doing the most living.
    /// That is the opposite of what "reality mints" is for. Now the overflow
    /// goes somewhere it still matters: the kind of Page that earned it
    /// brightens, so attention is never spent into nothing.
    struct BeliefMint: Equatable {
        /// Points the reader's own wallet takes.
        var toReader: Int
        /// Points that could not fit, routed outward to the Page's source Glow.
        var overflow: Int

        var isOverflowing: Bool { overflow > 0 }
    }

    /// `requested` may be negative: a spend is applied whole and never
    /// overflows. Only positive mints are subject to the ceiling.
    static func mint(_ requested: Int, readerBelief: Int) -> BeliefMint {
        guard requested > 0 else {
            return BeliefMint(toReader: requested, overflow: 0)
        }
        let headroom = max(0, readerCeiling - readerBelief)
        guard readerBelief >= readerOverflowFloor else {
            let toReader = min(requested, headroom)
            return BeliefMint(toReader: toReader, overflow: requested - toReader)
        }
        // A well-lit reader keeps a share and sends the rest outward. At a
        // single point this rounds to zero for the reader on purpose: past the
        // soft ceiling, small noticings warm the world rather than the wallet.
        let kept = min(headroom, requested / 2)
        return BeliefMint(toReader: kept, overflow: requested - kept)
    }

    /// Belief comes from attending to actuality: keeping an outward observation,
    /// answering a real question, or reading a reflective/nonfiction Page closely
    /// enough to keep it. Fiction, ceremonies, simulated politics, and utilities
    /// remain wallet-neutral.
    static func keepReward(for surface: SurfacePage) -> Int {
        if surface.payload.metadata["noBeliefReward"] == "true" { return 0 }

        // Keeping a feast counts, and a feast whose bones fell open counts for
        // more. A bad throw never subtracts: a shut day has already cost the
        // reader something.
        if surface.type == .festival {
            return 1 + max(0, Int(surface.payload.metadata["festivalBonesBelief"] ?? "") ?? 0)
        }

        switch surface.type {
        case .mood, .diary, .souvenir, .body, .fuel, .weather, .todaysSky,
             .location, .rest, .plainPage, .aboutYou, .wonderCompass,
             .pactErrand, .wickerDare, .illuminatedPhoto, .quotes, .quip, .calendar,
             .askTheBook, .inkrestOfficeHours, .facultyResearch, .supportGuild,
             .bookConnections, .bookRemembered, .bookNotices, .neighbours, .marginsAtlas,
             .bookPocket:
            return 1
        default:
            return 0
        }
    }
}

extension SurfacePage {
    func recordingBeliefGenerationPayment(_ kind: BeliefGenerationKind) -> SurfacePage {
        var metadata = payload.metadata
        metadata[BeliefEconomyPolicy.generationPaidKey] = "true"
        metadata[BeliefEconomyPolicy.generationKindKey] = kind.rawValue
        metadata[BeliefEconomyPolicy.generationCostKey] = "\(kind.cost)"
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
}

enum BeliefEconomyEngine {
    static let sourceKeepCeiling = 75
    static let entityGlowSettleFloor = 18
    static let readerSoftCeiling = 74

    static func dailyTick(_ context: BeliefEconomyDailyContext) -> BeliefEconomyDailyResult {
        let dayID = BookDay.id(for: context.now)
        var state = context.state
        guard state.lastDailyTickDayID != dayID else {
            return .unchanged(state: state)
        }

        let recentDayIDs = Set(context.days.suffix(10).map(\.id) + [dayID])
        state.prune(keepingDayIDs: recentDayIDs)
        state.lastDailyTickDayID = dayID

        var movements: [BeliefEconomyMovement] = []
        var readerDelta = 0
        var entityDeltas: [String: Int] = [:]
        let pageDeltas: [String: Int] = [:]

        let calendar = Calendar.current
        let yesterday = calendar.date(byAdding: .day, value: -1, to: context.now) ?? context.now.addingTimeInterval(-86_400)
        let yesterdayID = BookDay.id(for: yesterday)
        let yesterdayPages = context.days.first { $0.id == yesterdayID }?.pages ?? []
        let recentlyTouchedEntityIDs = touchedEntityIDs(events: context.events, since: context.now.addingTimeInterval(-14 * 86_400))
        let tideCandidates = context.entities
            .filter { entity in
                recentlyTouchedEntityIDs.contains(entity.id)
                    && effectiveBelief(entity, offsets: context.entityBelief) < 70
                    && !entity.tags.contains("nothing")
            }
            .sorted { left, right in
                let leftScore = effectiveBelief(left, offsets: context.entityBelief) + left.narrativeWeight
                let rightScore = effectiveBelief(right, offsets: context.entityBelief) + right.narrativeWeight
                if leftScore == rightScore { return left.id < right.id }
                return leftScore > rightScore
            }
            .prefix(2)

        let noticedOutward = yesterdayPages.contains {
            $0.type.pointsOutward || $0.hasReaderContribution
        }
        if noticedOutward, context.readerBelief < 5 {
            readerDelta += 1
            movements.append(movement(.reader, id: "the-reader", name: "You", delta: 1, reason: .dailyTide, now: context.now, note: "Yesterday's real noticing left one last ember in the margin."))
        }

        for entity in tideCandidates {
            entityDeltas[entity.id, default: 0] += 1
            movements.append(movement(.entity, id: entity.id, name: entity.name, delta: 1, reason: .dailyTide, now: context.now, note: entity.id == "the-book" ? "I caught a point of yesterday's attention." : "\(entity.name) caught a point of yesterday's attention."))
        }

        // Time away from the app never cools a character, a relationship, or a
        // kind of Page. Negative Glow movement remains available through
        // explicit reader choices (`sourceDismissed`, fiction spends) and story
        // consequences, where the reader can see what caused it.

        state.remember(movements)
        return BeliefEconomyDailyResult(state: state, readerDelta: readerDelta, entityDeltas: entityDeltas, pageDeltas: pageDeltas, movements: movements)
    }

    static func sourceKeep(
        source: BookPageSource,
        dayID: String,
        now: Date,
        pageBelief: [String: Int],
        state originalState: BeliefEconomyState
    ) -> (state: BeliefEconomyState, delta: Int, movement: BeliefEconomyMovement?) {
        var state = originalState
        let key = "\(dayID)|keep|\(source.id)"
        guard !state.keepRewardKeys.contains(key) else { return (state, 0, nil) }
        state.keepRewardKeys.insert(key)
        let adjusted = sourceBelief(source, offsets: pageBelief)
        guard adjusted < sourceKeepCeiling else { return (state, 0, nil) }
        let movement = movement(.pageSource, id: source.id, name: source.title, delta: 1, reason: .sourceKept, now: now, note: "\(source.title) brightened because it was kept today.")
        state.remember([movement])
        return (state, 1, movement)
    }

    static func sourceDismissed(
        source: BookPageSource,
        dayID: String,
        now: Date,
        pageBelief: [String: Int],
        state originalState: BeliefEconomyState
    ) -> (state: BeliefEconomyState, delta: Int, movement: BeliefEconomyMovement?) {
        var state = originalState
        let key = "\(dayID)|dismiss|\(source.id)"
        let count = (state.dismissalCounts[key] ?? 0) + 1
        state.dismissalCounts[key] = count
        guard count == 2 || count == 4 else { return (state, 0, nil) }
        let adjusted = sourceBelief(source, offsets: pageBelief)
        guard adjusted > 5 else { return (state, 0, nil) }
        let movement = movement(.pageSource, id: source.id, name: source.title, delta: -1, reason: .sourceDismissed, now: now, note: "\(source.title) cooled after repeated dismissals.")
        state.remember([movement])
        return (state, -1, movement)
    }

    static func castSpendDelta(actorBelief: Int, requested: Int) -> Int {
        -min(max(0, requested), max(0, actorBelief - entityGlowSettleFloor))
    }

    private static func effectiveBelief(_ entity: NarrativeWorldEntity, offsets: [String: Int]) -> Int {
        max(0, min(100, entity.belief + (offsets[entity.id] ?? 0)))
    }

    private static func sourceBelief(_ source: BookPageSource, offsets: [String: Int]) -> Int {
        max(0, min(100, BookPageSourceRegistry.defaultBelief(for: source) + (offsets[source.id] ?? 0)))
    }

    private static func touchedEntityIDs(events: [NarrativeEvent], since cutoff: Date) -> Set<String> {
        events.reduce(into: Set<String>()) { result, event in
            guard event.createdAt >= cutoff else { return }
            result.formUnion(event.effect.entityWeightDeltas.keys)
            for tag in event.tags where tag.hasPrefix("entity:") {
                result.insert(String(tag.dropFirst("entity:".count)))
            }
        }
    }

    private static func movement(
        _ kind: BeliefEconomyMovement.TargetKind,
        id: String,
        name: String,
        delta: Int,
        reason: BeliefEconomyMovement.Reason,
        now: Date,
        note: String
    ) -> BeliefEconomyMovement {
        BeliefEconomyMovement(targetKind: kind, targetID: id, targetName: name, delta: delta, reason: reason, note: note, createdAt: now)
    }
}

// MARK: - Cast Agency

/// The offscreen Cast clock. It lets the cast act once per four-hour turn even
/// when a Gossip Page never makes it to the reader's desk, while still making
/// the move visible and dedupable.
///
/// This is the Academy's own small canon. Keeping a Page decides whether the
/// reader *witnessed* a movement; it never decides whether the movement
/// happened. Dismissal does not unhappen anything, and an absence leaves
/// history the reader can later find rather than a backlog they owe.
struct CastAgencyState: Codable, Equatable {
    /// History, not a debug list: deep enough for a season's worth of belated
    /// discovery, bounded so the vault cannot grow without limit.
    static let movementRingSize = 40

    var resolvedSlotIDs: Set<String> = []
    var recentMovements: [CastAgencyMovement] = []

    mutating func remember(_ movement: CastAgencyMovement, keepingRecentSlots recentSlots: Set<String>) {
        resolvedSlotIDs.insert(movement.slotID)
        resolvedSlotIDs = resolvedSlotIDs.intersection(recentSlots.union([movement.slotID]))
        recentMovements = Array(([movement] + recentMovements).prefix(Self.movementRingSize))
    }

    /// Movements the reader has never met. These are the Academy's unread
    /// history: available for belated discovery, never presented as a debt.
    var unwitnessedMovements: [CastAgencyMovement] {
        recentMovements.filter { !$0.witnessed && $0.discoveredAt == nil }
    }

    /// A Gossip Page for this slot actually reached the reader.
    mutating func markWitnessed(slotID: String) {
        guard !slotID.isEmpty else { return }
        for index in recentMovements.indices where recentMovements[index].slotID == slotID {
            recentMovements[index].witnessed = true
        }
    }

    /// The reader found an older movement after the fact. Recording the moment
    /// keeps the same discovery from being offered twice.
    mutating func markDiscovered(movementID: String, at date: Date) {
        guard let index = recentMovements.firstIndex(where: { $0.id == movementID }) else { return }
        recentMovements[index].discoveredAt = date
    }

    mutating func markEmptySlot(_ slotID: String, keepingRecentSlots recentSlots: Set<String>) {
        resolvedSlotIDs.insert(slotID)
        resolvedSlotIDs = resolvedSlotIDs.intersection(recentSlots.union([slotID]))
    }

    func hasResolved(slotID: String?) -> Bool {
        guard let slotID, !slotID.isEmpty else { return false }
        return resolvedSlotIDs.contains(slotID)
    }
}

struct CastAgencyMovement: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, Equatable {
        case relationship
        case pageSource
    }

    var id: String
    var slotID: String
    var kind: Kind
    var actorID: String
    var actorName: String
    var targetID: String
    var targetName: String
    var amount: Int
    var line: String
    var createdAt: Date
    /// Did a Gossip Page carrying this movement ever reach the reader? Every
    /// movement is born unwitnessed: the world acts first and is reported
    /// afterwards, if at all.
    var witnessed: Bool
    /// When the reader found this movement belatedly, if they ever did.
    var discoveredAt: Date?

    init(
        slotID: String,
        kind: Kind,
        actorID: String,
        actorName: String,
        targetID: String,
        targetName: String,
        amount: Int,
        line: String,
        createdAt: Date,
        witnessed: Bool = false,
        discoveredAt: Date? = nil
    ) {
        self.id = "\(slotID)-\(kind.rawValue)-\(actorID)-\(targetID)"
        self.slotID = slotID
        self.kind = kind
        self.actorID = actorID
        self.actorName = actorName
        self.targetID = targetID
        self.targetName = targetName
        self.amount = amount
        self.line = line
        self.createdAt = createdAt
        self.witnessed = witnessed
        self.discoveredAt = discoveredAt
    }

    // Older vaults predate witness tracking. Their movements were all shown to
    // the reader at the moment they happened, so they decode as witnessed and
    // never resurface as a false discovery.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        slotID = try container.decode(String.self, forKey: .slotID)
        kind = try container.decode(Kind.self, forKey: .kind)
        actorID = try container.decode(String.self, forKey: .actorID)
        actorName = try container.decode(String.self, forKey: .actorName)
        targetID = try container.decode(String.self, forKey: .targetID)
        targetName = try container.decode(String.self, forKey: .targetName)
        amount = try container.decode(Int.self, forKey: .amount)
        line = try container.decode(String.self, forKey: .line)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        witnessed = try container.decodeIfPresent(Bool.self, forKey: .witnessed) ?? true
        discoveredAt = try container.decodeIfPresent(Date.self, forKey: .discoveredAt)
    }
}

/// How the reader meets history they were not present for.
///
/// Going quiet is only half of sovereignty: a world that moves silently and is
/// never found is just an expensive no-op. This is the other half: an older,
/// unwitnessed movement can surface late, as a thing already concluded rather
/// than an event waiting politely to be attended.
///
/// It is never a backlog. Nothing here counts, expires, accumulates pressure,
/// or asks the reader to catch up.
enum BelatedWorldDiscovery {
    /// Enough unmet history that a find reads as depth rather than as the Book
    /// showing its work.
    static let minimumUnmetHistory = 2
    /// Most gossip is still current news. Discovery is the uncommon case.
    static let chancePercent = 28

    /// Deterministic per slot: pulling to refresh cannot reroll for a better
    /// find, and the same slot always yields the same discovery.
    static func candidate(
        in state: CastAgencyState,
        currentSlotID: String,
        now: Date
    ) -> CastAgencyMovement? {
        let pool = state.unwitnessedMovements
            .filter { $0.slotID != currentSlotID && $0.createdAt < now }
            .sorted { $0.createdAt < $1.createdAt }
        guard pool.count >= minimumUnmetHistory else { return nil }
        guard abs("\(currentSlotID)|belated-gate".stableHash) % 100 < chancePercent else { return nil }
        let index = abs("\(currentSlotID)|belated-pick".stableHash) % pool.count
        return pool[index]
    }

    /// How long ago, in the vague way a person actually reports gossip. Never a
    /// timestamp: precision would make it a log entry.
    static func elapsedPhrase(from created: Date, to now: Date, calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: created), to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case ..<1: return "earlier today"
        case 1: return "yesterday"
        case 2...6: return "a few days ago"
        default: return "last week"
        }
    }

    struct Framing: Equatable {
        var headline: String
        var prompt: String
        var detail: String
    }

    /// The Academy reports what already happened. It does not apologise for the
    /// reader's absence, and it does not suggest they should have been there.
    static func framing(for movement: CastAgencyMovement, now: Date, calendar: Calendar = .current) -> Framing {
        let when = elapsedPhrase(from: movement.createdAt, to: now, calendar: calendar)
        let openings = [
            "You missed this one.",
            "This happened without you.",
            "Nobody thought to mention it at the time.",
            "The margins had already moved on."
        ]
        let closings = [
            "The Academy didn't wait to be watched.",
            "It has been sitting in the corridor ever since.",
            "No one has corrected the record, so it stands.",
            "It went unremarked. That isn't the same as unimportant."
        ]
        let opening = openings[abs("\(movement.id)|open".stableHash) % openings.count]
        let closing = closings[abs("\(movement.id)|close".stableHash) % closings.count]
        return Framing(
            headline: opening,
            prompt: "Something you weren't there for",
            detail: "\(when.prefix(1).uppercased() + when.dropFirst()): \(movement.line) \(closing)"
        )
    }
}

/// Which four-hour world slots still owe a turn. The Academy keeps acting while
/// the cover is closed, but a returning reader inherits a handful of fragments
/// rather than a complete changelog: a two-week absence and a two-month absence
/// produce the same bounded handful.
enum CastAgencyCatchUp {
    /// Two days of slots. Older history is gone rather than queued.
    static let horizonSlots = 12
    /// The most the world will advance in one return.
    static let maximumPerReturn = 6
    static let slotHours = 4

    struct Slot: Equatable {
        var id: String
        var date: Date
    }

    static func pendingSlots(
        resolved: Set<String>,
        now: Date,
        horizon: Int = horizonSlots,
        maximum: Int = maximumPerReturn,
        calendar: Calendar = .current
    ) -> [Slot] {
        var slots: [Slot] = []
        var seen = Set<String>()
        // Oldest first, so a returning reader's history accumulates in the
        // order it actually happened.
        for offset in stride(from: max(0, horizon - 1), through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .hour, value: -slotHours * offset, to: now) else { continue }
            let id = SurfaceCadence.slotID(for: date, hours: slotHours, calendar: calendar)
            guard !resolved.contains(id), seen.insert(id).inserted else { continue }
            slots.append(Slot(id: id, date: date))
        }
        // Keep the most recent run and let anything older simply be gone. Taking
        // the oldest instead would leave the world stranded days behind the
        // reader, needing several returns to reach the present.
        return Array(slots.suffix(maximum))
    }
}

/// The instant margin reply a cast member leaves when the reader keeps a page.
/// Deterministic: the page ID seeds voice and line, so the same keep always
/// earns the same note (and tests can pin it).
enum KeepMarginalia {
    struct Note: Equatable {
        var castSlug: String
        var castName: String
        var assetName: String
        var line: String
        /// A reader-authored real-world finding outranks the ordinary keep
        /// mechanics. The cast may still answer in its own voice underneath.
        var findingLine: String? = nil
        var rippleLine: String? = nil
        var carryOutLine: String? = nil
        /// A quiet daytime cue that today's keeps are gathering toward tonight's
        /// braid: anticipation for the Book of You, not a progress meter.
        var braidThreadLine: String? = nil
        /// The small, factual receipt folded into the existing character popup.
        /// These lines explain what the Keep changed without opening a second
        /// results surface or turning the moment into an XP screen.
        var consequenceLines: [String] = []
        var rejoinderName: String? = nil
        var rejoinderAsset: String? = nil
        var rejoinderLine: String? = nil
    }

    struct Voice {
        let slug: String
        let name: String
        let asset: String
        /// Toast accent, "RRGGBB" hex. Derived from the dossier colour triads.
        let accentHex: String
        /// Signature stamp shown beside the name in the margin toast.
        let glyph: String
        /// Lines usable as-is.
        let plainLines: [String]
        /// Lines containing "{word}", filled with a word lifted from the input.
        let wordLines: [String]
    }

    /// The dramatic action a cast member takes in a living keep reaction.
    /// Persisting the move, rather than the reader's text, is enough to keep
    /// nearby reactions from falling into the same little performance.
    enum ReactionMove: String, Codable, CaseIterable {
        case delight
        case objection
        case recognition
        case question
        case teasing
        case protection
        case recruitment
        case witness
    }

    struct ReactionReceipt: Equatable {
        var castSlug: String
        var move: ReactionMove
        var patternID: String

        private static let castPrefix = "keep-reaction-cast:"
        private static let movePrefix = "keep-reaction-move:"
        private static let patternPrefix = "keep-reaction-pattern:"

        var archiveTags: [String] {
            [
                Self.castPrefix + castSlug,
                Self.movePrefix + move.rawValue,
                Self.patternPrefix + patternID
            ]
        }

        static func read(from page: BookPage) -> ReactionReceipt? {
            guard let cast = value(after: castPrefix, in: page.tags),
                  let moveRaw = value(after: movePrefix, in: page.tags),
                  let move = ReactionMove(rawValue: moveRaw),
                  let pattern = value(after: patternPrefix, in: page.tags) else {
                return nil
            }
            return ReactionReceipt(castSlug: cast, move: move, patternID: pattern)
        }

        static func recent(in days: [BookDay], limit: Int = 8) -> [ReactionReceipt] {
            guard limit > 0 else { return [] }
            return days.flatMap(\.pages)
                .sorted {
                    if $0.createdAt == $1.createdAt { return $0.id < $1.id }
                    return $0.createdAt < $1.createdAt
                }
                .compactMap(read(from:))
                .suffix(limit)
                .map { $0 }
        }

        static func isArchiveTag(_ tag: String) -> Bool {
            tag.hasPrefix(castPrefix) || tag.hasPrefix(movePrefix) || tag.hasPrefix(patternPrefix)
        }

        private static func value(after prefix: String, in tags: [String]) -> String? {
            tags.first(where: { $0.hasPrefix(prefix) }).map { String($0.dropFirst(prefix.count)) }
        }
    }

    struct LivingReaction: Equatable {
        var note: Note
        var receipt: ReactionReceipt
    }

    private enum ReactionSignal: Hashable {
        case language
        case evidence
        case route
        case domestic
        case wonder
        case resistance
        case relationship
        case play
        case making
        case memory
        case choice
        case unfinished
    }

    private struct ReactionTemplate {
        var id: String
        var move: ReactionMove
        var line: String
    }

    private struct ReactionCandidate {
        var voice: Voice
        var template: ReactionTemplate
        var score: Int
        var tieBreak: UInt64
    }

    static let voices: [Voice] = [
        Voice(
            slug: "pippa-pilcrow",
            name: "Pippa Pilcrow",
            asset: "LabyrinthCharacterPilcrow",
            accentHex: "B5382E",
            glyph: "\u{203D}",
            plainLines: [
                "I let a comma loose in that one. It needed the air.",
                "That sentence stretched its legs the moment you looked away.",
                "Kept! And the full stop is already plotting its escape.",
                "The margins clapped. Quietly. But they clapped.",
                "I set a word loose from this one and it just\u{2026} wanted to go home. Putting it back. Sorry.",
                "This page had a very responsible semicolon in it. I gave it roller skates.",
                "Kept, and only slightly annotated by chaos. You're welcome."
            ],
            wordLines: [
                "Oh, \u{201C}{word}\u{201D} wants to be two things at once. I say let it.",
                "\u{201C}{word}\u{201D}: now THAT is a word with somewhere to be.",
                "\u{201C}{word}\u{201D} just changed hats mid-sentence. I applauded.",
                "I tucked a little fizz under \u{201C}{word}\u{201D}. It deserved propulsion."
            ]
        ),
        Voice(
            slug: "professor-thaddeus-mook",
            name: "Professor Mook",
            asset: "LabyrinthCharacterMook",
            accentHex: "7A3025",
            glyph: "\u{00A7}",
            plainLines: [
                "Adequate. I've filed it before it could misbehave.",
                "One true sentence, properly shelved. The Registry thanks you.",
                "I corrected nothing. Don't let it go to your head.",
                "Filed under: better than expected. A provisional category.",
                "I corrected this twice before admitting it was right the first time. The red ink stays. As a warning. To me.",
                "This page meets the minimum standard for being undeniable. Irritating, but useful.",
                "I've placed this in the ledger under Evidence, subcategory: stop smirking."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D} is used correctly. I'm noting my surprise in red.",
                "\u{201C}{word}\u{201D}: 1743 would have approved. As, grudgingly, do I.",
                "The term \u{201C}{word}\u{201D} has been admitted on probation.",
                "\u{201C}{word}\u{201D} is doing legal work here. Unexpectedly competent."
            ]
        ),
        Voice(
            slug: "penny-blackletter",
            name: "Penny Blackletter",
            asset: "LabyrinthCharacterPennyBlackletter",
            accentHex: "35507E",
            glyph: "\u{2767}",
            plainLines: [
                "Catalogued. The small detail is the load-bearing one, as usual.",
                "I nearly lost this one to the margins. Went back for it.",
                "Evidence accepted. One honest detail can save a whole day.",
                "The archive is one true thing heavier tonight.",
                "I gave this one four labels, then took three off. Some things want to stay a little unsolved.",
                "Filed by scent, weather, and motive. The third category was necessary.",
                "I saved the small thing. That's usually where the whole day turns."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D} goes on its own card. It earned it.",
                "Filed edge to edge. \u{201C}{word}\u{201D} gets a cross-reference.",
                "\u{201C}{word}\u{201D} has been indexed twice: once for accuracy, once for nerve.",
                "I put \u{201C}{word}\u{201D} in the quiet drawer. It's louder there."
            ]
        ),
        Voice(
            slug: "dr-inkrest",
            name: "Dr. Selene Inkrest",
            asset: "LabyrinthCharacterDrSeleneInkrest",
            accentHex: "6B5B8A",
            glyph: "\u{29D6}",
            plainLines: [
                "The lamp was on for this one. It sat down easily.",
                "A page that reads you back, kept anyway. Well done.",
                "I've set two chairs by this page. It may want company later.",
                "Noted without diagnosis. The chapter stays yours to revise.",
                "I set out chairs for a harder page than this one. Glad to be wrong. The lamp stays on.",
                "This page didn't need fixing. It needed a witness. I can do that.",
                "Kept with room around it. Some truths breathe better that way."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D} arrived before the feeling did. That's the good order.",
                "We can leave \u{201C}{word}\u{201D} in the room with the lamp on.",
                "\u{201C}{word}\u{201D} is heavy. Leave it where it is today.",
                "I heard \u{201C}{word}\u{201D} lower its voice. That's often when it starts telling the truth."
            ]
        ),
        Voice(
            slug: "zara-finch",
            name: "Zara Finch",
            asset: "LabyrinthCharacterZaraFinch",
            accentHex: "4E7D6B",
            glyph: "\u{25C7}",
            plainLines: [
                "Kept. I checked: this page holds your weight.",
                "Good. Small returns, kept word after kept word.",
                "I marked the way back to this one, in case you need it.",
                "Pocket-sized and useful. My favorite kind of true.",
                "I checked the way back to this page twice. The second check was for me.",
                "This one has a handhold. Good. I marked it before the light changed.",
                "Kept. If the day doubles back, this page knows the side path."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D} is a safe place to stand. I scouted it.",
                "If the day goes sideways, \u{201C}{word}\u{201D} is your exit. Remember it.",
                "\u{201C}{word}\u{201D} holds. I put my weight on it first.",
                "I left a thread from here to \u{201C}{word}\u{201D}. Pull gently."
            ]
        ),
        Voice(
            slug: "lydia-boggle",
            name: "Professor Boggle",
            asset: "LabyrinthCharacterLydiaBoggle",
            accentHex: "D99A2B",
            glyph: "\u{25CE}",
            plainLines: [
                "A home is a spell with the washing-up still in it. Filed accordingly.",
                "That's kitchen-grade magic. The good kind. Kettle\u{2019}s on.",
                "Your ordinary just confessed something marvelous. I heard it.",
                "Label the chaos by room and it almost behaves. See? Kept.",
                "I nearly labeled the marvelous bit by room. Caught myself. Some kitchens should stay haunted.",
                "That ordinary thing winked when you named it. I saw. Into the Book it goes.",
                "Proper domestic enchantment: plain, useful, and refusing to stay plain."
            ],
            wordLines: [
                "Held \u{201C}{word}\u{201D} up to the glint-lens. Marvelous, as suspected.",
                "\u{201C}{word}\u{201D} could hold an extraordinary day without dropping it.",
                "\u{201C}{word}\u{201D} is doing household magic in public. Brave of it.",
                "I checked under \u{201C}{word}\u{201D}. Found wonder dust and one practical answer."
            ]
        ),
        Voice(
            slug: "gwendolyn-mythwright",
            name: "Gwendolyn Mythwright",
            asset: "LabyrinthCharacterGwendolynMythwright",
            accentHex: "5C7046",
            glyph: "\u{274B}",
            plainLines: [
                "Stamped, cross-referenced, and taken completely seriously.",
                "A wonder with evidence behind it. You need not be lonely about it now.",
                "I've got a folder for this. I've got a folder for everything.",
                "The improbable appreciates proper paperwork. So do I.",
                "This went in the wrong folder briefly. There's now a folder for my wrong folders.",
                "Verified: one unlikely thing, behaving exactly like itself.",
                "I've taken this seriously in triplicate. The third copy is for morale."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D} has been entered in the register of verified wonders.",
                "I'm writing a letter to \u{201C}{word}\u{201D}. I expect a reply.",
                "\u{201C}{word}\u{201D} requires a new appendix. Excellent news.",
                "The evidence around \u{201C}{word}\u{201D} is peculiar and therefore promising."
            ]
        ),
        Voice(
            slug: "wicker-eddies",
            name: "Wicker Eddies",
            asset: "LabyrinthCharacterWickerEddies",
            accentHex: "4A3454",
            glyph: "\u{2715}",
            plainLines: [
                "I tried to puncture this one. It held. Annoying.",
                "Kept, and it survived contact with doubt. That\u{2019}s the real kind.",
                "No theatrics in it. I checked twice. Carry on.",
                "I laughed, I stepped toward it, and it didn\u{2019}t flinch. Fine.",
                "I pressed on this one to see if it would break. It didn\u{2019}t. Noting, for once, that I\u{2019}m glad.",
                "I looked for the trick. Found the nerve instead. Annoyingly respectable.",
                "Kept. I object to how sturdy it is, officially and without effect."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D}: I tested it. It rang true. Don\u{2019}t gloat.",
                "Even I can\u{2019}t collapse \u{201C}{word}\u{201D}. It\u{2019}s load-bearing.",
                "\u{201C}{word}\u{201D} stood up to me. Good. A true thing should.",
                "I kicked \u{201C}{word}\u{201D} and hurt my doubt. Educational."
            ]
        ),
        Voice(
            slug: "serenity-brown",
            name: "Serenity Brown",
            asset: "LabyrinthCharacterSerenityBrown",
            accentHex: "3E6E8E",
            glyph: "\u{2727}",
            plainLines: [
                "See? The detour was the whole adventure.",
                "Kept lightly. That\u{2019}s not the same as kept carelessly.",
                "This one gets to be fun forever now.",
                "You stopped white-knuckling it for a second. It shows.",
                "I almost skipped the heavy part of this one. Stayed, this time. It was worth the staying.",
                "This page gets a little flag and a shortcut through the boring parts.",
                "Kept with the windows open. The page immediately improved."
            ],
            wordLines: [
                "\u{201C}{word}\u{201D} is coming with us. It knows the way out.",
                "A whole kingdom could fit inside \u{201C}{word}\u{201D}, doodled small.",
                "\u{201C}{word}\u{201D} packed snacks for the detour. Sensible.",
                "I made \u{201C}{word}\u{201D} a tiny map. It immediately found a better route."
            ]
        )
    ]

    /// A brief, whole-Page reaction. The line is still authored and immediate,
    /// but casting now follows what the reader actually wrote, and a bench of
    /// character-specific dramatic moves competes before one reaches the
    /// margin. The old `note(...)` remains the instant, dependable fallback.
    static func livingNote(
        for input: String,
        prompt: String,
        pageType: BookPageType,
        pageID: String,
        beliefBySlug: [String: Int] = [:],
        priorKeepCount: Int = Int.max,
        avoidingCastSlugs: Set<String> = [],
        patronVoiceSlug: String? = nil,
        recentReceipts: [ReactionReceipt] = []
    ) -> LivingReaction? {
        guard isEligible(input: input, pageType: pageType), priorKeepCount >= 2 else { return nil }
        let excerpt = reactionExcerpt(from: input)
        guard !excerpt.isEmpty else { return nil }

        let signals = reactionSignals(input: input, prompt: prompt, pageType: pageType)
        let pool = priorKeepCount < greeterKeepThreshold
            ? greeterPool(from: availableVoices)
            : availableVoices
        let candidates = pool.flatMap { voice -> [ReactionCandidate] in
            reactionTemplates(for: voice.slug, excerpt: excerpt).map { template in
                let patternID = "\(voice.slug).\(template.id)"
                var score = relevanceScore(for: voice.slug, signals: signals)
                score += moveScore(template.move, signals: signals)
                score += min(12, max(1, beliefBySlug[voice.slug] ?? 20) / 10)
                if voice.slug == patronVoiceSlug { score += 4 }
                if avoidingCastSlugs.contains(voice.slug) { score -= 40 }

                for (distance, receipt) in recentReceipts.reversed().enumerated() {
                    let pressure = max(1, 8 - distance)
                    if receipt.patternID == patternID { score -= 18 + pressure }
                    if receipt.move == template.move { score -= pressure }
                    if receipt.castSlug == voice.slug { score -= pressure * 2 }
                }
                return ReactionCandidate(
                    voice: voice,
                    template: template,
                    score: score,
                    tieBreak: seed(for: "\(pageID)|\(patternID)")
                )
            }
        }
        guard let winner = candidates.max(by: {
            if $0.score == $1.score { return $0.tieBreak < $1.tieBreak }
            return $0.score < $1.score
        }) else { return nil }

        let note = Note(
            castSlug: winner.voice.slug,
            castName: winner.voice.name,
            assetName: winner.voice.asset,
            line: winner.template.line
        )
        guard livingReactionIssues(note: note, excerpt: excerpt).isEmpty else { return nil }
        return LivingReaction(
            note: note,
            receipt: ReactionReceipt(
                castSlug: winner.voice.slug,
                move: winner.template.move,
                patternID: "\(winner.voice.slug).\(winner.template.id)"
            )
        )
    }

    /// Source-level guardrails for the brief reaction surface. These are kept
    /// deliberately plain so authored additions can be audited in focused tests
    /// without pretending a model grader is proof of character fidelity.
    static func livingReactionIssues(note: Note, excerpt: String) -> [String] {
        var issues: [String] = []
        let lowered = note.line.lowercased()
        let wordCount = note.line.split { !$0.isLetter && !$0.isNumber }.count
        if wordCount > 32 { issues.append("too-long") }
        if !note.line.contains(excerpt) { issues.append("not-grounded-in-page") }
        if note.line.contains("{") || note.line.contains("}") { issues.append("unfilled-template") }
        let presumptions = [
            "you feel ", "you felt ", "you are anxious", "you are depressed",
            "this means you", "deep down", "subconscious", "diagnosis"
        ]
        if presumptions.contains(where: lowered.contains) { issues.append("presumes-inner-state") }
        return issues
    }

    private static func reactionExcerpt(from input: String) -> String {
        let cleaned = input
            .replacingOccurrences(of: "\u{201C}", with: "")
            .replacingOccurrences(of: "\u{201D}", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fragments = cleaned.split(whereSeparator: { ".!?\n".contains($0) }).map(String.init)
        let selected = fragments.max { lhs, rhs in
            excerptScore(lhs) < excerptScore(rhs)
        } ?? cleaned
        let words = selected.split(whereSeparator: \.isWhitespace).map(String.init)
        let excerptLimit = 9
        guard words.count > excerptLimit else {
            return selected.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        }

        let featured = featuredWord(in: selected)?.lowercased()
        let hingeWords: Set<String> = ["but", "yet", "instead", "although", "though", "because", "except"]
        let center = words.firstIndex(where: {
            hingeWords.contains($0.trimmingCharacters(in: .punctuationCharacters).lowercased())
        }) ?? words.firstIndex(where: {
            $0.trimmingCharacters(in: .punctuationCharacters).lowercased() == featured
        }) ?? (words.count / 2)
        let start = max(0, min(words.count - excerptLimit, center - 4))
        return words[start..<(start + excerptLimit)].joined(separator: " ") + "\u{2026}"
    }

    private static func excerptScore(_ text: String) -> Int {
        let words = text.split { !$0.isLetter && !$0.isNumber }
        guard !words.isEmpty else { return Int.min }
        var score = min(words.count, 18)
        if featuredWord(in: text) != nil { score += 8 }
        let lower = text.lowercased()
        if [" but ", " yet ", " instead ", " because ", " though "].contains(where: lower.contains) {
            score += 7
        }
        return score
    }

    private static func reactionSignals(
        input: String,
        prompt: String,
        pageType: BookPageType
    ) -> Set<ReactionSignal> {
        var scores: [ReactionSignal: Int] = [:]
        func add(_ signal: ReactionSignal, _ amount: Int = 1) { scores[signal, default: 0] += amount }
        func scan(_ text: String, weight: Int) {
            let lower = " " + text.lowercased() + " "
            let lexicon: [(ReactionSignal, [String])] = [
                (.language, [" word", " wrote", " sentence", " name", " read", " said", " called", " letter"]),
                (.evidence, [" saw", " noticed", " exactly", " detail", " proved", " evidence", " because", " counted"]),
                (.route, [" walk", " road", " path", " street", " bus", " train", " returned", " left", " arrived", " detour"]),
                (.domestic, [" kitchen", " kettle", " cup", " window", " garden", " dishes", " laundry", " table", " room", " house"]),
                (.wonder, [" strange", " magic", " moon", " star", " rain", " shadow", " glowed", " impossible", " wonder", " light"]),
                (.resistance, [" but", " yet", " refused", " couldn", " wouldn", " hard", " wrong", " argued", " doubt", " despite"]),
                (.relationship, [" friend", " mother", " father", " sister", " brother", " neighbor", " together", " helped", " held", " told me"]),
                (.play, [" laugh", " joke", " game", " danced", " silly", " fun", " grinned", " surprise"]),
                (.making, [" made", " built", " drew", " painted", " cooked", " planted", " fixed", " sewed", " carved"]),
                (.memory, [" remembered", " used to", " again", " still", " once", " childhood", " years ago", " forgot"]),
                (.choice, [" chose", " decided", " instead", " stayed", " left", " kept", " turned", " said no", " said yes"]),
                (.unfinished, [" maybe", " not sure", " don\u{2019}t know", " don't know", " almost", " unfinished", " someday"])
            ]
            for (signal, terms) in lexicon where terms.contains(where: lower.contains) { add(signal, weight) }
        }
        scan(input, weight: 3)
        scan(prompt, weight: 1)
        if input.contains("?") { add(.unfinished, 3) }
        switch pageType.rawValue {
        case "souvenir", "illuminatedPhoto": add(.evidence, 2); add(.wonder)
        case "diary": add(.memory)
        case "fieldNote", "quest": add(.route, 2); add(.evidence)
        default: break
        }
        if scores.isEmpty { add(.evidence) }
        return Set(scores.filter { $0.value > 0 }.map(\.key))
    }

    private static func relevanceScore(for slug: String, signals: Set<ReactionSignal>) -> Int {
        let affinities: [String: [ReactionSignal: Int]] = [
            "pippa-pilcrow": [.language: 9, .play: 9, .making: 4, .wonder: 3],
            "professor-thaddeus-mook": [.evidence: 9, .resistance: 8, .choice: 6, .language: 3],
            "penny-blackletter": [.evidence: 9, .memory: 8, .domestic: 4, .language: 3],
            "dr-inkrest": [.relationship: 9, .unfinished: 8, .resistance: 6, .memory: 4],
            "zara-finch": [.route: 10, .choice: 8, .making: 4, .resistance: 3],
            "lydia-boggle": [.domestic: 10, .making: 7, .wonder: 6, .play: 3],
            "gwendolyn-mythwright": [.wonder: 10, .evidence: 7, .memory: 4, .unfinished: 3],
            "wicker-eddies": [.resistance: 10, .evidence: 7, .choice: 7, .unfinished: 3],
            "serenity-brown": [.play: 10, .route: 7, .relationship: 6, .choice: 4]
        ]
        return affinities[slug, default: [:]].reduce(0) { total, pair in
            total + (signals.contains(pair.key) ? pair.value : 0)
        }
    }

    private static func moveScore(_ move: ReactionMove, signals: Set<ReactionSignal>) -> Int {
        let affinities: [ReactionMove: Set<ReactionSignal>] = [
            .delight: [.wonder, .play],
            .objection: [.resistance, .choice],
            .recognition: [.evidence, .memory],
            .question: [.unfinished, .language],
            .teasing: [.play, .language],
            .protection: [.relationship, .resistance],
            .recruitment: [.route, .making, .play],
            .witness: [.relationship, .memory, .evidence]
        ]
        return affinities[move, default: []].filter(signals.contains).count * 4
    }

    private static func reactionTemplates(for slug: String, excerpt: String) -> [ReactionTemplate] {
        let quote = "\u{201C}\(excerpt)\u{201D}"
        switch slug {
        case "pippa-pilcrow":
            return [
                ReactionTemplate(id: "loose-floorboard", move: .delight, line: "\(quote) has a loose floorboard in it. I jumped on the exact word where the page changed direction."),
                ReactionTemplate(id: "stolen-line", move: .teasing, line: "I stole \(quote) for half a second. It wriggled back because the rest of your sentence knew its name."),
                ReactionTemplate(id: "grew-legs", move: .recognition, line: "There. \(quote) is where the page grew legs. I've put the punctuation on lookout.")
            ]
        case "professor-thaddeus-mook":
            return [
                ReactionTemplate(id: "operative-evidence", move: .recognition, line: "The operative evidence is \(quote). I attempted to classify the turn; it objected in complete sentences."),
                ReactionTemplate(id: "checked-record", move: .objection, line: "I objected to \(quote), then checked the record. Irritatingly, your own detail sustains it."),
                ReactionTemplate(id: "harder-question", move: .question, line: "\(quote) doesn't answer the easy question. Good. I have filed the harder one in red.")
            ]
        case "penny-blackletter":
            return [
                ReactionTemplate(id: "own-card", move: .recognition, line: "I put \(quote) on its own card. The detail inside it's holding up the rest of the page."),
                ReactionTemplate(id: "quiet-drawer", move: .witness, line: "\(quote) goes in the quiet drawer. It's the sort of exact thing the whole day might need later."),
                ReactionTemplate(id: "small-hinge", move: .question, line: "I indexed \(quote), then found the small turn inside it. I'm leaving that turn a little unsolved.")
            ]
        case "dr-inkrest":
            return [
                ReactionTemplate(id: "chair-beside", move: .witness, line: "I left a chair beside \(quote). It doesn't need explaining past what you actually wrote."),
                ReactionTemplate(id: "mark-breath", move: .question, line: "The quiet turn is \(quote). I won't pry it open; I'm only marking where the page breathed."),
                ReactionTemplate(id: "room-around", move: .protection, line: "I kept the room around \(quote). Nothing in your sentence asked to be diagnosed, only witnessed.")
            ]
        case "zara-finch":
            return [
                ReactionTemplate(id: "handhold", move: .protection, line: "\(quote) is the handhold. If the page doubles back later, that's the place I'd mark."),
                ReactionTemplate(id: "next-circuit", move: .recruitment, line: "I'm taking \(quote) on the next circuit. It already knows where the sentence changed roads."),
                ReactionTemplate(id: "tested-route", move: .recognition, line: "I tested the route through \(quote). It holds without pretending the ground was easy.")
            ]
        case "lydia-boggle":
            return [
                ReactionTemplate(id: "kitchen-spell", move: .delight, line: "\(quote) is kitchen-grade spellwork: one ordinary thing caught behaving marvelously in public."),
                ReactionTemplate(id: "glint-lens", move: .recognition, line: "I held \(quote) to the glint-lens. The practical bit and the marvelous bit are the same bit."),
                ReactionTemplate(id: "put-kettle-on", move: .recruitment, line: "\(quote) has made the ordinary house sit up. I'm putting the kettle on before it gets ideas.")
            ]
        case "gwendolyn-mythwright":
            return [
                ReactionTemplate(id: "verified-wonder", move: .delight, line: "Verified: \(quote), an unlikely thing behaving exactly like itself. I have opened a folder with room to grow."),
                ReactionTemplate(id: "evidence-peculiar", move: .recognition, line: "The evidence in \(quote) is peculiar and therefore excellent. I'm cross-referencing the ordinary world."),
                ReactionTemplate(id: "formal-letter", move: .question, line: "I'm writing a formal letter to \(quote). If it answers, we shall need another appendix.")
            ]
        case "wicker-eddies":
            return [
                ReactionTemplate(id: "bit-hinge", move: .objection, line: "I bit down on \(quote). It held. That's inconvenient evidence in its favor."),
                ReactionTemplate(id: "looked-for-trick", move: .recognition, line: "I looked for the trick in \(quote). Found the nerve instead. Annoyingly respectable."),
                ReactionTemplate(id: "cross-examination", move: .question, line: "\(quote) survived cross-examination without becoming neat. Fine. The untidy part may stay.")
            ]
        case "serenity-brown":
            return [
                ReactionTemplate(id: "detour", move: .delight, line: "\(quote) is where the detour admitted it was the adventure. I drew it a tiny flag."),
                ReactionTemplate(id: "side-door", move: .recruitment, line: "I found a way round in \(quote). It skips the boring explanation and goes straight to the alive bit."),
                ReactionTemplate(id: "kept-lightly", move: .witness, line: "I kept \(quote) lightly, not carelessly. The sentence can breathe and still belong here.")
            ]
        default:
            return []
        }
    }

    /// Lookup for rendering a voice that was already chosen. Deliberately
    /// unfiltered: a note kept while a folio was owned must keep its face and
    /// its name in the archive forever, whatever happens to the entitlement
    /// afterwards. Filtering belongs at selection, not at display.
    static func voice(forSlug slug: String) -> Voice? {
        voices.first { $0.slug == slug }
    }

    /// Cast who exist only inside a folio this reader has not bought.
    ///
    /// `NarrativePackRegistry.entities` is entitlement-gated, so a character in
    /// a locked pack is genuinely absent from the world — no relationships, no
    /// portrait in the Cast, no business of their own. Letting them write in the
    /// margins anyway introduces the reader to somebody who does not exist for
    /// them, which reads as a trailer for a character rather than a friend.
    static var lockedSlugs: Set<String> {
        let present = Set(NarrativePackRegistry.entities.map(\.id))
        let everybody = Set(NarrativePackRegistry.bundledPacks.flatMap(\.entities).map(\.id))
        return everybody.subtracting(present)
    }

    /// The margins this reader can actually be written in by.
    static var availableVoices: [Voice] {
        let locked = lockedSlugs
        return voices.filter { !locked.contains($0.slug) }
    }

    /// F3: until the library matures, the margins belong to the greeters -
    /// love needs repetition, and nine faces at once is a crowd.
    ///
    /// Two of the four live in a locked folio, so the clamp resolves against
    /// what the reader owns. It never returns empty: a clamp that filtered
    /// everybody out would silence the margins entirely on exactly the keeps
    /// that matter most.
    static let greeterSlugs: Set<String> = [
        "pippa-pilcrow", "professor-thaddeus-mook", "penny-blackletter", "zara-finch"
    ]

    static var availableGreeterSlugs: Set<String> {
        let owned = greeterSlugs.subtracting(lockedSlugs)
        return owned.isEmpty ? greeterSlugs.intersection(Set(availableVoices.map(\.slug))) : owned
    }

    static func greeterPool(from pool: [Voice]) -> [Voice] {
        let greeters = availableGreeterSlugs
        let clamped = pool.filter { greeters.contains($0.slug) }
        return clamped.isEmpty ? pool : clamped
    }

    static let greeterKeepThreshold = 12

    /// Added to the patron's Belief weight in the margin lottery once the
    /// greeter clamp lifts. Against the base glow of 20 this makes the patron
    /// roughly a quarter of a mature reader's notes: recurring enough to read
    /// as a relationship, rare enough that the other eight still exist.
    static let patronMarginWeightBonus = 30

    /// F1: the guaranteed first-friend note on the reader's first eligible keep.
    static let firstKeepNote = Note(
        castSlug: "pippa-pilcrow",
        castName: "Pippa Pilcrow",
        assetName: "LabyrinthCharacterPilcrow",
        line: "You went out and caught a real one. First page in, and it has a pulse: I told the margins you\u{2019}d be good at this."
    )

    /// The same beat, from somebody every reader has. Pippa is the better
    /// first friend and keeps the part whenever she is owned; this exists so
    /// that a reader without the folio is met by a real relationship rather
    /// than by an advertisement for one.
    static let firstKeepNoteUnlocked = Note(
        castSlug: "zara-finch",
        castName: "Zara Finch",
        assetName: "LabyrinthCharacterZaraFinch",
        line: "You went out and caught a real one. First page in, and it has a pulse: I've brought a hundred people to that table and I still stopped to read yours."
    )

    /// F1 resolved against what the reader owns.
    static var openingKeepNote: Note {
        lockedSlugs.contains(firstKeepNote.castSlug) ? firstKeepNoteUnlocked : firstKeepNote
    }

    /// F2: the second keep is witnessed twice: Mook files it, Pippa scrawls underneath.
    static let secondKeepDuetNote = Note(
        castSlug: "professor-thaddeus-mook",
        castName: "Professor Mook",
        assetName: "LabyrinthCharacterMook",
        line: "A second page, filed correctly and on time. I'm noting the beginning of a pattern.",
        rejoinderName: "Pippa Pilcrow",
        rejoinderAsset: "LabyrinthCharacterPilcrow",
        rejoinderLine: "Ignore the stamp: he underlined your good word twice when he thought no one was looking."
    )

    /// The duet needs two people, and both of its performers live in the same
    /// locked folio. Without them the beat is a single witness rather than a
    /// clumsy substitution: Penny files, and nobody scrawls underneath.
    static let secondKeepNoteUnlocked = Note(
        castSlug: "penny-blackletter",
        castName: "Penny Blackletter",
        assetName: "LabyrinthCharacterPennyBlackletter",
        line: "A second page, and the hand is the same as the first. I notice that sort of thing professionally. I'm noting the beginning of a pattern."
    )

    /// F2 resolved against what the reader owns.
    static var secondKeepNote: Note {
        let locked = lockedSlugs
        guard !locked.contains(secondKeepDuetNote.castSlug) else { return secondKeepNoteUnlocked }
        // The filer is owned but the rejoinder is not: keep the note, drop the
        // scrawl, rather than printing a name the reader cannot meet.
        guard let rejoinder = secondKeepDuetNote.rejoinderName,
              let slug = voices.first(where: { $0.name == rejoinder })?.slug,
              locked.contains(slug)
        else { return secondKeepDuetNote }
        var solo = secondKeepDuetNote
        solo.rejoinderName = nil
        solo.rejoinderAsset = nil
        solo.rejoinderLine = nil
        return solo
    }

    /// The Book's own gentle acknowledgement of a keep too thin to earn a full
    /// cast note, so the keep moment is never met with silence. Deliberately
    /// milestone-free: it claims nothing, so it never spends the first-friend or
    /// duet beat, and it lives outside the eligibility/keep-count accounting.
    static let floorLines = [
        "Kept. Short and true is still true.",
        "A small page, shelved. It's done its bit.",
        "Even a few words hold their shape here. Kept.",
        "I took it exactly as it was. Nothing has to be longer to be kept."
    ]

    /// A Story Page choice belongs to the reader as a decision, not as prose
    /// they wrote or a detail they observed. Answer the turn without feeding
    /// its authored label into the sentence-reaction templates.
    static func fictionChoiceNote(for choices: [String]) -> Note? {
        guard let choice = choices.first?.trimmingCharacters(
            in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”"))
        ), !choice.isEmpty else { return nil }
        let sentenceEnd = choice.last.map { ".!?".contains($0) } == true ? "" : "."
        return Note(
            castSlug: "book-sprite",
            castName: "The Book",
            assetName: "LabyrinthFaeBookSprite",
            line: "You chose “\(choice)”\(sentenceEnd) I felt the page change weight."
        )
    }

    /// Private logs that must never be quoted back by a character in the
    /// margin. This is deliberately separate from the edition-binding list:
    /// rest may contribute to a private printed summary without becoming cast
    /// dialogue in the live Book.
    private static let privateReactionTypes: Set<BookPageType> = [.body, .fuel, .rest]

    /// A floor note for a public keep that fell short of the substance bar but
    /// still put ink on the page. Nil for private logs and truly empty keeps, and
    /// nil once the keep is substantial enough for a real cast voice (`isEligible`).
    static func floorNote(for input: String, pageType: BookPageType, pageID: String) -> Note? {
        guard !privateReactionTypes.contains(pageType) else { return nil }
        guard !isEligible(input: input, pageType: pageType) else { return nil }
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let wordCount = trimmed.split { !$0.isLetter && !$0.isNumber }.count
        guard wordCount >= 1 else { return nil }
        let seed = seed(for: pageID)
        let line = floorLines[Int((seed >> 8) % UInt64(floorLines.count))]
        return Note(
            castSlug: "book-sprite",
            castName: "The Book",
            assetName: "LabyrinthFaeBookSprite",
            line: line
        )
    }

    /// True when a keep is substantial enough (and public enough) to earn ink.
    /// Mirrors the guards that already open `note(...)`.
    static func isEligible(input: String, pageType: BookPageType) -> Bool {
        guard !privateReactionTypes.contains(pageType) else { return false }
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.split { !$0.isLetter && !$0.isNumber }.count >= 3
    }

    /// Keeps that have earned (or could have earned) a margin note, derived
    /// from the archive, never stored. This mirrors `note(...)`: generated
    /// pages can show a toast too, so they must count toward the first/second
    /// keep gates.
    static func eligiblePages(in days: [BookDay]) -> [BookPage] {
        days.flatMap(\.pages)
            .filter { isEligible(input: $0.userInput, pageType: $0.type) }
            .sorted {
                if $0.createdAt == $1.createdAt { return $0.id < $1.id }
                return $0.createdAt < $1.createdAt
            }
    }

    /// How many prior keeps have earned (or could have earned) a margin note -
    /// derived from the archive, never stored.
    static func eligibleKeepCount(in days: [BookDay]) -> Int {
        eligiblePages(in: days).count
    }

    static func recentCastSlugs(
        in days: [BookDay],
        limit: Int,
        beliefBySlug: [String: Int] = [:]
    ) -> [String] {
        guard limit > 0 else { return [] }
        let livingSlugs = ReactionReceipt.recent(in: days, limit: limit).map(\.castSlug)
        if !livingSlugs.isEmpty { return livingSlugs }
        var slugs: [String] = []
        for (priorCount, page) in eligiblePages(in: days).enumerated() {
            let avoid = priorCount < 2 ? Set<String>() : Set(slugs.suffix(1))
            if let note = note(
                for: page.userInput,
                pageType: page.type,
                pageID: page.id,
                beliefBySlug: beliefBySlug,
                priorKeepCount: priorCount,
                avoidingCastSlugs: avoid
            ) {
                slugs.append(note.castSlug)
            }
        }
        return Array(slugs.suffix(limit))
    }

    /// The special note when a kept souvenir clears the Story Spark bar -
    /// the Book itself answers, promising the door that the caller is already
    /// preparing.
    static let sparkNote = Note(
        castSlug: "book-sprite",
        castName: "The Book",
        assetName: "LabyrinthFaeBookSprite",
        line: "That sentence is glowing at the edges. Somewhere in the Stacks, a door is being drawn."
    )

    /// The Almanac's own line on a celebration day: a calendar gift, keyed to
    /// the real world's clock and never to the reader's performance.
    static func festivalNote(celebrationID: String, commonName: String) -> Note {
        let line: String
        switch celebrationID {
        case "imbolc": line = "Something under the snow has decided to live. Your page is part of the evidence."
        case "ostara": line = "The scales tipped toward light today. This page leans with them."
        case "beltane": line = "Greenfire weather. I press your page while the sap is loud."
        case "litha": line = "The longest light, and you spent a little of it here. Rich."
        case "lughnasadh": line = "First harvest. I bind early sheaves: this one is in."
        case "mabon": line = "The second rebalancing. This page is weighed and found honest."
        case "samhain": line = "The veil is thin; your page slipped through easily tonight."
        case "yule": line = "The darkest class of the year, and still you brought ink. Noted, warmly."
        default: line = "The Almanac is watching tonight. It saw this page and approved."
        }
        return Note(
            castSlug: "almanac",
            castName: "The Almanac: \(commonName)",
            assetName: "LabyrinthFaeBookSprite",
            line: line
        )
    }

    /// Words that clear the five-letter bar but say nothing about the reader.
    /// Featuring one of these is worse than staying generic: the Book claims to
    /// have noticed something and then names "everything".
    ///
    /// Shared with the echo matcher (`KeepEcho`) and the vivid-word counter in
    /// `StoryEngine`: all three are asking the same question, "is this word
    /// load-bearing?", and all three were letting the empty ones through.
    static let stopWords: Set<String> = [
        // Function words and connectives.
        "about", "after", "again", "against", "along", "among", "around",
        "because", "before", "behind", "being", "beside", "between", "beyond",
        "could", "during", "every", "first", "however", "instead", "other",
        "perhaps", "really", "since", "their", "there", "these", "those",
        "though", "although", "through", "throughout", "toward", "towards",
        "under", "until", "where", "which", "while", "whether", "within",
        "without", "would", "should", "might", "shall", "still", "anyway",
        // Contraction stems left behind by splitting on letters only: without
        // these, "couldn't" features the word "couldn".
        "couldn", "wouldn", "shouldn", "doesn", "didn", "wasn", "weren",
        "haven", "hasn", "hadn", "aren", "isn", "won", "don",
        // Reflexives.
        "myself", "yourself", "himself", "herself", "itself", "oneself",
        "ourselves", "yourselves", "themselves",
        // Long but empty: the words that beat every concrete noun on length.
        "something", "anything", "everything", "nothing", "someone",
        "everyone", "anyone", "nobody", "somebody", "anybody", "everybody",
        "somewhere", "anywhere", "everywhere", "nowhere",
        "yesterday", "tomorrow", "today", "sometimes",
        // Generic verbs and hedges.
        "going", "getting", "gonna", "wanna", "kinda", "sorta", "guess",
        "thing", "things", "stuff", "think", "knew", "know", "seem", "seems",
        "seemed", "feel", "felt", "pretty", "little", "much", "quite",
        "rather", "always", "never", "often", "usually", "maybe"
    ]

    /// Abstraction suffixes. A concrete word is what makes a page feel read;
    /// "kindness" and "attention" are the reader's conclusions, not their
    /// evidence. A mild nudge, never a veto.
    private static let abstractSuffixes = ["ness", "tion", "sion", "ment", "ity", "ance", "ence"]

    /// Ordinary English, held in base form. These are real words: unlike
    /// `stopWords` they carry meaning, but they are the words *every* sentence
    /// contains, so quoting one back proves nothing. Rarity is what makes a
    /// featured word feel noticed: "kestrel" is evidence, "imagined" is not.
    ///
    /// Inflections are handled by `stems(of:)`, so only base forms belong here.
    /// Deliberately excluded, even where frequent: concrete and sensory nouns
    /// (kettle, hedge, lamp, frost, light), which are exactly what should win.
    private static let commonplaceWords: Set<String> = [
        // Everyday verbs.
        "allow", "agree", "appear", "arrive", "become", "begin", "believe",
        "bring", "build", "carry", "catch", "cause", "change", "check",
        "choose", "clean", "close", "consider", "continue", "cook", "cover",
        "create", "decide", "drink", "drive", "enjoy", "expect", "explain",
        "finish", "follow", "forget", "given", "happen", "imagine", "include",
        "learn", "leave", "listen", "manage", "mention", "notice", "offer",
        "order", "prepare", "produce", "provide", "raise", "reach", "read",
        "realize", "realise", "receive", "remember", "remain", "require",
        "return", "seemed", "sitting", "sleep", "smell", "sound", "speak",
        "spend", "stand", "start", "stopped", "suggest", "support", "taste",
        "teach", "thank", "touch", "trying", "turned", "understand", "visit",
        "waiting", "walk", "wanted", "watch", "wash", "wonder", "worry",
        "write", "boil", "look", "park", "play", "move", "live", "hold",
        "help", "keep", "call", "talk", "show", "hear", "find", "give",
        "make", "take", "come", "need", "want", "work", "went", "said",
        // Everyday adjectives.
        "able", "actual", "amazing", "beautiful", "better", "bright", "busy",
        "certain", "clear", "close", "common", "current", "different",
        "difficult", "early", "easy", "empty", "entire", "exact", "extra",
        "funny", "general", "great", "happy", "hard", "heavy", "important",
        "interesting", "large", "later", "lovely", "major", "normal", "nice",
        "perfect", "personal", "possible", "quick", "quiet", "ready", "real",
        "recent", "right", "serious", "several", "similar", "simple", "single",
        "small", "sorry", "special", "strong", "sure", "sweet", "terrible",
        "tired", "total", "true", "usual", "various", "weird", "whole",
        "wrong", "young", "better", "worse", "worst",
        // Everyday nouns: structural, social, and abstract.
        "answer", "area", "because", "body", "change", "child", "children",
        "class", "company", "control", "course", "day", "detail", "door",
        "end", "evening", "experience", "face", "fact", "family", "father",
        "feeling", "friend", "group", "hand", "head", "home", "hour", "house",
        "idea", "issue", "job", "kind", "level", "life", "list", "lunch",
        "matter", "member", "minute", "moment", "money", "month", "morning",
        "mother", "name", "night", "number", "office", "order", "others",
        "parent", "part", "people", "person", "phone", "picture", "piece",
        "place", "plan", "point", "problem", "process", "question", "reason",
        "result", "room", "school", "sense", "service", "side", "sort",
        "story", "student", "system", "table", "team", "time", "town",
        "water", "week", "woman", "women", "word", "work", "world", "year",
        "afternoon", "weekend", "minutes", "hours", "days", "weeks", "years",
        "everyday", "anymore", "already", "enough", "another", "myself"
    ]

    /// Plausible base forms of an inflected word, so the commonplace list can
    /// stay in base form: "imagined" reaches "imagine", "parking" reaches
    /// "park", "stopped" reaches "stop".
    private static func stems(of word: String) -> [String] {
        var stems: [String] = []

        func addStem(droppingLast count: Int, appending suffix: String = "") {
            guard word.count > count else { return }
            let base = String(word.dropLast(count))
            stems.append(base + suffix)
            // A doubled final consonant is an inflection artefact: stopped → stop.
            if suffix.isEmpty, base.count >= 3, let last = base.last,
               base.dropLast().last == last, !"aeiou".contains(last) {
                stems.append(String(base.dropLast()))
            }
        }

        if word.hasSuffix("ing") {
            addStem(droppingLast: 3)
            addStem(droppingLast: 3, appending: "e")
        }
        if word.hasSuffix("ed") {
            addStem(droppingLast: 2)
            addStem(droppingLast: 2, appending: "e")
        }
        if word.hasSuffix("ies") { addStem(droppingLast: 3, appending: "y") }
        if word.hasSuffix("es") { addStem(droppingLast: 2) }
        if word.hasSuffix("s") { addStem(droppingLast: 1) }
        if word.hasSuffix("ly") { addStem(droppingLast: 2) }
        return stems
    }

    /// Whether the word is ordinary enough that featuring it says nothing.
    private static func isCommonplace(_ word: String) -> Bool {
        if commonplaceWords.contains(word) { return true }
        return stems(of: word).contains { commonplaceWords.contains($0) }
    }

    /// How strongly a word deserves to be the one the Book quotes back.
    ///
    /// The previous heuristic was pure length, which lost almost every sentence
    /// it was given: the longest word in ordinary writing is usually the
    /// emptiest one. Proper nouns win outright: a name or a place is the
    /// strongest possible evidence that the Book read *this* page and not a
    /// page-shaped average. Length survives only as a tiebreaker, capped so a
    /// long abstraction can never outrank a short concrete noun.
    private static func salience(of word: String, isProperNoun: Bool) -> Int {
        var score = min(word.count, 9) / 3
        if isProperNoun { score += 12 }
        // Hedges and intensifiers: "probably", "actually", "completely".
        if word.hasSuffix("ly") { score -= 4 }
        if abstractSuffixes.contains(where: { word.hasSuffix($0) }) { score -= 1 }
        return score
    }

    /// Every word eligible to be featured, paired with whether it reads as a
    /// proper noun: capitalised somewhere other than the start of a sentence,
    /// so an ordinary word opening a sentence is not mistaken for a name.
    private static func featurableWords(in input: String) -> [(word: String, isProperNoun: Bool)] {
        // A reader typing in caps is not naming anything. Without this, every
        // word after the first in "WENT TO THE MARKET" reads as a proper noun.
        let capitalisationIsMeaningful = input.contains { $0.isLowercase }
        var words: [(word: String, isProperNoun: Bool)] = []
        var current = ""
        var currentOpenedSentence = false
        var sentenceStartPending = true

        func flush() {
            guard !current.isEmpty else { return }
            let isProperNoun = capitalisationIsMeaningful
                && (current.first?.isUppercase ?? false)
                && !currentOpenedSentence
            words.append((current, isProperNoun))
            current = ""
        }

        for character in input {
            if character.isLetter {
                if current.isEmpty {
                    currentOpenedSentence = sentenceStartPending
                    sentenceStartPending = false
                }
                current.append(character)
            } else {
                flush()
                if character == "." || character == "!" || character == "?" || character == "\n" {
                    sentenceStartPending = true
                }
            }
        }
        flush()

        return words.filter { candidate in
            let lowercased = candidate.word.lowercased()
            guard lowercased.count >= 5, !stopWords.contains(lowercased) else { return false }
            // A name stays eligible however ordinary it looks as a word -
            // "Rose" and "Baker" are evidence when they name someone.
            return candidate.isProperNoun || !isCommonplace(lowercased)
        }
    }

    /// Every load-bearing word in a piece of the reader's ink, lowercased and
    /// de-duplicated.
    ///
    /// Shared with `ReaderAtlas` so the maps the Book draws of the reader are
    /// drawn in the same vocabulary the margin voice quotes back from. The two
    /// have to agree about what counts as a word worth noticing, or the Book
    /// would draw a map out of words it would never bother to mention.
    static func loadBearingWords(in input: String) -> [String] {
        var seen = Set<String>()
        var words: [String] = []
        for candidate in featurableWords(in: input) {
            let lowercased = candidate.word.lowercased()
            if seen.insert(lowercased).inserted { words.append(lowercased) }
        }
        return words
    }

    /// The load-bearing word in the input, or nil when the sentence offers
    /// nothing worth quoting back: in which case the caller falls through to a
    /// plain line rather than featuring an empty word.
    ///
    /// Proper nouns keep the reader's own capitalisation, so a name returns as
    /// "Marguerite" and not "marguerite". Everything else is lowercased, as
    /// before, because the surrounding lines set it in quotation marks
    /// mid-sentence.
    static func featuredWord(in input: String) -> String? {
        // One entry per distinct word. A name capitalised at any occurrence is
        // a name at every occurrence, so the flag is OR-ed across them.
        var distinct: [String: (display: String, isProperNoun: Bool)] = [:]
        for candidate in featurableWords(in: input) {
            let key = candidate.word.lowercased()
            if candidate.isProperNoun {
                distinct[key] = (candidate.word, true)
            } else if distinct[key] == nil {
                distinct[key] = (key, false)
            }
        }

        var best: (word: String, score: Int)?
        for (key, entry) in distinct {
            let score = salience(of: key, isProperNoun: entry.isProperNoun)
            guard let current = best else {
                best = (entry.display, score)
                continue
            }
            // A total order, so the same input always features the same word:
            // score, then length, then alphabetically.
            if score > current.score
                || (score == current.score && entry.display.count > current.word.count)
                || (score == current.score
                    && entry.display.count == current.word.count
                    && entry.display < current.word) {
                best = (entry.display, score)
            }
        }
        return best?.word
    }

    /// FNV-1a: stable across launches, unlike `hashValue`.
    /// The daytime braid-anticipation cue for a keep. Returns nil at the first
    /// keep of the day (nothing to gather yet) and once the braid is already
    /// available in the evening (the ember and the braid card take over). The
    /// count is how many pages were kept earlier today, before this one.
    static func braidGatheringLine(
        keptEarlierToday: Int,
        currentInput: String = "",
        now: Date = Date()
    ) -> String? {
        guard keptEarlierToday >= 1 else { return nil }
        guard !BookSchedule.isBraidSurfaceTime(now) else { return nil }
        let threadsNow = keptEarlierToday + 1
        let namedThread = featuredWord(in: currentInput).map { "the \($0)" }
        let options: [String]
        switch threadsNow {
        case 2:
            if let namedThread {
                options = [
                    "That makes two threads today. I\u{2019}m keeping \(namedThread) beside the first for tonight.",
                    "\(namedThread.capitalized) makes two. I\u{2019}ll braid them together this evening.",
                    "Second thread caught: \(namedThread). The Book of You is starting to gather."
                ]
            } else {
                options = [
                    "That's two threads today. Tonight I braid them together.",
                    "Two now. I'm keeping them side by side for this evening's braid.",
                    "Second thread caught. The Book of You is starting to gather."
                ]
            }
        case 3:
            if let namedThread {
                options = [
                    "\(namedThread.capitalized) makes three threads now: enough for a strong braid tonight.",
                    "That\u{2019}s three, with \(namedThread) among them. Tonight\u{2019}s Book of You'll have real weight.",
                    "Third thread: \(namedThread). The braid is going to hold beautifully this evening."
                ]
            } else {
                options = [
                    "Three threads now: enough for a strong braid tonight.",
                    "That's three. Tonight's Book of You'll have real weight.",
                    "Third thread. The braid is going to hold beautifully this evening."
                ]
            }
        default:
            if let namedThread {
                options = [
                    "\(namedThread.capitalized) joins \(threadsNow) threads gathered for tonight\u{2019}s braid.",
                    "\(threadsNow) now, including \(namedThread). The Book of You is getting richer by the hour.",
                    "Another thread for the evening braid: \(namedThread), and \(threadsNow) in all."
                ]
            } else {
                options = [
                    "That's \(threadsNow) threads gathered for tonight's braid.",
                    "\(threadsNow) now. The Book of You is getting richer by the hour.",
                    "Another thread for the evening braid: \(threadsNow) and counting."
                ]
            }
        }
        let index = Int(seed(for: "braid-gathering-\(threadsNow)") % UInt64(options.count))
        return options[index]
    }

    static func seed(for pageID: String) -> UInt64 {
        pageID.unicodeScalars.reduce(into: UInt64(1_469_598_103_934_665_603)) {
            $0 = ($0 ^ UInt64($1.value)) &* 1_099_511_628_211
        }
    }

    /// Nil when the keep is too thin to deserve ink (fewer than 3 words) or the
    /// page is one of the intimate log types that the cast never comments on.
    static func note(
        for input: String,
        pageType: BookPageType,
        pageID: String,
        beliefBySlug: [String: Int] = [:],
        priorKeepCount: Int = Int.max,
        avoidingCastSlugs: Set<String> = [],
        patronVoiceSlug: String? = nil
    ) -> Note? {
        guard isEligible(input: input, pageType: pageType) else { return nil }
        // The first-friend claim and the duet outrank the belief roll entirely.
        if priorKeepCount == 0 { return openingKeepNote }
        if priorKeepCount == 1 { return secondKeepNote }

        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        // Until the library matures, the margins belong to the four greeters.
        let pool = priorKeepCount < greeterKeepThreshold
            ? greeterPool(from: availableVoices)
            : availableVoices

        let seed = seed(for: pageID)
        // Weighted pick: a cast member's effective Belief is their share of the
        // margins. Unknown slugs fall back to the base glow of 20.
        //
        // The reader's patron takes a larger share once the greeter clamp has
        // lifted: the character who took an interest at the naming starts
        // actually turning up. Deliberately a weight and not a guarantee: a
        // patron who answered every keep would be a mascot, and the margins
        // would stop being a place other people can surprise you from. Before
        // the clamp lifts this does nothing, because the first four faces are
        // still earning their repetition.
        let weights = pool.map { voice -> Int in
            let belief = max(1, beliefBySlug[voice.slug] ?? 20)
            let isPatron = voice.slug == patronVoiceSlug
            return isPatron ? belief + patronMarginWeightBonus : belief
        }
        let total = weights.reduce(0, +)
        var pick = Int(seed % UInt64(total))
        var voice = pool[0]
        var voiceIndex = 0
        for (index, weight) in weights.enumerated() {
            if pick < weight {
                voice = pool[index]
                voiceIndex = index
                break
            }
            pick -= weight
        }
        if avoidingCastSlugs.contains(voice.slug),
           let replacement = replacementVoice(in: pool, weights: weights, after: voiceIndex, avoiding: avoidingCastSlugs) {
            voice = replacement
        }
        let word = featuredWord(in: trimmed)
        let linePool = word == nil ? voice.plainLines : voice.plainLines + voice.wordLines
        var line = linePool[Int((seed >> 8) % UInt64(linePool.count))]
        if let word {
            line = line.replacingOccurrences(of: "{word}", with: word)
        }
        return Note(castSlug: voice.slug, castName: voice.name, assetName: voice.asset, line: line)
    }

    private static func replacementVoice(
        in pool: [Voice],
        weights: [Int],
        after selectedIndex: Int,
        avoiding avoided: Set<String>
    ) -> Voice? {
        guard pool.count > 1 else { return nil }
        let candidates = pool.indices.filter { !avoided.contains(pool[$0].slug) }
        guard !candidates.isEmpty else { return nil }
        return candidates.max {
            if weights[$0] == weights[$1] {
                let lhsDistance = ($0 - selectedIndex + pool.count) % pool.count
                let rhsDistance = ($1 - selectedIndex + pool.count) % pool.count
                return lhsDistance > rhsDistance
            }
            return weights[$0] < weights[$1]
        }.map { pool[$0] }
    }
}

/// The sender closes the loop when a real-world invitation comes back with
/// evidence. This outranks the ordinary margin lottery: a character who sent
/// the reader out does not wander away before seeing what returned.
enum LivedMissionReturnMarginalia {
    static func note(
        for surface: SurfacePage,
        readerInput: String,
        priorDays: [BookDay]
    ) -> KeepMarginalia.Note? {
        // A deal called in, or a Neighbour visited: the Book answers itself.
        if let deal = DealReplyMarginalia.note(for: surface, readerInput: readerInput, priorDays: priorDays) {
            return deal
        }
        let metadata = surface.payload.metadata
        let isWicker = metadata["wickerDareID"]?.nonEmpty != nil
        let isMission = metadata["playfulMissionID"]?.nonEmpty != nil
        let isShadow = metadata["variant"] == "shadow-wonder"
        guard isWicker || isMission || isShadow else { return nil }

        let excerpt = clip(readerInput)
        let evidence = excerpt.map { "“\($0)”" } ?? "the proof you brought back"
        let seed = KeepMarginalia.seed(for: "mission-return|\(surface.id)|\(readerInput)")

        if isWicker {
            let completedCount = priorDays
                .flatMap(\.pages)
                .compactMap(\.attributableLivedQuestReceipt)
                .filter { $0.kind == .wickerDare }
                .count
            let lines: [String]
            if completedCount >= 3 {
                lines = [
                    "\(evidence). You have become inconveniently difficult to dismiss. I'm making the next dare sharper.",
                    "I tested \(evidence) for theatrics. Found a lived fact instead. Annoying, durable, and now part of our argument."
                ]
            } else {
                lines = [
                    "You actually brought back \(evidence). Most people bring excuses. I had prepared better insults for those.",
                    "\(evidence) went out into the world and came home on its own legs. Fine. I withdraw exactly one objection.",
                    "Well, well. \(evidence). I'm writing that down so you can't pretend it didn't happen."
                ]
            }
            return KeepMarginalia.Note(
                castSlug: "wicker-eddies",
                castName: "Wicker Eddies",
                assetName: "LabyrinthCharacterWickerEddies",
                line: lines[Int(seed % UInt64(lines.count))]
            )
        }

        if isShadow {
            let lines = [
                "The Dusk Thorn presses one point against \(evidence). Good. Not brighter. Truer. It leaves the mark without drawing blood.",
                "\(evidence), says the Thorn, though it has no mouth. The worn edge held. The dark was evidence, not a verdict.",
                "The Thorn tests \(evidence) and goes still. It only pricks stories that have gone numb. This one moved."
            ]
            return KeepMarginalia.Note(
                castSlug: "dusk-thorn",
                castName: "The Dusk Thorn",
                assetName: "LabyrinthTalismanDuskThorn",
                line: lines[Int(seed % UInt64(lines.count))]
            )
        }

        let slug = metadata["missionHostSlug"]?.nonEmpty ?? "the-book"
        let name = metadata["missionHostName"]?.nonEmpty ?? "The Book"
        let asset = metadata["missionHostAsset"]?.nonEmpty ?? "LabyrinthFaeBookSprite"
        let lines: [String]
        switch slug {
        case "pippa-pilcrow":
            lines = [
                "You came back with \(evidence). I knew the ordinary world had contraband in its pockets.",
                "\(evidence)! It wriggled all the way home. I'm giving the next trouble a longer leash."
            ]
        case "penny-blackletter":
            lines = [
                "I asked for one field detail and you returned \(evidence). Catalogued under: the world was more specific than expected.",
                "\(evidence) gets its own card. The next investigation will begin where this one refused to become generic."
            ]
        case "zara-finch":
            lines = [
                "You took the route and brought back \(evidence). Good. That's a real handhold, not a map pretending.",
                "\(evidence) made it back with you. I'm moving the next marker one honest step farther out."
            ]
        case "serenity-brown":
            lines = [
                "You passed the glint and returned with \(evidence). See? The detour had company in it.",
                "\(evidence) came back from the shared world, not the tidy one in my head. That's the better route."
            ]
        case "lydia-boggle":
            lines = [
                "\(evidence). Proper household fieldwork. The ordinary has been caught doing magic without a permit.",
                "You brought back \(evidence). I checked under it for wonder dust and found the whole room implicated."
            ]
        default:
            lines = [
                "Verified: \(evidence). An unlikely little fact behaved exactly like itself in the field.",
                "You returned with \(evidence). I have opened a new appendix titled The World Answered Back."
            ]
        }
        return KeepMarginalia.Note(
            castSlug: slug,
            castName: name,
            assetName: asset,
            line: lines[Int(seed % UInt64(lines.count))]
        )
    }

    private static func clip(_ text: String) -> String? {
        let words = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard !words.isEmpty else { return nil }
        let clipped = words.prefix(13).joined(separator: " ")
        return clipped + (words.count > 13 ? "…" : "")
    }
}

/// Plain consequences for a Keep, written to sit underneath the cast's reply.
/// The character supplies delight; this supplies causal clarity. It remains a
/// pure shared-core formatter so the receipt can be pinned by focused tests.
enum KeepConsequenceReceipt {
    static func lines(
        beliefDelta: Int,
        firstReadingAwakened: Bool,
        freedWord: String? = nil
    ) -> [String] {
        var lines = ["This Page is safely inside your Book now."]

        if firstReadingAwakened {
            lines.append("I've got enough of your own pages to begin my First Reading.")
        }

        if let freedWord {
            lines.append("You took \u{201C}\(freedWord)\u{201D} back from the Curse.")
        }

        if beliefDelta > 0 {
            lines.append("You noticed something and kept it, so you got \(beliefDelta) Belief.")
        } else if beliefDelta < 0 {
            lines.append("This Page cost \(abs(beliefDelta)) Belief.")
        }

        return Array(lines.prefix(4))
    }
}

/// The visible tick when a kept page warms a cast member's Belief: cause and
/// effect on the relationship layer, at the moment of the cause.
enum BeliefRipple {
    static func line(entityName: String, effectiveBelief: Int) -> String {
        if effectiveBelief >= 60 {
            return "\(entityName) burns a little steadier for it."
        } else if effectiveBelief >= 30 {
            return "\(entityName)\u{2019}s Belief rose."
        }
        return "\(entityName)\u{2019}s Belief stirred."
    }
}

// MARK: - The People of the Book
//
// The register for real people in the reader's life. It is a separate ledger
// from the Cast because the two start under different house rules, but the
// border between them belongs to the reader, not the Book:
//
//   THE READER'S HAND. By default the Book is a witness: it quotes what the
//   reader kept, notices patterns, marks absences and returns, and points
//   attention toward a person: without inventing their words. But this is
//   the reader's book, and blending reality and fiction is the whole game.
//   The reader may at any time write a real person INTO the story: the
//   thread mints a linked custom cast member, and from then on that figure
//   walks the halls like any other cast: letters, story pages, gossip, the
//   lot. The Book never makes that crossing on its own; the reader's hand
//   opens the door, one person at a time.
//
// A thread opens only by the reader's explicit confirmation: the Book may
// suggest ("this name keeps arriving in your own hand"), but it never opens a
// thread on its own, and a declined name rests permanently unless the reader
// changes their mind.

/// Where a real relationship ordinarily happens. These are affordances for
/// attention, not a ranking of importance: a shared home wants different play
/// than a work friendship or a person known mostly through messages.
enum PersonRelationshipSetting: String, Codable, CaseIterable, Equatable, Hashable {
    case sharedHome
    case family
    case friendship
    case work
    case neighborhood
    case community
    case online
    case elsewhere

    var label: String {
        switch self {
        case .sharedHome: return "Shared home"
        case .family: return "Family life"
        case .friendship: return "Friendship"
        case .work: return "Work"
        case .neighborhood: return "Neighborhood"
        case .community: return "Community"
        case .online: return "Online community"
        case .elsewhere: return "Somewhere else"
        }
    }
}

/// The ordinary channel of a relationship. A person can have several; their
/// combination matters more than any single label.
enum PersonContactChannel: String, Codable, CaseIterable, Equatable, Hashable {
    case together
    case text
    case phone
    case video
    case onlinePosts
    case letters
    case occasional

    var label: String {
        switch self {
        case .together: return "Usually together"
        case .text: return "Text"
        case .phone: return "Phone"
        case .video: return "Video calls"
        case .onlinePosts: return "Online posts"
        case .letters: return "Letters"
        case .occasional: return "Occasional meetings"
        }
    }
}

/// How freely the Book may turn its knowledge of a relationship into favors.
/// Witness-only is a hard boundary: the thread can still be remembered, but
/// never becomes an instruction to contact, repair, or deepen the relationship.
enum PersonInvitationPermission: String, Codable, CaseIterable, Equatable, Hashable {
    case playful
    case gentle
    case witnessOnly

    var label: String {
        switch self {
        case .playful: return "Invite play"
        case .gentle: return "Tread gently"
        case .witnessOnly: return "Witness only"
        }
    }
}

enum PersonRelationshipEvidenceKind: String, Codable, Equatable {
    case role
    case setting
    case channel
    case sharedInterest
    case ordinaryRitual
    case boundary
    case season
}

enum PersonRelationshipEvidenceSource: String, Codable, Equatable {
    case readerConfirmed
    case readerAuthored
    case bookInference
    case bookOffered
}

/// One attributable relationship fact. Inferences may eventually arrive here,
/// but must remain visibly different from facts the reader confirmed.
struct PersonRelationshipEvidence: Identifiable, Codable, Equatable {
    var id: String
    var kind: PersonRelationshipEvidenceKind
    var value: String
    var source: PersonRelationshipEvidenceSource
    var recordedDay: String
}

/// The changing shape of one relationship. No closeness score belongs here.
/// The purpose of this profile is to make the Book's invitations fitting: home
/// play at home, asynchronous play across text, work-safe curiosity at work.
struct PersonRelationshipProfile: Codable, Equatable {
    var roles: [String] = []
    var settings: [PersonRelationshipSetting] = []
    var channels: [PersonContactChannel] = []
    var sharedInterests: [String] = []
    var ordinaryRituals: [String] = []
    var boundaries: [String] = []
    var season: String = ""
    var invitationPermission: PersonInvitationPermission = .playful
    /// An optional local bridge to a contact the reader deliberately selected.
    /// The Book's own person id remains authoritative if Contacts later merges
    /// or changes that record.
    var contactIdentifier: String?
    /// Month and day only, captured from the contact the reader picked or typed
    /// in by hand. Never a year: the Book marks the day, it does not keep
    /// anybody's age.
    var birthday: ReaderBirthday?
    var evidence: [PersonRelationshipEvidence] = []

    var isEmpty: Bool {
        roles.isEmpty && settings.isEmpty && channels.isEmpty &&
            sharedInterests.isEmpty && ordinaryRituals.isEmpty &&
            boundaries.isEmpty && season.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            contactIdentifier == nil
    }
}

/// The real-life side of the Book's knowledge graph. This is deliberately not
/// `NarrativeRelationshipEdge`: real people do not acquire simulated warmth,
/// tension, or trust scores. The graph can share the Atlas renderer while its
/// nodes, edges, and provenance remain in a separate factual realm.
enum LifeKnowledgeNodeKind: String, Codable, Equatable {
    case reader
    case person
    case role
    case setting
    case channel
    case interest
    case ritual
    case boundary
    case season
    case page
    case place
    case event
    case community
    case artifact
    case theme
}

struct LifeKnowledgeNode: Identifiable, Codable, Equatable {
    var id: String
    var label: String
    var kind: LifeKnowledgeNodeKind
}

struct LifeKnowledgeEdge: Identifiable, Codable, Equatable {
    var id: String
    var sourceID: String
    var targetID: String
    var label: String
    var provenance: PersonRelationshipEvidenceSource
    var evidenceID: String?
    var recordedDay: String
}

struct LifeKnowledgeGraph: Codable, Equatable {
    var nodes: [LifeKnowledgeNode]
    var edges: [LifeKnowledgeEdge]

    static let empty = LifeKnowledgeGraph(nodes: [], edges: [])

    /// Reuses the existing deterministic Atlas layout without leaking the
    /// fictional relationship simulation into factual people. Weight here is
    /// modest visual hierarchy by node type, never importance or closeness.
    var atlasGraph: NarrativeGraphData {
        let degree = Dictionary(grouping: edges.flatMap { [$0.sourceID, $0.targetID] }, by: { $0 })
            .mapValues(\.count)
        let graphNodes = nodes.map { node in
            let base: Double
            switch node.kind {
            case .reader: base = 28
            case .person: base = 21
            default: base = 10
            }
            return GraphNode(
                id: node.id,
                label: node.label,
                weight: base + Double(min(8, degree[node.id] ?? 0)),
                chapterID: nil,
                kindLabel: node.kind.rawValue
            )
        }
        let graphEdges = edges.map { edge in
            GraphEdge(
                id: edge.id,
                sourceID: edge.sourceID,
                targetID: edge.targetID,
                strength: edge.provenance == .readerConfirmed ? 0.72 : 0.42,
                warmth: 0,
                label: edge.label
            )
        }
        return NarrativeGraphData(nodes: graphNodes, edges: graphEdges)
    }
}

/// One real person the reader has confirmed into the Book's keeping.
struct PersonThread: Identifiable, Codable, Equatable {
    var id: String                 // "person:<slug>"
    var name: String               // written exactly as the reader writes it
    var introducedDay: String      // BookDay id ("yyyy-MM-dd")
    var readerWords: String        // the reader's own line about who this is
    var firstMentionDay: String
    var lastMentionDay: String
    var mentionPageCount: Int
    var resting: Bool = false
    var restDay: String?           // when the reader pressed the thread to rest
    /// Set when the reader writes this person into the story: the id of the
    /// linked custom cast member. The crossing is always the reader's act.
    var castMemberID: String?
    var invitedDay: String?        // when the reader opened that door
    /// Reader-confirmed relationship context. Optional keeps every existing
    /// vault decodable without pretending the Book already knows these things.
    var relationship: PersonRelationshipProfile? = nil
}

/// The reader's people ledger: confirmed threads plus names the reader has
/// asked the Book to stop suggesting. Lives in the vault beside anchors.
struct PeopleLedger: Codable, Equatable {
    var threads: [PersonThread] = []
    /// Slugs of suggested names the reader declined. Permanent quiet: the
    /// Book never re-suggests a rested name; only the reader may reopen it.
    var restingNames: [String] = []

    func thread(slug: String) -> PersonThread? {
        threads.first { $0.id == "person:\(slug)" }
    }

    func isKnown(slug: String) -> Bool {
        thread(slug: slug) != nil || restingNames.contains(slug)
    }
}

enum PeopleOfTheBook {
    // MARK: Thresholds
    //
    // Two-sided honesty, same house style as ContextWeave: the Book only
    // speaks when the evidence spans real pages and real days, and it stays
    // silent otherwise.

    /// Mid-sentence mentions on distinct pages before a name may be suggested.
    static let minimumMentionPages = 4
    /// The mentions must fall on at least this many distinct days.
    static let minimumDistinctDays = 3
    /// And span at least this many days first-to-last: a name from one
    /// intense weekend is a story, not yet a thread.
    static let minimumSpanDays = 10
    /// How long a spoken (kept) suggestion rests before the Book may ask
    /// again with grown evidence.
    static let suggestionRestDays = 60
    /// A confirmed thread quiet this long earns a gentle absence notice.
    static let quietThresholdDays = 35
    /// Beyond this, the Book stops remarking: old silence belongs to the
    /// reader, not the margins.
    static let quietCeilingDays = 240
    /// A mention this recent, after a long quiet, reads as a return.
    static let returnWindowDays = 7
    /// Rest windows for the absence and return notices themselves.
    static let quietNoticeRestDays = 90
    static let returnNoticeRestDays = 45

    /// The page kinds whose prose counts as the reader's own hand: the same
    /// authored set How You See trusts.
    static let proseTypes: Set<BookPageType> = [.diary, .souvenir, .mood, .wonderCompass, .plainPage]

    /// Words that are capitalized in ordinary English (or in this app's own
    /// lexicon) without being anyone's name. Cast names, custom cast, and the
    /// reader's own name arrive via `excludedNames` from the caller.
    static let commonCapitalizedWords: Set<String> = [
        // Self-reference and contractions.
        "i", "i'm", "i'll", "i've", "i'd",
        // Calendar.
        "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
        "january", "february", "march", "april", "may", "june", "july",
        "august", "september", "october", "november", "december",
        "christmas", "easter", "thanksgiving", "halloween", "hanukkah", "ramadan",
        "new", "year", "eve",
        // The app's own capitalized vocabulary, which readers borrow.
        "book", "academy", "belief", "glow", "nothing", "routine", "labyrinth",
        "stacks", "bleed", "radio", "almanac", "compass", "chapter", "chapters",
        "fae", "goblin", "market", "bindery", "pocket", "margin", "margins",
        "pact", "talisman", "gemma", "wonder", "sky", "notices", "remembered",
        // Frequent mid-sentence capitals that are not people.
        "god", "ok", "okay", "internet", "youtube", "google", "netflix",
        "instagram", "tiktok", "amazon", "target", "costco", "ikea", "zoom",
        "covid", "tv", "gps", "ai", "usa", "america", "american", "english",
        "north", "south", "east", "west", "street", "avenue", "park", "harbor",
        "dr", "mr", "mrs", "ms", "st"
    ]

    /// A capitalized word followed by one of these is much more likely to be
    /// a place or institution than a person (Harbor Market, Union Station,
    /// Congress Street). The Book may still learn a person with the same word
    /// when the reader explicitly opens that thread; it simply must not infer
    /// one from place-shaped prose.
    static let placeDesignators: Set<String> = [
        "airport", "avenue", "bakery", "beach", "bridge", "building",
        "cafe", "church", "cinema", "college", "garden", "harbor",
        "hospital", "hotel", "library", "market", "museum", "park",
        "pier", "plaza", "road", "school", "square", "station",
        "store", "street", "terminal", "theater", "theatre", "university"
    ]

    static func slug(for name: String) -> String {
        name.lowercased()
            .map { $0.isLetter || $0.isNumber ? $0 : "-" }
            .reduce(into: "") { result, char in
                if char == "-" && result.hasSuffix("-") { return }
                result.append(char)
            }
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }

    // MARK: Suggestion: "this name keeps arriving in your own hand"

    struct PersonSuggestion: Equatable {
        var name: String
        var slug: String
        var mentionPageCount: Int
        var distinctDayCount: Int
        var firstDayID: String
        var lastDayID: String
        var evidencePageIDs: [String]
        /// One sentence of the reader's own, containing the name: the same
        /// quoted-evidence pattern the other notices use.
        var sampleQuote: String
    }

    /// Names that keep arriving mid-sentence in the reader's own prose, with
    /// enough pages, days, and span behind them to be worth asking about.
    /// Deterministic; silent when the archive cannot meet the standard.
    static func suggestions(
        days: [BookDay],
        ledger: PeopleLedger,
        excludedNames: Set<String>,
        now: Date
    ) -> [PersonSuggestion] {
        var excluded = commonCapitalizedWords
        for name in excludedNames {
            excluded.insert(name.lowercased())
            for part in name.split(separator: " ") {
                excluded.insert(part.lowercased())
            }
        }

        struct Sighting {
            var pageID: String
            var dayID: String
            var date: Date
            var sentence: String
        }

        var sightings: [String: [Sighting]] = [:]
        var lowercaseCounts: [String: Int] = [:]

        for page in authoredPages(in: days) {
            let dayID = BookDay.id(for: page.createdAt)
            for sentence in sentences(in: page.reflectiveMaterial ?? "") {
                let words = tokens(in: sentence)
                for (index, word) in words.enumerated() {
                    let lowered = word.lowercased()
                    if word == lowered {
                        lowercaseCounts[lowered, default: 0] += 1
                        continue
                    }
                    // Only mid-sentence capitals count as name evidence; a
                    // sentence-opening capital proves nothing.
                    let nextWord = index + 1 < words.count
                        ? words[index + 1].lowercased()
                        : nil
                    guard index > 0,
                          isNameShaped(word),
                          !excluded.contains(lowered),
                          nextWord.map({ !placeDesignators.contains($0) }) ?? true
                    else { continue }
                    sightings[word, default: []].append(
                        Sighting(pageID: page.id, dayID: dayID, date: page.createdAt, sentence: sentence)
                    )
                }
            }
        }

        var results: [PersonSuggestion] = []
        for (name, seen) in sightings {
            let candidateSlug = slug(for: name)
            guard !candidateSlug.isEmpty, !ledger.isKnown(slug: candidateSlug) else { continue }
            // A word the reader also writes lowercased as often is a common
            // noun wearing a capital, not a person.
            if lowercaseCounts[name.lowercased(), default: 0] >= seen.count { continue }

            var byPage: [String: Sighting] = [:]
            for sighting in seen where byPage[sighting.pageID] == nil {
                byPage[sighting.pageID] = sighting
            }
            let pageSightings = byPage.values.sorted { $0.date < $1.date }
            let distinctDays = Set(pageSightings.map(\.dayID))
            guard pageSightings.count >= minimumMentionPages,
                  distinctDays.count >= minimumDistinctDays,
                  let first = pageSightings.first,
                  let last = pageSightings.last,
                  last.date.timeIntervalSince(first.date) >= TimeInterval(minimumSpanDays) * 86_400
            else { continue }

            let quote = pageSightings
                .map(\.sentence)
                .sorted { ($0.count, $0) < ($1.count, $1) }
                .first ?? ""
            results.append(
                PersonSuggestion(
                    name: name,
                    slug: candidateSlug,
                    mentionPageCount: pageSightings.count,
                    distinctDayCount: distinctDays.count,
                    firstDayID: first.dayID,
                    lastDayID: last.dayID,
                    evidencePageIDs: pageSightings.suffix(6).map(\.pageID),
                    sampleQuote: clipped(quote)
                )
            )
        }

        return results.sorted {
            if $0.mentionPageCount != $1.mentionPageCount {
                return $0.mentionPageCount > $1.mentionPageCount
            }
            return $0.name < $1.name
        }
        .prefix(3)
        .map { $0 }
    }

    /// The thread a confirming reader opens from a suggestion. `readerWords`
    /// may be empty at first; the reader can add who this is later.
    static func confirmed(_ suggestion: PersonSuggestion, onDay dayID: String, readerWords: String = "") -> PersonThread {
        PersonThread(
            id: "person:\(suggestion.slug)",
            name: suggestion.name,
            introducedDay: dayID,
            readerWords: readerWords,
            firstMentionDay: suggestion.firstDayID,
            lastMentionDay: suggestion.lastDayID,
            mentionPageCount: suggestion.mentionPageCount
        )
    }

    // MARK: Mentions of a confirmed thread

    struct MentionRecord: Equatable {
        var pageDates: [Date]      // ascending, one per mentioning page
        var lastDayID: String?
    }

    /// Where a confirmed name appears in the reader's own prose. Once a
    /// thread is open, sentence-opening mentions count too: the standard of
    /// proof belongs to the suggestion, not to the keeping.
    static func mentions(of thread: PersonThread, in days: [BookDay]) -> MentionRecord {
        var dates: [Date] = []
        var lastDay: String?
        for page in authoredPages(in: days) {
            guard containsWholeWord(thread.name, in: page.reflectiveMaterial ?? "") else { continue }
            dates.append(page.createdAt)
        }
        dates.sort()
        if let last = dates.last {
            lastDay = BookDay.id(for: last)
        }
        return MentionRecord(pageDates: dates, lastDayID: lastDay)
    }

    // MARK: Quiet and return

    struct PersonQuietSignal: Equatable {
        enum Kind: String {
            case goneQuiet
            case returned
        }

        var thread: PersonThread
        var kind: Kind
        var quietDays: Int
        var lastMentionDayID: String
    }

    /// Threads gone quiet, or freshly returned after a long quiet. Only
    /// threads with real history speak; resting threads never do. The signal
    /// is an observation for the notices page, never a prescription.
    static func quietSignals(ledger: PeopleLedger, days: [BookDay], now: Date) -> [PersonQuietSignal] {
        var signals: [PersonQuietSignal] = []
        for thread in ledger.threads where !thread.resting {
            let record = mentions(of: thread, in: days)
            let mentionDays = Set(record.pageDates.map { BookDay.id(for: $0) })
            guard record.pageDates.count >= minimumMentionPages,
                  mentionDays.count >= minimumDistinctDays,
                  let lastDate = record.pageDates.last,
                  let lastDayID = record.lastDayID
            else { continue }

            let quietDays = Int(now.timeIntervalSince(lastDate) / 86_400)
            if quietDays >= quietThresholdDays && quietDays <= quietCeilingDays {
                signals.append(
                    PersonQuietSignal(thread: thread, kind: .goneQuiet, quietDays: quietDays, lastMentionDayID: lastDayID)
                )
            } else if quietDays <= returnWindowDays, record.pageDates.count >= 2 {
                let previous = record.pageDates[record.pageDates.count - 2]
                let gapDays = Int(lastDate.timeIntervalSince(previous) / 86_400)
                if gapDays >= quietThresholdDays {
                    signals.append(
                        PersonQuietSignal(thread: thread, kind: .returned, quietDays: gapDays, lastMentionDayID: lastDayID)
                    )
                }
            }
        }
        return signals.sorted { $0.thread.name < $1.thread.name }
    }

    /// The rest ritual: the reader presses a thread to rest and the Book
    /// keeps it gently: no more suggestions, no more absence remarks.
    static func rested(_ thread: PersonThread, onDay dayID: String) -> PersonThread {
        var updated = thread
        updated.resting = true
        updated.restDay = dayID
        return updated
    }

    /// The crossing: the reader writes this person into the story. The
    /// witness thread stays (real pages keep accruing to it); the linked
    /// cast member carries the fictional life from here on.
    static func invitedIntoStory(_ thread: PersonThread, castMemberID: String, onDay dayID: String) -> PersonThread {
        var updated = thread
        updated.castMemberID = castMemberID
        updated.invitedDay = dayID
        return updated
    }

    // MARK: Text helpers

    private static func authoredPages(in days: [BookDay]) -> [BookPage] {
        days.flatMap(\.capturedPages).compactMap { page in
            guard proseTypes.contains(page.type),
                  let readerText = page.readerAuthoredTextForAnalysis else { return nil }
            var attributable = page
            attributable.userInput = readerText
            attributable.playerReply = ""
            return attributable
        }
    }

    private static func sentences(in text: String) -> [String] {
        text.split(whereSeparator: { ".!?\n".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func tokens(in sentence: String) -> [String] {
        sentence.split(whereSeparator: { !($0.isLetter || $0 == "'" || $0 == "\u{2019}") })
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    /// Name-shaped: a leading capital, a lowercase body, letters only, and at
    /// least three characters. "SAM" (shouting), "iPhone", and initialisms
    /// all fail on purpose.
    private static func isNameShaped(_ word: String) -> Bool {
        guard word.count >= 3, let first = word.first, first.isUppercase else { return false }
        let body = word.dropFirst().replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "\u{2019}", with: "")
        guard !body.isEmpty else { return false }
        return body.allSatisfy { $0.isLetter && $0.isLowercase }
    }

    private static func containsWholeWord(_ word: String, in text: String) -> Bool {
        var start = text.startIndex
        while let range = text.range(of: word, range: start..<text.endIndex) {
            let beforeOK = range.lowerBound == text.startIndex
                || !text[text.index(before: range.lowerBound)].isLetter
            let afterOK = range.upperBound == text.endIndex
                || !text[range.upperBound].isLetter
            if beforeOK && afterOK { return true }
            start = range.upperBound
        }
        return false
    }

    private static func clipped(_ text: String, limit: Int = 110) -> String {
        guard text.count > limit else { return text }
        let cut = text.prefix(limit)
        if let lastSpace = cut.lastIndex(of: " ") {
            return String(cut[..<lastSpace]) + "\u{2026}"
        }
        return String(cut) + "\u{2026}"
    }
}

// MARK: - The Pre-Meeting Charge
//
// MARK: Relationship ecology and ordinary-life play

extension PeopleOfTheBook {
    enum InvitationFamily: String, Equatable {
        case sharedHome
        case asynchronous
        case workAndInterest
        case work
        case community
        case sharedInterest
        case gentle
        case general
    }

    struct RelationshipInvitation: Equatable {
        var id: String
        var personID: String
        var personName: String
        var family: InvitationFamily
        var title: String
        var body: String
        var keepPrompt: String
        var tags: [String]
    }

    struct RelationshipHypothesis: Equatable {
        enum Kind: String, Equatable {
            case role
            case setting
            case channel
            case sharedInterest
        }

        var id: String
        var personID: String
        var personName: String
        var kind: Kind
        /// Enum raw value for setting/channel; reader-facing text otherwise.
        var value: String
        var displayValue: String
        var question: String
        var evidencePageIDs: [String]
        var evidenceQuote: String
    }

    private struct InvitationTemplate {
        var id: String
        var title: (String, String?) -> String
        var body: (String, String?) -> String
        var proof: (String, String?) -> String
    }

    /// Cleans and attributes a profile saved by the reader. This deliberately
    /// converts the visible active facts to reader-confirmed evidence; a future
    /// inference path must use `.bookInference` and ask before calling this.
    static func readerConfirmedProfile(
        _ proposed: PersonRelationshipProfile,
        onDay dayID: String
    ) -> PersonRelationshipProfile {
        var profile = proposed
        profile.roles = cleaned(proposed.roles)
        profile.settings = unique(proposed.settings)
        profile.channels = unique(proposed.channels)
        profile.sharedInterests = cleaned(proposed.sharedInterests)
        profile.ordinaryRituals = cleaned(proposed.ordinaryRituals)
        profile.boundaries = cleaned(proposed.boundaries)
        profile.season = proposed.season.trimmingCharacters(in: .whitespacesAndNewlines)

        var evidence: [PersonRelationshipEvidence] = []
        func append(_ kind: PersonRelationshipEvidenceKind, _ value: String) {
            let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !normalized.isEmpty else { return }
            evidence.append(
                PersonRelationshipEvidence(
                    id: "\(kind.rawValue):\(normalized.lowercased().stableHash)",
                    kind: kind,
                    value: normalized,
                    source: .readerConfirmed,
                    recordedDay: dayID
                )
            )
        }
        profile.roles.forEach { append(.role, $0) }
        profile.settings.forEach { append(.setting, $0.label) }
        profile.channels.forEach { append(.channel, $0.label) }
        profile.sharedInterests.forEach { append(.sharedInterest, $0) }
        profile.ordinaryRituals.forEach { append(.ordinaryRitual, $0) }
        profile.boundaries.forEach { append(.boundary, $0) }
        append(.season, profile.season)
        profile.evidence = evidence
        return profile
    }

    /// Builds the factual human constellation as a derived graph. Shared
    /// interests, settings, and rituals become common nodes, so two people can
    /// visibly meet through "AI", "the studio", or "Sunday dinner" without the
    /// Book inventing a direct relationship between them.
    static func knowledgeGraph(ledger: PeopleLedger, days: [BookDay] = []) -> LifeKnowledgeGraph {
        var nodes: [String: LifeKnowledgeNode] = [
            "life:reader": LifeKnowledgeNode(id: "life:reader", label: "You", kind: .reader)
        ]
        var edges: [LifeKnowledgeEdge] = []
        let graphPages = Dictionary(
            authoredPages(in: days).map { ($0.id, $0) },
            uniquingKeysWith: { _, newer in newer }
        ).values
        let receiptPages = Dictionary(
            days.flatMap(\.pages)
                .filter { $0.relationshipReceipt != nil }
                .map { ($0.id, $0) },
            uniquingKeysWith: { _, newer in newer }
        ).values

        for thread in ledger.threads where !thread.resting {
            nodes[thread.id] = LifeKnowledgeNode(id: thread.id, label: thread.name, kind: .person)
            let profile = thread.relationship ?? PersonRelationshipProfile()
            let readerLabel = profile.roles.first?.nonEmpty ?? "in your book"
            edges.append(
                LifeKnowledgeEdge(
                    id: "life-edge:reader:\(thread.id)",
                    sourceID: "life:reader",
                    targetID: thread.id,
                    label: readerLabel,
                    provenance: .readerConfirmed,
                    evidenceID: profile.evidence.first(where: { $0.kind == .role })?.id,
                    recordedDay: thread.introducedDay
                )
            )

            func attach(
                _ value: String,
                kind: LifeKnowledgeNodeKind,
                evidenceKind: PersonRelationshipEvidenceKind,
                label: String
            ) {
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                let token = slug(for: trimmed).nonEmpty ?? String(trimmed.lowercased().stableHash)
                let nodeID = "life:\(kind.rawValue):\(token)"
                nodes[nodeID] = LifeKnowledgeNode(id: nodeID, label: trimmed, kind: kind)
                let evidence = profile.evidence.first {
                    $0.kind == evidenceKind && $0.value.caseInsensitiveCompare(trimmed) == .orderedSame
                }
                edges.append(
                    LifeKnowledgeEdge(
                        id: "life-edge:\(thread.id):\(kind.rawValue):\(token)",
                        sourceID: thread.id,
                        targetID: nodeID,
                        label: label,
                        provenance: evidence?.source ?? .readerConfirmed,
                        evidenceID: evidence?.id,
                        recordedDay: evidence?.recordedDay ?? thread.introducedDay
                    )
                )
            }

            profile.roles.forEach { attach($0, kind: .role, evidenceKind: .role, label: "is your") }
            profile.settings.forEach { attach($0.label, kind: .setting, evidenceKind: .setting, label: "usually in") }
            profile.channels.forEach { attach($0.label, kind: .channel, evidenceKind: .channel, label: "usually by") }
            profile.sharedInterests.forEach { attach($0, kind: .interest, evidenceKind: .sharedInterest, label: "shares") }
            profile.ordinaryRituals.forEach { attach($0, kind: .ritual, evidenceKind: .ordinaryRitual, label: "returns through") }
            profile.boundaries.forEach { attach($0, kind: .boundary, evidenceKind: .boundary, label: "respects") }
            attach(profile.season, kind: .season, evidenceKind: .season, label: "now in")

            // A small receipt-bearing bridge into the existing archive graph.
            // Shared pages naturally connect two people without asserting they
            // know one another, and the cap keeps the Atlas legible.
            let mentioningPages = graphPages
                .filter { containsWholeWord(thread.name, in: $0.reflectiveMaterial ?? "") }
                .sorted { $0.createdAt > $1.createdAt }
                .prefix(3)
            for page in mentioningPages {
                let pageID = "life:page:\(page.id)"
                let excerpt = (page.reflectiveMaterial ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .bookPreviewSentenceLimit(1)
                nodes[pageID] = LifeKnowledgeNode(
                    id: pageID,
                    label: excerpt.nonEmpty ?? page.type.shortTitle,
                    kind: .page
                )
                edges.append(
                    LifeKnowledgeEdge(
                        id: "life-edge:\(thread.id):page:\(page.id)",
                        sourceID: thread.id,
                        targetID: pageID,
                        label: "appears in",
                        provenance: .readerAuthored,
                        evidenceID: page.id,
                        recordedDay: BookDay.id(for: page.createdAt)
                    )
                )
            }

            // Relational finds and favors are archive artifacts too. A Book
            // offer uses `bookOffered`; only an aftermath the reader actually
            // wrote earns `readerAuthored` provenance.
            let threadReceipts = receiptPages
                .filter { $0.relationshipReceipt?.personID == thread.id }
                .sorted { $0.createdAt > $1.createdAt }
                .prefix(3)
            for page in threadReceipts {
                guard let receipt = page.relationshipReceipt else { continue }
                let artifactID = "life:artifact:\(page.id)"
                let label = receipt.readerAftermath?.bookPreviewSentenceLimit(1).nonEmpty
                    ?? receipt.bookOffer
                nodes[artifactID] = LifeKnowledgeNode(
                    id: artifactID,
                    label: label,
                    kind: .artifact
                )
                edges.append(
                    LifeKnowledgeEdge(
                        id: "life-edge:\(thread.id):artifact:\(page.id)",
                        sourceID: thread.id,
                        targetID: artifactID,
                        label: receipt.readerAftermath == nil ? "was offered" : "became a page through",
                        provenance: receipt.readerAftermath == nil ? .bookOffered : .readerAuthored,
                        evidenceID: page.id,
                        recordedDay: BookDay.id(for: page.createdAt)
                    )
                )
            }
        }
        return LifeKnowledgeGraph(
            nodes: nodes.values.sorted { $0.id < $1.id },
            edges: edges.sorted { $0.id < $1.id }
        )
    }

    /// Conservative, deterministic hypotheses from explicit reader-authored
    /// language. The output is only a question: callers must never persist it
    /// until the reader confirms it.
    static func relationshipHypotheses(for thread: PersonThread, days: [BookDay]) -> [RelationshipHypothesis] {
        let profile = thread.relationship ?? PersonRelationshipProfile()
        let pages = Dictionary(
            authoredPages(in: days).map { ($0.id, $0) },
            uniquingKeysWith: { _, newer in newer }
        ).values
            .filter { containsWholeWord(thread.name, in: $0.reflectiveMaterial ?? "") }
            .sorted { $0.createdAt > $1.createdAt }
        guard !pages.isEmpty else { return [] }
        let name = thread.name.lowercased()
        let slug = slug(for: thread.name)
        var hypotheses: [RelationshipHypothesis] = []

        func add(
            kind: RelationshipHypothesis.Kind,
            value: String,
            displayValue: String,
            question: String,
            evidence: [BookPage]
        ) {
            guard let first = evidence.first else { return }
            hypotheses.append(
                RelationshipHypothesis(
                    id: "person-context-\(slug)-\(kind.rawValue)-\(self.slug(for: value))",
                    personID: thread.id,
                    personName: thread.name,
                    kind: kind,
                    value: value,
                    displayValue: displayValue,
                    question: question,
                    evidencePageIDs: evidence.prefix(3).map(\.id),
                    evidenceQuote: (first.reflectiveMaterial ?? "").bookPreviewSentenceLimit(2)
                )
            )
        }

        let explicitRoles = ["wife", "husband", "partner", "spouse", "sister", "brother", "mother", "father", "parent", "daughter", "son", "friend", "coworker", "neighbor"]
        let existingRoles = Set(profile.roles.map { $0.lowercased() })
        for role in explicitRoles where !existingRoles.contains(role) {
            if let page = pages.first(where: {
                let text = ($0.reflectiveMaterial ?? "").lowercased()
                return text.contains("my \(role) \(name)") || text.contains("\(name) is my \(role)")
            }) {
                add(
                    kind: .role,
                    value: role,
                    displayValue: role,
                    question: "Should I remember that \(thread.name) is your \(role)?",
                    evidence: [page]
                )
                break
            }
        }

        if !profile.settings.contains(.sharedHome),
           let page = pages.first(where: {
               let text = ($0.reflectiveMaterial ?? "").lowercased()
               return text.contains("live with \(name)") || text.contains("\(name) and i live together") || text.contains("share a home with \(name)")
           }) {
            add(
                kind: .setting,
                value: PersonRelationshipSetting.sharedHome.rawValue,
                displayValue: PersonRelationshipSetting.sharedHome.label,
                question: "Do you and \(thread.name) share a home?",
                evidence: [page]
            )
        }

        if !profile.settings.contains(.work),
           let page = pages.first(where: {
               let text = ($0.reflectiveMaterial ?? "").lowercased()
               return text.contains("work with \(name)") || text.contains("my coworker \(name)") || text.contains("\(name), my coworker") || text.contains("\(name) at work")
           }) {
            add(
                kind: .setting,
                value: PersonRelationshipSetting.work.rawValue,
                displayValue: PersonRelationshipSetting.work.label,
                question: "Should I understand \(thread.name) as part of your working life?",
                evidence: [page]
            )
        }

        if !profile.channels.contains(.text) {
            let textingPages = pages.filter {
                let text = ($0.reflectiveMaterial ?? "").lowercased()
                return text.contains("texted \(name)") || text.contains("text \(name)") || text.contains("\(name) texted") || text.contains("texts with \(name)")
            }
            if textingPages.count >= 2 {
                add(
                    kind: .channel,
                    value: PersonContactChannel.text.rawValue,
                    displayValue: PersonContactChannel.text.label,
                    question: "Does your relationship with \(thread.name) usually travel by text?",
                    evidence: textingPages
                )
            }
        }

        if profile.sharedInterests.isEmpty {
            let interestPatterns = [
                "\(name) and i talk about ",
                "\(name) and i talked about ",
                "i talk with \(name) about ",
                "i talked with \(name) about "
            ]
            outer: for page in pages {
                let lowered = (page.reflectiveMaterial ?? "").lowercased() as NSString
                for pattern in interestPatterns {
                    let range = lowered.range(of: pattern)
                    guard range.location != NSNotFound else { continue }
                    let start = range.location + range.length
                    let tail = ((page.reflectiveMaterial ?? "") as NSString).substring(from: start)
                    let sentence = tail.components(separatedBy: CharacterSet(charactersIn: ".!?\n")).first ?? ""
                    let interest = sentence
                        .split(whereSeparator: \.isWhitespace)
                        .prefix(5)
                        .joined(separator: " ")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    guard interest.count >= 2, interest.count <= 60 else { continue }
                    add(
                        kind: .sharedInterest,
                        value: interest,
                        displayValue: interest,
                        question: "Is \(interest) something you and \(thread.name) share?",
                        evidence: [page]
                    )
                    break outer
                }
            }
        }

        return hypotheses
    }

    /// One fitting invitation for a relationship on a given day. Nothing here
    /// ranks closeness or guesses what the other person feels. It only changes
    /// the *kind* of door offered from context the reader confirmed.
    static func relationshipInvitation(for thread: PersonThread, onDay dayID: String) -> RelationshipInvitation? {
        let profile = thread.relationship ?? PersonRelationshipProfile()
        guard profile.invitationPermission != .witnessOnly else { return nil }

        let family = invitationFamily(for: profile)
        let interest = profile.sharedInterests.first
        let templates = invitationTemplates(for: family)
        guard !templates.isEmpty else { return nil }
        let seed = abs("\(thread.id)|\(dayID)|\(family.rawValue)".stableHash)
        let template = templates[seed % templates.count]
        let slug = slug(for: thread.name)
        return RelationshipInvitation(
            id: "person-play-\(slug)-\(template.id)-\(dayID)",
            personID: thread.id,
            personName: thread.name,
            family: family,
            title: template.title(thread.name, interest),
            body: template.body(thread.name, interest),
            keepPrompt: template.proof(thread.name, interest),
            tags: [
                "people", "connection", "person-play", "person:\(slug)",
                "relationship-mode:\(family.rawValue)", "spoke:person-play-\(slug)"
            ]
        )
    }

    static func invitationFamily(for profile: PersonRelationshipProfile) -> InvitationFamily {
        if profile.invitationPermission == .gentle { return .gentle }
        let settings = Set(profile.settings)
        let channels = Set(profile.channels)
        if settings.contains(.sharedHome) { return .sharedHome }
        if settings.contains(.work) && !profile.sharedInterests.isEmpty { return .workAndInterest }
        if settings.contains(.work) { return .work }
        if channels.contains(.text) || channels.contains(.letters) || channels.contains(.phone) || channels.contains(.video) {
            return .asynchronous
        }
        if settings.contains(.community) || settings.contains(.online) || channels.contains(.onlinePosts) {
            return .community
        }
        if !profile.sharedInterests.isEmpty { return .sharedInterest }
        return .general
    }

    private static func invitationTemplates(for family: InvitationFamily) -> [InvitationTemplate] {
        switch family {
        case .sharedHome:
            return [
                InvitationTemplate(
                    id: "invisible-house",
                    title: { name, _ in "The invisible house, with \(name)" },
                    body: { name, _ in "Each choose one thing in your shared space the other has stopped seeing. Trade discoveries." },
                    proof: { name, _ in "Keep the thing \(name) returned to sight." }
                ),
                InvitationTemplate(
                    id: "era-name",
                    title: { name, _ in "Ask \(name) to name this era" },
                    body: { name, _ in "Ask what this particular era of your life together will eventually be called. You must answer too." },
                    proof: { name, _ in "Keep both names for the era: yours and \(name)'s." }
                ),
                InvitationTemplate(
                    id: "domestic-magic",
                    title: { name, _ in "A small domestic conspiracy" },
                    body: { name, _ in "Make one ordinary part of \(name)'s day unexpectedly lovely. Don't explain unless accused." },
                    proof: { _, _ in "Keep what you changed, and what happened next." }
                )
            ]
        case .asynchronous:
            return [
                InvitationTemplate(
                    id: "photo-no-map",
                    title: { name, _ in "One unlabelled window for \(name)" },
                    body: { name, _ in "Send \(name) one photograph from ordinary today without explaining it. Let them decide what deserves noticing." },
                    proof: { _, _ in "Keep the photograph or the story it opened." }
                ),
                InvitationTemplate(
                    id: "memory-dispute",
                    title: { name, _ in "A memory with two owners" },
                    body: { name, _ in "Ask \(name) for one shared memory they may remember differently. Curiosity only; no verdict is required." },
                    proof: { name, _ in "Keep one difference in how you and \(name) remembered it." }
                ),
                InvitationTemplate(
                    id: "voice-neighbor",
                    title: { name, _ in "The next channel over" },
                    body: { name, _ in "Use the next-nearest channel once: if you usually text \(name), send a short voice note; if you usually call, send one strange photograph." },
                    proof: { _, _ in "Keep what changed when the channel changed." }
                )
            ]
        case .workAndInterest:
            return [
                InvitationTemplate(
                    id: "found-for-two",
                    title: { name, interest in "Here. I found something for you and \(name)." },
                    body: { name, interest in "Bring \(name) one small, arguable thing about \(interest ?? "the subject you share"). Don't send a summary; ask what they think it gets wrong." },
                    proof: { name, _ in "Keep the point where you and \(name) disagreed or surprised each other." }
                ),
                InvitationTemplate(
                    id: "same-problem",
                    title: { name, interest in "A two-mind experiment with \(name)" },
                    body: { name, interest in "Each use \(interest ?? "your shared interest") on the same peculiar problem. Compare what each of you asked it to do." },
                    proof: { _, _ in "Keep the most revealing difference between the two approaches." }
                ),
                InvitationTemplate(
                    id: "magic-and-fraud",
                    title: { name, interest in "The magic and the fraud" },
                    body: { name, interest in "Ask \(name) which part of \(interest ?? "your shared subject") feels most like magic, and which part feels like fraud committed by ghosts." },
                    proof: { name, _ in "Keep \(name)'s distinction in their exact words." }
                )
            ]
        case .work:
            return [
                InvitationTemplate(
                    id: "secret-craft",
                    title: { name, _ in "The secret craft in \(name)'s work" },
                    body: { name, _ in "Ask \(name) which part of their work is secretly craft: the part outsiders would never know requires taste." },
                    proof: { name, _ in "Keep the craft \(name) named." }
                ),
                InvitationTemplate(
                    id: "uncredited-ease",
                    title: { name, _ in "Watch what \(name) makes easier" },
                    body: { name, _ in "Notice one way \(name) makes the working day easier without receiving credit for it." },
                    proof: { _, _ in "Keep the small act that usually disappears into work." }
                ),
                InvitationTemplate(
                    id: "before-employable",
                    title: { name, _ in "Before \(name) became employable" },
                    body: { name, _ in "If the moment is natural, ask what \(name) was obsessed with before work taught everyone the approved questions." },
                    proof: { name, _ in "Keep the old obsession \(name) revealed." }
                )
            ]
        case .community:
            return [
                InvitationTemplate(
                    id: "edge-of-room",
                    title: { name, _ in "Ask \(name) about the edge of the room" },
                    body: { name, _ in "Ask what first made \(name) stop watching this community from the edge and take part." },
                    proof: { _, _ in "Keep what they said about going from watching to joining in." }
                ),
                InvitationTemplate(
                    id: "teach-forward",
                    title: { name, _ in "Return one spark through \(name)" },
                    body: { name, _ in "Tell \(name) one specific thing their participation taught or changed for you. Small and exact beats grand." },
                    proof: { _, _ in "Keep the specific influence you finally named." }
                )
            ]
        case .sharedInterest:
            return [
                InvitationTemplate(
                    id: "two-curators",
                    title: { name, interest in "Two curators of \(interest ?? "one fascination")" },
                    body: { name, interest in "You and \(name) each choose one thing about \(interest ?? "your shared interest") the other person shouldn't miss." },
                    proof: { name, _ in "Keep what \(name) chose for your attention." }
                ),
                InvitationTemplate(
                    id: "changed-mind",
                    title: { name, interest in "The changed mind of \(name)" },
                    body: { name, interest in "Ask \(name) what they used to believe about \(interest ?? "your shared interest") and no longer do." },
                    proof: { _, _ in "Keep the before and after." }
                )
            ]
        case .gentle:
            return [
                InvitationTemplate(
                    id: "one-detail",
                    title: { name, _ in "One unforced detail of \(name)" },
                    body: { name, _ in "If \(name) naturally enters the day, notice one particular thing without asking the relationship to become anything else." },
                    proof: { _, _ in "Keep the detail, or let it remain unrecorded." }
                ),
                InvitationTemplate(
                    id: "quiet-gift",
                    title: { name, _ in "What \(name) quietly brought" },
                    body: { name, _ in "Without contacting \(name), remember one thing their existence added to your life." },
                    proof: { _, _ in "Keep it only if keeping feels kinder than silence." }
                )
            ]
        case .general:
            return [
                InvitationTemplate(
                    id: "borrowed-eye",
                    title: { name, _ in "Borrow \(name)'s eyes" },
                    body: { name, _ in "Ask \(name) what they noticed today. For one minute, let their answer become the center of the world." },
                    proof: { name, _ in "Keep what \(name) noticed, in their words." }
                ),
                InvitationTemplate(
                    id: "uncut-detail",
                    title: { name, _ in "The uncut detail of \(name)" },
                    body: { name, _ in "Find the one detail about \(name) an honest author would refuse to cut." },
                    proof: { _, _ in "Keep the detail without explaining what it means." }
                ),
                InvitationTemplate(
                    id: "changed",
                    title: { name, _ in "Look again at \(name)" },
                    body: { name, _ in "Notice one thing about \(name) that has changed since you first learned how to see them." },
                    proof: { _, _ in "Keep the change, and the older picture beside it." }
                )
            ]
        }
    }

    private static func cleaned(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.compactMap { raw in
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty, seen.insert(value.lowercased()).inserted else { return nil }
            return value
        }
    }

    private static func unique<T: Hashable>(_ values: [T]) -> [T] {
        var seen = Set<T>()
        return values.filter { seen.insert($0).inserted }
    }
}

// MARK: The Company You Kept

/// A living relational volume derived from the same kept Pages as the rest of
/// the Book. It is not a closeness ranking and has no synthetic relationship
/// score: it binds attributed encounters, Book offers, and reader-written
/// aftermath across lived time.
struct CompanyYouKeptVolume: Equatable {
    enum Scope: Equatable {
        case lifetime
        case year(Int)
    }

    struct Entry: Identifiable, Equatable {
        enum Authority: String, Equatable {
            case readerWords
            case readerAftermath
            case bookOffer

            var label: String {
                switch self {
                case .readerWords: return "From your own page"
                case .readerAftermath: return "What you said happened"
                case .bookOffer: return "Something I offered"
                }
            }
        }

        var id: String
        var pageID: String
        var date: Date
        var title: String
        var text: String
        var authority: Authority
        var externalReference: BookPageExternalReference?
    }

    struct Chapter: Identifiable, Equatable {
        var id: String
        var name: String
        var readerWords: String
        var roles: [String]
        var sharedInterests: [String]
        var ordinaryRituals: [String]
        var firstDay: String
        var lastDay: String
        var entries: [Entry]

        var readerWrittenCount: Int {
            entries.filter { $0.authority != .bookOffer }.count
        }
    }

    var title: String
    var subtitle: String
    var generatedAt: Date
    var scope: Scope
    var chapters: [Chapter]
    var foreword: String
    var closing: String

    var entryCount: Int { chapters.reduce(0) { $0 + $1.entries.count } }
    var readerWrittenCount: Int { chapters.reduce(0) { $0 + $1.readerWrittenCount } }

    var shareText: String {
        var parts = [title, subtitle, "", foreword]
        for chapter in chapters {
            parts.append("\n\(chapter.name)")
            if !chapter.readerWords.isEmpty { parts.append(chapter.readerWords) }
            for entry in chapter.entries.prefix(12) {
                parts.append("\n\(entry.title): \(entry.authority.label)\n\(entry.text)")
                if let url = entry.externalReference?.url { parts.append(url) }
            }
        }
        parts.append("\n\(closing)")
        return parts.joined(separator: "\n")
    }
}

extension PeopleOfTheBook {
    static func companyYouKept(
        ledger: PeopleLedger,
        days: [BookDay],
        scope: CompanyYouKeptVolume.Scope = .lifetime,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> CompanyYouKeptVolume {
        let uniquePages = Dictionary(
            days.flatMap(\.pages).map { ($0.id, $0) },
            uniquingKeysWith: { _, newer in newer }
        ).values
        let scopedPages = uniquePages.filter { page in
            switch scope {
            case .lifetime: return true
            case .year(let year): return calendar.component(.year, from: page.createdAt) == year
            }
        }

        let chapters = ledger.threads.compactMap { thread -> CompanyYouKeptVolume.Chapter? in
            let slug = slug(for: thread.name)
            let tag = "person:\(slug)"
            var entries: [CompanyYouKeptVolume.Entry] = []

            for page in scopedPages.sorted(by: { $0.createdAt < $1.createdAt }) {
                if let receipt = page.relationshipReceipt, receipt.personID == thread.id {
                    if let aftermath = receipt.readerAftermath?.nonEmpty {
                        entries.append(
                            CompanyYouKeptVolume.Entry(
                                id: "company:\(page.id):aftermath",
                                pageID: page.id,
                                date: page.createdAt,
                                title: receipt.bookOffer,
                                text: aftermath,
                                authority: .readerAftermath,
                                externalReference: page.externalReference
                            )
                        )
                    } else {
                        entries.append(
                            CompanyYouKeptVolume.Entry(
                                id: "company:\(page.id):offer",
                                pageID: page.id,
                                date: page.createdAt,
                                title: receipt.bookOffer,
                                text: receipt.sharedInterest.map { "Found for the two of you through \($0)." }
                                    ?? "I offered this and made no claim about what followed.",
                                authority: .bookOffer,
                                externalReference: page.externalReference
                            )
                        )
                    }
                    continue
                }

                guard proseTypes.contains(page.type),
                      let readerText = page.readerAuthoredTextForAnalysis,
                      (page.tags.contains(tag) || containsWholeWord(thread.name, in: readerText)),
                      let excerpt = readerText
                        .bookPreviewSentenceLimit(2)
                        .nonEmpty else {
                    continue
                }
                entries.append(
                    CompanyYouKeptVolume.Entry(
                        id: "company:\(page.id):words",
                        pageID: page.id,
                        date: page.createdAt,
                        title: page.promptText.nonEmpty ?? page.type.shortTitle,
                        text: excerpt,
                        authority: .readerWords,
                        externalReference: nil
                    )
                )
            }

            guard !entries.isEmpty || scope == .lifetime else { return nil }
            let profile = thread.relationship ?? PersonRelationshipProfile()
            return CompanyYouKeptVolume.Chapter(
                id: thread.id,
                name: thread.name,
                readerWords: thread.readerWords,
                roles: profile.roles,
                sharedInterests: profile.sharedInterests,
                ordinaryRituals: profile.ordinaryRituals,
                firstDay: thread.firstMentionDay,
                lastDay: thread.lastMentionDay,
                entries: entries
            )
        }.sorted { lhs, rhs in
            // A volume that promises not to rank people must not quietly use
            // entry volume as an importance proxy. Let lived chronology order
            // the chapters; use the reader's spelling only as a stable tie-break.
            if lhs.firstDay == rhs.firstDay { return lhs.name < rhs.name }
            return lhs.firstDay < rhs.firstDay
        }

        let scopeTitle: String
        let subtitle: String
        switch scope {
        case .lifetime:
            scopeTitle = "The Company You Kept"
            subtitle = "A living book of the lives that touched yours"
        case .year(let year):
            scopeTitle = "The Company You Kept: \(year)"
            subtitle = "The people who made this year less solitary"
        }
        let realCount = chapters.reduce(0) { $0 + $1.readerWrittenCount }
        let foreword = """
        This isn't a ranking of who mattered most. It's the evidence that other lives kept crossing yours: in your own words, in the things I offered, and in the aftermath you chose to bring back. Their inner lives remain their own. I have bound only what you actually kept.
        """
        let closing: String
        if realCount == 0 {
            closing = "The binding is still mostly invitation. Live some of it before asking me to make it wise."
        } else if chapters.count == 1 {
            closing = "One other life is already enough to make a world unfinishable. I'll keep watching for the exact ways it changes yours."
        } else {
            closing = "You were never the only consciousness in the room. These pages are proof of crossings, not possession: \(chapters.count) other worlds, and \(realCount) moments you chose not to let disappear."
        }
        return CompanyYouKeptVolume(
            title: scopeTitle,
            subtitle: subtitle,
            generatedAt: now,
            scope: scope,
            chapters: chapters,
            foreword: foreword,
            closing: closing
        )
    }
}

// The Book hands the reader an attention assignment shortly before they see
// someone whose thread it keeps. It reads only what it already has: the
// reader's confirmed People and the calendar titles the Calendar Door
// already supplies. A charge is an invitation to notice, never a task, and
// never armed for a name the reader has not confirmed.

extension PeopleOfTheBook {
    struct PersonCharge: Equatable {
        var eventID: String
        var personName: String
        var personSlug: String
        var fireAt: Date
        var title: String
        var body: String
        var keepPrompt: String
        var tags: [String]
    }

    /// How long before the meeting the charge arrives.
    static let chargeLeadSeconds: TimeInterval = 3600
    /// The furthest ahead a charge may be armed on one refresh.
    static let chargeHorizonSeconds: TimeInterval = 36 * 3600
    /// At most this many charges armed at once.
    static let maxArmedCharges = 2

    /// The attention assignments a charge can carry. Deterministic per
    /// event+person, so a rescheduled refresh re-arms the same words.
    static let chargePrompts: [(id: String, prompt: String, proof: String)] = [
        ("charge-changed", "Notice one thing about them that has changed since you last looked.", "Write the thing that changed."),
        ("charge-refrain", "Catch one exact phrase they say, word for word: the one they always reach for.", "Write the phrase exactly as they said it."),
        ("charge-hands", "Watch what their hands do while they talk. Hands finish different sentences.", "Write what their hands said."),
        ("charge-borrowed-eye", "Ask what they noticed today, and keep the answer like it was your own page.", "Write their answer, in their words."),
        ("charge-uncut", "Find the one detail about them the author would refuse to cut.", "Write the detail worth keeping."),
        ("charge-voice", "Listen once to their voice instead of the words. What is it carrying today?", "Write what the voice carried.")
    ]

    /// Charges for upcoming calendar events whose titles name a confirmed,
    /// non-resting thread. Pure: the app layer only converts these into
    /// scheduled whispers.
    static func preMeetingCharges(
        ledger: PeopleLedger,
        events: [CalendarEventSignal],
        now: Date,
        calendar: Calendar = .current
    ) -> [PersonCharge] {
        let active = ledger.threads.filter { !$0.resting }
        guard !active.isEmpty else { return [] }

        var charges: [PersonCharge] = []
        let upcoming = events
            .filter { !$0.isAllDay }
            .filter { $0.startsAt.timeIntervalSince(now) > 20 * 60 }
            .filter { $0.startsAt.timeIntervalSince(now) <= chargeHorizonSeconds }
            .sorted { $0.startsAt < $1.startsAt }

        for event in upcoming {
            guard charges.count < maxArmedCharges else { break }
            guard let thread = active.first(where: {
                containsWholeWordInsensitive($0.name, in: event.title)
            }) else { continue }
            let fireAt = max(now.addingTimeInterval(60), event.startsAt.addingTimeInterval(-chargeLeadSeconds))
            guard fireAt < event.startsAt else { continue }

            let threadSlug = Self.slug(for: thread.name)
            let seed = abs("\(event.id)-\(thread.id)-person-charge".stableHash)
            let assignment = chargePrompts[seed % chargePrompts.count]
            charges.append(
                PersonCharge(
                    eventID: event.id,
                    personName: thread.name,
                    personSlug: threadSlug,
                    fireAt: fireAt,
                    title: "You see \(thread.name) at \(timeLabel(for: event.startsAt, calendar: calendar))",
                    body: "A mission, if you want it: \(assignment.prompt)",
                    keepPrompt: assignment.proof,
                    tags: ["people", "connection", "person-charge", assignment.id, "person:\(threadSlug)"]
                )
            )
        }
        return charges
    }

    static func timeLabel(for date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hour24 = components.hour ?? 0
        let minute = components.minute ?? 0
        var hour12 = hour24 % 12
        if hour12 == 0 { hour12 = 12 }
        return minute == 0 ? "\(hour12)" : String(format: "%d:%02d", hour12, minute)
    }

    private static func containsWholeWordInsensitive(_ word: String, in text: String) -> Bool {
        let lowered = text.lowercased()
        let needle = word.lowercased()
        var start = lowered.startIndex
        while let range = lowered.range(of: needle, range: start..<lowered.endIndex) {
            let beforeOK = range.lowerBound == lowered.startIndex
                || !lowered[lowered.index(before: range.lowerBound)].isLetter
            let afterOK = range.upperBound == lowered.endIndex
                || !lowered[range.upperBound].isLetter
            if beforeOK && afterOK { return true }
            start = range.upperBound
        }
        return false
    }
}

// MARK: - Weather on the band

/// What the real sky does to the static between stations. Real radio hears
/// weather: lightning crashes across every frequency at the moment of the
/// flash, rain and snow on an aerial fry and hush, wind sets far signals
/// fading in and out, and a clear night lets distant voices carry. Built only
/// from a believed `PaperSky`, so an absent or forgotten sky is a calm band:
/// the dial never claims weather the leaf would not.
struct RadioBandWeather: Equatable, Sendable {
    /// Multiplier on the hiss floor.
    var hiss: Double = 1
    /// 0 bright ... 1 muffled, as through wool.
    var darkness: Double = 0
    /// Density of fine precipitation crackle, 0...1.
    var sizzle: Double = 0
    /// Strength of lightning crashes, 0...1. Storms only.
    var crashes: Double = 0
    /// Depth of the slow fading, 0...1. Wind drives it.
    var fading: Double = 0
    /// How far almost-words carry into the open band, 0...1. Clear nights.
    var reach: Double = 0

    static let calm = RadioBandWeather()

    /// The seed the leaf uses for its strikes, so a crash on the dial lands on
    /// the same instant the page is lit.
    static let lightningSeed = 0x5707

    static func band(for sky: PaperSky?) -> RadioBandWeather {
        guard let sky else { return .calm }
        let amount = sky.intensity
        var band = RadioBandWeather()
        switch sky.condition {
        case .clear:
            band.hiss = sky.isDay ? 0.95 : 0.78
            band.reach = sky.isDay ? 0 : 0.7
        case .cloud:
            band.darkness = 0.15
            band.reach = sky.isDay ? 0 : 0.3
        case .fog:
            band.hiss = 0.9
            band.darkness = 0.62
            band.fading = 0.2
        case .rain:
            band.hiss = 1 + 0.3 * amount
            band.darkness = 0.1
            band.sizzle = 0.25 + 0.65 * amount
        case .snow:
            band.hiss = 1.1
            band.darkness = 0.45
            band.sizzle = 0.12 + 0.3 * amount
        case .storm:
            band.hiss = 1.25
            band.darkness = 0.1
            band.sizzle = 0.4 + 0.4 * amount
            band.crashes = 0.5 + 0.5 * amount
        }
        band.fading = max(band.fading, sky.wind * 0.8)
        return band
    }

    /// A line for the dial when the weather is what the reader is hearing.
    var dialLine: String? {
        if crashes > 0 { return "Lightning somewhere is shouting over every station at once." }
        if sizzle > 0, darkness > 0.3 { return "Snow on the aerial. The whole band has gone hushed." }
        if sizzle > 0 { return "Rain on the aerial, frying softly in the gaps." }
        if darkness > 0.5 { return "Fog got into the band. Everything sounds wrapped in wool." }
        if reach > 0.5 { return "A clear night. Far-off voices are carrying tonight." }
        if fading > 0.5 { return "The wind keeps blowing the far voices in and out." }
        return nil
    }
}

// MARK: - Overhead: the station the sky plays

/// Which composer the Overhead station runs. Built only from a believed
/// `PaperSky`, so no reading (or a forgotten one) means the station is off
/// the air rather than playing weather it was never told about.
enum OverheadSky: Equatable, Sendable {
    case clear(night: Bool)
    case cloud(night: Bool)
    case rain(amount: Double)
    case storm(amount: Double)
    case windy(amount: Double, night: Bool)
    case snow(amount: Double)
    case fog

    static let stationID = "overhead"

    /// Wind this strong takes over a dry sky.
    static let windyThreshold = 0.6

    static func from(_ sky: PaperSky?) -> OverheadSky? {
        guard let sky else { return nil }
        let night = !sky.isDay
        switch sky.condition {
        case .storm: return .storm(amount: sky.intensity)
        case .rain: return .rain(amount: sky.intensity)
        case .snow: return .snow(amount: sky.intensity)
        case .fog: return .fog
        case .clear, .cloud:
            if sky.wind >= windyThreshold { return .windy(amount: sky.wind, night: night) }
            return sky.condition == .clear ? .clear(night: night) : .cloud(night: night)
        }
    }

    /// The composer's family, for switching only when the music would change.
    var family: String {
        switch self {
        case .clear(let night): return night ? "clear-night" : "clear-day"
        case .cloud(let night): return night ? "clear-night" : "clear-day"
        case .rain: return "rain"
        case .storm: return "storm"
        case .windy: return "windy"
        case .snow: return "snow"
        case .fog: return "fog"
        }
    }

    /// The station's title line: who is playing it right now.
    static func playedBy(_ sky: PaperSky?) -> String {
        guard let sky, let overhead = from(sky) else {
            return "Off the air. The sky hasn't told it anything it can stand behind."
        }
        let when = sky.isDay ? "today" : "tonight"
        let player: String
        switch overhead {
        case .clear: player = sky.isDay ? "a clear sky" : "a clear night"
        case .cloud: player = "cloud"
        case .rain(let amount): player = amount < 0.25 ? "drizzle" : amount > 0.7 ? "a downpour" : "rain"
        case .storm: player = "a storm"
        case .windy: player = "the wind"
        case .snow(let amount): player = amount > 0.6 ? "heavy snow" : "snow"
        case .fog: player = "fog"
        }
        var line = "Played \(when) by \(player)"
        if case .windy = overhead {
            // The wind is already the player.
        } else if sky.wind > 0.6 {
            line += ", and a lot of wind"
        } else if sky.wind > 0.35 {
            line += ", a little wind"
        }
        return line + "."
    }
}

// MARK: - The past in the static

/// Something the reader kept weeks ago that the static between stations can
/// carry back: a few of their own words, and their own voice when a kept
/// memo exists. Small and plain on purpose, so the archive is never copied
/// as Pages into the radio.
struct RadioPastSelfEcho: Equatable, Sendable {
    var pageID: String
    var keptAt: Date
    /// At most fourteen of the reader's own words.
    var quote: String?
    /// A kept voice memo on that Page, by file path.
    var voicePath: String?
}

enum RadioPastSelf {
    /// Nothing younger than three weeks: this is the past, not yesterday.
    static let minimumAge: TimeInterval = 21 * 86_400
    /// Ages that feel like an anniversary, in days: three weeks, about three
    /// months, about six, a year.
    static let anniversaries: [Double] = [21, 91, 182, 365]

    static func echoes(
        days: [BookDay],
        now: Date,
        limit: Int = 24,
        fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
    ) -> [RadioPastSelfEcho] {
        var found: [RadioPastSelfEcho] = []
        for day in days {
            for page in day.pages {
                let age = now.timeIntervalSince(page.createdAt)
                guard age >= minimumAge else { continue }
                let memo = page.mediaAssets.first { $0.kind == .audioFile && fileExists($0.reference) }
                let words = (memo?.voiceTranscript ?? page.reflectiveMaterial).flatMap(Self.quote)
                guard words != nil || memo != nil else { continue }
                found.append(RadioPastSelfEcho(
                    pageID: page.id,
                    keptAt: page.createdAt,
                    quote: words,
                    voicePath: memo?.reference
                ))
            }
        }
        // Anniversary ages first, then the rest by how near they fall to one.
        func distance(_ echo: RadioPastSelfEcho) -> Double {
            let ageDays = now.timeIntervalSince(echo.keptAt) / 86_400
            return anniversaries.map { abs($0 - ageDays) }.min() ?? .infinity
        }
        return Array(found.sorted { distance($0) < distance($1) }.prefix(limit))
    }

    /// The first line of the reader's words, cut to fourteen of them.
    static func quote(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstLine = trimmed.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? trimmed
        let words = firstLine.split { $0.isWhitespace }.map(String.init)
        guard words.count >= 3 else { return nil }
        return words.count <= 14 ? firstLine : words.prefix(14).joined(separator: " ") + "\u{2026}"
    }

    /// Pick one for a session in the static, favouring the nearest anniversary
    /// but not always the same one.
    static func pick(_ echoes: [RadioPastSelfEcho], wantingVoice: Bool, seed: Int) -> RadioPastSelfEcho? {
        let pool = wantingVoice ? echoes.filter { $0.voicePath != nil } : echoes.filter { $0.quote != nil }
        guard !pool.isEmpty else { return nil }
        let head = pool.prefix(4)
        return head[head.startIndex + abs(seed) % head.count]
    }

    /// What the dial almost caught, said on the page.
    static func caughtLine(_ quote: String, isVoice: Bool, seed: Int) -> String {
        let lines = isVoice ? [
            "That voice under the hiss is yours. It said \u{201C}\(quote)\u{201D} a while ago and is still saying it.",
            "Somewhere under the static you are talking: \u{201C}\(quote)\u{201D}",
        ] : [
            "Under the hiss, almost words. They sound like yours: \u{201C}\(quote)\u{201D}",
            "The static caught something you kept a while back: \u{201C}\(quote)\u{201D}",
            "For a second the noise made words, and they were yours: \u{201C}\(quote)\u{201D}",
        ]
        return lines[abs(seed) % lines.count]
    }
}
