# Does the Book remember my Tuesday?

13 December 2026 · 180 days · five scripted Readers · 615 visits per scenario

## After the changes

**The Book can finish Monday on Thursday.** A Reader who opens only for lunch previously missed every automatic story. In the revised timing study their next opening can finish 51 of their 52 days. Their last Thursday is waiting when the study ends. The Book keeps the story on Monday's archive row, records when it finished and offers it in Pages Rising on Thursday without opening a sheet.

| Reader | Original opportunities | Revised opportunities | Finished on another visit | Revised nights with personal input | Protected passages bound / queued |
|---|---:|---:|---:|---:|---:|
| Enthusiast | 103 | 180 | 77 | 180 | 27 / 27 |
| Occasional lunchtime Reader | 0 | 51 | 51 | 51 | 27 / 27 |
| Adventurer | 22 | 35 | 29 | 25 | 27 / 27 |
| Quiet Reader | 39 | 39 | 0 | 0 | 27 / 27 |
| Returning after six weeks | 20 | 98 | 78 | 98 | 15 / 15 |

Both columns use the same scripted participation in the three monthly issues. The revised column assumes the local model is ready and has time to finish each job. It counts a recovered day and tonight separately when both can be written. The calendar date belongs to the story. The actual wait is measured through the visit when the writing finishes.

