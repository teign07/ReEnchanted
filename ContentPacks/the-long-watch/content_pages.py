"""Dated Pages the Academy hands out in December: four classes, three letters and a notice.

Each one stands alone for a Reader who's never met the teacher or heard of the Hunt: it says
who's talking and what goes over on the long nights, the first time, by showing.
"""

from content_common import PHASE_ROLE, atom, dec


def beat(id, phase, opens, expires, title, body, report, page_type, room=None, cast=(), tag="class"):
    b = {
        "id": id, "phaseID": phase, "role": PHASE_ROLE[phase], "opensOnDay": opens, "expiresAfterDay": expires,
        "title": title, "body": body, "report": report, "isMilestone": False, "pageType": page_type,
        "reportsWhenMissed": False,
    }
    if room:
        b["roomID"] = room
    if cast:
        b["castIDs"] = list(cast)
    b["_tag"] = tag
    return b


# MARK: Classes

BOGGLE = beat(
    "the-long-watch.class.whos-in-the-room", "the-roll", dec(4), dec(8), "Who's in the Room",
    """Professor Boggle teaches noticing, in the Glint Hall. She's the one who says a stair that's been stood on for three hundred years is somebody. She talks to chimneys. She laughs a lot, and she means all of it.

Today she shuts the door and says, “Count everybody in this room.”

So you count. Fourteen students. One professor. Fifteen.

“Wrong,” she says, delighted. “Again.”

You count again. Somebody counts the Glint Hall cat. That's fair. Sixteen.

“Closer,” Boggle says. “Now count the radiator.”

Everybody laughs. She doesn't. She goes and puts her palm flat on the radiator under the window, the old iron one that knocks in the night.

“Thirty winters,” she says. “It's kept this room warm for thirty winters and nobody's ever once said its name. That's somebody. The clock's somebody. It's been fast since before I came and it won't be told. The chair with the short leg. The window that sticks.”

She hands round little white cards. On each one you write a thing in the room, and what it does, and whether it's somebody yet.

“How do you know?” asks a first-year.

“You'd notice if it went,” says Boggle. “That's all. That's the whole test.”

Then she says why it matters this month. On the long nights the Wild Hunt rides over the roofs. Horses and hounds and riders, in the dark. The old stories say it passes over a house where everybody under the roof is known by name, and stops where somebody isn't.

“So we count properly,” she says. “Everybody. The radiator too.”

I counted. Seventeen, with me. Eighteen, with you.""",
    "Professor Boggle taught the Glint Hall to count everybody in a room, the radiator and the clock too.",
    "academyClass", "location-glint-hall", ["lydia-boggle"])

MOMORT = beat(
    "the-long-watch.class.every-way-out", "the-roll", dec(8), dec(11), "Every Way Out",
    """Professor Momort teaches Wayfinding, out in the Momentum Yard. He's tall and quiet and his coat's always got chalk on it. He always knows where the ways out are, wherever he is. He says that's the first thing you learn, and the last thing you forget.

Today he gives everybody a stick of chalk.

“Find every way out of the Yard,” he says. “Mark them. You've got till the bell.”

It's cold. Everybody runs. The gate's easy, and the arch to the Great Hall. Then it gets harder. Somebody finds a drain big enough to crawl through. Somebody finds a gap in the ivy where the wall's come down. Somebody climbs the woodpile and says the roof counts, and Momort says, “Does it come down again?” and they climb down and don't mark it.

At the bell there are eleven chalk arrows.

“Twelve,” says Momort.

Nobody can find the twelfth. He doesn't tell. He just looks at the sky for a while, the way you'd look at a door.

Then he says why. At midwinter the Wild Hunt goes over, horses and hounds and riders in the dark, and the old stories say it takes along whoever it finds out on the road with nobody watching for them. “On the long nights,” he says, “you want to know the ways in. Everybody knows the ways in. Learn the ways out.”

Somebody asks if he's scared of it.

“Of the Hunt?” He brushes the chalk off his coat. “No. A night when something's coming is a night with a story in it. The ones to watch are the nights with nothing in them.”

He says it to nobody, really. Then he sends everybody in for tea.

I counted the arrows on the way in. Eleven. The twelfth way out's still a secret. I think it's the sky.""",
    "Professor Momort set the Momentum Yard to find every way out, and kept the twelfth to himself.",
    "academyClass", "location-momentum-yard", ["professor-kyle-momort"])

