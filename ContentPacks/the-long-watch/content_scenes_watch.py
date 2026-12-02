"""Monday 21 December, the solstice: the Long Watch, which is the ending, and Keep Watch.
Draft: docs/december-the-long-watch-scenes.md, scene 8.

Short One's answer carries into the Watch by narrowing `the-hours` to the one choice the Reader
made. A Reader who never met Short One sees all three, so each is written as something done
tonight, true whether or not they did it on the 9th. What it looks like depends on how November
ended, so each choice leads to a short node with that recall."""

from content_common import (choice, crossing, crossing_atom, dec, insertion, memory, node, recall, scene,
                            scene_atom)
from content_scenes_lights import BRING_A_RIDDLE, LIGHT_IN_THE_WINDOW
from content_scenes_short import COURT, HOME, SHORT_ONE, STAYED

W = "the-long-watch.scene.the-long-watch"

LIGHT = "{your-window}"
WHO_SITS_UP = "{who-sits-up}"
UNDER_THE_ROOF = "{under-the-roof}"
TONIGHT = "{tonight}"
YOUR_RIDDLE = "{your-riddle}"


def tonight(id, title, options, fallback):
    return node(f"{W}.{id}", title, TONIGHT, "Read on.", next_node=f"{W}.the-hunt",
                recalls=[recall(TONIGHT, "ambrose-trencher", options, fallback)])


