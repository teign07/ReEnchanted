"""13 to 20 December: Lucy Light, Riddles at the Range, the Night Before the Night, and two real-world
asks, A Light in the Window and Bring a Riddle. Drafts: docs/december-the-long-watch-scenes.md,
scenes 5 to 7."""

from content_common import (crossing, crossing_atom, dec, memory, node, recall, scene, scene_atom)

# MARK: 5. Lucy Light — Sunday 13 December, at dusk

L = "the-long-watch.scene.lucy-light"
KITCHEN_WINDOW = "{the-kitchen-window}"

LUCY = scene(
    L, "Lucy Light",
    [
        node(f"{L}.entry", "Lucy Light",
             """At three o'clock Penny comes past with a stack of saucers up to her chin.

Penny Blackletter's a student. She keeps the Academy's records, and counts things nobody else thinks of counting. Every saucer's got a candle stub stuck in it with its own wax. She's got a box of matches in her teeth. She goes down the west corridor and puts one on every sill, and lights it, and writes something on her card, and goes on to the next.

“The Bleed's running a count,” she says, round the matchbox. The Bleed's the Academy's newspaper. “Windows lit. I said I'd do it.”

It's because of what's coming. At midwinter the Wild Hunt rides over the roofs in the dark, horses and hounds and riders, and the old stories say it takes along whoever it finds out on the road with nobody watching for them. A light in a window says somebody in here's awake, and watching. That's the oldest thing you can do about the dark. Put a light in it.

There's an old rhyme. I've got it in me somewhere, in somebody's almanac. *Lucy light, the shortest day and the longest night.* St Lucy's Day. The thirteenth of December. It's not the shortest day any more. It was, in England, before 1752, when they changed the calendar and moved everything along by eleven days. The rhyme didn't move. Rhymes don't. In Sweden, today, girls walk through the dark in white with candles in a crown on their heads. That's real. That's folklore and it's also this morning.

So it's not the shortest day. But it remembers being.""",
             "Read on.", next_node=f"{L}.the-windows"),
        node(f"{L}.the-windows", "The windows",
             f"""Serenity's on the roof stairs with one candle.

Serenity Brown's a student who draws maps of a country that isn't real, and goes the long way round to everywhere. She puts her candle on the sill of the roof door, where nobody'll see it but whoever's coming home late across the courtyard.

“For anybody who forgot their torch,” she says. She doesn't look at me when she says it.

{KITCHEN_WINDOW}

By the time the sun's gone the whole west side of the Academy's a row of small lights.

Penny's card on the Kitchen door says: *Nights kept: 7. Windows lit: 31.*

Then she crosses out 31 and writes 32.

“Somebody lit the Headmistress's,” she says. That's Thorne's window, at the top of the east tower. The east tower isn't even on the west side.

Nobody lit the Headmistress's. Penny goes very quiet and files it under *Unattributed*. That's where Penny puts things nobody did.""",
             "Keep this leaf.",
             braid="On St Lucy's Day Penny lit every west window in the Academy, and counted one more than she lit.",
             memories=[
                 memory("penny-blackletter", "the-long-watch.lucy.count",
                        "On St Lucy's Day Penny counted the lit windows for the Bleed and got one more than she lit.",
                        aside="Thirty-two. I lit thirty-one. I've filed the thirty-second.",
                        gossip="{teller} says Penny lit every west window on St Lucy's Day and counted one more than she lit. The Headmistress's."),
                 memory("serenity-brown", "the-long-watch.lucy.roof-door",
                        "Serenity put a candle on the sill of the roof door for anybody coming home late.",
                        aside="It's for whoever. Anybody. It's not for anybody in particular."),
                 memory("ambrose-trencher", "the-long-watch.lucy.kitchens",
                        "On St Lucy's Day the Kitchens kept a light in their west window with the rest of the Academy.",
                        aside="The Kitchens have always had a light in. Nobody counted it before."),
             ],
             recalls=[recall(KITCHEN_WINDOW, None, [
                 ("the-guest.december.second-chair",
                  "In the Kitchens, Ambrose Trencher, the cook, has two chairs by the range, facing the window, one of them for you. He's put a candle on the floor beside yours, so whoever's sitting there's got a light of their own."),
                 ("the-guest.december.candle",
                  "In the Kitchens the candle on the west sill is the first one Penny counts. She doesn't have to light it. It's been lit since the first of December. She writes *1* very carefully."),
                 ("the-guest.december.banked",
                  "In the Kitchens, Ambrose Trencher, the cook, hasn't put a candle out. He's opened the range door a crack instead, so the coals show through the window. “The house can do its own,” he says."),
             ], fallback="In the Kitchens there's a candle on the west sill already. Ambrose Trencher, the cook, says he didn't light it. He doesn't say who did.")]),
    ],
    room="location-kitchens", cast=["penny-blackletter", "serenity-brown", "ambrose-trencher"],
    report="On St Lucy's Day Penny Blackletter put a candle in every west window of the Academy for the Bleed's count. She lit thirty-one and counted thirty-two: the thirty-second was the Headmistress's, in the east tower.",
    report_after=dec(14), tags=("lucy-light",))


