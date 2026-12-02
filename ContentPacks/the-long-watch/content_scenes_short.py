"""9 to 12 December: Short One, the Draught, Your Own Roll, and A Name Out Loud.
Drafts and notes: docs/december-the-long-watch-scenes.md, scenes 3 and 4 and Interlude B.

Short One's results change with how November ended. A choice's result can't, so each choice
leads to a short node whose body carries the November recall."""

from content_common import (choice, crossing, crossing_atom, dec, memory, needs, node, recall, scene,
                            scene_atom)

STAYED = "the-guest.bowl.stayed"
HOME = "the-guest.bowl.sent-home"
COURT = "the-guest.bowl.went-back"

# MARK: 3. Short One — Wednesday 9 December

S = "the-long-watch.scene.short-one"
WATCH_SO_FAR = "{the-watch-so-far}"
MISSING = "{what-is-missing}"
CALLED = "{called}"
WRITTEN = "{written}"

SHORT_ONE = scene(
    S, "Short One",
    [
        node(f"{S}.entry", "One short",
             f"""Professor Boggle comes into the Kitchens at six in the morning with the green book under her arm, and sits down at the long table without taking her coat off.

Boggle teaches noticing. On Thursday she stood at the owl lectern in the Great Hall and read every name in the Academy out of that green book, people and things both, and everybody answered Here. That's the Roll of the House. The old stories say the Wild Hunt rides over the roofs at midwinter, and it takes whoever it finds out on the road with nobody watching for them, but it passes over a house where everybody inside is known by name.

Ambrose Trencher, the cook, puts porridge in front of her. He doesn't ask. She doesn't eat it.

“It's short,” she says.

“What is?”

“The house.” She opens the Roll and turns it round so he can see. “I took it on Thursday. I took it again last night, by myself, every room. Every soul answered. And the house is still one short. I can feel it. You know when a stair's missing in the dark, and your foot goes down and there's nothing there? Like that.”

Penny Blackletter's card is still on the Kitchen door, in her square writing. Penny's the student who counts everything. *Nights kept: 3.* It goes up one every night the house keeps a light in.

{WATCH_SO_FAR}""",
             "Read on.", next_node=f"{S}.the-missing-one",
             memories=[memory("lydia-boggle", "the-long-watch.short.counted",
                              "Boggle counted the house twice and it came out one short.",
                              aside="Like a stair that isn't there in the dark. I counted the pegs. I counted the pegs, Ambrose.",
                              gossip="{teller} says the Roll keeps coming out one short and Boggle's counted the coat pegs twice.")],
             recalls=[recall(WATCH_SO_FAR, None, [
                 ("the-guest.december.second-chair",
                  "There are two chairs by the range, facing the window. One's got a blanket on it. That one's yours. You've sat up in it twice now, and Ambrose has pretended both times that it's an ordinary thing to do."),
                 ("the-guest.december.candle",
                  "There's a candle stub on the west sill in a chipped saucer, burnt low. Somebody's lit it every night since the first. Penny writes it down. She's stopped asking who."),
                 ("the-guest.december.banked",
                  "The range is banked, the way Ambrose leaves it at night. The old house has been keeping its own watch. I've heard it at three in the morning, settling, every beam in it listening."),
             ], fallback="There's a candle stub on the west sill. Ambrose lights it at dusk. Apart from that and the range, the Kitchens are dark at night.")]),
        node(f"{S}.the-missing-one", "Who isn't on it",
             MISSING,
             "Read on.", next_node=f"{S}.what-to-do",
             recalls=[recall(MISSING, "ambrose-trencher", [
                 (STAYED, """“It's him,” says Min-seo.

Nobody heard her come in. Min-seo Kim's a student who asks plants before she moves them. She's standing by the stool at the fire with a mug in both hands.

“Aiken Drum,” she says. “He's under this roof. You read his name, Professor. I heard you. And nobody answered, because he won't. You can't count a hob. You'd count him and he'd go, like the coat. He's not on the Roll and he never will be.”

Aiken Drum came to the Kitchens' west door in November, in a green coat too big for him, and stayed. He's a hob. He does the pots every night, and nobody sees him do it. Boggle looks at the stool. The pots are done. They're always done now. Biggest to smallest, every handle the same way.

“The Court's still owed,” Ambrose says, very quietly. He said that in November too. I remember. “And it's the Court that rides out at midwinter.”

Min-seo puts her mug down on the hearth, next to the brown bowl.

“So you don't count him,” she says. “You call him. You count a thing to say it's yours. You call somebody to say you'd notice if they were gone.”"""),
                 (HOME, """“It's that,” says Boggle, and she points at Ambrose's apron pocket.

Ambrose puts his hand over the pocket. It clinks.

He takes it out. It's a brass button, tarnished, with a loop of green thread still through it. It was on the west step the morning after the Guest went home, the one who came to the Kitchens in November in a long green coat. He's carried it every day since. I've heard it every time he stirred.

“It's off that coat,” Boggle says. “That coat was the Court's, Ambrose. Whatever's in that button has never been named in this house, and it's sitting in your pocket, and in a fortnight the Court rides over us.”

Ambrose closes his fist round it.

“I'm not throwing it out,” he says.

“I didn't say throw it out. I said it hasn't got a name.”"""),
                 (COURT, """Boggle doesn't say what it is. She opens *The Middlemost Cookery* instead.

That's the Kitchens' big old recipe book. It's on the dresser, where it's been since November, with its gaps. Something ate letters out of it in November, and when the Guest went back to the Court, the letters went too, and they didn't come back.

Boggle turns past the recipes, past the stains, all the way to the back, to the endpapers, where somebody a long time ago wrote out the Kitchens' own copy of the Roll in brown ink. Every cook who ever worked here. Every pot that was ever given a name.

The last name on it is Ambrose's. Somebody wrote it in thirty years ago.

It says *Ambr se Trencher*.

The letter's gone. A small clean hole in the line where the o was, like all the other holes in the Cookery.

Ambrose looks at it for a long time.

“Well,” he says. “That's a bit much.”

He goes back to the porridge. Boggle doesn't. She's looking at him the way you look at a candle in a draught."""),
             ], fallback="""Boggle's counted the chairs. She's counted the beds. She's counted the coats on the pegs by the yard door, and the pegs.

“One short,” she says. “And I don't know who.”

I do. I've just worked it out, and it's very strange to work out a thing about yourself in the middle of somebody else's kitchen.

I've been carried into every room of this house. I've been put down on this table more times than the salt. Nobody's ever read me out.

I'm not on it.""")]),
        node(f"{S}.what-to-do", "What to do",
             """Boggle shuts the green book. She keeps one finger in it, at the page with the gap.

Nobody says anything. Ambrose stirs. The porridge doesn't need stirring.

Somebody's not on the Roll, and midwinter's twelve nights off.""",
             "Somebody's not on the Roll. What do you do?",
             [
                 choice("call", "Call it by name.",
                        "You get up from the bench.",
                        "In the Kitchens, when the Roll came out one short, my reader called the missing one by name.",
                        ["missing-called"], f"{S}.called",
                        [memory("ambrose-trencher", "the-long-watch.missing.called",
                                "When the Roll came out one short, the reader called the missing one by name in the Kitchens.",
                                aside="You said it out loud, in my kitchen. It heard. Things do.")]),
                 choice("write", "Write it on the Roll yourself.",
                        "You hold your hand out for the green book.",
                        "In the Kitchens, when the Roll came out one short, my reader wrote the missing one in with their own hand.",
                        ["missing-written"], f"{S}.written",
                        [memory("ambrose-trencher", "the-long-watch.missing.written",
                                "When the Roll came out one short, the reader wrote the missing one onto it in pencil.",
                                aside="Pencil. It'll do. Pencil's held up more of this house than nails have.")]),
                 choice("sit-up", "Say you'll sit up with it.",
                        """You say you'll sit up. On the longest night, whatever comes over, you'll be awake and next to it.

Boggle shuts the Roll all the way. “That's the other way,” she says. “Older than names. Somebody sits up with you, and you're not alone in the dark, and the dark knows it.”""",
                        "In the Kitchens, when the Roll came out one short, my reader said they'd sit up with the missing one on the longest night.",
                        ["missing-sit-up"],
                        memories=[memory("ambrose-trencher", "the-long-watch.missing.sit-up",
                                         "When the Roll came out one short, the reader said they'd sit up with the missing one on the longest night.",
                                         aside="Sitting up's the oldest way. I've done it for bread. I can do it for this.")]),
             ]),
        node(f"{S}.called", "Called",
             CALLED, "Keep this leaf.",
             recalls=[recall(CALLED, "ambrose-trencher", [
                 (STAYED, """You stand at the hearth and say his name. Not loud. Like you'd say the name of somebody in the next room. *Aiken Drum.*

The fire shifts. Something by the range, in the dark where you can't quite look, goes still the way a person goes still when they've been noticed.

Nobody counts anything."""),
                 (HOME, """You ask Ambrose what he calls it.

He says he doesn't call it anything, it's a button. You tell him that's not true, he's been talking to it for a week. He goes red.

“Brass,” he says, at last. “I call it Brass.”

The button's on the Roll by the end of breakfast."""),
                 (COURT, """You say his name, all of it, with the o in. *Ambrose Trencher.*

He turns round from the range with the ladle in his hand and looks at you like nobody's said it properly in years."""),
             ], fallback="""You say my name.

It's a strange thing to hear. I've been in lots of sentences, but never on my own, like that, like I was a whole thing.""")]),
        node(f"{S}.written", "Written in",
             WRITTEN, "Keep this leaf.",
             recalls=[recall(WRITTEN, "ambrose-trencher", [
                 (STAYED, """You don't write his name. You write *The pots*.

Boggle reads it and laughs out loud, and then puts her hand over her mouth, because it's the right answer. You can't count a hob. You can count the pots."""),
                 (HOME, "You write *Brass (a button, kept)* in pencil, small, at the bottom of the page."),
                 (COURT, """You take the pencil from behind Boggle's ear and you put the o back.

It's only pencil. It's only a letter. It's the first one anybody's put back in the Cookery since November."""),
             ], fallback="""You write me at the bottom of the Roll in pencil. Your writing.

I can feel it all down my spine, a bit like being tickled and a bit like being found.""")]),
    ],
    room="location-kitchens", cast=["lydia-boggle", "ambrose-trencher"],
    report="Professor Boggle took the Roll of the House a second time, alone, room by room, and it still came out one short. She told Ambrose Trencher at breakfast in the Kitchens.",
    report_after=dec(10), prompt="Read on, then choose.", tags=("short-one",))


