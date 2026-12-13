import Foundation

/// The standing pact under which the Book may arrange small pieces of ordinary
/// life. Consent is granted here, upstream; individual Workings remain
/// surprising. Every doorway is independently revocable.
struct BookWorkingAuthority: Codable, Equatable {
    var isEnabled = false
    var appetite: BookWorkingAppetite = .alive
    var allowsCalendarOpenings = true
    var allowsNotificationSummons = true
    var earliestHour = 17
    var latestHour = 22
    var grantedAt: Date?
    var pausedUntil: Date?

    static let sealed = BookWorkingAuthority()

    func isActive(at date: Date) -> Bool {
        isEnabled && (pausedUntil.map { $0 <= date } ?? true)
    }

    var hasAnOutsideDoorway: Bool {
        allowsCalendarOpenings || allowsNotificationSummons
    }
}

enum BookWorkingAppetite: String, Codable, CaseIterable, Equatable, Identifiable {
    case quiet
    case alive
    case unruly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quiet: return "Quiet"
        case .alive: return "Alive"
        case .unruly: return "Unruly"
        }
    }

    var detail: String {
        switch self {
        case .quiet: return "About once a week."
        case .alive: return "Up to three times a week."
        case .unruly: return "Up to five times a week."
        }
    }

    var rollingWeekLimit: Int {
        switch self {
        case .quiet: return 1
        case .alive: return 3
        case .unruly: return 5
        }
    }

    var minimumGap: TimeInterval {
        switch self {
        case .quiet: return 5 * 86_400
        case .alive: return 36 * 3_600
        case .unruly: return 18 * 3_600
        }
    }
}

enum BookWorkingInitiatorKind: String, Codable, Equatable {
    case book
    case character
}

enum BookWorkingEffectKind: String, Codable, CaseIterable, Equatable {
    case calendarOpening
    case notificationSummons
    case widgetMark
}

enum BookWorkingEffectStatus: String, Codable, Equatable {
    case planned
    case executed
    case failed
    case cancelled
}

struct BookWorkingEffect: Codable, Equatable, Identifiable {
    var id: String
    var kind: BookWorkingEffectKind
    var status: BookWorkingEffectStatus = .planned
    var attemptedAt: Date?
    var detail: String?
}

enum BookWorkingStatus: String, Codable, Equatable {
    case prepared
    case arranged
    case elapsed
    case returned
    case cancelled
}

/// One causal chain from fictional motive to an attributable real-world mark.
struct BookWorking: Codable, Equatable, Identifiable {
    var id: String
    var recipeID: String
    var initiatorKind: BookWorkingInitiatorKind
    var initiatorID: String
    var initiatorName: String
    var title: String
    var summons: String
    var invitation: String
    var returnPrompt: String
    var createdAt: Date
    var startsAt: Date
    var endsAt: Date
    var status: BookWorkingStatus = .prepared
    var effects: [BookWorkingEffect]
    /// When a character initiated this from business already underway, keep
    /// the causal thread instead of making the attribution decorative.
    var sourceUndertakingID: String? = nil
    var returnedAt: Date?
    /// A private pointer to the kept Page that shaped a Book-authored Working.
    /// The reader's words are not copied into the ledger: Calendar and lock
    /// screen surfaces receive only the safe thematic invitation, while the
    /// private return Page may resolve this pointer back into the living Book.
    var grounding: BookWorkingGrounding? = nil

    var visit: BookVisit? = nil

    var didReachOutside: Bool {
        effects.contains { effect in
            effect.kind != .widgetMark && effect.status == .executed
        }
    }
}

enum BookWorkingGroundingLens: String, Codable, Equatable {
    case weatherAndLight
    case threshold
    case sound
    case ordinaryThing

