"""The first week: the Roll of the House, the Third Stair, Gabriel Hounds, and the first real-world
ask, Listen Up. Drafts and notes: docs/december-the-long-watch-scenes.md, scenes 1 and 2 and
Interlude A. This file is what ships."""

from content_common import (choice, crossing, crossing_atom, dec, memory, needs, node, recall, scene,
                            scene_atom)

NOVEMBER_NAME = "{your-name-in-november}"

# MARK: 1. The Roll of the House — Thursday 3 December

R = "the-long-watch.scene.the-roll"
ROLL = scene(
    R, "The Roll of the House",
    [
        node(f"{R}.entry", "The Roll of the House",
             f"""You've carried me down to the Great Hall after supper. So has everybody else. Every student in the Academy, every professor, even the cook. Nobody's been told why.

There's a lectern in the Great Hall that nobody uses. It's oak, gone black, and it's carved like an owl holding a book in its feet. Tonight there's a book on it.

It's long and narrow and bound in cracked green leather, and it's older than me. I can smell it from the door. Lamp oil and mouse and a great many hands.

Professor Boggle's behind it, with her glint-lens on its ribbon and her keys on her belt. She teaches noticing. She says a stair that's been stood on for three hundred years is somebody, and she talks to the chimneys when they smoke, and she knows where every key in the Academy is, even the three that don't fit anything any more. She's usually laughing. She isn't laughing tonight. That's how I know it matters.

“The Headmistress has asked for the Roll of the House,” she says. “So we're taking it.”

The Headmistress is Thorne. She runs the Academy from the top of the east tower, and she doesn't often ask for things out loud.

The Hall goes quiet. Even the banners stop moving.

“It's an old custom,” Boggle says. “Older than the Academy. Before midwinter you read out every soul under the roof, and every soul answers. Then the house knows who's in it.”

Penny Blackletter's at the front. She's a student, and she files everything, even things that won't stay filed. She's got a catalog card in each hand and a pencil behind each ear. She takes one down. “Why before midwinter?”

Boggle turns a page. It sounds like a dry leaf.

“Because of what goes over,” she says. “On the long nights.”

Nobody asks what goes over. I think everybody's decided not to.

She starts reading.

She reads the students first, oldest to newest. Every name, and every name gets a “Here.” Some loud, some mumbled into scarves. Then the faculty. Then Ambrose Trencher, the cook, and he says “Here” from the back, with a tea towel over his shoulder, like he's been called away from something that might burn.

Then she gets to the bit I didn't expect.

“The long table in the Kitchens,” she reads.

And Ambrose says, “Here,” for it.

“The owl lectern. The third stair on the north staircase, the one that complains. The clock in the Stacks that's eleven minutes slow and won't be told.”

Somebody answers for every one. Penny for the clock. A first-year for the stair, giggling, and then not giggling, because Boggle's looking at her over the glint-lens.

“Things that have become somebody go on the Roll,” Boggle says. “That's the custom. If a house has lived with a thing long enough to call it by name, the house counts it.”

I've read about this. Not this Roll. Others like it. There's an old law in lots of books: at midwinter the Wild Hunt rides over the roofs, and it passes over a house where everybody inside is known by name. And there's another law in lots of other books: whoever knows your name has a hold on you. Rumpelstiltskin. A hundred stories about secret names.

I've read both. I don't know which one's true tonight.

Then Boggle says your name.

{NOVEMBER_NAME}""",
             "Boggle's waiting. What do you say?",
             [
                 choice("here", "“Here.”",
                        """You say “Here.”

Boggle makes a tiny mark in the margin with the pencil from behind her ear. “Here,” she says again, to the green book, the way you'd tell a dog it was a good dog.

That's it. You're counted. I feel it all down my spine, like a draught that's stopped.""",
                        "At the Roll of the House my reader said Here when their name was called, and the house counted them.",
                        ["roll-here"], f"{R}.after",
                        [memory("lydia-boggle", "the-long-watch.roll.reader-here",
                                "At the Roll of the House the reader answered Here to their own name, and Boggle marked it.",
                                aside="You said Here like you meant it. I pressed hard on that mark.")]),
                 choice("kept-name", "Answer to the name you're keeping.",
                        """You don't say “Here.” You say another name. Quietly. The one you keep.

Boggle stops. She looks at you over the glint-lens for a long time.

Then she makes a mark in the margin anyway, a different mark, a little cross with a dot in it, and moves on, and doesn't say anything.

Professor Momort's leaning in the doorway at the back, the way he always stands near a way out. He's smiling at the floor.""",
                        "At the Roll of the House my reader answered to a name they keep, and Boggle marked it her own way and moved on.",
                        ["roll-kept-name"], f"{R}.after",
                        [memory("lydia-boggle", "the-long-watch.roll.reader-kept-name",
                                "At the Roll of the House the reader answered to a name they keep, and Boggle marked it her own way.",
                                aside="A cross with a dot in it. That's my mark for a name somebody's keeping. Nobody reads my marks but me.")]),
                 choice("silent", "Say nothing.",
                        """You don't answer.

Boggle waits. The whole Hall waits. Somebody coughs.

Then Boggle looks at me. Not at you. At me, in your hands. “Are they here?” she asks me.

I haven't got a mouth. I rustle. That's enough for her. She makes a mark.

“The Book answered for you,” she says. “That'll do. Books are allowed.”""",
                        "At the Roll of the House my reader said nothing when their name was called, and I rustled, and Boggle let that count.",
                        ["roll-silent"], f"{R}.after",
                        [memory("lydia-boggle", "the-long-watch.roll.reader-silent",
                                "At the Roll of the House the reader said nothing, and their Book rustled, and Boggle counted that.",
                                aside="I've counted a great many books. Never one that rustled for somebody.")]),
             ],
             recalls=[recall(NOVEMBER_NAME, "ambrose-trencher", [
                 ("the-guest.knock.reader-name-given",
                  "On All Souls you told the stranger at the west door your name, and it said you could taste where it'd been used. I remember. I think you do too."),
                 ("the-guest.knock.reader-name-borrowed",
                  "On All Souls you gave the stranger at the west door a name that wasn't yours. It said somebody'd taught you the old rules. Boggle's reading your real one."),
                 ("the-guest.knock.reader-name-kept",
                  "On All Souls the stranger at the west door asked your name, and you poured it tea instead. Now Boggle's got your name written down in green leather."),
             ])]),
        node(f"{R}.after", "Now the house knows",
             """When it's done Boggle shuts the green book and puts both hands flat on it.

“There,” she says. “Now the house knows.”

She doesn't sound sure.

On the way out Professor Momort falls in beside you. He teaches Wayfinding. That's how to find your way, and how to leave. He walks fast, the way he always walks, like he's got somewhere better to be and he's late for it.

“Here's a thing about lists,” he says, to the corridor. “A list says who's in. It also says who isn't. Somebody always reads them for that.” He stops at the stairs. “Interesting month. I'd stay up for it.”

He goes down the stairs three at a time and doesn't look back.""",
             "Keep this leaf.",
             braid="Before midwinter Professor Boggle read out the Roll of the House, every soul and every thing that had become somebody, and Momort said a list tells you who isn't in it too.",
             memories=[
                 memory("lydia-boggle", "the-long-watch.roll.read",
                        "Before midwinter Boggle read the Roll of the House in the Great Hall, every soul and every thing that had become somebody.",
                        aside="Every soul and every stair. The third stair answered too. Don't tell anyone.",
                        gossip="{teller} says Boggle read out the whole house before midwinter, stairs and all. Old custom. Nobody'll say what it's for."),
                 memory("penny-blackletter", "the-long-watch.roll.clock",
                        "Penny answered Here for the slow clock in the Stacks at the Roll of the House.",
                        aside="Eleven minutes slow. I said Here on its behalf. Somebody has to."),
                 memory("ambrose-trencher", "the-long-watch.roll.long-table",
                        "Ambrose answered Here for the long table in the Kitchens at the Roll of the House.",
                        aside="Somebody had to say Here for the table. It's held up more dinners than I have."),
                 memory("professor-kyle-momort", "the-long-watch.roll.lists",
                        "Momort told the reader that a list says who isn't in it, too.",
                        aside="Nobody stays up for a quiet night. Remember that."),
             ]),
    ],
    room="location-great-hall",
    cast=["lydia-boggle", "penny-blackletter", "ambrose-trencher", "professor-kyle-momort"],
    report="Before midwinter Professor Boggle read the Roll of the House in the Great Hall: every soul under the Academy's roof, and every thing that had become somebody, the long table and the third stair and the slow clock in the Stacks. Every one was answered for.",
    report_after=dec(4), prompt="Read on, then choose.", tags=("the-roll",))


