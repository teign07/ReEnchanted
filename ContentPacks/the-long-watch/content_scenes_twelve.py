"""22 to 31 December: Frost, Porridge Twice, the Twelve Nights, the Washing, Midnight in the Stable,
Forfeits, Wassail, and the asks Pay a Forfeit and A Deal with a Tree.
Drafts: docs/december-the-long-watch-scenes.md, scenes 9 to 13 and Interludes C and D.

The Watch was night one of the Twelve; the residue is night twelve. Nights two to eleven are ten
small crossings, one an evening, each open until the next one comes. They take a thing every house
has. Taking the Reader's own Neighbours by name needs the app update."""

from content_common import (choice, crossing, crossing_atom, dec, insertion, memory, needs, node, recall,
                            scene, scene_atom)
from content_scenes_roll import LISTEN_UP
from content_scenes_watch import KEEP_WATCH

ENDING_KEYS = ("the-long-watch.watch.riddled", "the-long-watch.watch.named", "the-long-watch.watch.watched")


def by_ending(marker, riddled, named, watched, fallback):
    return recall(marker, "lydia-boggle", list(zip(ENDING_KEYS, (riddled, named, watched))), fallback)


# MARK: 9. Frost — Tuesday 22 December, at dawn

F = "the-long-watch.scene.frost"
PRINTS = "{the-prints}"
YOUR_CARD = "{your-card}"
THORNE = "{thorne-at-dawn}"
MARGIN = "{the-margin}"

