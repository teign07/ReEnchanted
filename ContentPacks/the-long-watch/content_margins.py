"""December's page pack (margins.reenchantedpack.json): the Cast's own business through the long
nights, winter spells for the desk, and the month's pencilings. The art (seasonal drawings and
directed marks) joins this file through content_art once it's generated."""

from content_common import EVENT_ID
from content_art import marginalia_cabinet

MARGINS_ID = "the-long-watch-margins-pagepack"


def stage(id, phase, line, trace, tags, scene, *, surface="witnessedScene", deniability=None, door=None, cast=()):
    s = {"id": id, "line": line, "trace": trace, "tags": list(tags), "scene": scene, "surface": surface,
         "phaseID": phase, "castIDs": list(cast)}
    if deniability:
        s["deniability"] = deniability
    if door:
        s["door"] = door
    return s


def door(id, title, ask, proof, tags):
    return {"id": id, "title": title, "ask": ask, "proofPrompt": proof, "tags": ["undertaking-door"] + list(tags)}


def ladder(id, actor, title, pursuit, why, stages):
    cast = [actor] + sorted({c for s in stages for c in s["castIDs"] if c != actor})
    return {"id": id, "actorID": actor, "title": title, "pursuit": pursuit, "why": why, "stages": stages,
            "castIDs": cast, "eventID": EVENT_ID}


# MARK: Gwendolyn keeps the Both File