# MARK: Interlude A. The Third Stair — Friday 4 to Saturday 5 December

T = "the-long-watch.scene.third-stair"
THIRD_STAIR = scene(
    T, "The Third Stair",
    [
        node(f"{T}.entry", "The Third Stair",
             """On Thursday Professor Boggle read out the Roll of the House: every name in the Academy, people and things both, and somebody answered Here for every one. A first-year answered for the third stair on the north staircase, the one that complains.

Now she's gone back to see it.

She's sitting on the second stair of the north staircase with her knees up, looking at the third one like it might say something.

“I said Here for it,” she tells me, because I'm the only one there. Well. You and me. “In front of everybody. So now it's sort of mine. Isn't it?”

The third stair creaks. Nobody's standing on it.

Professor Boggle, who teaches noticing, comes past with a bucket of something and doesn't stop. “It does that,” she says over her shoulder. “It does it more when it likes you.”

The first-year stays there till the bell, saying nothing, keeping it company. When she gets up she steps over it. Very carefully. The way you'd step over a sleeping dog.""",
             "Keep this leaf.",
             braid="A first-year went back to sit with the third stair she'd answered for at the Roll of the House.",
             memories=[memory("lydia-boggle", "the-long-watch.third-stair.likes-you",
                              "Boggle told a first-year that the third stair on the north staircase creaks more when it likes you.",
                              aside="It does creak more when it likes you. That stair's liked me for thirty years.")]),
    ],
    room="location-north-staircase", cast=["lydia-boggle"],
    report="A first-year who answered for the third stair at the Roll of the House went back to sit with it.",
    report_after=dec(5), tags=("interlude",))


