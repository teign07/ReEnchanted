# First weeks: what a new reader is taught, and when

Audit for a guided first term. Written 2026-12-08 from the code on `main`
(b622de01) and a fresh install played in the iOS Simulator (iPhone 17 Pro,
Debug build). The question: after How We Met, does anything walk a reader
through the Book, or do they have to find it?

## The three layers that teach today

### 1. How We Met (onboarding)

Cut from 25 screens to 14 on 2026-10-17 (`docs/onboarding-moonshot-audit.md`).
What it covers on today's build is in *Played* below.

### 2. The desk's guided rider (`FirstRunPageSequence`, `FirstWeek`)

After onboarding, one guidance card leads the desk at a time
(`FirstRunPageSequence.guidedRider`, `Shared/SourceAdapters.swift`). In week
one, at most one new "door" opens a day (`FirstWeek.oneDoor`). The order:

| Order | Card | Waits for |
|---|---|---|
| 0 | Welcome: wake the Book's brain | owns the whole desk until opened, kept or dismissed |
| 1 | First mission (Playful Mission) | nothing |
| 2 | Meet the Pagewright | a door free today |
| 3 | The Story So Far (month's run) | a live monthly run the reader hasn't met |
| 4 | Photos and Enchantments | the brain installed and awake |
| 5 | Calendar door | calendar not yet connected |
| 6 | The Wonder Compass | — |
| 7 | How a Compass Run works | `shouldSurfaceFirstCompassRun` |

Beside it, the **First Week practice** (`InscriptionApprenticeshipCatalog`) puts
one small task on each of days 0–6:

| Day | Practice |
|---|---|
| 0 | Keep One Small Thing (skipped if onboarding already kept a souvenir) |
| 1 | Bind the Free Folio |
| 2 | Test One Belief |
| 3 | Give Me My Mind |
| 4 | Check the Bell (whisper cadence, opens the Colophon) |
| 5 | Have a Chat With Me |
| 6 | Read the Week Back |

Both can be called back from the Colophon's introductions list
(`FirstRunPageSequence.Introduction`), which keeps the same nine titles.

### 3. First-touch margin notes (`MarginTutorCatalog`)

44 notes in `Shared/PagePacks.swift`, each shown once, the first time the
reader touches the thing (`ContentView.tutorTouch`). 23 fire from named
controls (tabs, Glow menu, Stacks, Colophon, scrapbook), the rest by Page type
through `MarginTutorCatalog.noteID(for:)`.

## Everything else arrives by evidence, unannounced

Most systems added since the notes were written open on thresholds, which is
the right instinct (nothing appears before it can mean something). None of
them is introduced when it opens; the reader meets a new kind of Page cold,
and at best gets a first-touch note if they tap it.

| What | Opens when | Owner |
|---|---|---|
| First Reading | 3 kept Pages over 1+ day | `FirstReading` |
| Pocket | 2 keepsakes | `BookPocketPageSourceAdapter` |
| Welcome Weekly (paper) | 3 kept days | `WelcomeWeeklyPolicy` |
| Neighbour notices | 2 days, 3 Pages of history | `NeighbourNotices` |
| Weekly Issue at full strength | 6 Pages over 4 days | `WeeklyThinness` |
| Academy business (gossip, Cast, Belief moving) | 8 kept Pages, or 7 days | `FirstWeek.academyIsOpen` |
| Grey Page threats | 8 kept Pages, 2 days old | `GreyPageThreatEngine` |
| Working invitation | 7 days since first Page | `BookWorkingInvitationPageSourceAdapter` |
| Chapter binding | 10 Pages over 5 days, 7 days in | `ChapterBindingOracle` |
| Quill choosing | 6–10 prose Pages over 4–5 days | `QuillChoosing` |
| Firsts in the Almanac | 10 days watching | `FirstsAlmanac` |
| Keep echoes | Pages 14+ days old | `KeepEcho` |
| Standing (the Ledger) | 21 days | `StandingGate` |

## Gaps in the margin notes

No note exists for these reader-facing systems (by id, in the catalog):
Book Today, the Curse's file, the Reader's Sheet, Neighbours, the Atlas (the
Place tab itself has one), the Bindery and Bookshop, the Almanac, spells, missions and dares,
standing promises and deeds, Knocks, Inkbones, writing sessions, the Weekly
Issue, the Pocket, the Wonder Compass page itself, and the radio's Overhead.

**Bug:** `MarginTutorCatalog.noteID(for: .neighbours)` returns `"neighbours"`,
but no note has that id, so the lookup in `tutorTouch` finds nothing and the
first Neighbours page explains nothing. Nothing tests that every mapped id
exists. (Fixed; see below.)

## Played

A fresh install, played straight through on 2026-12-08. The answers were
ordinary; the brain download was declined both times it was offered;
reminders were set to "Only when I open the Book".

### How We Met: good at the idea, silent on the app

Four parts, about 20 screens, each with an "Open the free Book now" skip.

- **Part 1, The Curse Proves Itself.** It clearly teaches the one loop that
  matters: notice a real thing, keep it (or let it wait), and the Book turns
  what you keep into stories and gives it back every month. Catch One Now is
  the best teaching screen in the app.
- **Part 2, A Few Things About You.** Name, snack, one belief ("it'll turn up
  in your Pages whenever something agrees with it"), kind of magic, what you
  do with a good moment, then the Book names you. The "How I knew" list
  shows the reader that their taps were read, which earns trust.
  One line in it, "You caught the word I took while you were holding the
  Page", appears twice.
- **Part 3, The Story Bites Back.** You choose a Chapter (Emberheart), Wicker
  takes the Page, and you throw the Inkbones. The dice are taught in the
  moment, which works. But the safe bet threw 1 and the result said "needed
  42". The reader never learns the scale, so a safe bet failing that badly
  reads as broken.
- **Part 4, Your First Little Book.** You pick a cover and the Bindery sews a
  15-page PDF, which opens at once. Then comes "When should I knock?", which
  repeats the loop in one sentence: "Notice one true thing. Keep it, or let
  it wait. See what comes back."
  The PDF's subtitle read "The Lookout of the Blue Hour, Quick". "Quick" is
  the Mark's name, which is intended.

**What it never mentions:** the tabs (Belief, Contents, Capture, Body,
Place, Radio), the magnifier, the radio charm and the leather tab on the
desk. It also never says that the desk is where new Pages appear each day,
or what a reader should do tomorrow. The reader learns *why* to keep things
but not *where* anything is.

Revealed content pushes the main button down on several screens (Snack,
Belief, Knock), so the first tap on where the button was does nothing. This
is a known issue and still happens.

### Arriving at the desk

Three things land at once:

1. the "first edition is bound" overlay;
2. a Marginalia Goblin toast: "5 new marks came loose in Pagewright";
3. an under-breath line: "The Academy doors are open, Robin".

Nothing has introduced Pagewright, the Goblin or the Academy, and by
`FirstWeek.academyIsOpen` the Academy should not be open on day one.

The desk then holds exactly one Page, the brain-wake welcome, split over five
sub-leaves:

- The instruction "Unfold this Page and tap Wake my brain" is on sub-leaf 3.
- The Unfold button is on sub-leaf 5.
- The 800 MB download was already offered and declined in How We Met.
- A "Public Reference" badge on the leaf is never explained.

Keeping it brings up Zara's note "Keeping a Page", which is clear and good.
Then comes "That's all I set out tonight. Nine more Pages are tucked deeper",
with an Explore deeper button. **The First Mission, step 1 of the guided
rider, did not appear**, before or after returning to the first leaf. Explore
deeper surfaced *Enchantment Page: Everything's Puzzling*, a photo spell, and
a second Goblin toast about Pagewright.

On a reader's first evening, then: one Page about downloading something they
already said no to, then an empty desk, then a spell.

### Tabs and controls on day one

| Touched | What happened |
|---|---|
| Capture | Opens, with a good note ("Anything counts. A puddle counts.") |
| Contents | Opened on the second try; the first tap was swallowed while the spell leaf and the location pre-prompt arrived. No note. The scissors on Book Today and the Bookshop are unexplained. |
| Belief | The menu opens with a good note on Belief. The note sits under the menu's close button, and the first tap on × didn't close it. |
| Body | **Straight into Apple's Health permission sheet with no pre-prompt** (location gets one). After Don't Allow, the Body page says "Your body's having a hard one. It wants to tell you something." See the bug below. |
| Place | Opens, with a good note on Anchors and the Outer Stacks. |
| Radio | Opens a sheet that explains itself ("Each frequency changes which Pages are more likely to rise"). |
| Location pre-prompt | Arrived on its own a minute after the first keep, over whatever was on screen. |

**Bug, Body page with no data.** In `Shared/SourceAdapters.swift:6765`, the
headline branch is `context.distress.isActive || body.score <= 35`. Two lines
above, the page's own `isLow` correctly requires `body.score > 0`. A reader
with no Health data (score 0) is told their body is having a hard day. The
page's detail line is also out of voice: "Vellum's chart" (who is Vellum?)
and "one humane next move".

### Days 1–7, played (2026-12-09)

Played in the simulator with the clock moved forward a day at a time (a
DYLD shim on the app's wall clock, plus a temporary DEBUG desk log). Two
readers:

- **Reader A** skipped How We Met ("Open the free Book now") and kept only
  the welcome Page.
- **Reader B** finished How We Met (19 answers stored), kept the welcome
  Page, and caught one thing for the First Mission. After that B only opened
  the app each day, as a quiet reader does.

**Neither reader saw a single First Week practice.** For A, the cause is that
`InscriptionReaderProfile.from` needs an onboarding answer to date the week,
and a skipper has none. For B there are two walls:

1. On a day with a guided rider (day 1 Pagewright, day 2 calendar, day 3
   Compass intro, day 4 Compass run), `mergingGuidedRider` (ContentView.swift
   ~6017, SourceAdapters.swift ~12766) drops every other
   `isInscriptionGuidance` Page. The practice carries
   `firstDoorApprenticeshipDay`, so it counts and is dropped.
2. On the other days it competes as a `.helpTips` Page. `.helpTips` is in
   `slowDeskTypes`, which gives it a 72-hour type rest. Showing the First
   Mission (day 0) and the Compass intro (day 3) stamped that rest, so it
   blocked days 1–2 and 4–6.

The existing tests call the adapter directly, so none of them catch this.
Week one has had one guidance track all along, not two.

What the desk actually did (9 leaves a day for B):

| Day | Door / guidance | Everything else, briefly |
|---|---|---|
| 0, after the First Mission catch | — | 9 new Pages at once: Stonebrook's note, The Bleed #1, a Boggle story, Fuel Log, Book of You, Two Readings (Villanelle + Euphony), Inner Weather, Thorne's letter, The Quiet Hours |
| 1 | Pagewright intro | Compass, Boggle story (repeat), Evidence Courtship, Marginalia Guild club, Weather, Fuel, Bleed #1, Quiet Hours |
| 2 | Calendar | Reader's Sheet ("the fight… the Curse's file"), Compass **Notes & References**, Pact War Report, Enchantment, plus the same four |
| 3 | Compass intro | Boggle's card, Weather Page, Two Readings (Pippa + Wicker, on B's own catch), A Case Against My First Conclusion |
| 4 | Compass run | Penny introduces herself ("Lucy Light"), The Long Watch door, Winter Stars, Compass Society club, Book of You ("I'll write what the day did without you") |
| 5 | — | Stonebrook's letter, Inkwright Society (*Professor Maxwell* Thorne), Wicker's dare ("We met when I picked up your first page and sneered at it") |
| 6 | — | Today's Sky, Wicker's umbrella dare, Marginalia Guild again |
| 7 | — | Story So Far ("You've been away a few days"), Talk to Me, Anchor Rooms lore, a Pagewright spread |

Findings, most important first:

- **Night one ends in a flood.** One capture after the First Mission turns
  the desk from 1 Page into 9 new ones. Seven of them come from people the
  reader has never met (Stonebrook, Boggle, Dr. Vellum, Villanelle, Euphony,
  Thorne, Penny). Nothing marks the mission as done, and the margin reply to
  the catch comes from Penny, who is also unmet ("goes in the quiet drawer").
- **The Academy arrives all at once, not by degrees.** The intent (bj,
  2026-12-09) is to ease the reader in and slowly envelop them, not to hold
  the Academy back. Today it's a switch: `FirstWeek.academyIsOpen` shuts it
  out of Book Today only, while the desk gets all of it from night one. The
  Pact War Report arrived on day 2 with 2 keeps, and Reader A got a Pact
  Dispatch on day 1, with no one having said what the Pact is.
- **Daily Pages are daily by design.** Fuel Log and Inner Weather surface one
  or more times a day on purpose; seeing them on every desk is correct. Two
  things still worth a look: on a quiet reader's desk The Bleed stayed
  **Issue #1, Evening Edition** all week, and the Boggle "One short" story
  ran days 0–2.
- **Two Readings misreads the bindery.** On night one it says the reader
  kept "A Letter from the Sentence-Dust". That is the First-Door little
  book's archive record (`bindery` type), not a Page the reader kept.
- **Day 2 shows a bibliography.** The Compass "Notes & References" leaf (the
  book's source list) is the second Compass leaf a new reader meets.
- **The assignment topic is mechanical.** Book Today's assignment derives its
  subject from the Cast member's name. Mook gets "Spelling bees" and Mosswood
  gets "Moss" ("find one small thing in your town today that has to do
  with Moss").
- **Story So Far claims absence.** On day 7 it says "You've been away a few
  days" to a reader who opened the Book every day but didn't keep.
- **Two Thornes.** Headmistress Seraphina Thorne (day 0 letter) and
  Professor Maxwell Thorne (day 5 club) both arrive in week one with nothing
  to tell them apart.
- **Same-day launches reroll the desk** (Reader A). Two launches on day 1
  gave two different sets of 9.
- **Capture.** Zara's Capture note offers "a Weather Page", but Capture has
  only Photo, Text and Audio. The Text sheet has no prompt at all, so nothing
  ties it to "Go Catch Me Something".
- **How We Met.** All five Chapter cards truncate their badge to "READ M…".
  One tap on a card picks it ("Emberheart it is"), though the copy says tap
  to hear what it thinks.
- **Pagewright intro lost by a launch** (Reader A). It was served on a
  launch the reader never scrolled through, so `hasSeenGuidance` recorded it
  as seen. Being served counts as seen for every guidance card.
- **Book Today copy** (Reader A): "I remember 1 things", "The numbers are
  getting interesting" when both numbers are 1, and "1 out of three".

What worked:

- The one-door-a-day rule held. Exactly one introduction appeared on each of
  days 1–4.
- Penny's "Lucy Light" self-introduction is the model for meeting a Cast
  member.
- Wicker's callback to night one lands.
- Two Readings on the reader's own catch lands.
- Book of You's "nothing of yours to braid tonight" is honest without nagging.
- The safe bet now reads "97 of 100 · needed 26+".

## Fixed after the playthrough (2026-12-08, uncommitted)

Replayed in the simulator after each fix unless marked.

- **The First Mission never appeared.** After a Keep the folio moved the
  reader to its ending leaf ("That's all I set out tonight") before the desk
  refilled. The refill then comes in two steps: a stand-in desk first, then
  the curated desk led by the mission. `PagesRisingFolio` now remembers which
  Pages it already knew. A reader waiting on the ending leaf, or still on the
  first leaf of a Page the folio just moved them to, is carried to the newly
  arrived lead Page. Replayed: Keep on the welcome Page lands on *Go Catch Me
  Something*.
- **Three things at once on arrival.** The Goblin's "marks came loose in
  Pagewright" toast is held until Pagewright (or the Compass) has been
  introduced. The under-breath line is now "Your desk is open. Keep one true
  thing tonight." It no longer mentions the Academy.
- **The welcome offered a brain the reader had already declined.** If the
  reader said "not yet" in How We Met, the welcome now says "not yet is
  fine" and says where the button lives. The instruction and the Unfold
  button are now on the same sub-leaf. The "Public Reference" badge is gone
  from this Page.
- **Body went straight to Apple's Health sheet.** It now gets an in-voice
  pre-prompt like location's, which rests for 3 days after "Not now".
- **Body said "having a hard one" with no data.** HealthKit hands back zeros
  when access is denied. All-empty Health reads now count as "nothing", not
  "low". The headline needs a real score above 0, and the detail line is now
  in voice ("Dr. Vellum's chart, read for you…").
- **Neighbours had no margin note.** Added, with a test that every mapped
  note id exists.
- **Inkbones never said the scale, and the safe bet wasn't safe.** The
  result now reads like "1 of 100 · needed 26+". The safe bet now needs 26+
  (75%), where it used to need 42+ (59%). The other two bets are unchanged:
  56+ (45%) and 64+ (37%).
- **"You caught the word…" appeared twice** in the How I knew list. It now
  appears once, with a seal.

## Fixed after the week's playtests (2026-12-09, uncommitted)

The First Week is now one daily lesson track, and the Academy now draws a
new reader in a little at a time.

- **One lesson a day.** The introductions (Pagewright, enchantment, Compass,
  Compass run, Story So Far, calendar) and the First Week practices now share
  one queue, `FirstRunPageSequence.pendingLessons`. Each day gets one new
  lesson. A lesson shown on a desk nobody read comes back the next day. The
  practices are no longer lost to the rider-day filter or the `.helpTips`
  72-hour rest, and a reader who skipped the questions gets them too. From
  day 6 the week's reading-back practice goes first.
- **Seen means seen.** Guidance counts as had only once its leaf was on
  screen (`PagesRisingFolio.onLeavesSighted`). Being served no longer counts.
  Older Books have their served history promoted once
  (`migration:served-guidance-promoted`).
- **The Academy envelops instead of switching on.** `AcademyEnvelopment` sets
  the pace: days since the Book began, plus a third of a day per kept Page.
  On night one a desk may carry one new Cast member and two Academy Pages.
  The limits rise over the first week and are gone by about day 6. The Pact
  War waits until the stage opens it, and its first Page explains the Pact in
  one line. Every Cast member gets a one-line introduction the first time
  they appear, for 45 days. Kept notes and sighted leaves mark them met, and
  Wicker counts as met after How We Met. Fuel Log, Inner Weather and the
  other daily Pages are never held back. Book Today follows the same pace.
- **Mission done is said.** Keeping the first catch after the First Mission
  says "First job done…". The Text sheet now prompts for that catch.
- **Two Thornes.** The club's Thorne is now "Professor Maxwell Thorne (no
  relation to the Headmistress, observing)".
- **Desk bugs:**
  - Two Readings and the keep count skip filed records, such as the bound
    little book.
  - The Compass source notes stay out of the desk.
  - The assignment picks one of the sender's interests, written to sit
    mid-sentence ("spelling bees", not "Spelling bees", and not always the
    first).
  - Story So Far tells a reader who visited without keeping that the story
    "kept going while you were busy". "You've been away" is now only for real
    absences.
  - The Bleed's issue number is the reader's day number.
- **Copy:**
  - "I remember one thing".
  - "The numbers are getting interesting" only once there are 12 or more
    Pages.
  - "One out of three".
  - Zara's Capture note no longer offers a Weather Page.
- **"Public Reference"** never prints as a badge. The Chapter primer shows
  its Chapter's name instead.
- **The location question** waits until the desk is in front and the reader
  has stopped touching the screen for 2.5 seconds. If that doesn't happen
  within 90 seconds, it asks after the next Keep, and that doesn't count as a
  "Not now".
- **How We Met:**
  - A Chapter card's badge reads "HEAR IT" and no longer truncates.
  - A tap listens, and the button reads "Choose Emberheart".
  - The opening Book of You card ignores taps until it has settled.
  - A revealed answer scrolls its button to the bottom edge, not the top.

Tested:

- `testTheFirstWeekDeskAsBuilt` builds the real desk (Curator, then the
  lesson, then envelopment) for days 0–7 and checks the lesson, the limits,
  the introductions, the Bleed number and the bibliography. It found the
  introductions stopping when the limits lifted; that is fixed.
- Replayed in the simulator as a fresh reader who skipped the questions,
  through night one and day 1:
  - The Keep lands on the mission.
  - The Text sheet prompts for the catch.
  - "First job done" shows after the catch.
  - The location question waited for the desk.
  - Day 1 brought the Pagewright lesson, and Book Today's copy read
    correctly.

Left as they are:

- The Boggle "One short" scene repeating on days 0–2 is a monthly story
  beat. Story beats resurface until the next beat replaces them, by design.
- Two launches on the same day give two different desks, on purpose: bj
  wants the desk reshuffled on every start (2026-12-10). What has to come
  back does: Pages that hold their chair (milestones, Book of You, Fuel Log
  and Inner Weather windows, classes, the Bleed's editions, festivals), the
  day's lesson, and the live monthly story beat. That beat now claims a chair
  on every start as well as every six hours (`AppLaunch.id`), until it is
  kept, ripped out, or the next beat takes over. Before this, a relaunch
  inside the same six hours left it off.

## What this adds up to

The *why* is well taught, but the *where* and *what next* are not:

- How We Met makes the loop land.
- The margin notes, where they exist, are good and in voice.

The gaps are about wayfinding over time:

1. **No map of the Book.** Nothing names the six tabs and three charms
   together. A reader finds them by poking, and Body punishes poking with a
   system permission sheet.
2. **The guided rider stalls on night one.** The welcome Page took the whole
   desk, and once it was kept, the next guided card didn't come. The reader
   was told "That's all I set out tonight" one Page into the desk.
3. **One week-one track, in practice.** The First Week practices never reach
   the desk: the rider drops them on door days, and the `.helpTips`
   72-hour rest blocks them on the others. The rider alone teaches. It never
   says how long the first week is or what the week builds to, and from the
   first capture it is outnumbered eight to one by Pages from strangers.
4. **After day 7, silence.** Thirteen systems open on evidence with no
   arrival. A new kind of Page shows up cold, and gets a note only if that
   type has one and only if tapped.
5. **Jargon before introduction.** Pagewright, Goblin, Academy, Book of You,
   Public Reference, Vellum and the Outer Stacks all appear before anything
   says what they are.
6. **Notes are one-shot.** Once dismissed, a note can't be read again except
   by re-requesting introductions in the Colophon. There's no glossary.

## Recommendation: a First Term, not more onboarding

A guided first month that runs on the desk, in the Book's voice, one beat a
day. It replaces the rider and the practice with a single track.

- **One syllabus, visible.** A *First Term* leaf, reachable from Contents and
  the Reader's Sheet, lists the term's lessons as a timetable. Past ones are
  ticked; today's is open; future ones are named but sealed. "Week one: the
  desk. Week two: the Academy. Week three: the Bindery. Week four: your
  Standing." The reader can see that there is a shape and where they are in
  it.
- **One lesson a day, on the desk, as a Page.** Each lesson is a short,
  keepable leaf with one thing to *do*: "open the Place tab and drop an
  Anchor", "throw the Inkbones on this", "spend 5 Belief". It is done by doing
  it, not by reading it. Days 0–6 cover the six tabs and the charms (the map
  of the Book); days 7–28 take over the threshold systems.
- **Every unlock gets an arrival.** When a threshold opens (First Reading,
  Pocket, Academy, Grey Pages, Chapter binding, Standing), it arrives as that
  day's lesson: "Something new opened today." The evidence gate stays. Only
  the silence goes. If two open on one day, the second waits a day (the
  `oneDoor` rule, extended past week one).
- **Never strand night one.** While a term lesson is pending, the desk may not
  say "That's all I set out tonight". If the reader declines the brain, the
  welcome Page stops asking and the term goes on without it.
- **Notes become a glossary.** Every margin note stays one-shot on first
  touch, but is also filed in a *Glossary* in the Colophon. Long-pressing any
  leaf's eyebrow ("SPELL", "WHAT THE BODY KNOWS") opens its entry.
- **Fix the night-one roughness first** (small, independent of the term):
  - Body pre-prompt before Health, and the no-data headline bug.
  - The unknown-word toasts (hold the Goblin and the "Academy doors" line
    until those are introduced).
  - The welcome leaf's instruction and button sitting three sub-leaves apart.
  - The `neighbours` note id.
  - A test that every id `noteID(for:)` returns exists in the catalog.
  - The Inkbones result line ("needed 42") on a safe bet.

## The loop leads every desk (2026-12-11, uncommitted)

bj: the loop (go out and notice, write one sentence, see it come back in the
fiction and the braid, bind a book once enough has gathered) "has to be
forefront. Every day."

Measured first (the days 0–7 desk test, printing each Page's job):

- **Going out** was missing from the visible desk on days 1, 6 and 7, and on
  days 1, 2 and 5 the only errand was a photo enchantment. The curator had
  seated errands, but the lesson merge's "one ask at a time" rule removed every
  errand on any day whose lesson was also an ask.
- **Served back** was missing on days 1, 4 and 6, though a sentence had been
  kept an hour earlier. The braid never appeared in daytime (it's an evening
  Page, except the first, which comes after three keeps).
- **Binding:** no binding leaf in eight days. The weekly issue (from day 7),
  the month, the season and the year are all `.bindery` Pages that only need a
  chair when they're ready.

What changed:

- `DeskLoop.spine` runs after the lesson merge and before the Academy is eased
  in. After any lesson it puts, in order: one way out (Compass errands,
  missions, dares, electives and spells ahead of a photo enchantment), then,
  once the reader has kept anything, one Page carrying their own ink back (the
  braid, then a Page citing their latest keeps, then a Story Page, then Two
  Readings, Notices or the Atlas), then the binding when one is ready. It only
  promotes Pages the adapters made. Anything it pushes past the ninth leaf
  waits on the bench, and Pages that hold their chair stay visible. A lesson
  that itself sends the reader out counts as the way out. Pact War errands
  wait for the war to open.
- The Academy's easing introduces whoever is in the loop's Pages but never
  holds those Pages back.
- The lesson merge keeps one way out even when the lesson is an ask.
- **The first week walks the loop:**

  | Day | Lesson |
  |---|---|
  | 1 | The Compass, and the book it came out of. The leaf opens Read This First. |
  | 2 | Pagewright, which cuts up the first catch |
  | 3 | The first Compass run |
  | 4 | Story So Far, when a run is live |
  | 5 | Test One Belief |
  | 6 | Read the Week Back |
  | 7 | Have a Chat |

  Then the free folio, the calendar and the bell.

Measured after the change: every desk from day 0 to day 7 opens with the
lesson and a way out (the way out first when the lesson is a door, because a
door never takes the first leaf), then the reader's own kept details told back
(usually a Story Page).

**The loop survives the desk's last sort.** The simulator showed the app
re-sorting the desk after it is built (the reading arc, then week one's "a
door never leads"), which put the Compass lesson fourth on day 2. The loop's
Pages now carry which beat they are (out, back, bind), and `DeskLoop.arranged`
puts them back at the front after both sorts: way out, lesson, ink back,
binding, or the lesson first when it isn't a door. In the simulator, days 2, 3
and 5 opened on a spell, the Compass run and an elective, with the lesson
second.

**The Wonder Compass book, once.** Day 1's Compass lesson says where the book
lives and opens Read This First. bj: link it once so the reader knows where it
is, not every day.

## Guided lessons (2026-12-11, uncommitted)

bj: "maybe these lessons should be guided if they are not already." Five
weren't: each one told the reader to do something and gave them no button to
do it. Two of them (Give Me My Mind and Check the Bell) carried an
`opensColophon` flag that nothing in the app read. Now every lesson's leaf
names its one move:

| Lesson | Button | What it opens |
|---|---|---|
| Test One Belief | Test it | A one-sentence Page: "One thing today that made it easier to believe …", with their belief filled in |
| Give Me My Mind | Open the Colophon | The Colophon, where the local brain lives |
| Check the Bell | Check the bell | The Colophon, where the whisper rule is |
| Have a Chat | Say hello | Let's Chat |
| Read the Week Back | Name the thread | The leaf lists one sentence of theirs from each day of the week, oldest first, then the button opens a one-sentence Page for the thread |

A sentence written for a lesson is kept as a Plain Page that carries the
lesson's question. The keep reply says the lesson is done ("So
that's what your week was about. I didn't spot it. You did."), and the lesson's
leaf leaves the desk the way the First Mission does. The week-back list uses
only the reader's own words (`readerAuthoredTextForAnalysis`) and never a
private Page. The first build quoted a Page's printed text back as theirs, and
the simulator caught it.

The Compass explanation reached from the Colophon keeps "Turn the page. I'll
show you one." and its run door. Only the first-week leaf points at the book
and promises the run for later.

Checked in the simulator: Read the Week Back → Name the thread → kept → the
reply above. Day 2's "Open Read This First" opens the chapter. Let's Chat and
the Colophon buttons call the same openers the app's own menus use; they were
not tapped in the simulator, because those lessons sit several days further
into the week.

## Capture, binding and the Pagewright, shown (2026-12-11, uncommitted)

bj asked whether the week needs more hands-on teaching, inside Pagewright and
for the Capture tab.

- **Capture.** The First Mission used to describe the seal in words and list
  every tab on the edge. It now has a "Show me where" button that opens the
  real Capture leaf (Photo / Text / Audio). The Capture tab glows on the edge
  (the same reveal the Belief bookmark uses) from the moment the First Mission
  is read until the first catch is kept, a written Plain Page or a photo. The
  words say: "When you've got something, tap Capture on my edge. It's the blue
  tab. I've made it glow so you can find it." The tab list is gone. Each tab
  already shows a one-time note the first time it's opened (Capture, Body,
  Place, Radio, Belief), so the mission just says they will.
- **Binding.** The first weekly issue (day 7 after the first keep) is week
  one's binding lesson. Its headline is "Bind Your First Week", and it says
  plainly what binding is: every seven days the kept Pages go into an issue,
  you bind it, it goes on the shelf as a book you can read again or share, and
  the month's book is the one that can come on paper. Later issues keep their
  old wording. The loop puts the binding leaf at the front of the desk once it's
  ready.
- **Pagewright.** The first time the worktable opens, the Pagewright walks the
  reader through it on the crooked draft, one line at a time, each gone once
  done: drag a scrap somewhere better (any move, resize or twist counts), tap
  Marks and put one on the page, then keep it ("Keep Page" from the
  Inscription, "Export → Keep in Book" from the studio). It can be closed.
  This replaces the one-off Pagewright note for that first visit.
- **Contents** has no first-open note. Its header already says what it is.

Not built or tested yet.

## The Belief loop, walked (2026-12-11, uncommitted)

bj: the week needs to teach the core loop. Notice things, write one sentence
and keep it, earn Belief, then spend Belief on the fiction or give it to Cast
members or kinds of Pages. Then: "It needs to be interactive or guided."

Before this, the loop was taught only in pieces. The First Mission covered
notice, write and keep. A keep receipt said "Your attention kindled 1 Belief."
Zara's one-time note appeared when the Belief menu was first opened. The first
fiction spend said a line once. No lesson connected these, and none had the
reader do it.

The fix is two lessons, practices 7 and 8, that come next after the First
Mission and before the Compass.

- **Get Some Belief.** The gold Belief tab glows. The leaf says what the tab
  is, gives the reader's current Belief, and says there's one way to get more:
  notice something real, write one sentence, keep it. The button, **Write one
  sentence**, opens a Page with the prompt "Something you noticed today. One
  sentence." Keeping it shows the usual receipt ("You noticed something and
  kept it, so you got 1 Belief.") and the line "That's how you get Belief.
  Every sentence you keep gets you more. Now I'll show you what it's for."
- **Spend Some Belief** takes the same leaf straight after that keep, so most
  readers walk the whole loop in one sitting. If they leave first, it's the
  next day's lesson. It says Belief is spent two ways. Stories cost it: a
  Vignette, Letter or Note takes some to write. It can also be given to the
  Cast, who then come round more, or to a kind of Page, which then appears
  more, and taken back later. The button, **Give some Belief**, opens the
  Belief menu on the Cast. Tapping the glowing tab does the same while the
  lesson is out. Zara's first-open note stays quiet, and a gold line at the
  top of the list says "Pick someone from the Cast below. Tap their name, then
  tap Give Belief." After the gift, that line says what happened and the whole
  loop: "You put 3 Belief into Pippa. Now Pippa will come round more. That's
  the whole thing. Notice something. Write one sentence. Keep it. Get Belief.
  Spend it." Then the lesson leaves the desk, and the tab stops glowing.
- **The earn and spend lines say it plainly.** A Page that costs Belief reads
  "This Page cost 2 Belief." The first story spend gives the exact cost: "5
  Belief went into this Vignette. That's what lets me write it. Belief only
  comes from your own noticing, so you paid for this story with something you
  saw." Later spends say only the cost.
- **Order now.** Get Some Belief → Spend Some Belief (usually the same day) →
  Compass → Pagewright → Compass run → (day 6) Read the Week Back → Test One
  Belief → Chat → Free Folio → Calendar → Bell.

Built and played through in the simulator (2026-12-11): keep the sentence,
Spend Some Belief takes the leaf, give 3 Belief to a Cast member, the
finished line shows, the lesson leaves, the tab goes quiet. A Belief lesson
now stays the day's lesson across relaunches until it's done (the app writes
`belief-lesson:earned` / `belief-lesson:given` to the first-run ledger); a
reader who skips it isn't asked again the next day. The test suite hasn't been
run.

## The Pixie shows the way (2026-12-11, uncommitted)

bj: "Maybe the glowing pixie should guide them, like it flies and lands on the
next step as the lessons unfold." Tapping her should still make her eek, and
the places she lands should keep their glow.

- **What she lands on.** Each lesson's next step offers itself through
  `PixieGuideProbe`, and the best offer wins:
  - inside the Belief menu (best): the first Cast name before the gift, then
    the gold line that says what the gift did;
  - the button on the open leaf of any first-week lesson ("Show me where",
    "Write one sentence", "Give some Belief", "Open Read This First", and so
    on);
  - a glowing tab on the edge (Capture until the first catch, Belief while a
    Belief lesson is out).

  She flies there from wherever she was, hovers on the step's top edge,
  bobbing, and stays until it's done. Then she flies on to the next step, or
  back to her own business.
- **One tap.** Pressing the step opens it, and she eeks, spills her pockets
  and bolts off it. Touching her while she sits on a step does the same, since
  touching her there is touching the step. If what the step opens already
  covers her, you hear the eek. Anywhere else, a poke is still just a poke.
- **The glow stays.** Leaf buttons and Cast names she lands on get a gold
  ring. The tabs keep their own reveal glow.
- **In the Belief menu.** She normally hides while the menu is open. During
  Spend Some Belief she comes in to show which name to tap, and she can only
  be touched while she's on a step, so she never catches a tap meant for the
  menu.
- **Reduced motion.** She's drawn at rest on the step. Touching her opens it.
- **Not covered.** She can't follow into sheets (the Capture choices, a
  Plain Page, the Pagewright), so the Pagewright keeps its walkthrough card.
  On a lesson long enough to span leaves, the button is on the last leaf, so
  she has nothing to land on until the reader gets there.

Built and played through in the simulator (2026-12-11). On the earn lesson
she flew from the tab to "Write one sentence", and touching her opened it. On
the spend lesson she landed on the button, then in the menu on the first
person in the Cast (never the Book itself), and moved onto the finished line
after the gift. The eek sound wasn't checked. The test suite hasn't been run.

## No rating prompt during the lessons (2026-12-11, uncommitted)

Playing the Belief lessons through, Apple's "Enjoying ReEnchanted?" sheet came
up in the middle of Spend Some Belief: two days with pages and five kept were
enough to trigger it. It now also waits until no lesson is on the desk, the
Belief guide isn't open, and the first week's lessons are all done. Nothing is
marked asked while it waits, so a later keep tries again. The location
question after the first keep stays as it is (bj).