GWENDOLYN = ladder(
    "pack-the-long-watch-gwendolyn-both", "gwendolyn-mythwright", "The Both File",
    "Keep one file for every sound that goes over the Academy at night: what it is, and what it's called.",
    "Gwendolyn won't throw away a wonder just because there's evidence for something else.",
    [
        stage("two-labels", "the-roll",
              "Gwendolyn opens a new file for the sounds going over at night, with two labels on the front instead of one.",
              "A brown card file on the windowsill of the top landing, labelled EVIDENCE and NAME.",
              ["record", "night", "sky"],
              """Gwendolyn Mythwright files impossible animals. She's a student, and she's got a drawer for the thing under the bridge and a drawer for the cat that's sometimes two cats.

Tonight she's on the top landing under the skylight with a new file. She writes on the front of it. Then she stops, and turns it over, and writes on the back too.

Penny Blackletter, who keeps the Academy's records, comes up the stairs in her dressing gown. “A file's got one label.”

“This one's got two,” says Gwendolyn. On the front it says EVIDENCE. On the back it says NAME.

“For what?”

Gwendolyn points up. At midwinter the Wild Hunt is said to ride over the roofs, horses and hounds and riders. Something's been going over every night this week, very high, calling.

“For that,” she says. “Whatever it turns out to be. Both.”""",
              deniability="A file with two labels isn't untidy. It's honest.",
              cast=["penny-blackletter"]),
        stage("bird-book", "the-roll",
              "Penny lends Gwendolyn a bird book to prove the night sounds are geese, and Gwendolyn files the bird book under both.",
              "A bird book with a ribbon at the page for pink-footed geese, tucked into the Both File.",
              ["record", "birds", "evidence"],
              """THE BOTH FILE: ENTRY 4 (G. M.)

Evidence: one bird book, lent by P. Blackletter, ribbon at page 212. Pink-footed goose. Flies at night in winter. Calls the whole way so the flock stays together. Sounds, at a distance, like dogs.

Name: Gabriel hounds. The Hunt's dogs, out early, looking for the road (north of England, old). Cŵn Annwn (Wales, white, red ears, close when they sound far).

Note: the bird book proves they're geese. It doesn't prove they're not hounds. Penny says that's not how proving works.

Note: Penny has asked for her bird book back. Filed under both.""",
              surface="note", deniability="I didn't keep Penny's bird book. I filed it. There's a difference.",
              cast=["penny-blackletter"]),
        stage("gwendolyn-letter", "the-lights",
              "Gwendolyn writes to the Reader that a wonder with evidence behind it is a wonder you don't have to be lonely about.",
              "A letter with a small grey feather taped to the corner.",
              ["record", "letter", "sky"],
              """Reader,

I'm Gwendolyn Mythwright. I file impossible animals, and this month I'm filing the sky.

Here's what I've worked out. Everybody thinks you have to pick. Geese or hounds. Weather or a ghost. A creaky stair or somebody on it. You don't. You can have the evidence for one and the name for the other, and keep both, and nobody gets hurt.

The Wild Hunt rides over the roofs on the long nights. That's the name. Pink-footed geese fly over at night in winter, talking. That's the evidence. I've written down every night they've gone over. Nineteen.

A wonder with evidence behind it is a wonder you don't have to be lonely about.

G. Mythwright

*P.S. The feather's a goose's. Probably.*""",
              surface="letter", deniability="I don't believe in the Hunt. I believe in the file.",
              door=door("gwendolyn-both", "Something You Kept Both Of",
                        "There's something you've heard or seen that has an ordinary explanation and an old story too. "
                        "Gwendolyn would like it for the Both File, with both labels.",
                        "What was it, and what are its two names?", ["sky", "night", "anywhere"])),
        stage("nineteen-twenty", "the-twelve-nights",
              "Gwendolyn adds the longest night to the Both File, and leaves the evidence side blank for the first time.",
              "One card in the Both File with the NAME side full and the EVIDENCE side empty.",
              ["record", "night", "hunt"],
              """THE BOTH FILE: ENTRY 20 (G. M.)

Night of the twenty-first. The longest.

Name: the Wild Hunt, over the Academy, from the west. Hounds. Horses. Something stopped at the window at the end of the row.

Evidence:

Note: I was in the Great Hall with everybody else, with the lamps out. I didn't go up to the roof. I didn't want to. That's the first night I haven't.

Note: leaving the evidence side blank. On purpose. Penny says that's not like me. Penny's right.""",
              surface="note", deniability="One blank card in twenty isn't a change of mind. It's a sample."),
        stage("closed-open", "the-twelve-nights",
              "Gwendolyn puts the Both File back in her drawer on the last night of the year, with its two labels still on.",
              "The Both File in Gwendolyn's drawer between the bridge and the two cats, labels facing out.",
              ["record", "ending", "night"],
              """The geese have mostly gone south. The nights are getting shorter again, a minute at a time.

Gwendolyn sits on her bed with the Both File on her knees. Twenty-three cards. A bird book that isn't hers. A grey feather.

She doesn't close it with string. She just slides it into the drawer, between the thing under the bridge and the cat that's sometimes two cats, with both labels facing out.

“Done?” says Penny, from the door.

“Filed,” says Gwendolyn. “Not done. It's the sky. It'll go over again next year.”""",
              deniability="Filed isn't finished. Ask any drawer.",
              cast=["penny-blackletter"]),
    ])


# MARK: Somebody gets Ambrose to sit down

