import Foundation


enum BookPageType: String, Codable, CaseIterable, Identifiable {
    case mood
    case diary
    case souvenir
    case rest
    case body
    case fuel
    case weather
    case location
    case quip
    case quotes
    case affirmations
    case aboutYou
    case wonderCompass
    case tarot
    case lore
    /// Older Books stored this as "patreon". Only the stored name is left.
    case creatorNote = "patreon"
    case illustration
    case illuminatedPhoto
    case narrativeOS
    case gossip
    case bookAside
    case note
    case facultyResearch
    case letter
    case supportGuild
    case bookOfYou
    case askTheBook
    case inkrestOfficeHours
    case faeBargain
    case bookFae
    case pactDispatch
    case pactVerdict
    case pactErrand
    case festival
    case twoReadings
    case castBond
    case todaysSky
    case radio
    case bookJump
    case enchantment
    case anchor
    case academyClass
    case elective
    case wickerDare
    case packPage
    case wordNegotiation
    case gamePage
    case calendar
    case helpTips
    case welcome
    case marginsAtlas
    case bookConnections
    case bookRemembered
    case bookNotices
    /// The Neighbours: proposals, name-days, gone-quiet and came-back
    /// letters about the things in the reader's world that have become
    /// somebody. Its own type so it takes its own desk seat instead of
    /// queuing behind the Book's other noticings. See `Neighbours.swift`.
    case neighbours
    case glowInvitation
    case theBleed
    case inventory
    case bindery
    case bookPocket
    case frontMatter
    /// A finished fairy tale, bound whole. The Book only makes one of these
    /// after the fact, when it has worked out that the reader was inside a
    /// shape older than the app is. See `TaleGrammar`.
    case taleBound
    /// An instruction to go and do something, drawn from a practice people
    /// really kept. Distinct from `.enchantment`, which decorates a photograph,
    /// and from `.festival`, which is chained to a date and to the feast
    /// calendar's grief rules. See `docs/spells-plan.md`.
    case spell
    /// A recipe from the Kitchen: somebody's, set down by hand, with the
    /// reader's Made it / Made it badly / Not yet. See `Kitchen.swift`.
    case recipe
    /// The unprompted door. It exists only when the reader opens it by hand,
    /// but after Keep it is a full member of the archive and all of the Book's
    /// memory, narrative, Cast, braid, and binding systems may meet it.
    case plainPage

    var id: String { rawValue }

    /// The Book's noticing leaves, which open, read and answer the same way.
    /// `.neighbours` only differs on the desk, where it has its own seat.
    var isNoticeLeaf: Bool { self == .bookNotices || self == .neighbours }

    static func legacyCompatible(rawValue: String) -> BookPageType? {
        rawValue == "castMember" ? .illustration : Self(rawValue: rawValue)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        guard let type = Self.legacyCompatible(rawValue: rawValue) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown book page type: \(rawValue)"
            )
        }
        self = type
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var title: String {
        switch self {
        case .mood:
            return "Inner Weather"
        case .diary:
            return "Ink for Today"
        case .souvenir:
            return "One-Sentence Souvenir"
        case .rest:
            return "Center Page"
        case .body:
            return "What the Body Knows"
        case .fuel:
            return "The Little Furnace"
        case .weather:
            return "What the Sky Is Doing"
        case .location:
            return "Where the World Put You"
        case .quip:
            return "A Loose Remark"
        case .quotes:
            return "A Quote to Keep"
        case .affirmations:
            return "I Believe"
        case .aboutYou:
            return "About You"
        case .wonderCompass:
            return "From the Wonder Compass Book"
        case .tarot:
            return "Tarot Pages"
        case .lore:
            return "From the Deeper Stacks"
        case .creatorNote:
            return "Creator Notes"
        case .illustration:
            return "An Illustration from the Labyrinth of Stories"
        case .illuminatedPhoto:
            return "Illuminated Photos"
        case .narrativeOS:
            return "A Vignette from the Labyrinth"
        case .gossip:
            return "Someone Has Been Talking"
        case .bookAside:
            return "An Aside"
        case .note:
            return "Notes"
        case .facultyResearch:
            return "A Note from the Faculty"
        case .letter:
            return "A Letter Arrived"
        case .supportGuild:
            return "Keep My Lamps Lit"
        case .bookOfYou:
            return "Book of You"
        case .askTheBook:
            return "Let’s Chat"
        case .inkrestOfficeHours:
            return "Dr. Inkrest's Office Hours"
        case .faeBargain:
            return "A Fae Bargain"
        case .bookFae:
            return "A Fae in My Margins"
        case .pactDispatch:
            return "A Pact Dispatch"
        case .pactVerdict:
            return "The Pact War Report"
        case .pactErrand:
            return "A Talisman's Errand"
        case .spell:
            return "A Spell to Work"
        case .recipe:
            return "The Kitchen"
        case .festival:
            return "A Festival of the Wheel"
        case .twoReadings:
            return "The Two Readings"
        case .castBond:
            return "A Turn in the Cast"
        case .todaysSky:
            return "Today's Sky"
        case .radio:
            return "ReEnchanted Radio"
        case .bookJump:
            return "The Page Jumps"
        case .enchantment:
            return "Cast an Enchantment"
        case .anchor:
            return "Outer Stacks"
        case .academyClass:
            return "Rooms with Lessons"
        case .elective:
            return "An Unwritten Elective"
        case .wickerDare:
            return "Wicker's Dares"
        case .packPage:
            return "A New Sheaf"
        case .wordNegotiation:
            return "Word Negotiation"
        case .gamePage:
            return "A Page That Plays Back"
        case .calendar:
            return "An Hour Is Coming"
        case .helpTips:
            return "How I Like to Be Read"
        case .welcome:
            return "I Open"
        case .marginsAtlas:
            return "The Margins Atlas"
        case .bookConnections:
            return "What Keeps Finding What"
        case .bookRemembered:
            return "I Remembered"
        case .bookNotices:
            return "I Notice"
        case .neighbours:
            return "The Neighbours"
        case .glowInvitation:
            return "Spend Belief"
        case .theBleed:
            return "The Bleed"
        case .inventory:
            return "The Inventory"
        case .bindery:
            return "The Bindery"
        case .taleBound:
            return "A Tale, Bound"
        case .bookPocket:
            return "My Pocket"
        case .frontMatter:
            return "The Reader's Sheet"
        case .plainPage:
            return "A Loose Page"
        }
    }

    /// A short line for the reader-facing Belief and Contents lists.
    /// Keep this separate from the curation cadence and internal notes.
    var readerDescription: String {
        switch self {
        case .mood: return "What's the weather doing inside you?"
        case .diary: return "One question about your day. I get to ask."
        case .souvenir: return "Catch one bright thing before it runs off."
        case .rest: return "A soft place to stop and be a person."
        case .body: return "What your body's been up to while you were busy being you."
        case .fuel: return "Tell Dr. Vellum what was on your plate."
        case .weather: return "The sky has been making a scene."
        case .location: return "Where the world found you today."
        case .quip: return "I've got a loose thought in my teeth."
        case .quotes: return "A few words worth keeping warm."
        case .affirmations: return "A thing you might let yourself believe."
        case .aboutYou: return "I want to know something about you."
        case .wonderCompass: return "A scrap from the Wonder Compass, still pointing."
        case .tarot: return "Draw a card or three. Tell me what fits."
        case .lore: return "A rumour from the deeper stacks."
        case .creatorNote: return "A note from the hands that made me."
        case .illustration: return "A picture wandered in from a story."
        case .illuminatedPhoto: return "A photograph, with a little lantern lit inside."
        case .narrativeOS: return "A small story has opened its eye."
        case .gossip: return "Someone has been whispering in the margins."
        case .bookAside: return "I've leaned over to tell you something."
        case .note: return "A student slipped you a note. Slip one back."
        case .facultyResearch: return "The Faculty have been poking at a mystery."
        case .letter: return "Someone at the Academy's written to you."
        case .supportGuild: return "Dr. Vellum and Dr. Inkrest are comparing notes."
        case .bookOfYou: return "I braid the day you lived into a chapter you can keep."
        case .askTheBook: return "Ask away. I'm listening with both covers."
        case .inkrestOfficeHours: return "Dr Inkrest has left the office door ajar."
        case .faeBargain: return "The fae are offering something. Read the small print."
        case .bookFae: return "One of the Fae wants a word with you."
        case .pactDispatch: return "News from the Pact, delivered at a trot."
        case .pactVerdict: return "I've weighed the Pact's latest trouble."
        case .pactErrand: return "A talisman wants you to go somewhere."
        case .spell: return "A little bit of old magic to try where you live."
        case .recipe: return "Someone's kitchen wisdom, flour on the page."
        case .festival: return "The turning year has put on its bright clothes."
        case .twoReadings: return "Two of the Cast read your Pages. They disagree."
        case .castBond: return "Who's made friends and who's fallen out."
        case .todaysSky: return "Where the Moon's got to and what the stars are up to."
        case .radio: return "Tune in to the Academy. Music, gossip and the odd interruption."
        case .bookJump: return "Step inside another book. Bring me something back."
        case .enchantment: return "Give me a photograph. Pick a spell."
        case .anchor: return "A place you know is close enough to tug at my sleeve."
        case .academyClass: return "The Academy has opened a classroom."
        case .elective: return "Someone's got a little job for you out in the world."
        case .wickerDare: return "Wicker's got an idea. He's grinning, which is usually a bad sign."
        case .packPage: return "Extra Pages from the packs you've tucked inside me."
        case .wordNegotiation: return "A word wants a new meaning. You get to decide."
        case .gamePage: return "This page may play back. Keep your fingers ready."
        case .calendar: return "The dates on your calendar have got into my margins."
        case .helpTips: return "I explain my peculiar habits."
        case .welcome: return "I open my covers and make room."
        case .marginsAtlas: return "See which of your Pages have grown close."
        case .bookConnections: return "Two Pages you kept. Look where they touch."
        case .bookRemembered: return "An old Page has come looking for you."
        case .bookNotices: return "Something keeps turning up in your Pages."
        case .neighbours: return "The trees, stones and other somebodies you've named."
        case .glowInvitation: return "Give Belief to someone or something you'd like to see more often."
        case .theBleed: return "The Academy newspaper is rustling with the latest trouble."
        case .inventory: return "Your gifts, finds and things you got off the Goblins."
        case .bindery: return "Gather your Pages into a book to read, share or print."
        case .taleBound: return "A whole tale, caught and bound after the fact."
        case .bookPocket: return "A small pocket for things worth carrying."
        case .frontMatter: return "Your Belief, your role and how the fight with the Curse is going."
        case .plainPage: return "An empty page, waiting for your hand."
        }
    }

    var shortTitle: String {
        switch self {
        case .mood:
            return "Weather"
        case .diary:
            return "Journal"
        case .souvenir:
            return "Souvenir"
        case .rest:
            return "Rest"
        case .body:
            return "Body"
        case .fuel:
            return "Fuel"
        case .weather:
            return "Weather"
        case .location:
            return "Place"
        case .quip:
            return "Quip"
        case .quotes:
            return "Quote"
        case .affirmations:
            return "Believing"
        case .aboutYou:
            return "You"
        case .wonderCompass:
            return "Wonder Book"
        case .tarot:
            return "Tarot"
        case .lore:
            return "Lore"
        case .creatorNote:
            return "Notes"
        case .illustration:
            return "Illustration"
        case .illuminatedPhoto:
            return "Illuminated"
        case .narrativeOS:
            return "Vignette"
        case .gossip:
            return "Gossip"
        case .bookAside:
            return "Aside"
        case .note:
            return "Note"
        case .facultyResearch:
            return "Research"
        case .letter:
            return "Letter"
        case .supportGuild:
            return "Guild"
        case .bookOfYou:
            return "Braid"
        case .askTheBook:
            return "Chat"
        case .inkrestOfficeHours:
            return "Office Hours"
        case .faeBargain:
            return "Bargain"
        case .bookFae:
            return "Book Fae"
        case .pactDispatch:
            return "Dispatch"
        case .pactVerdict:
            return "Reading"
        case .pactErrand:
            return "Errand"
        case .spell:
            return "Spell"
        case .recipe:
            return "Recipe"
        case .festival:
            return "Festival"
        case .twoReadings:
            return "Readings"
        case .castBond:
            return "Cast"
        case .todaysSky:
            return "Sky"
        case .radio:
            return "Radio"
        case .bookJump:
            return "Jump"
        case .enchantment:
            return "Spell"
        case .anchor:
            return "Anchor"
        case .academyClass:
            return "Class"
        case .elective:
            return "Elective"
        case .wickerDare:
            return "Dare"
        case .packPage:
            return "Pack"
        case .wordNegotiation:
            return "Word"
        case .gamePage:
            return "Game"
        case .calendar:
            return "Hour"
        case .helpTips:
            return "My Habits"
        case .welcome:
            return "I Open"
        case .marginsAtlas:
            return "Atlas"
        case .bookConnections:
            return "Connections"
        case .bookRemembered:
            return "Remembered"
        case .bookNotices:
            return "Notices"
        case .neighbours:
            return "Neighbours"
        case .glowInvitation:
            return "Belief"
        case .theBleed:
            return "Bleed"
        case .inventory:
            return "Inventory"
        case .bindery:
            return "Bindery"
        case .taleBound:
            return "Tale"
        case .bookPocket:
            return "Pocket"
        case .frontMatter:
            return "Reader's Sheet"
        case .plainPage:
            return "Loose"
        }
    }

    var symbolName: String {
        switch self {
        case .mood:
            return "cloud.sun"
        case .diary:
            return "book.pages"
        case .souvenir:
            return "quote.opening"
        case .rest:
            return "moon.stars"
        case .body:
            return "figure.mind.and.body"
        case .fuel:
            return "fork.knife"
        case .weather:
            return "cloud.rain"
        case .location:
            return "map"
        case .quip:
            return "sparkles"
        case .quotes:
            return "quote.bubble"
        case .affirmations:
            return "heart.text.square"
        case .aboutYou:
            return "person.text.rectangle"
        case .wonderCompass:
            return "safari"
        case .tarot:
            return "rectangle.stack.fill"
        case .lore:
            return "books.vertical"
        case .creatorNote:
            return "shippingbox"
        case .illustration:
            return "photo.artframe"
        case .illuminatedPhoto:
            return "photo.on.rectangle.angled"
        case .narrativeOS:
            return "point.3.connected.trianglepath.dotted"
        case .gossip:
            return "bubble.left.and.text.bubble.right"
        case .bookAside:
            return "text.book.closed"
        case .note:
            return "note.text"
        case .facultyResearch:
            return "doc.text.magnifyingglass"
        case .letter:
            return "envelope.open"
        case .supportGuild:
            return "cross.case"
        case .bookOfYou:
            return "book.closed"
        case .askTheBook:
            return "text.bubble"
        case .inkrestOfficeHours:
            return "lamp.desk"
        case .faeBargain:
            return "hands.sparkles"
        case .bookFae:
            return "wand.and.stars"
        case .pactDispatch:
            return "flag.2.crossed"
        case .pactVerdict:
            return "scalemass"
        case .pactErrand:
            return "figure.walk"
        case .spell:
            return "sparkles"
        case .recipe:
            return "fork.knife.circle"
        case .festival:
            return "moon.stars.fill"
        case .twoReadings:
            return "person.2.fill"
        case .castBond:
            return "person.2.wave.2"
        case .todaysSky:
            return "moon.stars"
        case .radio:
            return "radio"
        case .bookJump:
            return "book.closed.fill"
        case .enchantment:
            return "wand.and.sparkles"
        case .anchor:
            return "mappin.and.ellipse"
        case .academyClass:
            return "graduationcap"
        case .elective:
            return "envelope.badge"
        case .wickerDare:
            return "flame"
        case .packPage:
            return "puzzlepiece.extension"
        case .wordNegotiation:
            return "textformat.abc.dottedunderline"
        case .gamePage:
            return "gamecontroller"
        case .calendar:
            return "calendar"
        case .helpTips:
            return "questionmark.circle"
        case .welcome:
            return "sparkles.rectangle.stack"
        case .marginsAtlas:
            return "point.3.filled.connected.trianglepath.dotted"
        case .bookConnections:
            return "sparkles.rectangle.stack"
        case .bookRemembered:
            return "clock.arrow.circlepath"
        case .bookNotices:
            return "sparkle.magnifyingglass"
        case .neighbours:
            return "house.and.flag"
        case .glowInvitation:
            return "sparkle"
        case .theBleed:
            return "newspaper"
        case .inventory:
            return "shippingbox.fill"
        case .bindery:
            return "books.vertical.fill"
        case .taleBound:
            return "book.closed.circle.fill"
        case .bookPocket:
            return "bag.fill"
        case .frontMatter:
            return "text.book.closed.fill"
        case .plainPage:
            return "square.and.pencil"
        }
    }

    /// What the writing box at the bottom of this Page is actually for.
    ///
    /// Nearly every Page ends in the same text field, and for a long time that
    /// field said "Margin note / Add one true thing I should keep" no matter
    /// what the Page above it had just asked for. A reader who opened a Dare, a
    /// Fuel Log, and a Word Negotiation got the same shrug three times and had
    /// to guess. This names the job on every single Page.
    ///
    /// Rules for writing one: say the actual action, in the Book's mouth, in
    /// words a tired person can follow on the first read. No permission padding,
    /// no oracle fog, no "if one arrives". A Page-authored `placeholder` in
    /// metadata still wins over this: it can be more specific because it knows
    /// the particular dare, feast, or question.
    var marginAsk: (label: String, placeholder: String) {
        switch self {
        case .mood:
            return ("How you feel", "One sentence about how today feels.")
        case .diary:
            return ("Your answer", "One sentence: what happened today?")
        case .souvenir:
            return ("What you want to remember", "One sentence about the thing from today you'd rather not lose.")
        case .rest:
            return ("A note", "One sentence you want to leave here.")
        case .body:
            return ("What you feel", "One sentence: where in your body is it?")
        case .fuel:
            return ("What fed you", "One sentence about what fed you today. Crumbs count.")
        case .weather:
            return ("The sky", "Look outside. One sentence about what the sky is doing.")
        case .location:
            return ("This place", "One sentence only somebody standing there would know.")
        case .quip:
            return ("What you think", "One sentence about what surprised you.")
        case .quotes:
            return ("Why this line", "One sentence: why this line?")
        case .affirmations:
            return ("Write over me", "Cross my line out if it's wrong, and put the truer one underneath in one sentence.")
        case .aboutYou:
            return ("Your answer", "Answer it in one sentence. I'll keep it.")
        case .wonderCompass:
            return ("What you brought back", "One sentence with the detail you brought back.")
        case .tarot:
            return ("Your reading", "One sentence: what lands, or what misses. Cards can take an argument.")
        case .lore:
            return ("What caught", "One sentence you want to remember, or one question.")
        case .creatorNote:
            return ("Write back", "Write back in one sentence.")
        case .illustration:
            return ("What you saw", "One sentence about what's happening in the picture. Your version.")
        case .illuminatedPhoto:
            return ("Behind the photo", "One sentence about what was going on just outside the frame.")
        case .narrativeOS:
            return ("Your note", "One sentence about what happened when you tried it.")
        case .gossip:
            return ("What you think", "One sentence: whose side are you on?")
        case .bookAside:
            return ("Your reply", "One sentence back to me.")
        case .note:
            return ("Your reply", "Write them one sentence back. They'll remember it.")
        case .facultyResearch:
            return ("Correct their notes", "One sentence that puts their notes right.")
        case .letter:
            return ("Your reply", "One sentence you'd like to tell them.")
        case .supportGuild:
            return ("Your reply", "One sentence about what they missed.")
        case .bookOfYou:
            return ("What I missed", "One sentence about what really happened.")
        case .askTheBook:
            return ("Your words", "One sentence at a time. Tell me, ask me, or argue.")
        case .inkrestOfficeHours:
            return ("Your answer", "One sentence for Inkrest about how it went. He'll pretend not to care.")
        case .faeBargain:
            return ("Terms", "Your terms in one exact sentence. The Fae hold the words, not what you meant.")
        case .bookFae:
            return ("Your terms", "One sentence: what you want and what you'll give. Mind every word.")
        case .pactDispatch:
            return ("Your margin note", "One sentence about what you make of the news.")
        case .pactVerdict:
            return ("Your ruling", "One sentence naming the reading the words prove.")
        case .pactErrand:
            return ("What happened", "One sentence about what you did.")
        case .spell:
            return ("What happened", "You did the thing. One sentence about what you came back with.")
        case .recipe:
            return ("The meal", "One sentence about how it smelled, or who ate it.")
        case .festival:
            return ("What you kept", "One sentence about the bit of the feast that reached your real day.")
        case .twoReadings:
            return ("Your ruling", "One sentence: who read the line right?")
        case .castBond:
            return ("Your reading", "One sentence about what changed between them.")
        case .todaysSky:
            return ("What you saw", "One sentence about what you saw in the sky.")
        case .radio:
            return ("After the song", "One sentence about what changed in the room while it played.")
        case .bookJump:
            return ("What you remember", "One sentence about the part that stayed with you.")
        case .enchantment:
            return ("The plain photo", "One plain sentence about the photograph, before I put the spell on.")
        case .anchor:
            return ("Your mark", "One sentence you know about this place.")
        case .academyClass:
            return ("Your classwork", "Do what they set, then one sentence about what happened.")
        case .elective:
            return ("What happened", "One sentence about what you tried.")
        case .wickerDare:
            return ("Tell Wicker", "One sentence for Wicker: what you did, or why you didn't.")
        case .packPage:
            return ("Answer the Page", "One sentence for whatever this Page just asked.")
        case .wordNegotiation:
            return ("Your meaning", "One sentence: what does this word mean to you?")
        case .gamePage:
            return ("After the game", "One sentence you want to keep from the run.")
        case .calendar:
            return ("Before / after", "One sentence: what you hope for, or afterwards, what happened.")
        case .helpTips:
            return ("How it went", "One sentence about what worked or what I should change.")
        case .welcome:
            return ("First mark", "One sentence you'd like me to know.")
        case .marginsAtlas:
            return ("Correct the map", "One sentence about the connection that's wrong or missing.")
        case .bookConnections:
            return ("What you think", "One sentence: do these belong together?")
        case .bookRemembered:
            return ("Reading it now", "One sentence about this page, read today.")
        case .bookNotices:
            return ("Your answer", "One sentence: did I get this right?")
        case .neighbours:
            return ("Your answer", "One sentence: how's it doing?")
        case .glowInvitation:
            return ("Your choice", "One sentence: more of what, or less of what?")
        case .theBleed:
            return ("Letters to the Editor", "One sentence to Penny. The next paper prints it.")
        case .inventory:
            return ("Pick one", "One sentence about the thing you'd use.")
        case .bindery:
            return ("First line", "Write the sentence that should open this chapter.")
        case .taleBound:
            return ("After the tale", "One sentence about what this tale got right or left out.")
        case .bookPocket:
            return ("This scrap", "One sentence about what this scrap reminds you of.")
        case .frontMatter:
            return ("Correct me", "One sentence that corrects me. I'll keep it with your sheet.")
        case .plainPage:
            return ("Write", "One sentence. Anything at all. Nobody asked you for this one.")
        }
    }

    /// What the Book says when the reader opens this kind of Page by hand.
    ///
    /// A hand-opened Page used to print the source's catalogue note twice — once
    /// as the deck, once as the body — and then admit, in provenance type, that
    /// it had been "opened directly from the Glow menu." The rising-Pages format
    /// shows all of those lines at once, so a reader who went and fetched the
    /// Grey Page read "Threatens living memory, never the raw archive" twice and
    /// a menu receipt underneath. Registry notes are index copy: they describe a
    /// source to somebody choosing between sources. They are not the Book
    /// speaking to the reader who just opened it.
    ///
    /// Rules for writing one: `deck` names what this Page is for; `body` is what
    /// the Book *does* with it. Never the same sentence twice, never a claim
    /// about words that aren't on the page yet (a hand-opened Page has no
    /// occasion of its own), never a sentence that reverses itself.
    var handOpened: (deck: String, body: String) {
        switch self {
        case .mood:
            return ("What's the weather in you?", "Name it. I put a pin in today's sky.")
        case .diary:
            return ("What bit of today is still following you?", "Put it here. I keep your words as you left them.")
        case .souvenir:
            return ("Catch one bit of today.", "Quick. Before it wriggles under the furniture.")
        case .rest:
            return ("Nothing to do here.", "Sit. I'll guard the door.")
        case .body:
            return ("How does your body feel?", "Tell me where you feel it.")
        case .fuel:
            return ("What did you eat or drink?", "You can put medicine here too.")
        case .weather:
            return ("Stick your nose outside.", "Tell me what the sky is doing. I put it beside the day.")
        case .location:
            return ("Where did your feet go?", "Bring me the detail you only get by standing there.")
        case .quip:
            return ("I found a peculiar fact.", "Poke it. It might squeak.")
        case .quotes:
            return ("A borrowed line.", "If it hooks you, keep it. If not, throw it back.")
        case .affirmations:
            return ("What do you believe that you've never said out loud?", "Write it here. If it turns out false, cross it out. Paper can take it.")
        case .aboutYou:
            return ("What do I keep getting wrong about you?", "Tell me. I’ll change my notes.")
        case .wonderCompass:
            return ("I have an errand.", "Take a look. Tell me what happens if you try it.")
        case .tarot:
            return ("A card from all seventy-eight.", "I shuffle on this device. Tell me where the card is wrong.")
        case .lore:
            return ("The Labyrinth keeps loose scraps here.", "Rooms, people, old rows. Take what catches.")
        case .creatorNote:
            return ("An old shop.", "Nothing new comes in. The old pages are still inside.")
        case .illustration:
            return ("Look.", "That's the whole job of this Page.")
        case .illuminatedPhoto:
            return ("Give me a photograph.", "I want to gild it and scribble round the edges.")
        case .narrativeOS:
            return ("I want to try something with you.", "Here’s the idea. Tell me what you think.")
        case .gossip:
            return ("This is where the whispers land.", "The cast doesn't hold still when you shut me.")
        case .bookAside:
            return ("Psst.", "I tried to keep this to myself. I failed.")
        case .note:
            return ("Somebody pushed a note under the cover.", "Open it. Write back if your fingers itch.")
        case .facultyResearch:
            return ("The faculty have been nosing through the records.", "They brought their working. Check it.")
        case .letter:
            return ("A letter. For you.", "Read it. Scrawl back. A line is a letter.")
        case .supportGuild:
            return ("They're arguing about you in the back room.", "I left the door open.")
        case .bookOfYou:
            return ("I plait today from what you kept.", "Check the braid. Tug the bit I got wrong.")
        case .askTheBook:
            return ("Let's talk.", "About anything. If it's about you, I only look where I'm allowed, and I leave the Pages I used sticking out.")
        case .inkrestOfficeHours:
            return ("Dr. Inkrest has left the lamp on.", "He asks one question. He can wait.")
        case .faeBargain:
            return ("A Fae gave first. It wants a return.", "Nothing bites until you open it. Sweep it away and it goes.")
        case .bookFae:
            return ("Mind your nouns. A Fae is listening.", "Say what you mean. It'll use every word.")
        case .pactDispatch:
            return ("News from the Pact War.", "A shelf changed hands. Or a door. Read.")
        case .pactVerdict:
            return ("They're fighting over a word.", "You rule. I ink it in.")
        case .pactErrand:
            return ("The Pact wants you outside.", "Do it or don't. If you do, bring proof.")
        case .spell:
            return ("I've got a spell for you.", "It's old, and it comes with a rule. Keep the rule.")
        case .recipe:
            return ("I've got a recipe for you.", "Somebody wrote this down so it wouldn't get lost. Make it, and it won't.")
        case .festival:
            return ("The world is having a feast.", "I found whose. I found a way in.")
        case .twoReadings:
            return ("They both read your line. They disagree.", "Good. I refuse to settle it.")
        case .castBond:
            return ("Two of them have been up to something behind my back.", "A friendship. A feud. Let's go and see.")
        case .todaysSky:
            return ("Look up.", "I brought the moon, the sun, and the next excuse to go outside.")
        case .radio:
            return ("The Academy is on the air.", "Turn the dial. The next Pages may hear it.")
        case .bookJump:
            return ("An old book has left a door open.", "In. One beat. Out with a souvenir.")
        case .enchantment:
            return ("A photograph wants a spell.", "Choose one. Give me the picture. Stand back.")
        case .anchor:
            return ("A real place with a room caught behind it.", "I look at where you're once, when you tap. Stand near enough and the room opens.")
        case .academyClass:
            return ("The bell is real. The class is now.", "Go in. Do what they set. Leave when it ends.")
        case .elective:
            return ("Somebody has something to ask you.", "Read it. Keeping the Page is how you say yes.")
        case .wickerDare:
            return ("Wicker dares you.", "Do it or fling it back at him. He likes both.")
        case .packPage:
            return ("This Page came in with a folio you installed.", "A game, a ritual, a tool. Whatever that pack carried in with it.")
        case .wordNegotiation:
            return ("A word is kicking the skirting board.", "It wants a meaning. Yours wins.")
        case .gamePage:
            return ("Play this.", "Your kept sentences are the ground under it.")
        case .calendar:
            return ("An hour is coming.", "Tell it what you want. Afterwards, tell me what it did.")
        case .helpTips:
            return ("I learned a trick.", "Here. Try it today.")
        case .welcome:
            return ("Here is where you came in.", "Your first answers are still pressed between the Pages.")
        case .marginsAtlas:
            return ("I drew the strings.", "People, cast, Belief. Point at the wrong ones.")
        case .bookConnections:
            return ("I joined two different things.", "The two Pages underneath show you why.")
        case .bookRemembered:
            return ("I brought an old page back.", "See what you think of it now.")
        case .bookNotices:
            return ("Nothing's jumped out at me yet.", "When something keeps coming back in your Pages, I'll show you here.")
        case .neighbours:
            return ("Nobody's moved in yet.", "When something in your days starts acting like somebody, I'll ask if it gets a page.")
        case .glowInvitation:
            return ("Your Belief wants somewhere to go.", "Give it to what you want more of. Take it from what's gone too loud. Taking never deletes a thing, it just lets it rest.")
        case .theBleed:
            return ("The paper came. It's still warm.", "My daily edition. Penny prints it morning and evening. Read it, keep it, or bind its PDF. Write in the margin for Penny.")
        case .inventory:
            return ("Turn out the pockets.", "Gifts, wares, folios, bound things. Some are fidgeting.")
        case .bindery:
            return ("These Pages want thread.", "The Bleed for a day. An issue for a week. A month, a season, a year under bigger covers. Choose an edition to read, keep, or share.")
        case .bookPocket:
            return ("I have things in my pocket.", "I'm turning it inside out. Mind the crumbs.")
        case .frontMatter:
            return ("Here's your sheet.", "Everything you are in here, on one Page. Cross out what I got wrong.")
        case .taleBound:
            return ("You were in a fairy tale.", "I saw the shape afterwards. Here it is, bound.")
        case .plainPage:
            return ("A blank page.", "Write what you like. I’ll keep your words.")
        }
    }
}