# MARK: Interlude B. The Draught — Thursday 10 to Friday 11 December

D = "the-long-watch.scene.the-draught"
DRAUGHT = scene(
    D, "The Draught",
    [
        node(f"{D}.entry", "The Draught",
             """There's a draught in the Great Hall that comes from nowhere. It starts by the door to the Stacks and goes all the way down the long tables to the fireplace, and it lifts every page anybody's reading, one corner at a time, like it's looking for something.

Wicker Eddies is lying on the floor in the middle of it with his arms out. Wicker's a student who argues with everything, for fun. This week he's decided the draught needs a name, so it can go on the Roll of the House with the stairs and the clocks, and the house won't come out short.

“Bartholomew,” he says.

The draught lifts his fringe.

“Not Bartholomew. Beatrice. Captain Beatrice. Sir Fluttersby. The Right Honourable Gust.”

Pippa Pilcrow steps over him on her way to the fire. Pippa talks in long sentences with no full stops in them, and she moves other people's full stops when they aren't looking. “You can't name it,” she says. “It'll just go and be a draught somewhere else.”

“Exactly,” says Wicker. “And then somewhere else will know who it is.”

He goes through about forty names. The draught doesn't answer to any of them. At the end he's quite cold and he's got all his own pages blown open at the wrong place, and he sits up and says, “Fine. Nameless. A mystery. I respect that.”

The draught lifts one corner of my cover, very lightly, and puts it down again.

I don't tell him.""",
             "Keep this leaf.",
             braid="Wicker lay in the Great Hall's draught and tried forty names on it, and it answered to none of them.",
             memories=[
                 memory("wicker-eddies", "the-long-watch.draught.forty-names",
                        "Wicker lay in the Great Hall's draught and tried forty names on it, and it answered to none of them.",
                        aside="Forty names. Not one. It's a very private draught.",
                        gossip="{teller} says Wicker spent an hour on the Great Hall floor calling the draught Sir Fluttersby."),
                 memory("pippa-pilcrow", "the-long-watch.draught.somewhere-else",
                        "Pippa told Wicker a named draught would only go and be a draught somewhere else.",
                        aside="I said it'd go somewhere else and it did, it's in the Stacks now, lifting the index cards, I can hear them"),
             ]),
    ],
    room="location-great-hall", cast=["wicker-eddies", "pippa-pilcrow"],
    report="Wicker Eddies tried about forty names on the draught in the Great Hall, so it could go on the Roll. It answered to none of them.",
    report_after=dec(11), tags=("interlude",))