# MARK: Crossing: A Light in the Window — 13 to 20 December, quoted on the Long Watch

LIGHT_IN_THE_WINDOW = crossing(
    "the-long-watch.mission.light-in-the-window", "A Light in the Window",
    """Penny Blackletter's counting the Academy's lit windows. A light in a window says somebody in here's awake, and watching for whoever's out there in the dark. That's what keeps the Wild Hunt from taking anybody at midwinter, in the old stories.

Penny's count isn't finished. There's one window she can't reach. Yours.

At dusk, one evening this week, put a light in a window and leave it a while. A candle, if you can watch it. A lamp, a torch, a string of fairy lights, the screen of your phone propped against the glass. Anything that says, from outside, *somebody in here's awake*.

Then tell me who might see it. Somebody walking home. The house across the road. A fox. A plane. Whoever's out there in the dark tonight that you'll never meet.

Penny will put it on her count.""",
    "One evening this week, put a light in a window at dusk and leave it a while.",
    "Who might see it?",
    "My reader put a light in their own window at dusk, for whoever might be out there.",
    "That's thirty-three. Penny's written it in. She's written it in pen.",
    memories=[memory("penny-blackletter", "the-long-watch.lucy.reader-window",
                     "The reader lit a window of their own, and Penny added it to the count.",
                     aside="Thirty-three. In pen. I don't do that for everybody.")])


# MARK: 6. Riddles at the Range — Wednesday 16 December, late