enum BookPageOrigin: String, Codable, Equatable {
    case userAuthored
    case generated
    case imported
    case simulated
}

enum BookPagePrivacy: String, Codable, Equatable {
    case privateLocal
    case localSensitive
    case publicReference
}

enum BookPageIntent: String, Codable, Equatable {
    case capture
    case reflect
    case rest
    case braid
    case importReference
    case resurface
    case simulate
}

enum BookPageRenderStyle: String, Codable, Equatable {
    case promptCard
    case gentleTranslation
    case quoteCard
    case loreLetter
    case illustrationPlate
    case illuminatedPhoto
    case graphEvent
    /// A beat of the Academy's own business, dramatised: one place, one turn,
    /// and a closing image that is never explained. Distinct from `graphEvent`,
    /// which reports that something happened.
    case witnessedScene
    case archiveReturn
    case tarotReading
}

struct BookPagePayload: Codable, Equatable {
    var headline: String
    var body: String
    var metadata: [String: String]

    init(headline: String, body: String, metadata: [String: String] = [:]) {
        self.headline = headline
        self.body = body
        self.metadata = metadata
    }
}

struct BookPageSource: Codable, Identifiable, Equatable {
    var id: String
    var type: BookPageType
    var title: String
    var shortTitle: String
    var symbolName: String
    var origin: BookPageOrigin
    var privacy: BookPagePrivacy
    var isActive: Bool
    var cadence: String
    var note: String

    /// A reader-facing line for this particular source. Most sources can use
    /// their page type's description; shared types get a line for their own door.
    var readerDescription: String {
        switch id {
        case "weekly-issue": return "I've gathered the week into a small issue to keep."
        case "the-grimoire": return "I'm keeping the rules your days keep teaching me."
        case "the-bestiary": return "I'm learning the names of the living things in your photos."
        case GazetteerGapPageSourceAdapter.sourceID: return "I'm marking the kinds of places we haven't wandered into."
        case BookFoundGiftEngine.sourceID: return "I've found a gift waiting beyond the casement."
        case BookFoundGiftEngine.jSpaceSourceID: return "I've found a gift tucked into J-space."
        case "book-reenchantment-director": return "I'm tending the long story of your Book."
        case BookPageSourceRegistry.wonderCompassSourceID: return "I've brought a page from the Wonder Compass."
        case BookPageSourceRegistry.wonderCompassNoticeSourceID: return "The Compass has noticed something you might have missed."
        case BookPageSourceRegistry.wonderCompassPlayfulMissionSourceID: return "The Compass has a small, curious thing for you to try."
        case "first-door-origin": return "I've left an inscription to show where our story begins."
        case "first-door-apprenticeship": return "I'm learning alongside you, one small lesson at a time."
        case "local-brain-awake": return "I've woken a little thinking room in the stacks."
        case ReadersWearPageSourceAdapter.sourceID: return "I'm noticing which of my pages you keep opening."
        default: return type.readerDescription
        }
    }

    /// The title without its own trailing "Page", for sentences that say
    /// "Pages" themselves: "Letter Page" must not become "Letter Page Pages".
    var kindName: String { Self.kindName(from: title) }

    static func kindName(from title: String) -> String {
        for suffix in [" Pages", " Page"] where title.hasSuffix(suffix) {
            return String(title.dropLast(suffix.count))
        }
        return title
    }

    /// A few adapters share a broad Page type but open a very different door.
    /// Their open-leaf copy belongs to the source, not the type catalogue.
    var handOpened: (deck: String, body: String) {
        switch id {
        case "bookshop-preview":
            return ("A goblin shop squeezed between the Pages.", "The stalls wriggle about. The folio shelf stays put.")
        case "grey-page-threat":
            return ("The Grey eats what you stop seeing.", "It can make me forget a Page. It can't eat the Page itself. That's still down in the Stacks.")
        case "world-event-door":
            return ("Sometimes the whole Book changes its rules.", "When it does, you'll find it here. Today nothing's changing.")
        case "quillquarium-choosing":
            return ("Pens choose back in the Quillquarium.", "Mine is watching your hand. It'll jump when it knows how to disagree with you.")
        // Opened by hand with nothing in them yet. Each says honestly what
        // will be here, instead of asking "Did I get it right?" about nothing.
        case "the-book-notices":
            return ("Nothing's jumped out at me yet.", "When something keeps coming back in your Pages, I'll show you here, with the Pages, so you can tell me if I'm wrong.")
        case "the-book-remembered":
            return ("Nothing's old enough yet.", "When you've kept Pages for a while, I'll bring an old one back on a day that's like it.")
        case "the-grimoire":
            return ("You haven't taught me a rule yet.", "When the same two things keep turning up together in your days, like rain and long walks, I write it down here as one of your rules.")
        case "the-bestiary":
            return ("I haven't found anything alive in your photos yet.", "Give me a photo with a bird or a dog or a weed in it. I'll find out what people have always said about it.")
        case "the-wear":
            return ("You haven't worn me in anywhere yet.", "Some of my Pages get opened more than others. When I can feel where you keep going, I'll show you.")
        case "the-map-gaps":
            return ("My map hasn't got any holes yet.", "When there's a kind of place you never write from, I'll tell you. Then you can go and see what's there.")
        default:
            return type.handOpened
        }
    }
}

enum BookPageSourceRegistry {
    static let wonderCompassSourceID = "wonder-compass"
    static let wonderCompassNoticeSourceID = "wonder-compass-notice"
    static let wonderCompassPlayfulMissionSourceID = "wonder-compass-playful-mission"

