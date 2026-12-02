"""Paper and words: the printed books' activity leaves (an editionPlayPack, publication scope) and
December's words for the sentence helper (a sentenceBuilderPack).

The weekly leaf prints once, in the first weekly that overlaps the month. A monthly binds two of
different forms, preferring the phase it was written for. The seasonal leaf is for the winter Term.
The sentence words stay installed after December, so they're winter-night words, not month words.
"""

from content_common import EVENT_ID, PACK_ID

PLAY_ID = f"{EVENT_ID}-december-2026-play"


def prompt(id, label, lines=1, note=None):
    p = {"id": id, "label": label, "writingLines": lines}
    if note:
        p["note"] = note
    return p


def leaf(id, title, listing, instruction, form, cadence, slot, footprint, phases, *, body=None, prompts=(),
         options=(), answer=None, described=None):
    return {
        "id": f"{EVENT_ID}.play.{id}", "title": title, "contentsListing": listing, "instruction": instruction,
        "form": form, "cadence": cadence, "templateSlot": slot, "footprint": footprint,
        "eventPhaseIDs": list(phases), "eventOutcomeIDs": [], "body": body, "prompts": list(prompts),
        "options": list(options), "answerKey": answer, "assetName": None, "accessibilityDescription": described,
    }


ROLL = leaf(
    "roll-of-your-house", "The Roll of Your House", "The Roll of Your House · everybody under your roof, by name",
    "Before midwinter the Academy reads out every soul under its roof, and every soul answers. Write your house's "
    "Roll. People first. Then everybody else.",
    "journal", "weekly", "weeklyInterruption", "rectoWithBlankReverse", ["the-roll", "the-lights"],
    body="Read it out one night, slowly, and wait a moment after each name for the Here.",
    prompts=[
        prompt("people", "THE PEOPLE · everybody who sleeps under your roof", 5),
        prompt("animals", "THE ANIMALS · fur, feathers, scales, the spider in the bath", 2),
        prompt("somebody", "THINGS THAT HAVE BECOME SOMEBODY · the kettle, the stair that creaks, the clock that's fast", 4),
        prompt("answers", "WHO ANSWERS FOR THEM", 2),
        prompt("away", "AND WHOEVER'S AWAY TONIGHT, WHO'S STILL ON IT", 2),
    ],
    described="A page for writing a household roll: people, animals, things that have become somebody, who answers "
              "for them, and whoever is away.")

RIDDLES = leaf(
    "riddles-at-the-range", "Riddles at the Range", "Riddles at the Range · five old ones and one with no answer",
    "Long nights are got through with company and noise. Ask these at the table, or in the dark. Write your guess "
    "under each. Then write one of your own.",
    "journal", "monthly", "readerWorktable", "singlePage", ["the-lights", "the-watch"],
    body="The answers are at the back of the book. Don't look till everybody's given up.",
    prompts=[
        prompt("one", "1. The more of these you take, the more you leave behind.", 1),
        prompt("two", "2. What can you catch but never throw?", 1),
        prompt("three", "3. What gets bigger the more you take away from it?", 1),
        prompt("four", "4. What goes up and down the stairs without moving?", 1),
        prompt("five", "5. What breaks if you so much as say its name?", 1),
        prompt("six", "6. Pippa's. What colour is the inside of a closed box?", 1),
        prompt("yours", "YOUR OWN RIDDLE", 2, note="WHO GOT IT"),
    ],
    answer="1. Footsteps. 2. A cold. 3. A hole. 4. A carpet. 5. Silence. 6. There isn't an answer. "
           "That's the point. If you found one, keep it to yourself.",
    described="Six riddles with a line under each for a guess, and space to write a riddle of your own and who got it.")