THE_LONG_WATCH = scene(
    W, "The Long Watch",
    [
        node(f"{W}.dusk", "Dusk",
             """The sun goes down at a quarter to four.

It's the twenty-first of December. The longest night of the year. I watch the sun go from the west window of the Great Hall, through the old glass that's thicker at the bottom than the top, so the sun looks like it's melting. It goes orange, and then red, and then it goes, and the cold comes up out of the ground like it's been waiting all day under the courtyard.

Then Professor Boggle puts the lamps out. Boggle teaches noticing, and this month she's the one who took the Roll of the House: every name under the Academy's roof, read out, and answered.

She puts out all of them. One by one, down the length of the Hall, with a brass snuffer on a long pole. The banners go dark. The long tables go dark. Somebody's breath goes in sharp in the dark and doesn't come out for a bit.

The only light left is in the windows. A candle on every west sill. Saucers and stubs, a long row of small flames. Penny Blackletter put them there. She's the student who counts everything, and she's been counting the nights till this one on a card on the Kitchen door. Every one of the flames is saying the same thing to whatever's outside. Somebody in here is awake.

That's the Watch. At midwinter the Wild Hunt rides over the roofs, horses and hounds and riders, and the old stories say it takes along whoever it finds out on the road with nobody watching for them. So you sit in the dark, in your coat, with everyone you live with, and you don't go to bed, and you keep the lights in the windows lit, all night, the longest night, until the sun comes back.

Ambrose Trencher, the cook, has carried blankets up from the Kitchens, one for every bench. You've got one round your shoulders and me on your knee. I'm not sleepy at all.""",
             "Read on.", next_node=f"{W}.the-row"),
        node(f"{W}.the-row", "The end of the row",
             f"""At the very end of the row, the last sill before the corner, there's a saucer that isn't like the others. It's got a card propped against it in Penny's writing, and the card's got your name on.

{LIGHT}""",
             "Read on.", next_node=f"{W}.the-hours",
             insertion=insertion(
                 LIGHT_IN_THE_WINDOW["id"], LIGHT,
                 """It's for your window. The real one, at home. You lit it, and Penny counted it, and now it's here, in the row, a long way from where you put it. The card says what you told me about who might see it:

“{sentence}”

The candle in the saucer's tall and new. Penny lit it first, before any of the others.""",
                 """There's no candle in it yet. Just the saucer and the card.

“It's for your window,” Penny whispers. “Your real one, at home. Whenever you light it. Tonight, or next winter. It's still a window, even if it's not lit. It still counts.”

Then she lights it anyway, for now, from her own.

“Borrowed,” she says. “You can pay it back.”""")),
        node(f"{W}.the-hours", "The first hours",
             f"""The first hour's the easiest. People whisper. Somebody hands round toffee. Wicker Eddies, who argues with everything, tells a ghost story so badly that everybody's laughing by the end, and then the laughing stops all at once, the way it does in the dark, and nobody starts it again.

{WHO_SITS_UP}

The Roll of the House came out one short this month. Boggle counted twice. Somebody under this roof isn't on it, and on the longest night that's the one the Hunt would stop for.

{UNDER_THE_ROOF}""",
             "The one who isn't on the Roll is here tonight. What do you do?",
             [
                 choice("called", "Say its name in the dark.", "You say it, quietly.",
                        "On the Long Watch my reader kept saying the missing one's name in the dark, so it knew somebody'd notice if it was gone.",
                        ["watch-called"], f"{W}.kept-called"),
                 choice("written", "Keep it written down.", "You find a pencil.",
                        "On the Long Watch my reader kept the missing one written down, in pencil, by candlelight.",
                        ["watch-written"], f"{W}.kept-written"),
                 choice("sat-up", "Sit next to it.", "You move along the bench.",
                        "On the Long Watch my reader sat up next to the missing one all night.",
                        ["watch-sat-up"], f"{W}.kept-sat-up"),
             ],
             recalls=[
                 recall(WHO_SITS_UP, None, [
                     ("the-guest.december.second-chair",
                      "Ambrose Trencher, the cook, has carried both his chairs up from the Kitchens. His and yours. He's put them at the west window and he's sitting in his, with a blanket and a flask, not saying anything. Yours has the other blanket on it."),
                     ("the-guest.december.candle",
                      "The candle from the Kitchens' west sill, the one that's burned every night since the first of December, is up here now, in the middle of the row. Penny carried it up in both hands like it was full of something."),
                     ("the-guest.december.banked",
                      "The house is awake. I can hear it. Every beam in the Great Hall is creaking very softly, all together, like something very old and very large holding its breath."),
                 ], fallback="Ambrose Trencher, the cook, is at the west window with a blanket and a flask. The candles burn. Nobody talks much."),
                 recall(UNDER_THE_ROOF, "ambrose-trencher", [
                     (STAYED, "It's Aiken Drum, the hob who came to the Kitchens in November and never left. He does the pots every night and nobody sees him. You can't count a hob. Min-seo Kim's sitting by the Hall's big fireplace. It's cold. She's put the brown bowl on the hearth for him."),
                     (HOME, "It's a brass button off the Guest's green coat, the one who came to the Kitchens in November and went home. Ambrose has it on the windowsill in front of him, next to the candle, where it can see out."),
                     (COURT, "It's Ambrose. One letter of his name went missing out of the Kitchens' copy of the Roll in November. Boggle's sitting beside him at the window. She hasn't left him all night, and she hasn't said why, and he hasn't asked."),
                 ], fallback="It's me. I've been carried into every room of this house and nobody's ever read me out. You've got me on your knee. You haven't put me down once."),
             ],
             carry={"contentID": SHORT_ONE["id"], "nodeID": f"{SHORT_ONE['id']}.what-to-do",
                    "choiceMap": {"call": "called", "write": "written", "sit-up": "sat-up"}}),
        tonight("kept-called", "Its name", [
            (STAYED, "Every so often you say his name, quietly. *Aiken.* Like you'd check somebody was still in the next room. The fire's cold, but every time you say it, something by the hearth goes still the way a person goes still when they've been noticed."),
            (HOME, "*Brass*, Ambrose calls it, when he thinks nobody can hear. You call it Brass too. The button sits on the sill and looks out at the dark."),
            (COURT, "Once, in the second hour, Ambrose says, “Say it again,” and you say his whole name, with the o in. *Ambrose Trencher.* He nods. He doesn't say anything else for a long time."),
        ], "Every so often you say my name, very quietly, so only I can hear. Nobody's ever checked on me before."),
        tonight("kept-written", "Written down", [
            (STAYED, "You don't write his name. You write *The pots*, on a card, and prop it on the hearth by the bowl. Min-seo reads it and nods. You can't count a hob. You can count the pots."),
            (HOME, "You tie a strip of paper through the button's loop and write on it in pencil: *Brass (a button, kept)*. Ambrose watches you do it and doesn't stop you."),
            (COURT, "Ambrose has the Kitchens' big old recipe book open on his knee, at the back, at his name. You write the o into it in pencil, by candlelight. Pencil's light. You go over it twice."),
        ], "You write me into the margin of Boggle's Roll in pencil, by candlelight, and keep your hand flat on the page."),
        tonight("kept-sat-up", "Sitting up", [
            (STAYED, "You sit next to Min-seo by the cold fireplace. The space beside you on the bench is cold, and stays cold, and something in it doesn't move all night."),
            (HOME, "You pull your chair up next to Ambrose's, with the button on the sill between you."),
            (COURT, "You sit on Ambrose's other side. Boggle's on one side of him and you're on the other, and he's in the middle, and nobody says why."),
        ], "You keep me on your knee all night, and you don't put me down once."),
        node(f"{W}.the-hunt", "Something going over",
             """The second hour, the cold comes in. The third, nobody's whispering any more. Penny's counting under her breath. Somewhere after midnight, she stops counting.

And then I hear it.

It's very high up at first. Like geese. Like the hounds that went over on the sixth. Then it isn't high up.

It's horses. Hundreds. Going over the roof so close the slates rattle, so close the candle flames all lean the same way at once, towards the door, as if something had opened it. Nothing's opened it. There are hounds with them. I can hear the hounds. They don't bark like dogs. They call, long and thin, like somebody's name being shouted a long way off by somebody who's forgotten what it means.

It goes on and on. It goes on so long I stop being frightened and start being something else, something there isn't a word for. It's the feeling of lots and lots of people going past your window in the dark who'll never come home.

The candles hold.

Then, one by one, the sounds go past. The hooves go on over the Stacks, over the orchard, away.

All but one.

One set of hooves comes down. Slow. On the frost in the courtyard, I can hear every step. It comes along the whole row of windows, past every candle, past Ambrose's, past Penny's, all the way to the end of the row.

To yours.

It stops.

Last week somebody chalked a riddle on Ambrose's menu board in the night, in cold chalk. *What goes over every house and stops at one?* I know the answer now. I wish I didn't, a bit.

There's a rider on it.

I can only see him from the waist up, through the old glass, by your candle. He's tall and very thin and his cloak's white with frost, and his face is a face, an ordinary face, a man's, tired in a way I've only ever read about. His horse is grey. He doesn't get down. He looks like he hasn't got down in a very long time.

He knocks on the glass. Three times. Polite. Like somebody who's knocked on a great many windows.

“There's a light,” he says, through the glass. His voice is muffled and it's very clear. “So somebody's awake. And somebody's awake, so somebody'll play.”

“I don't take anybody,” he says. “Not from a lit house. Not where they're known by name. I only want company. It's a long road.” He leans on his saddle. “Riddles. Three each. That's fair. That's how it's always been done.”

So you play.""",
             "Read on.", next_node=f"{W}.riddles"),
        node(f"{W}.riddles", "Riddles through the glass",
             f"""He asks you the first one. *What has a mouth and never eats, and a bed and never sleeps?* You know that one. Everybody here knows that one, from the nights in the Kitchens this month, sitting up late asking riddles at the range. A river. He nods, like you've passed something.

You ask him one back.

{YOUR_RIDDLE}

He asks the second. *What gets bigger the more you take out of it?* A hole. He nods again.

It goes like that, back and forth, through the glass, while the candles burn down. Boggle doesn't move. Ambrose doesn't move. Penny's got her pencil out but she isn't writing anything.""",
             "Read on.", next_node=f"{W}.last-riddle",
             insertion=insertion(
                 BRING_A_RIDDLE["id"], YOUR_RIDDLE,
                 """You ask him the one you brought. The one you asked somebody real, and watched their face. I've got it written down exactly the way you gave it to me:

“{sentence}”

He thinks about it for a long time. His horse shifts in the frost. Then he smiles, and it's a real smile, the first thing about him that isn't tired.

“That's a new one,” he says. “I've been on the road four hundred years and that's a new one.”

He doesn't say if he got it. I don't think he'll tell. I think he's keeping it.""",
                 """You ask him Pippa's, the one with no answer. *What do you call a full stop that's run away from home?*

He thinks about it for a long time. Then he laughs. He actually laughs. It sounds like ice cracking on a pond.

“There isn't an answer,” he says. “Is there.”

It isn't a question.""")),
        node(f"{W}.last-riddle", "The last riddle",
             """Then he asks the last one.

He leans close to the glass. Close enough to fog it.

“What's my name?”

Nobody answers. Nobody can. That's the kind of riddle it is, the oldest kind, the one at the end of every riddle contest in every old story I've ever held. It's a question only the asker can answer.

But he can't. I can see it in his face. He's asking because he doesn't know any more. He's been riding so long it's gone.""",
             "It's your turn. What do you do?",
             [
                 choice("riddle", "Answer with a riddle of your own.",
                        """You lean close to the glass, the way he did.

“What's under this roof?” you ask him.

He looks up at the Academy. All of it. The towers and the Stacks and the Kitchens chimney and the long dark windows with the candles in. He looks at it for a long time.

“I don't know,” he says. “What's under your roof?”

“Everybody,” you say. “By name.”

He laughs, the ice-cracking laugh, and it goes on longer this time, and when it stops he straightens up in the saddle.

“That's a good one,” he says. “That's the best one I've had in a hundred years.”

He turns the grey horse. He rides on, after the others, over the orchard, away.""",
                        "On the longest night the Huntsman stopped at my reader's window and played riddles, and my reader asked him what was under the roof. Everybody, by name. He laughed and rode on.",
                        ["hunt-riddled"], f"{W}.the-sun",
                        [memory("lydia-boggle", "the-long-watch.watch.riddled",
                                "On the longest night the reader answered the Huntsman's last riddle with one of their own: what's under this roof? Everybody, by name.",
                                aside="Everybody, by name. I'll have that embroidered.",
                                gossip="{teller} says the Hunt stopped at the Great Hall window on the longest night and somebody beat it at riddles.")]),
                 choice("name", "Give him a name for the road.",
                        """You can't tell him his name. Nobody can. So you give him one.

You think about it first. You don't just say the first thing. It has to be a name somebody could ride a long way with. Then you say it, through the glass, clear.

I'm not going to write it down. I want to. I'm a book. I write everything down. But I've read both laws, the one where a name keeps you safe and the one where a name gives somebody a hold on you, and I know this much. A name for the road belongs to him now. I don't get to keep it. Whoever writes a name down has a hold on it. The safest place for it is where it is. In you.

He goes very still.

He says it back. Once, quietly, trying it, the way you try a coat on in a shop. Then again, louder, to the horse. The horse flicks an ear.

“It's not mine,” he says. “I don't think it's mine.”

“It is now,” says Boggle, from the dark behind you. It's the first thing she's said all night.

He puts his hand flat on the glass for a moment. Then he turns the horse, and before he rides on he looks up, once, at the east tower, where Headmistress Thorne's window is lit, and nobody lit it, and he bows. Or he's looking at the dawn. It's coming. I can't tell. I won't ever be able to tell.

He rides on with it.""",
                        "On the longest night the Huntsman asked the one riddle nobody could answer, his own name, and my reader gave him one for the road. I didn't write it down.",
                        ["hunt-named"], f"{W}.the-sun",
                        [memory("lydia-boggle", "the-long-watch.watch.named",
                                "On the longest night the reader gave the Huntsman a name for the road, and Boggle told him it was his now.",
                                aside="His now. I said that out loud. I don't know what came over me.",
                                gossip="{teller} says one of the Hunt didn't know his own name, so somebody gave him one. Nobody'll say what.")]),
                 choice("watch", "Say nothing. Keep watching.",
                        """You don't answer. You don't play the last one.

You just keep watching him. Through the glass. With the candle between you.

He waits. He waits a long time. He doesn't knock again. He sits on the grey horse in the frost, and you sit in your chair, and neither of you looks away.

It's the strangest thing I've ever been part of. Nobody's playing. Nobody's winning. Two people on either side of a window, keeping each other company on the longest night of the year.

I think that might be what he wanted all along.

The sky goes grey. Then paler grey. I look up at you for one moment, to see if you're cold.

When I look back he isn't there.""",
                        "On the longest night the Huntsman waited at my reader's window, and my reader said nothing and kept watching him, all night, until he wasn't there.",
                        ["hunt-watched"], f"{W}.the-sun",
                        [memory("lydia-boggle", "the-long-watch.watch.watched",
                                "On the longest night the reader kept watching the Huntsman through the window all night without a word, until he was gone.",
                                aside="Nobody played. Nobody lost. Best night's work I ever saw.",
                                gossip="{teller} says one of the Hunt sat outside the window all night and nobody said a word. Then the sun came up.")]),
             ]),
        node(f"{W}.the-sun", "The sun",
             """At eight minutes past eight the sun comes up.

It's not much of a sun. It's low and white and it barely gets over the orchard wall. But it comes up. It always comes up. The longest night's over, and from tonight every night's a little bit shorter than the last one.

Boggle puts the snuffer down. Penny writes on her card. *Nights kept: 15.* Then, under it, smaller: *Twelve nights: 1.*

“The Hunt's out for twelve nights,” she says, when she sees me looking. “In the old stories. That was the first.”

Ambrose stands up, and his knees crack like kindling, and he says, “Porridge,” and that's the end of the Watch.

Whatever was missing from the Roll is still here. Somebody sat up with it. That's all it took.""",
             "Keep this leaf.",
             braid="On the longest night the Academy put out every lamp but the window lights and sat up till the sun came back, and the Hunt went over, and nobody was taken.",
             memories=[
                 memory("lydia-boggle", "the-long-watch.watch.kept",
                        "On the longest night Boggle put out every lamp but the window lights and the Academy kept watch till dawn.",
                        aside="Every candle held. I counted. I always count."),
                 memory("ambrose-trencher", "the-long-watch.watch.porridge",
                        "After the Long Watch Ambrose stood up at sunrise and made porridge for everybody.",
                        aside="My knees went off like kindling. Eat your porridge."),
                 memory("penny-blackletter", "the-long-watch.watch.hunt",
                        "Penny didn't write anything down while the Huntsman was at the window.",
                        aside="First thing in my life I didn't file. I'm not sorry."),
             ]),
    ],
    room="location-great-hall", cast=["lydia-boggle", "ambrose-trencher", "penny-blackletter"],
    report="On the longest night, 21 December, the Academy put out every lamp but the window lights and sat up till the sun came back. The Wild Hunt went over the roofs. One rider stopped at the last lit window in the Great Hall and asked for riddles. Nobody was taken.",
    report_after=dec(22), prompt="Read on, then choose.", tags=("the-long-watch", "ending"))


