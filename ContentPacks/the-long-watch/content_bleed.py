"""The Bleed for December: Penny's articles, and the desk pieces the paper sets itself
(classifieds placed by the Cast, and the Cast's letters to the editor).

The Bleed is Penny Blackletter's newspaper, so its articles are in her voice, not the Book's: she
reports the month as a count, and what went over the roofs as heard, never as seen. Each one
names who people are, for a Reader who's never met the Academy."""

from content_common import EVENT_ID, PACK_ID, atom, dec


def article(id, title, body, phase, start, end, tags=()):
    a = {"id": f"the-long-watch.bleed.{id}", "packID": PACK_ID, "eventID": EVENT_ID, "title": title,
         "byline": "Penny Blackletter", "body": body, "editionKinds": ["morning", "evening"],
         "tags": [EVENT_ID] + list(tags)}
    return a, atom(a["id"], title, "bleedArticle", "bleedArticle", phase, start, end,
                   voice="publicReport", tags=("monthly-bleed",) + tuple(tags))


_ARTICLES = [
    article("the-roll", "The Roll of the House Is Taken",
            """On Thursday evening Professor Lydia Boggle, who teaches the Art of the Glint, read the Roll of the House in the Great Hall at the Headmistress's request. Every student, every member of staff, and Mr Ambrose Trencher, the cook, answered to their names.

The Roll also includes things. Professor Boggle read out the long table in the Kitchens, the owl lectern, the third stair on the north staircase and the clock in the Stacks, which is eleven minutes slow. Each was answered for. This correspondent answered for the clock.

Professor Boggle says the custom is older than the Academy. It is taken before midwinter, so that the house knows who is in it. Asked why the house needs to know, she said, “Because of what goes over.” Asked what goes over, she turned a page.""",
            "the-roll", dec(3), dec(6)),
    article("over-the-roofs", "Something Heard Over the Roofs",
            """At about eleven on Sunday night a sound was heard passing over the Academy from east to west, very high, like a great many dogs calling. It lasted under a minute. Nothing was seen.

Gwendolyn Mythwright, who studies impossible animals, identified the sound as the Gabriel hounds, said in the north of England to be the hounds of the Wild Hunt, heard and never seen. This correspondent identified it as pink-footed geese, which fly at night in winter and call to keep together.

Miss Mythwright has filed it under both. The Bleed records both. A card has been pinned to the Kitchen door to count the nights the house keeps a light in, until the longest one. It currently reads: Nights kept, 0.""",
            "the-roll", dec(7), dec(10)),
    article("recap-week-one", "The First Week, Counted",
            """For those catching up: before midwinter Professor Boggle read the Roll of the House in the Great Hall. It lists every soul under the Academy's roof, and every thing that has become somebody, and each is answered for. The old custom is that the Wild Hunt, which rides at midwinter, passes over a house where everybody inside is known by name.

On Sunday night something was heard over the roofs, very high. Hounds or geese. It has been filed under both.

There is now a card on the Kitchen door. It counts the nights until the longest one, the twenty-first.""",
            "the-roll", dec(8), dec(11), ("weekly-recap",)),
    article("thirty-two", "Thirty-One Candles, Thirty-Two Lights",
            """On St Lucy's Day, the thirteenth, this correspondent put a candle in a saucer on every west-facing sill in the Academy for the Bleed's count of lit windows. St Lucy's Day was the shortest day in England until the calendar changed in 1752.

Thirty-one candles were lit. Thirty-two windows were counted.

The thirty-second was the Headmistress's window, at the top of the east tower, which does not face west. The Bleed did not light it. Nobody has said that they lit it. It has been filed as Unattributed.

The Kitchen door card now reads: Nights kept, 7.""",
            "the-lights", dec(13), dec(16)),
    article("recap-week-two", "One Short",
            """For those catching up: before midwinter Professor Boggle read out the Roll of the House, every name under the Academy's roof, so that the Wild Hunt would pass the Academy over on the long nights. Everybody answered.

On the ninth Professor Boggle took the Roll again, alone, room by room, and found the house one short. She has counted the chairs, the beds, the coats on the pegs, and the pegs.

Candles have been put in every west window. The longest night is the twenty-first. The Academy intends to sit up through it.""",
            "the-lights", dec(15), dec(19), ("weekly-recap",)),
    article("cold-chalk", "A Riddle in Cold Chalk",
            """On Thursday morning a riddle was found on the menu board by the Kitchen door, below the word Porridge. It reads: What goes over every house and stops at one?

The writing is tall, slanted and old-fashioned, and matches nobody's at the Academy. The chalk was cold to the touch at breakfast, well after the Kitchens were warm. Pippa Pilcrow states that she would never make a question mark that badly.

Mr Trencher, the cook, has asked that it not be rubbed off. “You don't rub off a question,” he said. It has not been rubbed off. The Bleed has not been able to answer it.""",
            "the-lights", dec(17), dec(20)),
    article("the-watch", "The Long Watch: Every Candle Held",
            """On Monday the twenty-first, the longest night of the year, the Academy put out every lamp except the candles in the west windows and sat up in the Great Hall until sunrise at eight minutes past eight. This is called the Watch.

At about one in the morning a great many horses and hounds were heard passing over the roof. The candles all leaned towards the door at once. One horse was heard coming down into the courtyard and along the west wall to the last window. A rider was seen there. He asked for riddles. Nobody was taken.

In the morning there was one set of hoofprints in the frost. They have been measured. The Kitchen card now reads: Nights kept, 15. Twelve nights, 1.""",
            "the-twelve-nights", dec(22), dec(25)),
    article("recap-week-three", "The Twelve Nights",
            """For those catching up: on the longest night, the twenty-first, the Academy sat up in the dark with candles in the west windows while the Wild Hunt went over the roofs. One rider stopped at the last window and asked for riddles through the glass. Nobody was taken.

These are now the Twelve Nights, from the longest night to New Year's Day. Folklore says the Hunt is abroad for all twelve, and that washing should not be hung out. None has been, except one sock.

A riddle in cold chalk appears on the Kitchens' menu board every morning. The Bleed prints each answer when it is found.""",
            "the-twelve-nights", dec(28), dec(30), ("weekly-recap",)),
    article("forfeits", "Forfeits Settled, Mostly",
            """Forfeits were played in the Great Hall after Christmas, run by Wicker Eddies, a student who keeps a ledger. Whoever loses does whatever the winner says.

Professor Mook, who keeps the Academy's dictionary, said the word literally in its new meaning and then withdrew it. Pippa Pilcrow spoke for an hour in full stops. Mr Trencher was required to sit down and be brought a plate, and managed it on the third attempt.

Mr Eddies did not pay any of his own. He has nine saved. He says they will be paid at the wassail on New Year's Eve, under the oldest apple tree in the orchard. The Bleed will attend.""",
            "the-twelve-nights", dec(27), dec(30)),
    article("recap-week-four", "Before the Wassail",
            """For those catching up: the Academy took the Roll of the House before midwinter and sat up through the longest night with candles in the windows. The Wild Hunt went over. Nobody was taken. A riddle in cold chalk has turned up on the Kitchens' board every morning since.

Tonight, New Year's Eve, the Academy wassails the oldest apple tree in the orchard. Wassail means be well. Toast goes in the branches for the robins, hot apple on the roots, and everybody makes as much noise as they can.

Bring a cup. Bring a saucepan.""",
            "the-twelve-nights", dec(31), dec(31), ("weekly-recap",)),
]