- **The next opening.** [Recovery](../Shared/SurfaceAndCurator.swift#L92) takes one unfinished day from the previous seven calendar days. The [foreground task](../InsideCoverApp/ContentView.swift#L21442) uses an archive ending on that night. Current GPS, live Radio and current Cast undertakings stay out. It rechecks permissions and the source archive after generation and publishes used flags with the saved story. A cancelled job leaves the day eligible. The ordinary evening clock still has its own turn.
- **After a gap.** The first December story no longer mixes October writing into a December day. A suitable light sentence can appear with its date on the doorstep. Old monthly passages remain owed. A current passage gets priority, and older material travels under a date outside Gemma's current scene. One passage waits 48 days in this replay, including the six-week absence.
- **The Reader's part.** Written Wicker returns now qualify for the ordinary Keep reward and the first early callback. All 26 of the Adventurer's written returns qualify for a reward. The callback itself cannot pay again. A fiction choice alone cannot crowd a usable personal detail out of the scene plan. Quotes, protected history and Book fiction remain separate. An empty evening no longer offers an unwritable braid.
- **What made it onto the page.** The saved October lab run contains ten choice-bearing passages. Each appears exactly once. The earlier bakery souvenir has no direct contribution tag on the 23rd, yet the end piece returns in the text. Counting IDs alone understates some returns. The lab outputs predate these changes. No new generation quality result follows from the timing study.

### Whose words came back?

I paired the [October input Pages](fixtures/october-simulation-kept-pages.json) with the [saved stories](fixtures/real-braids-october-2026.json) by date. All 31 dates line up. **No input Page ID matches a same-day contribution tag across these two exports.** They use the same scripted material, but this comparison can establish only what words recur. The separate landing example below has its own source Pages.

The [wording check](../scripts/saved-story-consequence-audit.py) looks for four consecutive words from an entry that occur together in the story, excluding sequences shared with another same-day input. It ignores case and allows common first-person changes such as “my” to “your”. A match can be incidental. A retelling can also change every phrase and still be recognizable.

| October input | With a matching phrase | What I found on reading |
|---|---:|---|
| Ordinary Reader entries | 39 of 42 | The unmatched entries were the emails due Friday on the 6th and two weather entries on the 9th and 11th. |
| Replies to Cast | 0 of 3 | Zara on the 5th and Ambrose on the 19th got their openings. The Reader's stair and soup answers disappeared. Wicker's note on the 9th said to check the other bag. Only the Reader knew what was in it. |

I misread the line “You should do that more often” on 15 October as generic advice. The diary actually says “I should do that more often.” Changing the pronoun made the Book give an order. A detail can survive almost word for word and still change hands.

**What changed in the telling.** The [Wonder braid](../Shared/WonderBraid.swift) now keeps an eligible reply beside the selected sender's own words. A question takes precedence over a stock opening. For Wicker, the Reader gets the last word.

> Wicker Eddies left a note: “I did not leave the pen in your bag. Check the other bag.” You wrote back, «I checked the other bag. It was in the other bag. I am not saying thank you.»

The example uses the original entries. The limit is 65 words for the whole answer, otherwise one complete opening sentence within that limit. The Page must first pass the night's permissions. The quotation check honors explicit shelf tags and looks for sensitive or heavy material in the answer itself. Zara's “I regret that” belongs to Zara. Replies also stay out when the sender is unknown or the quotation marks would be ambiguous. The story credits the Reader with writing the answer. Whether they ran the errand is a separate question.

The [scene plan](../Shared/BraidScenePlan.swift) attributes written thoughts beginning with “I should”, “I must”, “I ought to” or “I had better” to the Reader, including when an older thought returns. The Wonder telling preserves those words directly. The plain Gemma fallback gets the attributed thought in its prompt and can still omit it. The paired exchange is specific to the Wonder telling. Neither path has been replayed with fresh model output since this change.

### Does the right person remember?

The [writing desk](../Shared/WritingDesk.swift) used to choose from nine named characters. Now every available character can follow up on an eligible answer to their own note or letter. They can also be chosen to write a spontaneous note about a Souvenir. These decisions are different. Belief affects the Souvenir draw. No amount of Belief lets Pippa answer mail addressed to Ambrose. The Book rechecks the available Cast before releasing held writing, including characters the Reader added.

The [vignette writer](../Shared/Vignette.swift) can bring in one exchange from the last 21 days after the lead and companion have been chosen. If the scene already gives the Reader's kept words a place, those words keep it. Otherwise the newest eligible exchange belongs to its recipient alone. A note the Reader kept can carry the character's answer into later fiction. A note still in the drawer cannot. The opening asks the character to do something with the detail. The choice and its consequences stay with the scene.

For example, suppose the Reader tells Ambrose that the soup was too salty. The next time he appears, he might set a second bowl beside the first. “This one's for the salt. It can have its own.” This illustrates the intended effect. It is not a recorded generation.

The scene records which Page supplied the writing prompt. That lets the Book retire a prepared scene if its source changes and avoid asking for the same exchange again after a Keep. The stamp establishes only what the writer received. The writer can still ignore the detail. The new check rejects a draft that copies six consecutive words of the source, or the whole source for shorter messages.

The [speaker simulation](../scripts/reader-loop-audit.py) includes 23 core characters and both Dictionary Rebellion characters. It assumes no visiting guest or custom Cast. With all writers eligible on each of 4,096 independent draws, every writer appeared. Pippa won **169 draws at zero Belief and 475 at twelve**. In the 180-day run with three recent writers resting and twelve gifts over time, she won **4 and 15** respectively. The earlier nine-person run below gave her more turns in absolute numbers. Widening the Cast makes each individual writer rarer. Neither simulation measures delivered notes or generated dialogue.

### How to check whether Readers notice

The Swift replay logs the number of personal inputs reaching the plan, choice passages, first-three-leaf callbacks and identical-source speaker draws with and without Pippa Belief. On the monthly Enthusiast route it also compares opening seats for Wicker Dares at baseline and with twelve extra points, holding the same prior history fixed. A changed score, a visible leaf and a felt consequence are three different observations.

For a reader session, let the Reader open the Book unaided. Ask “What, if anything, came back?” before naming any Page or Cast member. Record whether they identify their own particular detail, recognize a choice, or connect a change to a gift of Belief. Then check their account against the original Keep and saved passage. Count prompted recognition separately. Leave a quiet Reader free to enjoy fiction without supplying evidence of a personal day. These checks require willing Readers and have not yet been run.

## Original assessment, 12 December

The following observations and timeline describe the earlier implementation. They provide the baseline for the comparison above.

The [public page](https://reenchanted.app/) promises a daily story that remembers ordinary life. The [local five steps](../LandingPage/index.html#L108) make a stronger bargain. The Reader notices something, writes a sentence, keeps it or rips it out, and spends Belief on who or what matters. The Book takes it from there, returning the day in fiction and eventually in books. The test I care about is whether I can point to something in the story and say, **“That happened to me. How did you remember?”**

## Six months at different hours

The numbers below are **opportunities for an automatic braid**, assuming all eligible work succeeds. The first column of counts excludes monthly scenes. The rest include the three scripted monthly routes. A personal sentence counts when it enters a braid's input window. The planner can still leave it out, and only the resulting prose can show whether it came back well.

| Reader and routine | Visits | Braids without issues | With issues | Nights with personal input | Personal keeps reaching a window | Protected passages bound / queued | Longest wait among bound passages |
|---|---:|---:|---:|---:|---:|---:|---:|
| Enthusiast, daily souvenir, four late nights a week | 180 | 103 | 103 | 103 | 180 / 180 | 27 / 27 | 3 days |
| Occasional, Monday and Thursday lunch, one sentence each time | 52 | 0 | 0 | 0 | 0 / 52 | 0 / 27 | All pending |
| Adventurer, four visits a week, Friday written returns, late Sundays | 103 | 0 | 22 | 21 | 21 / 26 | 27 / 27 | 18 days |
| Quiet, nightly fiction and Radio, keeps one generated letter each Monday | 180 | 26 | 39 | 0 | No personal keeps | 27 / 27 | 1 day |
| Returning, weekdays, late Wednesdays, six weeks away | 100 | 20 | 20 | 20 | 96 / 100 | 15 / 15 | 55 days |

### What it feels like on particular days

- **The Enthusiast.** In the baseline, 103 souvenirs reach a window the same day and 77 arrive later. Monthly material shares 16 windows with kept Pages. The Book has something personal to work with every time. How much of yesterday survives today's stronger detail is a separate editorial question.
- **The lunch Reader.** They write at 12:30 and leave at 12:45. Even if they finish every phase opener, all 27 passages are still waiting in March. Moving just their first visit's last check to 9:35 p.m. produces one baseline braid. Adding a late check on every writing day gives 52. A weekly volume can exist without any of these stories.
- **The Adventurer.** On Friday 2 October they keep a written return and play the lunch scene. On Sunday 4 October the Book can carry Serenity's map and Wicker's bread even though Friday's sentence has fallen outside the first window. That protected scene alone establishes the first braid. The following Sunday can now gather Friday 9 October's sentence. Five early Friday returns remain in the archive outside the input windows. Without monthly scenes, one extra late check on the very first Friday changes the baseline from zero to 25.
- **The Quiet Reader.** Three nights carry protected text alone. Other nights can use letters or kept fictional Pages. Radio can colour a scene. Listening gives the Book no evidence of what happened in the Reader's kitchen. This is a valid way to enjoy the Book, and a different measure of success.
- **The returning Reader.** Their first late check after the break is 9 December. The same input window gathers 22–23 October and 7–9 December. The first two protected slots go to October. On 16 December the last castle passage arrives beside the Roll from *The Long Watch*, 55 days after the castle scene. There are no invented days during the absence. The risk is that two different periods read as one day.

## The five promises

| Promise | Assessment |
|---|---|
| Send me looking | The [earlier day 0–7 desk check](first-weeks-guidance-audit.md#the-loop-leads-every-desk-2026-12-11-uncommitted) found a way out every day after the ordering change. The first three visible leaves matter. A reserve candidate is no help until the Reader sees it. Long-run visibility remains unmeasured. |
| Let me keep a sentence, earn Belief and see it come back | Plain Pages, souvenirs and Playful Missions earn the ordinary reward. In the alternating Friday route, 13 of 26 written returns qualify. [Wicker Dares are absent from the ordinary reward switch](../Shared/WorldSystems.swift#L12458) and from the [first “It Got In” callback](../Shared/SourceAdapters.swift#L13051). Separate completion rewards and other callbacks can exist. The callback can work without Gemma. This study assumes kept, eligible material and does not exercise deletion end to end. |
| Let my Belief matter | [Cast ranking](../Shared/StoryEngine.swift#L4144) includes Belief alongside context and recent appearances. [Page investment](../InsideCoverApp/ContentView.swift#L8199) refreshes the desk and [strong preferences reduce repetition penalties](../Shared/SurfaceAndCurator.swift#L10044). In an isolated [folded-note speaker draw](../Shared/WritingDesk.swift#L416), Pippa wins 18 of 180 draws at neutral weight and 32 after twelve one-point gifts. This assumes nine available voices, one fresh source daily and the last three speakers resting. These are possible assignments. Release, opening, later story prominence and Reader recognition remain separate. |
| Turn my day into tonight's fiction | The strongest saved example delivers. The [active 9:30 clock](../InsideCoverApp/ContentView.swift#L21421) and the [first braid's midnight cutoff](../Shared/SurfaceAndCurator.swift#L7) leave large gaps. After the first braid, the last braid time becomes the cutoff. A Page outside the window stays archived. The [6 p.m. offer and three-Page first-session exception](../Shared/SourceAdapters.swift#L2936) require Reader action. An evening offer can also appear when the [writer has no eligible material](../InsideCoverApp/ContentView.swift#L21192). |
| Make books from it | [Weekly selection](../Shared/MonthlyEdition.swift#L5509) needs two editorial Pages before adding braids. In the baseline the Enthusiast and lunch Reader each have 25 full weeks with enough raw keeps and a visit during the next four days. The Adventurer and Quiet Reader each have zero. The returning Reader has 19 qualifying weeks and 18 timely visits. These are upper bounds before curation. Closed weeks can also be requested manually. The [Count rehearsal](../ContentPacks/count-unbound/README.md#L133) previously carried a Reader sentence and protected prose through an isolated Rabbit save, reload and four PDF writers. Sustained delivery and physical printing remain untested here. |

## What the monthly issues and Gemma each do

The Book has several ways to put fiction on the page. They have different claims on what actually happened.

1. **Monthly authorship.** A [committed node and its choice](../Shared/MonthlyIssueNativeContent.swift#L1325) freeze the intended words. [Pending matter](../Shared/MonthlyIssueNativeContent.swift#L1744) includes completed scenes, completed nodes and reports with story text. A report conveys public history without putting the Reader there. Up to two passages take priority in the world strand. The rest wait. The publisher inserts the protected words and records their identities. A [night with only protected text](../InsideCoverApp/ContentView.swift#L21331) can bind directly.
2. **Generated Pages kept earlier.** The [writing invitation](../Shared/WritingDesk.swift#L454) can hide the subject. A draft in the drawer has a different status from a kept letter. In a sensitivity run, accepting one extra generated note on an otherwise empty late visit at least 14 days after the previous extra note takes the Adventurer from 22 to 25 opportunities and the Quiet Reader from 39 to 51. The Quiet Reader still has zero personal sentences. This estimates the effect of accepting notes, without predicting how often the desk will produce them.
3. **Gemma writing the night.** The [scene planner](../Shared/BraidScenePlan.swift#L805) chooses among eligible material. The [writer](../InsideCoverApp/LocalBrainServices.swift#L1276) can combine lived details, kept fiction, continuity, Cast business, weather and Radio, with protected monthly words supplied separately. It tries the Wonder path and can fall through to another model telling. If every attempt with Pages fails, only one authored-only night apiece survives for the Adventurer and Quiet Reader in this stress case. Nothing else binds. This is an extreme failure case, with no estimated failure rate.

### Reading the saved Gemma stories

The [landing example](fixtures/landing-braid-example-october-2026.json) preserves the exact 23 and 30 October outputs from revision `b1c3d55c`. The [31-night file](fixtures/real-braids-october-2026.json) was replaced at `0f8a378b`. Both are Gemma lab runs with synthetic Reader input. The paragraphs, endings and world material vary. The two versions of 23 October both contain the bakery cat, the mirror, the street mapped by smell and the remembered end piece from 2 October. The Reader's diary supplied the walk and its insight. The Book's distinctive contribution is returning the older detail at the right moment.

The current 31-night file gives a more demanding test of the monthly material.

- On ten nights with protected passages, all **18 of 18** appear exactly once in their saved bodies. The receipt IDs agree. The median share of the story occupied by these passages is **40.6%** by whitespace word count, including titles. Three nights reach at least half. That makes the opening and continuation especially important.
- Twenty-four stories carry a lived claim, including seven of the ten with protected passages. A claim can include a choice or a memory. It cannot certify that this day's actual sentence came back.
- On 15 October the coin with a hole in it and Dracula's trouble with the future tense sit beside one another. The apparent advice at the end comes from the diary, as the comparison above shows. On 30 October the postcard on the back step finds an earlier visit to the same step. The second story gives me a reason to keep writing.
- The lab marked 24 stories short and 23 as missing a continuity beat. Even the bakery story with its 21-day return has the latter flag. Treat those as review prompts. The repeated letter opening on four Mondays also comes from the [fixture](../InsideCoverApp/EditionProofHarness.swift#L1529). Attributing every repetition to Gemma would misdiagnose the problem.

## Priorities identified in the original assessment

1. **Bring back the last unfinished day on the next opening.** Keep 9:30 as the ritual. If it passed while the Book was closed, let the Book work quietly when next active. Bound the first catch-up to a recent eligible day. Preserve its real date, keep today's writing separate, respect seals, removals and permissions, and mark sources used only after a successful save. A failed or interrupted attempt must be safe to retry. The lunch Reader should encounter Monday's detail on Thursday without learning a schedule.
2. **Give a long absence its own handling.** Acknowledge the last true detail before the gap. Give old monthly scenes their dates and let the current issue breathe. Preserve each protected passage once. Never imply attendance at a missed scene.
3. **Check the Reader's place in the finished story.** For each eligible night, trace a specific personal detail from Keep through selection to the saved words and then the edition. On a fiction-only night, test that no lived event was invented. Resolve the written Dare reward discrepancy and align the evening offer with what the writer can actually do.

## Reproduce the study

From the repository root, run the following with Python 3. The optional outputs contain synthetic inputs only.

```sh
python3 scripts/reader-loop-audit.py --events /private/tmp/reader-loop-180.tsv --issues /private/tmp/reader-loop-issues.json
python3 scripts/saved-story-consequence-audit.py --monthly-input /private/tmp/reader-loop-issues.json
```

The TSV isolates the evening clock. The optional issue JSON adds foreground recovery and monthly participation. “Evening only” uses the revised seven-day boundary, so the original unbounded gap remains a historical comparison. The [timing model](../scripts/reader-loop-audit.py) covers 7 September 2026 through 5 March 2027. Days beyond December are projections. Each visit has a scripted opening and final active check. The Book is assumed ready and free at the check. No manual braid, re-braid, extra automatic retry, silent background generation or implied participation is counted.

The monthly scenario assumes access to *The Count Unbound*, *The Guest Who Came on All Souls* and *The Long Watch*. At the first visit in each available phase it plays the opening scene through the first branch, keeps each node and includes eligible prerequisite reports. This yields 12 phase openings for four Readers and seven for the returning Reader. It deliberately gives even the lunch Reader time to finish the route. Other scenes, alternative choices, installation, discovery, interruptions and future packs are outside the model.

The [opt-in Swift replay](../Tests/InsideCoverCoreTests/ReaderJourneyPlaySimulationTests.swift#L1638) accepts those files via `REENCHANTED_JOURNEY_EVENTS` and `REENCHANTED_JOURNEY_ISSUES` in `testSixMonthLandingLoopReplay`. It checks the real window, exact Page IDs and protected passages, and records arranged desk offers, citations, weekly eligibility and planner selections. It starts after Welcome, scripts the keeps independently of the offered leaves and uses synthetic completion markers. Its desk counters are diagnostics. The timing study ran, and the Swift source was checked statically. No app build, XCTest execution, fresh generation, device session or Reader observation was part of this audit.