PERMANCER = beat(
    "the-long-watch.class.keep-count", "the-lights", dec(15), dec(18), "Keep Count",
    """Professor Permancer teaches Book Jumping, in the Vault of Doors. That's going into a book, properly, all the way in, and coming out again. He says every entrance costs something, and the cost is always paid on the way out.

Today everybody gets a piece of string.

“Tie a knot every time you think an hour's gone,” he says. “Don't look at a clock. There aren't any.” He's taken them all down. There are pale squares on the wall where they were.

Then he reads a story out loud, a long one, and the room goes into it.

It's an old one. Walter Map wrote it down, eight hundred years ago. A king called Herla goes to a faerie wedding under a hill. It's a lovely wedding. He stays three days. When he rides home, nobody knows him. He's been gone two hundred years. The faeries told him not to get down off his horse. One of his men forgets and jumps down, and turns to dust the moment he touches the ground. So Herla doesn't get down. He just keeps riding.

“Some people say he's riding still,” says Permancer. “With the Wild Hunt, on the long nights. Over the roofs, in the dark, with his hounds. He went in for three days and lost count.”

He closes it.

“Knots,” he says.

Everybody holds up their string. Somebody's got two knots. Somebody's got nine. Wicker Eddies, the student who argues with everything, has got none, and says time doesn't apply to him, and Permancer says, “That's what Herla said.”

Then he puts one clock back on the wall. It's been an hour and a half.

“When you go into a book,” he says, “keep count. Somebody at home is.”

My string's got no knots. I don't need any. I've got you, and you went to lunch.""",
    "Professor Permancer taught the Vault of Doors to keep count of time inside a story, with knots on a string.",
    "academyClass", "location-vault-of-doors", ["professor-permancer", "wicker-eddies"])

VELLUM = beat(
    "the-long-watch.class.owed-sleep", "the-twelve-nights", dec(27), dec(30), "Owed Sleep",
    """Dr. Vellum teaches how bodies work, in the Still Room, and she likes things that can be weighed. She said, before the longest night, that sitting up till dawn was bad for everybody. She said it out loud, at supper. Then she sat up anyway.

Today she writes one word on the board. OWED.

“Every hour you didn't sleep,” she says, “is an hour you owe. You don't pay it back all at once. You pay it in bits. That's what this week's for.”

The Watch was the longest night of the year. The whole Academy put the lamps out except the window lights, and sat up in the dark while the Wild Hunt went over the roofs. The old stories say it takes along whoever it finds out on the road with nobody watching for them. So everybody watched. Now everybody's tired.

She hands out cards. On one side it says WENT TO SLEEP and on the other it says WOKE UP. You fill it in every night till the New Year, honestly.

“Honestly,” she says again, looking at Wicker Eddies, who argues with everything and once argued with a thermometer.

“What if I don't sleep?”

“Then write that.” She taps the card. “A number's a number. A blank's a guess.”

Then she says the part nobody expected.

“I was wrong about the Watch,” she says. “Not about the sleep. The sleep's true. But I sat at the west window all night and it was the best I've felt in a year, and I can't measure why, and I'd do it again.”

She writes it on the board, under OWED, in small letters. *Worth it. Unmeasured.*

I don't sleep, so I've filled in my card the honest way. WENT TO SLEEP: never. WOKE UP: always.""",
    "Dr. Vellum taught the Still Room to pay back the sleep the Watch cost, a bit at a time, and said it was worth it.",
    "academyClass", "location-still-room", ["dr-vellum", "wicker-eddies"])


# MARK: Letters

AMBROSE_LETTER = beat(
    "the-long-watch.letter.ambrose", "the-roll", dec(5), dec(9), "From the Kitchens",
    """Reader,

Penny says I've got to write. I'm Ambrose Trencher. I'm the cook. I don't write letters, and I'm not going to start being good at it now.

There's a Roll being taken. You'll have heard. Every soul under the roof, read out and answered. On the long nights the Wild Hunt rides over the roofs, and the old stories say it passes over a house where everybody's known by name. Professor Boggle reads it. I answer for the long table, because somebody has to.

I'll tell you what I know about long nights. Nothing clever. Just this.

Somebody stays up last. In every house. It's usually whoever does the dishes. They go round after everybody's gone up. They check the back door. They put the kettle back on its ring. They look at the window a bit longer than they need to.

That's the watch, that is. Every house has one. Most of them never get thanked for it, and don't want to be.

Find out who it is in yours. Don't make a fuss of them. Just know.

A. Trencher

*P.S. If it's you, put the kettle on for yourself first. Nobody else is going to.*""",
    "Ambrose wrote to the Reader that every house has somebody who stays up last, and to find out who it is.",
    "letter", "location-kitchens", ["ambrose-trencher"], tag="letter")