    static let sources: [BookPageSource] = [
        BookPageSource(
            id: "the-inventory",
            type: .inventory,
            title: "The Inventory",
            shortTitle: "Inventory",
            symbolName: "shippingbox.fill",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "always available; rises when something changes",
            note: "Fae gifts, Goblin wares, bound objects, and installed folios."
        ),
        BookPageSource(
            id: "bindery-call",
            type: .bindery,
            title: "The Bindery",
            shortTitle: "Bindery",
            symbolName: "books.vertical.fill",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "at the turn of a month, when the last one is ready to bind",
            note: "Sews a finished month into a chapter you can keep, share, or print."
        ),
        BookPageSource(
            id: "weekly-issue",
            type: .bindery,
            title: "Weekly Issue",
            shortTitle: "Issue",
            symbolName: "doc.richtext",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "weekly, once the week has closed",
            note: "Gathers the most recently completed week into a small issue you can keep or share."
        ),
        BookPageSource(
            id: "inner-weather",
            type: .mood,
            title: "Inner Weather",
            shortTitle: "Mood",
            symbolName: "cloud.sun",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "daily",
            note: "Named by you."
        ),
        BookPageSource(
            id: "diary-page",
            type: .diary,
            title: "Journal Page",
            shortTitle: "Journal",
            symbolName: "book.pages",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "usually in the evening; always available by hand",
            note: "One semantically aware question from me, with occasional questions from the cast."
        ),
        BookPageSource(
            id: "plain-page",
            type: .plainPage,
            title: "Plain Page",
            shortTitle: "Plain",
            symbolName: "square.and.pencil",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "manual",
            note: "Write anything. I don't ask first. I remember after."
        ),
        BookPageSource(
            id: "one-sentence-souvenir",
            type: .souvenir,
            title: "One-Sentence Souvenir",
            shortTitle: "Souvenir",
            symbolName: "quote.opening",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "evening",
            note: "A moment worth keeping."
        ),
        BookPageSource(
            id: "center-page",
            type: .rest,
            title: "Center Page",
            shortTitle: "Rest",
            symbolName: "moon.stars",
            // The Center Page's body is written by the Book. A reader may add
            // a margin note, but keeping the Page does not make the essay
            // theirs.
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "as needed",
            note: "A quiet middle to sit in."
        ),
        BookPageSource(
            id: "book-of-you",
            type: .bookOfYou,
            title: "Book of You",
            shortTitle: "Braid",
            symbolName: "book.closed",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "daily",
            note: "Today, braided."
        ),
        BookPageSource(
            id: "ask-the-book",
            type: .askTheBook,
            title: "Let’s Chat",
            shortTitle: "Chat",
            symbolName: "text.bubble",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "manual",
            note: "Talk with me about anything. It stays on your phone."
        ),
        BookPageSource(
            id: "cast-enchantment",
            type: .enchantment,
            title: "Cast an Enchantment",
            shortTitle: "Spell",
            symbolName: "wand.and.sparkles",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "manual",
            note: "Choose a spell, add a real photo, and keep the illuminated result."
        ),
        BookPageSource(
            id: "outer-stacks-anchor",
            type: .anchor,
            title: "Outer Stacks",
            shortTitle: "Anchor",
            symbolName: "mappin.and.ellipse",
            origin: .generated,
            privacy: .localSensitive,
            isActive: true,
            cadence: "nearby",
            note: "Opens when a known Anchor is close enough to light."
        ),
        BookPageSource(
            id: "narrative-os",
            type: .narrativeOS,
            title: "Vignette",
            shortTitle: "Vignette",
            symbolName: "point.3.connected.trianglepath.dotted",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "simulation",
            note: "Characters, belief, threads."
        ),
        BookPageSource(
            id: "margins-atlas",
            type: .marginsAtlas,
            title: "The Margins Atlas",
            shortTitle: "Atlas",
            symbolName: "point.3.filled.connected.trianglepath.dotted",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "whenever the threads thicken",
            note: "The Loom and the Constellation, drawn from relationships and Belief."
        ),
        BookPageSource(
            id: "book-connections",
            type: .bookConnections,
            title: "What Keeps Finding What",
            shortTitle: "Threads",
            symbolName: "sparkles.rectangle.stack",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when two different things keep meeting",
            note: "Two kept Pages, the exact line I see, and the evidence underneath. A word repeating itself doesn't count."
        ),
        BookPageSource(
            id: "the-book-remembered",
            type: .bookRemembered,
            title: "I Remembered",
            shortTitle: "Remembered",
            symbolName: "clock.arrow.circlepath",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when today wakes an old Page",
            note: "I bring back an old kept Page when something today matches it. I say what matched."
        ),
        BookPageSource(
            id: "the-book-notices",
            type: .bookNotices,
            title: "I Notice",
            shortTitle: "Notices",
            symbolName: "sparkle.magnifyingglass",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when patterns gather",
            note: "I surface literary patterns, absences, living Beliefs, and duration."
        ),
        // Must stay *after* "the-book-notices". `source(for: .bookNotices)`
        // returns the first source declared with that type, so putting a second
        // one ahead of it silently reassigns the Notices adapter's own source.
        BookPageSource(
            id: "the-grimoire",
            type: .bookNotices,
            title: "Your Own Rules",
            shortTitle: "Rules",
            symbolName: "text.book.closed",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "rarely, and only once a thing has happened enough times to be worth saying",
            note: "The private laws I've worked out about your life, with the days they rest on and what would make me take them back."
        ),
        // Same rule as "the-grimoire" above: after "the-book-notices", or it
        // silently steals the Notices adapter's own source.
        BookPageSource(
            id: "the-bestiary",
            type: .bookNotices,
            title: "What's Alive Around You",
            shortTitle: "Bestiary",
            symbolName: "pawprint",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when something turns up for the first time, comes back, stops coming, or I want you to go and find one",
            note: "Everything alive I've found in your photographs, what people have always said about it, and the occasional errand."
        ),
        // Same rule again: after "the-book-notices". This one is the Book
        // reading its own paper rather than the reader's life, and it is the
        // only evidence in here that nobody asked for.
        BookPageSource(
            id: ReadersWearPageSourceAdapter.sourceID,
            type: .bookNotices,
            title: "Where You Go In Me",
            shortTitle: "The Wear",
            symbolName: "hand.draw",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when a fold parts, a spine takes a shape, a worn part of me goes quiet, or I want you somewhere you've never been",
            note: "The marks your own reading leaves on me: which gatherings you have cut open, which ones you keep going back to, and which are still folded shut."
        ),
        BookPageSource(
            id: Neighbours.sourceID,
            type: .neighbours,
            title: "The Neighbours",
            shortTitle: "Neighbours",
            symbolName: "house.and.flag",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when something in your days turns into somebody, has a name-day, goes quiet or comes back",
            note: "The trees, stones, birds and doorways you've made into somebody, and what's happened to them since."
        ),
        // Still after "the-book-notices". This one looks at the map rather than
        // the paper, and it is the only source in the Book that can check its
        // own errand without being told the answer.
        BookPageSource(
            id: GazetteerGapPageSourceAdapter.sourceID,
            type: .bookNotices,
            title: "Where My Map Stops",
            shortTitle: "Map Gaps",
            symbolName: "point.topleft.down.curvedto.point.bottomright.up",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "rarely, and only one errand at a time, until you have gone",
            note: "The shapes of place my map has none of, measured against your own map rather than anybody else's, and what happens when you go."
        ),
        BookPageSource(
            id: BookFoundGiftEngine.sourceID,
            type: .bookNotices,
            title: "Found Beyond the Casement",
            shortTitle: "Found for You",
            symbolName: "safari.fill",
            origin: .imported,
            privacy: .publicReference,
            isActive: false,
            cadence: "occasionally, when the Long Game commissions a broad public-web search",
            note: "A sourced public-web finding selected for the re-enchantment mission. Private Page text is never used as its search query."
        ),
        BookPageSource(
            id: BookFoundGiftEngine.jSpaceSourceID,
            type: .bookNotices,
            title: "Found in J-space",
            shortTitle: "A Strange Gift",
            symbolName: "shippingbox.and.arrow.backward.fill",
            origin: .generated,
            privacy: .privateLocal,
            isActive: false,
            cadence: "occasionally, sharing a fourteen-to-twenty-eight-day irregular window with public-web finds",
            note: "A deterministic fictional artifact from my authored J-space catalog. It uses no network request and no daytime model call."
        ),
        BookPageSource(
            id: "book-reenchantment-director",
            type: .bookNotices,
            title: "My Long Game",
            shortTitle: "A Small Try",
            symbolName: "door.left.hand.open",
            origin: .generated,
            privacy: .privateLocal,
            isActive: false,
            cadence: "event-driven; finite campaigns separated by silence",
            note: "Notices, invites, and proportional real-world experiments chosen by my persistent re-enchantment director."
        ),
        BookPageSource(
            id: "the-book-pocket",
            type: .bookPocket,
            title: "My Pocket",
            shortTitle: "Pocket",
            symbolName: "bag.fill",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when the pocket fills",
            note: "Real fragments pressed loose by meaningful attention, emptied onto the desk now and then."
        ),
        BookPageSource(
            id: "the-front-matter",
            type: .frontMatter,
            title: "The Reader's Sheet",
            shortTitle: "Reader's Sheet",
            symbolName: "person.text.rectangle",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "whenever you open it from Contents; now and then when it changes",
            note: "Your sheet, at the front of me: your Belief, your role, the fight with the Curse, your ribbons, what you're carrying, and everything I hold about you. If I have any of it wrong, write over me."
        ),
        BookPageSource(
            id: "tale-bound",
            type: .taleBound,
            title: "A Tale, Bound",
            shortTitle: "Tale",
            symbolName: "book.closed.circle.fill",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "only when one finishes; rare by nature",
            note: "When receipts I already hold turn out to have made the shape of a fairy tale, I bind it whole and hand it over. I ask nothing back."
        ),
        BookPageSource(
            id: "spend-glow",
            type: .glowInvitation,
            title: "Spend Belief",
            shortTitle: "Belief",
            symbolName: "sparkle",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when the reader's Belief runs high",
            note: "A pressure valve for investing Belief in cast members, page sources, and other living parts of me."
        ),
        BookPageSource(
            id: "the-bleed",
            type: .theBleed,
            title: "The Bleed",
            shortTitle: "Bleed",
            symbolName: "newspaper",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "morning and evening editions",
            note: "Penny Blackletter's daily edition, printed morning and evening. Read, keep, or bind its PDF alongside the Weekly Issue and the longer editions. Optional news clippings name their sources."
        ),
        BookPageSource(
            id: "gossip-page",
            type: .gossip,
            title: "Gossip Page",
            shortTitle: "Gossip",
            symbolName: "bubble.left.and.text.bubble.right",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "four-hour turn",
            note: "What moved while you were elsewhere."
        ),
        BookPageSource(
            id: "book-aside",
            type: .bookAside,
            title: "An Aside",
            shortTitle: "Aside",
            symbolName: "text.book.closed",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "occasionally, when one fictional turn is too good for me to keep to myself",
            note: "I interrupt with my own delighted, worried, or indignant account of what just happened in the fiction."
        ),
        BookPageSource(
            id: "student-notes",
            type: .note,
            title: "Notes",
            shortTitle: "Note",
            symbolName: "note.text",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "passing periods, classes, weather, and relationship turns",
            note: "Quick character notes slipped to you by students, with replies they remember."
        ),
        BookPageSource(
            id: "letter-page",
            type: .letter,
            title: "Letter Page",
            shortTitle: "Letter",
            symbolName: "envelope.open",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "character research",
            note: "NPCs write researched letters through the margins."
        ),
        BookPageSource(
            id: "support-guild",
            type: .supportGuild,
            title: "Support Guild Page",
            shortTitle: "Guild",
            symbolName: "cross.case",
            origin: .generated,
            privacy: .localSensitive,
            isActive: true,
            cadence: "daily synthesis",
            note: "Vellum and Inkrest compare charts."
        ),
        BookPageSource(
            id: "inkrest-office-hours",
            type: .inkrestOfficeHours,
            title: "Dr. Inkrest's Office Hours",
            shortTitle: "Office Hours",
            symbolName: "lamp.desk",
            origin: .generated,
            privacy: .localSensitive,
            isActive: true,
            cadence: "evening",
            note: "A short, distilled narrative-therapy sitting with Dr. Inkrest."
        ),
        BookPageSource(
            id: "fae-bargain",
            type: .faeBargain,
            title: "A Fae Bargain",
            shortTitle: "Bargain",
            symbolName: "hands.sparkles",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "fae",
            note: "A Book Fae gave first. Now a sensory return is owed."
        ),
        BookPageSource(
            id: "book-fae-page",
            type: .bookFae,
            title: "Book Fae Page",
            shortTitle: "Book Fae",
            symbolName: "wand.and.stars",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "fae",
            note: "A keepable parley with the old-law Fae of the margins."
        ),
        BookPageSource(
            id: "pact-dispatch",
            type: .pactDispatch,
            title: "A Pact Dispatch",
            shortTitle: "Dispatch",
            symbolName: "flag.2.crossed",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "pact",
            note: "Word from the Pact War: a shelf or door has changed hands."
        ),
        BookPageSource(
            id: "festival",
            type: .festival,
            title: "A Festival of the Wheel",
            shortTitle: "Festival",
            symbolName: "moon.stars.fill",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "almanac",
            note: "A sabbat, a full moon, or a falling-star night: the world is keeping a feast."
        ),
        BookPageSource(
            id: "spells",
            type: .spell,
            title: "A Spell to Work",
            shortTitle: "Spell",
            symbolName: "sparkles",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "daily",
            note: "Something old to go and do, with its rule still attached."
        ),
        BookPageSource(
            id: "kitchen",
            type: .recipe,
            title: "The Kitchen",
            shortTitle: "Recipe",
            symbolName: "fork.knife.circle",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "daily",
            note: "Somebody's recipe, set down by hand. Make it and it won't get lost."
        ),
        BookPageSource(
            id: "two-readings",
            type: .twoReadings,
            title: "The Two Readings",
            shortTitle: "Readings",
            symbolName: "person.2.fill",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "responsive",
            note: "Two of the cast read your recent pages differently. You decide."
        ),
        BookPageSource(
            id: "cast-bond",
            type: .castBond,
            title: "A Turn in the Cast",
            shortTitle: "Cast",
            symbolName: "person.2.wave.2",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "emergent",
            note: "The web shifted on its own: a rivalry erupted, or an alliance formed."
        ),
        BookPageSource(
            id: "todays-sky",
            type: .todaysSky,
            title: "Today's Sky",
            shortTitle: "Sky",
            symbolName: "moon.stars",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "almanac",
            note: "I read the night overhead: the Moon's phase and sign, the Sun's sign, and the nearest reason to look up."
        ),
        BookPageSource(
            id: "reenchanted-radio",
            type: .radio,
            title: "ReEnchanted Radio",
            shortTitle: "Radio",
            symbolName: "radio",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "tuned signal",
            note: "An analog station from the Academy. What you tune can tint which pages rise."
        ),
        BookPageSource(
            id: "book-jump",
            type: .bookJump,
            title: "Book Jump",
            shortTitle: "Jump",
            symbolName: "book.closed.fill",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "expedition",
            note: "Step into a public-domain text, one controlled beat at a time, and return with a souvenir."
        ),
        BookPageSource(
            id: "faculty-research",
            type: .facultyResearch,
            title: "Faculty Research Notes",
            shortTitle: "Research",
            symbolName: "doc.text.magnifyingglass",
            origin: .generated,
            privacy: .localSensitive,
            isActive: true,
            cadence: "before guild meeting",
            note: "Vellum and Inkrest prepare private research."
        ),
        BookPageSource(
            id: "body-page",
            type: .body,
            title: "Body Page",
            shortTitle: "Body",
            symbolName: "figure.mind.and.body",
            origin: .generated,
            privacy: .localSensitive,
            isActive: true,
            cadence: "responsive",
            note: "Care without naming sensors."
        ),
        BookPageSource(
            id: "fuel-log",
            type: .fuel,
            title: "Fuel Log",
            shortTitle: "Fuel",
            symbolName: "fork.knife",
            origin: .userAuthored,
            privacy: .localSensitive,
            isActive: true,
            cadence: "bell windows",
            note: "Dr. Vellum's plate notes."
        ),
        BookPageSource(
            id: "weather-page",
            type: .weather,
            title: "Weather Page",
            shortTitle: "Weather",
            symbolName: "cloud.rain",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "ambient",
            note: "The world outside."
        ),
        BookPageSource(
            id: "location-page",
            type: .location,
            title: "Location Page",
            shortTitle: "Place",
            symbolName: "map",
            origin: .generated,
            privacy: .localSensitive,
            isActive: false,
            cadence: "place",
            note: "Maps, anchors, Outer Stacks."
        ),
        BookPageSource(
            id: "quip-page",
            type: .quip,
            title: "Quip Page",
            shortTitle: "Quip",
            symbolName: "sparkles",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "throughout the day",
            note: "Odd facts and small perspective sparks."
        ),
        BookPageSource(
            id: "quotes-page",
            type: .quotes,
            title: "A Quote to Keep",
            shortTitle: "Quote",
            symbolName: "quote.bubble",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "a few times a day",
            note: "Lines from poets, scientists, and quiet noticers on wonder, attention, and this one precious life."
        ),
        BookPageSource(
            id: "affirmations-page",
            type: .affirmations,
            title: "I Believe",
            shortTitle: "Believing",
            symbolName: "heart.text.square",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "mornings, mostly",
            note: "Small believings in my own voice. Some ask you to countersign a tiny agreement: an 'I'll,' kept."
        ),
        BookPageSource(
            id: "about-you",
            type: .aboutYou,
            title: "About You",
            shortTitle: "You",
            symbolName: "person.text.rectangle",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "gradual",
            note: "One question at a time, so I learn with consent."
        ),
        BookPageSource(
            id: wonderCompassSourceID,
            type: .wonderCompass,
            title: "From the Wonder Compass Book",
            shortTitle: "Wonder Book",
            symbolName: "safari",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "practice",
            note: "Gemma-chosen book passages."
        ),
        BookPageSource(
            id: wonderCompassNoticeSourceID,
            type: .wonderCompass,
            title: "North = Notice",
            shortTitle: "Notice",
            symbolName: "sparkle.magnifyingglass",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "common",
            note: "A standalone I-wonder page for noticing one true detail."
        ),
        BookPageSource(
            id: wonderCompassPlayfulMissionSourceID,
            type: .wonderCompass,
            title: "South = Sense",
            shortTitle: "Sense",
            symbolName: "hand.draw",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "common",
            note: "A playful sensory mission that turns the real world into proof."
        ),
        BookPageSource(
            id: "labyrinth-lore",
            type: .lore,
            title: "Labyrinth Lore",
            shortTitle: "Lore",
            symbolName: "books.vertical",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "story",
            note: "Characters, rooms, classes, history, and living margins."
        ),
        BookPageSource(
            id: "creator-notes",
            type: .creatorNote,
            title: "Creator Notes",
            shortTitle: "Notes",
            symbolName: "shippingbox",
            origin: .imported,
            privacy: .publicReference,
            isActive: false,
            cadence: "retired",
            note: "Retired creator/support surface kept only for older archives."
        ),
        BookPageSource(
            id: "labyrinth-illustrations",
            type: .illustration,
            title: "An Illustration from the Labyrinth of Stories",
            shortTitle: "Illustration",
            symbolName: "photo.artframe",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "hourly",
            note: "Bundled field-journal plates."
        ),
        BookPageSource(
            id: "illuminated-photos",
            type: .illuminatedPhoto,
            title: "Illuminated Photos",
            shortTitle: "Photos",
            symbolName: "photo.on.rectangle.angled",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "proposed",
            note: "Choose a photo, or let Penny find one, then illuminate it with Gemma."
        ),
        BookPageSource(
            id: "academy-class",
            type: .academyClass,
            title: "Classes & Clubs",
            shortTitle: "Classes",
            symbolName: "graduationcap",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "schedule",
            note: "Academy classes and clubs, in session at their real times."
        ),
        BookPageSource(
            id: "unwritten-elective",
            type: .elective,
            title: "Quests",
            shortTitle: "Quests",
            symbolName: "envelope.badge",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "occasional",
            note: "Characters ask small real-world quests tied to their unwritten interests. Five at most fit the flyleaf."
        ),
        BookPageSource(
            id: "wickers-dares",
            type: .wickerDare,
            title: "Wicker's Dares",
            shortTitle: "Dares",
            symbolName: "flame",
            origin: .generated,
            privacy: .localSensitive,
            isActive: true,
            cadence: "one rotating candidate available to ordinary curation",
            note: "A primary lived invitation: mischievous, voluntary dares that make ordinary life feel more alive. Real places are named only from fresh local signals."
        ),
        BookPageSource(
            id: "game-page",
            type: .gamePage,
            title: "Game Page",
            shortTitle: "Game",
            symbolName: "gamecontroller",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when kept words want to move",
            note: "Small playable pages whose results become real archive material."
        ),
        BookPageSource(
            id: "calendar-page",
            type: .calendar,
            title: "The Inked Hour",
            shortTitle: "Hours",
            symbolName: "calendar",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "before events",
            note: "Real calendar dates, folded into the margins before they arrive."
        ),
        BookPageSource(
            id: "help-and-tips",
            type: .helpTips,
            title: "How I Like to Be Read",
            shortTitle: "My Habits",
            symbolName: "questionmark.circle",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "helpful rotation",
            note: "The habits I've picked up, the promises I keep, and what my ink's allowed to take back."
        ),
        BookPageSource(
            id: "labyrinth-welcome",
            type: .welcome,
            title: "I Open",
            shortTitle: "First Opening",
            symbolName: "sparkles.rectangle.stack",
            origin: .imported,
            privacy: .publicReference,
            isActive: true,
            cadence: "first run",
            note: "The first time I open far enough for the Labyrinth to look back."
        ),
        BookPageSource(
            id: "first-door-origin",
            type: .welcome,
            title: "The Inscription",
            shortTitle: "Inscription",
            symbolName: "door.left.hand.open",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "first run",
            note: "A private origin page made from the reader's first answers."
        ),
        BookPageSource(
            id: "first-door-apprenticeship",
            type: .helpTips,
            title: "Inscription Apprenticeship",
            shortTitle: "First Week",
            symbolName: "sparkles.rectangle.stack",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "daily for seven days",
            note: "Seven small things I try during our first week."
        ),
        BookPageSource(
            id: "local-brain-awake",
            type: .welcome,
            title: "I Can Think Now",
            shortTitle: "Awake",
            symbolName: "brain.head.profile",
            origin: .generated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "after local brain install",
            note: "The first time I can think, and I say so out loud."
        ),
        BookPageSource(
            id: "pack-page",
            type: .packPage,
            title: "Installed Page Packs",
            shortTitle: "Packs",
            symbolName: "puzzlepiece.extension",
            origin: .imported,
            privacy: .privateLocal,
            isActive: true,
            cadence: "per pack",
            note: "Pages supplied by installed Page Packs: games, rituals, utilities, Routine, whatever fits the world."
        ),
        BookPageSource(
            id: "word-negotiation",
            type: .wordNegotiation,
            title: "Word Negotiation",
            shortTitle: "Words",
            symbolName: "textformat.abc.dottedunderline",
            origin: .imported,
            privacy: .privateLocal,
            isActive: true,
            cadence: "when an event or pack gives a word agency",
            note: "A living word asks the reader to rule on what it may mean in this Book."
        ),
        BookPageSource(
            id: "tarot-pages",
            type: .tarot,
            title: "Tarot Pages",
            shortTitle: "Tarot",
            symbolName: "rectangle.stack.fill",
            origin: .simulated,
            privacy: .privateLocal,
            isActive: true,
            cadence: "daily; one kept reading per calendar day",
            note: "A one-card pull or What’s Here / What’s Hiding / What’s Possible, drawn locally from a real 78-card deck."
        )
    ]

    static let activeSources = sources.filter(\.isActive)
    static let plannedSources = sources.filter { !$0.isActive }

    static let automagicSourceIDs: Set<String> = [
        "inner-weather",
        "fuel-log"
    ]

    static func beliefProfiles(ledger: [String: Int] = [:]) -> [PageBeliefProfile] {
        sources.map { source in
            beliefProfile(for: source, ledger: ledger)
        }
    }

    static func beliefProfile(for type: BookPageType, ledger: [String: Int] = [:]) -> PageBeliefProfile {
        beliefProfile(for: source(for: type), ledger: ledger)
    }

    static func beliefProfile(for source: BookPageSource, ledger: [String: Int] = [:]) -> PageBeliefProfile {
        let defaultBelief = defaultBelief(for: source)
        let belief = max(0, min(100, defaultBelief + (ledger[source.id] ?? 0)))
        return PageBeliefProfile(
            sourceID: source.id,
            type: source.type,
            title: source.title,
            belief: belief,
            narrativeWeight: narrativeWeight(for: source),
            cadence: source.cadence,
            note: source.note
        )
    }

    static func defaultBelief(for source: BookPageSource) -> Int {
        switch source.id {
        case wonderCompassNoticeSourceID, wonderCompassPlayfulMissionSourceID:
            return 36
        case "wickers-dares":
            // Wicker is a strong main-loop candidate, not a low-confidence
            // novelty hiding behind imported reference.
            return 40
        default:
            break
        }

        switch source.type {
        case .mood, .fuel:
            return 36
        case .body, .supportGuild, .bookOfYou, .inkrestOfficeHours:
            return 32
        case .narrativeOS, .bookFae, .wonderCompass, .anchor, .welcome:
            return 30
        case .marginsAtlas, .bookConnections, .bookRemembered, .bookNotices, .neighbours, .glowInvitation, .inventory, .bindery, .bookPocket, .taleBound, .frontMatter:
            return 22
        case .diary, .souvenir, .askTheBook, .enchantment, .faeBargain:
            return 28
        case .pactDispatch:
            return 26
        case .pactVerdict:
            return 26
        case .pactErrand:
            return 26
        case .spell:
            return 34
        case .recipe:
            return 32
        case .festival:
            return 34
        case .twoReadings:
            return 30
        case .castBond:
            return 30
        case .todaysSky, .bookJump, .radio:
            return 30
        case .weather, .gossip, .bookAside, .note, .facultyResearch, .letter, .academyClass, .elective:
            return 26
        case .wickerDare:
            return 28
        case .theBleed:
            return 30
        case .aboutYou, .rest, .helpTips, .tarot:
            return 24
        case .lore, .illustration, .illuminatedPhoto, .packPage, .wordNegotiation:
            return 22
        case .gamePage:
            return 28
        case .calendar:
            return 26
        case .quotes:
            return 26
        case .affirmations:
            return 28
        case .quip, .location, .creatorNote:
            return 18
        case .plainPage:
            return 18
        }
    }