AMBROSE = ladder(
    "pack-the-long-watch-ambrose-sits", "ambrose-trencher", "Sit Down, Ambrose",
    "Get Ambrose Trencher to sit down and be brought a plate, once, before the year's out.",
    "He's fed the whole Academy every night for thirty years and nobody's ever seen him eat sitting down.",
    [
        stage("the-chair", "the-roll",
              "Penny puts a chair by the range for Ambrose with a card on it that says his name, and he uses it to stand on.",
              "A kitchen chair by the range with a name card on the seat and a floury bootprint beside it.",
              ["kitchen", "chair", "comic"],
              """Ambrose Trencher's the cook. He's big and grey-bearded and he's got flour on him in places flour shouldn't reach. He feeds everybody, every night, and he does it standing up.

Penny Blackletter puts a chair by the range. It's a good chair, with arms. She puts a card on the seat that says AMBROSE in her best capitals.

He comes in, looks at it, and says, “That's thoughtful.”

Then he stands on it to get the big pan down off the top shelf.

Penny writes something on her clipboard. It might be *attempt one*. It might be *ow*.""",
              deniability="He's been very kind about the chair. He's been very kind on it.",
              cast=["penny-blackletter"]),
        stage("the-tray", "the-lights",
              "Wicker brings Ambrose a plate on a tray, and Ambrose gives him a job and eats it standing at the sink.",
              "A tray on the drainer with a clean plate on it and a tea towel folded over the edge.",
              ["kitchen", "comic", "supper"],
              """Wicker Eddies argues with everything, for fun. Tonight he's decided to argue with Ambrose's feet.

He makes a plate up himself. Bread, cheese, the end of the ham, a pickled onion. He puts it on a tray. He carries it across the Kitchens like it's the Crown Jewels.

“Sit,” says Wicker. “Eat. I'll do the washing up.”

Ambrose looks at the tray. He looks at Wicker.

“Right,” he says. He takes the plate. He hands Wicker the scrubbing brush. And he eats the whole thing standing at the sink, watching Wicker wash up, telling him which way to hold the pans.

“That's not sitting,” says Wicker.

“No,” Ambrose agrees, with his mouth full. “Rinse it.”""",
              deniability="He ate the plate. That's half. I'm counting halves.",
              cast=["wicker-eddies"]),
        stage("penny-attempts", "the-lights",
              "Penny writes to the Reader with the official record of everybody's attempts to get Ambrose to sit down.",
              "A ruled sheet headed ATTEMPTS, every line ending in the same word.",
              ["kitchen", "letter", "comic"],
              """Reader,

Penny Blackletter here. I keep the Academy's records, so somebody has to keep this one.

ATTEMPTS TO GET A. TRENCHER TO SIT DOWN

The chair. He stood on it.
The tray. He ate at the sink.
Professor Boggle, who teaches noticing, asked the chair to ask him. He thanked the chair.
Soren Ng drew a diagram of a man sitting down and pinned it to the larder. He corrected the knees.
Dr. Vellum told him standing all day is bad for his back. He agreed and went on standing.

On the longest night the whole Academy's going to sit up in the dark till the sun comes back, with the candles in the west windows, because of the Wild Hunt. Everybody will be sitting. Somebody has to be brought a plate.

We'll see.

P. Blackletter

*P.S. Who in your house never sits down? I'm collecting them.*""",
              surface="letter", deniability="It's not a campaign. It's a record of a campaign.",
              door=door("ambrose-never-sits", "The One Who Never Sits Down",
                        "In most houses there's somebody who feeds everybody and never sits down to eat. "
                        "Penny's collecting them, for the record.",
                        "Who is it in yours, and what did you bring them?", ["kitchen", "people", "home"]),
              cast=["soren-ng", "dr-vellum", "lydia-boggle"]),
        stage("the-window", "the-twelve-nights",
              "On the longest night Ambrose sat down at the west window with a blanket and a flask, because somebody had to watch it, and he called that work.",
              "A blanket left folded on the west windowsill of the Great Hall, a flask lid beside it.",
              ["kitchen", "watch", "night"],
              """ATTEMPTS, CONTINUED (P. B.)

The longest night. A. Trencher sat down at the west window at a quarter to five and didn't get up till the sun came over the orchard wall. Fifteen hours. Blanket. Flask.

When asked, he said it wasn't sitting, it was watching, and watching's work.

Ruling: it counts. I'm the record and I say it counts.

Note: nobody brought him a plate. He had the flask. Next time, a plate.""",
              surface="note", deniability="He sat down for fifteen hours and says it doesn't count. I've written that it does."),
        stage("the-forfeit", "the-twelve-nights",
              "At the forfeits after Christmas, Ambrose's forfeit was to sit down and be brought a plate, and Penny wrote it into the record as done.",
              "The ATTEMPTS sheet with a line ruled under it at last, and a pie crumb pressed into the ink.",
              ["kitchen", "supper", "gift", "ending"],
              """ATTEMPTS, CONCLUDED (P. B.)

26 December. Forfeits in the Great Hall. A. Trencher lost a round. Forfeit, chosen by W. Eddies: sit down and let somebody bring you a plate.

Sat. Got up for a spoon.
Sat. Got up for a pan boiling over two walls away.
Sat. Held the bench with both hands.

A first-year brought him leftover pie. He looked at it for a long time. He said thank you. He ate all of it, sitting down.

Ruling: done. Campaign closed.

Note: he's asked who chose the forfeit. Nobody's told him. Wicker's been eating his supper in the Stacks.""",
              surface="note",
              deniability="It wasn't a trick. It was a forfeit. Forfeits are sacred. I looked it up.",
              cast=["wicker-eddies"]),
    ])


