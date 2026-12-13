import Foundation
#if canImport(NaturalLanguage)
import NaturalLanguage
#endif

// The braid's decision, made before a single sentence is written.
//
// The old engine decided and wrote in one motion: every template took the
// night's anchor noun and returned a finished sentence. That is why the braid
// could not braid - a template takes one argument, so a page could only ever be
// independently-authored sentences sharing a noun. Measured on 2026-08-16: 5%
// of sentences related to more than one of the reader's facts, and 80 of 81
// world strings interpolated the reader's noun.
//
// So deciding is separated from writing. This file is the decision. It holds
// what the page is about, which of the reader's own atoms are on it and what
// job each one does, what the world is doing tonight, what returned from an
// earlier night, how long the night has earned to be, and what it should leave
// behind. Gemma consumes it for native publication. The instant house renderer
// remains a plan diagnostic for tests and non-native previews; scaffolding does
// not enter the native publication pool.
//
// **The law about strings.** The plan carries evidence - the reader's exact
// words, a canonical world fact, the concrete detail that returned - and those
// are strings, with source ids. It must never carry a *rendered sentence*. The
// moment a field holds "the company arrived" or "the debt noticed", the
// template bank has been rebuilt one level up and given a new name.

/// One atom of material, at the grain a claim can actually be checked against.
///
/// A page is too coarse. "I did not call Sam, but I did water the plants" is
/// one page and two facts, and a rewrite that recombines them into "you called
/// Sam about the plants" preserves every word of the page while inventing the
/// evening. Claims are checked per contribution, never per page.
extension SceneEvidence {
    /// A Bleed article or a notice opens with its headline on a line of its
    /// own ("Where Things Are Now"). Split into sentences, the headline runs
    /// into the first one; it is a heading, not a sentence of the world.
    static func withoutHeadline(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        guard let first = lines.first?.trimmingCharacters(in: .whitespaces), !first.isEmpty,
              let nextIndex = lines.dropFirst().firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
              let nextFirst = lines[nextIndex].trimmingCharacters(in: .whitespaces).first, nextFirst.isUppercase || nextFirst == "*",
              first.split(separator: " ").count <= 8,
              let last = first.last, !".!?:;,\u{201D}\"".contains(last) else { return text }
        return lines[nextIndex...].joined(separator: "\n")
    }
}

struct SceneEvidence: Equatable, Codable, Identifiable {
    enum Kind: String, Codable, Equatable {
        /// A line the reader wrote.
        case writtenLine
        /// A path the reader chose inside a fiction page.
        case fictionChoice
        /// A photograph they kept, carrying their own caption.
        case photograph
        /// A recording they kept, carrying their own transcript.
        case voiceRecording
        /// A scene the Book wrote and the reader kept. Evidence of the shared
        /// fictional world, and never evidence about the reader's life.
        case keptFiction
        /// Something the reader kept without adding a word to it: a quotation,
        /// a weather reading, a card they took and did not write on.
        ///
        /// The keeping is the receipt. The *words* are somebody else's, which
        /// is the whole reason this is its own kind - a night whose only record
        /// was a Rumi quote and the rain used to produce no evidence at all,
        /// and the obvious repair (call it a written line) would have had the
        /// Book hand the reader Rumi's sentence back as their own.
        case keptThing
    }

    /// `page-market#0`. Stable because a page's contributions are derived in a
    /// fixed order from its own content.
    var id: String
    var pageID: String
    var kind: Kind
    /// The reader's words, or the world's own record. Evidence, not prose.
    var text: String
    var occurredAt: Date
    /// Whether a claim about this atom is a claim about the reader's life.
    ///
    /// A kept thing is not. The reader chose it, which is a fact about their
    /// evening, but its sentence is not their sentence and may never be turned
    /// to face them.
    var isAboutTheReadersLife: Bool { kind != .keptFiction && kind != .keptThing }

    /// Facing “I should” toward the Reader turns their private thought into
    /// an instruction from the Book. Let them own those words in both tellings.
    var narration: String {
        kind == .writtenLine ? Self.narrateWriting(text) : BraidSceneWriter.secondPerson(text)
    }

    static let writtenQuote = "You wrote, «"

    static func narrateWriting(_ text: String) -> String {
        if text.range(of: #"(?i)^I (?:should|ought to|must|had better)\b"#,
                      options: .regularExpression) != nil {
            return "\(writtenQuote)\(text)»"
        }
        return BraidSceneWriter.secondPerson(text)
    }

    /// Whether this atom exists because the reader put their hand on it - wrote
    /// it, chose it, photographed it, spoke it, or kept it.
    ///
    /// Every kind qualifies except kept fiction, which arrives on the desk
    /// whether or not anybody is reading. This is the question the quiet-day
    /// gate should have been asking all along.
    var isTheReadersOwnKeeping: Bool { kind != .keptFiction }
    /// Hard material the reader has not given permission to make a tale of.
    var isUnclearedShadow: Bool
}

/// What an atom is doing on the page. Most nights most atoms are witnesses;
/// a night where everything is dramatic is a night that is lying.
enum SceneJob: String, Codable, Equatable, CaseIterable {
    /// What the page is truly about.
    case anchor
    /// What enters and unsettles.
    case disturbance
    /// What makes the situation difficult.
    case pressure
    /// What changes the terms.
    case turn
    /// What remains afterward.
    case residue
    /// An important fact that belongs on the page and should not be forced
    /// into a dramatic role it does not have.
    case witness
}

struct ScenePlacement: Equatable, Codable {
    var evidenceID: String
    var job: SceneJob
}

/// The one place tonight where the reader's day and the kept fiction touch.
///
/// The plan was marking kept fiction as a disturbance and then leaving the join
/// itself to whoever was writing - which meant the single move that decides
/// whether a night reads as a faerie tale or as a list was improvised, and on
/// the floor was not made at all: the writer paragraphs by realm, so the fiction
/// sat in its own block with nothing reaching across.
///
/// The join is adjacency, never equivalence. Two things share a paragraph and
/// neither explains the other; the moment one is offered as the meaning of the
/// other, the Book is telling somebody what their life is about.
struct SceneCrossing: Equatable, Codable {
    var livedID: String
    var fictionID: String
    /// A word the two happen to share, when they share one. Usually nil, and the
    /// crossing is honest without it.
    var pivot: String?
}

/// A licensed relation between two of the reader's own facts.
///
/// This is where an honest page gets its length. Measured across the corpus,
/// only 5% of sentences related to more than one fact - the braid listed rather
/// than braided - and every attempt to lengthen a page by other means bought
/// sentences about the Book instead. Four facts have six possible pairings, and
/// a sentence whose content comes from a *pairing* cannot be generic filler,
/// because no two pairings are alike.
///
/// Detection is mechanical. `sharedNoun` is checkable; "these both feel like
/// endings" is a horoscope, and the moment this starts detecting meaning it has
/// become the thing the whole design exists to prevent.
struct SceneRelation: Equatable, Codable {
    enum Kind: String, Codable, Equatable {
        /// The same thing turns up in both.
        case sharedThing
        /// The same person is in both.
        case sharedPerson
        /// The day's first thing and its last.
        case acrossTheDay
    }

    var kind: Kind
    var evidenceIDs: [String]
    /// The word the relation rests on, so the renderer can be specific and the
    /// reader can check it.
    var pivot: String?
    /// The line rests on something the night refused to resolve, so it may name
    /// what is true of the pair and may not give it an ending.
    ///
    /// This started as a rule that grief days got no lines at all, which made the
    /// Book quietest on the nights it could do the most good. Naming a connection
    /// is not closing one: what a hard page must never do is explain, resolve or
    /// brighten, and none of those is the same as paying attention.
    var holdsOpen: Bool = false

    init(kind: Kind, evidenceIDs: [String], pivot: String? = nil, holdsOpen: Bool = false) {
        self.kind = kind
        self.evidenceIDs = evidenceIDs
        self.pivot = pivot
        self.holdsOpen = holdsOpen
    }
}

/// What the page is permitted to *do* with its material. Not what it means.
enum SceneTransformation: String, Codable, Equatable, CaseIterable {
    /// Two things set beside each other, with the relation left to the reader.
    case juxtaposition
    /// Something is recognised as having happened before.
    case recognition
    /// The situation is made harder, not resolved.
    case complication
    /// A return to something earlier, changed.
    case ret
    /// Something is declined, and the declining is the event.
    case refusal
    /// The page reports and does not transform. A legitimate night.
    case none
}

/// How the fictional world relates to the reader's day tonight.
///
/// `independent` exists because the world had no life of its own: 80 of 81
/// world strings took the reader's noun as an argument, so the Academy could
/// never do anything until a coffee mug authorised it. A world that only ever
/// mirrors the reader is not a world beyond them; it is a flattering surface.
enum WorldBeatMode: String, Codable, Equatable, CaseIterable {
    /// Something happens in the world whether or not the reader supplied a
    /// matching noun.
    case independent
    /// The reader's detail genuinely crosses its path.
    case intersecting
    /// The two worlds do different things beside each other.
    case counterpoint
    /// They resemble one another, with no claim of cause.
    case echoing
}

/// Which shelf supplied a piece of the world's business.
///
/// The source changes what belongs in the skeleton. House canon needs one
/// stable fact. An undertaking needs its ledger beat and trace, not the
/// already-authored scene that another Page may print. A world event needs its
/// present phase. Gemma receives those bones and writes the braid's telling.
enum SceneWorldBeatSource: String, Codable, Equatable {
    case houseCanon
    case undertaking
    case worldEvent
}

/// A canonical piece of the world's own business.
///
/// `fact` is world material the renderer may develop - it is never reader
/// biography, and it is never a sentence to print verbatim.
struct SceneWorldBeat: Equatable, Codable {
    var id: String
    var mode: WorldBeatMode
    var fact: String
    /// The continuity thread this belongs to, when it belongs to one.
    var threadID: String?
    /// Which kept fiction this crosses, when the mode is `intersecting`. Without
    /// it "the reader's detail genuinely crosses its path" was an instruction
    /// with no path named, and a renderer had to guess which one.
    var crossesEvidenceID: String?
    /// Typed context for the writer. Optional keeps plans decoded from older
    /// archives legible while new plans stop smuggling finished scenes into the
    /// skeleton.
    var source: SceneWorldBeatSource? = nil
    var subject: String? = nil
    var actorID: String? = nil
    var circumstance: String? = nil
    var trace: String? = nil
}

/// A deterministic receipt for non-Page material commissioned into a braid.
///
/// Kept Pages already have durable archive ids. The Academy's own business,
/// Cast undertakings and monthly world events do not always have a Page to
/// point at, so their small receipt travels on the finished braid instead. It
/// is display provenance only: Gemma never sees it and never has to emit it.
struct BraidContributionReceipt: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, Equatable {
        case academy
        case cast
        case worldEvent
    }

    enum Destination: String, Codable, Equatable {
        case castLedger
    }

    static let encodedTagPrefix = "braid-contribution-world:"
    static let pageTagPrefix = "braid-contribution-page:"

    var id: String
    var kind: Kind
    var title: String
    var detail: String
    var destination: Destination?

    init(beat: SceneWorldBeat) {
        id = beat.id
        let source = beat.source ?? .houseCanon
        switch source {
        case .houseCanon:
            kind = .academy
            title = "The Academy"
            destination = nil
        case .undertaking:
            kind = .cast
            title = beat.subject?.nonEmpty ?? "Cast Ledger"
            destination = .castLedger
        case .worldEvent:
            kind = .worldEvent
            title = beat.subject?.nonEmpty ?? "The ongoing story"
            destination = nil
        }

        var pieces = [beat.fact]
        pieces += [beat.circumstance, beat.trace].compactMap { $0?.nonEmpty }
        var seen = Set<String>()
        detail = pieces.filter { seen.insert($0).inserted }.joined(separator: " ")
    }

    private init(
        id: String,
        kind: Kind,
        title: String,
        detail: String,
        destination: Destination?
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.destination = destination
    }

    var encodedTag: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return Self.encodedTagPrefix + data.base64EncodedString()
    }

    static func receipts(in tags: [String]) -> [BraidContributionReceipt] {
        var receipts: [BraidContributionReceipt] = tags.compactMap { tag in
            guard tag.hasPrefix(encodedTagPrefix),
                  let data = Data(base64Encoded: String(tag.dropFirst(encodedTagPrefix.count)))
            else { return nil }
            return try? JSONDecoder().decode(BraidContributionReceipt.self, from: data)
        }
        var seen = Set(receipts.map(\.id))

        // Braids made before the display receipt existed still carried the
        // world claim id. Recover the honest amount we know from that id and no
        // more, so an older Page does not lose its sources merely for being old.
        for tag in tags where tag.hasPrefix("braid-claim:world:") {
            let id = String(tag.dropFirst("braid-claim:world:".count))
            guard !seen.contains(id), let recovered = legacyReceipt(for: id) else { continue }
            seen.insert(id)
            receipts.append(recovered)
        }

        return receipts.sorted { left, right in
            if left.kind.rawValue != right.kind.rawValue {
                return left.kind.rawValue < right.kind.rawValue
            }
            return left.title.localizedCaseInsensitiveCompare(right.title) == .orderedAscending
        }
    }

    static func pageIDs(in tags: [String]) -> [String] {
        var seen = Set<String>()
        return tags.compactMap { tag in
            guard tag.hasPrefix(pageTagPrefix) else { return nil }
            return String(tag.dropFirst(pageTagPrefix.count)).nonEmpty
        }
        .filter { seen.insert($0).inserted }
    }

    private static func legacyReceipt(for id: String) -> BraidContributionReceipt? {
        if let fact = SceneWorldCanon.facts.first(where: { $0.id == id }) {
            return BraidContributionReceipt(
                beat: SceneWorldBeat(
                    id: fact.id,
                    mode: .independent,
                    fact: fact.text,
                    threadID: fact.threadID,
                    crossesEvidenceID: nil,
                    source: fact.source,
                    subject: fact.subject,
                    actorID: fact.actorID,
                    circumstance: fact.circumstance,
                    trace: fact.trace
                )
            )
        }
        if id.hasPrefix("undertaking:") {
            return BraidContributionReceipt(
                id: id,
                kind: .cast,
                title: "Cast Ledger",
                detail: "A Cast undertaking entered this braid.",
                destination: .castLedger
            )
        }
        if id.hasPrefix("world-event:") {
            let rawName = String(id.dropFirst("world-event:".count))
            let name = rawName.split(separator: "-")
                .map { $0.prefix(1).uppercased() + $0.dropFirst() }
                .joined(separator: " ")
            return BraidContributionReceipt(
                id: id,
                kind: .worldEvent,
                title: name.nonEmpty ?? "The ongoing story",
                detail: "This event's current happening entered the braid.",
                destination: nil
            )
        }
        // A WORLD claim may also point at a kept-fiction evidence atom. That
        // Page already appears through its archive receipt; an opaque atom id
        // is not grounds for calling it Academy business.
        return nil
    }
}

/// Something the reader came back to.
///
/// This is the record of the transformation. In a real month the reader walked
/// back past a chair to see if it was still there, bought the recorder they had
/// seen in a window, and began taking a rerouted street on purpose. The engine
/// noticed none of it and invented frost on a window instead. A return is the
/// reader's own evidence that they have started living differently, and it
/// outranks anything the Book can invent.
struct SceneReturn: Equatable, Codable {
    var evidenceID: String
    var priorPageID: String
    var priorText: String
    var daysSince: Int
    /// Whether this return is the night's spine rather than a passing echo.
    var isSpine: Bool
    var priorKind: SceneEvidence.Kind? = nil

    var narration: String {
        priorKind == .writtenLine ? SceneEvidence.narrateWriting(priorText) : BraidSceneWriter.secondPerson(priorText)
    }
}

/// What the last few nights looked like, so this one can differ on purpose.
///
/// The engine already carried recent-move ages and prose memory, but only ever
/// to *avoid repeating* — never to deliberately vary. Across thirty nights that
/// produced 17 titles in one mould, 22 pages with the same paragraph count, and
/// five blank days rendering the same page byte for byte. In a printed volume
/// that is five identical pages.
struct SceneShapeMemory: Equatable, Codable {
    var recentTitleShapes: [String]
    var recentParagraphCounts: [Int]
    var recentClosingShapes: [String]
    var recentOpeningPostures: [String]

    static let empty = SceneShapeMemory(
        recentTitleShapes: [],
        recentParagraphCounts: [],
        recentClosingShapes: [],
        recentOpeningPostures: []
    )
}

/// What the page should leave behind for tomorrow to answer.
///
/// Persisted only from what survives into the winning verified page, so the
/// Book never promises itself something it did not actually say.
struct SceneResidueIntent: Equatable, Codable {
    var openedRelationship: String?
    var advancedWorldThread: String?
    var salientDetail: String?
    var leftUnresolved: [String]

    static let empty = SceneResidueIntent(
        openedRelationship: nil,
        advancedWorldThread: nil,
        salientDetail: nil,
        leftUnresolved: []
    )
}

/// The whole decision.
struct BraidScenePlan: Equatable, Codable {
    var dayID: String
    var evidence: [SceneEvidence]
    var placements: [ScenePlacement]
    /// Pairings the page may draw a line between. Never more than a few: a page
    /// that relates everything to everything is a conspiracy board.
    var relations: [SceneRelation] = []
    /// Where the day and the kept fiction touch, decided rather than improvised.
    var crossing: SceneCrossing?
    /// The atom the page is about. Nil on a night with nothing to be about,
    /// which is a real night and not a failure.
    var anchorEvidenceID: String?
    var form: String
    var motion: String
    var pressure: String
    var scale: String
    var transformation: SceneTransformation
    var worldBeat: SceneWorldBeat?
    /// Further world business, on a night the reader kept nothing.
    ///
    /// A day nobody opened the Book is still a day the Book had. Flipping back
    /// to one should find the Academy carrying on: the reader is not the only
    /// thing happening. On a night with receipts these stay empty, because the
    /// world is a counterweight and not the subject.
    var quietDayBeats: [SceneWorldBeat] = []
    /// Optional for previously serialized plans. These protected passages are
    /// composed into the page after generation, never treated as lived atoms.
    var authoredStoryReceipts: [AuthoredContentReceipt]? = nil
    /// Selected world facts already printed today. Editorial context only:
    /// printing is neither another occurrence nor evidence the Reader attended.
    /// Optional so older saved plans still decode.
    var reportedWorldFactIDs: [String]? = nil
    /// The Book's own game for tonight, offered to Gemma as something to play
    /// with (see `BookBusiness`).
    var bookBusiness: BookBusiness.Line? = nil
    /// Something of the reader's own from weeks ago, on a night they kept
    /// nothing. The Book rereads itself when it has nothing new to read.
    var rememberedEvidenceID: String?
    /// Whether the reader kept nothing today.
    ///
    /// Decided before anything is remembered, because the remembered line is
    /// the reader's own material and would otherwise make a closed day look
    /// like an open one - which is exactly what happened, and the Book quietly
    /// went back to writing an ordinary page about a day that never occurred.
    var isQuietDay: Bool = false
    var carriedReturn: SceneReturn?
    /// Atoms that must not be given an ending. The shadow laws in one field.
    var mustRemainUnresolved: [String]
    var earnedWords: ClosedRange<Int>

    /// The band an iPhone 15-class telling is asked for. Rabbit's live turn
    /// stops at 420 output tokens, and a very rich day can earn more than 450
    /// words; asking for that there guarantees a cut-off before the form or
    /// its ending can land. The telling is compressed to a band the device can
    /// finish, without dropping any selected fact.
    static func deviceHonestBand(_ band: ClosedRange<Int>) -> ClosedRange<Int> {
        let lower = min(band.lowerBound, 210)
        let upper = max(lower, min(band.upperBound, 260))
        return lower...upper
    }
    var shape: SceneShapeMemory
    var intendedResidue: SceneResidueIntent
    /// What last night actually left behind, read from the page that won rather
    /// than from what its plan hoped for. This is the half of the loop that
    /// makes the braid part of the transformation instead of a record of it:
    /// tonight can answer yesterday, or decline to.
    var answering: SceneResidueIntent?

    func evidence(for id: String) -> SceneEvidence? {
        evidence.first { $0.id == id }
    }

    func placement(of id: String) -> SceneJob? {
        placements.first { $0.evidenceID == id }?.job
    }

    /// Compact, plan-local aliases for the ids Gemma repeats in its marked
    /// telling. Real Page ids are UUIDs; repeating one on every sentence can
    /// spend much of Rabbit's finite output window on bookkeeping instead of
    /// narrative. Verification expands these back to canonical ids before any
    /// claim, residue, or provenance tag is stored.
    private var commissionedEvidenceIDs: [String] {
        var ids = placements.map(\.evidenceID).sorted()
        if let rememberedEvidenceID, !ids.contains(rememberedEvidenceID) {
            ids.append(rememberedEvidenceID)
        }
        return ids
    }

    func markerID(forEvidenceID id: String) -> String {
        guard let index = commissionedEvidenceIDs.firstIndex(of: id) else { return id }
        return "f\(index + 1)"
    }

    func canonicalClaimID(for markerID: String) -> String {
        let alias = markerID.lowercased()
        guard alias.first == "f",
              let number = Int(alias.dropFirst()),
              number > 0,
              commissionedEvidenceIDs.indices.contains(number - 1) else {
            return markerID
        }
        return commissionedEvidenceIDs[number - 1]
    }

    var anchor: SceneEvidence? {
        anchorEvidenceID.flatMap(evidence(for:))
    }

    /// Atoms a claim about the reader's life may be made from.
    var livedEvidence: [SceneEvidence] {
        evidence.filter(\.isAboutTheReadersLife)
    }

    /// The residue tags for the claims that actually survived onto the page.
    ///
    /// A plan can intend a relation the renderer never wrote, so the intent is
    /// filtered by what the verifier accepted. Tomorrow answers the page, not
    /// the plan.
    func residueTags(surviving claims: [BraidClaim]) -> [String] {
        var tags: [String] = []
        if let relation = intendedResidue.openedRelationship,
           claims.contains(where: { $0.realm == .book }) {
            tags.append("braid-residue-relation:\(relation)")
        }
        if !intendedResidue.leftUnresolved.isEmpty {
            // A marker, not the material. Tomorrow needs to know the Book held
            // something open; it does not need the sentence back.
            tags.append("braid-residue-open")
        }
        if let salient = intendedResidue.salientDetail,
           let anchorEvidenceID,
           claims.contains(where: { $0.sourceIDs.contains(anchorEvidenceID) }) {
            // Clipped: a tag is an index entry, not a paragraph.
            tags.append("braid-residue-salient:\(String(salient.prefix(120)))")
        }
        return tags + publicationLeaf(surviving: claims)
    }