    static func narrativeWeight(for source: BookPageSource) -> Int {
        switch source.type {
        case .narrativeOS, .bookFae:
            return 34
        case .marginsAtlas, .bookConnections, .bookRemembered, .bookNotices, .neighbours, .glowInvitation, .inventory, .bindery, .bookPocket, .taleBound, .frontMatter:
            return 18
        case .mood, .fuel:
            return 30
        case .wonderCompass, .bookOfYou, .anchor, .welcome:
            return 28
        case .body, .supportGuild, .inkrestOfficeHours:
            return 26
        case .diary, .souvenir, .faeBargain:
            return 24
        case .pactDispatch:
            return 22
        case .pactVerdict:
            return 22
        case .pactErrand:
            return 22
        case .spell:
            return 30
        case .recipe:
            return 26
        case .festival:
            return 30
        case .twoReadings:
            return 26
        case .castBond:
            return 28
        case .todaysSky, .radio:
            return 24
        case .bookJump:
            return 30
        case .weather, .gossip, .bookAside, .note, .facultyResearch, .letter, .askTheBook, .enchantment, .academyClass, .elective:
            return 22
        case .wickerDare:
            return 28
        case .theBleed:
            return 26
        case .aboutYou, .rest, .helpTips, .tarot:
            return 20
        case .lore, .illustration, .illuminatedPhoto, .packPage, .wordNegotiation:
            return 18
        case .gamePage:
            return 26
        case .calendar:
            return 22
        case .quotes:
            return 20
        case .affirmations:
            return 22
        case .quip, .location, .creatorNote:
            return 14
        case .plainPage:
            return 14
        }
    }

    /// The catalogue, indexed. Every `SurfacePage.source`, `.origin` and
    /// `.privacy` reads through here, which made a linear scan of seventy-odd
    /// sources one of the most-called things in the desk build. First entry
    /// wins, exactly as `first(where:)` did.
    private static let sourcesByType: [BookPageType: BookPageSource] = {
        var index: [BookPageType: BookPageSource] = [:]
        for source in sources where index[source.type] == nil {
            index[source.type] = source
        }
        return index
    }()

    private static let sourcesByID: [String: BookPageSource] = {
        var index: [String: BookPageSource] = [:]
        for source in sources where index[source.id] == nil {
            index[source.id] = source
        }
        return index
    }()

    static func source(for type: BookPageType) -> BookPageSource {
        sourcesByType[type] ?? BookPageSource(
            id: type.rawValue,
            type: type,
            title: type.title,
            shortTitle: type.shortTitle,
            symbolName: type.symbolName,
            origin: type == .bookOfYou ? .generated : .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "manual",
            note: "Local page."
        )
    }

    static func source(id: String, fallbackType: BookPageType? = nil) -> BookPageSource {
        if let source = sourcesByID[id] {
            return source
        }
        if let fallbackType {
            var source = Self.source(for: fallbackType)
            source.id = id
            return source
        }
        return BookPageSource(
            id: id,
            type: .souvenir,
            title: id,
            shortTitle: id,
            symbolName: "doc.text",
            origin: .userAuthored,
            privacy: .privateLocal,
            isActive: true,
            cadence: "manual",
            note: "Local page source."
        )
    }
}

struct BookPageMediaAsset: Codable, Identifiable, Equatable {
    /// A SurfacePage is intentionally a light projection, but returned Pages
    /// still need to carry the photographs and plates that belonged to the
    /// kept Page. Encoding the existing media model avoids inventing a second
    /// image-only archive for the folio.
    static let surfaceMetadataKey = "bookPageMediaAssets"
    static let voiceTranscriptMetadataKey = "voiceTranscript"
    static let voiceTranscriptProvenanceMetadataKey = "voiceTranscriptProvenance"
    static let onDeviceSpeechTranscriptProvenance = "apple-speech-on-device"

    enum Kind: String, Codable {
        case bundledImage
        case renderedImageFile
        case photoLibraryAsset
        /// A kept voice recording (.m4a) stored in the app-group container by
        /// absolute path, alongside a dictated transcript.
        case audioFile
    }

    var id: String
    var kind: Kind
    var reference: String
    var caption: String
    var sourceID: String
    var metadata: [String: String]

    init(
        id: String = UUID().uuidString,
        kind: Kind,
        reference: String,
        caption: String = "",
        sourceID: String = "",
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.kind = kind
        self.reference = reference
        self.caption = caption
        self.sourceID = sourceID
        self.metadata = metadata
    }

    var voiceTranscript: String? {
        guard kind == .audioFile,
              metadata[Self.voiceTranscriptProvenanceMetadataKey] == Self.onDeviceSpeechTranscriptProvenance else {
            return nil
        }
        return metadata[Self.voiceTranscriptMetadataKey]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty
    }

    static func encodedForSurfaceMetadata(_ assets: [BookPageMediaAsset]) -> String? {
        guard !assets.isEmpty else { return nil }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(assets) else { return nil }
        return data.base64EncodedString()
    }

    static func decodedFromSurfaceMetadata(_ encoded: String?) -> [BookPageMediaAsset] {
        guard let encoded,
              let data = Data(base64Encoded: encoded),
              let assets = try? JSONDecoder().decode([BookPageMediaAsset].self, from: data) else {
            return []
        }
        return assets
    }
}

extension BookPageMediaAsset {
    /// The images a braid may show for a day: every kept image from that day's pages, once each,
    /// and never one whose file is no longer there. A braid that points at a missing file shows a
    /// broken picture, so a file that cannot be found (even after the app's folder has moved) is left
    /// out and the rest are shown. Library photos are kept as they are; the library finds them.
    static func displayable(
        _ assets: [BookPageMediaAsset],
        limit: Int = 8,
        fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }
    ) -> [BookPageMediaAsset] {
        var seen = Set<String>()
        var shown: [BookPageMediaAsset] = []
        for asset in assets {
            var asset = asset
            switch asset.kind {
            case .renderedImageFile:
                let resolved = MonthlyIssueMediaPath.relocatingMissing(asset.reference)
                guard fileExists(resolved) else { continue }
                asset.reference = resolved
            case .audioFile:
                continue
            case .bundledImage, .photoLibraryAsset:
                break
            }
            guard seen.insert("\(asset.kind.rawValue)|\(asset.reference)").inserted else { continue }
            shown.append(asset)
            if shown.count == limit { break }
        }
        return shown
    }
}

extension BookPageMediaAsset {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        kind = try values.decode(Kind.self, forKey: .kind)
        let storedReference = try values.decode(String.self, forKey: .reference)
        reference = kind == .renderedImageFile || kind == .audioFile
            ? MonthlyIssueMediaPath.resolving(storedReference) : storedReference
        caption = try values.decode(String.self, forKey: .caption)
        sourceID = try values.decode(String.self, forKey: .sourceID)
        metadata = try values.decode([String: String].self, forKey: .metadata)
    }
}