FROST = scene(
    F, "Frost",
    [
        node(f"{F}.entry", "Hoofprints",
             f"""It's the morning after the Long Watch. Last night was the longest night of the year, and the whole Academy sat up in the dark with candles in the windows while the Wild Hunt went over the roofs. One rider stopped at the last window in the row, the one with your name on Penny's card, and asked for riddles through the glass.

Now the courtyard's white. The kind of frost that grows, that stands up on every blade of grass like fur on a cat's back.

Penny's out in it first, in her coat over her nightclothes, with a ruler. Penny Blackletter's the student who counts everything. Gwendolyn Mythwright's behind her with a notebook. Gwendolyn files impossible animals the way other people file homework. They're measuring the hoofprints.

There's one set. It comes in under the arch from the Stacks side, very straight, very deep, as if the horse was heavy as a cart. It comes along the whole west wall, under every window, and it stops under the last one.

{PRINTS}""",
             "Read on.", next_node=f"{F}.the-file",
             memories=[memory("gwendolyn-mythwright", "the-long-watch.frost.prints",
                              "Gwendolyn measured the Huntsman's hoofprints in the frost after the Long Watch.",
                              aside="The frost doesn't lie. It doesn't explain itself either.",
                              gossip="{teller} says there were hoofprints in the frost right up to the Great Hall window, and something about the Headmistress at sunrise nobody'll explain.")],
             recalls=[by_ending(PRINTS,
                 """And then it turns, in a tidy half circle, and goes back the way it came.

Gwendolyn measures the turn. “He was in no hurry,” she says. “Look how round that is.”""",
                 """And then it goes on, out through the orchard, and somewhere by the oldest apple tree the hoofprints get lighter.

Gwendolyn kneels down by the last one for a long time. “They're shallower,” she says. “He weighed less going than coming. I'm only saying what the frost says.”""",
                 """And then it stops. There's no turn. There's no going on. It's just there, a deep square of hoofprints under the window, where a horse stood all night without moving, and then nothing.

Penny writes: *Arrived. Waited. Did not leave by any route I can find.*""",
                 "And then it goes away again, over the frost, towards the orchard.")]),
        node(f"{F}.the-file", "The file",
             f"""“Hounds,” says Gwendolyn, to her notebook. “Last night. Same as the sixth, only lower. I've got the file.”

She's brought it out with her. On the sixth of December something went over the Academy very high up, calling, and Gwendolyn filed it twice: as the Hunt's hounds, and as geese. *THE HUNT'S HOUNDS*, the card says. *Filed under both.* There's writing in the space at the bottom now.

{YOUR_CARD}""",
             "Read on.", next_node=f"{F}.thorne",
             insertion=insertion(
                 LISTEN_UP["id"], YOUR_CARD,
                 """It's yours. The thing you heard when you stood out in the dark and listened up. She's copied it in, in her loopy writing, word for word:

“{sentence}”

And next to it, in brackets, *(reader, witness)*.

“Filed under both,” she says. “Whatever it was, it was also something else. Most things are.”""",
                 """It's your name, at the top of the space, and then nothing under it.

“That's yours,” Gwendolyn says. “For whenever you hear something. Files stay open. That's the whole point of a file.”""")),
        node(f"{F}.thorne", "The Headmistress",
             f"""That's when I see the Headmistress.

Headmistress Thorne runs the Academy. She lives at the top of the east tower, and she wasn't in the Great Hall last night. Nobody saw her all night.

{THORNE}

Nobody asks. Penny opens her mouth to, and Gwendolyn puts a hand on her arm, and Penny shuts it again and writes something on a fresh card instead. She doesn't show me what.

I don't know if the Headmistress was keeping the Hunt off us all night, or keeping it company. I don't know a lot of things this morning. I know the sun came up.""",
             "Read on.", next_node=f"{F}.the-margin",
             memories=[memory("penny-blackletter", "the-long-watch.frost.thorne",
                              "Penny saw something of the Headmistress at dawn after the Long Watch, and didn't ask.",
                              aside="I wrote it on a fresh card. I'm not filing it yet.")],
             recalls=[by_ending(THORNE,
                 """She's at her window in the east tower. Her lamp's out. She's standing in the dark of it, looking down at the hoofprints, at the tidy circle where he turned.

When Penny looks up she draws the curtain. Not fast. Just once, all the way across.""",
                 """She comes in. Not out of the Academy. In. From outside. Through the arch from the Stacks side, the same way the hoofprints came, walking very straight down the middle of the courtyard in a long dark coat with her hair pinned up like a small crown.

The hem of her coat's white with frost. Not damp. White. Like she's been standing out in it for hours.

She nods at Penny's ruler as she passes. “Good morning,” she says. “You'll want to note that the candles held.” Then she goes inside.""",
                 """Her window in the east tower's still lit. It's been lit all night, and nobody lit it.

And just as the sun gets over the orchard wall, that exact moment, it goes out. Like somebody was waiting up there for the same thing we were.""",
                 "Her window in the east tower's lit, in broad daylight, and nobody can say for how long.")]),
        node(f"{F}.the-margin", "The margin",
             f"""Professor Boggle's got the Roll open on the courtyard wall, in the cold, with her pencil. Boggle teaches noticing, and the Roll's her green book with every name under the Academy's roof in it.

She's writing in the margin. Everything that sat up on the longest night goes in the margin. That's the custom. She says so. I've never heard of it, so she might have just made it up. That's how customs start.

*Every candle in the west row. The third stair. The slow clock. Ambrose's knees.*

{MARGIN}""",
             "Read on.", next_node=f"{F}.twelve",
             memories=[memory("lydia-boggle", "the-long-watch.frost.margin",
                              "The morning after the Long Watch, Boggle wrote in the margin of the Roll everything that had sat up on the longest night.",
                              aside="Every candle, the third stair, the slow clock, Ambrose's knees. It's a long margin.")],
             insertion=insertion(
                 KEEP_WATCH["id"], MARGIN,
                 """And then she holds out the pencil to you, and you tell her what you told me, what kept watch with you at home, and she writes it in, small, in the margin of the green book:

“{sentence}”

“Two watches,” she says. “Ours and yours. The dark had plenty to look at.”""",
                 """And then, at the bottom, she writes me in, and underlines it.

“It was in your house all night,” she says to you. “Whether you sat up or not. It kept watch for you. That's what the other one's for.”

I didn't know that's what I was doing. I think I was.""")),
        node(f"{F}.twelve", "Twelve nights",
             """“It's not over,” Gwendolyn says, on the way in. She's got frost on her knees. “In some places it's just started. The Twelve Nights. When the Hunt's out. Last night was the first. In Germany they say you mustn't hang your washing out between now and the New Year, or the Hunt gets tangled in it and takes it away.” She looks at the sky. It's pale and clean and empty. “And things talk. At midwinter. That's the other thing they say.”

“Things?” says Penny.

“Animals in the stable, at midnight on Christmas Eve. That's the famous one.” Gwendolyn shrugs. “I've never seen why it'd stop at animals.”

Neither have I.

In the Kitchens there's a new riddle on Ambrose's menu board. It's the same cold chalk as the one that turned up on the sixteenth, the same tall old hand. Under *Porridge*.

*The more of me you make, the more you leave behind.*

Penny looks at it, and looks at the ruler in her hand, and says, “Footprints,” and Ambrose, the cook, says, “Don't you dare rub it off.”

Penny's card on the Kitchen door has a new count under the old one now. *Twelve nights: 1.* Tonight'll be two.""",
             "Keep this leaf.",
             braid="In the morning after the Long Watch there were hoofprints in the frost right up to the last window in the row, and a new riddle in cold chalk on the menu board: the more of me you make, the more you leave behind."),
    ],
    room="location-open-field-gate", cast=["penny-blackletter", "gwendolyn-mythwright", "lydia-boggle"],
    report="The morning after the Long Watch there was one set of hoofprints in the courtyard frost, along the whole west wall to the last window in the row. Gwendolyn Mythwright measured them, and a new riddle had turned up in cold chalk on Ambrose Trencher's menu board.",
    report_after=dec(23), tags=("frost",))


# MARK: Interlude C. Porridge Twice — 22 to 23 December