RULES = leaf(
    "rules-for-a-long-night", "Rules for a Long Night", "Rules for a Long Night · a notice in need of a black pencil",
    "Black out most of it. Leave what the longest night was trying to say.",
    "blackout", "monthly", "afterWorldEvent", "singlePage", ["the-watch", "the-twelve-nights"],
    body="On the longest night every lamp in the house is to be put out except the lights in the windows, which are "
         "to be kept lit until the sun comes back. Every soul under the roof is to sit up, in a coat if cold, with "
         "everybody they live with. Nobody is to go out on the road, whatever calls, however far off it sounds. If a "
         "name is called, answer only to your own. If something stops at the window, be polite. If it asks a riddle, "
         "you may answer, and you may ask one back. Keep the light lit. Somebody out there used to be in here once, "
         "and is still looking for the way home, and does not remember it. Do not hang the washing out for twelve "
         "nights after. Count everybody in the morning, the people and the kettle too. Whoever kept watch with you "
         "is to be given the first cup of tea. Write down what the dark said. Nobody else will.",
    prompts=[prompt("left", "WHAT WAS LEFT", 1)],
    described="A full page of an old notice about keeping watch on the longest night, to be blacked out until a "
              "short message remains, with one line to copy it out.")

TWELVE = leaf(
    "the-twelve-nights", "The Twelve Nights", "The Twelve Nights · one line a night, from the longest to the first",
    "The twelve nights after midwinter run from the longest night to New Year's Day. The old stories say things talk "
    "then, if you let them. One line a night: what said something, and what it said.",
    "journal", "seasonal", "seasonFinale", "rectoWithBlankReverse", ["the-watch", "the-twelve-nights"],
    body="It's all right to miss a night. The Twelve Nights don't keep score.",
    prompts=[prompt(f"night-{n:02d}", f"NIGHT {word}", 1) for n, word in enumerate(
        ["ONE · 21 DECEMBER", "TWO", "THREE", "FOUR · CHRISTMAS EVE", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE",
         "TEN", "ELEVEN · NEW YEAR'S EVE", "TWELVE · 1 JANUARY"], start=1)],
    described="Twelve short lines, one for each of the twelve nights from 21 December to 1 January, for what said "
              "something in the house and what it said.")

PLAY_PACK = {
    "id": PLAY_ID,
    "version": 1,
    "entitlementPackID": PACK_ID,
    "eventID": EVENT_ID,
    "eventStartMonth": 12,
    "eventStartDay": 1,
    "eventDurationDays": 31,
    "eventStartYear": 2026,
    "leaves": [ROLL, RIDDLES, RULES, TWELVE],
    "isCore": False,
}


WORDS_PACK = {
    "id": f"pack.{EVENT_ID}",
    "displayName": "",
    "ritualTitle": "",
    "replayPrompt": "",
    "replayHelper": "",
    "vagueWords": [],
    "avoidWords": [],
    "concreteWords": ["candle", "saucer", "chalk", "frost", "lantern", "snuffer", "hound", "goose", "feather",
                      "hoof", "sill", "slate", "flask", "mitten", "holly", "ivy", "orchard", "bough", "wick"],
    "sensoryWords": ["frost-white", "candlelit", "waxy", "starlit", "breath-misted", "bone-cold", "ember-warm",
                     "smoke-blue", "hushed"],
    "animateVerbs": ["kept watch", "guttered", "leaned", "waited", "called", "answered", "knocked", "flickered",
                     "held", "glowed"],
    "crossingWords": ["candle-quiet", "frost bright", "wax gold", "long-dark blue", "window warm"],
    "themes": [
        {
            "id": "long-night",
            "name": "Long Night",
            "anchors": ["candle", "window", "frost", "dark", "night", "lantern", "lamp", "star", "sill", "chalk"],
            "senses": ["frost-white", "candlelit", "starlit", "bone-cold", "ember-warm", "hushed", "smoke-blue"],
            "verbs": ["kept watch", "guttered", "waited", "knocked", "answered", "flickered", "held"],
            "crossings": ["candle-quiet", "frost bright", "long-dark blue", "window warm"],
        },
        {
            "id": "wassail",
            "name": "Wassail",
            "anchors": ["orchard", "apple", "tree", "bough", "cider", "toast", "branch", "root"],
            "senses": ["ember-warm", "frost-white", "sticky", "spiced", "loud"],
            "verbs": ["toasted", "promised", "rattled", "answered", "slept"],
            "crossings": ["apple-wood dark", "cider gold"],
        },
    ],
    "starterTemplates": [],
    "version": 1,
    "author": "The Book",
    "availability": "userImported",
}