# MARK: 2. Gabriel Hounds — Sunday 6 December, at night

G = "the-long-watch.scene.gabriel-hounds"
HOUNDS = scene(
    G, "Gabriel Hounds",
    [
        node(f"{G}.entry", "Something going over",
             """I wake you up. I don't mean to. I just go stiff all over, the way paper does in the cold, and you feel it.

There's something up there.

Very high. Higher than the towers. A sound like dogs, a long way off, a lot of them, calling to each other in the dark the way dogs do when they've got the scent of something and they're all going after it at once. It goes over the Academy from one side of the sky to the other, and it doesn't stop, and it doesn't come down.

You go up. You take me. The skylight on the top landing's open, and there's a pair of slippers under it, and a ladder.

Gwendolyn Mythwright's out on the roof in her dressing gown with a notebook on her knee and a pencil in her teeth. She's a student. She files impossible animals the way other people file homework. She takes the pencil out to whisper.

“Gabriel hounds,” she says.

She says it like a name. Like somebody she's met.

“In the north of England,” she says, “people used to hear them going over on winter nights. Heard, never seen. They said it was the Hunt's dogs, out early, looking for the road. In Wales they're the Cŵn Annwn, and they're white, with red ears, and if you hear them far away they're close.”

The Hunt's the Wild Hunt. I've read about it in lots of books. At midwinter it rides over the roofs in the dark, horses and hounds and riders, and it takes along whoever it finds out on the road with nobody watching for them. They don't come back. They just keep riding.

The sound's going away now, over the orchard, very high.

“It's geese,” says Penny.

Penny Blackletter keeps the Academy's records, and she likes things that can be proved. She's in the skylight with just her head out, like a tortoise, wrapped in a blanket. “Pink-footed geese. They fly at night in winter. They talk to each other the whole way so nobody gets lost. That's what that is.”

Gwendolyn writes it down. Under the first thing. She doesn't cross the first thing out.

“Both,” she says. “I'm keeping both.”

“You can't keep both,” says Penny.

“I can if I've got the evidence for one and the name for the other.” Gwendolyn blows on her fingers. “A wonder with evidence behind it is a wonder you don't have to be lonely about.”

I don't know what it was. I know it was very high up, and going somewhere, and it didn't stop.""",
             "Read on.", next_node=f"{G}.the-card"),
        node(f"{G}.the-card", "Nights kept",
             """In the morning there's a card pinned to the Kitchen door, in Penny's square writing.

*Nights kept: 0.*

“What's it for?” says Ambrose Trencher. He cooks for the whole Academy, and he doesn't like things pinned to his door.

“Counting,” says Penny. “Till the long one. Every night the house keeps a light in, it goes up one.”

“And who's keeping the light in?”

Penny looks at him. Ambrose looks at the candle stub on the west sill, the one that's been there since the first of December. He doesn't say anything. Neither does she.

In Gwendolyn's room there's a new file card on top of the pile, in her loopy writing.

*THE HUNT'S HOUNDS. Cŵn Annwn (Wales): white, red ears. Gabriel hounds (north of England): heard, never seen. Also geese (P. Blackletter, witness). Filed under both.*

There's a space at the bottom of the card. Gwendolyn always leaves a space.""",
             "Keep this leaf.",
             braid="Something went over the Academy very high up in the night, calling, and Gwendolyn filed it as the Hunt's hounds and as geese, both.",
             memories=[
                 memory("gwendolyn-mythwright", "the-long-watch.hounds.filed",
                        "Gwendolyn filed the sound over the roofs as Gabriel hounds and as geese, both.",
                        aside="Two filings. One sound. I'm calling that a cross-reference.",
                        gossip="{teller} says something went over the roofs on Sunday night, barking, very high up. Penny says geese. Gwendolyn says both."),
                 memory("penny-blackletter", "the-long-watch.hounds.card",
                        "Penny pinned a card to the Kitchen door to count the nights till the longest one.",
                        aside="Nights kept. It's the house's count. Nobody's marking anybody."),
                 memory("ambrose-trencher", "the-long-watch.hounds.who-keeps-the-light",
                        "Ambrose asked Penny who was keeping the light in, and looked at the candle on the west sill.",
                        aside="I asked who's keeping the light in. I know who. I wanted to hear somebody say it."),
             ]),
    ],
    room="location-north-staircase",
    cast=["gwendolyn-mythwright", "penny-blackletter", "ambrose-trencher"],
    report="On Sunday night something went over the Academy very high up, calling. Gwendolyn Mythwright filed it as the Gabriel hounds and Penny Blackletter as pink-footed geese, and in the morning Penny pinned a card to the Kitchen door: Nights kept: 0.",
    report_after=dec(7), tags=("gabriel-hounds",))