# MARK: Pippa collects riddles with no answers

PIPPA = ladder(
    "pack-the-long-watch-pippa-no-answer", "pippa-pilcrow", "Riddles With No Answer",
    "Collect a riddle with no answer from everybody in the Academy, because those are the ones that last.",
    "Pippa moves other people's full stops for fun, and a riddle with no answer is a sentence nobody can finish.",
    [
        stage("the-jar", "the-roll",
              "Pippa puts a jar on the end of the long table with a sign that says RIDDLES WITH NO ANSWER, PLEASE, NO ANSWERS.",
              "A jam jar on the long table, half full of folded paper slips, a sign leaning on it.",
              ["riddle", "kitchen", "game"],
              """Pippa Pilcrow's a student who moves other people's full stops, so their sentences run on and on and nobody can stop them, she thinks it's the funniest thing in the world, she's usually right.

She puts a jam jar on the end of the long table. Beside it there's a sign, in purple ink.

RIDDLES WITH NO ANSWER, PLEASE, NO ANSWERS, IF IT'S GOT AN ANSWER TAKE IT BACK

By supper there are three slips in it. By breakfast there are eleven. Two of them have answers. Pippa takes those out and puts them, very politely, on the floor.""",
              deniability="I'm not collecting riddles. I'm collecting the bits after the question mark."),
        stage("the-sorting", "the-lights",
              "Pippa sorts the jar on the Kitchens' floor and finds most of the riddles nobody can answer have an answer after all.",
              "Paper slips sorted into two heaps on the flagstones, the smaller heap weighed down with a spoon.",
              ["riddle", "kitchen", "sorting"],
              """The jar's full. Pippa tips it out on the Kitchens' flagstones and sorts it.

Penny Blackletter, who keeps the records, helps. That means she reads each slip out and says the answer.

“What has a neck and no head? A bottle.”

Pippa puts it on the big heap.

“What gets wetter the more it dries? A towel.”

Big heap.

“What's the colour of the inside of a closed box?”

Penny opens her mouth. Shuts it. Opens it again.

Pippa puts that one on the little heap and puts a spoon on it so it can't get away.

By the end the little heap's got four slips in it. Four, out of forty. Pippa looks very pleased.

“Four's plenty,” she says, “four's enough to last a thousand years, if you look after them.”""",
              deniability="Penny answered thirty-six of them. That's not my fault. That's hers.",
              cast=["penny-blackletter"]),
        stage("pippa-letter", "the-lights",
              "Pippa writes to the Reader all in one sentence about why a riddle with no answer is the safest kind on a long night.",
              "A letter with no full stops in it at all, until the very end.",
              ["riddle", "letter", "night"],
              """Reader,

it's Pippa, Pippa Pilcrow, the one who moves full stops, I've taken all of them out of this letter except one so you'll have to read it all at once, sorry, not sorry, anyway I wanted to tell you about the riddles, everybody's playing riddles this month because on the long nights the Wild Hunt rides over the roofs and its Huntsman stops at windows and asks riddles, that's an old story, it's in a saga about a king and a stranger, and the stranger wins with a question only he knows the answer to, and that's cheating, I think, but also it's the cleverest kind, and here's what I think, a riddle with an answer is over the moment somebody gets it, it's like a candle somebody's blown out, but a riddle with no answer keeps going, all night, all year, nobody can win it so nobody can lose, so if anything ever stops at your window and asks you one, ask it one of mine, that's all, that's the whole letter, here's the full stop.

P.

*P.S. Send me one with no answer. Please. No answers.*""",
              surface="letter", deniability="There's one full stop in it. I counted. That's restraint.",
              door=door("pippa-no-answer", "A Riddle With No Answer",
                        "Pippa's jar is nearly empty again. She'd like a riddle with no answer, from you or anybody you ask. "
                        "If somebody answers it, it doesn't count.",
                        "Your riddle with no answer, and who couldn't answer it.", ["riddle", "people", "anywhere"])),
        stage("the-window-slip", "the-twelve-nights",
              "The morning after the longest night Pippa finds one slip in her jar she didn't put there, in a cold grey hand.",
              "A slip of paper at the bottom of the jar, the writing on it in chalk, smudged by a cold thumb.",
              ["riddle", "kitchen", "strange"],
              """There's a slip at the bottom of Pippa's jar that wasn't there last night.

It isn't paper from the Academy. It's thick and grey and cold, as if it's been out on the road. The writing's in chalk. It's the same hand that's been leaving riddles on Ambrose's menu board in the mornings.

It says: *What do you call a road with nobody on it?*

Pippa reads it four times. She doesn't put it on either heap.

“Has it got an answer?” says Penny.

“I don't know,” says Pippa, and for once she stops right there.""",
              deniability="I didn't answer it. I'm keeping it. Those are the rules. My rules.",
              cast=["penny-blackletter"]),
        stage("the-lid", "the-twelve-nights",
              "Pippa puts the lid on her jar on the last night of the year with five riddles with no answer inside, and gives it to the Kitchens to keep.",
              "A jam jar on the Kitchens' dresser with its lid screwed tight and five slips inside.",
              ["riddle", "kitchen", "ending"],
              """Five. That's the count. Four from the Academy and one from the road.

Pippa screws the lid on the jar, very tight, and carries it to Ambrose Trencher, the cook, who's at the range.

“For the dresser,” she says, “for next year, for whoever's up late and needs something to think about, they mustn't answer them, they can only keep them.”

Ambrose puts the jar on the dresser between the salt and the good teapot.

“They'll keep,” he says.

“That's the whole idea,” says Pippa, and puts a full stop on it.""",
              deniability="I gave them away. They're still mine. That's what a riddle is.",
              cast=["ambrose-trencher"]),
    ])