P = "the-long-watch.scene.porridge-twice"
PORRIDGE = scene(
    P, "Porridge Twice",
    [
        node(f"{P}.entry", "Porridge Twice",
             """The Kitchens are full of people who haven't slept. The whole Academy sat up through the longest night, in the dark, keeping the candles lit in the windows, and now it's morning and nobody's been to bed. It's a particular kind of quiet. Everybody's too tired to talk and too awake to stop.

Ambrose Trencher, the cook, makes porridge. Then he makes it again. Not because anybody's asked for seconds. The first lot went into people. The second lot's for the bit of them that's still up on the west sill.

Dr. Vellum sits at the end of the long table with a notebook. She looks after everybody's insides at the Academy, and she said before the Watch that a night without sleep is a debt. Now she's writing down what it cost.

*Headache (Wicker). Short temper (Pippa). A first-year crying over porridge.*

Then, under that, smaller: *Everybody here.*

Vellum looks at it for a while. Then she closes the notebook and has a second bowl.""",
             "Keep this leaf.",
             braid="After the Long Watch Ambrose made porridge for everybody twice, and Dr. Vellum wrote down what the night had cost, and then wrote down that everybody was here.",
             memories=[
                 memory("ambrose-trencher", "the-long-watch.porridge.twice",
                        "After the Long Watch Ambrose made porridge for everybody, and then made it again.",
                        aside="Twice. The second lot's for the bit of you that's still sitting up."),
                 memory("dr-vellum", "the-long-watch.porridge.cost",
                        "After the Long Watch Dr. Vellum wrote down what the night had cost, and then wrote that everybody was here.",
                        aside="Headache, short temper, one first-year in tears. And everybody here. I wrote that last bit down too."),
             ]),
    ],
    room="location-kitchens", cast=["ambrose-trencher", "dr-vellum"],
    report="After the Long Watch Ambrose Trencher made porridge for the whole Academy twice, and Dr. Vellum wrote down what the sleepless night had cost.",
    report_after=dec(23), tags=("interlude",))


# MARK: 10. The Twelve Nights — nights two to eleven, 22 to 31 December

ORDINAL = {2: "second", 3: "third", 4: "fourth", 5: "fifth", 6: "sixth", 7: "seventh", 8: "eighth",
           9: "ninth", 10: "tenth", 11: "eleventh"}
NUMBER = {2: "Two", 3: "Three", 4: "Four", 5: "Five", 6: "Six", 7: "Seven", 8: "Eight", 9: "Nine",
          10: "Ten", 11: "Eleven"}