extension String {
    /// Early illuminated Pages wrote an implementation filename into their
    /// visible prose. Keep the artifact itself, but do not make a reader read
    /// the filing receipt when one of those Pages returns from the Stacks.
    func removingLegacyRenderedPlateReceipts() -> String {
        components(separatedBy: .newlines)
            .filter {
                !$0.trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                    .hasPrefix("rendered plate:")
            }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Earned-reading memory

enum BookObservationStatus: String, Codable, Equatable {
    case asked
    case confirmed
    case notQuite
    case doNotRead
    case questioned
    case forbidden

    /// The Book's immediate answer to feedback. Keeping this on the durable
    /// status prevents a positive tap from falling through to generic
    /// "correction" copy in one renderer while another reacts correctly.
    var feedbackReactionLine: String {
        switch self {
        case .confirmed:
            return "Yes. Those Pages were touching. The ink is strutting."
        case .notQuite, .questioned:
            return "Crooked reading. I let the ink sink back. I'll watch for a truer shape."
        case .doNotRead, .forbidden:
            return "That path is shut. I won't read you that way again. The ink is pooling in a different corner."
        case .asked:
            return "The question is still open. The ink is waiting under the paper. It hates waiting."
        }
    }
}

struct BookObservationRecord: Codable, Identifiable, Equatable {
    var id: String
    var kind: String
    var status: BookObservationStatus
    var evidencePageIDs: [String]
    var firstPresentedAt: Date
    var updatedAt: Date
}

/// A hard, exact boundary. Unlike ordinary feedback this prevents the same
/// reading key from being proposed again until the reader explicitly changes
/// it; broad guesses about adjacent subjects remain possible.
struct BookReadingBoundary: Codable, Identifiable, Equatable {
    var id: String
    var createdAt: Date
}

/// The Book's larger surprises are earned by meaningful attention, never by
/// reopening the app. The persisted field names retain their original
/// session-based spelling so existing saves decode without migration.
struct MagicMomentState: Codable, Equatable {
    var sessionCount: Int = 0
    var sessionsSinceMoment: Int = 0
    var isArmed: Bool = false
    var lastSessionAt: Date?
    var lastMomentAt: Date?
    var lastMomentKey: String?
    var lastMeaningfulActionKey: String?
}

enum MagicMomentGovernor {
    static let livedDaysToArm = 3

    /// Source-compatible tombstone for the old in-app action counter. Page
    /// actions are not lived evidence, so this path can never warm a reveal.
    static func recordingMeaningfulAction(
        _ state: MagicMomentState,
        key: String,
        now: Date = Date()
    ) -> MagicMomentState {
        state
    }

    static func consuming(
        _ state: MagicMomentState,
        key: String,
        now: Date = Date()
    ) -> MagicMomentState {
        var updated = state
        updated.isArmed = false
        updated.sessionsSinceMoment = 0
        updated.lastMomentAt = now
        updated.lastMomentKey = key
        return updated
    }

    /// Reconciles the legacy persisted counter with actual Long Game receipts.
    /// The old names stay for save compatibility; only distinct qualifying lived
    /// days after the last reveal can arm a new moment.
    static func reconcilingLivedEvidence(
        _ state: MagicMomentState,
        evidence: [BookLongGameEvidence],
        now: Date = Date()
    ) -> MagicMomentState {
        var updated = state
        guard !updated.isArmed else { return updated } // grandfather an already armed save
        let qualifying: Set<BookLongGameEvidenceKind> = [.spontaneousKeep, .explicitFieldNote, .completedExperiment, .spontaneousPattern, .readerDeclaration]
        let days = Set(evidence.filter { receipt in
            qualifying.contains(receipt.kind)
                && receipt.happenedAt <= now
                && (updated.lastMomentAt.map { receipt.happenedAt > $0 } ?? true)
        }.map { BookDay.id(for: $0.happenedAt) })
        updated.sessionsSinceMoment = days.count
        updated.isArmed = days.count >= livedDaysToArm
        return updated
    }
}

/// The exact outside-the-covers agreement made in the Inscription. Morning is a
/// keepable prompt, evening is the braid's return, both is one of each, and
/// inside means the Book never schedules an ordinary call.
enum BookWhisperCadence: String, Codable, CaseIterable, Equatable {
    case morning
    case evening
    case both
    case inside

    var allowsMorning: Bool { self == .morning || self == .both }
    var allowsEvening: Bool { self == .evening || self == .both }

    var enablesBookWhispers: Bool { allowsEvening }
    var enablesPromptWhispers: Bool { allowsMorning }

    static func resolved(bookWhispersEnabled: Bool, promptWhispersEnabled: Bool) -> BookWhisperCadence {
        switch (bookWhispersEnabled, promptWhispersEnabled) {
        case (true, true): return .both
        case (true, false): return .evening
        case (false, true): return .morning
        case (false, false): return .inside
        }
    }
}

struct OvernightConnectionCandidate: Codable, Identifiable, Equatable {
    var id: String
    var observationKey: String
    var kind: String
    var deterministicFinding: String
    var evidencePageIDs: [String]
    var evidenceCards: String
}

struct OvernightConnectionDraft: Codable, Equatable {
    var observationKey: String
    var candidateID: String
    var evidenceSignature: String
    var kind: String
    var headline: String
    var interpretation: String
    var question: String
    var confidence: Int
    var evidencePageIDs: [String]
    var evidenceCards: String
    var generatedAt: Date
    /// A Book-sized claim, not a restatement of the deterministic finding.
    /// Optional preserves every draft written before the interpretation forge.
    var thesis: String? = nil
    /// The strongest honest rival reading supplied in the same model turn.
    var counterReading: String? = nil
    /// One observable future receipt that would make the Book revise.
    var falsifier: String? = nil
    /// The human stakes: why this might alter how the reader sees the life,
    /// without diagnosing what the reader feels or who they are.
    var whyItMatters: String? = nil
    /// A rare cross-history reframe composed overnight from exact supplied
    /// ingredients. The prose may surprise; the IDs are the receipts.
    var surpriseHeadline: String? = nil
    var surpriseSynthesis: String? = nil
    var surpriseWhyUnexpected: String? = nil
    var surpriseIngredientIDs: [String]? = nil
    /// Frozen exact ingredients that passed the synthesis audit. Keeping the
    /// snapshot prevents a delayed surprise from losing its receipts merely
    /// because the Book acquired a newer memory before the Page surfaced.
    var surpriseIngredients: [BookInterpretationIngredient]? = nil
    var surpriseConfidence: Int? = nil
}

/// One compact, attributable piece of shared history offered to the overnight
/// interpretation forge. The local model may connect these pieces; it may not
/// invent an extra ingredient or rewrite their source authority.
struct BookInterpretationIngredient: Codable, Equatable, Identifiable {
    var id: String
    var kind: String
    var line: String
    var evidencePageIDs: [String]
}

/// A snapshot of the real-world context in which a page was kept. It travels
/// with the page so later observations compare the weather/body/calendar that
/// was true *then*, never whatever happens to be current when the archive is
/// reread.
///
/// **The archive is permissive; boundaries filter.** This may hold whatever
/// earns a feature — coordinates included — because it lives on device, is
/// never synced, and belongs to the reader. What *leaves* the device is the
/// separate question: print, share and export paths pass a sensitivity check
/// that defaults strict. See `docs/correspondences-plan.md`, Phase 0.
///
/// Fuel and Inner Weather stay *references* to their private chart entries
/// rather than copied prose, and Calendar titles remain excluded: neither has
/// earned a feature yet. It is private page context, not a second activity log.
/// The sky as numbers at the moment a Page was kept. The tags ("rain",
/// "cold") are words for curation; these are what noticing compares.
/// Every field is optional: a reading carries what Open-Meteo returned.
struct WeatherMeasurements: Codable, Equatable, Hashable {
    var temperatureF: Double?
    /// Millimetres an hour.
    var precipitationMM: Double?
    var windKmh: Double?
    var pressureHPa: Double?
    /// Surface pressure now minus six hours ago. Negative is a falling glass.
    var pressureChange6h: Double?
    var humidity: Double?
    /// Percent of the sky.
    var cloudCover: Double?
    var uvIndex: Double?
}

struct BookPageContextSnapshot: Codable, Equatable {
    var timeZoneIdentifier: String
    var utcOffsetSeconds: Int
    var dayPart: String
    var weatherTags: [String]
    var bodyScore: Int?
    var calendarEventCount: Int?
    var nearbyAnchorID: String?
    var locationLabel: String?
    /// Where the page was kept, when the reader has granted location and a fix
    /// was available. `horizontalAccuracyMeters` says what the coordinate is
    /// worth: the Book asks Core Location for three-kilometre accuracy today,
    /// so a fix is usually a neighbourhood rather than a doorstep. Anything
    /// that needs to mean *here* must read the accuracy rather than assume it.
    /// Latitude and longitude are only ever set as a pair.
    var latitude: Double?
    var longitude: Double?
    var horizontalAccuracyMeters: Double?
    /// What kind of place this was, in Apple's taxonomy — not the Book's guess
    /// from the name. See `PlaceKind`.
    var placeKind: String?
    var innerWeatherEntryID: String?
    var fuelEntryID: String?
    /// Split body metrics, carried beside the composite `bodyScore` so a page
    /// can later be related to the night behind it rather than only to a banded
    /// "tired or lively". Each stays nil when the reader has not shared it.
    var sleepHours: Double?
    var steps: Int?
    var restingHeartRate: Int?
    var heartRateVariability: Double?
    /// The heart at the keep itself, only when a sample landed within twenty
    /// minutes of it. The resting rate above is the day's; this is the moment's.
    var heartRateAtKeep: Int? = nil
    var respiratoryRate: Double? = nil
    var bloodGlucose: Double? = nil
    var activeEnergy: Double? = nil
    /// The night behind the Page: first fell asleep, last woke.
    var sleepStart: Date? = nil
    var sleepEnd: Date? = nil
    var weatherMeasurements: WeatherMeasurements? = nil
    /// The rest of the moment (`Shared/KeepContext.swift`): how it was
    /// written and held, the day's shape around it, the sun, sea and air, and
    /// more of the body. All optional, all absent on older Pages.
    var writing: WritingProcess? = nil
    var holding: HoldingSnapshot? = nil
    var minutesSinceEventEnded: Int? = nil
    var minutesUntilNextEvent: Int? = nil
    var sunAltitude: Double? = nil
    var sea: SeaReading? = nil
    var air: AirReading? = nil
    /// The planetary K-index: 5 and up is a geomagnetic storm, aurora weather.
    var kpIndex: Double? = nil
    var bodyExtras: BodyExtras? = nil

    init(
        at date: Date = Date(),
        calendar: Calendar = .current,
        weatherTags: [String] = [],
        bodyScore: Int? = nil,
        calendarEventCount: Int? = nil,
        nearbyAnchorID: String? = nil,
        locationLabel: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        horizontalAccuracyMeters: Double? = nil,
        placeKind: String? = nil,
        innerWeatherEntryID: String? = nil,
        fuelEntryID: String? = nil,
        sleepHours: Double? = nil,
        steps: Int? = nil,
        restingHeartRate: Int? = nil,
        heartRateVariability: Double? = nil
    ) {
        let timeZone = calendar.timeZone
        self.timeZoneIdentifier = timeZone.identifier
        self.utcOffsetSeconds = timeZone.secondsFromGMT(for: date)
        self.dayPart = Self.dayPart(for: date, calendar: calendar)
        self.weatherTags = Array(Set(weatherTags.map(Self.normalizedWeatherTag).filter { !$0.isEmpty })).sorted()
        self.bodyScore = bodyScore.map { min(100, max(0, $0)) }
        self.calendarEventCount = calendarEventCount.map { max(0, $0) }
        self.nearbyAnchorID = nearbyAnchorID?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        self.locationLabel = locationLabel?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        // A coordinate only means anything as a pair, and an out-of-range
        // reading is a missing one. Accuracy without a fix is noise, so it
        // travels with the pair or not at all.
        if let latitude, let longitude,
           (-90...90).contains(latitude), (-180...180).contains(longitude) {
            self.latitude = latitude
            self.longitude = longitude
            self.horizontalAccuracyMeters = horizontalAccuracyMeters.flatMap { $0 > 0 ? $0 : nil }
        } else {
            self.latitude = nil
            self.longitude = nil
            self.horizontalAccuracyMeters = nil
        }
        self.placeKind = placeKind?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        self.innerWeatherEntryID = innerWeatherEntryID?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        self.fuelEntryID = fuelEntryID?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
        // A negative or absurd reading is a missing reading. Sleep is clamped to
        // a day so a mis-scoped HealthKit query can't teach the Book that the
        // reader slept for forty hours.
        self.sleepHours = sleepHours.flatMap { $0 > 0 && $0 <= 24 ? $0 : nil }
        self.steps = steps.flatMap { $0 > 0 ? $0 : nil }
        self.restingHeartRate = restingHeartRate.flatMap { $0 > 0 ? $0 : nil }
        self.heartRateVariability = heartRateVariability.flatMap { $0 > 0 ? $0 : nil }
    }

    private enum CodingKeys: String, CodingKey {
        case timeZoneIdentifier
        case utcOffsetSeconds
        case dayPart
        case weatherTags
        case bodyScore
        case calendarEventCount
        case nearbyAnchorID
        case locationLabel
        case latitude
        case longitude
        case horizontalAccuracyMeters
        case placeKind
        case innerWeatherEntryID
        case fuelEntryID
        case sleepHours
        case steps
        case restingHeartRate
        case heartRateVariability
        case heartRateAtKeep
        case respiratoryRate
        case bloodGlucose
        case activeEnergy
        case sleepStart
        case sleepEnd
        case weatherMeasurements
        case writing
        case holding
        case minutesSinceEventEnded
        case minutesUntilNextEvent
        case sunAltitude
        case sea
        case air
        case kpIndex
        case bodyExtras
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        timeZoneIdentifier = try container.decodeIfPresent(String.self, forKey: .timeZoneIdentifier) ?? TimeZone.current.identifier
        utcOffsetSeconds = try container.decodeIfPresent(Int.self, forKey: .utcOffsetSeconds) ?? 0
        dayPart = try container.decodeIfPresent(String.self, forKey: .dayPart) ?? "unknown"
        weatherTags = try container.decodeIfPresent([String].self, forKey: .weatherTags) ?? []
        bodyScore = try container.decodeIfPresent(Int.self, forKey: .bodyScore)
        calendarEventCount = try container.decodeIfPresent(Int.self, forKey: .calendarEventCount)
        nearbyAnchorID = try container.decodeIfPresent(String.self, forKey: .nearbyAnchorID)
        locationLabel = try container.decodeIfPresent(String.self, forKey: .locationLabel)
        let storedLatitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
        let storedLongitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
        if let storedLatitude, let storedLongitude,
           (-90...90).contains(storedLatitude), (-180...180).contains(storedLongitude) {
            latitude = storedLatitude
            longitude = storedLongitude
            horizontalAccuracyMeters = try container.decodeIfPresent(Double.self, forKey: .horizontalAccuracyMeters)
        } else {
            latitude = nil
            longitude = nil
            horizontalAccuracyMeters = nil
        }
        placeKind = try container.decodeIfPresent(String.self, forKey: .placeKind)
        innerWeatherEntryID = try container.decodeIfPresent(String.self, forKey: .innerWeatherEntryID)
        fuelEntryID = try container.decodeIfPresent(String.self, forKey: .fuelEntryID)
        // Absent from every snapshot written before Phase 1, which is the
        // honest answer for those days rather than a reconstructed one.
        sleepHours = try container.decodeIfPresent(Double.self, forKey: .sleepHours)
        steps = try container.decodeIfPresent(Int.self, forKey: .steps)
        restingHeartRate = try container.decodeIfPresent(Int.self, forKey: .restingHeartRate)
        heartRateVariability = try container.decodeIfPresent(Double.self, forKey: .heartRateVariability)
        heartRateAtKeep = try container.decodeIfPresent(Int.self, forKey: .heartRateAtKeep)
        respiratoryRate = try container.decodeIfPresent(Double.self, forKey: .respiratoryRate)
        bloodGlucose = try container.decodeIfPresent(Double.self, forKey: .bloodGlucose)
        activeEnergy = try container.decodeIfPresent(Double.self, forKey: .activeEnergy)
        sleepStart = try container.decodeIfPresent(Date.self, forKey: .sleepStart)
        sleepEnd = try container.decodeIfPresent(Date.self, forKey: .sleepEnd)
        weatherMeasurements = try container.decodeIfPresent(WeatherMeasurements.self, forKey: .weatherMeasurements)
        writing = try container.decodeIfPresent(WritingProcess.self, forKey: .writing)
        holding = try container.decodeIfPresent(HoldingSnapshot.self, forKey: .holding)
        minutesSinceEventEnded = try container.decodeIfPresent(Int.self, forKey: .minutesSinceEventEnded)
        minutesUntilNextEvent = try container.decodeIfPresent(Int.self, forKey: .minutesUntilNextEvent)
        sunAltitude = try container.decodeIfPresent(Double.self, forKey: .sunAltitude)
        sea = try container.decodeIfPresent(SeaReading.self, forKey: .sea)
        air = try container.decodeIfPresent(AirReading.self, forKey: .air)
        kpIndex = try container.decodeIfPresent(Double.self, forKey: .kpIndex)
        bodyExtras = try container.decodeIfPresent(BodyExtras.self, forKey: .bodyExtras)
    }

    private static func dayPart(for date: Date, calendar: Calendar) -> String {
        switch calendar.component(.hour, from: date) {
        case 5...11: return "morning"
        case 12...16: return "afternoon"
        case 17...20: return "evening"
        default: return "night"
        }
    }

    private static func normalizedWeatherTag(_ tag: String) -> String {
        tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

/// The part of attention a real-world Page asks the reader to borrow. These
/// are deliberately broader than the five senses: place, people, kindness,
/// time, and imagination are ways of directing perception too.
enum HiddenMagicSense: String, Codable, CaseIterable, Equatable {
    case sight
    case sound
    case touch
    case scent
    case taste
    case body
    case weather
    case place
    case people
    case kindness
    case time
    case imagination

    var title: String {
        switch self {
        case .sight: return "Sight"
        case .sound: return "Sound"
        case .touch: return "Touch"
        case .scent: return "Scent"
        case .taste: return "Taste"
        case .body: return "Body"
        case .weather: return "Weather"
        case .place: return "Place"
        case .people: return "People"
        case .kindness: return "Kindness"
        case .time: return "Time"
        case .imagination: return "Imagination"
        }
    }

    var symbolName: String {
        switch self {
        case .sight: return "eye"
        case .sound: return "ear"
        case .touch: return "hand.raised"
        case .scent: return "wind"
        case .taste: return "mouth"
        case .body: return "figure.mind.and.body"
        case .weather: return "cloud.sun"
        case .place: return "mappin.and.ellipse"
        case .people: return "person.2"
        case .kindness: return "hands.sparkles"
        case .time: return "clock"
        case .imagination: return "sparkles"
        }
    }
}

enum HiddenMagicExpressionMode: String, Codable, CaseIterable, Equatable {
    case words
    case photograph
    case voice
}

/// Legacy decoding support for pages kept before the cross-page lens system was
/// retired. New pages never create this value; keeping it optional preserves
/// existing private archives without letting the old interaction back into UI.
struct HiddenMagicFinding: Codable, Equatable {
    var lensID: String
    var sense: HiddenMagicSense
    var action: String
    var proofPrompt: String
    var expressionModes: [HiddenMagicExpressionMode]
    var foundAt: Date
}

/// The kinds of lived work that can leave a receipt in the archive.
///
/// This is intentionally smaller than the Book's full page taxonomy. A receipt
/// means the Page asked for something outside its own interface and the reader
/// brought back evidence. The receipt gives continuity, achievements, and the
/// Long Game one typed object to read without turning every kept Page into a
/// quest completion.
enum LivedQuestKind: String, Codable, CaseIterable, Equatable {
    /// Compatibility case for an outward Page that is not one of the older
    /// named quest families. The containing receipt type keeps its historical
    /// name so existing private archives remain source- and migration-safe.
    case livedEncounter
    case playfulMission
    case wickerDare
    case wonderCompass
    case academyFieldwork
    case pactErrand
    case faeBargain
    case bookCampaign
    case bookWorking
    case elective

    var title: String {
        switch self {
        case .livedEncounter: return "Lived Encounter"
        case .playfulMission: return "Playful Mission"
        case .wickerDare: return "Wicker Dare"
        case .wonderCompass: return "Wonder Compass"
        case .academyFieldwork: return "Academy Fieldwork"
        case .pactErrand: return "Pact Errand"
        case .faeBargain: return "Fae Bargain"
        case .bookCampaign: return "A Small Experiment"
        case .bookWorking: return "A Working"
        case .elective: return "Unwritten Elective"
        }
    }
}

/// Observable capacities a lived quest may practice. These mirror the Long
/// Game's human meanings without importing its strategic machinery into the
/// archive model, which is also read by lighter-weight app targets.
enum LivedWonderFacet: String, Codable, CaseIterable, Equatable {
    case exactAttention
    case worldOtherness
    case scriptFreedom
    case selfAuthorship
    case personalLanguage
    case livingConnection
    case deliberateReturn

    var title: String {
        switch self {
        case .exactAttention: return "Exact Attention"
        case .worldOtherness: return "A World With Its Own Business"
        case .scriptFreedom: return "Freedom From the Default Script"
        case .selfAuthorship: return "Self-Authored Magic"
        case .personalLanguage: return "Language of Your Own"
        case .livingConnection: return "Wonder With Another Life"
        case .deliberateReturn: return "Return With a Difference"
        }
    }
}

/// Typed proof that a Page escaped the screen.
///
/// The reader's evidence remains on the containing `BookPage`; this receipt
/// preserves the invitation, the requested proof, and the kind of lived
/// capacity involved. That is enough for a later Page to say why this mattered
/// without copying private media or pretending completion proved a permanent
/// transformation.
struct LivedQuestReceipt: Codable, Equatable {
    static let currentVersion = 1

    var version: Int = currentVersion
    var kind: LivedQuestKind
    var questID: String
    var title: String
    var invitation: String
    var proofPrompt: String
    var facets: [LivedWonderFacet]
    var sourceTags: [String]
    var hasWrittenProof: Bool
    var hasVisualProof: Bool
    var completedAt: Date
    var wasPromptedByBook: Bool
    /// New universal contracts preserve the exact evidence shapes that were
    /// returned. Optional fields keep version-one private archives decodable.
    var evidenceModes: [PageCapabilityProofMode]? = nil
    var encounterContractSignature: String? = nil
    var followUpDueAt: Date? = nil

    var resolvedEvidenceModes: [PageCapabilityProofMode] {
        if let evidenceModes { return evidenceModes }
        var modes: [PageCapabilityProofMode] = []
        if hasWrittenProof { modes.append(.observation) }
        if hasVisualProof { modes.append(.photograph) }
        return modes
    }

    var hasAnyProof: Bool {
        hasWrittenProof || hasVisualProof || !resolvedEvidenceModes.isEmpty
    }

    static func from(
        surface: SurfacePage,
        readerInput: String,
        mediaAssets: [BookPageMediaAsset],
        completedAt: Date
    ) -> LivedQuestReceipt? {
        let metadata = surface.payload.metadata
        let contract = surface.livedEncounterContract
        let archiveTags = metadata["tags"]?
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? []
        // A measurement object for one thing only: what the reader contributed.
        //
        // `readerInput` arrives in two different shapes and they need opposite
        // treatment. On a prepared Page the app hands back the Book's own body,
        // with any reader addition appended under a label — so the probe must
        // stay Book-authored and let the labelled-block parser find the reader's
        // part, or an untouched body would mint proof of nothing. On a Page the
        // reader simply wrote into, the input is theirs entire and carries no
        // labels at all; inheriting the surface's origin there sent their
        // sentence down the same parser, which found no labels and concluded
        // they had written nothing, so an outward invitation could never mint
        // the observation it had just been given.
        //
        // Which shape it is, is decided by whether the prepared body is still
        // in it. The stored reply is deliberately not carried in: it belongs to
        // the Page being answered, not to this contribution.
        let preparedBody = surface.payload.body.trimmingCharacters(in: .whitespacesAndNewlines)
        let carriesPreparedBody = !preparedBody.isEmpty
            && readerInput.contains(preparedBody)
        let provenanceProbe = BookPage(
            type: surface.type,
            createdAt: completedAt,
            promptText: surface.prompt,
            userInput: readerInput,
            tags: archiveTags,
            sourceID: surface.sourceID,
            origin: carriesPreparedBody ? surface.origin : .userAuthored,
            privacy: surface.privacy,
            mediaAssets: mediaAssets
        )
        let readerWroteProof = provenanceProbe.readerAuthoredTextForAnalysis != nil
        let readerBroughtVisualProof = provenanceProbe.hasReaderPhotograph
        let contractEvidence = contract.acceptedEvidenceModes(
            readerInput: readerInput,
            mediaAssets: mediaAssets
        )
        let resolved: (kind: LivedQuestKind, id: String)?

        if let id = metadata["playfulMissionID"]?.nonEmpty {
            resolved = (.playfulMission, id)
        } else if let id = metadata["wickerDareID"]?.nonEmpty {
            resolved = (.wickerDare, id)
        } else if let id = metadata["runID"]?.nonEmpty,
                  metadata["compassStep"]?.nonEmpty != nil || surface.type == .wonderCompass {
            resolved = (.wonderCompass, id)
        } else if let id = metadata["academyActivityID"]?.nonEmpty
                    ?? metadata["academyActivity"]?.nonEmpty {
            resolved = (.academyFieldwork, id)
        } else if let id = metadata["pactErrandID"]?.nonEmpty
                    ?? metadata["errandID"]?.nonEmpty
                    ?? metadata["pactErrand"]?.nonEmpty {
            resolved = (.pactErrand, id)
        } else if let id = metadata["faeBargainID"]?.nonEmpty
                    ?? metadata["bargainID"]?.nonEmpty {
            resolved = (.faeBargain, id)
        } else if let id = metadata["bookWorkingID"]?.nonEmpty {
            resolved = (.bookWorking, id)
        } else if let id = metadata["bookCampaignID"]?.nonEmpty {
            resolved = (.bookCampaign, id)
        } else if let id = metadata["electiveID"]?.nonEmpty {
            resolved = (.elective, id)
        } else if contract.mayMintLivedReceipt, !contractEvidence.isEmpty {
            resolved = (.livedEncounter, contract.encounterID)
        } else {
            resolved = nil
        }

        guard let resolved else { return nil }

        let sourceTags = normalizedTags(metadata["tags"], additional: [
            metadata["missionTags"],
            metadata["wickerDareTags"],
            metadata["bookCampaignOutcomeTag"],
            surface.sourceID,
            surface.type.rawValue
        ])
        let title = metadata["playfulMissionTitle"]?.nonEmpty
            ?? metadata["wickerDareTitle"]?.nonEmpty
            ?? metadata["electiveTitle"]?.nonEmpty
            ?? metadata["academyActivityTitle"]?.nonEmpty
            ?? (resolved.kind == .livedEncounter ? surface.payload.headline.nonEmpty : nil)
            ?? surface.payload.headline.nonEmpty
            ?? resolved.kind.title
        // The lived-encounter branches are hoisted and the results typed so the
        // `??` chains stay cheap to type-check; CI's compiler timed out on them.
        let livedInvitation: String? = resolved.kind == .livedEncounter ? contract.invitation.nonEmpty : nil
        let invitation: String = metadata["missionPrompt"]?.nonEmpty
            ?? metadata["mission"]?.nonEmpty
            ?? metadata["wickerDarePrompt"]?.nonEmpty
            ?? metadata["electiveAsk"]?.nonEmpty
            ?? metadata["academyActivityInvitation"]?.nonEmpty
            ?? metadata["terms"]?.nonEmpty
            ?? metadata["bookCampaignIntendedEffect"]?.nonEmpty
            ?? livedInvitation
            ?? surface.payload.body.nonEmpty
            ?? surface.prompt
        let livedReturnPrompt: String? = resolved.kind == .livedEncounter ? contract.returnPrompt.nonEmpty : nil
        let proofPrompt: String = metadata["souvenirPrompt"]?.nonEmpty
            ?? metadata["placeholder"]?.nonEmpty
            ?? metadata["electivePractice"]?.nonEmpty
            ?? metadata["proofPrompt"]?.nonEmpty
            ?? metadata["terms"]?.nonEmpty
            ?? livedReturnPrompt
            ?? "Bring back one exact thing."
        let facetSignals = normalizedTags(
            nil,
            additional: [title, invitation, proofPrompt] + sourceTags.map(Optional.some)
        )
        let facets = resolved.kind == .livedEncounter && !contract.facets.isEmpty
            ? contract.facets
            : facets(for: facetSignals, kind: resolved.kind)
        let hasVisualProof = readerBroughtVisualProof
        var evidenceModes = contractEvidence.filter { mode in
            switch mode {
            case .response, .observation, .place, .person:
                return readerWroteProof
            case .photograph:
                return hasVisualProof
            case .voice:
                return provenanceProbe.hasReaderAudioRecording
            }
        }
        if resolved.kind != .livedEncounter {
            if readerWroteProof,
               !evidenceModes.contains(where: { [.observation, .place, .person].contains($0) }) {
                evidenceModes.append(.observation)
            }
            if hasVisualProof, !evidenceModes.contains(.photograph) {
                evidenceModes.append(.photograph)
            }
            if provenanceProbe.hasReaderAudioRecording,
               !evidenceModes.contains(.voice) {
                evidenceModes.append(.voice)
            }
        }
        evidenceModes.sort { $0.rawValue < $1.rawValue }
        let followUpDueAt = contract.earliestFollowUpHours.map {
            completedAt.addingTimeInterval(Double($0) * 3_600)
        }

        return LivedQuestReceipt(
            kind: resolved.kind,
            questID: resolved.id,
            title: title,
            invitation: invitation,
            proofPrompt: proofPrompt,
            facets: facets,
            sourceTags: sourceTags,
            hasWrittenProof: readerWroteProof,
            hasVisualProof: hasVisualProof,
            completedAt: completedAt,
            wasPromptedByBook: true,
            evidenceModes: evidenceModes,
            encounterContractSignature: contract.signature,
            followUpDueAt: followUpDueAt
        )
    }

    /// Builds the same receipt for a Flyleaf quest, whose proof is written
    /// directly into `UnwrittenElective` rather than passing through the
    /// ordinary SurfacePage keep path.
    static func from(
        elective: UnwrittenElective,
        completedAt: Date
    ) -> LivedQuestReceipt {
        var sourceTags = [
            "elective",
            "entity:\(elective.characterID)"
        ]
        if elective.bookFavorID != nil {
            sourceTags.append("book-favor")
        }
        if elective.proofPhotoURL?.nonEmpty != nil {
            sourceTags.append("photo")
        }
        if elective.proofLocationSummary?.nonEmpty != nil {
            sourceTags.append("place")
        }
        let facetSignals = normalizedTags(
            nil,
            additional: sourceTags.map(Optional.some) + [
                elective.title,
                elective.ask,
                elective.whyItMatters,
                elective.practiceShape
            ]
        )

        return LivedQuestReceipt(
            kind: .elective,
            questID: elective.id,
            title: elective.title,
            invitation: elective.ask,
            proofPrompt: elective.practiceShape,
            facets: facets(for: facetSignals, kind: .elective),
            sourceTags: sourceTags.sorted(),
            hasWrittenProof: elective.proof?.nonEmpty != nil
                || elective.proofLocationSummary?.nonEmpty != nil,
            hasVisualProof: elective.proofPhotoURL?.nonEmpty != nil,
            completedAt: completedAt,
            wasPromptedByBook: true
        )
    }

    private static func normalizedTags(
        _ raw: String?,
        additional: [String?]
    ) -> [String] {
        let values = ([raw] + additional)
            .compactMap { $0 }
            .flatMap { value in
                value
                    .components(separatedBy: CharacterSet(charactersIn: ",;\n"))
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                    .filter { !$0.isEmpty }
            }
        return Array(Set(values)).sorted()
    }

    private static func facets(
        for tags: [String],
        kind: LivedQuestKind
    ) -> [LivedWonderFacet] {
        let text = tags.joined(separator: " ")
        var result: [LivedWonderFacet] = []

        func include(_ facet: LivedWonderFacet, when terms: [String]) {
            guard terms.contains(where: text.contains), !result.contains(facet) else { return }
            result.append(facet)
        }

        include(.worldOtherness, when: [
            "animal", "bird", "creature", "plant", "nature", "weather", "sky",
            "world-otherness", "not-a-message", "history", "decay", "growth"
        ])
        include(.scriptFreedom, when: [
            "defiance", "borrowed-rule", "default", "rule", "routine", "goblin",
            "cost", "shadow-cost", "permission", "dehabituation"
        ])
        include(.selfAuthorship, when: [
            "make", "making", "mischief", "invent", "repair", "gift", "offering",
            "route", "detour", "self-authored", "reader-ritual"
        ])
        include(.personalLanguage, when: [
            "word", "name", "naming", "title", "definition", "language",
            "true-name", "sentence", "punctuation"
        ])
        include(.livingConnection, when: [
            "person", "people", "kindness", "coworker", "stranger", "share",
            "shared-wonder", "relationship", "witness", "offering"
        ])
        include(.deliberateReturn, when: [
            "return", "revisit", "anchor", "again", "difference", "remember"
        ])

        if result.isEmpty || kind == .playfulMission || kind == .wonderCompass || kind == .wickerDare {
            result.insert(.exactAttention, at: 0)
        }
        return Array(result.prefix(3))
    }
}

/// A compact, private vocabulary of what a kept page actually contained and
/// the conditions under which it was kept. It lets the continuity layer notice
/// across prose, photographs, voice attachments, and real-world context without
/// retaining a second copy of the source media or exporting an embedding.
struct AttentionFingerprint: Codable, Equatable {
    var subjectTokens: [String]
    var visualTokens: [String]
    var voiceTokens: [String]
    var contextTokens: [String]
    var modalities: [String]
    /// Stored fingerprints older than `currentVersion` are rebuilt rather than
    /// trusted. Version 1 counted photo bookkeeping ("photo", "likely",
    /// "portrait", "soft light"), voice flags ("true") and the Book's own
    /// prompts as things the reader noticed.
    var version: Int? = nil

    static let currentVersion = 2

    var patternTokens: [String] {
        Array(Set(subjectTokens + visualTokens + voiceTokens + contextTokens)).sorted()
    }

    var patternText: String { patternTokens.joined(separator: " ") }

    static func make(from page: BookPage) -> AttentionFingerprint {
        // Tags are left out on purpose. Almost every tag is bookkeeping
        // ("souvenir", "check-in-window:…", "braid", "local-model", "gemma"),
        // and counted as words they became a month's theme ("Diary, Then
        // Braid"), its returning language and its threads. What a page is
        // about lives in its words, its pictures and its voice.
        var subjectText = "\(Self.withoutColophon(page.userInput, type: page.type)) \(page.playerReply)"
        var visualText = ""
        var voiceText = ""
        var modalities = Set<String>()

        for asset in page.mediaAssets {
            // Only what the picture shows or the voice said. The rest of the
            // metadata is bookkeeping: which eye looked, how sure it was, a
            // default "soft light", a "true" flag. Counted as words, it made
            // every photo page "about" photos.
            switch asset.kind {
            case .bundledImage, .renderedImageFile, .photoLibraryAsset:
                modalities.insert("photo")
                visualText += " \(asset.caption) \(Self.contentText(of: asset, keys: Self.visualContentKeys))"
            case .audioFile:
                modalities.insert("voice")
                voiceText += " \(asset.caption) \(Self.contentText(of: asset, keys: Self.voiceContentKeys))"
            }
        }

        if page.userInput.nonEmpty != nil || page.playerReply.nonEmpty != nil {
            modalities.insert("words")
        }
        if page.type == .location || page.type == .anchor { modalities.insert("place") }
        if page.type == .weather { modalities.insert("weather") }

        var contextTokens: [String] = []
        if let context = page.context {
            contextTokens += context.weatherTags.map { "weather-\($0)" }
            if context.dayPart != "unknown" { contextTokens.append("hour-\(context.dayPart)") }
            if let score = context.bodyScore {
                if score <= 40 { contextTokens.append("body-low") }
                if score >= 70 { contextTokens.append("body-high") }
            }
            if let count = context.calendarEventCount {
                if count == 0 { contextTokens.append("tempo-open") }
                if count >= 3 { contextTokens.append("tempo-crowded") }
            }
            if let anchor = context.nearbyAnchorID {
                contextTokens.append("anchor-\(normalized(anchor))")
            }
        }

        // Prompt text is excluded on every Page. A prompt is what the Book
        // asked or offered (a quote and its author, a braid's "I braided
        // today."), not evidence of what the reader noticed.
        return AttentionFingerprint(
            subjectTokens: tokens(in: subjectText),
            visualTokens: tokens(in: visualText),
            voiceTokens: tokens(in: voiceText),
            contextTokens: Array(Set(contextTokens)).sorted(),
            modalities: modalities.sorted(),
            version: currentVersion
        )
    }

    /// Metadata fields that describe what a photograph shows. The current
    /// keep path writes the `attention…` ones; `scene`/`motifs`/`labels`/
    /// `subject` are the older spellings still in archives.
    static let visualContentKeys = [
        "attentionLabels", "attentionMotifs", "attentionSubject", "attentionScene",
        "attentionVisibleText", "scene", "motifs", "labels", "subject"
    ]

    static let voiceContentKeys = [BookPageMediaAsset.voiceTranscriptMetadataKey]

    private static func contentText(of asset: BookPageMediaAsset, keys: [String]) -> String {
        keys.compactMap { asset.metadata[$0] }.joined(separator: " ")
    }

    /// Every nightly braid ends "I kept the page: …". Counted, that
    /// closing line made "kept" and "page" the refrain of every month.
    static func withoutColophon(_ text: String, type: BookPageType) -> String {
        guard type == .bookOfYou, let range = BraidColophon.firstRange(in: text) else { return text }
        return String(text[..<range.lowerBound])
    }

    private static let stopWords: Set<String> = [
        "about", "after", "again", "anyway", "back", "because", "book", "could", "from", "have",
        "into", "kept", "page", "pages", "photo", "that", "their", "there",
        "these", "they", "this", "today", "voice", "were", "what", "when",
        "where", "which", "with", "would", "your"
    ]

    private static func tokens(in text: String) -> [String] {
        Array(Set(text
            .lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
            .map(normalized)
            .filter { $0.count >= 4 && !stopWords.contains($0) && !$0.contains(where: \.isNumber) }
        )).sorted()
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: " ", with: "-")
    }
}

// MARK: - The Sensory Loom

/// One typed, inspectable fact the Book learned while a Page was being kept.
/// Observations remain beside the vectors so a similarity can always be
/// translated back into a human-readable receipt.
struct SensoryObservation: Codable, Equatable, Hashable {
    enum Dimension: String, Codable, Equatable {
        case modality
        case subject
        case palette
        case brightness
        case composition
        case visibleText
        case voiceDuration
        case voiceRate
        case voicePause
        case voicePitchRange
        case voiceCadence
        case voiceEnergy
        case weather
        case dayPart
        case place
        case innerWeather
    }

    var dimension: Dimension
    var value: String
    var confidence: Float
    var extractorID: String
}

/// A vector kept in its own semantic lane. The Loom deliberately does not
/// flatten image, language, voice, and context into one number-cloud: the Book
/// must be able to say which senses recognized each other.
struct SensoryVector: Codable, Equatable {
    enum Kind: String, Codable, Equatable {
        case languageSemantic
        case visualSemantic
        case voiceSemantic
        case contextSemantic
        case visualFeaturePrint
        case acousticProsody
    }

    var kind: Kind
    var modelID: String
    var values: [Float]

    init(kind: Kind, modelID: String, values: [Float]) {
        self.kind = kind
        self.modelID = modelID
        self.values = Self.normalized(values)
    }

    func cosineSimilarity(to other: SensoryVector) -> Double? {
        guard kind != .visualFeaturePrint,
              modelID == other.modelID,
              values.count == other.values.count,
              !values.isEmpty else { return nil }
        let dot = zip(values, other.values).reduce(Float.zero) { $0 + $1.0 * $1.1 }
        guard dot.isFinite else { return nil }
        return Double(max(-1, min(1, dot)))
    }

    private static func normalized(_ input: [Float]) -> [Float] {
        let magnitudeSquared = input.reduce(Float.zero) { $0 + $1 * $1 }
        guard magnitudeSquared.isFinite, magnitudeSquared > 0 else { return [] }
        let magnitude = sqrt(magnitudeSquared)
        return input.map { $0 / magnitude }
    }
}

/// The durable multi-vector folio attached to a kept Page. Extractor/model IDs
/// make re-embedding explicit when the Loom improves; older saves simply have
/// no folio and continue to decode normally.
struct SensoryFolio: Codable, Equatable {
    static let currentSchemaVersion = 2

    var schemaVersion: Int
    var observations: [SensoryObservation]
    var vectors: [SensoryVector]

    init(
        schemaVersion: Int = currentSchemaVersion,
        observations: [SensoryObservation] = [],
        vectors: [SensoryVector] = []
    ) {
        self.schemaVersion = schemaVersion
        self.observations = observations
        self.vectors = vectors
    }

    func vector(_ kind: SensoryVector.Kind) -> SensoryVector? {
        vectors.first { $0.kind == kind }
    }

    func values(for dimension: SensoryObservation.Dimension) -> [String] {
        observations
            .filter { $0.dimension == dimension }
            .map(\.value)
    }

    var modalities: Set<String> {
        Set(values(for: .modality))
    }
}

/// A compact, inspectable reading of the amplitude envelope captured while a
/// kept voice note is recorded. It is deliberately not speech recognition and
/// never attempts to infer emotion: it records only audible activity, pauses,
/// phrase shape, and dynamic range. The human-readable labels travel beside
/// the scalar receipt in the Page's media metadata.
struct VoiceCadenceReceipt: Codable, Equatable {
    static let modelID = "sensory-loom-prosody-v1"

    var durationSeconds: Double
    var sampleCount: Int
    var activeRatio: Double
    var pauseCount: Int
    var meanPauseSeconds: Double
    var meanPhraseSeconds: Double
    var meanPowerDB: Double
    var dynamicRangeDB: Double
    var cadenceLabel: String
    var pauseLabel: String
    var energyLabel: String

    static func analyze(
        decibels: [Float],
        sampleInterval: TimeInterval,
        duration: TimeInterval
    ) -> VoiceCadenceReceipt? {
        let samples = decibels.filter(\.isFinite).map { min(0, max(-80, Double($0))) }
        guard samples.count >= 4, sampleInterval > 0, duration > 0 else { return nil }

        let sorted = samples.sorted()
        let noiseFloor = sorted[min(sorted.count - 1, sorted.count / 5)]
        // An adaptive floor tolerates a fan or a café, while the caps keep a
        // very quiet room from treating recorder hiss as a spoken phrase.
        let activeThreshold = min(-30, max(-48, noiseFloor + 8))
        let active = samples.map { $0 >= activeThreshold }
        let activeSamples = zip(samples, active).compactMap { value, isActive in isActive ? value : nil }
        guard !activeSamples.isEmpty else { return nil }

        let runs = booleanRuns(active)
        let phraseDurations = runs
            .filter(\.value)
            .map { Double($0.count) * sampleInterval }
        let pauseDurations = runs.enumerated().compactMap { index, run -> Double? in
            guard !run.value, index > 0, index < runs.count - 1 else { return nil }
            let seconds = Double(run.count) * sampleInterval
            return seconds >= 0.35 ? seconds : nil
        }

        let activeRatio = Double(active.filter { $0 }.count) / Double(active.count)
        let meanPause = mean(pauseDurations)
        let meanPhrase = mean(phraseDurations)
        let meanPower = mean(activeSamples)
        let lower = percentile(activeSamples, fraction: 0.15)
        let upper = percentile(activeSamples, fraction: 0.85)
        let dynamicRange = max(0, upper - lower)

        let cadence: String
        if activeRatio < 0.28 {
            cadence = "sparse fragments"
        } else if phraseDurations.count >= 3, meanPhrase < 1.4 {
            cadence = "short bursts"
        } else if meanPause >= 1.2 {
            cadence = "long-paused phrases"
        } else if meanPhrase >= 3.0, activeRatio >= 0.62 {
            cadence = "continuous flow"
        } else {
            cadence = "measured phrases"
        }

        let pause: String
        if pauseDurations.isEmpty {
            pause = "nearly continuous"
        } else if meanPause >= 1.2 {
            pause = "long pauses"
        } else if meanPause >= 0.6 {
            pause = "clear pauses"
        } else {
            pause = "brief pauses"
        }

        let energy: String
        if meanPower < -30 {
            energy = "hushed"
        } else if dynamicRange >= 16 {
            energy = "high contrast"
        } else if dynamicRange >= 8 {
            energy = "varied"
        } else {
            energy = "even"
        }

        return VoiceCadenceReceipt(
            durationSeconds: duration,
            sampleCount: samples.count,
            activeRatio: activeRatio,
            pauseCount: pauseDurations.count,
            meanPauseSeconds: meanPause,
            meanPhraseSeconds: meanPhrase,
            meanPowerDB: meanPower,
            dynamicRangeDB: dynamicRange,
            cadenceLabel: cadence,
            pauseLabel: pause,
            energyLabel: energy
        )
    }

    var metadata: [String: String] {
        [
            "voiceAnalysisModel": Self.modelID,
            "durationSeconds": String(format: "%.3f", durationSeconds),
            "voiceCadence": cadenceLabel,
            "voicePause": pauseLabel,
            "voiceEnergy": energyLabel,
            "voiceActiveRatio": String(format: "%.3f", activeRatio),
            "voicePauseCount": "\(pauseCount)",
            "voiceMeanPauseSeconds": String(format: "%.3f", meanPauseSeconds),
            "voiceMeanPhraseSeconds": String(format: "%.3f", meanPhraseSeconds),
            "voiceMeanPowerDB": String(format: "%.3f", meanPowerDB),
            "voiceDynamicRangeDB": String(format: "%.3f", dynamicRangeDB)
        ]
    }

    var vectorValues: [Float] {
        let pausesPerMinute = durationSeconds > 0 ? Double(pauseCount) * 60 / durationSeconds : 0
        return [
            Float(min(1, max(0, activeRatio))),
            Float(min(1, pausesPerMinute / 12)),
            Float(min(1, meanPauseSeconds / 3)),
            Float(min(1, meanPhraseSeconds / 6)),
            Float(min(1, dynamicRangeDB / 30)),
            Float(min(1, max(0, (meanPowerDB + 60) / 60)))
        ]
    }

    private struct BooleanRun {
        var value: Bool
        var count: Int
    }

    private static func booleanRuns(_ values: [Bool]) -> [BooleanRun] {
        var result: [BooleanRun] = []
        for value in values {
            if result.last?.value == value {
                result[result.count - 1].count += 1
            } else {
                result.append(BooleanRun(value: value, count: 1))
            }
        }
        return result
    }

    private static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    private static func percentile(_ values: [Double], fraction: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let index = Int((Double(sorted.count - 1) * min(1, max(0, fraction))).rounded())
        return sorted[index]
    }
}

/// A public source that entered a kept Page through an explicit Book window.
/// Keeping this as typed provenance prevents later bindings from presenting a
/// generated summary as if it were the source itself.
struct BookPageExternalAttachment: Codable, Equatable, Identifiable {
    var id: String
    var kind: String
    var filePath: String
    var typeIdentifier: String
    var originalFilename: String?
}

extension BookPageExternalAttachment {
    /// Shared documents are kept by absolute path in the App Group container,
    /// which moves when a Book is restored into another install. Decode re-roots
    /// a stale path, as media assets do.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        kind = try values.decode(String.self, forKey: .kind)
        filePath = MonthlyIssueMediaPath.relocatingMissing(try values.decode(String.self, forKey: .filePath))
        typeIdentifier = try values.decode(String.self, forKey: .typeIdentifier)
        originalFilename = try values.decodeIfPresent(String.self, forKey: .originalFilename)
    }
}

struct BookPageExternalReference: Codable, Equatable {
    var title: String
    var sourceName: String
    var url: String
    var fetchedAt: Date?
    var provenance: String
    /// Present for receipts written by the Share Extension. Optional fields
    /// keep older public-reference Pages migration-safe.
    var captureID: String?
    var wasPromptedByBook: Bool?
    var learningAllowed: Bool?
    var weavingAllowed: Bool?
    /// Durable app-group paths for non-image documents as well as the original
    /// image files. Optional keeps pre-extension archives migration-safe.
    var attachments: [BookPageExternalAttachment]?

    var allowsLearning: Bool { learningAllowed != false }
    var allowsWeaving: Bool { weavingAllowed != false }

    static func from(surface: SurfacePage) -> BookPageExternalReference? {
        let metadata = surface.payload.metadata
        guard let rawURL = metadata["url"],
              let url = URL(string: rawURL),
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            return nil
        }
        let fetchedAt = metadata["fetchedAt"].flatMap { ISO8601DateFormatter().date(from: $0) }
        return BookPageExternalReference(
            title: metadata["sourceTitle"]?.nonEmpty ?? surface.payload.headline,
            sourceName: metadata["sourceName"]?.nonEmpty ?? url.host ?? "the public web",
            url: rawURL,
            fetchedAt: fetchedAt,
            provenance: metadata["provenance"]?.nonEmpty ?? "public-reference",
            captureID: nil,
            wasPromptedByBook: nil,
            learningAllowed: nil,
            weavingAllowed: nil,
            attachments: nil
        )
    }
}

/// The receipt joining a kept Page to one real person's thread. It records the
/// Book's offer and the reader's own aftermath separately; it never records an
/// invented response or an inferred feeling for the other person.
struct RelationshipPageReceipt: Codable, Equatable {
    enum Kind: String, Codable, Equatable {
        case foundGift
        case favor
        case witness
    }