UNDERTAKINGS = [GWENDOLYN, AMBROSE, PIPPA]


# MARK: Winter spells (repeatable Pages through the long nights)

def spell(id, title, detail, reason, body, trigger, symbol):
    trig = {"activeWorldEventIDs": [EVENT_ID]}
    trig.update(trigger)
    return {"id": f"the-long-watch-spell-{id}", "title": title, "headline": title, "detail": detail, "reason": reason,
            "bodyTemplate": body, "score": 57, "cadenceHours": 24, "renderStyleRaw": "loreLetter",
            "symbolName": symbol, "tags": [EVENT_ID, "night", "spell"], "trigger": trig}


SPELLS = [
    spell("dark-at-four", "A Spell for When It's Dark at Four", "The dark's in before tea.",
          "In December the dark comes before anybody's ready for it.",
          """It's {timeOfDay} and the dark's already at the windows. Here's a spell the Academy keeps for that.

Go round and put one light on in every room you'll be in tonight. Not all the lights. One each. Say the room's name when you do it, out loud, like you're telling it you're home: kitchen, hall, bedroom.

The dark can stay outside. It's allowed. But every room you named is spoken for.

The rule: put the last light out yourself, when you go to bed. Not before.

Write in the margin which room you named first.""",
          {"timeBands": ["dusk"]}, "lamp.table"),
    spell("name-a-thing", "Call It by Its Name", "Things that have been somebody a long time like to be called.",
          "On the long nights a house is safest when everything in it's known by name.",
          """There's something in your house that's been there for years and never had a name. The kettle. The armchair. The clock that's fast. The pan with the wobbly handle.

Give it one. Not a joke name, unless it's that kind of thing. A real one, the kind you'd answer to.

Then use it. Once today, out loud. “Morning, Margaret,” to the kettle. It'll feel silly. Do it anyway. Things notice.

The rule: once you've named it, you can't un-name it. It's on your Roll now.

Write in the margin what you called it.""",
          {"timeBands": ["day"], "rarity": 0.5}, "tag"),
    spell("count-the-house", "A Spell for a Night You Can't Sleep", "Some nights are longer than the clock says.",
          "When the night's long, count everybody under the roof.",
          """It's {timeOfDay}, and you're awake, and the house isn't.

So take the Roll. Lie still and count everybody under your roof, one at a time, by name. The people first. Then the animals. Then the things that have become somebody: the stair that creaks, the clock in the hall, the tap that drips.

Say each one in your head and wait a moment, as if it's answering. Here.

The rule: count yourself last. Say your own name and wait for the Here, and then you're allowed to sleep.

Write in the margin who you counted last before you.""",
          {"timeBands": ["night"]}, "moon.stars"),
    spell("frost-reading", "Reading the Frost", "The frost's been drawing in the night.",
          "Frost draws on cold glass when nobody's looking, and it never draws the same thing twice.",
          """There's frost out there this morning. Go and find some on a window, or a car, or a leaf, or the top of a wall.

Look at it close. Closer than you'd look at most things. The frost draws in the night: ferns, feathers, roads, sometimes something that looks like a word. Find one shape and decide what it is.

The rule: don't breathe on it till you've decided. Then breathe on it once, and watch it go, and that's your answer kept.

Write in the margin what the frost drew.""",
          {"timeBands": ["day"], "weatherTags": ["frost", "cold"]}, "snowflake"),
    spell("riddle-at-supper", "A Riddle Before Supper", "The old way to get through a long night is company and noise.",
          "Long nights are survived with games.",
          """Here's an old way to make a long night shorter. Before anybody eats tonight, somebody asks a riddle.

It can be an old one. What has a face and two hands but no arms? It can be one you made up on the way to the table. Nobody's allowed to start till somebody's guessed, or everybody gives up.

If everybody gives up, the asker gets the first potato.

The rule: no looking it up. A riddle you look up is a riddle that's over.

Write in the margin the riddle, and who got it.""",
          {"timeBands": ["dusk", "night"], "rarity": 0.5}, "questionmark.bubble"),
]