BLEED_ARTICLES = [a for a, _ in _ARTICLES]
BLEED_ATOMS = [m for _, m in _ARTICLES]


# MARK: Desk pieces. The paper sets these itself; they need no manifest atom.

def classified(id, ad, reply, from_day=0):
    return {"id": f"the-long-watch.classified.{id}", "packID": PACK_ID, "eventID": EVENT_ID, "title": "Classified",
            "byline": "", "body": ad, "reply": reply, "editionKinds": ["morning", "evening"],
            "tags": [EVENT_ID, "classified", f"from-day:{from_day}"]}


def letter(id, slug, cue, signature, text, from_day=0):
    return {"id": f"the-long-watch.letter.{id}", "packID": PACK_ID, "eventID": EVENT_ID, "title": "Letter",
            "byline": signature, "body": text, "editionKinds": ["morning", "evening"],
            "tags": [EVENT_ID, "cast-letter", f"cast:{slug}", f"cue:{cue}", f"from-day:{from_day}"]}


CLASSIFIEDS = [
    classified("keys", "LOST: Three keys. They don't fit anything. If found, please don't try them in anything. Prof. L. Boggle.",
               "REPLY TO THE KEYS NOTICE: Found in Professor Boggle's other pocket. They still don't fit anything. She's keeping them.", dec(2)),
    classified("lectern", "NOTICE: The owl lectern in the Great Hall is not a coat stand. It's on the Roll now. Prof. L. Boggle.",
               "REPLY TO THE LECTERN NOTICE: The coats have been moved. The lectern looks pleased. Professor Boggle says it does.", dec(4)),
    classified("draught", "WANTED: A name for the draught in the Great Hall. Forty already tried. Not Bartholomew. W. E.",
               "REPLY TO THE DRAUGHT NOTICE: The draught has not answered. It has been seen in the Stacks, lifting index cards.", dec(10)),
    classified("saucers", "WANTED: Saucers. Any saucer. Chipped is fine. Chipped is better. P. Blackletter.",
               "REPLY TO THE SAUCERS NOTICE: Forty-one saucers received. Ms Blackletter needed thirty-one. She's kept the rest in case.", dec(11)),
    classified("riddle", "NOTICE: Do not rub off the riddle on the Kitchens' board. It isn't yours. A. Trencher.",
               "REPLY TO THE RIDDLE NOTICE: It hasn't been rubbed off. Somebody's drawn a small frown beside it. Mr Trencher suspects Miss Pilcrow.", dec(17)),
    classified("toffee", "WANTED: Toffee, for the Watch on the 21st. Any amount. Bring it to the Great Hall. Don't eat it first.",
               "REPLY TO THE TOFFEE NOTICE: Four tins received, and one bag already opened. Mr Eddies has been asked to explain the bag.", dec(15)),
    classified("blankets", "OFFERED: Blankets, for anybody sitting up on the 21st. Collect from the Kitchens. Bring them back. A. T.",
               "REPLY TO THE BLANKETS NOTICE: Every blanket went out. Every blanket came back, folded. One came back folded better than it went.", dec(16)),
    classified("debt", "NOTICE: A night without sleep is a debt. Please pay it on the 22nd. Dr. Vellum, the Still Room.",
               "REPLY TO THE DEBT NOTICE: The 22nd was observed as a day of sleep by most of the Academy. Dr. Vellum has the figures.", dec(19)),
    classified("washing", "NOTICE: Please don't hang washing in the yard till New Year's Day. It's only folklore. G. Mythwright.",
               "REPLY TO THE WASHING NOTICE: None has been hung. Except one sock. See below.", dec(22)),
    classified("sock", "LOST: One sock, left, grey, from the washing line in the yard. W. Eddies. (Not a fox.)",
               "REPLY TO THE SOCK NOTICE: Not found. Mr Eddies is wearing the right one on its own. Miss Mythwright has filed it under both.", dec(24)),
    classified("witness", "WANTED: A witness for the stable at midnight on Christmas Eve. Must be ready to disagree. G. Mythwright.",
               "REPLY TO THE WITNESS NOTICE: One witness came. He disagreed. The matter is filed under both.", dec(21)),
    classified("forfeits", "NOTICE: Forfeits are owed till paid. They don't run out. They don't earn interest. W. E., the ledger.",
               "REPLY TO THE FORFEITS NOTICE: Nine forfeits are still owed by W. E. himself. He says he's saving them.", dec(26)),
    classified("cups", "WANTED: Cups, for the wassail on New Year's Eve. Any cup. A. Trencher.",
               "REPLY TO THE CUPS NOTICE: Sixty received. Mr Trencher counted the Headmistress's twice. The Headmistress hasn't said anything.", dec(28)),
]