    var personID: String
    var personName: String
    var kind: Kind
    var bookOffer: String
    var readerAftermath: String?
    var sharedInterest: String?
    var relationshipMode: String?
    var evidenceAuthority: String

    static func from(surface: SurfacePage, readerInput: String) -> RelationshipPageReceipt? {
        let metadata = surface.payload.metadata
        guard let personID = metadata["personID"]?.nonEmpty,
              let personName = metadata["personName"]?.nonEmpty else {
            return nil
        }
        let kind: Kind
        if metadata["relationshipFoundGift"] == "true" {
            kind = .foundGift
        } else if metadata["playfulMissionID"] != nil || metadata["personCharge"] == "true" {
            kind = .favor
        } else {
            kind = .witness
        }
        let trimmed = readerInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let marker = "\n\nMargin note: "
        let aftermath: String?
        if let range = trimmed.range(of: marker, options: .backwards) {
            aftermath = String(trimmed[range.upperBound...])
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .nonEmpty
        } else if kind == .favor, !trimmed.isEmpty, trimmed != surface.payload.body {
            aftermath = trimmed
        } else {
            aftermath = nil
        }
        return RelationshipPageReceipt(
            personID: personID,
            personName: personName,
            kind: kind,
            bookOffer: surface.prompt,
            readerAftermath: aftermath,
            sharedInterest: metadata["sharedInterest"]?.nonEmpty,
            relationshipMode: metadata["relationshipMode"]?.nonEmpty,
            evidenceAuthority: aftermath == nil ? "book-offer-only" : "reader-authored-aftermath"
        )
    }
}

struct BookPage: Codable, Identifiable, Equatable {
    var id: String
    var type: BookPageType
    var createdAt: Date
    var promptText: String
    /// Legacy archive body slot. Despite its name, generated Pages also store
    /// the Book's prose here. Never infer authorship from this field; use
    /// `readerContributions`, `readerAuthoredTextForAnalysis`, or
    /// `bookAuthoredText`.
    var userInput: String
    var playerReply: String
    var tags: [String]
    var usedInBookOfYou: Bool
    var sourceID: String
    var origin: BookPageOrigin
    var privacy: BookPagePrivacy
    var promptVersion: String?
    var mediaAssets: [BookPageMediaAsset]
    var context: BookPageContextSnapshot?
    var attentionFingerprint: AttentionFingerprint?
    /// The richer, versioned successor to `attentionFingerprint`. The compact
    /// fingerprint remains for migration and cheap lexical fallbacks; this
    /// folio preserves separate semantic lanes for the Sensory Loom.
    var sensoryFolio: SensoryFolio?
    /// Legacy save-file field. New pages leave this nil.
    var hiddenMagicFinding: HiddenMagicFinding?
    /// Present when this archive page is a fully-bound weekly issue. Optional
    /// keeps older archives source-compatible and avoids flattening a whole
    /// magazine into tags that cannot reconstruct its reader.
    var weeklyIssueArtifact: KeptWeeklyIssueArtifact?
    /// Present when this archive page is a fully-bound monthly edition. Optional
    /// for the same reasons as `weeklyIssueArtifact`: older archives decode
    /// without it, and a whole edition can't be flattened into tags.
    var monthlyEditionArtifact: KeptMonthlyEditionArtifact?
    /// Present when this Page is a fully bound chaptered annual. Seasonal
    /// digital volumes use `monthlyEditionArtifact`; the true annual keeps its
    /// chapter structure here.
    var annualEditionArtifact: KeptAnnualEditionArtifact?
    /// The exact locally-drawn cards and the reader's own observations.
    var tarotReadingArtifact: TarotReadingArtifact?
    /// Typed public provenance retained beyond transient Surface metadata.
    var externalReference: BookPageExternalReference?
    /// Typed relational receipt used by The Company You Kept.
    var relationshipReceipt: RelationshipPageReceipt?
    /// Typed proof that a Page commissioned something in ordinary life and the
    /// reader brought evidence back.
    var livedQuestReceipt: LivedQuestReceipt?
    /// What was alive in this Page's photograph, as a detector saw it.
    ///
    /// A typed field rather than a metadata string for the same reason every
    /// receipt above it is one: Surface metadata is transient and does not
    /// survive a keep, and a bestiary assembled from prose would be the Book
    /// quoting itself as evidence. Nil means nothing ever looked.
    var creatureSightings: [CreatureSighting]?
    /// Everything the desk Page knew about itself when it was kept: its story
    /// setting, the Cast it seated, the thread it belonged to, the world event
    /// it came from. A kept Page keeps all of it. Nil only for Pages kept
    /// before this was carried across, which is where that record went
    /// missing. Stored as it arrived; anything leaving the device filters at
    /// its own boundary.
    var metadata: [String: String]?

    init(
        id: String = UUID().uuidString,
        type: BookPageType,
        createdAt: Date = Date(),
        promptText: String,
        userInput: String = "",
        playerReply: String = "",
        tags: [String] = [],
        usedInBookOfYou: Bool = false,
        sourceID: String? = nil,
        origin: BookPageOrigin? = nil,
        privacy: BookPagePrivacy = .privateLocal,
        promptVersion: String? = nil,
        mediaAssets: [BookPageMediaAsset] = [],
        context: BookPageContextSnapshot? = nil,
        attentionFingerprint: AttentionFingerprint? = nil,
        sensoryFolio: SensoryFolio? = nil,
        hiddenMagicFinding: HiddenMagicFinding? = nil,
        weeklyIssueArtifact: KeptWeeklyIssueArtifact? = nil,
        monthlyEditionArtifact: KeptMonthlyEditionArtifact? = nil,
        annualEditionArtifact: KeptAnnualEditionArtifact? = nil,
        tarotReadingArtifact: TarotReadingArtifact? = nil,
        externalReference: BookPageExternalReference? = nil,
        relationshipReceipt: RelationshipPageReceipt? = nil,
        livedQuestReceipt: LivedQuestReceipt? = nil,
        creatureSightings: [CreatureSighting]? = nil,
        metadata: [String: String]? = nil
    ) {
        self.id = id
        self.type = type
        self.createdAt = createdAt
        self.promptText = promptText
        self.userInput = userInput
        self.playerReply = playerReply
        self.tags = tags
        self.usedInBookOfYou = usedInBookOfYou
        self.sourceID = sourceID ?? type.rawValue
        self.origin = origin ?? (type == .bookOfYou ? .generated : .userAuthored)
        self.privacy = privacy
        self.promptVersion = promptVersion
        self.mediaAssets = mediaAssets
        self.context = context
        self.attentionFingerprint = attentionFingerprint
        self.sensoryFolio = sensoryFolio
        self.hiddenMagicFinding = hiddenMagicFinding
        self.weeklyIssueArtifact = weeklyIssueArtifact
        self.monthlyEditionArtifact = monthlyEditionArtifact
        self.annualEditionArtifact = annualEditionArtifact
        self.tarotReadingArtifact = tarotReadingArtifact
        self.externalReference = externalReference
        self.relationshipReceipt = relationshipReceipt
        self.livedQuestReceipt = livedQuestReceipt
        self.creatureSightings = creatureSightings
        self.metadata = metadata
    }

