"""Relics: small keepsake leaves for readers who lived a scene AND did its real-world crossing.
October's and November's are the pattern. Each one says what it's a trace of, plainly, for a
Reader who comes back to it in March."""

from content_common import EVENT_ID, PACK_ID, atom, dec, needs

RUN_ID = "the-long-watch:2026"
DETAIL = "The Long Watch · December 2026"


def receipt(content_id):
    return {"kind": "receipt", "receipt": {"contentID": content_id, "state": "completed", "scopeID": PACK_ID,
                                            "runID": RUN_ID, "minimumOccurrences": 1}}


def relic(slug, title, body, braid):
    id = f"{EVENT_ID}.relic.{slug}"
    leaf = {"id": f"{id}.leaf", "title": title, "body": body, "prompt": "Keep this trace.", "choices": [],
            "braidText": braid}
    return {"id": id, "packID": PACK_ID, "eventID": EVENT_ID, "title": title, "opening": body,
            "prompt": "Keep this trace.", "detail": DETAIL, "choices": [], "entities": ["The Book"],
            "tags": [EVENT_ID, "return-relic", slug], "nodes": [leaf]}


FEATHER = relic(
    "goose-feather", "A Grey Feather",
    """The morning after the hounds went over, there was a feather on the roof by the skylight.

It's grey, with a white edge, and it's longer than my spine. Gwendolyn Mythwright found it. She's the student who files impossible animals. She held it up to the light for a long time.

“Goose,” said Penny, from the ladder. Penny Blackletter keeps the Academy's records, and she likes things that can be proved. “Pink-footed. I told you.”

“Or a hound's,” said Gwendolyn.

“Hounds haven't got feathers.”

“Not the ordinary kind,” said Gwendolyn, and filed it under both.

The Wild Hunt rides over the roofs on the long nights, horses and hounds and riders, and in the north of England people used to say the geese going over were its dogs. Nobody's sure. That's why there are two files.

She gave me the feather to keep between my leaves, because she says I'm the only file that never argues. It's still a bit cold. It smells of very high up.""",
    "I kept the grey feather Gwendolyn filed under both, the goose and the hound, beside what you heard go over.")

SAUCER = relic(
    "saucer-wax", "The Wax off a Saucer",
    """On St Lucy's Day Penny put a candle on a saucer in every west window of the Academy. She's the student who keeps the records, and she counts everything. Thirty-one candles. They stayed lit all the way to the longest night.

At the end of the row there was one more saucer. For your window. Penny put it there herself and wrote your name on a card beside it.

When the Twelve Nights started she went round and scraped the saucers clean. Ambrose, the cook, wanted them back for the Kitchens. Most of the wax went in a tin for next year.

The wax off the last saucer she didn't put in the tin. It's a little flat round of it, with a dent in the middle where the wick stood, and one drip down the side that's gone hard in the shape of a comma.

She pressed it between my leaves without saying anything. It's left a pale round mark, the size of a coin.

The Wild Hunt went over that row of windows on the longest night. The old stories say a light in the window means somebody's watching for whoever's out there. Yours was the end of the row.""",
    "I kept the wax off the last saucer in the row, the one Penny set for your window, beside the light you lit.")

CHALK = relic(
    "chalk-stub", "A Stub of Cold Chalk",
    """There's a menu board in the Kitchens where Ambrose Trencher, the cook, writes what's for supper. In December, riddles started turning up on it in the mornings. In chalk. In a hand nobody knows.

Nobody at the Academy wrote them. The Academy thinks it's the Huntsman, the one who leads the Wild Hunt over the roofs on the long nights. He plays riddles. He asked them at the windows on the longest night.

On the ledge under the board, after the riddles had started, Penny found a stub of chalk that wasn't any of the Kitchens' chalk. It's grey and short and worn down on one side, the way chalk goes when somebody writes a great deal with it.

It's cold. Not cold like a stone in the morning. Cold like it's been somewhere cold for a long time and hasn't warmed up yet.

Ambrose said throw it out. Penny Blackletter, who keeps the records, said it's evidence. Gwendolyn Mythwright, who files impossible animals, said it's a guest. In the end they put it between my leaves, where it's left a long pale smudge, like a road.

It still hasn't warmed up. I've stopped expecting it to.""",
    "I kept the stub of cold chalk off the ledge under the Kitchens' board, beside the riddle you asked.")