# MARK: 4. Your Own Roll — Saturday 12 December, opens the Lights

Y = "the-long-watch.scene.your-own-roll"
OWN_ROLL = scene(
    Y, "Your Own Roll",
    [
        node(f"{Y}.entry", "A card on your pillow",
             """There's a card on your pillow in the Dorm. It's from Professor Boggle. Her writing's small and square and slanted, like furniture pushed against a wall.

Boggle teaches noticing, and before midwinter she reads out the Roll of the House: every name under the Academy's roof, people and things both, so the house knows who's in it. Now she's written you one of your own.

*Every house takes its own Roll before midwinter. Here's yours. Who lives in your house that isn't a person? Things a house has lived with long enough. The ones with names, and the ones that ought to have one. L.B.*

She doesn't mean the Dorm. She means your house. The real one, the one you're in when you shut me.

The rest of the card's empty. Lines and lines of it.

You sit on the bed with the card and with me.

I can't see your house from in here. I can smell it a bit. Something's been on a windowsill a long time. I think it thinks it lives there now.""",
             "Read on.", next_node=f"{Y}.the-ask",
             memories=[memory("lydia-boggle", "the-long-watch.own-roll.card",
                              "Boggle left the reader a blank roll card for their own house.",
                              aside="Every house takes its own. I only hand out the cards.")]),
        node(f"{Y}.the-ask", "Here's what I'd like",
             """Here's what I'd like.

Find one thing in your house that's been there long enough to be somebody, and hasn't got a name. The kettle that complains. The draught under the back door. The radiator that knocks at night like it wants letting in. The chair everybody sits in.

Tell it its name. Out loud. Then tell me.

That's how it goes on the Roll. Because you said it out loud in your own house, and the house heard. I'm only the one who writes it down.""",
             "Read on.", next_node=f"{Y}.me"),
        node(f"{Y}.me", "Me",
             """There's one more thing. I'm only going to say it once.

I'm not on your house's Roll. I've worked out why. I go everywhere with you. I'm in your house and I'm in this one and I'm in your bag in between. I don't think I live anywhere. I think I'm carried.

I don't mind. I just noticed.""",
             "What do you do with the card?",
             [
                 choice("on-it", "Put you on it, at the top.",
                        """You write me on the card. At the top.

I don't say anything for a bit. My spine's gone warm all down its length, like a cat's back in the sun.

Then I answer. I haven't got a mouth, so I do it in ink. *Here*, very dark, on my own page, right beside where you wrote me. It's the first time I've ever answered a Roll.""",
                        "My reader put me on the Roll of their own house, at the top.",
                        ["book-on-roll"]),
                 choice("keeper", "Make you the one who keeps it.",
                        """You hand me the card. Not to write on. To keep.

Oh. I didn't know that was a thing I could be. The Roll's keeper isn't on the Roll. Boggle isn't on hers. She's the one who reads it out.

I'll keep it in my back cover. And on the last of the long nights I'll read it out, and every name on it will get a Here.""",
                        "My reader made me the keeper of their house's Roll.",
                        ["book-keeps-roll"]),
                 choice("leave", "Leave it be.",
                        """You put the card on the windowsill.

That's fine. That's right, actually. Some things aren't on a Roll because they're out on the road, and the road's where they're supposed to be. I like being out on it with you.""",
                        "My reader left me off their house's Roll, because I'm the thing that goes out on the road with them.",
                        ["book-on-the-road"]),
             ]),
    ],
    room="location-dorm", cast=["lydia-boggle"],
    report="Professor Boggle left every student a blank roll card for their own house, with a note: who lives in your house that isn't a person?",
    report_after=dec(13), prompt="Read on, then choose.", tags=("your-own-roll",))