SERENITY_LETTER = beat(
    "the-long-watch.letter.serenity", "the-lights", dec(17), dec(20), "From the Roof",
    """Hello,

It's Serenity. Serenity Brown. I'm the one who draws maps of a country that isn't real. I'm writing this on the roof, with a blanket round me and the paper on my knee, so if the writing goes sideways that's the wind.

I've been drawing the stars onto my map. The real ones, in the right places, over the country that isn't. It seems only fair. They have to shine on somewhere.

Wicker came up with tea on Tuesday. Wicker Eddies, I mean. He argues with everything, for fun, and he argued with the ladder. Soren came up with tea on Wednesday. Soren Ng draws diagrams instead of saying things, and he'd drawn one of the roof so he wouldn't fall off it. I sent them both down for more. They're very good at tea.

On Monday it's the longest night of the year. Everybody's going to sit up in the Great Hall with the lamps out and the candles in the west windows, because the Wild Hunt rides over on the long nights. The old stories say it takes along whoever's out on the road with nobody watching for them.

I'm going to be up here. On my own. I've decided. I'm taking three mugs.

Don't ask me who the other two are for. I haven't decided that part. I like not having decided. It's the only thing this month that's still mine.

S.

*P.S. Go outside one night this week and find one star you'd put on a map. You don't have to know its name. Neither do I.*""",
    "Serenity wrote from the roof: she's drawing real stars onto her map, and she'll keep the longest night up there with three mugs.",
    "letter", "location-north-staircase", ["serenity-brown", "wicker-eddies", "soren-ng"], tag="letter")

MINSEO_LETTER = beat(
    "the-long-watch.letter.min-seo", "the-twelve-nights", dec(27), dec(30), "Ask the House",
    """Dear Reader,

I'm Min-seo Kim. I'm a student here. I sit with things that people walk past.

I wanted to tell you about the Twelve Nights, in case nobody has. They started on the longest night. They run to New Year's Day. The old stories in Germany and Austria say the Wild Hunt is out all twelve, riding over the roofs in the dark, and that things talk at midwinter if you let them. The animals in the stable, at midnight. The kettle, if you ask me.

Everybody's been asking the house questions. What's your name, are you on the Roll, did you hear the hounds. That's all right. But I've been asking it something else.

What do you need?

The third stair said nothing for a long time. Then I noticed it was dusty at the back, where nobody's broom goes. So I dusted it. It hasn't complained since.

The Kitchens' clock needed winding. The window by Professor Boggle's door needed a bit of paper in the gap. Professor Boggle teaches noticing, and she says the window's been asking for years. The old apple tree needs a visit, but that's New Year's Eve, and everybody's going.

It's a small question. Things don't get asked it much.

Min-seo

*P.S. Ask one thing in your house what it needs. Then do it, if you can.*""",
    "Min-seo wrote that she's been asking the house what it needs, and doing it.",
    "letter", "location-kitchens", ["min-seo-kim", "lydia-boggle"], tag="letter")


# MARK: Notice

RULES = beat(
    "the-long-watch.notice.rules-of-the-watch", "the-lights", dec(18), dec(20), "Rules of the Watch",
    """Penny Blackletter keeps the Academy's records. She found these in the back of the Roll of the House, the long green book Professor Boggle reads from, on a page that had been folded over so long it had a crease like a spine. She's copied them out for the Kitchen door and for me, word for word, with her own notes in brackets.

*THE RULES OF THE WATCH*

*On the longest night every lamp in the house goes out but the ones in the west windows.* (Penny: that's thirty-one candles. She's counted the saucers.)

*Every soul sits up till the sun comes back.* (Sunrise on the twenty-second is at eight minutes past eight.)

*Nobody goes out on the road.* (There isn't a road. Penny's looked. Professor Momort teaches Wayfinding, and he says that isn't the point.)

*If you are called, answer to your name. Only to your name.*

*If something at the window asks you a riddle, you may answer. It is polite. It is also very old.*

*For the Twelve Nights after, hang no washing out of doors.* (Penny's put this one in red.)

At the bottom, in pencil, in a hand nobody knows:

*Keep the light lit. Somebody's out there who used to be in here.*

The Wild Hunt is horses and hounds and riders, going over the roofs on the long nights. The old stories say it takes whoever's out on the road with nobody watching for them. These are the rules for watching.

Penny's put a question mark by the pencil line. I've read it nine times. I don't think it needs one.""",
    "Penny found the old Rules of the Watch folded in the back of the Roll: lamps out but the west windows, nobody on the road, answer only to your name.",
    "bookNotices", "location-great-hall", ["penny-blackletter", "lydia-boggle", "professor-kyle-momort"], tag="notice")

_ALL = [BOGGLE, AMBROSE_LETTER, MOMORT, PERMANCER, SERENITY_LETTER, RULES, VELLUM, MINSEO_LETTER]

BEAT_ATOMS = [
    atom(b["id"], b["title"], "worldEventBeat", "page", b["phaseID"], b["opensOnDay"], b["expiresAfterDay"],
         voice="publicReport" if b["_tag"] == "notice" else "immediate",
         priority="ambient" if b["_tag"] == "notice" else "featured",
         tags=(b["_tag"],))
    for b in _ALL
]

BEATS = [{k: v for k, v in b.items() if k != "_tag"} for b in _ALL]