# night: (date, yesterday's chalk, who got it, this morning's chalk, the house tonight,
#         the thing, what the Book says about it, kept response, (entity, key, memory, aside))
NIGHTS = {
    2: (22, "What goes over every house and stops at one?",
        "It's been on the board since the sixteenth. Last night it got its answer. “Him,” says Penny Blackletter, who counts everything at the Academy, and nobody argues.",
        "The more of me you make, the more you leave behind.",
        "Everybody's in bed by eight tonight, even Ambrose, the cook. The candles are out except one.",
        "the front step",
        "Your front step. Everybody who came to your house this year stood on it. Ask it who was the best. Then ask it who was the worst.",
        "Kept. The step's said its piece. I don't think anybody's asked it anything in years.",
        ("penny-blackletter", "the-long-watch.chalk.him",
         "Penny answered the first cold-chalk riddle, what goes over every house and stops at one: him.",
         "Him. I didn't write down who. Everybody knew.")),
    3: (23, "The more of me you make, the more you leave behind.",
        "Footprints. Penny Blackletter, who counts everything, got it before breakfast. She had a ruler.",
        "I've got a face and two hands and I've never once clapped.",
        "Gwendolyn Mythwright, who files impossible animals, has taken the washing in off the line. All of it. “Just in case.”",
        "the clock",
        "A clock. It's been counting the long nights the same as Penny. It must have an opinion about them.",
        "Kept. I'll tell Penny. She'll want to compare counts.",
        ("penny-blackletter", "the-long-watch.chalk.footprints",
         "Penny answered the cold-chalk riddle about footprints, with her ruler still in her hand.",
         "Footprints. I had a ruler. It wasn't hard.")),
    4: (24, "I've got a face and two hands and I've never once clapped.",
        "A clock. Penny Blackletter, who counts everything, got it, thinking of the slow one in the Stacks. “Eleven minutes slow. Still counts.”",
        "You can hold me without touching me, and I only show when it's cold.",
        "Gwendolyn Mythwright, who files impossible animals, is going down to the stable at midnight with a lantern, to see if the animals kneel.",
        "the window",
        "A window. It's the night things are meant to talk, and your window's watched every night this month. Breathe on it and ask it what it saw.",
        "Kept. It's seen a lot this month. I'm glad it got to say so.",
        ("penny-blackletter", "the-long-watch.chalk.clock",
         "Penny answered the cold-chalk riddle about a clock, thinking of the slow one in the Stacks.",
         "A clock. Eleven minutes slow. Still counts.")),
    5: (25, "You can hold me without touching me, and I only show when it's cold.",
        "Your breath. Gwendolyn Mythwright, who files impossible animals, got it in the stable at one in the morning, with steam coming out of her.",
        "The longer I stand up, the shorter I get.",
        "The long table's laid end to end tonight for anybody who's here. Ambrose, the cook, has set places for some who aren't.",
        "the kettle",
        "The kettle. It's been trying to say something for years. It only ever gets as far as the whistle. Put it on and wait.",
        "Kept. It got further than the whistle. I knew it would.",
        ("gwendolyn-mythwright", "the-long-watch.chalk.breath",
         "Gwendolyn answered the cold-chalk riddle about breath, in the stable, at one in the morning.",
         "Your breath. I could see mine. That's evidence.")),
    6: (26, "The longer I stand up, the shorter I get.",
        "A candle. Ambrose Trencher, the cook, got it without looking up from the gravy.",
        "I go up and down the whole house all night and I never move.",
        "Wicker Eddies, who argues with everything for fun, is running forfeits in the Great Hall tonight. Nobody's safe.",
        "the stairs",
        "Your stairs, or your front path if you haven't got any. They've carried you up and down for years and nobody ever asked them anything. Sit on the third one.",
        "Kept. Stairs don't get asked much. That one's going in the margin.",
        ("ambrose-trencher", "the-long-watch.chalk.candle",
         "Ambrose answered the cold-chalk riddle about a candle without looking up from the gravy.",
         "A candle. I've burnt enough of them this month to know.")),
    7: (27, "I go up and down the whole house all night and I never move.",
        "The stairs. The first-year who said Here for the third stair at the Roll got it. She's very proud.",
        "The more I dry, the wetter I get.",
        "Professor Boggle, who teaches noticing, is doing the chimneys. She talks to each one before she sweeps it.",
        "the coat on the hook",
        "The coat on the hook. It's been out in every weather you have. It's seen more of the dark this month than you have. Ask it what's out there.",
        "Kept. Now I know what's out there. Or what your coat thinks. That's nearly the same.",
        ("lydia-boggle", "the-long-watch.chalk.chimneys",
         "On the seventh of the Twelve Nights Boggle swept the chimneys and talked to each one first.",
         "You ask a chimney before you put a brush up it. Manners.")),
    8: (28, "The more I dry, the wetter I get.",
        "A towel. Ambrose Trencher, the cook, got it, with one over his shoulder, very pleased.",
        "I'll answer anybody, in any language, and nobody's ever once asked me a question.",
        "He says there'll be a wassail on New Year's Eve, out at the oldest apple tree. He's counting cups.",
        "the oldest book you own",
        "The oldest book you own. I'm asking this one for me. It's older than me, probably. I want to know what it thinks of me. Don't tell me if it's rude.",
        "Kept. I read it. I'm choosing not to mind.",
        ("ambrose-trencher", "the-long-watch.chalk.towel",
         "Ambrose answered the cold-chalk riddle about a towel, with one over his shoulder.",
         "A towel. I was wearing the answer. Very satisfying.")),
    9: (29, "I'll answer anybody, in any language, and nobody's ever once asked me a question.",
        "An echo. Gwendolyn Mythwright, who files impossible animals, shouted it from the roofs, and the roofs shouted it back.",
        "Say my name and I'm gone.",
        "Penny Blackletter, who counts everything, has started a card for next winter already. It just says *Next winter* and a lot of space.",
        "your bed",
        "Your bed. It knows how you sleep. It's never told anybody. Ask it if it'll tell you.",
        "Kept. I won't tell anybody either.",
        ("gwendolyn-mythwright", "the-long-watch.chalk.echo",
         "Gwendolyn answered the cold-chalk riddle about an echo by shouting it from the roofs.",
         "An echo. The roofs agreed with me. Twice.")),
    10: (30, "Say my name and I'm gone.",
         "Silence. Nobody said it. Pippa Pilcrow, who moves other people's full stops, wrote it on the board under the riddle, in very small letters.",
         "I go all the way to the sea and I never move.",
         "Serenity Brown draws maps of a country that isn't real. Tonight she's drawing a road out of it, all the way to the edge of the paper and off it.",
         "the door you use most",
         "The door you use most. It's opened for you more than anybody has. Ask it where you've been.",
         "Kept. It's let you out and let you in more times than anyone. It deserved a word.",
         ("pippa-pilcrow", "the-long-watch.chalk.silence",
          "Pippa answered the cold-chalk riddle about silence by writing it on the board instead of saying it.",
          "I wrote it very small because if I'd said it I'd have ruined it")),
    11: (31, "I go all the way to the sea and I never move.",
         "A road. Serenity Brown got it before anybody else, without looking up from her map of a country that isn't real.",
         "You can keep me after you've given me away.",
         "Tonight's the wassail, out in the orchard. Bring a cup.",
         "the mirror",
         "A mirror. It's the last night of the year. It's seen every one of your faces this year. Ask it which it liked best.",
         "Kept. Last night of the year. I'd have liked them all too.",
         ("serenity-brown", "the-long-watch.chalk.road",
          "Serenity answered the cold-chalk riddle about a road, without looking up from her map.",
          "A road. I've been drawing one for days. Of course I got it.")),
}


def night(n):
    date, yesterday, answered, today, house, thing, line, kept, (who, key, text, aside) = NIGHTS[n]
    opening = f"""It's the {ORDINAL[n]} of the Twelve Nights. They run from the longest night, the twenty-first of December, to New Year's Day. The old stories say the Wild Hunt's out all twelve, and things in a house can talk.

Every morning there's a riddle on the menu board in the Academy's Kitchens, in cold chalk, in a tall old hand nobody knows. Nobody says who writes them. I think it's the rider who stopped at the window on the longest night, writing from the road.

Yesterday's said: *{yesterday}* {answered}

This morning's says: *{today}*

{house}

Tonight it's your house's turn. {line}

Go to it tonight. Sit with it a minute. Let it say something. If it knows the answer to the chalk, it can say that instead."""
    return crossing(
        f"the-long-watch.mission.night-{n:02d}", f"Night {NUMBER[n]}: {thing[0].upper()}{thing[1:]}",
        opening,
        f"Go to {thing} tonight, sit with it a minute, and let it say something.",
        "What did it say?",
        f"On the {ORDINAL[n]} of the Twelve Nights my reader went and sat with {thing} and let it say something.",
        kept,
        memories=[memory(who, key, text, aside=aside)])