    enum CodingKeys: String, CodingKey {
        case id
        case type
        case createdAt
        case promptText
        case userInput
        case playerReply
        case tags
        case usedInBookOfYou
        case sourceID
        case origin
        case privacy
        case promptVersion
        case mediaAssets
        case context
        case attentionFingerprint
        case sensoryFolio
        case hiddenMagicFinding
        case weeklyIssueArtifact
        case monthlyEditionArtifact
        case annualEditionArtifact
        case tarotReadingArtifact
        case externalReference
        case relationshipReceipt
        case livedQuestReceipt
        case creatureSightings
        case metadata
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(BookPageType.self, forKey: .type)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        promptText = try container.decode(String.self, forKey: .promptText)
        userInput = try container.decodeIfPresent(String.self, forKey: .userInput) ?? ""
        playerReply = try container.decodeIfPresent(String.self, forKey: .playerReply) ?? ""
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        usedInBookOfYou = try container.decodeIfPresent(Bool.self, forKey: .usedInBookOfYou) ?? false
        sourceID = try container.decodeIfPresent(String.self, forKey: .sourceID) ?? type.rawValue
        origin = try container.decodeIfPresent(BookPageOrigin.self, forKey: .origin) ?? (type == .bookOfYou ? .generated : .userAuthored)
        privacy = try container.decodeIfPresent(BookPagePrivacy.self, forKey: .privacy) ?? .privateLocal
        promptVersion = try container.decodeIfPresent(String.self, forKey: .promptVersion)
        mediaAssets = try container.decodeIfPresent([BookPageMediaAsset].self, forKey: .mediaAssets) ?? []
        context = try container.decodeIfPresent(BookPageContextSnapshot.self, forKey: .context)
        attentionFingerprint = try container.decodeIfPresent(AttentionFingerprint.self, forKey: .attentionFingerprint)
        sensoryFolio = try container.decodeIfPresent(SensoryFolio.self, forKey: .sensoryFolio)
        hiddenMagicFinding = try container.decodeIfPresent(HiddenMagicFinding.self, forKey: .hiddenMagicFinding)
        weeklyIssueArtifact = try container.decodeIfPresent(KeptWeeklyIssueArtifact.self, forKey: .weeklyIssueArtifact)
        monthlyEditionArtifact = try container.decodeIfPresent(KeptMonthlyEditionArtifact.self, forKey: .monthlyEditionArtifact)
        annualEditionArtifact = try container.decodeIfPresent(KeptAnnualEditionArtifact.self, forKey: .annualEditionArtifact)
        tarotReadingArtifact = try container.decodeIfPresent(TarotReadingArtifact.self, forKey: .tarotReadingArtifact)
        externalReference = try container.decodeIfPresent(BookPageExternalReference.self, forKey: .externalReference)
        relationshipReceipt = try container.decodeIfPresent(RelationshipPageReceipt.self, forKey: .relationshipReceipt)
        livedQuestReceipt = try container.decodeIfPresent(LivedQuestReceipt.self, forKey: .livedQuestReceipt)
        creatureSightings = try container.decodeIfPresent([CreatureSighting].self, forKey: .creatureSightings)
        metadata = try container.decodeIfPresent([String: String].self, forKey: .metadata)
    }
}

// MARK: - Who wrote what
//
// Everything below answers one question — which parts of this Page are the
// reader's — and they are not interchangeable. Reaching for the wrong one is
// how the Book ends up quoting its own prose back as evidence that it read
// somebody, which is the single most damaging thing it can get wrong: the
// reader is the one person guaranteed to notice.
//
// Pick by what you are about to do:
//
//   Showing the Page its own text        `archivePreviewText`
//     Display only. Falls back to `promptText`, so it will happily hand you the
//     Book's writing. Never use it to make a claim about the reader.
//
//   Quoting the reader back at them      `reflectiveMaterial`
//     Their words, or failing that the choices they actually made, rendered as
//     prose. Nil when the Page holds neither — which is the correct answer for
//     a Page the Book wrote by itself.
//
//   Measuring their language             `readerAuthoredTextForAnalysis`
//     Their sentences only, joined. Excludes choices, because "You chose the
//     blue door" is the Book's phrasing of a decision, not the reader's diction.
//     Use this for word counts, echoes, manner, and rut detection.
//
//   Asking whether a Page may be used    `canSupplyReflectiveMaterial`
//     Deliberately wider than `reflectiveMaterial`: a photograph the reader
//     took is unmistakably theirs and has nothing to put in quotation marks.
//
//   The other side of the line           `bookAuthoredText`
//
// The relationships between them are invariants, not coincidences, and
// `ReflectiveMaterialProvenanceTests` pins them so a later change cannot
// quietly break one:
//
//   readerAuthoredTextForAnalysis != nil  ⟹  reflectiveMaterial == it
//   reflectiveMaterial != nil             ⟹  canSupplyReflectiveMaterial
//   canSupplyReflectiveMaterial           ⟺  hasReaderContribution
//
// All of them derive from `readerContributions`, which is the ground truth and
// the only place that decides what an atom is.


/// Answers about the whole archive, computed once per version of it.
///
/// Several of the Book's noticing passes ask questions that range over every
/// Page the reader has ever kept — which connections keep recurring, how their
/// seeing has changed, which of those the Book has already spoken about. They
/// are pure functions of the archive, and the archive changes only when the
/// reader keeps or edits something, but they were recomputed on every desk
/// build. Bisected on a ninety-day archive, three of them cost roughly 310ms of
/// the notices adapter's 386ms, and the desk is rebuilt many times a session.
///
/// The key is a cheap fingerprint of the archive — identities and lengths, no
/// tokenising — so an added or edited Page produces a different answer rather
/// than a stale one. Callers add a `salt` for anything else the computation
/// reads, such as the day it is being asked about.
enum ArchiveMemo {
    private final class Box<T> {
        let value: T
        init(_ value: T) { self.value = value }
    }

    /// Small on purpose. This holds answers about one reader's archive at one
    /// version of it; older versions are dead the moment a Page is kept. Sized
    /// for a whole desk build's worth of questions with room to spare: several
    /// callers key by hour or by cadence slot as well as by archive, and a
    /// table that resets mid-build would make the memo a cost rather than a
    /// saving.
    private static let capacity = 160
    private static let lock = NSLock()
    nonisolated(unsafe) private static var store: [String: AnyObject] = [:]

    static func value<T>(
        _ label: String,
        days: [BookDay],
        salt: String = "",
        compute: () -> T
    ) -> T {
        let key = "\(label)|\(salt)|\(fingerprint(of: days))"
        lock.lock()
        let hit = store[key] as? Box<T>
        lock.unlock()
        if let hit { return hit.value }

        let made = compute()
        lock.lock()
        if store.count >= capacity { store.removeAll(keepingCapacity: true) }
        store[key] = Box(made)
        lock.unlock()
        return made
    }

    /// Identity and length only: enough to notice a kept Page, an edited one,
    /// or a deleted one, without paying to read any of them.
    static func fingerprint(of days: [BookDay]) -> Int {
        var hasher = Hasher()
        hasher.combine(days.count)
        for day in days {
            hasher.combine(day.id)
            hasher.combine(day.pages.count)
            for page in day.pages {
                hasher.combine(page.id)
                // Byte lengths: as good a change signal as character counts,
                // and constant time, where `count` walks every grapheme of
                // every Page on every memo lookup.
                hasher.combine(page.userInput.utf8.count)
                hasher.combine(page.playerReply.utf8.count)
            }
        }
        return hasher.finalize()
    }
}


/// Derived fingerprints, computed once per Page rather than once per reader.
///
/// `AttentionFingerprint.make` tokenises and normalises a Page's whole text.
/// Pages kept before fingerprints existed carry none, so `resolved…` recomputed
/// it on every access — and five adapters walk the entire archive on every desk
/// build. Sampled on a ninety-day archive, tokenising was the single hottest
/// thing in the app: the candidate pool cost 2.1 seconds, of which the great
/// majority was this, recomputed for the same unchanged Pages over and over.
///
/// The key is the Page's identity plus cheap hashes of everything `make` reads,
/// so an edited Page gets a fresh fingerprint rather than a stale one. Nothing
/// here is persisted: it is a within-process memo, and it deliberately holds no
/// Page — only the derived value.
enum AttentionFingerprintMemo {
    private struct Key: Hashable {
        var id: String
        var input: Int
        var reply: Int
        var tags: Int
        var assets: Int
    }

    /// Enough for a long archive, and a hard reset rather than an LRU: this is
    /// a hot path, and the eviction policy matters far less than never blocking
    /// on one.
    private static let capacity = 4_000
    private static let lock = NSLock()
    nonisolated(unsafe) private static var memo: [Key: AttentionFingerprint] = [:]

    static func fingerprint(for page: BookPage) -> AttentionFingerprint {
        let key = Key(
            id: page.id,
            input: page.userInput.hashValue,
            reply: page.playerReply.hashValue,
            tags: page.tags.hashValue,
            assets: page.mediaAssets.count
        )
        lock.lock()
        let hit = memo[key]
        lock.unlock()
        if let hit { return hit }

        let made = AttentionFingerprint.make(from: page)
        lock.lock()
        if memo.count >= capacity { memo.removeAll(keepingCapacity: true) }
        memo[key] = made
        lock.unlock()
        return made
    }
}

/// The Curator asks seventy-nine source adapters for candidates, and a great
/// many of them read the reader's own words back out of every Page in the
/// archive. `readerContributions` re-parses that prose from scratch on every
/// call — and `readerAuthoredTexts`, `hasReaderPhotograph`, and their siblings
/// each call it again. On one launch profile it was the single largest cost in
/// the whole desk build.
///
/// The key is the Page's identity plus cheap hashes of everything the parse
/// reads, so an edited Page gets a fresh answer rather than a stale one. Like
/// the fingerprint memo above, this is a within-process cache holding only the
/// derived value, and it is locked because the desk build runs detached while
/// the main actor may be parsing the same Page for a sheet.
enum ReaderContributionMemo {
    private struct Key: Hashable {
        var id: String
        var input: Int
        var reply: Int
        var tags: Int
        var origin: Int
        var assets: Int
    }

    /// Deliberately far above the fingerprint memo's four thousand. That
    /// ceiling is a hard reset, not an eviction, and a reader whose archive is
    /// larger than the table would clear it partway through every desk build
    /// and pay the parse again: at four and a half thousand Pages the reset
    /// alone cost thirty percent of the saving. This is a ceiling for a very
    /// long archive, not a working set — a Book of five hundred Pages only ever
    /// holds five hundred.
    private static let capacity = 20_000
    private static let lock = NSLock()
    nonisolated(unsafe) private static var memo: [Key: [BookPage.ReaderContribution]] = [:]

    static func contributions(for page: BookPage) -> [BookPage.ReaderContribution] {
        var assetHasher = Hasher()
        for asset in page.mediaAssets {
            assetHasher.combine(asset.id)
            assetHasher.combine(asset.kind)
            assetHasher.combine(asset.voiceTranscript)
            assetHasher.combine(asset.metadata)
        }
        let key = Key(
            id: page.id,
            input: page.userInput.hashValue,
            reply: page.playerReply.hashValue,
            tags: page.tags.hashValue,
            origin: page.origin.rawValue.hashValue,
            assets: assetHasher.finalize()
        )
        lock.lock()
        let hit = memo[key]
        lock.unlock()
        if let hit { return hit }

        let made = page.computedReaderContributions
        lock.lock()
        if memo.count >= capacity { memo.removeAll(keepingCapacity: true) }
        memo[key] = made
        lock.unlock()
        return made
    }
}

/// On early Inscription builds, the first kept sentence was stored inside the
/// Page's whole rendered response:
///
///     [Book arrival] You gave the page this line: "[reader sentence]." [Book reply]
///
/// That value was then saved as both a SelfFact and a `userAuthored` Souvenir,
/// so later systems could mistake every word in it for the reader's. Keep this
/// parser beside the atomic authorship boundary: new saves contain only the
/// sentence, while old archives are separated without rewriting their files.
enum OnboardingFirstSouvenirProvenance {
    struct LegacyParts: Equatable {
        var readerSentence: String
        var bookText: String
    }

    private static let readerMarker = "You gave the page this line: \""
    private static let bookReplyMarkers = [
        "\" The Page answered",
        "\" The page waited"
    ]

    static func legacyParts(in storedValue: String) -> LegacyParts? {
        let value = storedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let readerRange = value.range(of: readerMarker) else { return nil }
        let replyRanges = bookReplyMarkers.compactMap { marker in
            value.range(of: marker, range: readerRange.upperBound..<value.endIndex)
        }
        guard let replyRange = replyRanges.min(by: { $0.lowerBound < $1.lowerBound }) else {
            return nil
        }

        let readerSentence = String(value[readerRange.upperBound..<replyRange.lowerBound])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !readerSentence.isEmpty else { return nil }

        // Each reply marker begins with the closing quote and one separating
        // space. Keep the Book's response, but remove the wrapper around the
        // reader's sentence so the two authors can be rendered separately.
        let replyStart = value.index(replyRange.lowerBound, offsetBy: 2)
        let before = String(value[..<readerRange.lowerBound])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let after = String(value[replyStart...])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let bookText = [before, after]
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        return LegacyParts(readerSentence: readerSentence, bookText: bookText)
    }

    /// Returns only the words the reader supplied. Plain values are the current
    /// storage shape. A legacy-looking value that cannot be separated returns
    /// nil rather than laundering the whole rendered Page into reader evidence.
    static func readerSentence(from storedValue: String?) -> String? {
        guard let value = storedValue?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return nil }
        if let legacy = legacyParts(in: value) {
            return legacy.readerSentence
        }
        guard !value.contains(readerMarker) else { return nil }
        return value
    }
}

extension BookPage {
    /// One atomic thing the reader actually contributed to a kept Page.
    ///
    /// A kept Page is not an authorship unit. Generated Story Pages, letters,
    /// readings, and other prepared Pages commonly store the Book's prose in
    /// `userInput`, sometimes with a reply appended to the same string. These
    /// atoms are the only parts later systems may call the reader's own.
    struct ReaderContribution: Equatable {
        enum Kind: String, Equatable {
            case sentence
            case fictionChoice
            case photograph
            case audioRecording
        }

        var kind: Kind
        var text: String?
        var mediaAssetID: String?
    }

    private static let embeddedReaderSentencePrefixes = [
        "Margin note:", "Reader:", "You:", "Your note:",
        "Your field report:", "Souvenir:"
    ]

    var hasEmbeddedReaderContributionLabels: Bool {
        userInput
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .contains { line in
                Self.embeddedReaderSentencePrefixes.contains(where: { line.hasPrefix($0) })
                    || line.hasPrefix("Listening note:")
                    || line.hasPrefix("Filed sentence (")
                    || line.hasPrefix("Chosen path:")
                    || line.hasPrefix("You sided with ")
            }
    }

    /// Prose authored by the Book or its Cast. A reader keeping it does not
    /// transfer authorship to them.
    var bookAuthoredText: String? {
        if tags.contains("onboarding-first-souvenir"),
           let legacy = OnboardingFirstSouvenirProvenance.legacyParts(in: userInput) {
            return legacy.bookText.nonEmpty
        }
        // Some interactive leaves archive the Reader's exact response in both
        // the visible body slot and the reply slot. The duplicate is still one
        // Reader sentence; it must not become Book-authored prose as well.
        if let reply = playerReply.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty,
           userInput.trimmingCharacters(in: .whitespacesAndNewlines) == reply {
            return nil
        }
        let dynamicallyBookWritten = tags.contains("earned-label")
            || tags.contains("sentence-mastery")
            // Symmetric with `readerContributions`: a page the reader replied to
            // was written by the Book, so its prose belongs on this side of the
            // boundary rather than falling through as nobody's.
            || !playerReply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard origin == .generated
                || origin == .simulated
                || dynamicallyBookWritten
                || (origin == .userAuthored && hasEmbeddedReaderContributionLabels)
        else { return nil }
        let readerLinePrefixes = [
            "Margin note:", "Reader:", "You:", "Your note:",
            "Your field report:", "Souvenir:", "Listening note:",
            "Chosen path:", "You sided with "
        ]
        let lines = userInput
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
        var skipReaderBlock = false
        var readerBlockHasContent = false
        let bookLines = lines.compactMap { line -> String? in
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if skipReaderBlock {
                if trimmed.isEmpty {
                    if readerBlockHasContent {
                        skipReaderBlock = false
                        readerBlockHasContent = false
                    }
                    return line
                }
                readerBlockHasContent = true
                return nil
            }
            if trimmed.hasPrefix("Filed sentence (") {
                skipReaderBlock = true
                readerBlockHasContent = false
                return nil
            }
            if readerLinePrefixes.contains(where: { trimmed.hasPrefix($0) }) {
                if Self.embeddedReaderSentencePrefixes.contains(where: { trimmed.hasPrefix($0) })
                    || trimmed.hasPrefix("Listening note:") {
                    skipReaderBlock = true
                    readerBlockHasContent = true
                }
                return nil
            }
            return line
        }
        return bookLines
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .nonEmpty
    }

    /// Reader contributions recovered from both current storage and older
    /// compound `userInput` records. The latter used stable visible labels such
    /// as `Margin note:` and `Reader:`, so they can be separated without
    /// guessing from the prose itself.
    var readerContributions: [ReaderContribution] {
        ReaderContributionMemo.contributions(for: self)
    }