CAST_LETTERS = [
    letter("boggle-quiet", "lydia-boggle", "quiet", "Prof. L. Boggle, the owl lectern",
           "I read your front page out loud to the lectern. It liked {possessive} {weekday}. Who else lives in your house, apart from you? Put them on your Roll."),
    letter("boggle-photo", "lydia-boggle", "photo", "Prof. L. Boggle, the owl lectern",
           "That photograph. Count what's in it that isn't a person. Every one of those is on somebody's Roll, whether they know it or not."),
    letter("boggle-word", "lydia-boggle", "word", "Prof. L. Boggle, the owl lectern",
           "“{word}”. That's a word a house would answer to. I'd put it on a Roll."),
    letter("penny-quiet", "penny-blackletter", "quiet", "P. Blackletter, the Kitchen door",
           "Your {weekday} is noted. I've added it to the count. It's the house's count, so it's yours as well."),
    letter("penny-sky", "penny-blackletter", "sky", "P. Blackletter, the Kitchen door",
           "{Sky}, recorded. I put it on the card under the nights. Weather counts as a witness."),
    letter("ambrose-quiet", "ambrose-trencher", "quiet", "A. Trencher, the Kitchens",
           "Read your front page by the range at four o'clock, in the dark. {possessive} {weekday} sounds long. Did somebody sit up with it? Somebody should've."),
    letter("ambrose-handmade", "ambrose-trencher", "handmade", "A. Trencher, the Kitchens",
           "A page made by hand, in the long nights? Good. Hands want something to do in the dark. Mine make porridge."),
    letter("gwendolyn-sky", "gwendolyn-mythwright", "sky", "G. Mythwright, the roof",
           "{Sky}? I was out in it. Something went over. I've filed it under both."),
    letter("gwendolyn-quoted", "gwendolyn-mythwright", "quoted", "G. Mythwright, the roof",
           "I've copied your quotation onto a card and filed it. Under both, obviously. Most things are two things."),
    letter("vellum-quiet", "dr-vellum", "quiet", "Dr. Vellum, the Still Room",
           "Did {subject} sleep on {weekday}? I'm asking for the figures. Also because it matters."),
    letter("wicker-dispatch", "wicker-eddies", "dispatch", "W. Eddies, the ledger",
           "You did the dare. I've written it in the ledger as paid. I've written mine in as owed. That's a strategy.", dec(16)),
    letter("wicker-unfiled", "wicker-eddies", "unfiled", "W. Eddies, the ledger",
           "Nothing in the paper from you today. Fine. I've put you down as owing one forfeit. No interest. Forfeits keep."),
    letter("pippa-quoted", "pippa-pilcrow", "quoted", "P. Pilcrow, the menu board",
           "I read your quotation and I moved one comma in it and you'll never find which one and that's the riddle"),
    letter("serenity-braid", "serenity-brown", "braid", "S. Brown, the roof, very late",
           "“{braid}”. I've drawn it onto my map as a road. It goes off the edge of the paper. Most good ones do."),
    letter("momort-unfiled", "professor-kyle-momort", "unfiled", "Prof. K. Momort, by the nearest way out",
           "A quiet day. Nothing happened. Careful of those. A night with nothing in it is the one to be afraid of."),
    letter("stonebrook-quiet", "professor-cedric-stonebrook", "quiet", "Prof. C. Stonebrook, the Still Room",
           "I read {possessive} {weekday} with the lamps out. You can hear a page better in the dark.", dec(19)),
]

DESK_PIECES = CLASSIFIEDS + CAST_LETTERS