TWELVE_NIGHTS = [night(n) for n in range(2, 12)]


# MARK: Interlude D. The Washing — Christmas Day, between the Stable and Forfeits

H = "the-long-watch.scene.the-washing"
WASHING = scene(
    H, "The Washing",
    [
        node(f"{H}.entry", "The Washing",
             """Nobody's hung any washing out since the longest night. Not one sock.

It's the Twelve Nights, from the longest night to New Year's Day, and in Germany the old stories say you mustn't hang washing out in the Twelve Nights, or the Wild Hunt gets tangled in it going over and takes it away.

The line in the Academy's yard is empty. It's been empty for days. In the laundry there are towels over every radiator and shirts on the backs of chairs, and Ambrose Trencher's aprons are hung up along the Kitchen dresser like flags.

“It's folklore,” Gwendolyn says. “It's only folklore.”

Gwendolyn Mythwright's a student who files impossible things. She's the one who took it all in.

Wicker Eddies hangs one sock on the line. Just one. To see. Wicker argues with everything, and this is how he argues with folklore.

In the morning the sock's gone. The peg's still there. Nobody saw anything.

“Fox,” says Ambrose.

“Fox,” says Gwendolyn, and writes it down, and then writes it down again under a different heading.

Wicker doesn't hang out the other sock. He wears it on its own for the rest of the week, on his left foot, and won't explain.""",
             "Keep this leaf.",
             braid="Nobody at the Academy hung out washing in the Twelve Nights, except Wicker, who hung out one sock to see, and it went.",
             memories=[
                 memory("wicker-eddies", "the-long-watch.washing.one-sock",
                        "In the Twelve Nights Wicker hung one sock on the empty washing line to see, and in the morning it was gone.",
                        aside="One sock. Gone. I'm wearing the other one out of respect.",
                        gossip="{teller} says Wicker hung one sock out in the Twelve Nights and the Hunt took it. Or a fox. Gwendolyn's filed it under both."),
                 memory("gwendolyn-mythwright", "the-long-watch.washing.fox",
                        "Gwendolyn took all the Academy's washing in for the Twelve Nights, and filed Wicker's missing sock twice.",
                        aside="Fox. And also not fox. Two headings."),
                 memory("ambrose-trencher", "the-long-watch.washing.aprons",
                        "Ambrose hung his aprons along the Kitchen dresser for the Twelve Nights instead of on the line.",
                        aside="My aprons are on the dresser. They can dry indoors. They're not going anywhere with anybody."),
             ]),
    ],
    room="location-kitchens", cast=["wicker-eddies", "gwendolyn-mythwright", "ambrose-trencher"],
    report="Nobody at the Academy hung out washing in the Twelve Nights. Wicker Eddies hung out one sock to see, and in the morning it had gone.",
    report_after=dec(27), tags=("interlude",))


# MARK: 11. Midnight in the Stable — Thursday 24 December, midnight

M = "the-long-watch.scene.midnight-stable"
STABLE = scene(
    M, "Midnight in the Stable",
    [
        node(f"{M}.entry", "The stable",
             """The stable's warmer than you'd think. It smells of hay and horse and the paraffin in Gwendolyn's lantern, and the cold's outside the door like a dog that hasn't been let in.

There's the Academy's one cart horse, who's called Bramble and is older than most of the teachers. There's the stable cat, who isn't called anything because she won't come when she's called, so what's the point. And there's Gwendolyn Mythwright on an upturned bucket with her notebook, and you, and me. Gwendolyn's a student. She files impossible animals the way other people file homework.

“There's an old belief,” she whispers. “All over Europe. That at midnight on Christmas Eve, the animals in the stable kneel. Or they talk. In some places they talk. A man called Thomas Hardy wrote a poem about it, about wanting to go and see, and not quite believing, and wanting to anyway. That's me. That's exactly me.”

“You don't believe it,” I'd say, if I could.

“I don't believe it,” says Gwendolyn. “I'm going to sit up and watch anyway. A wonder with evidence behind it is a wonder you don't have to be lonely about. So I'm getting the evidence.”

The stable door creaks and Damien Nights comes in and sits down on a hay bale without asking. Damien's a student who watches people more than he watches rooms. He doesn't say anything. He looks at the horse.

The clock on the Kitchens' tower starts striking.""",
             "Read on.", next_node=f"{M}.midnight"),
        node(f"{M}.midnight", "Midnight",
             """On the eleventh stroke Bramble lies down.

Slowly. Front legs first, folding, like an old man getting down onto a garden kneeler. Then the rest of him, with a long sigh, into the straw.

Gwendolyn's pencil stops.

The cat looks at all of us, one at a time, as if she's counting, and walks out under the door.

“He lay down,” Gwendolyn says. “Horses lie down at night. That's what horses do.”

“He knelt,” says Damien.

It's the first thing he's said. He doesn't say anything else. He doesn't need to.

Gwendolyn looks at the horse for a long time, and then at her notebook. Then she writes. I can see it, upside down, by the lantern.

*Midnight, Christmas Eve. Bramble lay down. (G.M.) Bramble knelt. (D.N., witness.) Filed under both.*

“Nobody's lonely,” she says, to the horse, and blows the lantern out.""",
             "Keep this leaf.",
             braid="At midnight on Christmas Eve the cart horse lay down in the straw, or knelt, and Gwendolyn filed it under both.",
             memories=[
                 memory("gwendolyn-mythwright", "the-long-watch.stable.both",
                        "On Christmas Eve Gwendolyn sat up in the stable to see if the animals knelt at midnight.",
                        aside="Lay down. Knelt. Filed under both, with a witness.",
                        gossip="{teller} says Bramble knelt at midnight on Christmas Eve. Or lay down. Depends who you ask. Gwendolyn's filed it under both."),
                 memory("damien-nights", "the-long-watch.stable.knelt",
                        "Damien said the cart horse knelt at midnight on Christmas Eve.",
                        aside="It knelt. I saw it. I don't care what the notebook says."),
             ]),
    ],
    room="location-open-field-gate", cast=["gwendolyn-mythwright", "damien-nights"],
    report="At midnight on Christmas Eve Gwendolyn Mythwright and Damien Nights sat up in the Academy stable to see if the animals knelt. Bramble the cart horse lay down on the eleventh stroke.",
    report_after=dec(25), tags=("midnight-stable",))