    /// The uncached parse. Everything it reads is covered by the memo's key.
    fileprivate var computedReaderContributions: [ReaderContribution] {
        var contributions: [ReaderContribution] = []
        var seen = Set<String>()

        func append(_ kind: ReaderContribution.Kind, text raw: String? = nil, mediaAssetID: String? = nil) {
            let text = raw?
                .split(whereSeparator: { $0.isWhitespace })
                .joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .nonEmpty
            guard text != nil || mediaAssetID != nil else { return }
            let key = "\(kind.rawValue)|\(text?.lowercased() ?? "")|\(mediaAssetID ?? "")"
            guard seen.insert(key).inserted else { return }
            contributions.append(ReaderContribution(kind: kind, text: text, mediaAssetID: mediaAssetID))
        }

        let reply = playerReply.trimmingCharacters(in: .whitespacesAndNewlines)
        if !reply.isEmpty {
            append(.sentence, text: reply)
        }

        var input = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        // A Pagewright page stores the reader's note, then its own list of the
        // scraps it used ("Scraps bound here: Photograph: …"). Only the note is
        // theirs; a page kept without a note holds no sentence of theirs at all.
        if sourceID == "pagewright" || tags.contains("pagewright") {
            if let range = input.range(of: "\n\nScraps bound here:") {
                input = String(input[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            } else if input.split(separator: "\n").allSatisfy({ $0.contains(": ") }) {
                input = ""
            }
        }
        let hasEmbeddedLabels = hasEmbeddedReaderContributionLabels
        let dynamicallyBookWritten = tags.contains("earned-label")
            || tags.contains("sentence-mastery")
            // A reply is what a reader gives to something already written. Its
            // presence is the tell that `userInput` is the Book's prose and not
            // theirs, whatever `origin` happens to say — letters and readings
            // are frequently stored with the default origin. Without this, a
            // generated letter's own words come back as the reader's language,
            // and the Book ends up quoting its fiction to them as if they had
            // written it.
            || !reply.isEmpty
        if tags.contains("onboarding-first-souvenir") {
            append(.sentence, text: OnboardingFirstSouvenirProvenance.readerSentence(from: input))
        } else if origin == .userAuthored, !hasEmbeddedLabels, !dynamicallyBookWritten, !input.isEmpty {
            append(.sentence, text: input)
        } else if hasEmbeddedLabels || origin == .generated || origin == .simulated {
            let lines = userInput
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
                .split(separator: "\n", omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }

            func readerBlock(startingAt index: Int, initial: String? = nil) -> String? {
                var parts: [String] = []
                if let initial = initial?.nonEmpty {
                    parts.append(initial)
                }
                var cursor = index + 1
                if parts.isEmpty {
                    while cursor < lines.count, lines[cursor].isEmpty { cursor += 1 }
                }
                while cursor < lines.count, !lines[cursor].isEmpty {
                    parts.append(lines[cursor])
                    cursor += 1
                }
                return parts.joined(separator: " ").nonEmpty
            }

            for (index, line) in lines.enumerated() where !line.isEmpty {
                if let prefix = Self.embeddedReaderSentencePrefixes.first(where: { line.hasPrefix($0) }) {
                    append(.sentence, text: readerBlock(
                        startingAt: index,
                        initial: String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                    ))
                    continue
                }
                if line.hasPrefix("Listening note:") {
                    let value = String(line.dropFirst("Listening note:".count))
                    if !value.lowercased().hasPrefix("no margin note") {
                        append(.sentence, text: readerBlock(startingAt: index, initial: value))
                    }
                    continue
                }
                if line.hasPrefix("Filed sentence (") {
                    append(.sentence, text: readerBlock(startingAt: index))
                    continue
                }
                if line.hasPrefix("Chosen path:") {
                    let value = String(line.dropFirst("Chosen path:".count))
                    if value.lowercased() != "unresolved" {
                        append(.fictionChoice, text: value)
                    }
                    continue
                }
                if line.hasPrefix("You sided with ") {
                    append(.fictionChoice, text: String(line.dropFirst("You sided with ".count)).trimmingCharacters(in: CharacterSet(charactersIn: ".")))
                }
            }
        }

        if !contributions.contains(where: { $0.kind == .fictionChoice }) {
            let choiceTitles = [
                "sliceoflife": "Slice of Life",
                "progressarc": "Progress Arc",
                "surprise": "Something Surprising"
            ]
            let choiceIDs = tags.compactMap { tag -> String? in
                let lower = tag.lowercased()
                if lower.hasPrefix("story-path-chosen:") {
                    return String(lower.dropFirst("story-path-chosen:".count))
                }
                if lower.hasPrefix("choice:") {
                    return String(lower.dropFirst("choice:".count))
                }
                return nil
            }
            for choiceID in choiceIDs {
                let normalized = choiceID.filter { $0.isLetter || $0.isNumber }
                append(.fictionChoice, text: choiceTitles[normalized] ?? choiceID.replacingOccurrences(of: "-", with: " "))
            }
        }

        for asset in mediaAssets {
            switch asset.kind {
            case .audioFile:
                append(.audioRecording, mediaAssetID: asset.id)
                // A transcript made from the reader's own recording is still
                // their sentence. Keeping it as a separate atom lets language
                // systems quote the words while the audio atom preserves the
                // recording and its cadence as first-class evidence.
                append(.sentence, text: asset.voiceTranscript, mediaAssetID: asset.id)
            case .photoLibraryAsset:
                append(.photograph, mediaAssetID: asset.id)
            case .renderedImageFile:
                let isReaderProvided = origin == .imported
                    || tags.contains("plain-photo")
                    || tags.contains("unedited-photo")
                    || asset.metadata["proofImagePath"] != nil
                    || asset.metadata["externalCaptureID"] != nil
                    || asset.metadata["assetLocalIdentifier"] != nil
                    || asset.metadata["proofPhoto"] == "true"
                    || asset.metadata["uneditedPhoto"] == "true"
                if isReaderProvided {
                    append(.photograph, mediaAssetID: asset.id)
                }
            case .bundledImage:
                break
            }
        }
        return contributions
    }

    var readerAuthoredTexts: [String] {
        readerContributions.compactMap { contribution in
            contribution.kind == .sentence ? contribution.text : nil
        }
    }

    var readerFictionChoices: [String] {
        readerContributions.compactMap { contribution in
            contribution.kind == .fictionChoice ? contribution.text : nil
        }
    }

    var hasReaderPhotograph: Bool {
        readerContributions.contains { $0.kind == .photograph }
    }

    var hasReaderAudioRecording: Bool {
        readerContributions.contains { $0.kind == .audioRecording }
    }

    var hasReaderContribution: Bool {
        !readerContributions.isEmpty
    }

    enum ReaderReadableEvidenceKind: String, Equatable {
        case words
        case fictionChoice
        case photograph
        case voiceRecording
    }

    struct ReaderReadableEvidence: Equatable {
        var kind: ReaderReadableEvidenceKind
        var text: String
        var mayQuoteAsReaderWords: Bool
        var mediaAssetID: String?
    }

    /// Reader-owned material rendered as honest, useful text. Photo labels and
    /// voice cadence are Book observations, never laundered into quotations.
    /// A locally derived voice transcript is different: it is the reader's
    /// speech and may be quoted as such.
    var readerReadableEvidence: [ReaderReadableEvidence] {
        var evidence: [ReaderReadableEvidence] = []
        if let words = readerAuthoredTextForAnalysis {
            evidence.append(ReaderReadableEvidence(
                kind: .words,
                text: words,
                mayQuoteAsReaderWords: true,
                mediaAssetID: readerContributions.first(where: {
                    $0.kind == .sentence && $0.mediaAssetID != nil
                })?.mediaAssetID
            ))
        }
        for choice in readerFictionChoices where !choice.isEmpty {
            evidence.append(ReaderReadableEvidence(
                kind: .fictionChoice,
                text: "The reader chose \(choice).",
                mayQuoteAsReaderWords: false,
                mediaAssetID: nil
            ))
        }

        let readerPhotoIDs = Set(readerContributions.compactMap {
            $0.kind == .photograph ? $0.mediaAssetID : nil
        })
        for asset in mediaAssets where readerPhotoIDs.contains(asset.id) {
            var seenObserved = Set<String>()
            let observed = [
                asset.metadata["attentionSubject"],
                asset.metadata["attentionScene"],
                asset.metadata["attentionVisibleText"].map { "visible words: \($0)" },
                asset.metadata["attentionBrightness"].map { "\($0) light" },
                asset.metadata["attentionColorMood"].map { "\($0) color" }
            ]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty }
                .filter { seenObserved.insert($0.lowercased()).inserted }
            let description = observed.isEmpty
                ? "A photograph the reader took and kept."
                : "A photograph the reader took and kept: \(observed.joined(separator: ", "))."
            evidence.append(ReaderReadableEvidence(
                kind: .photograph,
                text: description,
                mayQuoteAsReaderWords: false,
                mediaAssetID: asset.id
            ))
        }

        let readerAudioIDs = Set(readerContributions.compactMap {
            $0.kind == .audioRecording ? $0.mediaAssetID : nil
        })
        for asset in mediaAssets where readerAudioIDs.contains(asset.id) && asset.voiceTranscript == nil {
            let duration = asset.metadata["durationSeconds"]
                .flatMap(Double.init)
                .map { "\(Int($0.rounded())) seconds" }
            let cadence = asset.metadata["voiceCadence"]?.nonEmpty
            let details = [duration, cadence.map { "a \($0) cadence" }].compactMap { $0 }
            let description = details.isEmpty
                ? "A voice note the reader recorded and kept."
                : "A voice note the reader recorded and kept: \(details.joined(separator: ", "))."
            evidence.append(ReaderReadableEvidence(
                kind: .voiceRecording,
                text: description,
                mayQuoteAsReaderWords: false,
                mediaAssetID: asset.id
            ))
        }
        return evidence
    }

    var primaryReaderReadableEvidence: ReaderReadableEvidence? {
        readerReadableEvidence.first
    }

    /// Text a binding or search index can print without making a false
    /// authorship claim. Media-only Plain Pages use their evidence rather than
    /// becoming blank leaves.
    var bindingBodyText: String {
        // A braid carries its title as its first line and may carry a "Tags:"
        // header; bound, the title heads the leaf and the body is the prose.
        if type == .bookOfYou, let body = BraidPageDetails.details(for: self).body
            .trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty {
            // The "Tags:" header is the page's metadata line, shown on the Page itself.
            // Printed in a binding it read as a sentence somebody had said.
            let prose = body.components(separatedBy: "\n")
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix(BraidPageDetails.headerPrefix) }
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return prose.nonEmpty ?? body
        }
        // A kept quote holds the quote in its prompt and only the author in its
        // body; bound by the body alone it printed as one name. Never a word lost.
        if type == .quotes {
            let quote = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
            let author = (userInput.isEmpty ? playerReply : userInput).trimmingCharacters(in: .whitespacesAndNewlines)
            if !quote.isEmpty {
                return author.isEmpty ? "\u{201C}\(quote)\u{201D}" : "\u{201C}\(quote)\u{201D} \u{2014} \(author)"
            }
        }
        if type == .plainPage,
           let evidence = primaryReaderReadableEvidence?.text.nonEmpty {
            return evidence
        }
        return userInput.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? primaryReaderReadableEvidence?.text.nonEmpty
            ?? promptText.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? "Kept Page"
    }

    /// Whether this Page's words, pictures or voice belong to the reader, so
    /// that counting them says something about the reader's life. The Book's
    /// own generated prose does not, unless the reader added to it.
    var carriesReaderAttention: Bool {
        origin != .generated || hasReaderContribution
    }

    var bindingDisplayTitle: String {
        // Each night's telling has its own name; "Book of You" over every
        // braid in a month read like a filing label.
        if type == .bookOfYou {
            let title = BraidPageDetails.details(for: self).title
            return title == "Book of You" ? "The Night's Braid" : title
        }
        guard type == .plainPage else { return type.title }
        if hasReaderAudioRecording { return "Voice Note" }
        if hasReaderPhotograph { return "Photograph" }
        return type.title
    }

    /// Legacy archives may contain a receipt minted merely because a prepared
    /// Book Page had body text. Treat it as lived proof only when an atomic
    /// reader contribution actually accompanies it.
    var attributableLivedQuestReceipt: LivedQuestReceipt? {
        livedQuestReceipt.flatMap { receipt in
            hasReaderContribution && receipt.hasAnyProof ? receipt : nil
        }
    }

    /// A compact prose-only view for systems that make claims about the
    /// reader's language, rather than about the Page as a whole.
    var readerAuthoredTextForAnalysis: String? {
        readerAuthoredTexts.joined(separator: "\n").nonEmpty
    }

    /// What a reflective Page may quote back at the reader: their own writing,
    /// or failing that the choices they actually made. Nil when the Page holds
    /// neither, which is the correct answer for a Page the Book wrote by itself.
    ///
    /// `archivePreviewText` is not a substitute. It exists to show a Page its
    /// own text and falls back to `promptText`, so a Notice built on it would
    /// quote the Book's own prose back as though the reader had written it —
    /// which is how the Welcome's "You picked up this Page on…" kept turning up
    /// as evidence in Notices and Remembers.
    ///
    /// The distinction is not cosmetic. A reflective Page's whole claim is that
    /// it read the reader; illustrating that claim with generated prose makes
    /// the claim false, and the reader is the one person guaranteed to notice.
    var reflectiveMaterial: String? {
        if let written = readerAuthoredTextForAnalysis {
            return written
        }
        let choices = readerFictionChoices.filter { !$0.isEmpty }
        guard !choices.isEmpty else { return nil }
        return choices.count == 1
            ? "You chose \(choices[0])."
            : "You chose \(choices.joined(separator: ", then "))."
    }

    /// Whether a reflective Page may draw on this one at all.
    ///
    /// Deliberately wider than `reflectiveMaterial`, because being *material*
    /// and being *quotable* are different questions and collapsing them costs
    /// real Pages: a photograph the reader took is unmistakably theirs and has
    /// nothing to put in quotation marks, so a single gate silently made those
    /// Pages unrememberable.
    ///
    /// What it still refuses is a Page the reader put nothing into. Keeping a
    /// Page is a disposition the archive records elsewhere; it is not, on its
    /// own, something the reader said, and treating it as such is what let the
    /// Book quote its own Welcome back as evidence.
    ///
    /// Currently the same test as `hasReaderContribution`, and deliberately
    /// kept as its own name: the two ask different questions of the same fact,
    /// and the call sites read as what they mean. If the answers ever need to
    /// diverge, this is the one to change — `hasReaderContribution` is a
    /// statement about the Page, this is a policy about reflective surfaces.
    var canSupplyReflectiveMaterial: Bool {
        hasReaderContribution
    }

    var resolvedAttentionFingerprint: AttentionFingerprint {
        if let stored = attentionFingerprint, stored.version == AttentionFingerprint.currentVersion {
            return stored
        }
        return AttentionFingerprintMemo.fingerprint(for: self)
    }




    var resolvedSensoryFolio: SensoryFolio {
        sensoryFolio ?? SensoryFolioProjector.structuredFolio(from: self)
    }

    /// The meaningful text archive previews should begin with. A kept letter's
    /// full prose remains untouched in `userInput`; only this derived preview
    /// skips its salutation when a body follows. Quote pages use a split storage
    /// shape, so their quotation and attribution are reunited here as well.
    var archivePreviewText: String? {
        let prompt = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let reply = playerReply.trimmingCharacters(in: .whitespacesAndNewlines)

        if type == .quotes {
            let attribution = input.isEmpty ? reply : input
            let parts = [prompt, attribution].filter { !$0.isEmpty }
            return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
        }

        // A letter's prose can live in `promptText` on older/onboarding pages;
        // `playerReply` is the reader's response and is only a last resort.
        let candidates = type == .letter ? [input, prompt, reply] : [input, reply, prompt]
        guard let storedText = candidates.first(where: { !$0.isEmpty }) else {
            return nil
        }
        guard type == .letter else { return storedText }
        return Self.letterTextDroppingLeadingSalutation(storedText)
    }

    /// The text Pagewright should place on a new scrap before the reader edits
    /// its pull quote.
    var pagewrightDefaultScrapText: String? {
        archivePreviewText
    }

    private static func letterTextDroppingLeadingSalutation(_ text: String) -> String {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return text }

        let firstLineEnd = normalized.firstIndex(of: "\n") ?? normalized.endIndex
        let firstLine = String(normalized[..<firstLineEnd])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let laterText = firstLineEnd == normalized.endIndex
            ? ""
            : String(normalized[normalized.index(after: firstLineEnd)...])
                .trimmingCharacters(in: .whitespacesAndNewlines)

        // This also handles compact legacy letters such as
        // "Dear friend, I found ..." where the body begins on the same line.
        let explicitGreeting = #"^(?:dear(?:est)?|hello|hi|hey|my dear),?\s+[^,\n:!—–]{1,48}[,:!—–]\s*"#
        if let greetingRange = firstLine.range(
            of: explicitGreeting,
            options: [.regularExpression, .caseInsensitive]
        ) {
            let inlineBody = String(firstLine[greetingRange.upperBound...])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let body = [inlineBody, laterText]
                .filter { !$0.isEmpty }
                .joined(separator: "\n\n")
            if !body.isEmpty { return body }
        }

        guard isStandaloneLetterGreeting(firstLine), !laterText.isEmpty else {
            return normalized
        }
        return laterText
    }

    private static func isStandaloneLetterGreeting(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 80 else { return false }

        let lowercased = trimmed.lowercased()
        let explicitOpenings = ["dearest", "dear", "hello", "hi", "hey", "my dear"]
        if explicitOpenings.contains(where: { opening in
            lowercased == opening
                || lowercased.hasPrefix("\(opening) ")
                || lowercased.hasPrefix("\(opening),")
                || lowercased.hasPrefix("\(opening):")
        }) {
            return true
        }

        // Some generated letters use only the reader's saved name as the
        // greeting, preserving its casing exactly (including "bj"). Accept a
        // short, name-shaped isolated line, but not sentence punctuation or a
        // sentence-length opening.
        let greetingPunctuation = CharacterSet(charactersIn: ",:.!—–")
        let finalIsPunctuation = trimmed.unicodeScalars.last.map(greetingPunctuation.contains) == true
        let name = (finalIsPunctuation ? String(trimmed.dropLast()) : trimmed)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty,
              name.rangeOfCharacter(from: CharacterSet(charactersIn: ",:;!?—–")) == nil else {
            return false
        }
        let words = name.split(whereSeparator: \Character.isWhitespace)
        let letterCount = name.unicodeScalars.filter(CharacterSet.letters.contains).count
        guard (1...4).contains(words.count), letterCount >= 2 else { return false }
        if trimmed.last == ".", words.count > 1 { return false }
        let allowedNamePunctuation = CharacterSet(charactersIn: "'’.-")
        return words.allSatisfy { word in
            word.unicodeScalars.allSatisfy {
                CharacterSet.letters.contains($0)
                    || CharacterSet.nonBaseCharacters.contains($0)
                    || allowedNamePunctuation.contains($0)
            }
        }
    }
}

/// The reader's own sentences, carried from a kept Page onto its leaf so the
/// leaf can set them in the reader's hand and nothing else in it.
///
/// A leaf shows a Page's body, and for most kept Pages the body *is* what the
/// reader wrote — but not always: a Page kept without writing shows the Book's
/// prompt there, and a Pagewright page appends its own list of scraps. Asking
/// `readerAuthoredTexts` is the only honest test, so the leaf is handed those
/// texts rather than guessing from the Page's origin.
enum ReaderWords {
    static let metadataKey = "readerWords"
    private static let separator = "\u{1E}"

    static func encoded(_ texts: [String]) -> String? {
        texts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: separator)
            .nonEmpty
    }

    static func decoded(_ metadata: [String: String]) -> [String] {
        (metadata[metadataKey] ?? "")
            .components(separatedBy: separator)
            .filter { !$0.isEmpty }
    }

    /// True when `paragraph` is the reader's: the whole of one of their
    /// sentences, or a paragraph of one. A short line that merely occurs inside
    /// their writing ("Yes.") is not enough to claim the Book's words as theirs.
    static func isReaders(_ paragraph: String, among texts: [String]) -> Bool {
        let line = normalized(paragraph)
        guard !line.isEmpty else { return false }
        return texts.contains { text in
            let theirs = normalized(text)
            return theirs == line || (line.count >= 24 && theirs.contains(line))
        }
    }

    private static func normalized(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: "\u{201C}\u{201D}\"' "))
            .lowercased()
    }
}

struct BookDay: Codable, Identifiable, Equatable {
    var id: String
    var date: Date
    var pages: [BookPage]
    /// An in-memory reading window may cross midnight even though a stored
    /// `BookDay` never does. When present, these IDs define the Pages exposed
    /// through `capturedPages` without changing their real capture dates.
    /// Nightly braid windows are never persisted.
    var captureWindowPageIDs: [String]? = nil

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case pages
    }

    var hasMood: Bool {
        pages.contains { $0.type == .mood }
    }

    var hasSouvenir: Bool {
        pages.contains { $0.type == .souvenir }
    }

    var hasRest: Bool {
        pages.contains { $0.type == .rest }
    }

    var bookOfYou: BookPage? {
        pages.last { $0.type == .bookOfYou }
    }

    var capturedPages: [BookPage] {
        if let captureWindowPageIDs {
            let included = Set(captureWindowPageIDs)
            return pages.filter { page in
                page.type != .bookOfYou && included.contains(page.id)
            }
        }
        let calendar = Calendar.current
        let start = Self.startDate(for: id, fallback: date, calendar: calendar)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return pages.filter { page in
            page.type != .bookOfYou
                && page.createdAt >= start
                && page.createdAt < end
        }
    }

    static func today(calendar: Calendar = .current) -> BookDay {
        day(containing: Date(), calendar: calendar)
    }

    static func day(containing date: Date, calendar: Calendar = .current) -> BookDay {
        let start = calendar.startOfDay(for: date)
        return BookDay(id: Self.id(for: start), date: start, pages: [])
    }

    static func id(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    static func startDate(for id: String, fallback date: Date, calendar: Calendar = .current) -> Date {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        if parts.count == 3,
           let start = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) {
            return start
        }
        return calendar.startOfDay(for: date)
    }
}


/// The braid's closing ritual: every nightly braid ends with one sentence that
/// starts "I kept the page:". The Book is the narrator, so it says "I".
///
/// Braids written before 2026-10-17 said "The Book kept the page:" and are
/// still in readers' archives, so everything that *reads* a braid accepts both
/// spellings through this type, and everything that *writes* one uses `stem`.
enum BraidColophon {
    static let stem = "I kept the page:"
    static let legacyStem = "The Book kept the page:"
    static let stems = [stem, legacyStem]

    /// Matches either stem; for building larger patterns.
    static let stemPattern = #"(?:I|The Book) kept the page:"#

    static func starts(_ text: String) -> Bool {
        stems.contains { text.hasPrefix($0) }
    }

    static func startsIgnoringCase(_ text: String) -> Bool {
        let lower = text.lowercased()
        return stems.contains { lower.hasPrefix($0.lowercased()) }
    }

    static func contains(_ text: String) -> Bool {
        stems.contains { text.contains($0) }
    }

    static func containsIgnoringCase(_ text: String) -> Bool {
        stems.contains { text.localizedCaseInsensitiveContains($0) }
    }

    /// The text after whichever stem it starts with, trimmed; nil when it
    /// doesn't start with one.
    static func landing(of text: String) -> String? {
        let lower = text.lowercased()
        guard let match = stems.first(where: { lower.hasPrefix($0.lowercased()) }) else { return nil }
        return String(text.dropFirst(match.count)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func firstRange(in text: String) -> Range<String.Index>? {
        stems.compactMap { text.range(of: $0) }.min { $0.lowerBound < $1.lowerBound }
    }

    static func lastRange(in text: String) -> Range<String.Index>? {
        stems.compactMap { text.range(of: $0, options: .backwards) }.max { $0.lowerBound < $1.lowerBound }
    }

    /// The text with every stem removed (the landing stays).
    static func removingStems(from text: String) -> String {
        stems.reduce(text) { $0.replacingOccurrences(of: $1, with: "") }
    }

    /// An archived braid's legacy stem, said the way the Book says it now.
    static func modernized(_ text: String) -> String {
        text.replacingOccurrences(of: legacyStem, with: stem)
    }
}