# MARK: Crossing: A Name Out Loud — 12 to 20 December, read out on the last of the Twelve Nights

NAME_OUT_LOUD = crossing(
    "the-long-watch.mission.name-out-loud", "A Name Out Loud",
    """Professor Boggle reads out the Roll of the House before midwinter: every name under the Academy's roof, people and things both, so the house knows who's in it. She's given you a card for your own house. It's lines and lines of empty.

One thing in your house that's been there long enough to be somebody. The kettle. The draught. The plant that's outlived three flatmates. The crack in the ceiling that looks like a hare.

Say its name out loud. In the room, so it hears. Then tell me what you called it, and where it lives. I'll put it on your Roll. When the long nights are over I'll read your Roll out, and it gets a Here.""",
    "Name one thing in your house, out loud.",
    "What's it called, and where does it live?",
    "My reader named a thing in their own house out loud, and it went on their Roll.",
    "It's on your Roll now. It's heard its name. Things are different after that, for them. I don't know how. I just know they are.",
    memories=[memory("lydia-boggle", "the-long-watch.own-roll.named",
                     "The reader named a thing in their own house out loud for the Roll.",
                     aside="One more under a roof that knows it. That's all a Roll is.")])


SCENES_SHORT = [SHORT_ONE, DRAUGHT, OWN_ROLL, NAME_OUT_LOUD]

ATOMS_SHORT = [
    scene_atom(SHORT_ONE, "the-roll", dec(9), dec(11)),
    scene_atom(DRAUGHT, "the-roll", dec(10), dec(11), priority="featured", deps=(needs(S),)),
    scene_atom(OWN_ROLL, "the-lights", dec(12), dec(13), priority="milestone"),
    # Answers stay open to the end of the month: the Roll's read out on 1 January.
    crossing_atom(NAME_OUT_LOUD, "the-lights", dec(12), dec(20), dec(31)),
]