# MARK: 12. Forfeits — Saturday 26 December

O = "the-long-watch.scene.forfeits"
FORFEITS = scene(
    O, "Forfeits",
    [
        node(f"{O}.entry", "Forfeits",
             """Nobody can move. Everybody ate too much yesterday and nobody's slept properly since the longest night, and the Great Hall's full of people lying on benches in paper crowns making small noises.

Wicker Eddies stands on a table and bangs a spoon on a saucepan lid. Wicker's a student who argues with everything, for fun.

“Forfeits,” he says.

Everybody groans. Everybody sits up.

It's an old game, older than the Academy. You play something, blind man's buff, the minister's cat, anything, and whoever loses pays a forfeit, and the forfeit's whatever the winner says. Back before there was anything else to do in winter, people played it for whole evenings. I've got rules for it in three different books and they all disagree.

Wicker's rules are simple. He's running it. He's terribly fair. That's the only way forfeits work.""",
             "Read on.", next_node=f"{O}.the-forfeits"),
        node(f"{O}.the-forfeits", "The forfeits",
             """Professor Mook keeps a dictionary on a chain, and he doesn't like words changing what they mean. He loses at the minister's cat and has to say a word he disapproves of, in its new meaning, in a sentence. He stands up. He straightens his waistcoat.

“That pudding,” he says, “was, I am told, *literally* the best I have ever eaten.” He sits down. “It was not. It was figuratively the best.”

The Hall cheers like he's won something.

Pippa Pilcrow never uses a full stop if she can help it. She talks in long sentences that don't stop. Her forfeit is to talk for an hour using only full stops. No commas. No question marks. She nearly dies of it.

“Pass. The. Salt.”

“Ask nicely,” says Wicker.

Pippa looks at him with her whole soul. “Please. Pass. The. Salt.”

Ambrose Trencher's the cook. He's cooked every meal in the Academy for thirty years and nobody's ever cooked one for him. His forfeit is to sit down and let somebody else bring him a plate.

He can't do it. He sits down. He gets up again to fetch a spoon. Wicker points at the chair. He sits down. He gets up because he's seen a pan boiling over through two walls. He sits down a third time and holds onto the bench with both hands, and a first-year brings him a plate of leftover pie, and he looks at it like it's a letter from somebody he lost a long time ago.

“Thank you,” he says, very hoarse.

Wicker never pays his own. Every time he loses, he says, “Saving it,” and writes it in a ledger. By the end of the night he's got nine forfeits saved up. Nobody can work out what he's planning.""",
             "Keep this leaf.",
             braid="After Christmas the Great Hall played forfeits, and Ambrose had to sit down and let somebody bring him a plate, and it took him three goes.",
             memories=[
                 memory("wicker-eddies", "the-long-watch.forfeits.fair",
                        "Wicker ran the forfeits in the Great Hall after Christmas and saved up nine of his own.",
                        aside="Terribly fair. That's the only way forfeits work. Nine saved. Watch this space."),
                 memory("ambrose-trencher", "the-long-watch.forfeits.plate",
                        "Ambrose's forfeit was to sit down and be brought a plate.",
                        aside="Sat down. Got up. Sat down. Somebody else brought the plate. I'll never recover.",
                        gossip="{teller} says Trencher had to sit down and be brought a plate and it took him three goes."),
                 memory("pippa-pilcrow", "the-long-watch.forfeits.full-stops",
                        "Pippa had to talk for an hour in nothing but full stops.",
                        aside="I'm never using a full stop again not ever not even one not even at the end"),
             ]),
    ],
    room="location-great-hall", cast=["wicker-eddies", "ambrose-trencher", "pippa-pilcrow"],
    report="After Christmas the Great Hall played forfeits, run by Wicker Eddies. Ambrose Trencher's forfeit was to sit down and be brought a plate. It took him three goes.",
    report_after=dec(27), tags=("forfeits",))


# MARK: Crossing: Pay a Forfeit — 26 to 31 December, read out at the wassail