    /// This wording may leave the app in Calendar notes, so it names a mode of
    /// attention without repeating or summarising the source Page.
    var outsideInvitation: String {
        switch self {
        case .weatherAndLight:
            return "I stole forty minutes for the light. Find the smallest thing it’s managed to turn gold, or silver, or some colour I don’t know."
        case .threshold:
            return "I stole forty minutes. Listen when the next door opens. I want to know what sound lives on the other side."
        case .sound:
            return "I stole forty minutes for the quietest sound you can hear. I bet something louder has been sitting on it."
        case .ordinaryThing:
            return "I stole forty minutes. Find two things the same colour that have no business knowing each other."
        }
    }
}

/// The causal join between a kept piece of ordinary life and a later Working.
/// It stores identity and a broad lens, never copied reader prose.
struct BookWorkingGrounding: Codable, Equatable {
    var sourcePageID: String
    var sourcePageType: BookPageType
    var lens: BookWorkingGroundingLens

    /// Workings may reach into Pages made for exact ordinary attention, but do
    /// not rummage through body, fuel, mood, diary, letters, or open writing.
    /// This is deliberately narrower than the Book's general local-reading
    /// authority because the result can cause an unexpected real-world act.
    private static let eligibleTypes: Set<BookPageType> = [
        .souvenir,
        .weather,
        .location,
        .illuminatedPhoto,
        .enchantment
    ]

    static func select(from pages: [BookPage], excluding usedPageIDs: Set<String> = []) -> BookWorkingGrounding? {
        guard let page = pages
            .filter({ isEligible($0) && !usedPageIDs.contains($0.id) })
            .max(by: { $0.createdAt < $1.createdAt }) else {
            return nil
        }
        return BookWorkingGrounding(
            sourcePageID: page.id,
            sourcePageType: page.type,
            lens: lens(for: page)
        )
    }