# MARK: Crossing: Listen Up — 6 to 13 December, quoted in Frost

LISTEN_UP = crossing(
    "the-long-watch.mission.listen-up", "Listen Up",
    """Gwendolyn Mythwright files the strange things that go over the Academy at night. She's got a card for what we heard on Sunday, very high up, calling. Hounds, or geese, or both. She's left a space at the bottom of it. I think it's for you.

Tonight, or any night this week, after dark, open a window or stand outside your door. One minute. Not more. Look up, and listen.

Something's always going over. A plane, a bird, a bat, the wind in a wire, somebody's music three streets off. It's hardly ever nothing. It only sounds like nothing because nobody's listening up.

Tell me what went over. Gwendolyn will file it under both.""",
    "One minute after dark, outside or at an open window. Listen up.",
    "What went over?",
    "My reader stood out in the dark for a minute and listened up, and told me what went over.",
    "Filed. Under both, if it's the kind of thing that can be two things. Most things are.",
    memories=[memory("gwendolyn-mythwright", "the-long-watch.hounds.reader-card",
                     "The reader listened up one night and brought Gwendolyn something for the space on her card.",
                     aside="Your card's in the file. Under both, obviously.")])


SCENES_ROLL = [ROLL, THIRD_STAIR, HOUNDS, LISTEN_UP]

ATOMS_ROLL = [
    scene_atom(ROLL, "the-roll", dec(3), dec(5), priority="milestone"),
    scene_atom(THIRD_STAIR, "the-roll", dec(4), dec(5), priority="featured", deps=(needs(R),)),
    scene_atom(HOUNDS, "the-roll", dec(6), dec(8)),
    crossing_atom(LISTEN_UP, "the-roll", dec(6), dec(11), dec(21)),
]