PAY_A_FORFEIT = crossing(
    "the-long-watch.mission.pay-a-forfeit", "Pay a Forfeit",
    """The Academy's playing forfeits this week. It's an old winter game: whoever loses has to do whatever the winner says. Wicker Eddies is running it, and he keeps a ledger of who owes what.

Wicker's ledger has a column with your name at the top.

Here's the forfeit. Let somebody you live with, or somebody you love, pick one small daft thing for you to do. Not cruel. Daft. Sing to the soup. Talk in full stops. Wear one sock. Then do it, all the way, without arguing. That's the rule. The forfeit's whatever the winner says.

Then tell me what you had to do. Wicker will want it for the ledger.""",
    "Let somebody pick one small daft thing for you to do, and do it.",
    "What did you have to do?",
    "My reader paid a forfeit: they let somebody pick one small daft thing for them to do, and did it.",
    "Paid in full. Wicker's put a line through it in the ledger, and drawn a little crown next to it. He doesn't do that for everybody.",
    memories=[memory("wicker-eddies", "the-long-watch.forfeits.reader-paid",
                     "The reader paid a forfeit of their own.",
                     aside="Paid in full. Little crown. You earned the crown.")])


# MARK: 13. Wassail — Thursday 31 December, New Year's Eve, after dark

X = "the-long-watch.scene.wassail"
LEDGER = "{the-ledger}"
LAST_PASS = "{the-last-pass}"

WASSAIL = scene(
    X, "Wassail",
    [
        node(f"{X}.entry", "The oldest tree",
             """There's an old apple tree at the bottom of the Academy orchard that nobody planted. It's bent nearly double, like it's looking for something it dropped, and it's got mistletoe up in its branches in round green balls like it's wearing its own decorations.

Tonight the whole Academy's standing round it in the dark with lanterns and cups. It's New Year's Eve, the last of the long December nights.

Ambrose Trencher, the cook, has a great wooden bowl of hot spiced apple, steaming, with slices of toast floating on top. He's very serious about the toast.

“Wassail,” he says. It's an old word. It means *be well*. “In the cider counties they do it on Twelfth Night. We do it tonight, because it's the last night of the year and the trees should know where they stand.”

Min-seo Kim goes up to the tree first. She's a student who asks plants before she moves them. She asks its permission before she touches it. Then she takes a piece of toast out of the bowl and puts it up in the fork of the branches.

“For the robins,” she says. “That's the tree's share.”

Then Ambrose pours a cup of the hot apple onto the roots, slowly, all the way round.""",
             "Read on.", next_node=f"{X}.the-ledger",
             memories=[memory("min-seo-kim", "the-long-watch.wassail.robins",
                              "Min-seo put the toast up in the old apple tree's branches for the robins at the wassail.",
                              aside="The tree's share. You always leave the tree's share.")]),
        node(f"{X}.the-ledger", "Debts",
             f"""“Before the noise,” says Wicker Eddies. “Debts.”

Wicker's been running forfeits all week: lose a game, do whatever the winner says. He's got his ledger. He reads it out by lantern light, everybody's forfeits, paid and unpaid. Professor Mook's *literally*. Pippa's full stops. Ambrose's plate. Then your name.

{LEDGER}

Then he reads his own nine, all at once, and pays them all at once. That was the plan all along. He sings to the tree. He talks in full stops. He wears a saucepan. He does a handstand against the orchard wall and holds it for a count of ten while Pippa counts very slowly. It takes a while. It's the best thing I've ever seen.""",
             "Read on.", next_node=f"{X}.the-noise",
             memories=[memory("wicker-eddies", "the-long-watch.wassail.nine",
                              "Wicker paid all nine of his saved forfeits at once at the wassail.",
                              aside="Nine at once. That was the plan. It was always the plan.",
                              gossip="{teller} says the whole Academy banged saucepans at an apple tree on New Year's Eve. Wicker brought lids. Wicker also did a handstand.")],
             insertion=insertion(
                 PAY_A_FORFEIT["id"], LEDGER,
                 """He reads out what you had to do. Your forfeit, from your own house, in front of the whole orchard:

“{sentence}”

“Paid in full,” says Wicker, and the whole orchard cheers, and somebody bangs a saucepan too early and gets told off.""",
                 """“Owed,” Wicker reads. “One forfeit. Any time. No interest.”

He closes the ledger.

“Forfeits keep,” he says. “That's the beauty of them.”""")),
        node(f"{X}.the-noise", "The noise",
             f"""And then everybody makes as much noise as they can.

Pots and pans. Wicker's got two saucepan lids and no shame. Somebody's got a whistle. Professor Boggle, who teaches noticing, bangs every key she's got together. The noise goes up into the dark, over the orchard wall, out to wherever the Wild Hunt is tonight. The old stories say that's the point: you make a racket to send off whatever's in the dark, so the tree can sleep safe till spring.

And far off, very high, the Hunt goes over. For the last time this winter. You can hear the hounds, a long way away, going north.

{LAST_PASS}""",
             "Read on.", next_node=f"{X}.the-deal",
             memories=[memory("lydia-boggle", "the-long-watch.wassail.keys",
                              "At the wassail Boggle banged her keys together to send off whatever was in the dark.",
                              aside="Every key I've got, all at once. Even the three that don't fit anything. They finally had a job.")],
             recalls=[by_ending(LAST_PASS,
                 """And under the hounds, faint, a long way off, there's a laugh. Like ice cracking on a pond.

Boggle stops banging her keys. Then she starts again, louder.""",
                 """And the hounds are calling a name. For once they're calling a name, long and thin, over and over, like somebody's been taught it and won't stop saying it. I can't make out what it is. You can. I know you can. I'm not going to ask.

Under the tree, in the frost, there's the last of the rider's hoofprints, the shallow one. Min-seo's put a ring of stones round it. Nobody asked her to.""",
                 """And out on the road beyond the orchard, very far off, there's one small light. Like a lantern somebody's holding up. It doesn't move. It's there for as long as the noise goes on, and when the noise stops, it goes out. Like an answer to a window.""",
                 "And then it's gone, north, away, and the orchard's just an orchard again.")]),
        node(f"{X}.the-deal", "The deal",
             """When it's quiet again Ambrose stands in front of the tree with the empty bowl.

“Here's how it goes,” he says, to you, because you're nearest. “It's a deal. We look after you. We keep the frost off your roots and the goats off your bark. You give us apples. Everybody says their bit of it out loud, so the tree's heard it.”

He says his bit. It's about pies. It's quite long.

Then he says, “And here's the answer to this morning's, while I'm at it.” He means the riddle on his menu board, in cold chalk. *You can keep me after you've given me away.* “Your word. A promise. That's what this is. That's all a wassail ever was.”

Then everybody looks at you.""",
             "What do you promise the tree?",
             [choice("promise", "Make your promise.",
                     """You say your bit, out loud, so the tree's heard it.

The tree doesn't say anything. Trees don't, at the time. They say it in September.""",
                     "On the last night of the year the Academy wassailed the oldest apple tree, and my reader made it a promise out loud, so it heard.",
                     ["wassail-promised"],
                     memories=[memory("ambrose-trencher", "the-long-watch.wassail.pies",
                                      "On the last night of the year Ambrose wassailed the oldest apple tree with the reader, and promised it pies.",
                                      aside="It was a reasonable promise. The tree knows what it's getting.")])]),
    ],
    room="location-walled-garden",
    cast=["ambrose-trencher", "min-seo-kim", "wicker-eddies", "lydia-boggle"],
    report="On New Year's Eve the Academy wassailed the oldest apple tree in the orchard: toast in the branches, hot apple on the roots, and a racket to send off whatever was in the dark. Far off, the Wild Hunt went over for the last time that winter.",
    report_after=dec(31), prompt="Read on, then choose.", tags=("wassail",))