# MARK: Pencilings

def pencil(id, text, tags, weight=1.0):
    return {"id": f"the-long-watch.pencil.{id}", "text": text, "tags": [EVENT_ID] + list(tags), "packID": MARGINS_ID,
            "weight": weight, "placementTrigger": {"activeWorldEventIDs": [EVENT_ID], "issueYear": 2026}}


SNIPPETS = [
    pencil("here", "Here.", ["name", "roll"]),
    pencil("keep-it-lit", "Keep the light lit.", ["light", "window", "night"]),
    pencil("both", "Filed under both.", ["record", "sky"]),
    pencil("radiator", "Count the radiator too.", ["roll", "house"]),
    pencil("who-sits-up", "Who sits up\nwith you?", ["night", "watch"]),
    pencil("geese", "Geese.\nProbably.", ["sky", "night"]),
    pencil("west-window", "One more saucer\nat the end of the row.", ["light", "window"]),
    pencil("ways-out", "Know the ways out.", ["night", "door"]),
    pencil("no-answer", "No answers, please.", ["riddle", "game"]),
    pencil("washing", "Bring the washing in.", ["twelve-nights", "house"]),
    pencil("knots", "Keep count.\nSomebody at home is.", ["time", "book"]),
    pencil("eight-past-eight", "Sun's back at 8:08.", ["dawn", "watch"]),
    pencil("ask-it", "Ask it what it needs.", ["house", "somebody"]),
]


def margins_pack():
    pack = {
        "id": MARGINS_ID,
        "displayName": "The Long Watch Margins",
        "version": 1,
        "author": "ReEnchanted",
        "availability": "userImported",
        "archetypes": SPELLS,
        "marginaliaSnippets": SNIPPETS,
        "undertakings": UNDERTAKINGS,
    }
    cabinet = marginalia_cabinet()
    if cabinet:
        pack["marginaliaPack"] = cabinet
    return pack