    /// Best-effort continuity receipts for an unmarked prose telling.
    ///
    /// These are not sentence-level truth verdicts. The source Pages stamped by
    /// `BraidPageDetails.withSourcePages` remain the authoritative provenance.
    /// This only lets tomorrow's world-thread and binding machinery notice
    /// which commissioned materials left concrete words in the finished prose,
    /// without asking Gemma to interrupt every sentence with an id.
    func provenanceClaimsCarried(in prose: String) -> [BraidClaim] {
        let clean = prose.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }

        var claims = [BraidClaim(realm: .book, sourceIDs: [], text: clean)]
        var seen = Set<String>()

        func append(_ realm: BraidClaim.Realm, id: String, source: String) {
            let key = "\(realm.rawValue):\(id)"
            guard seen.insert(key).inserted,
                  BraidRevisionVerifier.carriesGroundedDetail(clean, from: source)
            else { return }
            claims.append(BraidClaim(realm: realm, sourceIDs: [id], text: clean))
        }

        for placement in placements {
            guard let atom = evidence(for: placement.evidenceID) else { continue }
            let realm: BraidClaim.Realm
            switch atom.kind {
            case .keptFiction: realm = .world
            case .keptThing: realm = .kept
            case .writtenLine, .fictionChoice, .photograph, .voiceRecording: realm = .lived
            }
            append(realm, id: atom.id, source: atom.text)
        }
        if let rememberedEvidenceID, let remembered = evidence(for: rememberedEvidenceID) {
            append(.lived, id: remembered.id, source: remembered.text)
        }
        if let worldBeat {
            append(.world, id: worldBeat.id, source: Self.worldMaterial(worldBeat))
        }
        for beat in quietDayBeats {
            append(.world, id: beat.id, source: Self.worldMaterial(beat))
        }
        if BraidColophon.containsIgnoringCase(clean) {
            claims.append(BraidClaim(realm: .colophon, sourceIDs: [], text: clean))
        }
        return claims
    }

    /// What the week, the month and the year need from tonight.
    ///
    /// `BookOfYouResidue` is the seam every binding reads, and it was being
    /// filled by *re-reading the finished page*: the spine was whichever
    /// sentence came first, and what the night left open was found by looking
    /// for the last sentence ending in a question mark - which held-open
    /// material almost never is, because it is quoted exactly as the reader
    /// wrote it. The plan knows all of it before a word is written.
    ///
    /// Two rules constrain what may be carried, and both are older than this
    /// method:
    ///
    /// 1. **A marker, never the material.** Nothing the night refused to
    ///    resolve is copied into a tag - only its evidence id. Tags travel with
    ///    every page and outlive the night; hauling grief forward as a quotable
    ///    string is how a Book starts reminding somebody of their worst week. A
    ///    binding that wants the thread resolves the id against the reader's own
    ///    archive, where their words already live under their own privacy.
    /// 2. **Only what survived.** If the page dropped the anchor, the night
    ///    proved nothing and leaves nothing behind.
    func publicationLeaf(surviving claims: [BraidClaim]) -> [String] {
        guard let anchorEvidenceID,
              let anchor = evidence(for: anchorEvidenceID),
              claims.contains(where: { $0.sourceIDs.contains(anchorEvidenceID) })
        else { return [] }

        // Persist the editorial bones, not merely the form. A reader may ask
        // the Book to tell this same night again long after the live context is
        // gone; these compact axes let that retelling keep the original shape
        // without preserving or replaying a prose template.
        var tags: [String] = [
            "braid-plan-form:\(form)",
            "braid-plan-motion:\(motion)",
            "braid-plan-pressure:\(pressure)",
            "braid-plan-scale:\(scale)"
        ]
        if !anchor.isUnclearedShadow {
            tags.append("braid-plan-spine:\(Self.leafClipped(anchor.text))")
        }
        // The id, and only the id.
        for id in mustRemainUnresolved.sorted().prefix(2) {
            tags.append("braid-plan-open-id:\(id)")
        }
        if let carried = carriedReturn,
           let atom = evidence(for: carried.evidenceID),
           !atom.isUnclearedShadow {
            tags.append(
                "braid-plan-return:\(carried.daysSince)|\(Self.leafClipped(atom.text))")
        }
        if let crossing,
           let lived = evidence(for: crossing.livedID),
           !lived.isUnclearedShadow {
            tags.append("braid-plan-crossing:\(Self.leafClipped(lived.text))")
        }
        // The receipts that actually survived onto the page, so a binding can
        // reach the reader's own material rather than a summary of it.
        var seen = Set<String>()
        for claim in claims {
            for id in claim.sourceIDs {
                guard let atom = evidence(for: id), atom.isAboutTheReadersLife else { continue }
                guard seen.insert(atom.pageID).inserted else { continue }
                if seen.count > 12 { break }
                tags.append("braid-plan-evidence:\(atom.pageID)")
            }
        }
        return tags
    }

    /// A tag is an index entry, not a paragraph, and tags are persisted with
    /// every page.
    static func leafClipped(_ text: String) -> String {
        let flat = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return flat.count <= 140 ? flat : String(flat.prefix(140))
    }

    /// A stable, prose-free rendering, so the *decision* can be golden-tested
    /// without golden-testing any sentence. This is the artifact the bench
    /// should be arguing about.
    var summary: String {
        var lines: [String] = [
            "day \(dayID)",
            "form \(form) · motion \(motion) · pressure \(pressure) · scale \(scale)",
            "transformation \(transformation.rawValue)",
            "earned \(earnedWords.lowerBound)-\(earnedWords.upperBound) words"
        ]
        if let anchorEvidenceID { lines.append("anchor \(anchorEvidenceID)") }
        for placement in placements.sorted(by: { $0.evidenceID < $1.evidenceID }) {
            let atom = evidence(for: placement.evidenceID)
            lines.append(
                "  \(placement.job.rawValue.padding(toLength: 12, withPad: " ", startingAt: 0))"
                    + "\(placement.evidenceID)  [\(atom?.kind.rawValue ?? "?")]"
            )
        }
        for relation in relations {
            lines.append(
                "  line        \(relation.evidenceIDs.joined(separator: "+"))  [\(relation.kind.rawValue)"
                    + (relation.pivot.map { ": \($0)" } ?? "") + "]"
            )
        }
        if let crossing {
            lines.append(
                "  cross       \(crossing.livedID)+\(crossing.fictionID)"
                    + (crossing.pivot.map { "  [\($0)]" } ?? ""))
        }
        if let worldBeat {
            lines.append("world \(worldBeat.mode.rawValue) · \(worldBeat.id)")
        } else if !quietDayBeats.isEmpty {
            lines.append("world quiet · \(quietDayBeats.map(\.id).joined(separator: " + "))")
        } else {
            lines.append("world none")
        }
        if let carriedReturn {
            lines.append(
                "return \(carriedReturn.evidenceID) after \(carriedReturn.daysSince)d"
                    + (carriedReturn.isSpine ? " · spine" : "")
            )
        }
        if !mustRemainUnresolved.isEmpty {
            lines.append("unresolved \(mustRemainUnresolved.sorted().joined(separator: " "))")
        }
        if let bookBusiness { lines.append("business \(bookBusiness.id)") }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Building the plan

/// Derives tonight's decision from the machinery that already makes it.
///
/// Deliberately a refactor rather than a second brain. `nightlyStoryScore`
/// already chooses which receipts are on the page, the form, the motion, the
/// pressure and the scale; `taleReading` already sizes the night. Those
/// decisions were simply never written down anywhere a renderer other than the
/// house writer could read them. This writes them down.
///
/// Fields whose adapters arrive later - the world beat, the cross-night return,
/// the residue - exist in the schema now and are populated as those adapters
/// land. Leaving them out until then would mean redesigning the plan three
/// times.
enum BraidScenePlanBuilder {
    /// How many pieces of the shared world one braid carries.
    ///
    /// bj, 2026-09-24: "we only need one or two world events for the braid,
    /// not all of them. Like, monthly content world stuff first and foremost
    /// of them, then whatever from the day." The richest bench night handed
    /// Gemma six world sentences beside six of the reader's, and it recited
    /// them in a row. Monthly passages and monthly world events claim these
    /// slots first; the house's own business takes what is left.
    ///
    /// Kept fiction is not counted here (bj, 2026-11-01). A Letter, a Story
    /// scene or a gossip Page the reader kept is their keep, not the world
    /// arriving uninvited, and the shared cap cut one on ten nights of a
    /// simulated October. It has the score's own allowance by scale instead
    /// (`fictionBeatAllowance`), and the wonder braid carries it word for word,
    /// so Gemma is never handed it to recite.
    static let worldItemLimit = 2

    static func plan(
        for day: BookDay,
        context: BraidPromptBuilder.Context = .empty,
        archive: [BookDay] = [],
        shape: SceneShapeMemory? = nil,
        calendar: Calendar = .current
    ) -> BraidScenePlan {
        let prepared = DeterministicBraidwright.preparedContext(for: day, context: context)
        let reading = prepared.taleReading
            ?? prepared.storyScore?.taleReading
            ?? BraidPromptBuilder.taleReading(for: day, context: context)
        let score = prepared.storyScore

        let pages = BraidPromptBuilder.braidEligiblePages(in: day)
        let byID = Dictionary(uniqueKeysWithValues: pages.map { ($0.id, $0) })

        var evidence: [SceneEvidence] = []
        for page in pages {
            evidence += atoms(in: page, context: context, now: day.date)
        }

        // Which atoms the score actually selected, and what job each is doing.
        // A receipt the score did not select is not on the page at all: it is
        // material the night did not have room for, not a witness.
        let livedPageIDs = score.map { Set($0.livedBeats.map(\.pageID)) } ?? []
        let fictionPageIDs = Set(
            ([score?.fictionBeat].compactMap { $0 } + (score?.additionalFictionBeats ?? []))
                .map(\.pageID)
        )
        var selected = evidence.filter {
            livedPageIDs.contains($0.pageID) || fictionPageIDs.contains($0.pageID)
        }

        // The backstop, and the reason a night can no longer lie about itself.
        //
        // `isQuietDay` is `selected.isEmpty`, so for as long as selection was
        // the only route to material, every future rule that narrowed selection
        // could silently convert a day the reader spent into a day the Book
        // reports they were absent for. That is not a bug to fix once. It is a
        // bug class, and this closes it: if the reader put their hand on
        // anything today, the night has material, whatever the score decided.
        //
        // Ranked exactly as the score ranks, so the backstop firing produces
        // the page the score should have produced rather than a different one.
        if selected.isEmpty {
            let keeping = evidence.filter(\.isTheReadersOwnKeeping)
            let ranked = Set(keeping.map(\.pageID))
                .compactMap { byID[$0] }
                .sorted { left, right in
                    let leftGravity = BraidPromptBuilder.threadGravityRank(for: left)
                    let rightGravity = BraidPromptBuilder.threadGravityRank(for: right)
                    if leftGravity != rightGravity { return leftGravity > rightGravity }
                    return (left.createdAt, left.id) < (right.createdAt, right.id)
                }
                .prefix(reading.scale.livedBeatAllowance)
            let allowed = Set(ranked.map(\.id))
            selected = keeping.filter { allowed.contains($0.pageID) }
        }

        // A kept scene can be selected without any of tonight's own words. If
        // the Reader also left a usable lived detail, keep one beside that
        // fiction. The page remains the Reader's and the scene remains the
        // Book's; neither strand gets to impersonate the other.
        selected = preservingReaderPlace(in: selected, from: evidence, score: score)

        // Monthly story passages the reader completed own the world strand
        // first; the world beat takes what they leave. The day's kept fiction
        // has its own room: as many Pages as the score seated for this scale.
        let authored = Array(
            MonthlyIssueBraidMatter.ordered(prepared.authoredStoryReceipts).prefix(worldItemLimit)
        )
        let fictionRoom = reading.scale.fictionBeatAllowance
        // A kept fiction that shares a thing with the reader's day ("the air
        // in the long room would not give the diner a vote", on a night with
        // lunch at Moody's Diner) is the crossing worth keeping, so it goes
        // first; then the score's lead fiction and the rest in its order.
        let crossingFiction = crossing(among: selected, anchor: nil)
            .flatMap { $0.pivot == nil ? nil : $0.fictionID }
            .flatMap { id in selected.first { $0.id == id }?.pageID }
        let fictionOrder = [crossingFiction].compactMap { $0 }
            + ([score?.fictionBeat].compactMap { $0 } + (score?.additionalFictionBeats ?? [])).map(\.pageID)
        var keptFictionPages: [String] = []
        for pageID in fictionOrder + selected.filter({ $0.kind == .keptFiction }).map(\.pageID)
            where !keptFictionPages.contains(pageID)
                && selected.contains(where: { $0.pageID == pageID && $0.kind == .keptFiction }) {
            keptFictionPages.append(pageID)
        }
        let fictionCarried = Set(keptFictionPages.prefix(fictionRoom))
        selected = selected.filter { $0.kind != .keptFiction || fictionCarried.contains($0.pageID) }

        let anchorID = anchorEvidenceID(from: selected, score: score, pages: byID)
        let placements = placements(for: selected, anchorID: anchorID, reading: reading)
        let transformationChoice = transformation(for: reading, score: score)

        var plan = BraidScenePlan(
            dayID: day.id,
            evidence: evidence,
            placements: placements,
            relations: relations(among: selected, leaveOpen: Set(selected.filter(\.isUnclearedShadow).map(\.id))),
            crossing: crossing(among: selected, anchor: anchorID),
            anchorEvidenceID: anchorID,
            form: reading.storyForm.rawValue,
            motion: reading.motion.rawValue,
            pressure: reading.pressure.rawValue,
            scale: reading.scale.rawValue,
            transformation: transformationChoice,
            worldBeat: nil,
            // Defaults to the archive the context is already carrying, so a
            // caller cannot silently disable cross-night reading by forgetting
            // an argument. That is not hypothetical: the first version of this
            // took the archive as a parameter, nothing passed it, and the whole
            // feature was inert in production while its tests passed.
            carriedReturn: carriedReturn(
                tonight: selected,
                archive: archive.isEmpty ? context.recentDays : archive,
                context: context,
                now: day.date,
                calendar: calendar
            ),
            mustRemainUnresolved: selected.filter(\.isUnclearedShadow).map(\.id).sorted(),
            earnedWords: earnedWords(
                for: selected, reading: reading,
                relations: relations(among: selected, leaveOpen: Set(selected.filter(\.isUnclearedShadow).map(\.id)))),
            shape: shape ?? shapeMemory(
                from: archive.isEmpty ? context.recentDays : archive,
                before: day.date
            ),
            intendedResidue: intendedResidue(
                anchor: anchorID,
                evidence: evidence,
                transformation: transformationChoice,
                unresolved: selected.filter(\.isUnclearedShadow).map(\.id).sorted()
            ),
            answering: residue(
                leftBy: archive.isEmpty ? context.recentDays : archive,
                before: day.date
            )
        )
        // Assigned after construction because the mode is read off the night the
        // plan describes: a page holding hard material gets the world beside it
        // and never about it.
        // A closed day is not an empty one.
        plan.isQuietDay = selected.isEmpty
        let worldArchive = (archive.isEmpty ? context.recentDays : archive) + [day]
        let storyPrintHistory = context.bleedPrintHistory + worldArchive.flatMap(\.pages)
            .filter { $0.type == .theBleed }
            .compactMap { BleedPrintRecord.decode($0.metadata?[BleedPrintRecord.metadataKey]) }
        let dailyPulse = SceneWorldCanon.dailyPulse(
            on: day.date, worldEvents: context.activeWorldEvents + context.pulseWorldEvents, recentDays: worldArchive,
            printed: storyPrintHistory, through: context.worldStoryCutoff, calendar: calendar
        )
        let liveWorld = SceneWorldCanon.dailyLiveFacts(
            undertakings: context.castUndertakings, worldEvents: context.activeWorldEvents,
            selectedPulse: dailyPulse, hardNight: plan.isHardNight
        )
        let reportedCastFactID = storyPrintHistory
            .filter { record in
                calendar.isDate(record.printedAt, inSameDayAs: day.date)
                    && (context.worldStoryCutoff.map { record.printedAt <= $0 } ?? true)
            }
            .sorted { $0.printedAt > $1.printedAt }
            .flatMap(\.items).compactMap(\.worldFactID)
            .first { id in liveWorld.contains { $0.id == id && $0.source == .undertaking } }
        let preferredWorldID = dailyPulse?.fact.id ?? (context.activeWorldEvents.isEmpty ? reportedCastFactID : nil)
        if !authored.isEmpty {
            plan.authoredStoryReceipts = authored
            // The encountered monthly story owns tonight's world strand. Do
            // not invent a second scheduled scene competing with its outcome.
        } else if plan.isQuietDay {
            if let remembered = remembered(
                from: archive.isEmpty ? context.recentDays : archive,
                context: context,
                before: day.date,
                calendar: calendar
            ) {
                plan.evidence.append(remembered)
                plan.rememberedEvidenceID = remembered.id
            }
            plan.quietDayBeats = SceneWorldCanon.quietDay(
                on: day.date,
                recentDays: archive.isEmpty ? context.recentDays : archive,
                live: liveWorld,
                preferredFactID: preferredWorldID
            )
        } else {
            plan.worldBeat = SceneWorldCanon.beat(
                for: plan,
                recentDays: archive.isEmpty ? context.recentDays : archive,
                on: day.date,
                live: liveWorld,
                continuedElsewhere: plan.answering?.advancedWorldThread,
                preferredFactID: preferredWorldID
            )
        }
        let selectedWorldIDs = Set(([plan.worldBeat].compactMap { $0 } + plan.quietDayBeats).map(\.id))
        let reportedToday = Set(storyPrintHistory.filter { record in
            calendar.isDate(record.printedAt, inSameDayAs: day.date)
                && (context.worldStoryCutoff.map { record.printedAt <= $0 } ?? true)
        }.flatMap(\.items).filter { item in
            guard item.worldFactID?.hasPrefix("world-event:") == true else { return true }
            return dailyPulse != nil && item.worldEventRunID == dailyPulse?.runID
        }.compactMap(\.worldFactID))
        let alreadyReported = selectedWorldIDs.intersection(reportedToday).sorted()
        if !alreadyReported.isEmpty { plan.reportedWorldFactIDs = alreadyReported }
        plan.bookBusiness = BookSulk.pick(
            trashed: context.trashedScenes,
            recentDays: archive.isEmpty ? context.recentDays : archive,
            on: day.date,
            hardNight: plan.isHardNight
        ) ?? BookThreads.pick(
            recentDays: archive.isEmpty ? context.recentDays : archive,
            on: day.date,
            hardNight: plan.isHardNight
        ) ?? BookBusiness.pick(on: day.date, hardNight: plan.isHardNight)
        return plan
    }

    /// A fiction receipt must not crowd out the Reader's actual day. Add one
    /// concrete, eligible lived atom when the score selected none. Prefer the
    /// score's own lived ordering and excerpt; otherwise prefer a fuller atom
    /// deterministically. Hard, uncleared material and kept quotations are not
    /// promoted into lived claims.
    static func preservingReaderPlace(
        in selected: [SceneEvidence],
        from evidence: [SceneEvidence],
        score: BraidPromptBuilder.NightlyStoryScore?
    ) -> [SceneEvidence] {
        // A choice inside a story is real participation, but can't stand
        // in for a sentence the Reader brought home from outside it.
        func personal(_ atom: SceneEvidence) -> Bool {
            atom.isAboutTheReadersLife && atom.kind != .fictionChoice
        }
        guard !selected.contains(where: personal) else { return selected }
        let candidates = evidence.filter { personal($0) && !$0.isUnclearedShadow }
        guard !candidates.isEmpty else { return selected }

        let rankedPages = score?.livedBeats.map(\.pageID) ?? []
        func pageRank(_ pageID: String) -> Int {
            rankedPages.firstIndex(of: pageID) ?? Int.max
        }
        func excerptMatch(_ atom: SceneEvidence) -> Bool {
            guard let excerpt = score?.livedBeats.first(where: { $0.pageID == atom.pageID })?.excerpt,
                  !excerpt.isEmpty else { return false }
            let detail = WonderBraid.normalized(atom.text)
            let scored = WonderBraid.normalized(excerpt)
            return detail.contains(scored) || scored.contains(detail)
        }
        let chosen = candidates.sorted { left, right in
            let leftRank = pageRank(left.pageID), rightRank = pageRank(right.pageID)
            if leftRank != rightRank { return leftRank < rightRank }
            let leftMatch = excerptMatch(left), rightMatch = excerptMatch(right)
            if leftMatch != rightMatch { return leftMatch }
            let leftWords = WonderBraid.contentWords(left.text).count
            let rightWords = WonderBraid.contentWords(right.text).count
            if leftWords != rightWords { return leftWords > rightWords }
            if left.occurredAt != right.occurredAt { return left.occurredAt < right.occurredAt }
            return left.id < right.id
        }.first!
        return selected + [chosen]
    }




    /// What the last few nights looked like.
    ///
    /// Read from the kept braids themselves rather than from intent, because the
    /// question is what the reader *saw*, not what was planned. Over thirty
    /// consecutive nights the old engine produced seventeen titles in one mould,
    /// twenty-two pages with the same paragraph count, and five blank days that
    /// rendered byte for byte identically - which in a printed volume is five
    /// identical pages. None of that was repetition the engine could see,
    /// because it only ever asked "have I used this move recently", never "does
    /// this page look like the last one".
    static func shapeMemory(from archive: [BookDay], before now: Date, limit: Int = 5)
        -> SceneShapeMemory {
        let braids = archive
            .filter { $0.date < now }
            .sorted { $0.date > $1.date }
            .prefix(limit)
            .flatMap { $0.pages }
            .filter { $0.type == .bookOfYou }

        var titles: [String] = []
        var paragraphs: [Int] = []
        var closings: [String] = []
        var openings: [String] = []

        for braid in braids {
            let blocks = braid.userInput
                .components(separatedBy: "\n\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            guard let title = blocks.first else { continue }
            titles.append(titleShape(of: title))
            paragraphs.append(max(0, blocks.count - 1))
            if let last = blocks.last, last != title {
                closings.append(closingShape(of: last))
            }
            if blocks.count > 1 { openings.append(openingPosture(of: blocks[1])) }
        }
        return SceneShapeMemory(
            recentTitleShapes: titles,
            recentParagraphCounts: paragraphs,
            recentClosingShapes: closings,
            recentOpeningPostures: openings
        )
    }

    /// A mould rather than a title: "The Bakery Saw the Fox" and "The Mug Saw
    /// It" are the same shape, and that is the thing a reader notices by night
    /// four.
    private static func titleShape(of title: String) -> String {
        let words = title.split(whereSeparator: \.isWhitespace).map(String.init)
        guard let first = words.first?.lowercased() else { return "empty" }
        let verbs = ["saw", "kept", "answered", "crossed", "charged", "wanted", "made", "would"]
        let verb = words.first { verbs.contains($0.lowercased()) }?.lowercased() ?? "none"
        return "\(first)-\(verb)-\(words.count)"
    }

    private static func closingShape(of paragraph: String) -> String {
        BraidColophon.starts(paragraph) ? "ritual" : "open"
    }

    private static func openingPosture(of paragraph: String) -> String {
        let first = paragraph.split(whereSeparator: \.isWhitespace).first?.lowercased() ?? ""
        switch first {
        case "you", "your": return "reader"
        case "i", "my": return "book"
        default: return "world"
        }
    }

    /// The length the night earned, from what it actually has to say.
    ///
    /// The band used to be a fixed aspiration per scale, and the writer padded
    /// to reach it. Measured on a nine-page night, raising the floor from 280 to
    /// 380 words added ninety-eight words of which **every one was authored and
    /// none was the reader's** - so a longer page was not a fuller one, it was
    /// the same page with more of the Book in it.
    ///
    /// So the floor is derived from substantial material and the ceiling from
    /// the floor. A thin night is allowed to be short, and a night carrying
    /// something hard is allowed to stop early: nothing here pads.
    static func earnedWords(
        for selected: [SceneEvidence],
        reading: BraidPromptBuilder.TaleReading,
        relations: [SceneRelation] = []
    ) -> ClosedRange<Int> {
        // A fragment is not a beat. "Two coffees and a muffin" is real and it is
        // not twenty-five words of anything.
        let substantial = selected.filter { $0.text.split(whereSeparator: \.isWhitespace).count >= 5 }
        // Two different kinds of short, and they were sharing a band.
        //
        // A night the reader never opened the Book has no material at all, and
        // the closed-day writer was already producing about 110 words against a
        // band that stopped at 90 - there, the band was wrong, not the page.
        //
        // A night that kept one four-word fragment is a different thing. It has
        // material, the material is thin, and it is allowed to be short: padding
        // it out is exactly the filler this whole band exists to refuse.
        if selected.isEmpty { return 90...150 }
        guard !substantial.isEmpty else { return 40...90 }

        // A page is as long as what the reader gave it.
        //
        // This was a flat 26 words per entry, so a night where somebody wrote two
        // hundred words about their father earned exactly what a night of two
        // shopping lists earned. The reader's own supply is the one allowance
        // that cannot become filler: it is already their material, and the page
        // is carrying more of it rather than talking around it. Capped, because
        // one enormous entry is still one evening.
        let fromTheReader = substantial.reduce(0) { total, atom in
            let words = atom.text.split(whereSeparator: \.isWhitespace).count
            return total + 20 + min(words, 70) * 3 / 5
        }
        // A drawn line rests on two facts, so it can be elaborated without
        // inventing anything. This is the only other allowance that buys
        // sentences *about the reader* rather than sentences about the Book,
        // which is why length is licensed per relation and not per hundred words.
        let perRelation = 30
        let bookVoice = 34
        let earned = fromTheReader + relations.count * perRelation + bookVoice
        // The scale's own ceiling is a judgement about the night's weight, so it
        // still caps - but it is raised by what the reader supplied, because a
        // glimpse they wrote three paragraphs about is not a glimpse.
        let room = relations.count * perRelation + max(0, fromTheReader - substantial.count * 26)
        let cap = reading.scale.targetWordBand.upperBound + room
        let floor = min(cap, earned)
        // The band's headroom sits *above* the floor's own cap, never beside it.
        // These were two caps computed independently, and only the floor's was
        // raised by what the reader supplied: two sixty-word keeps on a night
        // with three drawn lines earned a floor of 236 against a ceiling of 235.
        // `236...235` is not a short page, it is a trap, and it took the whole
        // app down to the home screen the moment a braid began.
        let ceiling = min(cap + 60 + relations.count * 25, Int(Double(floor) * 1.7))
        return max(40, floor)...max(90, ceiling)
    }


    /// What tonight should leave behind.
    ///
    /// Only ever what the page decided, never a promise about what it means. The
    /// residue is the Book's own side of the loop - what it opened, which world
    /// thread it moved, which detail it made salient - and tomorrow may answer it
    /// or leave it.
    private static func intendedResidue(
        anchor: String?,
        evidence: [SceneEvidence],
        transformation: SceneTransformation,
        unresolved: [String]
    ) -> SceneResidueIntent {
        SceneResidueIntent(
            openedRelationship: transformation == .none ? nil : transformation.rawValue,
            advancedWorldThread: nil,
            salientDetail: anchor.flatMap { id in
                evidence.first { $0.id == id }?.text
            },
            leftUnresolved: unresolved
        )
    }

    /// What last night left, read from the page that won.
    ///
    /// Deliberately from the stamps rather than from a stored plan: a page can
    /// lose, be rewritten, or be refused, and a residue built from intent would
    /// have the Book answering something it never said. `braid-claim:world:` and
    /// `braid-residue-salient:` are records of what actually reached the reader.
    static func residue(leftBy archive: [BookDay], before now: Date) -> SceneResidueIntent? {
        guard let braid = archive
            .filter({ $0.date < now })
            .sorted(by: { $0.date > $1.date })
            .flatMap({ $0.pages })
            .first(where: { $0.type == .bookOfYou })
        else { return nil }

        func value(_ prefix: String) -> String? {
            braid.tags.first { $0.hasPrefix(prefix) }
                .map { String($0.dropFirst(prefix.count)) }
                .flatMap { $0.isEmpty ? nil : $0 }
        }
        let world = value("braid-claim:world:")
        let salient = value("braid-residue-salient:")
        let relation = value("braid-residue-relation:")
        // What was left open, so tomorrow knows the Book has already sat with
        // something and did not resolve it. Carried as a count rather than as
        // the material: the sentences themselves belong to the page they were
        // written on, and hauling grief forward as a quotable string is how a
        // Book starts reminding somebody of their worst week.
        let open = braid.tags
            .filter { $0.hasPrefix("braid-residue-open") }
            .map { _ in "open" }
        guard world != nil || salient != nil || relation != nil || !open.isEmpty else {
            return nil
        }
        return SceneResidueIntent(
            openedRelationship: relation,
            advancedWorldThread: world,
            salientDetail: salient,
            leftUnresolved: open
        )
    }

    /// What the reader came back to.
    ///
    /// This is the measurement that reframed the whole project. A simulated
    /// month held five through-lines in the reader's own material - a chair with
    /// a sign on it that they walked back to see, a recorder they noticed in a
    /// window and later bought, a coin lost through a hole in a pocket, apples
    /// cooked down and finished, a rerouted street they began taking on purpose
    /// - and the Book connected **none** of them. It invented frost on a window
    /// instead, and repeated it four nights running.
    ///
    /// Detection is mechanical on purpose. A shared *distinctive* word between
    /// tonight and an earlier night is checkable; "these both feel like
    /// endings" is a horoscope. If this ever starts detecting meaning, it has
    /// become the thing the whole design exists to avoid.
    static func carriedReturn(
        tonight: [SceneEvidence],
        archive: [BookDay],
        context: BraidPromptBuilder.Context,
        now: Date,
        calendar: Calendar
    ) -> SceneReturn? {
        guard !archive.isEmpty, !tonight.isEmpty else { return nil }

        // Two days is the floor. A thing mentioned again tomorrow is a
        // continuation; a thing that comes back after a week is a return, and
        // the reader is the one who brought it back.
        var earlier: [(atom: SceneEvidence, days: Int)] = []
        for archived in archive {
            let days = calendar.dateComponents([.day], from: archived.date, to: now).day ?? 0
            guard days >= 2, days <= 30 else { continue }
            for page in BraidPromptBuilder.braidEligiblePages(in: archived) {
                for atom in atoms(in: page, context: context, now: archived.date)
                where atom.isAboutTheReadersLife && !atom.isUnclearedShadow {
                    earlier.append((atom, days))
                }
            }
        }
        guard !earlier.isEmpty else { return nil }

        // How many separate earlier days each word turns up on. A word the
        // reader uses constantly is not a return; it is their vocabulary.
        var daysPerWord: [String: Set<Int>] = [:]
        for (atom, days) in earlier {
            for word in distinctiveWords(in: atom.text) {
                daysPerWord[word, default: []].insert(days)
            }
        }

        var best: (SceneReturn, rarity: Int)?
        for atom in tonight where atom.isAboutTheReadersLife {
            let words = distinctiveWords(in: atom.text)
            guard !words.isEmpty else { continue }
            for (prior, days) in earlier {
                let shared = words.intersection(distinctiveWords(in: prior.text))
                    .filter { (daysPerWord[$0]?.count ?? 0) <= 2 }
                guard !shared.isEmpty else { continue }
                let rarity = shared.map { daysPerWord[$0]?.count ?? 9 }.min() ?? 9
                let candidate = SceneReturn(
                    evidenceID: atom.id,
                    priorPageID: prior.pageID,
                    priorText: prior.text,
                    daysSince: days,
                    // A gap the reader had to cross deliberately. Coming back to
                    // something after a week is the page's business; after two
                    // days it is an echo.
                    isSpine: days >= 5,
                    priorKind: prior.kind
                )
                if best == nil || rarity < best!.rarity
                    || (rarity == best!.rarity && days > best!.0.daysSince) {
                    best = (candidate, rarity)
                }
            }
        }
        return best?.0
    }

    /// The *things* in a sentence.
    ///
    /// Nouns only, and that restriction is the difference between a return and a
    /// coincidence of vocabulary. Matching on any content word found "I have
    /// never been to" beside "I have never seen" and called it a return; it also
    /// paired "I bought the recorder" with "Bought apples" on the strength of
    /// "bought", and "the pocket had a hole" with "apples that turned out" on
    /// "turned". None of those is a thing coming back. A recorder is.
    private static func distinctiveWords(in text: String) -> Set<String> {
        let content = BraidRevisionVerifier.contentWords(in: text)
        #if canImport(NaturalLanguage)
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text
        var nouns = Set<String>()
        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lexicalClass,
            options: [.omitWhitespace, .omitPunctuation]
        ) { tag, range in
            guard tag == .noun else { return true }
            let word = String(text[range])
                .trimmingCharacters(in: .punctuationCharacters)
                .lowercased()
            if word.count > 3 { nouns.insert(word) }
            return true
        }
        return nouns.intersection(content).subtracting(returnStopwords)
        #else
        return content.filter { $0.count > 3 }.subtracting(returnStopwords)
        #endif
    }

    private static let returnStopwords: Set<String> = [
        "again", "back", "because", "before", "could", "still", "then", "there",
        "this", "that", "today", "tonight", "went", "gone", "came", "come",
        "made", "make", "kept", "keep", "just", "like", "much", "very", "when",
        "with", "while", "after", "about", "into", "onto", "over", "under",
        "would", "should", "might", "were", "wasn", "didn", "doesn", "have",
        "having", "thing", "things", "something", "anything", "nothing",
        "morning", "evening", "night", "week", "weeks", "days", "hours"
    ]


    /// Pairings worth a sentence.
    ///
    /// Capped hard. A page that draws a line between every pair of facts is not
    /// a braid, it is a conspiracy board, and the reader will feel the Book
    /// straining.
    static func relations(
        among selected: [SceneEvidence],
        leaveOpen: Set<String> = [],
        limit: Int = 3
    ) -> [SceneRelation] {
        // Anything the reader put their hand on may be drawn to anything else
        // they put their hand on.
        //
        // This read `isAboutTheReadersLife`, so a night of kept things could
        // never draw a line at all - a quotation and a weather reading that
        // both said "rain" sat in separate paragraphs saying nothing to each
        // other, which is precisely the night the reader most needs the Book to
        // notice something. Kept fiction stays out: the Academy's own business
        // reaches the page through `crossing`, which is built to join exactly
        // one thing to the day and not to wire the world into everything.
        // Protected material is witnessed under its own realm and never drawn
        // to anything: a line is the Book making imaginative fuel of a pair,
        // and hard material the reader has not cleared is the one thing it may
        // not do that with. Cleared hard days still keep their lines.
        let lived = selected.filter { $0.isTheReadersOwnKeeping && !$0.isUnclearedShadow }
        guard lived.count >= 2 else { return [] }

        var specific: [SceneRelation] = []
        var used = Set<String>()

        for (index, left) in lived.enumerated() {
            for right in lived.dropFirst(index + 1) {
                guard !used.contains(left.id), !used.contains(right.id) else { continue }
                let pair = [left.id, right.id]

                if let noun = sharedThing(left.text, right.text) {
                    specific.append(SceneRelation(
                            kind: .sharedThing, evidenceIDs: pair, pivot: noun,
                            holdsOpen: !leaveOpen.isDisjoint(with: pair)))
                    used.insert(left.id)
                    used.insert(right.id)
                    continue
                }
                if let name = sharedPerson(left.text, right.text) {
                    specific.append(SceneRelation(
                            kind: .sharedPerson, evidenceIDs: pair, pivot: name,
                            holdsOpen: !leaveOpen.isDisjoint(with: pair)))
                    used.insert(left.id)
                    used.insert(right.id)
                    continue
                }
            }
        }

        var found = Array(specific.prefix(limit))

        // At most one span of the day, and only ever between the day's first and
        // last thing.
        //
        // This nearly shipped as a filler engine. Any two entries six hours apart
        // qualify, so on the bench it fired for twelve of fifteen pairings and
        // brought a word allowance with it - a machine for making pages longer by
        // observing that mornings precede evenings. Held to the ends of the day
        // it says something a reader can feel, and only once.
        if found.count < limit,
           let first = lived.min(by: { $0.occurredAt < $1.occurredAt }),
           let last = lived.max(by: { $0.occurredAt < $1.occurredAt }),
           first.id != last.id,
           abs(last.occurredAt.timeIntervalSince(first.occurredAt)) / 3_600 >= 6,
           // If either end is already drawn into a more specific line, the span
           // adds nothing but a second sentence about the same entry.
           !used.contains(first.id), !used.contains(last.id) {
            found.append(
                SceneRelation(
                    kind: .acrossTheDay, evidenceIDs: [first.id, last.id], pivot: nil,
                    holdsOpen: !leaveOpen.isDisjoint(with: [first.id, last.id])))
        }
        return found
    }

    /// The same thing in two entries, allowing for one plum and several plums.
    ///
    /// An exact match found one echo in twenty-five bench nights, and a reader
    /// who buys plums in the morning and cooks the plums down at night is not
    /// obliged to use the same number both times.
    /// Pick tonight's one crossing.
    ///
    /// Preference goes to a pair that happens to share a word, because that
    /// crossing writes itself and the reader can check it. Failing that, the
    /// night's anchor meets the fiction: the join is adjacency, and adjacency
    /// needs no excuse.
    static func crossing(among selected: [SceneEvidence], anchor: String?) -> SceneCrossing? {
        let fiction = selected.filter { $0.kind == .keptFiction }
        // The reader's side of the page, which is wider than their own
        // sentences: a quotation they kept is in their world and not the
        // Academy's, and that is the only distinction the crossing draws.
        // Read as `isAboutTheReadersLife`, a night of kept things and one
        // Academy scene had nothing to cross.
        // Protected material may not be crossed with the Academy's business
        // for the same reason it may not be drawn to anything else.
        let lived = selected.filter { $0.isTheReadersOwnKeeping && !$0.isUnclearedShadow }
        guard let firstFiction = fiction.first, !lived.isEmpty else { return nil }

        for entry in fiction {
            for life in lived {
                if let word = sharedThing(life.text, entry.text) {
                    return SceneCrossing(livedID: life.id, fictionID: entry.id, pivot: word)
                }
            }
        }
        let livedSide = anchor.flatMap { id in lived.first { $0.id == id } } ?? lived[0]
        return SceneCrossing(livedID: livedSide.id, fictionID: firstFiction.id, pivot: nil)
    }

    private static func sharedThing(_ left: String, _ right: String) -> String? {
        let rightKeys = Set(distinctiveWords(in: right).map(singular))
        return distinctiveWords(in: left)
            .filter { rightKeys.contains(singular($0)) }
            .sorted()
            .first
    }

    private static func singular(_ word: String) -> String {
        guard word.count >= 5 else { return word }
        if word.hasSuffix("sses") || word.hasSuffix("xes") || word.hasSuffix("ches")
            || word.hasSuffix("shes") {
            return String(word.dropLast(2))
        }
        if word.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
        if word.hasSuffix("s"), !word.hasSuffix("ss"), !word.hasSuffix("us") {
            return String(word.dropLast())
        }
        return word
    }

    private static func sharedPerson(_ left: String, _ right: String) -> String? {
        #if canImport(NaturalLanguage)
        func names(_ text: String) -> Set<String> {
            let tagger = NLTagger(tagSchemes: [.nameType])
            tagger.string = text
            var found = Set<String>()
            tagger.enumerateTags(
                in: text.startIndex..<text.endIndex, unit: .word, scheme: .nameType,
                options: [.omitWhitespace, .omitPunctuation, .joinNames]
            ) { tag, range in
                if tag == .personalName { found.insert(String(text[range])) }
                return true
            }
            return found
        }
        return names(left).intersection(names(right)).sorted().first
        #else
        return nil
        #endif
    }

    /// Something the reader wrote a while ago, for a day they wrote nothing.
    ///
    /// A Book with nothing new to read rereads. This is the difference between a
    /// closed day that is only the Academy's weather and one that is the Book
    /// keeping somebody company - and because the old line joins the evidence
    /// properly, a claim about it is checked like any other rather than being
    /// quoted on trust.
    ///
    /// Far enough back that it is a memory rather than a continuation, and
    /// never hard material: a day nobody opened the Book is not the day to hand
    /// somebody their worst week back.
    static func remembered(
        from archive: [BookDay],
        context: BraidPromptBuilder.Context,
        before now: Date,
        calendar: Calendar
    ) -> SceneEvidence? {
        var candidates: [(SceneEvidence, Int)] = []
        for archived in archive {
            let days = calendar.dateComponents([.day], from: archived.date, to: now).day ?? 0
            guard days >= 14, days <= 120 else { continue }
            for page in BraidPromptBuilder.braidEligiblePages(in: archived) {
                for atom in atoms(in: page, context: context, now: archived.date)
                where atom.isAboutTheReadersLife
                    && !atom.isUnclearedShadow
                    && atom.text.split(whereSeparator: \.isWhitespace).count >= 6 {
                    candidates.append((atom, days))
                }
            }
        }
        guard !candidates.isEmpty else { return nil }
        // Deterministic, and stepped by the day so a run of closed days does not
        // reread the same sentence.
        let dayNumber = Int(now.timeIntervalSince1970 / 86_400)
        return candidates[((dayNumber % candidates.count) + candidates.count) % candidates.count].0
    }

    /// One atom per reader contribution, plus one for a kept fiction scene.
    ///
    /// The index is the position within the page's own contributions, which is
    /// derived deterministically from the page's content, so `page-market#0`
    /// means the same atom every time it is read.
    private static func atoms(
        in page: BookPage,
        context: BraidPromptBuilder.Context,
        now: Date
    ) -> [SceneEvidence] {
        let shelf = ReaderShelf.of(page)
        let uncleared = shelf == .shadow
            && context.readerStory.shadowPermission != .knowButNeverWrite
            && !context.readerStory.shadowMayTakeTaleForm(keptAt: page.createdAt, now: now)

        let isAuthoredScene = page.tags.contains("authored-story-scene")
        let isCoordinatedPaper = page.type == .theBleed
            && BleedPrintRecord.decode(page.metadata?[BleedPrintRecord.metadataKey]) != nil
        if !isAuthoredScene, !isCoordinatedPaper, BraidPromptBuilder.isLabyrinthReceipt(page) {
            // An answered letter can store the answer a second time inside
            // its visible body. Only the sender's words belong on this side.
            let correspondence = WonderBraid.correspondenceBody(page)
            // A reply alone is no evidence of what the sender said.
            guard correspondence?.isEmpty != true else { return [] }
            let body = correspondence ?? page.userInput
            let text = DeterministicBraidwright.strippedScaffolding(
                SceneEvidence.withoutHeadline(body.nonEmpty ?? page.promptText.nonEmpty ?? "")
            )
            guard !text.isEmpty else { return [] }
            // Same grain and same id rule as lived material, so an id can be
            // parsed by one rule wherever it came from, and a world claim is
            // checkable per sentence too.
            return sentences(in: text).enumerated().map { offset, sentence in
                SceneEvidence(
                    id: "\(page.id)#0.\(offset)",
                    pageID: page.id,
                    kind: .keptFiction,
                    text: sentence,
                    occurredAt: page.createdAt,
                    isUnclearedShadow: false
                )
            }
        }

        let written = page.readerContributions.enumerated().flatMap { index, contribution -> [SceneEvidence] in
            // The selected monthly outcome arrives once through its frozen
            // receipt. Preserve real contributions made on that same Page.
            if isAuthoredScene && contribution.kind == .fictionChoice { return [] }
            let kind: SceneEvidence.Kind
            switch contribution.kind {
            case .sentence: kind = .writtenLine
            case .fictionChoice: kind = .fictionChoice
            case .photograph: kind = .photograph
            case .audioRecording: kind = .voiceRecording
            }
            let raw = contribution.text?.trimmingCharacters(in: .whitespacesAndNewlines)
                ?? mediaText(for: contribution, in: page)
            // Composed page bodies carry field separators, turn markers and
            // upstream mid-sentence clips. Handing those to a renderer as a
            // *locked fact* is worse than printing them: "--- They fronted you
            // the." would be a thing the reader is told they did.
            let text = raw.map(DeterministicBraidwright.strippedScaffolding)
            guard let text, !text.isEmpty else { return [] }
            // A contribution is not fine enough to check a claim against.
            // `readerContributions` appends a whole typed entry as one
            // `.sentence`, so "I did not call Sam. I watered the plants
            // instead." is a single contribution holding two facts - and a
            // rewrite that recombines them into "you called Sam about the
            // plants" would preserve every word of it while inventing the
            // evening. One atom per sentence is the grain a claim can be
            // audited at.
            return sentences(in: text).enumerated().map { offset, sentence in
                SceneEvidence(
                    id: "\(page.id)#\(index).\(offset)",
                    pageID: page.id,
                    kind: kind,
                    text: sentence,
                    occurredAt: page.createdAt,
                    isUnclearedShadow: uncleared
                )
            }
        }
        guard written.isEmpty else { return written }
        if isAuthoredScene || isCoordinatedPaper { return [] }

        // A Page kept in silence.
        //
        // Keeping is a choice and leaves a record, but this returned nothing at
        // all for it: a reader who saved a quotation and the morning's rain and
        // wrote no sentences had an evening the plan could not see, so the
        // braid reported a day that happened without them. The keeping is the
        // receipt even when the words belong to somebody else.
        //
        // Two atoms at most. A kept letter runs to paragraphs, and a Page
        // nobody wrote on should not out-evidence one they did.
        let kept = DeterministicBraidwright.strippedScaffolding(
            BraidPromptBuilder.storyScoreText(for: page)
        )
        guard !kept.isEmpty else { return [] }
        return sentences(in: kept).prefix(2).enumerated().map { offset, sentence in
            SceneEvidence(
                id: "\(page.id)#kept.\(offset)",
                pageID: page.id,
                kind: .keptThing,
                text: sentence,
                occurredAt: page.createdAt,
                isUnclearedShadow: uncleared
            )
        }
    }

    /// Deterministic sentence split. Keeps the terminator, because losing a
    /// question mark loses whether the reader was asking.
    private static func sentences(in text: String) -> [String] {
        var result: [String] = []
        // A dot inside a time or number is not a sentence boundary. Keep
        // closing quotation/Markdown marks with the sentence they belong to.
        let boundaries = try! NSRegularExpression(pattern: #"[.!?]+["”’')\]\*]*(?=\s|$)"#)
        var start = text.startIndex
        for match in boundaries.matches(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)) {
            guard let range = Range(match.range, in: text) else { continue }
            let trimmed = text[start..<range.upperBound].trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count > 1 { result.append(trimmed) }
            start = range.upperBound
        }
        let tail = text[start...].trimmingCharacters(in: .whitespacesAndNewlines)
        if tail.count > 1 { result.append(tail) }
        return result.isEmpty ? [text] : result
    }

    /// A photograph's caption or a recording's transcript is the reader's own
    /// words about it, and is the whole of what some evenings contain.
    private static func mediaText(
        for contribution: BookPage.ReaderContribution,
        in page: BookPage
    ) -> String? {
        guard let assetID = contribution.mediaAssetID,
              let asset = page.mediaAssets.first(where: { $0.id == assetID }) else {
            return BraidPromptBuilder.mediaEvidence(for: page)
        }
        return asset.metadata[BookPageMediaAsset.voiceTranscriptMetadataKey]?
            .trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? asset.caption.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
    }

    /// The anchor is an atom, not a noun.
    ///
    /// The old engine's anchor was a *word* pulled out of a sentence, which is
    /// how a calorie log anchored a night on "the beers" and a photograph of a
    /// heron produced "the standing". An atom cannot be a participle.
    private static func anchorEvidenceID(
        from selected: [SceneEvidence],
        score: BraidPromptBuilder.NightlyStoryScore?,
        pages: [String: BookPage]
    ) -> String? {
        // A One-Sentence Souvenir is the reader stopping to choose one true
        // line out of a whole day. If they chose one, it owns the page.
        // Hard material the reader has not cleared can never be what the page
        // is *about*: anchoring is a dramatic job, and the shadow laws say the
        // Book may witness such a thing and may not make a tale of it.
        let eligible = selected.filter { !$0.isUnclearedShadow }
        if let souvenir = eligible.first(where: {
            pages[$0.pageID]?.type == .souvenir && $0.kind == .writtenLine
        }) {
            return souvenir.id
        }
        if let leadPageID = score?.livedBeats.first?.pageID,
           let lead = eligible.first(where: { $0.pageID == leadPageID }) {
            return lead.id
        }
        return eligible.first(where: \.isAboutTheReadersLife)?.id ?? eligible.first?.id
    }

    /// Most atoms are witnesses. A night where everything is dramatic is a
    /// night that is lying about itself.
    private static func placements(
        for selected: [SceneEvidence],
        anchorID: String?,
        reading: BraidPromptBuilder.TaleReading
    ) -> [ScenePlacement] {
        selected.map { atom in
            if atom.id == anchorID { return ScenePlacement(evidenceID: atom.id, job: .anchor) }
            // Kept fiction is what enters from the Book's world; that is its
            // job by construction rather than by guesswork.
            if atom.kind == .keptFiction {
                return ScenePlacement(evidenceID: atom.id, job: .disturbance)
            }
            // Hard material is never given a dramatic role. It is witnessed.
            if atom.isUnclearedShadow {
                return ScenePlacement(evidenceID: atom.id, job: .witness)
            }
            return ScenePlacement(evidenceID: atom.id, job: .witness)
        }
    }

    /// What the page may do with its material tonight.
    ///
    /// Read off the motion the night already carries rather than invented, and
    /// deliberately conservative: `none` is a legitimate and common answer.
    private static func transformation(
        for reading: BraidPromptBuilder.TaleReading,
        score: BraidPromptBuilder.NightlyStoryScore?
    ) -> SceneTransformation {
        if score?.arc?.movement == .returned { return .ret }
        switch reading.motion {
        case .returnOfSomething, .recurrence: return .ret
        case .repair: return .recognition
        case .refusal: return .refusal
        case .bargain, .crossing: return .complication
        case .encounter: return .juxtaposition
        // A vigil watches. Watching is not a transformation, and pretending
        // otherwise is how a quiet night gets a plot it did not have.
        case .vigil: return .none
        }
    }
}

// MARK: - What a renderer must hand back

/// One sentence, and the claim it is making.
///
/// A wall of prose cannot be checked. Free-form drafts entered selection as
/// plain text, filtered only for register failures, and not one of the audit's
/// nineteen issues asked what a draft had *added* - so a page keeping "plums",
/// "landlord" and "lido" could invent an afternoon and win the night. A
/// renderer that wants that freedom has to say what each sentence is claiming
/// and where the claim comes from.
struct BraidClaim: Equatable {
    enum Realm: String, Equatable, CaseIterable {
        /// A claim about the reader's life. The strictest law.
        case lived
        /// The Book's own reaction. May invent, within the plan's licence, and
        /// may never assert something happened to the reader.
        case book
        /// The fictional world's own business. May develop supplied continuity
        /// and may never become reader biography.
        case world
        /// Something the reader kept without writing on it, named as what it
        /// is. Neither their sentence nor the Academy's business, so it had no
        /// honest realm before: filing a kept quotation under `lived` hands
        /// somebody another author's line as their own, and filing it under
        /// `world` paragraphs Rumi in with the birds in the Academy roof.
        case kept
        /// The ritual closing line. Locked.
        case colophon
    }

    var realm: Realm
    /// Evidence ids this sentence claims to rest on. Exactly one for `lived`.
    var sourceIDs: [String]
    var text: String
}

/// Why a draft was refused. A rejected draft costs no truth: its receipts stay
/// loose for another Gemma telling, so every one of these fails closed.
enum BraidDraftRejection: String, Error, Equatable, CaseIterable {
    case emptyDraft
    /// A sentence with no marker at all. The draft is refused rather than the
    /// sentence being guessed at - an unmarked line whose vocabulary happens to
    /// overlap a receipt would otherwise pass as lived.
    case missingMarker
    case malformedMarker
    case unknownEvidenceID
    /// A lived claim on fiction, or a world claim on the reader's life.
    case wrongRealm
    /// Two sentences claiming the same atom, which is how one fact becomes two
    /// events.
    case duplicateClaim
    /// A lived sentence saying something its atom does not say.
    case inventedContent
    /// A lived sentence that changed whether the thing happened.
    case changedPolarity
    /// A Book or world sentence asserting the reader did something.
    case claimedTheReadersLife
    /// The model returned safe receipts but no Book or world narration. This is
    /// not a taste verdict: without one imaginative sentence the result is a
    /// ledger excerpt, not a braid.
    case missingNarrative
    case missingColophon
    /// The draft was individually truthful but skipped a receipt the plan had
    /// selected. A list of optional ingredients is not a skeleton.
    case missingRequiredEvidence
    /// The draft kept the reader's material and dropped the world's business,
    /// leaving the very report-with-no-narrative failure the scene plan exists
    /// to prevent.
    case missingWorldBeat
    /// A WORLD marker named a real id but the sentence carried none of that
    /// beat's concrete material. Provenance labels are not coverage by
    /// themselves.
    case ungroundedWorldClaim
    /// A Book sentence ruled on what the reader's life means.
    case declaredMeaning
}

extension BraidDraftRejection {
    var repairInstruction: String {
        switch self {
        case .emptyDraft:
            return "Return a complete marked page."
        case .missingMarker, .malformedMarker:
            return "Put a valid LIVED, KEPT, BOOK, WORLD, or COLOPHON marker at the start of every sentence."
        case .unknownEvidenceID:
            return "Use only the exact ids printed in the scene plan."
        case .wrongRealm:
            return "Keep reader facts under LIVED, silent keeps under KEPT, and fictional business under WORLD."
        case .duplicateClaim:
            return "State each reader fact once; do not turn one fact into two events."
        case .inventedContent, .changedPolarity:
            return "Restore the locked reader fact without adding participants, actions, feelings, or changing whether it happened."
        case .claimedTheReadersLife:
            return "Only a LIVED line may say what the reader did. Remove reader biography from BOOK and WORLD lines."
        case .missingNarrative:
            return "Write at least one complete BOOK or WORLD narrative sentence. A receipt list is not a braid."
        case .missingColophon:
            return "End with one COLOPHON sentence beginning I kept the page:."
        case .missingRequiredEvidence:
            return "Give every selected FACT its own correctly marked claim. None of the skeleton's receipts is optional."
        case .missingWorldBeat:
            return "Develop every required WORLD ID inside the narrative. Do not leave the world's business out."
        case .ungroundedWorldClaim:
            return "Put at least two concrete words from each cited world's ledger fact, business, or trace into its WORLD sentence."
        case .declaredMeaning:
            return "Name the connection without explaining what the reader's life means."
        }
    }
}

/// The tiny mechanical boundary between Gemma's output and the reader.
///
/// The local model used to write a provenance marker before every sentence.
/// On Rabbit it began treating the marker manual as the story: first aliases,
/// then copied instructions, then the literal word `space` wherever the prompt
/// had asked for "one space." Provenance already exists in the scene plan and
/// in the source-Page tags. It does not belong in the act of writing.
///
/// This cleaner therefore makes no literary decisions. It preserves ordinary
/// prose and paragraph breaks, while removing only known transport debris from
/// the retired marked format so an in-flight/older generation cannot expose it.
/// Rabbit's Gemma sometimes tells the reader's day as the Book's own: "I
/// found the missing library card", "I rang my brother back for once". Saying
/// whose day it is in the brief's label helped, but about 7 in 100 tellings
/// still took one of the reader's actions (2026-09-24, Mac lab rendering the
/// phone's template).
///
/// The repair is deliberately narrow. A sentence is touched only when it gives
/// the Book ("I", optionally with an -ly adverb) a verb the reader-day material
/// gives the reader, and the words after that verb name the same thing. Then
/// that clause, and only from the slip onwards, is handed back to "you" by the
/// converter that already faces the reader's own words toward them. A Book
/// that watches, remembers, or finds something funny is minding its own
/// business and is left alone.
enum BraidPointOfView {
    struct Action: Equatable {
        var verb: String
        var objectWords: Set<String>
    }

    /// Past-tense actions only. Interior verbs are the reader's to report and
    /// the audit's to police; "kept" belongs to the Book as much as the reader.
    private static let irregularActions: Set<String> = [
        "found", "put", "rang", "went", "made", "took", "saw", "ate", "wrote", "read",
        "left", "got", "bought", "brought", "sat", "stood", "ran", "told", "sent", "gave",
        "swam", "forgot", "met", "heard", "sang", "drank", "drove", "rode", "flew", "fell",
        "won", "lost", "paid", "sold", "spent", "threw", "woke", "wore", "built", "caught",
        "cut", "dug", "fed", "hid", "held", "hung", "hit", "led", "lit", "shut", "slept",
        "spoke", "stole", "swept", "tore", "began", "came", "did", "drew", "grew", "knit"
    ]
    private static let notActions: Set<String> = [
        "kept", "felt", "thought", "knew", "wanted", "needed", "seemed", "liked", "loved",
        "hated", "wished", "hoped", "remembered", "forgotten", "used", "supposed", "tired"
    ]
    private static let emptyObjectWords: Set<String> = [
        "your", "with", "that", "this", "from", "into", "about", "instead", "once", "back",
        "again", "today", "than", "them", "they", "have", "when", "then", "there", "their",
        "were", "just", "some", "what", "over", "after", "before", "still", "while"
    ]

    static func readerActions(in readerDay: [String]) -> [Action] {
        guard let pattern = try? NSRegularExpression(
            pattern: #"(?:\b[Yy]ou (?:[a-z]+ly )?|\band )([a-z]+)\b(?=([^.,;!?]*))"#
        ) else { return [] }
        var actions: [Action] = []
        for line in readerDay {
            let text = line as NSString
            for match in pattern.matches(in: line, range: NSRange(location: 0, length: text.length)) {
                let verb = text.substring(with: match.range(at: 1))
                guard !notActions.contains(verb),
                      verb.hasSuffix("ed") || irregularActions.contains(verb) else { continue }
                let rest = text.substring(with: match.range(at: 2)).lowercased()
                let objects = Set(
                    rest.split { !$0.isLetter }
                        .map(String.init)
                        .filter { $0.count >= 4 && !emptyObjectWords.contains($0) }
                )
                guard !objects.isEmpty else { continue }
                actions.append(Action(verb: verb, objectWords: objects))
            }
        }
        return actions
    }

    static func returningTheReadersActions(
        in prose: String,
        readerDay: [String]
    ) -> (text: String, repaired: Int) {
        let actions = readerActions(in: readerDay)
        guard !actions.isEmpty,
              let sentencePattern = try? NSRegularExpression(
                pattern: #"[^.!?\n]+(?:[.!?]+["”’)]*|$)"#
              ) else { return (prose, 0) }
        var repaired = 0
        let paragraphs = prose.components(separatedBy: "\n\n").map { paragraph -> String in
            guard !BraidColophon.starts(paragraph) else { return paragraph }
            var result = paragraph
            let ns = paragraph as NSString
            let sentences = sentencePattern.matches(
                in: paragraph, range: NSRange(location: 0, length: ns.length)
            )
            for match in sentences.reversed() {
                let sentence = ns.substring(with: match.range)
                guard let fixed = returned(sentence, actions: actions),
                      let range = Range(match.range, in: result) else { continue }
                result.replaceSubrange(range, with: fixed)
                repaired += 1
            }
            return result
        }
        return (paragraphs.joined(separator: "\n\n"), repaired)
    }

    /// The next "I" that is the Book speaking again, skipping any inside
    /// quotation marks, where someone else is talking.
    private static func nextBookSubject(in sentence: String, after start: String.Index) -> String.Index? {
        var searchStart = start
        while let found = sentence[searchStart...].range(
            of: #"\bI(?:'m|’m|'ve|’ve|'d|’d|'ll|’ll)?\b"#,
            options: .regularExpression
        ) {
            let before = sentence[start..<found.lowerBound]
            let straight = before.filter { $0 == "\"" }.count
            let opened = before.filter { $0 == "“" }.count
            let closed = before.filter { $0 == "”" }.count
            if straight % 2 == 0 && opened == closed { return found.lowerBound }
            searchStart = found.upperBound
        }
        return nil
    }

    private static func returned(_ sentence: String, actions: [Action]) -> String? {
        for action in actions {
            guard let slip = sentence.range(
                of: #"\bI (?:[a-z]+ly )?"# + action.verb + #"\b"#,
                options: .regularExpression
            ) else { continue }
            let after = sentence[slip.upperBound...].lowercased()
            let namesTheSameThing = action.objectWords.contains { word in
                after.range(of: #"\b"# + word, options: .regularExpression) != nil
            }
            guard namesTheSameThing else { continue }
            // The clause ends where the Book speaks for itself again. "I found
            // the card, and I felt pleased": the finding was the reader's, the
            // pleasure is the Book's, and moving it would invent a feeling.
            let clauseEnd = nextBookSubject(in: sentence, after: slip.upperBound) ?? sentence.endIndex
            var clause = BraidSceneWriter.secondPerson(String(sentence[slip.lowerBound..<clauseEnd]))
            let opening = sentence[..<slip.lowerBound]
            if opening.contains(where: { !$0.isWhitespace }), let first = clause.first {
                clause = first.lowercased() + clause.dropFirst()
            }
            return String(opening) + clause + sentence[clauseEnd...]
        }
        return nil
    }
}

/// Words the 2B model reaches for on almost every night, taken off its tongue
/// while it writes the braid.
///
/// Asked nicely, the model copies whatever it is shown, so these are never
/// named in the brief: the generator masks their tokens instead. On the Mac
/// mirror of the phone, 84 of 100 tellings carried at least one ("dust
/// motes", "shimmer", "dancing", "trapped" stars, "iridescent"); masked, 36
/// of 100, and those were nearly all "a strange". Nothing else moved:
/// closings, point of view and word band held (2026-09-27).
enum BraidWornImages {
    /// Masked wherever the model would start them. Only a word that is a
    /// single token can be masked this way; the generator skips any other.
    static let words = [
        " shimmer", " shimmering", " iridescent", " ethereal", " glimmer", " tapestry",
        " mote", " dance", " dances", " dancing", " danced", " trapped", " hazy", " strangely",
        // The brief's own machinery, and an essayist's verbs.
        " vignette", " subplot", " observed", " remarkable",
        // The words the Mac lab found in nearly every telling (2026-10-02):
        // "strange" in 35 of 50, "tiny" in 31, "watched" in 49. Masked, the model
        // reaches for a plainer verb or leaves the sentence alone.
        " strange", " tiny", " watched", " noticed",
        // bj: the hinge is the model's favourite metaphor and he can't stand it.
        " hinge", " hinges", " hinged",
        // Filler and clichés only. The Book's voice is a child's, so its delight,
        // its opinions and its "weird" and "little" are left alone: the lab showed
        // these words are not the problem, repetition and padding are. Any word
        // the brief carries is still spared.
        " silver", " silvery", " felt", " thick", " just", " quite", " suddenly", " seemed", " somehow", " really", " very"
    ]

    /// Masked only straight after the word before it: "dust" is a fine word,
    /// and "motes" is two tokens whose first one starts other words.
    static let pairs: [(after: String, word: String)] = [
        (" dust", " motes"),
        (" Dust", " motes")
    ]

    /// What to mask for one brief. A worn word the brief itself carries is
    /// spared, because it came from the reader's day or the world's, and a
    /// reader who went dancing has to be allowed to have gone dancing.
    static func masked(sparing brief: String) -> (words: [String], pairs: [(after: String, word: String)]) {
        let lower = brief.lowercased()
        func carried(_ word: String) -> Bool {
            let bare = NSRegularExpression.escapedPattern(for: word.trimmingCharacters(in: .whitespaces).lowercased())
            return lower.range(of: "\\b\(bare)\\b", options: .regularExpression) != nil
        }
        return (words.filter { !carried($0) }, pairs.filter { !carried($0.word) })
    }
}

enum BraidNarrativeOutput {
    private static let paragraphControl = "PARAGRAPH"

    static func cleaned(_ raw: String) -> String {
        var display: [String] = []
        var sawLegacyMarker = false
        var sawLegacyNarrativeVoice = false

        for rawLine in colophonOnItsOwnLine(withoutReasoningChannel(raw))
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: .newlines) {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else {
                appendParagraphBreak(to: &display)
                continue
            }

            if line.uppercased() == paragraphControl {
                appendParagraphBreak(to: &display)
                continue
            }
            guard !isScaffoldLine(line) else { continue }

            if let legacy = legacyNarration(from: line) {
                sawLegacyMarker = true
                sawLegacyNarrativeVoice = sawLegacyNarrativeVoice || legacy.hasNarrativeVoice
                guard let narration = legacy.text else { continue }
                line = narration
            }

            // Gemma copied "one space" as the word `space` after each retired
            // marker. Exact lowercase at the start of a generated line is the
            // observed transport scar; ordinary uses of "space" remain prose.
            if line == "space" { continue }
            if line.hasPrefix("space ") {
                line = String(line.dropFirst("space ".count))
                    .trimmingCharacters(in: .whitespaces)
            }

            guard !line.isEmpty,
                  !isCompactAliasList(line),
                  !isPromptInstructionLeak(line),
                  !isIncompleteColophon(line),
                  !isEchoedColophon(line) else { continue }
            display.append(line)
        }

        // Preserve the old preview safety for a partially streamed marked
        // draft: one literal receipt was never presented as though it were the
        // telling. Plain-prose generations have no markers and stream at once.
        if sawLegacyMarker && !sawLegacyNarrativeVoice { return "" }

        var arranged = display
        let proseLines = display.filter { !$0.isEmpty }
        if !display.contains(""), proseLines.count >= 4 {
            let paragraphCount = proseLines.count >= 7 ? 3 : 2
            let baseSize = proseLines.count / paragraphCount
            let largerParagraphs = proseLines.count % paragraphCount
            arranged = []
            var cursor = 0
            for paragraph in 0..<paragraphCount {
                let size = baseSize + (paragraph < largerParagraphs ? 1 : 0)
                arranged.append(contentsOf: proseLines[cursor..<(cursor + size)])
                cursor += size
                if paragraph < paragraphCount - 1 { arranged.append("") }
            }
        }

        return settledColophon(
            arranged.joined(separator: "\n")
                .replacingOccurrences(of: "\n\n\n", with: "\n\n")
        )
    }

    /// The telling a reader may keep, from everything Gemma returned.
    ///
    /// A generation stopped by the output ceiling ends mid-sentence, and half
    /// a sentence on paper is worse than a shorter page, so it is cut back to
    /// the last sentence that finished. Every braid then closes on the ritual
    /// line: when Gemma's own colophon never landed, the plan's keeper line
    /// stands in, because a page that simply stops reads as a page that broke.
    static func finished(
        _ raw: String,
        reachedCeiling: Bool,
        keeperColophon: String
    ) -> String {
        let prose = cleaned(reachedCeiling ? throughLastFinishedSentence(raw) : raw)
        guard !prose.isEmpty else { return "" }
        guard !hasLandedColophon(prose) else { return prose }
        return prose + "\n\n" + keeperColophon
    }

    static func hasLandedColophon(_ text: String) -> Bool {
        guard let stem = BraidColophon.stems
            .compactMap({ text.range(of: $0, options: [.backwards, .caseInsensitive]) })
            .max(by: { $0.lowerBound < $1.lowerBound }) else {
            return false
        }
        return text[stem.upperBound...].contains(where: \.isLetter)
    }

    /// Everything up to the last sentence that finished; empty when none did.
    static func throughLastFinishedSentence(_ text: String) -> String {
        let closers: Set<Character> = ["\"", "'", "”", "’", ")", "]"]
        var end = text.endIndex
        while end > text.startIndex {
            let previous = text.index(before: end)
            if ".!?…".contains(text[previous]) {
                var cut = end
                while cut < text.endIndex, closers.contains(text[cut]) {
                    cut = text.index(after: cut)
                }
                return String(text[..<cut])
            }
            end = previous
        }
        return ""
    }

    private static let colophonStem = BraidColophon.stem

    /// Gemma 4 thinks aloud in a `<|channel>thought … <channel|>` block when its
    /// chat template is asked to. The phone never asks (Rabbit, 2026-09-24:
    /// every telling began straight in the story), but a template or library
    /// update that switched it on would stream the model's planning onto the
    /// page. Only what follows the channel's close is the telling, and an
    /// unclosed channel means the story never started.
    static func withoutReasoningChannel(_ raw: String) -> String {
        if let close = raw.range(of: "<channel|>", options: .backwards) {
            return String(raw[close.upperBound...])
        }
        if let open = raw.range(of: "<|channel>") {
            return String(raw[..<open.lowerBound])
        }
        return raw
    }

    /// The ritual line, gathered onto a line of its own before anything is
    /// filtered. Gemma sometimes quotes the stem the way the commission does,
    /// puts what the Book kept on the line after it, or runs the colophon on
    /// from the last sentence; and once (1 in 50) it wrote "I found the page:".
    /// On its own line a bad landing costs only the colophon, which the keeper
    /// line replaces, instead of taking the paragraph it was glued to.
    private static func colophonOnItsOwnLine(_ raw: String) -> String {
        var text = BraidColophon.modernized(raw).replacingOccurrences(
            of: #"["“]I kept the page:["”]"#,
            with: colophonStem,
            options: .regularExpression
        )
        if !text.contains(colophonStem) {
            text = text.replacingOccurrences(
                of: #"(^|[.!?]["”’]?\s+)I (?:found|kept|keep) the page:"#,
                with: "$1" + colophonStem,
                options: .regularExpression
            )
        }
        return text
            .replacingOccurrences(
                of: #"I kept the page:[ \t]*(?:\r?\n[ \t]*)+(?=[^\s])"#,
                with: colophonStem + " ",
                options: .regularExpression
            )
            .replacingOccurrences(
                of: #"(?<!COLOPHON)(?<=[.!?…"”’])[ \t]+I kept the page:"#,
                with: "\n" + colophonStem,
                options: .regularExpression
            )
    }

    /// "I kept the page: then tells what one object from tonight did."
    /// The commission's own words after the colon, copied (2 in 50).
    static func isEchoedColophon(_ line: String) -> Bool {
        guard BraidColophon.starts(line), let landing = BraidColophon.landing(of: line)?.lowercased() else { return false }
        return landing.hasPrefix("then ") || landing.hasPrefix("[")
    }

    /// Asked for a sentence *beginning* "The Book kept the page:", Rabbit's
    /// Gemma writes exactly those words and stops: 13 of 13 device-faithful
    /// tellings ended "…a silent, continuous vigil. The Book kept the page:"
    /// (2026-09-24). The line-by-line clean only caught the stem on a line of
    /// its own, so the dangling colon reached the Page and its share card. A
    /// stem with nothing after it is not an ending and leaves; a colophon that
    /// landed gets its own paragraph, where the Book's closings live.
    private static func settledColophon(_ text: String) -> String {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let bare = text.range(
            of: #"(?:^|(?<=[.!?…"”’]))\s*["“”']?(?:I|The Book) kept the page[:.]?["“”']?$"#,
            options: [.regularExpression, .caseInsensitive]
        ) {
            text.removeSubrange(bare)
        }
        if let stem = text.range(of: colophonStem, options: .backwards),
           stem.lowerBound > text.startIndex {
            let lineStart = text[..<stem.lowerBound].lastIndex(of: "\n")
                .map { text.index(after: $0) } ?? text.startIndex
            let sameLine = text[lineStart..<stem.lowerBound]
            let breakBefore = text[..<lineStart].hasSuffix("\n\n")
            if !sameLine.allSatisfy(\.isWhitespace) || !breakBefore {
                let prose = text[..<stem.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
                if !prose.isEmpty {
                    text = prose + "\n\n" + text[stem.lowerBound...]
                }
            }
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func appendParagraphBreak(to display: inout [String]) {
        guard !display.isEmpty, display.last != "" else { return }
        display.append("")
    }

    private static func legacyNarration(
        from line: String
    ) -> (text: String?, hasNarrativeVoice: Bool)? {
        let marker: String
        let narration: String
        if let split = line.firstIndex(of: " ") {
            marker = String(line[..<split]).uppercased()
            narration = String(line[line.index(after: split)...])
                .trimmingCharacters(in: .whitespaces)
        } else {
            marker = line.uppercased()
            narration = ""
        }
        let recognized = marker == "COLOPHON"
            || marker.hasPrefix("LIVED:")
            || marker.hasPrefix("KEPT:")
            || marker.hasPrefix("BOOK:")
            || marker.hasPrefix("WORLD:")
        guard recognized else { return nil }
        guard !narration.isEmpty else { return (nil, false) }
        if marker != "COLOPHON", marker.hasSuffix(":") { return (nil, false) }
        let hasNarrativeVoice = marker.hasPrefix("BOOK:") || marker.hasPrefix("WORLD:")
        return (narration, hasNarrativeVoice)
    }

    private static func isScaffoldLine(_ line: String) -> Bool {
        let upper = line.uppercased()
        let exact = [
            "BEGIN.", "MATERIAL:", "HIDDEN LABELS:", "TONIGHT'S SCENE PLAN"
        ]
        if exact.contains(upper) { return true }
        let prefixes = [
            "FACT ", "STORY FORM:", "LENGTH:", "WORLD USE:",
            "REAL REPORT LABELS:", "KEPT LABELS:", "BOOK MAGIC LABELS:",
            "WORLD LABELS:", "ENDING LABEL:", "FINISHING RULE:"
        ]
        return prefixes.contains(where: upper.hasPrefix)
    }

    static func isCompactAliasList(_ text: String) -> Bool {
        let pieces = text
            .lowercased()
            .split { $0 == "," || $0.isWhitespace }
            .map(String.init)
        guard !pieces.isEmpty else { return false }
        return pieces.allSatisfy { piece in
            guard piece.first == "f", piece.count > 1 else { return false }
            return piece.dropFirst().allSatisfy(\.isNumber)
        }
    }

    static func isPromptInstructionLeak(_ text: String) -> Bool {
        let lower = text.lowercased()
        let leakedPhrases = [
            "a reaction tied to one fact",
            "may not say the reader did anything",
            "exactly one fact id",
            "carry concrete material from that beat",
            "begin every line with its marker",
            "there is no space inside a marker",
            "this format is provenance",
            "one closing line, beginning",
            "use these as ingredients, not as an outline or a list",
            "let sentences lead into each other instead of repeating each item",
            "return only the finished body, with no title",
            "write tonight's page as one continuous story vignette in flowing prose",
            "write tonight's page as one continuous story in plain prose",
            "something odd in my world tonight",
            "it must happen in the story):",
            "from that odd thing happen in the story",
            "talk like a kid talks",
            "contractions everywhere",
            "entirely in the past tense",
            "retell material written in any other tense in the past",
            "shared-world event that must happen inside the vignette",
            "before the first paragraph ends, make at least one concrete detail",
            "part of the narration itself",
            "do not invent actions or feelings for the reader",
            "one comment per fact",
            "story shape:",
            "reader-day material",
            "the reader did these, not me",
            "write them with \"you\"",
            "return only the finished story",
            "a child would use",
            "its last sentence begins",
            "what one object from tonight did"
        ]
        return leakedPhrases.contains(where: lower.contains)
    }

    static func isIncompleteColophon(_ text: String) -> Bool {
        BraidColophon.landing(of: text)?.isEmpty ?? false
    }

    static func isMalformedColophon(_ text: String) -> Bool {
        BraidColophon.landing(of: text)?.isEmpty ?? true
    }
}

/// Parses and verifies the retired marked draft format.
///
/// Kept for the deterministic diagnostic renderer, old Pages, and focused
/// truth-boundary tests. The live Gemma path writes plain prose through
/// `BraidNarrativeOutput`; this format is no longer part of its commission.
///
///     LIVED:bakery#0.0 You walked past the bakery that shut last winter.
///     BOOK:bakery The crow left one instruction beside it.
///     WORLD:academy-toll-strike The eastern stair refused every toll tonight.
///     COLOPHON I kept the page: the bakery kept the price.
enum BraidDraftVerifier {
    private static let paragraphControl = "PARAGRAPH"

    struct Verified: Equatable {
        var claims: [BraidClaim]
        /// The draft with markers removed, which is what a reader would see.
        var text: String
    }

    /// What a draft cost to make safe.
    struct Salvage: Equatable {
        var verified: Verified
        /// Sentences dropped, and why. A page that lost a line is still a page;
        /// this is what the log should count.
        var dropped: [BraidDraftRejection]
    }

    /// Reader-facing wet ink from either a plain or retired marked draft.
    ///
    /// Provenance markers belong to the verifier, not to the Page. Streaming
    /// used to show the raw draft, so the reader watched LIVED / KEPT / BOOK /
    /// WORLD bookkeeping arrive and, when Gemma echoed a heading from the
    /// commission, saw the scene-plan skeleton too. The cleaner now streams
    /// plain prose immediately and strips only known debris from an older turn.
    static func readerPreview(_ raw: String) -> String {
        BraidNarrativeOutput.cleaned(raw)
    }

    /// Keep the one telling Gemma gave us, after removing any sentence that
    /// cannot safely carry its claimed authority.
    ///
    /// Unlike the commissioned-scene gate below, this does not turn omitted
    /// receipts, a missing world beat, or a missing colophon into another model
    /// call. Those are completeness and craft findings. The hard boundary is
    /// that at least one marked, individually safe Book or world sentence survives.
    static func salvageBestEffort(
        _ raw: String,
        against plan: BraidScenePlan
    ) -> Result<Salvage, BraidDraftRejection> {
        switch parsedSalvage(raw, against: plan) {
        case .failure(let rejection):
            return .failure(rejection)
        case .success(let salvage):
            guard salvage.verified.claims.contains(where: {
                $0.realm == .book || $0.realm == .world
            }) else {
                return .failure(.missingNarrative)
            }
            return .success(salvage)
        }
    }

    /// Verify, dropping what cannot be trusted and keeping what can.
    ///
    /// Whole-draft rejection made sense while nothing downstream knew which
    /// sentence was a fact and which was invention. Marked claims mean we know,
    /// so one bad line should not cost a night: a simulated week lost three
    /// pages of seven to a missing marker, an invented feeling, and one invented
    /// participant, and in each case the rest of the draft was true.
    ///
    /// The whole draft still goes if what survives is not a page - no anchor
    /// left, or no closing line.
    static func salvage(
        _ raw: String,
        against plan: BraidScenePlan
    ) -> Result<Salvage, BraidDraftRejection> {
        switch parsedSalvage(raw, against: plan) {
        case .failure(let rejection):
            return .failure(rejection)
        case .success(let salvage):
            let claims = salvage.verified.claims
            guard claims.contains(where: { $0.realm == .colophon }) else {
                return .failure(.missingColophon)
            }
            // A page has to still be about something. If every claim resting on
            // the night's anchor was dropped, what is left is a mood piece with
            // the reader's evening cut out of it. The strict verifier keeps this
            // contract for diagnostics and tests; the one-telling runtime uses
            // `salvageBestEffort` and records the miss instead of regenerating.
            if let anchorID = plan.anchorEvidenceID,
               plan.evidence(for: anchorID) != nil,
               !claims.contains(where: { $0.sourceIDs.contains(anchorID) }) {
                return .failure(.inventedContent)
            }
            return .success(salvage)
        }
    }

    private static func parsedSalvage(
        _ raw: String,
        against plan: BraidScenePlan
    ) -> Result<Salvage, BraidDraftRejection> {
        let lines = raw.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.contains(where: { !$0.isEmpty }) else { return .failure(.emptyDraft) }

        var claims: [BraidClaim] = []
        var display: [String] = []
        var claimedAtoms = Set<String>()
        var dropped: [BraidDraftRejection] = []

        for line in lines {
            guard !line.isEmpty, line.uppercased() != paragraphControl else {
                appendParagraphBreak(to: &display)
                continue
            }
            guard let claim = claim(from: line, plan: plan) else {
                dropped.append(.missingMarker)
                continue
            }
            if let rejection = reject(claim, plan: plan, alreadyClaimed: &claimedAtoms) {
                dropped.append(rejection)
                continue
            }
            claims.append(claim)
            display.append(claim.text)
        }

        return .success(
            Salvage(
                verified: Verified(
                    claims: claims,
                    text: readerText(for: claims, preserving: display)
                ),
                dropped: dropped
            )
        )
    }

    /// The publication gate: sentence safety plus coverage of the scene the
    /// deterministic editor actually commissioned.
    ///
    /// `salvage` deliberately answers a smaller question — which individual
    /// claims are safe — because its unit tests probe one claim at a time. A
    /// braid needs the larger answer too. Otherwise Gemma may write one true
    /// sentence, omit the rest of the reader's keeps and the entire world beat,
    /// and still be declared verified.
    static func salvageForPublication(
        _ raw: String,
        against plan: BraidScenePlan
    ) -> Result<Salvage, BraidDraftRejection> {
        switch salvage(raw, against: plan) {
        case .failure(let rejection):
            return .failure(rejection)
        case .success(let salvage):
            let claims = salvage.verified.claims
            for placement in plan.placements {
                guard let evidence = plan.evidence(for: placement.evidenceID),
                      claims.contains(where: { claim in
                          guard claim.sourceIDs.contains(evidence.id) else { return false }
                          switch evidence.kind {
                          case .keptFiction:
                              return claim.realm == .world
                          case .keptThing:
                              return claim.realm == .kept
                                  || (!evidence.isUnclearedShadow && claim.realm == .book)
                          case .writtenLine, .fictionChoice, .photograph, .voiceRecording:
                              return claim.realm == .lived
                                  || (!evidence.isUnclearedShadow && claim.realm == .book)
                          }
                      }) else {
                    return .failure(.missingRequiredEvidence)
                }
            }

            if let rememberedID = plan.rememberedEvidenceID,
               !claims.contains(where: {
                   $0.realm == .lived && $0.sourceIDs.contains(rememberedID)
               }) {
                return .failure(.missingRequiredEvidence)
            }

            let requiredWorldIDs = plan.isQuietDay
                ? plan.quietDayBeats.map(\.id)
                : [plan.worldBeat?.id].compactMap { $0 }
            for id in requiredWorldIDs where !claims.contains(where: {
                $0.realm == .world && $0.sourceIDs.contains(id)
            }) {
                return .failure(.missingWorldBeat)
            }
            return .success(salvage)
        }
    }

    static func verify(
        _ raw: String,
        against plan: BraidScenePlan
    ) -> Result<Verified, BraidDraftRejection> {
        let lines = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.contains(where: { !$0.isEmpty }) else { return .failure(.emptyDraft) }

        var claims: [BraidClaim] = []
        var display: [String] = []
        var claimedAtoms = Set<String>()

        for line in lines {
            guard !line.isEmpty, line.uppercased() != paragraphControl else {
                appendParagraphBreak(to: &display)
                continue
            }
            guard let claim = claim(from: line, plan: plan) else {
                return .failure(.missingMarker)
            }
            if let rejection = reject(claim, plan: plan, alreadyClaimed: &claimedAtoms) {
                return .failure(rejection)
            }
            claims.append(claim)
            display.append(claim.text)
        }

        guard claims.contains(where: { $0.realm == .colophon }) else {
            return .failure(.missingColophon)
        }
        return .success(
            Verified(
                claims: claims,
                text: readerText(for: claims, preserving: display)
            )
        )
    }

    /// `PARAGRAPH` is a hidden compositor instruction, not prose. Small local
    /// models obey an explicit control line more reliably than an empty line,
    /// especially while streaming. If Gemma still returns a single block, the
    /// compositor gives a longer telling one quiet fold without changing a
    /// word or turning paragraph taste into a regeneration gate.
    private static func appendParagraphBreak(to display: inout [String]) {
        guard !display.isEmpty, display.last != "" else { return }
        display.append("")
    }

    private static func readerText(
        for claims: [BraidClaim],
        preserving display: [String]
    ) -> String {
        readerText(for: claims.map(\.text), preserving: display)
    }

    private static func readerText(
        for prose: [String],
        preserving display: [String]
    ) -> String {
        var arranged = display
        if !arranged.contains(""), prose.count >= 4 {
            let paragraphCount = prose.count >= 7 ? 3 : 2
            let baseSize = prose.count / paragraphCount
            let largerParagraphs = prose.count % paragraphCount
            var rebuilt: [String] = []
            var cursor = 0
            for paragraph in 0..<paragraphCount {
                let size = baseSize + (paragraph < largerParagraphs ? 1 : 0)
                rebuilt.append(contentsOf: prose[cursor..<(cursor + size)])
                cursor += size
                if paragraph < paragraphCount - 1 { rebuilt.append("") }
            }
            arranged = rebuilt
        }
        return arranged.joined(separator: "\n")
            .replacingOccurrences(of: "\n\n\n", with: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func claim(from line: String, plan: BraidScenePlan) -> BraidClaim? {
        guard let split = line.firstIndex(of: " ") else {
            // A marker with no sentence after it is still a marker; the colophon
            // is the only line allowed to be short, and it is not this short.
            return line == "COLOPHON" ? BraidClaim(realm: .colophon, sourceIDs: [], text: "") : nil
        }
        let marker = String(line[line.startIndex..<split])
        let text = String(line[line.index(after: split)...]).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }

        if marker == "COLOPHON" {
            return BraidClaim(realm: .colophon, sourceIDs: [], text: text)
        }
        let parts = marker.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2,
              let realm = BraidClaim.Realm(rawValue: parts[0].lowercased()),
              realm != .colophon else { return nil }
        let markerIDs = parts[1]
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        // `BOOK:OWN` makes an unsourced Book action explicit. The old empty-id
        // spelling, `BOOK: sentence`, was ambiguous enough that Gemma emitted
        // `BOOK: f2, f5` and the aliases became the sentence.
        let ids: [String]
        if realm == .book, markerIDs.count == 1, markerIDs[0].uppercased() == "OWN" {
            ids = []
        } else {
            guard !markerIDs.isEmpty else { return nil }
            ids = markerIDs.map { plan.canonicalClaimID(for: $0) }
        }
        return BraidClaim(realm: realm, sourceIDs: ids, text: text)
    }

    private static func reject(
        _ claim: BraidClaim,
        plan: BraidScenePlan,
        alreadyClaimed: inout Set<String>
    ) -> BraidDraftRejection? {
        // Gemma sometimes emits `BOOK: f2, f5`: it has separated the marker
        // from its ids and supplied no sentence at all. Because BOOK without
        // ids is otherwise legal, this used to publish the aliases themselves
        // as prose. It is syntax debris, in every realm.
        if BraidNarrativeOutput.isCompactAliasList(claim.text)
            || BraidNarrativeOutput.isPromptInstructionLeak(claim.text) {
            return .malformedMarker
        }

        switch claim.realm {
        case .colophon:
            return BraidNarrativeOutput.isMalformedColophon(claim.text) ? .malformedMarker : nil

        case .lived:
            // One sentence claims one atom. Two atoms in one claim is how "I did
            // not call Sam" and "I watered the plants" become "you called Sam
            // about the plants".
            guard claim.sourceIDs.count == 1 else { return .malformedMarker }
            let id = claim.sourceIDs[0]
            guard let atom = plan.evidence(for: id) else { return .unknownEvidenceID }
            guard atom.isAboutTheReadersLife else { return .wrongRealm }
            guard alreadyClaimed.insert(id).inserted else { return .duplicateClaim }
            guard BraidRevisionVerifier.preservesPolarity(claim.text, of: atom.text) else {
                return .changedPolarity
            }
            guard BraidRevisionVerifier.preservesFacts(claim.text, of: atom.text) else {
                return .inventedContent
            }
            return nil

        case .world:
            guard !claim.sourceIDs.isEmpty else { return .malformedMarker }
            for id in claim.sourceIDs {
                // A world claim may rest on the plan's world beat or on kept
                // fiction. It may never rest on the reader's own life.
                let sourceText: String
                if let atom = plan.evidence(for: id) {
                    if atom.isAboutTheReadersLife { return .wrongRealm }
                    sourceText = atom.text
                } else if plan.worldBeat?.id != id,
                          !plan.quietDayBeats.contains(where: { $0.id == id }) {
                    return .unknownEvidenceID
                } else if let beat = plan.worldBeat?.id == id
                    ? plan.worldBeat
                    : plan.quietDayBeats.first(where: { $0.id == id }) {
                    sourceText = ([beat.fact]
                        + [beat.subject, beat.circumstance, beat.trace].compactMap { $0 })
                        .joined(separator: " ")
                } else {
                    return .unknownEvidenceID
                }
                if !BraidRevisionVerifier.carriesGroundedDetail(
                    claim.text, from: sourceText
                ) {
                    return .ungroundedWorldClaim
                }
            }
            return assertsSomethingHappenedToTheReader(claim.text) ? .claimedTheReadersLife : nil

        case .kept:
            // The strictness of `lived` without its ownership. The sentence has
            // to rest on something the reader actually kept, and it may name
            // that thing - but it may not say the thing happened to them, and
            // it may not rule on why they kept it. "You kept a line about a
            // wound" is a fact. "You kept it because you are hurting" is the
            // Book telling somebody what their evening was about.
            guard claim.sourceIDs.count == 1 else { return .malformedMarker }
            var atoms: [SceneEvidence] = []
            for id in claim.sourceIDs {
                guard let atom = plan.evidence(for: id) else { return .unknownEvidenceID }
                guard atom.kind == .keptThing else { return .wrongRealm }
                atoms.append(atom)
            }
            if assertsSomethingHappenedToTheReader(claim.text) { return .claimedTheReadersLife }
            for atom in atoms {
                guard BraidRevisionVerifier.preservesPolarity(claim.text, of: atom.text) else {
                    return .changedPolarity
                }
                guard BraidRevisionVerifier.preservesFacts(claim.text, of: atom.text) else {
                    return .inventedContent
                }
            }
            return declaresMeaning(claim.text) ? .declaredMeaning : nil

        case .book:
            // A Book sentence may rest on nothing - the Book is allowed its own
            // asides - but any id it does name has to be a real atom. Loose
            // labels would be untraceable decoration that looked like sourcing.
            for id in claim.sourceIDs {
                guard let atom = plan.evidence(for: id) else {
                    return .unknownEvidenceID
                }
                // A protected receipt may be witnessed literally under its
                // own realm, but it may never become imaginative fuel.
                if atom.isUnclearedShadow { return .wrongRealm }
            }
            if assertsSomethingHappenedToTheReader(claim.text) { return .claimedTheReadersLife }
            // A Book line could cite two correct ids and then invent what their
            // connection *means*. Naming a pairing is the whole point; ruling on
            // it is the one thing the Book never does - it does not tell somebody
            // what their life is about.
            return declaresMeaning(claim.text) ? .declaredMeaning : nil
        }
    }

    /// Whether a sentence tells the reader what something meant.
    ///
    /// Phrases, not bare words: "means" alone catches "by any means" and half of
    /// ordinary English. What is being refused is the verdict - the sentence that
    /// takes two of somebody's facts and hands back a moral.
    static func declaresMeaning(_ text: String) -> Bool {
        let lowered = " " + text.lowercased() + " "
        let verdicts = [
            "what this means", "what it means", "which means you", "that means you",
            "really about", "the real story", "the truth is",
            "stands for", "a symbol of", "symbolises", "symbolizes", "represents your",
            "the lesson", "teaches you", "proves that", "which is why you",
            "this is how you know", "says something about you", "tells me who you are"
        ]
        return verdicts.contains { lowered.contains($0) }
    }

    /// Whether a sentence says the reader did something.
    ///
    /// This is the specific hole: a draft could preserve every supplied noun and
    /// still add "you cried beside the pool". Only a `lived` claim, checked
    /// against its own atom, may say what the reader did — so any Book or world
    /// sentence that puts the reader in the past tense is refused.
    ///
    /// Deliberately strict. An unsafe marked sentence is removed from the one
    /// telling; a missed invention is still a lie about somebody's day.
    /// The Book may still address the reader in the present ("which tells you
    /// what I expect") because that reports on the Book, not on their evening.
    static func assertsSomethingHappenedToTheReader(_ text: String) -> Bool {
        let words = text
            .lowercased()
            .split { !$0.isLetter && $0 != "'" && $0 != "’" }
            .map(String.init)
        for (index, word) in words.enumerated() where word == "you" || word == "your" {
            for candidate in words.dropFirst(index + 1).prefix(2) {
                if isPastTenseAction(candidate) { return true }
            }
        }
        return false
    }

    private static func isPastTenseAction(_ word: String) -> Bool {
        if irregularPastActions.contains(word) { return true }
        guard word.count > 3, word.hasSuffix("ed") else { return false }
        // "red", "bed", "shed" are not verbs; the length guard covers the short
        // ones and the suffix does the rest.
        return true
    }

    private static let irregularPastActions: Set<String> = [
        "ate", "began", "bought", "broke", "brought", "built", "came", "caught",
        "chose", "cried", "did", "drank", "drove", "fell", "felt", "forgot",
        "found", "gave", "went", "grew", "had", "heard", "held", "kept", "knew",
        "laid", "left", "let", "lost", "made", "met", "paid", "put", "ran",
        "read", "rang", "rode", "said", "sang", "sat", "saw", "sent", "shook",
        "slept", "sold", "spoke", "spent", "stood", "swam", "took", "taught",
        "thought", "threw", "told", "understood", "woke", "wore", "wrote"
    ]
}

// MARK: - The brief

extension BraidScenePlan {
    /// The scene, decided, as a task a small local model can perform.
    ///
    /// The old braid prompt handed Gemma the whole archive and a rulebook:
    /// fifteen evidence lines, provenance gravity, shelf laws, the memory spine,
    /// semantic echoes, radio, world events, the reader's lexicon, their role,
    /// standing tale laws, shadow rules, continuity and style memory. Measured
    /// on a heavy night it came to 20,320 characters against a 21,090 allowance
    /// — 96% full, and full of undigested ingredients. Then we were surprised
    /// the house writer kept winning.
    ///
    /// This hands over a decision instead. The plan and the source-Page stamps
    /// keep provenance outside the model, which leaves the brief free to spend
    /// all of its room on the narrative job.
    /// The form's own prompt line, not its case name. `SHAPE: returnForm` put a
    /// programmer's identifier in front of the model, which is the same slug-in-
    /// prose bug the Book keeps being caught in.
    static func formLine(_ raw: String) -> String {
        guard let form = BraidPromptBuilder.StoryForm(rawValue: raw) else { return raw + "." }
        return form.braidLine
    }

    /// One compact piece of world material. Field headings taught the small
    /// model to recite a ledger; a sentence-shaped handful lets it write.
    static func worldMaterial(_ beat: SceneWorldBeat) -> String {
        var pieces = [beat.fact]
        pieces += [beat.subject, beat.circumstance, beat.trace].compactMap { $0?.nonEmpty }
        var seen = Set<String>()
        return pieces.filter { seen.insert($0).inserted }.joined(separator: " ")
    }

    /// Display receipts for the final Page. These are made from the chosen
    /// plan, never from Gemma's prose, and never enter Gemma's prompt.
    var contributionTags: [String] {
        var pageIDs: [String] = []
        for placement in placements {
            if let pageID = evidence(for: placement.evidenceID)?.pageID {
                pageIDs.append(pageID)
            }
        }
        if let rememberedEvidenceID,
           let pageID = evidence(for: rememberedEvidenceID)?.pageID {
            pageIDs.append(pageID)
        }
        if let carriedReturn,
           let pageID = evidence(for: carriedReturn.evidenceID)?.pageID {
            pageIDs.append(pageID)
        }

        var seenPages = Set<String>()
        let pageTags = pageIDs
            .filter { seenPages.insert($0).inserted }
            .map { BraidContributionReceipt.pageTagPrefix + $0 }
        let worldTags = ([worldBeat].compactMap { $0 } + quietDayBeats)
            .compactMap { BraidContributionReceipt(beat: $0).encodedTag }
        return pageTags + worldTags
    }

    /// The literal claim realm for an evidence atom in the retired diagnostic
    /// marker format. The live prose brief deliberately contains none of this.
    func requiredMarker(for atom: SceneEvidence) -> String {
        let id = markerID(forEvidenceID: atom.id)
        switch atom.kind {
        case .keptFiction:
            return "WORLD:\(id)"
        case .keptThing:
            return "KEPT:\(id)"
        case .writtenLine, .fictionChoice, .photograph, .voiceRecording:
            return "LIVED:\(id)"
        }
    }

    /// The context a telling of this plan is judged by. The story score can
    /// choose more kept fiction than the plan's world slots carry
    /// (`BraidScenePlanBuilder.worldItemLimit`), and the audit must not fault
    /// Gemma for leaving out what the brief never handed it.
    func judging(_ context: BraidPromptBuilder.Context) -> BraidPromptBuilder.Context {
        var narrowed = context
        narrowed.earnedWordBand = earnedWords
        guard var score = context.storyScore else { return narrowed }
        let carried = Set(
            placements
                .compactMap { evidence(for: $0.evidenceID) }
                .filter { $0.kind == .keptFiction }
                .map(\.pageID)
        )
        if let lead = score.fictionBeat, !carried.contains(lead.pageID) {
            score.fictionBeat = nil
        }
        score.additionalFictionBeats = score.additionalFictionBeats.filter { carried.contains($0.pageID) }
        narrowed.storyScore = score
        return narrowed
    }

    /// The reader's own day exactly as the brief hands it to Gemma: narration
    /// copies already facing the reader ("You found the missing library
    /// card."). What `BraidPointOfView` checks the telling against.
    var readerDayNarration: [String] {
        var lines: [String] = []
        for placement in placements {
            guard let atom = evidence(for: placement.evidenceID) else { continue }
            switch atom.kind {
            case .writtenLine, .fictionChoice, .photograph, .voiceRecording:
                lines.append(atom.narration)
            case .keptFiction, .keptThing:
                continue
            }
        }
        if let rememberedEvidenceID, let remembered = evidence(for: rememberedEvidenceID) {
            lines.append("From an earlier page: \(remembered.narration)")
        }
        if let carriedReturn {
            let ago = carriedReturn.daysSince == 1 ? "One day ago" : "\(carriedReturn.daysSince) days ago"
            lines.append("\(ago): \(carriedReturn.narration)")
        }
        return lines
    }

    /// A night holding something the reader hasn't put down. The world may be
    /// beside it and may not be about it, and nothing in the telling is funny.
    var isHardNight: Bool { !mustRemainUnresolved.isEmpty }

    func brief() -> String {
        var livedMaterial: [String] = []
        var keptMaterial: [String] = []
        var worldMaterial: [String] = []

        for placement in placements {
            guard let atom = evidence(for: placement.evidenceID) else { continue }
            switch atom.kind {
            case .keptFiction:
                worldMaterial.append(atom.text)
            case .keptThing:
                keptMaterial.append(atom.text)
            case .writtenLine, .fictionChoice, .photograph, .voiceRecording:
                // The archive remains exactly what the reader wrote. Gemma
                // receives a narration copy already facing the reader, so the
                // source evidence's first person cannot pull the finished Page
                // away from the Book's reader-you / Book-I perspective.
                livedMaterial.append(atom.narration)
            }
        }

        // The reader's own detail for the crossing, before any older detail joins.
        let crossingLived = livedMaterial.first
        if let rememberedEvidenceID, let remembered = evidence(for: rememberedEvidenceID) {
            livedMaterial.append(
                "An older detail may return: \(remembered.narration)"
            )
        }
        if let worldBeat {
            worldMaterial.append(Self.worldMaterial(worldBeat))
        } else {
            for beat in quietDayBeats {
                worldMaterial.append(Self.worldMaterial(beat))
            }
        }
        if let carriedReturn {
            livedMaterial.append(
                "A detail has returned after \(carriedReturn.daysSince) days: \(carriedReturn.narration)"
            )
        }

        func joined(_ material: [String]) -> String {
            var seen = Set<String>()
            return material
                .filter { seen.insert($0).inserted }
                .map { value in
                    let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard let last = clean.last, !".!?»".contains(last) else { return clean }
                    return clean + "."
                }
                .joined(separator: " ")
        }

        var lines = [
            "Write tonight's page as one continuous story in plain prose, entirely in the past tense.",
            "Retell material written in any other tense in the past.",
            "Address the reader as \"you\". Use \"I\", \"me\", and \"my\" only for me, the Book.",
            "Story shape: \(Self.formLine(form))"
        ]
        if livedMaterial.contains(where: { $0.contains(SceneEvidence.writtenQuote) }) {
            lines.append("Keep the reader's own words inside « » exactly as written, including the first person and tense.")
        }
        let authoredSection = MonthlyIssueBraidMatter.promptSection(authoredStoryReceipts ?? [])
        if !authoredSection.isEmpty { lines.append(authoredSection) }
        if !worldMaterial.isEmpty {
            // Put the required fictional movement before the day's evidence.
            // Rabbit's small output turn used to spend itself walking the
            // reader facts in order, then stop before the later world request.
            // This is one event to weave, not a second outline to execute.
            // The tender register rides inside the label, where the 2B model has
            // no sentence to copy: it quoted every rule it was given as prose.
            let label = isHardNight ? Self.hardNightWorldLabel : Self.worldLabel
            lines.append("\(label) \(joined(worldMaterial))")
            lines.append("Before the first paragraph ends, make at least one concrete detail from that odd thing happen in the story. Do not omit it, list it, or leave it as background information.")
            if reportedWorldFactIDs?.isEmpty == false {
                // Keep presentation instructions out of the fact/trace fields:
                // those are also used by the factual floor and claim verifier.
                lines.append("Today's paper already reported part of this world business. Tell the supplied event in my voice, beside the supplied day. This is the same event; no later outcome is supplied. Do not claim the reader read the paper or attended the event.")
            }
        }
        if !livedMaterial.isEmpty {
            // The commission calls the model "you" and the material calls the
            // reader "you", so Rabbit's Gemma took the reader's day as its own:
            // "I found the missing library card", "I rang my brother back".
            // Saying whose day it is, inside the label where there is no
            // sentence to copy, took that from 3 in 30 tellings to 0 in 30;
            // the same rule as a sentence of its own was copied into the story.
            lines.append("\(Self.readerDayLabel) \(joined(livedMaterial))")
        }
        if !keptMaterial.isEmpty {
            lines.append("Kept-page material. These words belong to the source page, not the reader. Paraphrase them: \(joined(keptMaterial))")
        }
        if let business = bookBusiness {
            lines.append("\(BookBusiness.label) \(business.text)")
        }
        if let worldBeat {
            lines.append(worldModeInstruction(worldBeat.mode))
        } else if isQuietDay {
            lines.append("Tonight's story may be all about my world.")
        }
        if answering?.leftUnresolved.isEmpty == false {
            lines.append("An earlier page left something open. Leave it open.")
        }
        lines.append("Use these as ingredients, not as an outline or a list. Let sentences lead into each other instead of repeating each item and commenting on it.")
        // The crossing, handed over (see `BraidCrossing`). Never on a hard night,
        // and only when a world beat is actually in the story.
        if !isHardNight, let worldBeat,
           let handoff = BraidCrossing.handoff(lived: crossingLived, world: worldBeat.fact, seed: dayID + worldBeat.id) {
            lines.append(handoff)
        }
        lines.append("Write \(earnedWords.lowerBound)-\(earnedWords.upperBound) words in 2-4 natural paragraphs.")
        // Asked for "one concrete sentence beginning "The Book kept the
        // page:"", Rabbit's Gemma wrote the quoted words and stopped, 23 of 24
        // times. Naming a thing and a verb ("what one object from tonight
        // did") gave 16 of 16 landed endings in the house shape ("the dust
        // bit back"); an example was copied verbatim half the time, and
        // "and a short sentence" began 11 of 16 landings with "and".
        lines.append(Self.closingInstruction)
        return lines.joined(separator: "\n")
    }
    /// The world's line in the brief, in the Book's own words. Named as
    /// "Shared-world event … inside the vignette", with "subplot" and "strand"
    /// in the mode lines, the 2B model wrote the machinery into the story:
    /// "Then the shared world slipped in" in 20 of 50 tellings (2026-09-24).
    static let worldLabel = "Something odd in my world tonight (it must happen in the story):"
    static let hardNightWorldLabel = "Something odd in my world tonight (it happens quietly, and nobody laughs at it):"
    static let readerDayLabel = "Reader-day material (the reader did these, not me; write them with \"you\"):"
    static let closingInstruction = "Return only the finished story, with no title. Its last sentence begins I kept the page: then tells what one object from tonight did, in a few plain words."

    private func worldModeInstruction(_ mode: WorldBeatMode) -> String {
        switch mode {
        case .independent:
            return "The odd thing must happen. It may run beside the reader's day."
        case .intersecting:
            return "The odd thing must happen and cross the reader's day once."
        case .counterpoint:
            return "The odd thing must happen. It may take turns with the reader's day."
        case .echoing:
            return "The odd thing must happen. It may look like the reader's day without explaining it."
        }
    }
}

// MARK: - The floor

/// The instant, offline renderer.
///
/// It does four things and stops: preserve the facts, realise the primary
/// relation once, carry the world beat, land the form. It does not need
/// hundreds of sentence moulds, and it will not keep them.
///
/// It emits marked claims for its own deterministic diagnostics. The live model
/// no longer has to imitate that internal representation.
///
/// Note what is missing: any sentence that interpolates the night's noun. The
/// Book comments on the page rather than on a subject, which is what stops the
/// world orbiting a coffee mug. It is also why this writer needs so little
/// vocabulary - it never has to conjugate anything.
enum BraidSceneWriter {
    static func write(_ plan: BraidScenePlan) -> [BraidClaim] {
        var claims: [BraidClaim] = []

        let ordered = plan.placements
            .compactMap { placement -> (SceneJob, SceneEvidence)? in
                plan.evidence(for: placement.evidenceID).map { (placement.job, $0) }
            }
            .sorted { left, right in
                if left.0 == .anchor { return true }
                if right.0 == .anchor { return false }
                return left.1.occurredAt < right.1.occurredAt
            }

        for (_, atom) in ordered {
            let realm: BraidClaim.Realm
            switch atom.kind {
            case .keptFiction: realm = .world
            case .keptThing: realm = .kept
            default: realm = .lived
            }
            claims.append(
                BraidClaim(
                    realm: realm,
                    sourceIDs: [atom.id],
                    // Only the reader's own words are turned to face them. A
                    // kept quotation goes down exactly as it stands.
                    text: realm == .lived ? secondPerson(atom.text) : atom.text
                )
            )
        }

        // A day the reader kept nothing. The Book had one anyway.
        //
        // Never a reproach, and never a count of days missed. The reader is not
        // in debt to a notebook, and a Book that keeps score is a Book somebody
        // eventually stops opening. It stayed shut, the Academy carried on, and
        // that is worth a page - so a reader flipping back to a week they did
        // not write in finds the world was busy without them.
        if plan.isQuietDay, !plan.quietDayBeats.isEmpty {
            claims.append(
                BraidClaim(realm: .book, sourceIDs: [], text: closedDayLine(on: plan.dayID))
            )
            if let id = plan.rememberedEvidenceID, let atom = plan.evidence(for: id) {
                claims.append(
                    BraidClaim(
                        realm: .book, sourceIDs: [],
                        text: "With nothing new to read I went back a way and read you again."
                    )
                )
                claims.append(
                    BraidClaim(realm: .lived, sourceIDs: [id], text: secondPerson(atom.text))
                )
            }
            for beat in plan.quietDayBeats {
                claims.append(
                    BraidClaim(realm: .world, sourceIDs: [beat.id], text: beat.fact)
                )
            }
            claims.append(
                BraidClaim(realm: .colophon, sourceIDs: [], text: closedDayColophon(on: plan.dayID))
            )
            return claims
        }

        // The pairings the plan found, named concretely and never explained.
        // The floor ships on every night the model's draft cannot be salvaged,
        // so it has to be worth reading on its own; a page that lists four facts
        // and stops is the listing the whole design exists to end.
        //
        // Hard material is witnessed and gets no commentary at all.
        // A Book line may never rest on protected material — the plan keeps it
        // out of relations and crossings, and this is the floor holding the
        // same line for anything that reaches it by another route.
        func isProtected(_ id: String) -> Bool {
            plan.evidence(for: id)?.isUnclearedShadow == true
        }

        do {
            for relation in plan.relations {
                guard !relation.evidenceIDs.contains(where: isProtected) else { continue }
                guard let text = drawnLine(relation, in: plan) else { continue }
                claims.append(
                    BraidClaim(realm: .book, sourceIDs: relation.evidenceIDs, text: text)
                )
            }
            if plan.relations.isEmpty, ordered.count >= 2 {
                let anchorIDs = plan.anchorEvidenceID.map { [$0] } ?? []
                if !anchorIDs.contains(where: isProtected) {
                    claims.append(
                        BraidClaim(
                            realm: .book,
                            sourceIDs: anchorIDs,
                            text: relation(for: plan.transformation)
                        )
                    )
                }
            }
        }

        // The crossing, which the floor was not making at all.
        //
        // Claims are paragraphed by realm, so kept fiction sat in its own block
        // with nothing reaching across to the day beside it - the reader got two
        // separate reports rather than one page. This is the sentence that puts
        // them in the same room, and it puts them there without either one being
        // offered as the meaning of the other.
        if let crossing = plan.crossing,
           plan.evidence(for: crossing.livedID) != nil,
           plan.evidence(for: crossing.fictionID) != nil,
           !isProtected(crossing.livedID),
           !isProtected(crossing.fictionID) {
            claims.append(
                BraidClaim(
                    realm: .book,
                    sourceIDs: [crossing.livedID, crossing.fictionID],
                    text: crossingLine(crossing, on: plan.dayID)
                )
            )
        }

        // The night's return, which the floor was dropping on the ground.
        //
        // It reached the brief and the plan summary and never the house page, so
        // on any night the model failed, the single most interesting thing the
        // braid had found - a thing coming back after eight days - simply was not
        // in the page the reader got.
        if let carried = plan.carriedReturn,
           plan.evidence(for: carried.evidenceID) != nil,
           !isProtected(carried.evidenceID) {
            claims.append(
                BraidClaim(
                    realm: .book,
                    sourceIDs: [carried.evidenceID],
                    text: returnLine(carried, on: plan.dayID)
                )
            )
        }

        if let beat = plan.worldBeat {
            claims.append(
                BraidClaim(realm: .world, sourceIDs: [beat.id], text: beat.fact)
            )
        }

        claims.append(BraidClaim(realm: .colophon, sourceIDs: [], text: keeperColophon(for: plan)))
        return claims
    }


    /// What the Book says about its own shut day. Rotated by the date so a run
    /// of closed days does not repeat, and phrased so none of them asks where
    /// anybody was.
    private static func closedDayLine(on dayID: String) -> String {
        let lines = [
            "I stayed shut all day and the building did not care for that at all.",
            "Nothing came in today, so I went and had a look at what the rest of the place was doing.",
            "A whole day with my covers together. I filled it. I always fill it.",
            "No hands on me today. The Academy took that as an invitation.",
            "I was closed, which the Stacks treat as permission rather than as an absence.",
            "Quiet day in here. Loud everywhere else, as it turns out."
        ]
        return lines[stableIndex(of: dayID, count: lines.count)]
    }

    private static func closedDayColophon(on dayID: String) -> String {
        let lines = [
            "I kept the page: the day happened without either of us, and I wrote it down anyway.",
            "I kept the page: nothing of yours today, so here is what the place got up to.",
            "I kept the page: I was shut, and the world was not."
        ]
        return "\(lines[stableIndex(of: dayID, count: lines.count)])"
    }

    private static func stableIndex(of value: String, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return Int(hash % UInt64(count))
    }

    /// The reader's own sentence, turned to face them. Only pronouns outside a
    /// direct quotation move, so a lived claim still says exactly what its atom
    /// says and somebody else's quoted `I` remains theirs.
    static func secondPerson(_ text: String) -> String {
        var result = ""
        var word = ""
        var quotationCloser: Character?
        // Whether the word just emitted was a first-person pronoun that moved.
        // "I" and "you" do not conjugate alike, and a swap that only moves
        // pronouns hands back "you was avoiding the phone call" - the reader's
        // own sentence, quoted back to them ungrammatical. It was rare while
        // only reader-written Pages reached this; every Book Page the reader
        // answers reaches it now.
        var afterMovedI = false
        func flush() {
            guard !word.isEmpty else { return }
            result += agreeing(swap(word), after: afterMovedI)
            afterMovedI = word.lowercased() == "i"
            word = ""
        }
        for character in text {
            if let closer = quotationCloser {
                result.append(character)
                if character == closer {
                    quotationCloser = nil
                    afterMovedI = false
                }
            } else if character == "\"" || character == "“" || character == "‘" {
                flush()
                result.append(character)
                switch character {
                case "“": quotationCloser = "”"
                case "‘": quotationCloser = "’"
                default: quotationCloser = "\""
                }
                afterMovedI = false
            } else if character.isLetter || character == "'" || character == "’" {
                word.append(character)
            } else {
                flush()
                result.append(character)
            }
        }
        flush()
        return capitalisingSentences(in: result)
    }

    /// "I" is capitalised wherever it stands, so its own case cannot tell us
    /// whether it began a sentence. Replacements are therefore always lowercase
    /// and sentence openings are restored afterwards - otherwise "My mother said
    /// I never write" became "Your mother said You never write".
    private static func capitalisingSentences(in text: String) -> String {
        // Restore moved pronouns, not every letter after a dot. The broader
        // pass turned the Reader's "7:52 a.m." into "7:52 a.M.".
        var result = text
        let pattern = try! NSRegularExpression(pattern: #"(^|[.!?]\s+)(you(?:r|rs|rself|rselves)?\b)"#)
        for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            guard let range = Range(match.range(at: 2), in: result) else { continue }
            let word = String(result[range])
            result.replaceSubrange(range, with: word.prefix(1).uppercased() + word.dropFirst())
        }
        if let first = result.first, first.isLetter { result.replaceSubrange(result.startIndex...result.startIndex, with: String(first).uppercased()) }
        return result
    }

    /// The verb agreement "I" leaves behind when it becomes "you".
    ///
    /// Only the copula, and only directly after a moved pronoun. Every other
    /// English verb is spelled the same for both, so this is the whole of the
    /// problem and it stays that small on purpose - a general conjugator here
    /// would be a machine for rewriting the reader's sentences.
    private static func agreeing(_ word: String, after movedI: Bool) -> String {
        guard movedI else { return word }
        switch word.lowercased() {
        case "was": return "were"
        case "am": return "are"
        case "wasn't", "wasn’t": return "weren't"
        default: return word
        }
    }

    private static func swap(_ word: String) -> String {
        let lower = word.lowercased()
        let replacement: String?
        switch lower {
        case "i": replacement = "you"
        case "my": replacement = "your"
        case "me": replacement = "you"
        case "mine": replacement = "yours"
        case "myself": replacement = "yourself"
        case "we": replacement = "you"
        case "us": replacement = "you"
        case "our": replacement = "your"
        case "ours": replacement = "yours"
        case "ourselves": replacement = "yourselves"
        case "we're", "we’re": replacement = "you're"
        case "we've", "we’ve": replacement = "you've"
        case "we'd", "we’d": replacement = "you'd"
        case "we'll", "we’ll": replacement = "you'll"
        case "i'm", "i’m": replacement = "you're"
        case "i've", "i’ve": replacement = "you've"
        case "i'd", "i’d": replacement = "you'd"
        case "i'll", "i’ll": replacement = "you'll"
        default: replacement = nil
        }
        return replacement ?? word
    }

    /// Noun-free on purpose. A sentence that interpolates the night's subject is
    /// how the world ended up orbiting the reader's mug.
    /// The floor's version of a drawn line.
    ///
    /// Present tense throughout, because a Book sentence that puts the reader in
    /// the past tense is claiming their life, and only a lived claim checked
    /// against its own atom may do that.
    static func drawnLine(_ relation: SceneRelation, in plan: BraidScenePlan) -> String? {
        // A page holding something open still gets to notice. It does not get to
        // explain, resolve, or brighten, so these say what is true of the pair
        // and stop - no "which is how you know", no ending offered.
        if relation.holdsOpen {
            switch relation.kind {
            case .sharedThing, .sharedPerson:
                guard let pivot = relation.pivot else { return nil }
                let lines = [
                    "\(pivot.prefix(1).uppercased() + pivot.dropFirst()) is in both of these. I am not going to say anything clever about that.",
                    "Twice, \(pivot). I noticed. That is all I am doing with it.",
                    "\(pivot.prefix(1).uppercased() + pivot.dropFirst()) at both ends of the day, and no conclusion from me."
                ]
                return lines[stableIndex(of: plan.dayID + pivot, count: lines.count)]
            case .acrossTheDay:
                let lines = [
                    "The day started and the day ended and I am keeping both without tidying either.",
                    "One early and one late, and nothing in me wants to make them into a lesson.",
                    "Both ends of today are here. I am leaving them the length they are."
                ]
                return lines[stableIndex(of: plan.dayID + "held", count: lines.count)]
            }
        }
        switch relation.kind {
        case .sharedThing:
            guard let pivot = relation.pivot else { return nil }
            let lines = [
                "The \(pivot) is in both halves of today, and I do not think you noticed it twice.",
                "Twice the \(pivot), hours apart. I am keeping that.",
                "Whatever else today was, it was a day with the \(pivot) in it more than once."
            ]
            return lines[stableIndex(of: plan.dayID + pivot, count: lines.count)]
        case .sharedPerson:
            guard let pivot = relation.pivot else { return nil }
            let lines = [
                "\(pivot) is at both ends of this page.",
                "Two entries, one \(pivot). The page arranged itself around that.",
                "\(pivot) turns up twice here, which is more than most of today managed."
            ]
            return lines[stableIndex(of: plan.dayID + pivot, count: lines.count)]
        case .acrossTheDay:
            let lines = [
                "Morning and evening, and something between them that neither of them mentions.",
                "These two are hours apart. I have shelved them together anyway.",
                "One early, one late. The day is the only thing holding them."
            ]
            return lines[stableIndex(of: plan.dayID + "across", count: lines.count)]
        }
    }

    private static func relation(for transformation: SceneTransformation) -> String {
        switch transformation {
        case .juxtaposition: return "Two of these are leaning together. I have not said which two."
        case .recognition: return "I have seen one of these before, and I did not expect to."
        case .complication: return "None of it got easier while I was writing it down."
        case .ret: return "Something here has come back, and it is not the same size."
        case .refusal: return "One of these was declined. The declining is the part I kept."
        case .none: return "I wrote it down as it came and improved nothing."
        }
    }

    /// The sentence that puts the day and the fiction in the same room.
    ///
    /// Adjacency, never equivalence. None of these says one thing is the other,
    /// or that either explains anything: they say both are here, which is true,
    /// and then they stop.
    static func crossingLine(_ crossing: SceneCrossing, on dayID: String) -> String {
        if let pivot = crossing.pivot {
            let lines = [
                "The \(pivot) is on both sides of the page tonight, one of them yours and one of them not.",
                "Two \(pivot)s, and only one of them is in your world. I have shelved them together.",
                "A \(pivot) in your day and a \(pivot) in mine. I noticed; I am not arguing it means anything."
            ]
            return lines[stableIndex(of: dayID + pivot, count: lines.count)]
        }
        let lines = [
            "That happened here while the other thing happened there, and I am keeping both on one page.",
            "The two of them share tonight and nothing else, which is enough to be worth binding together.",
            "One of these is yours and one of them is mine. Neither is an explanation of the other."
        ]
        return lines[stableIndex(of: dayID + "cross", count: lines.count)]
    }

    /// What the Book says about a thing that came back.
    ///
    /// Present tense about the Book's own noticing, never the past tense of the
    /// reader's day - only a lived claim checked against its own atom may say
    /// what they did. The earlier wording is quoted because it is theirs.
    static func returnLine(_ carried: SceneReturn, on dayID: String) -> String {
        let days = carried.daysSince
        let earlier = shortened(carried.priorText)
        let spine = [
            "\(days) days ago I wrote down \(earlier). It is back, and I did not expect it to be.",
            "This is the second time. \(days) days ago it was \(earlier), and I have been holding the place.",
            "I have had \(earlier) on a shelf for \(days) days waiting to find out whether it meant to stay."
        ]
        let passing = [
            "\(earlier.prefix(1).uppercased() + earlier.dropFirst()), \(days) days ago. I noticed it then too.",
            "Not the first time: \(earlier), \(days) days back.",
            "\(days) days between the two of these, and I am the only one keeping count."
        ]
        let lines = carried.isSpine ? spine : passing
        return lines[stableIndex(of: dayID + carried.evidenceID, count: lines.count)]
    }

    /// The reader's earlier words, cut to a fragment the sentence can carry.
    private static func shortened(_ text: String, limit: Int = 12) -> String {
        let words = secondPerson(text)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
        guard words.count > limit else {
            return words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: "."))
        }
        return words.prefix(limit).joined(separator: " ") + "..."
    }

    /// The plan's own closing line. The house writer ends on it, and a Gemma
    /// telling whose colophon never landed borrows it, so these reach readers:
    /// they speak in the Book's plain voice, not a critic's.
    static func keeperColophon(for plan: BraidScenePlan) -> String {
        if !plan.mustRemainUnresolved.isEmpty {
            return "I kept the page: the words stayed in the order they came."
        }
        switch plan.transformation {
        case .juxtaposition: return "I kept the page: two things, side by side, and I am not explaining them."
        case .recognition: return "I kept the page: I knew it when I saw it."
        case .complication: return "I kept the page: nothing got fixed, and I kept it anyway."
        case .ret: return "I kept the page: it came back, but not the same."
        case .refusal: return "I kept the page: the no held."
        case .none: return "I kept the page: it happened, and I wrote it down."
        }
    }
}

// MARK: - The world's own business

/// Canonical world facts, with no slot for the reader's noun.
///
/// These are yesterday's world threads with the argument taken out. The old
/// versions interpolated the night's subject - "a paper moth ate a careful hole
/// around \(subject)" - and 80 of 81 of them did, which is why the Academy could
/// never do anything until a coffee mug authorised it. A world that only ever
/// mirrors the reader is not a world beyond them; it is a flattering surface.
///
/// Each is something happening in the Book's world tonight, sayable on its own.
/// A renderer may develop one. It may never make one into reader biography, and
/// the verifier refuses any world sentence that tries.
enum SceneWorldCanon {
    struct Fact: Equatable {
        var id: String
        var threadID: String
        var text: String
        var source: SceneWorldBeatSource = .houseCanon
        var subject: String? = nil
        var actorID: String? = nil
        var circumstance: String? = nil
        var trace: String? = nil
        /// The same beat, quietly, for a night holding something hard.
        var tender: String? = nil
    }

    struct DailyPulse: Equatable {
        var runID: String
        var eventTitle: String
        var fact: Fact
    }

    static func runID(for event: ResolvedWorldEvent, calendar: Calendar = .current) -> String {
        // Same event/year run identity as WorldEventResolver, scoped by pack.
        "\(event.packID):\(event.id):\(calendar.component(.year, from: event.startedAt))"
    }

    /// The night's world events, split for the braid. A monthly event with an
    /// authoring manifest enters through its committed, frozen passages, so its
    /// live phase prose stays out: it can describe scenes the Reader has not
    /// reached. Its pulses are public (the Bleed prints them), and without
    /// them the braid could never tell the same day the paper did.
    static func braidWorldEvents(
        _ events: [ResolvedWorldEvent], authored manifests: [MonthlyIssueAuthoringManifest]
    ) -> (live: [ResolvedWorldEvent], pulseOnly: [ResolvedWorldEvent]) {
        let authoredIDs = Set(manifests.map { "\($0.eventPackID):\($0.eventID)" })
        let isAuthored = { (event: ResolvedWorldEvent) in authoredIDs.contains("\(event.packID):\(event.id)") }
        return (events.filter { !isAuthored($0) }, events.filter(isAuthored))
    }

    /// A single editorial choice shared by the newspaper and nightly telling.
    /// No new world clock or incident ledger: dates/phase remain event-owned,
    /// and actual printed/kept receipts freeze a choice once a reader saw it.
    /// Ordinary candidates are never consumed merely by curation asking.
    static func dailyPulse(
        on date: Date, worldEvents: [ResolvedWorldEvent], recentDays: [BookDay],
        printed: [BleedPrintRecord] = [], through: Date? = nil, calendar: Calendar = .current
    ) -> DailyPulse? {
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        let cutoff = through ?? dayEnd.addingTimeInterval(-0.001)
        let archiveRecords = recentDays.flatMap(\.pages).filter {
            $0.type == .theBleed && $0.createdAt <= cutoff
        }.compactMap { BleedPrintRecord.decode($0.metadata?[BleedPrintRecord.metadataKey]) }
        let records = (printed + archiveRecords).filter { $0.printedAt <= cutoff }
            .sorted { $0.printedAt < $1.printedAt }
        let todaysBraids = recentDays.flatMap(\.pages).filter {
            $0.type == .bookOfYou && $0.createdAt <= cutoff
                && calendar.isDate($0.createdAt, inSameDayAs: date)
        }.sorted { $0.createdAt < $1.createdAt }
        let todaysIDs = todaysBraids.flatMap(\.tags).compactMap { tag -> String? in
            let prefix = "braid-claim:world:"
            return tag.hasPrefix(prefix) ? String(tag.dropFirst(prefix.count)) : nil
        }
        let priorIDs = Set(recentDays.flatMap(\.pages).filter {
            $0.type == .bookOfYou && $0.createdAt < calendar.startOfDay(for: date)
        }.flatMap(\.tags).compactMap { tag -> String? in
            let prefix = "braid-claim:world:"
            return tag.hasPrefix(prefix) ? String(tag.dropFirst(prefix.count)) : nil
        })

        let events = worldEvents.filter {
            // Rehearsals resolve their own dates too. An expired/future run
            // must never lend its pulse to a current paper or retrospective.
            $0.startedAt <= cutoff && $0.startedAt < dayEnd && dayStart < $0.endsAt
        }.sorted {
            if $0.packID != $1.packID { return $0.packID < $1.packID }
            return $0.id < $1.id
        }
        let choices: [DailyPulse] = events.flatMap { event in
            (event.phase.pulses ?? []).filter { $0.text.nonEmpty != nil }.sorted { $0.id < $1.id }.map { pulse in
                DailyPulse(runID: runID(for: event, calendar: calendar), eventTitle: event.title, fact: Fact(
                    id: "world-event:\(event.id):pulse:\(pulse.id)",
                    threadID: "world-event:\(event.packID):pulse:\(pulse.id)",
                    text: pulse.text, source: .worldEvent, tender: pulse.tender
                ))
            }
        }
        guard !choices.isEmpty else { return nil }

        // The earliest paper wins. A model retry, changed archive ordering or
        // an opened evening edition cannot reroll the morning's shared story.
        for record in records where calendar.isDate(record.printedAt, inSameDayAs: date) {
            for item in record.items {
                if let chosen = choices.first(where: {
                    $0.fact.id == item.worldFactID && $0.runID == item.worldEventRunID
                }) { return chosen }
            }
        }
        // If the braid came first, it is already the Reader's record of today.
        for id in todaysIDs {
            if let chosen = choices.first(where: { $0.fact.id == id }) { return chosen }
        }

        let seenInPress = Set(records.filter {
            $0.printedAt < calendar.startOfDay(for: date)
        }.flatMap(\.items).filter { item in
            choices.contains { $0.runID == item.worldEventRunID }
        }.compactMap(\.worldFactID))
        let unseen = choices.filter { !priorIDs.contains($0.fact.id) && !seenInPress.contains($0.fact.id) }
        let pool = unseen.isEmpty ? choices : unseen
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return pool[((day % pool.count) + pool.count) % pool.count]
    }

    /// The existing world selector still owns the night. Narrow only its pulse
    /// pool to today's shared choice, retaining Cast business and phase prose
    /// for packs that have no pulses. Encountered monthly outcomes still win.
    static func dailyLiveFacts(
        undertakings: [CastUndertaking], worldEvents: [ResolvedWorldEvent],
        selectedPulse: DailyPulse?, hardNight: Bool
    ) -> [Fact] {
        var facts = liveFacts(undertakings: undertakings, worldEvents: worldEvents)
        guard let selectedPulse else { return facts }
        let pulseEvents = Set(worldEvents.filter { !($0.phase.pulses ?? []).isEmpty }.map { "world-event:\($0.id)" })
        facts.removeAll { fact in
            fact.source == .worldEvent && pulseEvents.contains(where: { fact.id == $0 || fact.id.hasPrefix($0 + ":pulse:") })
        }
        if !hardNight || selectedPulse.fact.tender?.nonEmpty != nil {
            facts.insert(selectedPulse.fact, at: 0)
        }
        return facts
    }

    static let coreFacts: [Fact] = [
        Fact(id: "moth-borders", threadID: "moth",
             text: "A paper moth has been eating careful holes in the third shelf and leaving the important parts. Show-off."),
        Fact(id: "sideways-step", threadID: "stairs",
             text: "One step halfway up the Academy stairs has been shifting sideways when it overhears something. Everyone has learned to climb around its opinion."),
        Fact(id: "back-cover-pocket", threadID: "pocket",
             text: "A new pocket has grown under my back cover. I object to the secrecy, not the pocket."),
        Fact(id: "bell-under-floor", threadID: "bell",
             text: "A bell has been ringing under the floor of the reading room. There is not meant to be a bell there."),
        Fact(id: "biting-dust", threadID: "dust",
             text: "Dust has fled one neat circle in the east corridor. I put a finger in it and something bit back."),
        Fact(id: "roof-runner", threadID: "roof",
             text: "Something has been running across the roof above the Stacks all week, carrying news in its teeth."),
        Fact(id: "straight-frost", threadID: "frost",
             text: "Frost crossed the long window and stopped in a straight line. Frost has never once done a straight line."),
        Fact(id: "other-room", threadID: "echo",
             text: "Someone in another room has been finishing my sentences a moment before I write them. There is no other room."),
        Fact(id: "moved-ribbon", threadID: "ribbon",
             text: "My ribbon has been moving on its own and lying across pages I had not chosen."),
        Fact(id: "roof-birds", threadID: "birds",
             text: "Birds got into the Academy roof and will not settle. They stop the moment anyone looks up."),
        Fact(id: "indoor-rain", threadID: "rain",
             text: "It rained inside the Stacks last night and nowhere else. The floor is still dark there."),
        Fact(id: "index-off-shelf", threadID: "index",
             text: "The Index has climbed out of its own alphabet and has not gone back all week."),
        Fact(id: "turned-shelves", threadID: "stacks",
             text: "Three shelves have turned to face the door. Shelves are not built with a front."),
        Fact(id: "lying-doors", threadID: "doors",
             text: "None of the doors will say which of them was open last night, which usually means all of them are lying."),
        Fact(id: "thinking-lamps", threadID: "lamps",
             text: "The lamps have been going down and coming back up in pairs. The building does that when it is thinking."),
        Fact(id: "corridor-door", threadID: "door",
             text: "A door past the reading room has been opening onto nothing and waiting a little longer each time.")
    ]

    /// The house canon: the first sixteen and the Academy's wider ordinary
    /// business (`WorldCanonLibrary.swift`).
    static let facts: [Fact] = coreFacts + extendedFacts



    /// A handful of the world's business, for a day the reader kept nothing.
    ///
    /// Three, from different threads, so a closed day reads as the Academy
    /// carrying on rather than as one fact stretched thin. Stepping by the day
    /// means consecutive closed days are different pages - which is the whole
    /// point of being able to flip back to a week you did not write in.
    static func quietDay(
        on date: Date,
        recentDays: [BookDay],
        live: [Fact],
        count: Int = BraidScenePlanBuilder.worldItemLimit,
        preferredFactID: String? = nil
    ) -> [SceneWorldBeat] {
        let spent = spentWorldFactIDs(in: recentDays)
        let lastNight = spentWorldFactIDs(in: recentDays, limit: 1)
        let freshEvents = live.filter { $0.source == .worldEvent && !lastNight.contains($0.id) }
        let freshLive = freshEvents + live.filter { $0.source != .worldEvent && !spent.contains($0.id) }
        let freshCanon = facts.filter { !spent.contains($0.id) }
        // Stepping by one meant consecutive closed days shared two of their
        // three facts. A week off should read as a week, not as one day with
        // the order shuffled.
        let dayNumber = Int(date.timeIntervalSince1970 / 86_400) * count
        func rotated(_ candidates: [Fact], by seed: Int) -> [Fact] {
            guard !candidates.isEmpty else { return [] }
            let start = ((seed % candidates.count) + candidates.count) % candidates.count
            return Array(candidates[start...]) + Array(candidates[..<start])
        }
        // Monthly world events lead, as they do on a day with material.
        var pool = rotated(freshEvents, by: dayNumber)
            + rotated(freshLive.filter { $0.source != .worldEvent }, by: dayNumber)
            + rotated(freshCanon, by: dayNumber)
        if pool.isEmpty {
            pool = rotated(live, by: dayNumber) + rotated(facts, by: dayNumber)
        }
        if let preferredFactID, let preferred = live.first(where: { $0.id == preferredFactID }) {
            pool.removeAll { $0.id == preferredFactID }
            pool.insert(preferred, at: 0)
        }
        guard !pool.isEmpty else { return [] }
        var chosen: [SceneWorldBeat] = []
        var usedThreads = Set<String>()
        for fact in pool where chosen.count < count {
            guard usedThreads.insert(fact.threadID).inserted else { continue }
            chosen.append(
                SceneWorldBeat(
                    id: fact.id, mode: .independent, fact: fact.text,
                    threadID: fact.threadID, crossesEvidenceID: nil,
                    source: fact.source, subject: fact.subject,
                    actorID: fact.actorID, circumstance: fact.circumstance,
                    trace: fact.trace
                )
            )
        }
        return chosen
    }

    /// Tonight's world business, if the world has any to offer.
    ///
    /// Mode is read off the night rather than chosen for effect. A night holding
    /// hard material gets `counterpoint` and never `intersecting`: the world may
    /// be beside somebody's grief, and may not be about it.
    /// Business the world is genuinely conducting tonight.
    ///
    /// The house canon is sixteen good facts about the Book's own building, and
    /// on its own that is a small world: the same shelves and stairs, rotating.
    /// A Cast member is halfway through something they started for their own
    /// reasons, and a world event is running on the world's clock whether or not
    /// the reader looked - both are the world moving without reference to
    /// anybody's evening, which is exactly what `independent` is for.
    ///
    /// These are preferred over the canon when they exist, because a thing
    /// actually in progress beats a thing that is merely true.
    static func liveFacts(
        undertakings: [CastUndertaking],
        worldEvents: [ResolvedWorldEvent]
    ) -> [Fact] {
        var facts: [Fact] = []

        // Active and stalled both count. A thing somebody has got stuck halfway
        // through is world business too, and often better business.
        for undertaking in undertakings where undertaking.isRunning {
            // `scene` is finished prose for the undertaking's own Page. It used
            // to travel here and was then printed verbatim by the deterministic
            // floor, which is how a whole Penny vignette arrived already written
            // while the reader's day remained a report. A braid plan gets the
            // ledger beat and its physical trace instead. Gemma writes the scene.
            guard let stage = undertaking.currentBeat,
                  let text = stage.line.nonEmpty else { continue }
            let circumstance = [undertaking.pursuit.nonEmpty, undertaking.why.nonEmpty]
                .compactMap { $0 }
                .joined(separator: "; ")
            facts.append(
                Fact(
                    id: "undertaking:\(undertaking.id):\(stage.id)",
                    threadID: "undertaking:\(undertaking.id)",
                    text: text,
                    source: .undertaking,
                    subject: undertaking.title.nonEmpty,
                    actorID: undertaking.actorID.nonEmpty,
                    circumstance: circumstance.nonEmpty,
                    trace: stage.trace.nonEmpty
                )
            )
        }

        for event in worldEvents {
            // The phase's own narration is the Book speaking about its world
            // tonight. `packetLine` is a guardrail written for the generator
            // ("Do not advance the public incident…") and, handed over as the
            // odd thing that must happen, it was read as story material.
            let text = event.phase.scene?.nonEmpty
                ?? event.packet.logline.nonEmpty
                ?? event.subtitle.nonEmpty
                ?? event.title.nonEmpty
            guard let text else { continue }
            for pulse in event.phase.pulses ?? [] where !pulse.text.trimmingCharacters(in: .whitespaces).isEmpty {
                facts.append(
                    Fact(
                        id: "world-event:\(event.id):pulse:\(pulse.id)",
                        threadID: "world-event:\(event.packID):pulse:\(pulse.id)",
                        text: pulse.text,
                        source: .worldEvent,
                        // A pulse stands on its own: the event's title after it
                        // would only be one more thing for the telling to quote.
                        tender: pulse.tender?.trimmingCharacters(in: .whitespaces).nonEmpty
                    )
                )
            }
            facts.append(
                Fact(
                    id: "world-event:\(event.id)",
                    threadID: "world-event:\(event.packID)",
                    text: text,
                    source: .worldEvent,
                    subject: event.title.nonEmpty,
                    circumstance: [event.subtitle.nonEmpty, event.packet.logline.nonEmpty]
                        .compactMap { $0 }
                        .joined(separator: "; ")
                        .nonEmpty,
                    trace: event.packet.atmosphere.nonEmpty
                )
            )
        }
        return facts
    }

    static func beat(
        for plan: BraidScenePlan,
        recentDays: [BookDay],
        on date: Date,
        live: [Fact] = [],
        /// The fact the previous night's page actually carried, so tonight does
        /// not repeat it even when the rest window has not caught it yet.
        continuedElsewhere: String? = nil,
        preferredFactID: String? = nil
    ) -> SceneWorldBeat? {
        let mode: WorldBeatMode
        if !plan.mustRemainUnresolved.isEmpty {
            mode = .counterpoint
        } else if plan.placements
            .compactMap({ plan.evidence(for: $0.evidenceID) })
            .contains(where: { $0.kind == .keptFiction }) {
            mode = .intersecting
        } else {
            mode = .independent
        }

        // Rest what the reader has recently seen. Stamped world claims are the
        // record of what actually reached a page, which is better evidence than
        // what was planned.
        let spent = spentWorldFactIDs(in: recentDays)

        // Whatever the world was doing last night is set aside tonight.
        //
        // A first attempt here preferred *continuing* last night's thread, and
        // it could not have worked: the residue stamp records a fact id while
        // threads are matched by thread, and the canon carries one fact per
        // thread anyway, so there was nothing to continue to. Preferring the
        // opposite is honest and does real work - across a month the world stops
        // returning to the same corridor two nights running.
        // Live business wins while it is fresh. Once the reader has seen that
        // stage, the house carries on elsewhere for a while instead of printing
        // the same Cast member every night. This is the missing second half of
        // "in progress beats merely true": in progress does not mean compulsory.
        let freshLive = live.filter {
            !spent.contains($0.id) && $0.id != continuedElsewhere
        }
        let freshCanon = facts.filter {
            !spent.contains($0.id) && $0.id != continuedElsewhere
        }
        // Monthly content comes first and foremost (see
        // `BraidScenePlanBuilder.worldItemLimit`). A live monthly event rests
        // only the night after it appeared, rather than for the whole window,
        // so it carries every other night while it runs and the day's own
        // business has the nights between.
        let lastNight = spentWorldFactIDs(in: recentDays, limit: 1)
        let freshEvents = live.filter {
            $0.source == .worldEvent && !lastNight.contains($0.id) && $0.id != continuedElsewhere
        }
        // A night holding something hard is offered only pulses that have a
        // quiet way of being said; the rest of the Tale waits for a kinder night.
        let hardNight = !plan.mustRemainUnresolved.isEmpty
        let gentleEvents = hardNight ? freshEvents.filter { $0.tender != nil || !$0.id.contains(":pulse:") } : freshEvents
        // Monthly content still comes first, but a line the reader hasn't seen
        // this week goes before one they have: the same sentence twice in a
        // month reads, on paper, like the Book repeating itself.
        let seenThisMonth = spentWorldFactIDs(in: recentDays, limit: 31)
        let unseenEvents = gentleEvents.filter { !seenThisMonth.contains($0.id) }
        let eventPool = unseenEvents.isEmpty ? gentleEvents : unseenEvents
        let pool: [Fact]
        if !eventPool.isEmpty {
            pool = eventPool
        } else if !freshLive.isEmpty {
            pool = freshLive
        } else if !freshCanon.isEmpty {
            pool = freshCanon
        } else {
            pool = live + facts
        }
        guard !pool.isEmpty else { return nil }

        // A genuine rotation rather than a hash. Hashing the day id was
        // deterministic but collided: five blank nights in one month drew four
        // distinct facts, so two of them printed the same page - which is the
        // exact defect this was written to fix. Stepping by the day itself
        // cannot repeat until the pool is exhausted.
        let dayNumber = Int(date.timeIntervalSince1970 / 86_400)
        let preferred = preferredFactID.flatMap { id in
            live.first {
                $0.id == id && (!hardNight || $0.tender?.nonEmpty != nil)
            }
        }
        let chosen = preferred ?? pool[((dayNumber % pool.count) + pool.count) % pool.count]
        return SceneWorldBeat(
            id: chosen.id,
            mode: mode,
            fact: (hardNight ? chosen.tender : nil) ?? chosen.text,
            threadID: chosen.threadID,
            crossesEvidenceID: mode == .intersecting
                ? plan.placements.compactMap { plan.evidence(for: $0.evidenceID) }
                    .first(where: { $0.kind == .keptFiction })?.id
                : nil,
            source: chosen.source,
            subject: chosen.subject,
            actorID: chosen.actorID,
            circumstance: chosen.circumstance,
            trace: chosen.trace
        )
    }

    private static func spentWorldFactIDs(in recentDays: [BookDay], limit: Int = 8) -> Set<String> {
        Set(
            recentDays
                .sorted { $0.date > $1.date }
                .prefix(limit)
                .flatMap(\.pages)
                .filter { $0.type == .bookOfYou }
                .flatMap(\.tags)
                .compactMap { tag -> String? in
                    let prefix = "braid-claim:world:"
                    return tag.hasPrefix(prefix) ? String(tag.dropFirst(prefix.count)) : nil
                }
        )
    }
}

// MARK: - Diagnostic renderer

/// Which deterministic diagnostic replaced the older sentence-bank fallback.
///
/// The plan-driven floor is provably honest — every sentence names its claim and
/// the verifier reads it under the same laws a model is held to — and it reads
/// thinner than the sentence-bank writer it would replace: 46 words against 115
/// on a plain day, 151 against 307 on a rich one. Most of that gap is padding
/// that was measured and meant to go. It remains for deterministic tests and
/// non-native previews. The native app deliberately does not consult this switch
/// when Gemma fails; it leaves the braid pending instead.
enum BraidFloor {
    case houseWriter
    case scenePlan

    /// Switched to the scene plan 2026-08-17. The sentence-bank writer is kept
    /// in `docs/attic/LiteraryContinuity.pre-scene-plan.swift` and can be
    /// brought back; the judgement was that a thinner honest page beats a fuller
    /// padded one, and that the padding was most of the difference.
    static var preferred: BraidFloor = .scenePlan
}

extension BraidSceneWriter {
    /// A diagnostic page, marked and stamped like a generated candidate so
    /// benches and non-native previews can inspect the same provenance contract.
    static func page(for plan: BraidScenePlan, title: String) -> BookPage? {
        let claims = write(plan)
        guard claims.contains(where: { $0.realm != .colophon }) else { return nil }
        let body = paragraphs(from: claims)
        guard !body.isEmpty else { return nil }
        return BookPage(
            type: .bookOfYou,
            promptText: "Book of You: \(title)",
            userInput: "\(title)\n\n\(body)",
            tags: ["braid", "braid-plan-floor"]
                + claims.compactMap { claim in
                    claim.sourceIDs.first.map { "braid-claim:\(claim.realm.rawValue):\($0)" }
                }
                + plan.contributionTags
                + plan.residueTags(surviving: claims),
            usedInBookOfYou: true
        )
    }

    /// One paragraph per claim family, so a page of facts does not arrive as one
    /// undifferentiated block. Deliberately simple: the plan says how long the
    /// night earned to be, and the renderer that can shape it properly is the
    /// model.
    private static func paragraphs(from claims: [BraidClaim]) -> String {
        var blocks: [String] = []
        var current: [String] = []
        var lastRealm: BraidClaim.Realm?
        for claim in claims where claim.realm != .colophon {
            if let lastRealm, lastRealm != claim.realm, !current.isEmpty {
                blocks.append(current.joined(separator: " "))
                current = []
            }
            current.append(claim.text)
            lastRealm = claim.realm
        }
        if !current.isEmpty { blocks.append(current.joined(separator: " ")) }
        if let colophon = claims.last(where: { $0.realm == .colophon }) {
            blocks.append(colophon.text)
        }
        return blocks.joined(separator: "\n\n")
    }
}

// MARK: - The title

extension BraidScenePlan {
    /// A title made of the reader's own words.
    ///
    /// The old titles were built from a noun and a verb out of a small bank -
    /// "The Mug Saw It", "The Bakery Saw the Fox" - and across thirty
    /// consecutive nights seventeen of them shared one mould. That is the table
    /// of contents of a book somebody paid for.
    ///
    /// A fragment of the reader's own sentence cannot be a mould, because their
    /// sentences are not. It is also the most honest thing a title can be: the
    /// page is about their evening, so the page is named in their language.
    ///
    /// Where the fragment is taken from varies against the shape memory, so a
    /// run of nights does not all open on the first four words.
    func title() -> String {
        // A night the reader wrote nothing on is the world's, and the world
        // is allowed to name it. So is a night whose words make no title.
        let world = (worldBeat ?? quietDayBeats.first).map { Self.fragment(of: $0.fact, fromEnd: false) }
        guard let source = anchor?.text.nonEmpty ?? livedEvidence.first?.text.nonEmpty else {
            return world ?? Self.quietTitle
        }
        // Alternate the cut so consecutive nights are not all built the same way.
        let fromEnd = shape.recentTitleShapes.count.isMultiple(of: 2)
        let own = Self.fragment(of: source, fromEnd: fromEnd)
        return own != Self.quietTitle ? own : world ?? Self.quietTitle
    }

    /// The title a night gets when nothing in it makes one.
    static let quietTitle = "A Quiet Night"

    /// The reader's own noun phrase, with the determiner they wrote.
    ///
    /// Three attempts, recorded because each failure taught the next. A plain
    /// word-count slice gave fragments: "And forgot the silver spoon". A clause
    /// cut at its last noun gave good English that *duplicated the first
    /// sentence of the page* - a title and an opening line reading identically.
    /// A noun-phrase search gave single words - "Swam", "Degrees", "Dad" - but
    /// only because it picked the last phrase rather than the longest.
    ///
    /// The longest noun phrase is the title: "The chipped yellow bowl", "Tomato
    /// soup", "Cold tea", "The brass lamp". Their nouns vary, so it cannot become
    /// the mould that "The X Saw It" became seventeen times in thirty nights, and
    /// it does not repeat the sentence underneath it.
    static func fragment(of source: String, fromEnd: Bool) -> String {
        // Turned to face the reader first, or the Book titles a page "My mother".
        let text = BraidSceneWriter.secondPerson(source)
        #if canImport(NaturalLanguage)
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text
        // One sentence is too short for the tagger to be sure it's English.
        tagger.setLanguage(.english, range: text.startIndex..<text.endIndex)
        var runs: [[String]] = []
        var current: [String] = []
        var pendingDeterminer: String?

        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .lexicalClass,
            options: [.omitWhitespace, .omitPunctuation]
        ) { tag, range in
            let word = String(text[range]).trimmingCharacters(in: .punctuationCharacters)
            guard !word.isEmpty else { return true }
            switch tag {
            case .determiner:
                if !current.isEmpty { runs.append(current) }
                current = []
                pendingDeterminer = word
            case .adjective, .noun:
                if current.isEmpty, let determiner = pendingDeterminer {
                    current.append(determiner)
                }
                current.append(word)
                pendingDeterminer = nil
            default:
                if !current.isEmpty { runs.append(current) }
                current = []
                pendingDeterminer = nil
            }
            // A phrase cannot span a full stop. Punctuation is omitted from the
            // token stream, so "face the door. Shelves are not built" put "door"
            // and "Shelves" side by side and titled a page "The door Shelves".
            let after = text[range.upperBound...].prefix(2)
            if after.contains(".") || after.contains("!") || after.contains("?") {
                if !current.isEmpty { runs.append(current) }
                current = []
                pendingDeterminer = nil
            }
            return true
        }
        if !current.isEmpty { runs.append(current) }

        // A run whose only noun names nothing in particular is not a title.
        let usable = runs.map { run in
            run.filter { !emptyTitleNouns.contains($0.lowercased()) }
        }.filter { run in
            run.contains { word in
                let lower = word.lowercased()
                return lower.count > 2
                    && !danglingTitleWords.contains(lower)
                    && !emptyTitleNouns.contains(lower)
            }
        }
        // Longest, always. Selecting by position is what produced "Dad".
        if let phrase = usable.max(by: { left, right in
            left.count != right.count
                ? left.count < right.count
                : left.joined().count < right.joined().count
        }) {
            let joined = phrase.prefix(5).joined(separator: " ")
            return joined.prefix(1).uppercased() + joined.dropFirst()
        }
        #endif
        let words = text
            .split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?\"'")) }
            .filter { !$0.isEmpty }
        guard !words.isEmpty else { return quietTitle }
        let useful = words.filter { word in
            let lower = word.lowercased()
            return lower.count > 2
                && !danglingTitleWords.contains(lower)
                && !emptyTitleNouns.contains(lower)
                && !fallbackTitleNoise.contains(lower)
        }
        let sourceWords = useful.isEmpty ? words : useful
        let chosen = fromEnd ? sourceWords.suffix(4) : sourceWords.prefix(4)
        return printableFallback(Array(chosen)) ?? quietTitle
    }

    /// Without the tagger (its assets missing on a phone), the fallback is just
    /// four of the reader's words, and it titled nights "You like" and "You also
    /// watching YouTube". A slice that starts on a pronoun, or ends on a verb or
    /// a filler word, is refused, and the night is named by something else.
    static func printableFallback(_ words: [String]) -> String? {
        let lowered = words.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        guard let head = lowered.first, let tail = lowered.last,
              !WeeklyTaleBuilder.fragmentPronouns.contains(head),
              !WeeklyTaleBuilder.fragmentStopEnds.contains(tail),
              !tail.hasSuffix("ing"), !WeeklyTaleBuilder.isPastVerb(tail) else { return nil }
        let joined = words.joined(separator: " ")
        // Judged as it will print: alone, lowercase "risk" tags as a verb.
        let title = joined.prefix(1).uppercased() + joined.dropFirst()
        return WeeklyTaleBuilder.hasConcreteNoun(title) ? title : nil
    }

    /// Nouns that name nothing in particular, so a phrase built on one is not a
    /// title even when the tagger is happy with it.
    private static let emptyTitleNouns: Set<String> = [
        "thing", "things", "day", "days", "time", "times", "way", "ways",
        "morning", "evening", "night", "today", "sort", "kind", "bit", "lot",
        "something", "anything", "everything", "nothing", "stuff"
    ]

    private static let fallbackTitleNoise: Set<String> = [
        "i'm", "i’m", "you’re", "you're", "going", "gonna", "just", "really"
    ]

    private static let danglingTitleWords: Set<String> = [
        "a", "an", "and", "as", "at", "but", "by", "for", "from", "in", "into",
        "of", "on", "or", "the", "to", "with", "that", "which", "was", "were",
        "is", "are", "had", "has", "have", "it", "its", "my", "your"
    ]
}