G = "the-long-watch.scene.riddles"
RIDDLES = scene(
    G, "Riddles at the Range",
    [
        node(f"{G}.entry", "Nobody can sleep",
             """The long nights have got into everybody.

You can see it at supper. People yawning at six and wide awake at eleven. Nobody can settle. The dark comes in at four and sits on the windows all evening like it's waiting to be let in, and nobody wants to be the first one to go up the stairs into it.

So at eleven o'clock the Kitchens are full.

Ambrose Trencher's the Academy's cook, and the Kitchens are his. He won't hear of anybody going to bed hungry or bored. There's toast. There's a pan of milk on the range with a skin on it. There's a bowl of walnuts, and Wicker Eddies is cracking them in the crook of the door, one by one, and getting shouted at. Wicker's a student who argues with everything, for fun.

“Riddles,” says Ambrose. “That's what long nights are for. That's how you got through them before there were lamps worth reading by. You sat in the kitchen and you asked each other things.”

There's a book that's a thousand years old called the Exeter Book. It's in a cathedral in Devon, and it's full of riddles in Old English, ninety-odd of them, and some of them nobody's ever been sure of the answer to. Not in a thousand years. I think about that a lot. A question that's been waiting a thousand years for somebody to sit up late enough.""",
             "Read on.", next_node=f"{G}.the-game"),
        node(f"{G}.the-game", "The game",
             """Ambrose starts. “What has a mouth and never eats, and a bed and never sleeps?”

“A river,” says everybody.

“Good. You've all heard that one. Pippa.”

Pippa Pilcrow stands on the bench. Pippa moves other people's full stops when they aren't looking, and she never uses any of her own. “What do you call a full stop that's run away from home?”

Silence.

“There isn't an answer,” says Pippa, “that's the point, that's my whole kind, a riddle with no answer lasts forever.”

“A comma,” says Wicker, with his mouth full.

Pippa looks at him with real hatred. “That's not, that doesn't, that's actually quite good.”

Wicker loses the next four riddles on purpose, so he'll have to pay forfeits later, and he says so, and Ambrose makes him sing to the soup. He sings to the soup. The soup doesn't say anything. It just goes on being soup. Ambrose says that's the right answer.

Somewhere after midnight the Kitchens go quiet. People sleep where they're sitting. Ambrose puts blankets over them one at a time and doesn't wake anybody.""",
             "Read on.", next_node=f"{G}.the-board",
             memories=[
                 memory("pippa-pilcrow", "the-long-watch.riddles.no-answer",
                        "Pippa asked a riddle with no answer and Wicker answered it anyway.",
                        aside="a riddle without an answer lasts forever and Wicker ruined mine and it was a good answer and I'm still furious"),
                 memory("wicker-eddies", "the-long-watch.riddles.soup",
                        "Wicker lost four riddles on purpose and sang to the soup.",
                        aside="I've got forfeits saved up now. That's called planning."),
             ]),
        node(f"{G}.the-board", "The menu board",
             """Ambrose writes the menu on the board by the Kitchen door every night. In the morning, under *Porridge*, there's something else. It's in a hand nobody knows. Tall, slanted, very old-fashioned. Chalk.

*What goes over every house and stops at one?*

Nobody wrote it. Ambrose asks everybody. Pippa says she'd never do a question mark that badly.

I want to touch it. I can't. You touch it for me, and you take your finger away fast.

The chalk's cold. Cold like it's been outside all night, like it was written with a piece of frost.

“Don't rub it off,” says Ambrose. He's looking at it with the ladle in his hand. “You don't rub off a question.”""",
             "Keep this leaf.",
             braid="On a long night the Kitchens filled up with people asking riddles, and in the morning there was one on the menu board in cold chalk that nobody wrote: what goes over every house and stops at one?",
             memories=[memory("ambrose-trencher", "the-long-watch.riddles.board",
                              "A riddle nobody wrote turned up on Ambrose's menu board in cold chalk.",
                              aside="Cold chalk. I didn't rub it off. You don't rub off a question.",
                              gossip="{teller} says somebody wrote a riddle on Trencher's menu board in the night, and the chalk was cold.")]),
    ],
    room="location-kitchens", cast=["ambrose-trencher", "pippa-pilcrow", "wicker-eddies"],
    report="On a long night half the Academy sat up in the Kitchens asking each other riddles. In the morning there was a riddle on Ambrose Trencher's menu board in cold chalk, in a hand nobody knew: what goes over every house and stops at one?",
    report_after=dec(17), tags=("riddles",))


# MARK: Crossing: Bring a Riddle — 16 to 20 December, asked on the Long Watch

BRING_A_RIDDLE = crossing(
    "the-long-watch.mission.bring-a-riddle", "Bring a Riddle",
    """The long nights have got into everybody at the Academy, so the Kitchens are full of people sitting up and asking each other riddles. That's how you got through a long night, before there were lamps worth reading by.

I want you to bring a riddle to the range.

Any riddle. One you've known since you were small, one you make up, one with no answer like Pippa's. Ask it of somebody real. At the table, in the car, by text, through a door. Watch their face while they think. That's the best bit, the face.

Then tell me the riddle, and whether they got it.

Keep it somewhere handy. Long nights need riddles. You never know who'll ask you for one.""",
    "Ask a riddle of somebody real.",
    "Your riddle, and whether they got it.",
    "My reader asked a riddle of somebody real, and brought it to the range.",
    "That's a good one. I'm keeping it ready. I've got a feeling it'll be wanted.",
    memories=[memory("ambrose-trencher", "the-long-watch.riddles.reader-riddle",
                     "The reader brought a riddle of their own to the range.",
                     aside="Good riddle. Keep it in your pocket. You'll want it.")])