    /// Resolves late so erasing a Page from the living Book also withdraws its
    /// words from a Working that has not yet returned.
    func excerpt(in pages: [BookPage]) -> String? {
        guard let page = pages.first(where: { $0.id == sourcePageID }),
              page.type == sourcePageType,
              Self.isEligible(page),
              let readerText = page.readerAuthoredTextForAnalysis else { return nil }
        let sentence = readerText
            .bookPreviewSentenceLimit(1)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sentence.isEmpty else { return nil }
        if sentence.count <= 140 { return sentence }
        return String(sentence.prefix(137)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    private static func isEligible(_ page: BookPage) -> Bool {
        let words = page.readerAuthoredTextForAnalysis?.split { !$0.isLetter && !$0.isNumber } ?? []
        return page.privacy == .privateLocal
            && eligibleTypes.contains(page.type)
            && page.livedQuestReceipt == nil
            && !page.tags.contains("book-working")
            && words.count >= 4
    }

    private static func lens(for page: BookPage) -> BookWorkingGroundingLens {
        if page.type == .weather { return .weatherAndLight }
        if page.type == .location { return .threshold }

        let words = Set((page.readerAuthoredTextForAnalysis ?? "").lowercased().split { !$0.isLetter }.map(String.init))
        if !words.isDisjoint(with: [
            "rain", "snow", "fog", "mist", "wind", "sun", "moon", "cloud",
            "storm", "sky", "dusk", "dawn", "light", "shadow"
        ]) {
            return .weatherAndLight
        }
        if !words.isDisjoint(with: [
            "window", "door", "street", "garden", "porch", "room", "road",
            "shore", "harbor", "river", "home"
        ]) {
            return .threshold
        }
        if !words.isDisjoint(with: ["music", "song", "sound", "heard", "voice", "bell"]) {
            return .sound
        }
        return .ordinaryThing
    }
}

/// A Working that lasts ten minutes and asks nothing. Only authored lines
/// cross the covers. The source and its fingerprint stay in the private vault.
struct BookVisit: Codable, Equatable {
    var after: String
    var noteID: String?
    var signature: String?

    func stillReadable(in days: [BookDay], senderID: String) -> Bool {
        guard let noteID else { return true }
        let pages = days.flatMap(\.pages)
        guard let note = pages.first(where: { $0.id == noteID }),
              CastCorrespondence.senderID(of: note) == senderID,
              Self.subject(note, pages: pages) != nil else { return false }
        return signature == WritingDeskPlanner.evidenceSignature([noteID], pages: pages)
    }

    fileprivate static func subject(_ note: BookPage, pages: [BookPage]) -> Set<String>? {
        guard note.privacy == .privateLocal, !BookTodayDoorstep.isHeavy(note),
              let prose = CastCorrespondence.keptAnswer(note, pages: pages),
              prose == note.userInput else { return nil }
        return Set(prose.lowercased().split { !$0.isLetter }.map(String.init))
    }
}

private struct VisitingScene {
    let id: String
    let actor: String
    let words: Set<String>
    let title: String
    let line: String
    let after: String
    let fromCoreLadder: Bool

    init(_ id: String, _ actor: String, _ words: String, _ title: String, _ line: String, _ after: String,
         ladder: Bool = false) {
        self.id = "visit-" + id
        self.actor = actor
        self.words = Set(words.split(separator: " ").map(String.init))
        self.title = title
        self.line = line
        self.after = after
        self.fromCoreLadder = ladder
    }

    // The second line belongs to the Book. It knows what happened at the
    // Academy, never whether the Reader looked up or saw a notification.
    static let scenes: [Self] = [
        Self("moths", "penny-blackletter", "moth moths lamp lamps drawer drawers", "Penny’s night file",
             "Every lit lamp is a branch of the archive for ten minutes. A moth has already applied for a card.",
             "Penny sent the card back. The moth had signed it in dust. I think that counts."),
        Self("commas", "penny-blackletter", "comma commas headline headlines newspaper", "Penny’s correction",
             "A comma is missing from page four. For ten minutes every pause in a conversation is evidence.",
             "Penny found the comma in a yawn. It had curled up and gone to sleep.", ladder: true),
        Self("hinge", "wicker-eddies", "door doors hinge hinges doorway threshold", "Wicker’s alibi",
             "I agreed to stay on this side of the door for ten minutes. My shadow signed nothing.",
             "Wicker came back alone. His shadow stayed to see how the door worked.", ladder: true),
        Self("keys", "zara-finch", "key keys pocket pockets lock locks", "Zara’s spare key",
             "I’ve put a back way into the Academy for ten minutes. Any pocket with a hole in it will do.",
             "Zara shut the back way. Three buttons and a very old pea got in."),
        Self("date", "zara-finch", "date dates chapter beginning calendar", "Zara’s first line",
             "I’ve borrowed every calendar for ten minutes. I needed a first line. The date will do.",
             "Zara kept the page blank. She says the date was a whole day long.", ladder: true),
        Self("rain", "serenity-brown", "rain puddle puddles raindrop raindrops", "Serenity’s puddle",
             "Oh, the puddles have joined up underneath! Ten whole minutes to be an ocean.",
             "Serenity tipped out her shoe. There was a very little wave in it."),
        Self("shortcut", "serenity-brown", "path paths shortcut grass pavement", "Serenity’s shortcut",
             "I’ve given the paths ten minutes off. The grass has been dying to show us where it goes.",
             "Serenity’s path came all the way up the stairs. There’s grass under my door.", ladder: true),
        Self("dash", "pippa-pilcrow", "dash dashes line lines stripe stripes", "Pippa lost a dash",
             "It ran right off the page and oh, for ten minutes every white stripe in the road is a bit of my sentence.",
             "Pippa got her dash back. It’s too long for the page now. I let it hang out."),
        Self("stops", "pippa-pilcrow", "stop stops dot dots period periods button buttons", "Pippa’s full stops",
             "The full stops got loose, they’ve rolled under everything, for ten minutes nothing can end",
             "Pippa found one in the bottom of a cup. There. That felt good."),
        Self("chair", "dr-inkrest", "chair chairs seat seats", "Dr. Inkrest’s visitor",
             "For ten minutes an empty chair is where the other ending of a story gets to sit.",
             "Dr. Inkrest says the other ending stayed after everyone left. It liked the chair."),
        Self("clocks", "dr-vellum", "clock clocks watch watches minute minutes", "Dr. Vellum’s experiment",
             "I’ve given the clocks ten minutes to disagree. The kitchen clock started early.",
             "Dr. Vellum put the kitchen clock down as the winner. I didn’t know it was a race.", ladder: true),
        Self("room", "headmistress-thorne", "room rooms hallway hall corridor", "A notice from Thorne",
             "One room is excused from the floor plan for ten minutes. It has asked for privacy.",
             "The Headmistress put the room back. It’s facing the other way.", ladder: true),
        Self("spoon", "ambrose-trencher", "spoon spoons soup", "Trencher’s tasting",
             "The spoons remember every soup they’ve been in. I have ten minutes to taste them all.",
             "Trencher got the recipe out of the spoon. The last ingredient was another spoon.", ladder: true),
        Self("word", "professor-thaddeus-mook", "word words adjective adjectives", "Professor Mook’s recess",
             "For ten minutes the adjectives are excused. The sky will have to manage on its own.",
             "Mook called the adjectives in. Blue wouldn’t come down.")
    ]

    // The Academy keeps Quiet Hours at the new moon and reads outdoors at
    // the Luminous Gathering. Choose by the time the visit will actually start.
    private static let moonScenes: [String: [Self]] = [
        "New Moon": [
            Self("quiet-wick", "the-book", "", "Quiet Hours",
                 "The moon’s out on an errand. For ten minutes every little light is a candle at the Academy.",
                 "I saved the smallest light. It fits in the dot of an i."),
            Self("quiet-market", "the-book", "", "The Goblin Market",
                 "The goblins have ten minutes to sell the dark. It comes in little paper bags with holes in them.",
                 "I held my bag up to the light. I’d bought a little sky."),
            Self("quiet-bell", "the-book", "", "Quiet Hours",
                 "I’ve got my tongue over the Academy bell. For ten minutes even a spoon in a cup will sound enormous.",
                 "I took my tongue off. The bell whispered thank you.")
        ],
        "Full Moon": [
            Self("gathering-glass", "the-book", "", "The Luminous Gathering",
                 "We’re reading outside. For ten minutes every window is a page. I’ve got my nose against the glass.",
                 "One page fogged up. I wrote my name backwards so it would be right for whoever was inside."),
            Self("gathering-moon", "the-book", "", "The Luminous Gathering",
                 "The Academy’s reading by moonlight. For ten minutes the moon is allowed to read over everybody’s shoulder.",
                 "We were all on different pages. The moon laughed first."),
            Self("gathering-seat", "the-book", "", "The Luminous Gathering",
                 "The courtyard’s full of people reading. I saved the step beside me for ten minutes. It’s still warm.",
                 "A little beetle took the seat. I had to turn the pages very slowly.")
        ]
    ]

    static func pick(context: BookWorkingContext, history: [BookWorking], seed: Int, opening: () -> Date?)
        -> (scene: Self, visit: BookVisit, name: String, undertakingID: String?)? {
        let past = history.filter { $0.status != .cancelled }
        guard past.last?.visit == nil else { return nil }
        let usedNotes = Set(history.compactMap { $0.visit?.noteID })
        let resting = Set(past.filter { context.now.timeIntervalSince($0.createdAt) < 28 * 86_400 }.map(\.recipeID))
        let cast = NarrativePackRegistry.entities.filter { $0.kind == .character }
        let available = scenes.filter { scene in
            !resting.contains(scene.id) && cast.contains(where: { $0.id == scene.actor })
        }
        let recent = context.correspondenceDays.flatMap(\.pages).filter {
            $0.metadata?[CastCorrespondence.sourceKey] != nil && !usedNotes.contains($0.id)
                && (0..<(21 * 86_400.0)).contains(context.now.timeIntervalSince($0.createdAt))
        }.sorted { ($0.createdAt, $0.id) > ($1.createdAt, $1.id) }
        if !recent.isEmpty {
            let pages = context.correspondenceDays.flatMap(\.pages)
            for note in recent {
                guard let sender = CastCorrespondence.senderID(of: note),
                      let name = cast.first(where: { $0.id == sender })?.name,
                      let words = BookVisit.subject(note, pages: pages),
                      let scene = available.first(where: { $0.actor == sender && !$0.words.isDisjoint(with: words) })
                else { continue }
                let signature = WritingDeskPlanner.evidenceSignature([note.id], pages: pages)
                return (scene, BookVisit(after: scene.after, noteID: note.id, signature: signature), name, nil)
            }
        }
        if let start = opening(), let choices = moonScenes[MoonPhaseCalendar.phase(on: start).name] {
            let last = past.last { working in choices.contains { $0.id == working.recipeID } }
            if last.map({ start.timeIntervalSince($0.startsAt) > 20 * 86_400 }) ?? true {
                let index = last.flatMap { previous in choices.firstIndex { $0.id == previous.recipeID } }
                let scene = choices[index.map { ($0 + 1) % choices.count } ?? (seed % choices.count)]
                return (scene, BookVisit(after: scene.after), "The Book", nil)
            }
        }
        // Even a Reader without mail can meet someone in the middle of
        // their own business. Pack ladders need their own authored scenes.
        let running = context.activeUndertakings.filter { $0.isRunning && $0.resolvedLadderID == "core-\($0.actorID)" }
        let pool = available.filter { scene in
            scene.fromCoreLadder && running.contains(where: { $0.actorID == scene.actor })
        }.flatMap { scene in
            Array(repeating: scene, count: 1 + min(4, max(0, context.belief[scene.actor] ?? 0)))
        }
        guard !pool.isEmpty else { return nil }
        let scene = pool[seed % pool.count]
        guard let name = cast.first(where: { $0.id == scene.actor })?.name,
              let undertaking = running.first(where: { $0.actorID == scene.actor }) else { return nil }
        return (scene, BookVisit(after: scene.after), name, undertaking.id)
    }
}

struct BookWorkingLedger: Codable, Equatable {
    var authority: BookWorkingAuthority = .sealed
    var current: BookWorking?
    var history: [BookWorking] = []

    static let empty = BookWorkingLedger()

    /// The desk can still carry the last line the next morning. A widget
    /// may be seen by anyone, so its version disappears within the pact hours.
    func visitStory(in days: [BookDay], now: Date, forWidget: Bool = false,
                    calendar: Calendar = .current) -> ReEnchantedWidgetVisit? {
        guard authority.isActive(at: now), authority.hasAnOutsideDoorway else { return nil }
        let working = current?.visit != nil ? current : history.last
        guard let working, let visit = working.visit,
              working.status == .arranged || working.status == .elapsed,
              working.effects.contains(where: { $0.kind == .widgetMark && $0.status == .executed }),
              let closing = calendar.date(bySettingHour: authority.latestHour, minute: 0, second: 0, of: working.startsAt)
        else { return nil }
        let fade = forWidget ? min(closing, working.endsAt.addingTimeInterval(90 * 60))
                             : working.endsAt.addingTimeInterval(18 * 3600)
        guard now < fade, visit.stillReadable(in: days, senderID: working.initiatorID) else { return nil }
        return ReEnchantedWidgetVisit(title: working.title, line: working.summons, after: visit.after,
                                      startsAt: working.startsAt, endsAt: working.endsAt, fadesAt: fade)
    }

    mutating func advance(to now: Date) {
        guard var working = current, working.endsAt <= now else { return }
        if working.status != .cancelled {
            working.status = .elapsed
        }
        history.append(working)
        history = Array(history.sorted { $0.createdAt < $1.createdAt }.suffix(48))
        current = nil
    }

    mutating func recordEffect(
        workingID: String,
        kind: BookWorkingEffectKind,
        succeeded: Bool,
        detail: String? = nil,
        at date: Date
    ) {
        guard var working = current, working.id == workingID,
              let index = working.effects.firstIndex(where: { $0.kind == kind }) else { return }
        working.effects[index].status = succeeded ? .executed : .failed
        working.effects[index].attemptedAt = date
        working.effects[index].detail = detail
        if working.effects.contains(where: { $0.status == .executed }) {
            working.status = .arranged
        }
        current = working
    }

    mutating func recordReturn(workingID: String, at date: Date) {
        guard let index = history.firstIndex(where: { $0.id == workingID && $0.visit == nil }) else { return }
        history[index].status = .returned
        history[index].returnedAt = date
    }

    mutating func cancelCurrent(at date: Date) -> BookWorking? {
        guard var working = current else { return nil }
        working.status = .cancelled
        working.effects = working.effects.map { effect in
            var copy = effect
            if copy.status == .planned || copy.status == .executed {
                copy.status = .cancelled
                copy.attemptedAt = date
            }
            return copy
        }
        history.append(working)
        history = Array(history.sorted { $0.createdAt < $1.createdAt }.suffix(48))
        current = nil
        return working
    }
}

struct BookWorkingContext: Equatable {
    var now: Date
    var calendarEvents: [CalendarEventSignal]
    var distressActive: Bool
    var activeUndertakings: [CastUndertaking] = []
    var groundingPages: [BookPage] = []
    var correspondenceDays: [BookDay] = []
    var belief: [String: Int] = [:]
}

struct BookWorkingPlan: Equatable {
    var ledger: BookWorkingLedger
    var newlyPrepared: BookWorking?
}

/// Pure policy for cadence, authorship, and open-time selection. Platform
/// effects are executed separately so a Working can never pretend a doorway
/// opened when EventKit or notifications actually refused it.
enum BookWorkingEngine {
    private struct Recipe {
        var id: String
        var initiatorKind: BookWorkingInitiatorKind
        var initiatorID: String
        var initiatorName: String
        var title: String
        var summons: String
        var invitation: String
        var returnPrompt: String
        var durationMinutes: Int
    }

    private static let recipes: [Recipe] = [
        Recipe(
            id: "book-stolen-opening",
            initiatorKind: .book,
            initiatorID: "the-book",
            initiatorName: "The Book",
            title: "An Opening I Stole",
            summons: BookWorkingGroundingLens.ordinaryThing.outsideInvitation,
            invitation: BookWorkingGroundingLens.ordinaryThing.outsideInvitation,
            returnPrompt: "Which two did you catch? Tell me the colour they had in common.",
            durationMinutes: 40
        ),
        Recipe(
            id: "wicker-case-against-routine",
            initiatorKind: .character,
            initiatorID: "wicker-eddies",
            initiatorName: "Wicker Eddies",
            title: "Wicker Filed an Objection",
            summons: "Wicker has objected to the next forty minutes on grounds of predictability.",
            invitation: "Do one harmless thing the usual script would not have selected.",
            returnPrompt: "Was Wicker right about the script? Enter one piece of evidence.",
            durationMinutes: 40
        ),
        Recipe(
            id: "serenity-small-detour",
            initiatorKind: .character,
            initiatorID: "serenity-brown",
            initiatorName: "Serenity Brown",
            title: "Serenity Drew a Detour",
            summons: "Serenity has drawn a route too short to call a journey and too crooked to call efficient.",
            invitation: "Take a small detour and let it be enough of a reason by itself.",
            returnPrompt: "What did the detour contain that the direct route would have missed?",
            durationMinutes: 45
        ),
        Recipe(
            id: "trencher-table-kept-open",
            initiatorKind: .character,
            initiatorID: "ambrose-trencher",
            initiatorName: "Ambrose Trencher",
            title: "Trencher Kept a Table Open",
            summons: "Trencher has kept a little time aside. He says arriving hungry counts in more than one sense.",
            invitation: "Find something sustaining and give it your full attention, without making it productive.",
            returnPrompt: "What did Trencher's open table restore, even slightly?",
            durationMinutes: 40
        )
    ]

    /// The Workings the Book is able to ask for by name.
    ///
    /// The planner normally picks by seed, which is right for ordinary
    /// business. A Working the Book is setting *on purpose* — to test one of
    /// its own rules — has to be the one the rule is about, or it tests
    /// nothing.
    static var arrangeableRecipeIDs: [String] { recipes.map(\.id) }

    static func reconcile(
        ledger original: BookWorkingLedger,
        context: BookWorkingContext,
        preferredRecipeID: String? = nil,
        calendar: Calendar = .current
    ) -> BookWorkingPlan {
        var ledger = original
        ledger.advance(to: context.now)
        guard ledger.current == nil,
              ledger.authority.isActive(at: context.now),
              ledger.authority.hasAnOutsideDoorway,
              !context.distressActive else {
            return BookWorkingPlan(ledger: ledger, newlyPrepared: nil)
        }

        let cutoff = context.now.addingTimeInterval(-7 * 86_400)
        let recent = ledger.history.filter { $0.createdAt >= cutoff && $0.status != .cancelled }
        guard recent.count < ledger.authority.appetite.rollingWeekLimit else {
            return BookWorkingPlan(ledger: ledger, newlyPrepared: nil)
        }
        if let last = (ledger.history + [ledger.current].compactMap { $0 })
            .filter({ $0.status != .cancelled })
            .max(by: { $0.createdAt < $1.createdAt }),
           context.now.timeIntervalSince(last.createdAt) < ledger.authority.appetite.minimumGap {
            return BookWorkingPlan(ledger: ledger, newlyPrepared: nil)
        }

        let recipeSeed = stableNumber("\(calendar.component(.weekOfYear, from: context.now))-\(recent.count)-\(ledger.history.count)")
        let running = context.activeUndertakings.filter(\.isRunning)
        let characterRecipes = recipes.filter { recipe in
            running.contains(where: { $0.actorID == recipe.initiatorID })
        }
        // The Book keeps the house keys and occasionally signs its own name;
        // otherwise live character business gets first claim on authorship.
        let bookRecipe = recipes.first(where: { $0.initiatorKind == .book }) ?? recipes[0]
        func opening(minutes: Int) -> Date? {
            openStart(authority: ledger.authority, durationMinutes: minutes, events: context.calendarEvents,
                      now: context.now, seed: recipeSeed, calendar: calendar)
        }
        lazy var visitStart = opening(minutes: 10)
        let recipe: Recipe
        var visit: BookVisit?
        var visitingUndertakingID: String?
        let isFirstWorking = !ledger.history.contains { $0.status != .cancelled }
        if isFirstWorking {
            // The first proof of the pact belongs to the Book that asked for
            // the keys. Cast business may instigate later Workings, once the
            // reader has actually seen what granting this authority means.
            recipe = bookRecipe
        } else if let wanted = preferredRecipeID.flatMap({ id in
            recipes.first { $0.id == id }
        }) {
            // The Book is testing something and named the Working it needs.
            // Every other gate above still applies: appetite, the rolling
            // limit, the minimum gap, an open hour. A test never buys the Book
            // an extra errand, it only decides which errand this one is.
            recipe = wanted
        } else if let pick = VisitingScene.pick(context: context, history: ledger.history, seed: recipeSeed, opening: { visitStart }) {
            let scene = pick.scene
            visit = pick.visit
            visitingUndertakingID = pick.undertakingID
            recipe = Recipe(id: scene.id, initiatorKind: scene.actor == "the-book" ? .book : .character, initiatorID: scene.actor,
                            initiatorName: pick.name, title: scene.title, summons: scene.line,
                            invitation: scene.line, returnPrompt: "", durationMinutes: 10)
        } else if !characterRecipes.isEmpty {
            recipe = recipeSeed % 4 == 0
                ? bookRecipe
                : characterRecipes[recipeSeed % characterRecipes.count]
        } else {
            recipe = recipes[recipeSeed % recipes.count]
        }
        guard let start = visit == nil ? opening(minutes: recipe.durationMinutes) : visitStart else {
            return BookWorkingPlan(ledger: ledger, newlyPrepared: nil)
        }
        let end = start.addingTimeInterval(TimeInterval(recipe.durationMinutes * 60))
        let id = "working-\(Int(context.now.timeIntervalSince1970))-\(recipe.id)"
        var effects: [BookWorkingEffect] = []
        if ledger.authority.allowsCalendarOpenings {
            effects.append(BookWorkingEffect(id: "\(id)-calendar", kind: .calendarOpening))
        }
        if ledger.authority.allowsNotificationSummons {
            effects.append(BookWorkingEffect(id: "\(id)-summons", kind: .notificationSummons))
        }
        effects.append(BookWorkingEffect(id: "\(id)-widget", kind: .widgetMark))
        let usedGroundingPageIDs = Set(ledger.history.compactMap { $0.grounding?.sourcePageID })
        let grounding = visit == nil && recipe.initiatorKind == .book
            ? BookWorkingGrounding.select(from: context.groundingPages, excluding: usedGroundingPageIDs)
            : nil
        let working = BookWorking(
            id: id,
            recipeID: recipe.id,
            initiatorKind: recipe.initiatorKind,
            initiatorID: recipe.initiatorID,
            initiatorName: recipe.initiatorName,
            title: recipe.title,
            summons: grounding?.lens.outsideInvitation ?? recipe.summons,
            invitation: grounding?.lens.outsideInvitation ?? recipe.invitation,
            returnPrompt: grounding == nil ? recipe.returnPrompt : "What did you find? Tell me one thing I couldn’t have guessed.",
            createdAt: context.now,
            startsAt: start,
            endsAt: end,
            effects: effects,
            sourceUndertakingID: visit == nil ? running.first(where: { $0.actorID == recipe.initiatorID })?.id : visitingUndertakingID,
            grounding: grounding,
            visit: visit
        )
        ledger.current = working
        return BookWorkingPlan(ledger: ledger, newlyPrepared: working)
    }

    private static func openStart(
        authority: BookWorkingAuthority,
        durationMinutes: Int,
        events: [CalendarEventSignal],
        now: Date,
        seed: Int,
        calendar: Calendar
    ) -> Date? {
        let earliest = now.addingTimeInterval(3 * 3_600)
        let horizon = now.addingTimeInterval(4 * 86_400)
        var candidates: [Date] = []
        for offset in 0..<5 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { continue }
            for hour in authority.earliestHour..<authority.latestHour {
                for minute in stride(from: 0, through: 30, by: 30) {
                    var components = calendar.dateComponents([.year, .month, .day], from: day)
                    components.hour = hour
                    components.minute = minute
                    guard let start = calendar.date(from: components), start >= earliest, start < horizon else { continue }
                    let end = start.addingTimeInterval(TimeInterval(durationMinutes * 60))
                    var close = calendar.dateComponents([.year, .month, .day], from: day)
                    close.hour = authority.latestHour
                    close.minute = 0
                    guard let closing = calendar.date(from: close), end <= closing else { continue }
                    let collides = events.contains { event in
                        guard !event.isAllDay else { return false }
                        let eventEnd = event.endsAt ?? event.startsAt.addingTimeInterval(3_600)
                        return start < eventEnd.addingTimeInterval(15 * 60)
                            && end > event.startsAt.addingTimeInterval(-15 * 60)
                    }
                    if !collides { candidates.append(start) }
                }
            }
        }
        guard !candidates.isEmpty else { return nil }
        // Vary among the first several genuinely open windows without hiding a
        // Working days away merely for pseudo-randomness.
        let near = Array(candidates.prefix(8))
        return near[seed % near.count]
    }

    private static func stableNumber(_ value: String) -> Int {
        let hash = value.utf8.reduce(2_166_136_261) { partial, byte in
            (partial ^ Int(byte)) &* 16_777_619
        }
        return hash & Int.max
    }
}