FROST = relic(
    "frost-on-the-glass", "Frost off the Glass",
    """On the longest night the whole Academy sat up with the lamps out and the candles in the west windows, till the sun came back. That was the Watch. The Wild Hunt went over the roofs in the dark, horses and hounds and riders, and the Huntsman stopped at a window and played riddles.

In the morning there was frost on the outside of the Great Hall's west window, the one at the end of the row. Ordinary frost, mostly. But low down in the middle of the glass there was a round soft print with two little dents in it. The kind a horse makes when it puts its nose right up to a window to see in.

Professor Boggle teaches noticing. She looked at it for a long time with her glint-lens. Then she opened the window, very slowly so the print stayed, and pressed my last leaf flat against the cold glass.

I've kept it. A flat little ghost of frost, the shape of a horse's nose, gone into the paper like a watermark. You can only see it if you hold me up to a lamp.

It's the only thing the Hunt left anywhere in the Academy. It didn't take anybody. It left that.""",
    "I kept the frost off the Great Hall's west window, the print of a horse's nose gone into my paper, beside what kept watch with you.")

LEDGER = relic(
    "ledger-line", "One Line of Wicker's Ledger",
    """Wicker Eddies is a student who argues with everything, for fun. After Christmas he ran the forfeits in the Great Hall. That's an old game for long nights. You lose a round, you pay a forfeit, something small and daft somebody picks for you.

He kept a ledger. A real one, with columns. *Owed* and *Paid*. Everybody's forfeits went in it, in his tidiest writing. It's still very untidy.

On the last page there's a line he tore out and gave to me. It's got your forfeit on it. He says I'm the only one he trusts to keep it straight.

The column for *Paid* has a tick in it, a big one, the kind you do with your whole arm. And beside it, smaller, he's written: *In full. With interest. The interest was the face they made.*

The long nights are when the Wild Hunt rides over the roofs, and the old stories say company and noise are how you get through them. Forfeits are noise. Wicker's very good at noise.

I've kept the line. The tick's gone through to the other side of the paper.""",
    "I kept the torn line of Wicker's ledger with your forfeit on it, ticked off paid, beside the forfeit you paid.")

# (relic, scene that must be completed, crossing that must be completed, phase, first day, last day)
RELICS = [
    (FEATHER, "the-long-watch.scene.gabriel-hounds", "the-long-watch.mission.listen-up", "the-lights", dec(13), dec(20)),
    (SAUCER, "the-long-watch.scene.lucy-light", "the-long-watch.mission.light-in-the-window", "the-twelve-nights", dec(22), dec(31)),
    (CHALK, "the-long-watch.scene.riddles", "the-long-watch.mission.bring-a-riddle", "the-twelve-nights", dec(22), dec(31)),
    (FROST, "the-long-watch.scene.the-long-watch", "the-long-watch.mission.keep-watch", "the-twelve-nights", dec(23), dec(31)),
    (LEDGER, "the-long-watch.scene.forfeits", "the-long-watch.mission.pay-a-forfeit", "the-twelve-nights", dec(27), dec(31)),
]

SCENES_RELICS = [r[0] for r in RELICS]

ATOMS_RELICS = []
for scene, lived, crossing, phase, first_day, last_day in RELICS:
    a = atom(scene["id"], scene["title"], "storyScene", "storyScene", phase, first_day, last_day,
             interaction="choice", priority="featured", occurrence={"kind": "untilResolved"},
             tags=("relic",), dependencies=(needs(lived, policy="wait"),),
             extra={"isRequired": False, "survivesConclusion": True})
    a["gate"]["allOf"].append(receipt(crossing))
    ATOMS_RELICS.append(a)