# MARK: 7. The Night Before the Night — Sunday 20 December

N = "the-long-watch.scene.the-night-before"
NIGHT_BEFORE = scene(
    N, "The Night Before the Night",
    [
        node(f"{N}.the-still-room", "Practising the dark",
             """Tomorrow's the longest night of the year. The Academy's going to put out every lamp except the ones in the windows, and sit up till the sun comes back. That's the Watch. The Wild Hunt rides over the roofs on the long nights, and the old stories say it passes over a house where somebody's awake.

So tonight Professor Stonebrook's practising the dark.

He teaches Quiet Hours. That's how to be still for a long time and not mind. The Still Room's got no windows. That's why he chose it.

He puts the lamps out one at a time. Not fast. He lets you watch each one go. Then the last one, and then there's nothing, a kind of dark you don't get anywhere else, where you can't tell if your eyes are open.

“Don't try to see,” he says. His voice comes from somewhere to the left. “Let your eyes give up. They will. Then your ears take over. Then your skin.”

It takes a while. Somebody shifts. Somebody's stomach makes a noise and nobody laughs.

Then I start to hear it. The pipes ticking. Somebody breathing slow by the door. The jars on the shelves, very faintly, clinking against each other as the house settles. A beetle, I think. Your heart, through your coat, against my back cover.

“The dark's not empty,” Stonebrook says. “It's just quiet enough to hear.”""",
             "Read on.", next_node=f"{N}.the-door",
             memories=[memory("professor-cedric-stonebrook", "the-long-watch.night-before.dark",
                              "Stonebrook taught the Watch in the Still Room with the lamps out.",
                              aside="The dark's not empty. It's quiet enough to hear.")]),
        node(f"{N}.the-door", "The door",
             """Then the door opens and there's a lamp in it.

“Cedric,” says Dr. Vellum, “a body needs sleep.”

Dr. Vellum looks after everybody's insides at the Academy: what they eat, how they sleep, whether they've had enough water.

“It's one night,” says Stonebrook.

“It's one night that'll cost them two days. I've seen it. Headaches. Short tempers. A first-year crying over porridge.” Vellum holds the lamp higher. “A night without sleep is a debt. You pay it tomorrow.”

Professor Permancer's in the corridor behind her. He teaches Book Jumping. That's going into books on purpose, and he's very careful about it. He's checking bookmarks. He does it with everybody, one at a time, taking each book and opening it to the ribbon and closing it again and handing it back. He does mine. He does it very carefully and says nothing.

“Every entrance incurs a debt,” he says, to the corridor. “And tomorrow night something comes past the house that doesn't pay its debts. So I'm checking ours.”

“I'll sit up,” Vellum says, at last. “Because the house asked. And I'll write down what it costs.”

Neither of them's wrong. I don't think anybody needs to be.

Down the corridor Professor Momort's chalking arrows on the flagstones. Momort teaches Wayfinding, and he always knows where the ways out are. Every door out of the Great Hall, every window that opens. He doesn't explain. When he's done he looks at his arrows for a while, and says, quietly, to nobody, “A night with nothing in it is the one to be afraid of. Tomorrow won't be that.”""",
             "Read on.", next_node=f"{N}.the-roof",
             memories=[
                 memory("dr-vellum", "the-long-watch.night-before.cost",
                        "Vellum argued that a night without sleep is a debt, and agreed to sit up anyway.",
                        aside="I'll sit up. I'll also write down what it costs."),
                 memory("professor-permancer", "the-long-watch.night-before.bookmarks",
                        "Permancer checked everybody's bookmark the night before the longest night.",
                        aside="Every ribbon where it should be. I checked them twice. I check everything twice."),
                 memory("professor-kyle-momort", "the-long-watch.night-before.arrows",
                        "Momort chalked arrows to every way out of the Great Hall the night before the longest night.",
                        aside="It's a map. Maps aren't afraid. They're ready."),
             ]),
        node(f"{N}.the-roof", "The roof",
             """Serenity's on the roof.

Serenity Brown's a student. She's got her map out, the make-believe country she's been drawing since she was small, all its coasts and forests and its sea that doesn't exist. She's drawing tomorrow's stars onto it in silver pen. Where they'll be at midnight, at the top of the longest night.

Wicker Eddies comes up the ladder with two mugs. He stops when he sees Soren.

Soren Ng's already there. He's a student too, the quiet kind who'd rather draw a diagram than say a thing out loud. He's further along the roof, sitting very still with his knees up, looking at the same sky.

Nobody says anything for a while. The pen goes scratch, scratch.

Then Serenity says, without looking up, “There's only two mugs.”

Wicker looks at the mugs. Soren looks at Wicker.

“Go and get a third,” Serenity says. “Both of you.”

They both go. They go down the ladder one after the other, not talking, and Serenity goes on drawing stars.

I don't know who she'll choose. I don't think she's choosing tonight. I think she's drawing stars.

Penny Blackletter's card on the Kitchen door, the one that counts the nights, says: *Nights kept: 14. Tomorrow: the long one.*""",
             "Keep this leaf.",
             braid="The night before the longest night, Stonebrook taught the dark in the Still Room, and Serenity drew tomorrow's stars on her map and sent Wicker and Soren both down for a third mug.",
             memories=[
                 memory("serenity-brown", "the-long-watch.night-before.mugs",
                        "Serenity sent Wicker and Soren both down for a third mug.",
                        aside="I sent them both for a third mug. Don't read anything into it.",
                        gossip="{teller} says Serenity sent Wicker and Soren down the roof ladder together for a third mug. Neither of them would say who came back first."),
                 memory("wicker-eddies", "the-long-watch.night-before.two-mugs",
                        "Wicker carried two mugs up to the roof, and Serenity sent him back for a third.",
                        aside="Two mugs is a perfectly normal number of mugs."),
                 memory("soren-ng", "the-long-watch.night-before.third-mug",
                        "Soren was on the roof first, and went down the ladder with Wicker for a third mug.",
                        aside="I was there first. I'm only mentioning it."),
             ]),
    ],
    room="location-still-room",
    cast=["professor-cedric-stonebrook", "dr-vellum", "professor-permancer", "professor-kyle-momort",
          "serenity-brown", "wicker-eddies", "soren-ng"],
    report="The night before the longest night, Professor Stonebrook taught the Watch in the Still Room with every lamp out. Dr. Vellum argued that a night without sleep is a debt, and agreed to sit up anyway. Professor Momort chalked arrows to every way out of the Great Hall.",
    report_after=dec(20), tags=("the-night-before",))


SCENES_LIGHTS = [LUCY, LIGHT_IN_THE_WINDOW, RIDDLES, BRING_A_RIDDLE, NIGHT_BEFORE]

ATOMS_LIGHTS = [
    scene_atom(LUCY, "the-lights", dec(13), dec(14), priority="milestone"),
    crossing_atom(LIGHT_IN_THE_WINDOW, "the-lights", dec(13), dec(20), dec(21)),
    scene_atom(RIDDLES, "the-lights", dec(16), dec(19)),
    crossing_atom(BRING_A_RIDDLE, "the-lights", dec(16), dec(20), dec(21)),
    scene_atom(NIGHT_BEFORE, "the-lights", dec(20), dec(20)),
]