# MARK: Crossing: Keep Watch — the solstice, quoted in Frost

KEEP_WATCH = crossing(
    "the-long-watch.mission.keep-watch", "Keep Watch",
    """Tonight the whole Academy's putting out every lamp but the window lights and sitting up till the sun comes back. That's the Watch. The Wild Hunt goes over on the longest night, and the old stories say it passes over a house where somebody's awake.

It's the longest night here. If you're in the south of the world, it's your shortest. Keep watch for that one. It's the same watch from the other end of the year.

Tonight, for a while, turn the lights off. Not to sleep. To keep watch. Sit by a window if you've got one. Let your eyes give up and your ears take over. Ten minutes is a watch. An hour's a long one. You don't have to sit up all night. That's the Academy's job, and they've got toffee.

Then tell me what kept watch with you. Something out there, or something in here. The fridge humming. A cat. A streetlight. Somebody asleep in the next room. Me.""",
    "Tonight, turn the lights off for a while and keep watch.",
    "What kept watch with you?",
    "On the longest night my reader put the lights out for a while and kept watch, and told me what kept watch with them.",
    "I'll put it in the margin of the Roll, in Boggle's pencil. Everything that sat up on the longest night goes in the margin.",
    memories=[memory("lydia-boggle", "the-long-watch.watch.reader-watched",
                     "The reader kept watch at home on the longest night.",
                     aside="Two watches. Ours and yours. The dark had plenty to look at.")])


SCENES_WATCH = [THE_LONG_WATCH, KEEP_WATCH]

ATOMS_WATCH = [
    # It's a night: a Reader who opens it on the 21st can finish it on the 22nd.
    scene_atom(THE_LONG_WATCH, "the-watch", dec(21), dec(21), priority="milestone", finish_by=dec(22)),
    crossing_atom(KEEP_WATCH, "the-watch", dec(21), dec(21), dec(24)),
]