# MARK: Crossing: A Deal with a Tree — 28 to 31 December

# The standing deal (called in at a week, a month, the blossom and a year) waits for the app
# update; until then the Book doesn't promise to come back for it.
DEAL_WITH_A_TREE = crossing(
    "the-long-watch.mission.deal-with-a-tree", "A Deal with a Tree",
    """Ambrose Trencher, the Academy's cook, says there'll be a wassail on New Year's Eve. The whole Academy, and the oldest tree in the orchard, and lots of noise. Wassail's an old word. It means *be well*.

You can do one too. Before the year's out, go to a tree. A real one. Your own if you've got one. The one in the park you always pass. The one you can see from a window.

Toast it with whatever's in your cup. Tea's fine. Water's fine. Say a promise to it out loud, what you'll do for it, and ask for something back. That's a wassail. It's a deal, and it's a very old one. We look after you. You give us something.

Then tell me the deal.""",
    "Before the year's out, go to a tree. Toast it. Make it a promise out loud, and ask for something back.",
    "The deal.",
    "Before the year was out my reader went to a tree, toasted it, and made it a deal out loud.",
    "That's a deal. I've written it down where I keep the others. The tree will keep its end, in its way.",
    memories=[memory("ambrose-trencher", "the-long-watch.wassail.reader-deal",
                     "The reader wassailed a tree of their own and made it a deal.",
                     aside="Your own tree. Good. Keep your end. They always keep theirs.")])


SCENES_TWELVE = ([FROST, PORRIDGE] + TWELVE_NIGHTS
                 + [WASHING, STABLE, FORFEITS, PAY_A_FORFEIT, WASSAIL, DEAL_WITH_A_TREE])

ATOMS_TWELVE = (
    [scene_atom(FROST, "the-twelve-nights", dec(22), dec(23), priority="milestone"),
     scene_atom(PORRIDGE, "the-twelve-nights", dec(22), dec(23), priority="featured", deps=(needs(F),))]
    # Each night's leaf comes at dusk and stays till the next one; the last stays to the year's end.
    + [crossing_atom(TWELVE_NIGHTS[n - 2], "the-twelve-nights", dec(NIGHTS[n][0]), dec(NIGHTS[n][0]),
                     dec(min(NIGHTS[n][0] + 1, 31)))
       for n in range(2, 12)]
    + [scene_atom(WASHING, "the-twelve-nights", dec(25), dec(25), priority="featured", deps=(needs(F),)),
       # Midnight's on the 25th by the clock: a Reader who opens it on Christmas Eve can finish.
       scene_atom(STABLE, "the-twelve-nights", dec(24), dec(24), priority="milestone", finish_by=dec(25)),
       scene_atom(FORFEITS, "the-twelve-nights", dec(26), dec(27)),
       crossing_atom(PAY_A_FORFEIT, "the-twelve-nights", dec(26), dec(31), dec(31)),
       scene_atom(WASSAIL, "the-twelve-nights", dec(31), dec(31), priority="milestone"),
       crossing_atom(DEAL_WITH_A_TREE, "the-twelve-nights", dec(28), dec(31), dec(31))]
)