// MARK: - The scrub

/// What is taken out of a telling after it is written and before it is kept.
/// Prompt tweaks only move noise on a 2B model, and a rule written as a
/// sentence is pasted into the story, so the things the Book must never do are
/// removed here, where they cannot be copied and cannot fail.
enum BraidTellingScrub {
    struct Result: Equatable {
        var text: String
        /// Sentences taken out, for the log and the tests.
        var dropped: [String]
        var contractions: Int
    }

    /// The reader's body and feelings, which only the reader gets to report.
    private static let readerBody = try! NSRegularExpression(
        pattern: #"\byour (?:hands?|shoulders?|face|eyes?|heart|breath|breathing|fingers?|smile|jaw|voice|stomach|chest|skin|hair|lips|cheeks?|collar|knuckles|brow|forehead|throat|neck|posture)\b|\byou (?:felt|seemed|looked (?:tired|sad|happy|worried|pale)|were (?:nervous|happy|sad|tired|worried|anxious|relieved|scared|afraid|angry))\b|\bagainst you(?:r|\b)|\bon your (?:shoulder|lap|knee|head|arm)\b"#,
        options: [.caseInsensitive]
    )
    /// Nothing on a hard night is amusing.
    private static let levity = try! NSRegularExpression(
        pattern: #"\b(?:amusing|amused|funny|giggl\w*|laugh\w*|delight\w*|silly|comical|cheerful|joke\w*|grinn?\w*|smirk\w*|chuckl\w*|playful|mischievous|fun)\b"#,
        options: [.caseInsensitive]
    )
    private static let sentences = try! NSRegularExpression(pattern: #"[^.!?\n]+(?:[.!?]+["”’)]*|$)"#)

    private static let negatives: [(String, String)] = [
        ("did not", "didn't"), ("does not", "doesn't"), ("do not", "don't"), ("was not", "wasn't"),
        ("were not", "weren't"), ("had not", "hadn't"), ("would not", "wouldn't"), ("could not", "couldn't"),
        ("should not", "shouldn't"), ("is not", "isn't"), ("are not", "aren't"), ("has not", "hasn't"),
        ("have not", "haven't"), ("will not", "won't"), ("cannot", "can't"), ("must not", "mustn't"),
        ("I would", "I'd"), ("you would", "you'd"), ("it would", "it'd"), ("they would", "they'd"),
        ("we would", "we'd"), ("she would", "she'd"), ("he would", "he'd"), ("that would", "that'd"),
        ("I am", "I'm"), ("you are", "you're"), ("it is", "it's"), ("that is", "that's"),
        ("I will", "I'll")
    ]

    /// `verbatim` is quoted matter carried whole (a line the reader kept):
    /// somebody else's words, so neither the drops nor the contractions touch it.
    static func scrubbed(_ prose: String, readerMaterial: String, isHardNight: Bool, verbatim: [String] = []) -> Result {
        guard !verbatim.isEmpty else { return scrubbed(prose, readerMaterial: readerMaterial, isHardNight: isHardNight) }
        // Each quotation stands in as a mark with no sentence ending or words in
        // it while the scrub runs, then goes back exactly as it was.
        let quotations = verbatim.flatMap(quotedSpans).filter { prose.contains($0) }
        var held = prose
        for (index, quotation) in quotations.enumerated() {
            held = held.replacingOccurrences(of: quotation, with: "\u{E000}\(index)\u{E001}")
        }
        var result = scrubbed(held, readerMaterial: readerMaterial, isHardNight: isHardNight)
        for (index, quotation) in quotations.enumerated() {
            result.text = result.text.replacingOccurrences(of: "\u{E000}\(index)\u{E001}", with: quotation)
        }
        return result
    }

    private static func quotedSpans(_ line: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "\u{201C}[^\u{201D}]*\u{201D}|«[^»]*»")
        let ns = line as NSString
        return regex.matches(in: line, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    static func scrubbed(_ prose: String, readerMaterial: String, isHardNight: Bool) -> Result {
        let material = readerMaterial.lowercased()
        var dropped: [String] = []
        let paragraphs = prose.components(separatedBy: "\n\n").map { paragraph -> String in
            // The page's closing line is the Book's signature; leave it whole.
            guard !BraidColophon.starts(paragraph) else { return paragraph }
            let ns = paragraph as NSString
            var result = paragraph
            for match in sentences.matches(in: paragraph, range: NSRange(location: 0, length: ns.length)).reversed() {
                let sentence = ns.substring(with: match.range)
                let whole = NSRange(location: 0, length: (sentence as NSString).length)
                var drop = false
                if let body = readerBody.firstMatch(in: sentence, range: whole) {
                    // What the reader's own material says, they said.
                    let phrase = (sentence as NSString).substring(with: body.range).lowercased()
                    if !material.contains(phrase) { drop = true }
                }
                if isHardNight, levity.firstMatch(in: sentence, range: whole) != nil { drop = true }
                if drop, let range = Range(match.range, in: result) {
                    dropped.append(sentence.trimmingCharacters(in: .whitespaces))
                    result.removeSubrange(range)
                }
            }
            return result.trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }
        var text = paragraphs.joined(separator: "\n\n")

        // A scrub that leaves almost nothing has done the telling's job badly;
        // let the audit see the original instead.
        let body = text.components(separatedBy: "\n\n").filter { !BraidColophon.starts($0) }.joined(separator: " ")
        let remaining = sentences.numberOfMatches(in: body, range: NSRange(location: 0, length: (body as NSString).length))
        if !dropped.isEmpty, remaining < 3 {
            return Result(text: contracted(prose).text, dropped: [], contractions: contracted(prose).count)
        }
        let c = contracted(text)
        text = c.text
        return Result(text: text, dropped: dropped, contractions: c.count)
    }

    /// Negatives and the plain pronoun-plus-verb pairs, outside the closing line.
    static func contracted(_ text: String) -> (text: String, count: Int) {
        var count = 0
        let paragraphs = text.components(separatedBy: "\n\n").map { paragraph -> String in
            guard !BraidColophon.starts(paragraph) else { return paragraph }
            var result = paragraph
            for (long, short) in negatives {
                let pattern = #"\b"# + NSRegularExpression.escapedPattern(for: long) + #"\b"#
                guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
                let ns = result as NSString
                for match in regex.matches(in: result, range: NSRange(location: 0, length: ns.length)).reversed() {
                    let original = ns.substring(with: match.range)
                    var replacement = short
                    // Keep a capital where the sentence began with one.
                    if let first = original.first, first.isUppercase, !short.hasPrefix("I") {
                        replacement = short.prefix(1).uppercased() + short.dropFirst()
                    }
                    if let range = Range(match.range, in: result) {
                        result.replaceSubrange(range, with: replacement)
                        count += 1
                    }
                }
            }
            return result
        }
        return (paragraphs.joined(separator: "\n\n"), count)
    }
}
