"""The month itself: calendar, phases, the Academy map, pulses, the packet, the Record and the
catch-up ladder. Live day 0 is Tuesday 1 December 2026; the solstice is live day 20.

Story bible: docs/december-the-long-watch.md."""

from content_common import EVENT_ID, dec


def stage(cast, room, note, from_day=None, through_day=None, from_hour=None, until_hour=None, name=None):
    s = {"castID": cast, "roomID": room, "note": note}
    if name:
        s["name"] = name
    for key, value in (("fromDay", from_day), ("throughDay", through_day),
                       ("fromHour", from_hour), ("untilHour", until_hour)):
        if value is not None:
            s[key] = value
    return s


def room_note(room, note, from_day=None, through_day=None):
    n = {"roomID": room, "note": note}
    if from_day is not None:
        n["fromDay"] = from_day
    if through_day is not None:
        n["throughDay"] = through_day
    return n


def pulse(id, text, tender):
    return {"id": id, "text": text, "tender": tender}


PHASES = [
    {
        "id": "the-roll",
        "title": "The Roll of the House",
        "startsAtProgress": 0.0,
        "role": "setup",
        "intensity": 1,
        "lexicalRules": [],
        "scene": "It's December. The dark comes at four now and stays till eight. Professor Boggle's "
                 "found a long green book with every name in the Academy in it, and she's going to read "
                 "them all out loud. I'm going to listen very hard.",
        "packetLine": "December opens with the Roll of the House. Professor Lydia Boggle reads out every soul "
                      "under the Academy's roof, and every thing that's become somebody (a stair, a clock, the "
                      "long table), and each one answers Here. In the old stories the Wild Hunt rides at "
                      "midwinter and passes over a house where everybody's known by name. Penny's card on the "
                      "Kitchen door counts the nights the house keeps a light in. Never say the Reader answered "
                      "the Roll unless a receipt says so.",
        "staging": [
            stage("lydia-boggle", "location-great-hall",
                  "Professor Boggle's at the owl lectern with a long green book. She's reading names to herself, "
                  "under her breath, to get them right.",
                  through_day=dec(3), from_hour=16, until_hour=21),
            stage("ambrose-trencher", "location-kitchens",
                  "Ambrose lights the candle stub on the west sill at dusk. He doesn't say who it's for.",
                  from_hour=15, until_hour=23),
            stage("gwendolyn-mythwright", "location-north-staircase",
                  "Gwendolyn's up the top of the north stairs by the skylight, in her dressing gown, with a "
                  "notebook. She says she's listening.",
                  from_day=dec(6), through_day=dec(8), from_hour=20, until_hour=24),
            stage("penny-blackletter", "location-kitchens",
                  "Penny's checking the card on the Kitchen door. She checks it every morning, before porridge.",
                  from_day=dec(7), from_hour=7, until_hour=8),
            stage("lydia-boggle", "location-kitchens",
                  "Professor Boggle's at the long table with the green book open and her coat still on. She's counting.",
                  from_day=dec(9), through_day=dec(9), from_hour=6, until_hour=9),
            stage("wicker-eddies", "location-great-hall",
                  "Wicker's lying on the Great Hall floor in the draught with his arms out, trying names on it.",
                  from_day=dec(10), through_day=dec(11), from_hour=15, until_hour=18),
        ],
        "roomNotes": [
            room_note("location-great-hall", "There's a book on the owl lectern. Nobody's to touch it till Thursday.",
                      through_day=dec(3)),
            room_note("location-great-hall", "The owl lectern's got the green book on it, shut. Everybody answered.",
                      from_day=dec(4)),
            room_note("location-north-staircase", "The third stair complains when you stand on it. It's always done "
                      "that. It's doing it more this week.", from_day=dec(3)),
            room_note("location-kitchens", "A card on the Kitchen door, in Penny's square writing: Nights kept.",
                      from_day=dec(7)),
        ],
        "pulses": [
            pulse("lw-dark-at-four",
                  "It was dark at four o'clock today. Ambrose looked at the window and said somebody'll have to sit up with that.",
                  "It got dark early today. Ambrose lit the lamps before tea."),
            pulse("lw-lectern",
                  "Somebody's polished the owl lectern in the Great Hall till its eyes shine. Nobody uses the owl lectern.",
                  "The old owl lectern in the Great Hall has been polished."),
            pulse("lw-green-book",
                  "Professor Boggle carries a long green book about with her now. It smells of lamp oil and mouse.",
                  "Professor Boggle has an old green book she keeps with her."),
            pulse("lw-third-stair",
                  "The third stair on the north staircase got a Here at the Roll. Some of the first-years step over it now.",
                  "The third stair on the north staircase creaks. Some of the first-years step over it."),
            pulse("lw-candle",
                  "There's a candle stub burning on the Kitchens' west sill every night. Penny writes down that it's lit.",
                  "There's a candle in the Kitchens' west window at night."),
            pulse("lw-geese",
                  "Something went over the roofs on Sunday night, very high, calling. Penny says geese. Gwendolyn says both.",
                  "Geese went over the Academy in the night, calling to each other."),
            pulse("lw-nights-kept",
                  "Penny's card on the Kitchen door says how many nights the house has kept a light in. It's going up.",
                  "There's a card on the Kitchen door counting the nights."),
        ],
    },
    {
        "id": "the-lights",
        "title": "The Lights",
        "startsAtProgress": dec(12) / 31,
        "role": "buildup",
        "intensity": 2,
        "lexicalRules": [],
        "scene": "The Roll's come out one short. Everybody's counting, and the nights keep getting longer, "
                 "and there are candles going into the windows one by one. Something's coming at midwinter. "
                 "I can hear it a long way off.",
        "packetLine": "The Roll of the House came out one short, and the Academy is making ready for the longest "
                      "night: everybody's own roll, a light in every west window, riddles at the range, Penny's card "
                      "counting the nights. "
                      "On St Lucy's Day, 13 December, the old shortest day, the candles go in. Something's coming at "
                      "midwinter. Don't say what it is, and never name the Huntsman.",
    },
    {
        "id": "the-watch",
        "title": "The Long Watch",
        "startsAtProgress": dec(21) / 31,
        "role": "climax",
        "intensity": 3,
        "lexicalRules": [],
        "scene": "It's the longest night. Every lamp in the Academy is out except the ones in the windows, "
                 "and everybody's sitting up. It's very dark. I'm not going to pretend it isn't.",
        "packetLine": "The solstice, Monday 21 December, the longest night. The Academy puts every lamp out but "
                      "the window lights and sits up till the sun comes. Thorne's window in the east tower is lit "
                      "all night. Never say what the Reader did on the Watch unless a receipt says so. The Hunt never "
                      "takes anybody.",
    },
    {
        "id": "the-twelve-nights",
        "title": "The Twelve Nights",
        "startsAtProgress": dec(22) / 31,
        "role": "aftermath",
        "intensity": 2,
        "lexicalRules": [],
        "scene": "The sun came up. Everybody's still here. Now it's the Twelve Nights, when things are allowed "
                 "to talk, and every morning there's a new riddle chalked on Ambrose's board in a hand nobody "
                 "knows.",
        "packetLine": "The Watch is over and the sun came back. These are the Twelve Nights, 21 December to 1 "
                      "January, when the old stories say the Hunt's abroad and things in a house can talk. Every "
                      "morning a riddle turns up in cold chalk on Ambrose's menu board. Christmas, forfeits after it, "
                      "and the wassail on New Year's Eve. Never invent what the Reader's house said.",
    },
]

PACKET = {
    "logline": "At midwinter the Wild Hunt rides, and it takes whoever's out on the road with nobody watching "
               "for them. The Academy takes the Roll of the House and sits up through the longest night.",
    "atmosphere": "Long dark, candles in the windows, frost, riddles by the range, and something very high up, "
                  "calling.",
    "storyInstruction": "Use only committed authored scenes and truthful reports. A phase's date isn't proof the "
                        "Reader attended or chose anything. The Huntsman is never named, by anyone. The Hunt never "
                        "takes anybody. Never settle what Headmistress Thorne knows. Never settle who Serenity "
                        "Brown cares for.",
    "classInstruction": "Classes this month can touch the dark, the stars, keeping watch, names, and riddles. Leave "
                        "the Hunt out unless the class beat names it.",
    "letterInstruction": "Letters this month are written by candlelight and say so. Never invent what goes over at "
                         "night.",
    "monthlyEditionLine": "Before midwinter the Academy took the Roll of the House, and on the longest night it put "
                          "out every lamp but the window lights and sat up.",
    "bleedInstruction": "Penny reports the month as a count: nights kept, candles lit, names on the Roll. She "
                        "records what was heard over the roofs as heard, never as seen.",
    "radioInstruction": "The stations are playing long-night things this month: candles, frost, the road home in "
                        "the dark.",
    "widgetWhisperLine": "It's dark early. Put a light in the window.",
    "bookOfYouInstruction": "If the Reader noticed the dark, a light, a name, or something at night today, that's "
                            "this month's thread. Never invent a night they didn't keep.",
    "fieldworkPrompt": "If you noticed something in the dark today, give me a sentence about it.",
    "fieldworkPlaceholder": "Tonight, after dark…",
    "fieldworkRewardLine": "Kept. Penny's put it on the count.",
}

# MARK: The later phases' Academy

PHASES[1].update({
    "staging": [
        stage("lydia-boggle", "location-glint-hall",
              "Professor Boggle's handing out blank cards, one for every student's own house. She says every house takes its own Roll.",
              through_day=dec(13), from_hour=9, until_hour=16),
        stage("penny-blackletter", "location-great-hall",
              "Penny's going down the west windows with a stack of saucers and a box of matches in her teeth.",
              from_day=dec(13), through_day=dec(13), from_hour=15, until_hour=18),
        stage("serenity-brown", "location-north-staircase",
              "Serenity's at the top of the north stairs with her map and a silver pen, drawing stars onto it.",
              from_hour=20, until_hour=24),
        stage("ambrose-trencher", "location-kitchens",
              "The Kitchens are full at eleven at night. Ambrose says riddles are what long nights are for.",
              from_day=dec(16), from_hour=21, until_hour=24),
        stage("professor-cedric-stonebrook", "location-still-room",
              "Professor Stonebrook's in the Still Room with every lamp out. Come in quietly.",
              from_day=dec(20), from_hour=18, until_hour=22),
        stage("professor-kyle-momort", "location-great-hall",
              "Professor Momort's chalking arrows on the flagstones to every way out of the Great Hall.",
              from_day=dec(20), from_hour=16, until_hour=20),
    ],
    "roomNotes": [
        room_note("location-great-hall", "A candle in a saucer on every west sill. Penny's counting them.", from_day=dec(13)),
        room_note("location-headmistress-tower", "The Headmistress's window's lit at night. Penny counted it. Nobody lit it.",
                  from_day=dec(13)),
        room_note("location-kitchens", "There's a riddle on the menu board in cold chalk. Don't rub it off.", from_day=dec(17)),
        room_note("location-still-room", "No windows. That's the point of it this week.", from_day=dec(20)),
    ],
    "pulses": [
        pulse("lw-own-roll",
              "Professor Boggle's given everybody a blank card for their own house. Who lives there that isn't a person?",
              "Professor Boggle's handed out blank cards for everybody's own house."),
        pulse("lw-lucy",
              "Penny lit a candle in every west window for St Lucy's Day. She lit thirty-one and counted thirty-two.",
              "There's a candle in every west window of the Academy now."),
        pulse("lw-headmistress-window",
              "The Headmistress's window in the east tower is lit every night. Nobody's seen her light it.",
              "The light in the Headmistress's window stays on late."),
        pulse("lw-cold-chalk",
              "Somebody wrote a riddle on Ambrose's menu board in the night, in chalk so cold it hurts to touch.",
              "There's a riddle chalked on the Kitchens' menu board."),
        pulse("lw-nobody-sleeps",
              "Nobody can settle. People yawn at six and are wide awake at eleven, and the Kitchens are full of riddles.",
              "People are staying up late in the Kitchens, asking each other riddles."),
        pulse("lw-stars",
              "Serenity's drawing the solstice stars onto her map of a country that isn't real, in silver pen.",
              "Serenity's drawing stars onto her map."),
        pulse("lw-arrows",
              "There are chalk arrows on the Great Hall flagstones pointing to every way out. Momort won't say why.",
              "Somebody's chalked arrows on the Great Hall floor."),
        pulse("lw-tomorrow",
              "Penny's card on the Kitchen door says Nights kept: 14. Under it: Tomorrow, the long one.",
              "Penny's card on the Kitchen door says the long night is tomorrow."),
    ],
})

PHASES[2].update({
    "staging": [
        stage("lydia-boggle", "location-great-hall",
              "Professor Boggle's putting the lamps out one by one with a brass snuffer on a long pole.",
              from_hour=15, until_hour=24),
        stage("ambrose-trencher", "location-great-hall",
              "Ambrose is at the west window with a blanket and a flask. He's not going anywhere till morning.",
              from_hour=15, until_hour=24),
        stage("penny-blackletter", "location-great-hall",
              "Penny's lit every candle in the west row. She's counting under her breath.", from_hour=15, until_hour=24),
    ],
    "closedRoomIDs": [],
    "roomNotes": [
        room_note("location-great-hall", "Every lamp's out but the window lights. The Watch has started. Sit down and keep it."),
        room_note("location-headmistress-tower", "The Headmistress's window is lit. It's the only lit window on the east side."),
        room_note("location-kitchens", "The range is banked. Everybody's upstairs in the Great Hall tonight."),
    ],
    "borrowedRooms": [
        {
            "id": "borrowed-the-road",
            "name": "The Road",
            "note": "Outside the west windows tonight there's a road that isn't usually there, white with frost, going "
                    "both ways further than you can see. Don't go out on it. Watch it from inside.",
            "x": 0.31, "y": 0.535, "width": 0.16, "height": 0.03, "form": "corridor",
            "joins": [{"roomID": "location-great-hall", "kind": "path"}],
            "fromDay": dec(21), "throughDay": dec(21),
        }
    ],
    "pulses": [
        pulse("lw-solstice",
              "It's the longest night of the year. The sun goes down at a quarter to four and doesn't come up till eight.",
              "It's the shortest day of the year. It'll be dark early."),
        pulse("lw-lamps-out",
              "Tonight every lamp in the Academy goes out except the candles in the windows, and everybody sits up.",
              "Tonight the Academy's sitting up with the candles in the windows."),
        pulse("lw-toffee",
              "Somebody's bringing toffee to the Watch. Ambrose has made a flask of something hot for every bench.",
              "There'll be toffee and hot drinks for the Watch tonight."),
        pulse("lw-fifteen",
              "Penny's card on the Kitchen door says Nights kept: 15. Tonight's the long one.",
              "Penny's card on the Kitchen door says tonight's the long one."),
        pulse("lw-slates",
              "The slates on the Great Hall roof rattled in the night. The candles leaned all at once towards the door.",
              "The candles flickered in the night, all together."),
    ],
})

PHASES[3].update({
    "staging": [
        stage("gwendolyn-mythwright", "location-open-field-gate",
              "Gwendolyn's out in the frost with Penny and a ruler, measuring hoofprints.",
              through_day=dec(22), from_hour=7, until_hour=10),
        stage("ambrose-trencher", "location-kitchens",
              "Ambrose is making porridge. Then he's making it again.", through_day=dec(23), from_hour=6, until_hour=11),
        stage("gwendolyn-mythwright", "location-open-field-gate",
              "Gwendolyn's in the stable with a lantern and a notebook. She's waiting for midnight.",
              from_day=dec(24), through_day=dec(24), from_hour=22, until_hour=24),
        stage("wicker-eddies", "location-great-hall",
              "Wicker's standing on a table banging a saucepan lid. Forfeits. Nobody's safe.",
              from_day=dec(26), through_day=dec(26), from_hour=16, until_hour=22),
        stage("lydia-boggle", "location-great-hall",
              "Professor Boggle's doing the chimneys. She talks to each one before she sweeps it.",
              from_day=dec(27), through_day=dec(27), from_hour=10, until_hour=15),
        stage("ambrose-trencher", "location-walled-garden",
              "Ambrose is out by the oldest apple tree with a great wooden bowl of hot spiced apple. Bring a cup.",
              from_day=dec(31), from_hour=19, until_hour=24),
    ],
    "borrowedRooms": [
        {
            "id": "borrowed-the-road",
            "name": "The Road",
            "note": "The road outside the west windows hasn't gone yet. The old stories say it stays for the Twelve "
                    "Nights, while the Hunt's abroad. Nobody walks on it. The washing stays in.",
            "x": 0.31, "y": 0.535, "width": 0.16, "height": 0.03, "form": "corridor",
            "joins": [{"roomID": "location-great-hall", "kind": "path"}],
            "fromDay": dec(22), "throughDay": dec(31),
        }
    ],
    "roomNotes": [
        room_note("location-kitchens", "A new riddle on the menu board every morning, in cold chalk. Nobody's rubbed one off yet."),
        room_note("location-open-field-gate", "One set of hoofprints in the frost, right along the west wall.",
                  through_day=dec(23)),
        room_note("location-walled-garden", "The washing line's empty. It's the Twelve Nights. Nobody's hanging anything out."),
        room_note("location-walled-garden", "Wassail tonight at the oldest apple tree. Lanterns, cups, and as much noise as you can make.",
                  from_day=dec(31)),
    ],
    "pulses": [
        pulse("lw-hoofprints",
              "There are hoofprints in the courtyard frost, right along the west wall, to the last window in the row.",
              "There was a hard frost last night. The courtyard's white."),
        pulse("lw-chalk-every-morning",
              "Every morning there's a new riddle on Ambrose's menu board, in the same cold hand. Nobody says whose.",
              "There's a new riddle on the Kitchens' menu board most mornings."),
        pulse("lw-washing",
              "Nobody's hung any washing out since the longest night. Wicker hung out one sock to see, and it went.",
              "The washing's drying indoors this week."),
        pulse("lw-things-talk",
              "Gwendolyn says things talk in the Twelve Nights. She's never seen why it'd stop at animals.",
              "Gwendolyn says the Twelve Nights are when things can talk."),
        pulse("lw-long-table",
              "The long table's laid end to end for anybody who's here. Ambrose has set places for some who aren't.",
              "The long table in the Great Hall is laid for everybody."),
        pulse("lw-paper-crowns",
              "Half the Academy's lying on benches in paper crowns making small noises. Wicker's got a ledger of forfeits.",
              "There are paper crowns everywhere this week."),
        pulse("lw-next-winter",
              "Penny's started a card for next winter already. It just says Next winter and a lot of space.",
              "Penny's started a card for next winter."),
        pulse("lw-cups",
              "Ambrose is counting cups for the wassail on New Year's Eve. He's counted the Headmistress's twice.",
              "Ambrose is getting cups ready for the wassail."),
    ],
})

RESIDUE = {
    "staging": [
        stage("ambrose-trencher", "location-kitchens",
              "Ambrose has put the second chair back by the range, facing the window. It's still dark at four.",
              from_hour=5, until_hour=22),
        stage("penny-blackletter", "location-kitchens",
              "Penny's taken her card off the Kitchen door. She's filing it under December.", from_hour=7, until_hour=9),
    ],
    "roomNotes": [
        room_note("location-kitchens", "The menu board just says Porridge. The last riddle's been rubbed off. It was answered."),
        room_note("location-great-hall", "The green book's away on the dresser till next winter. The owl lectern's empty again."),
    ],
}


def entry(id, title, account, on_day, known_from_day=None):
    e = {"id": f"the-long-watch.record.{id}", "title": title, "account": account, "onDay": on_day}
    if known_from_day is not None:
        e["knownFromDay"] = known_from_day
    return e


RECORD = {
    "outcomeTitle": "Every Candle Held",
    "historySentence": "Before midwinter the Academy took the Roll of the House, and on the longest night it put out "
                       "every lamp but the window lights and sat up till the sun came back; the Hunt went over, and "
                       "nobody was taken.",
    "entries": [
        entry("dark-at-four", "Dark at four",
              "On the first of December it was dark in the Kitchens by four o'clock, and Ambrose Trencher said that "
              "somebody would have to sit up with it.", dec(1), dec(1)),
        entry("the-roll", "The Roll of the House",
              "On the third of December Professor Lydia Boggle read the Roll of the House in the Great Hall, at the "
              "Headmistress's asking: every soul under the Academy's roof, and every thing that had become somebody. "
              "Each one was answered for.", dec(3), dec(3)),
        entry("the-hounds", "Gabriel hounds",
              "On the night of the sixth something went over the Academy very high up, calling. Gwendolyn Mythwright "
              "filed it as the Gabriel hounds and Penny Blackletter as pink-footed geese. In the morning Penny pinned a "
              "card to the Kitchen door: Nights kept: 0.", dec(6), dec(7)),
        entry("one-short", "One short",
              "On the ninth Professor Boggle told Ambrose Trencher that she had taken the Roll again, room by room, and "
              "the house still came out one short.", dec(9), dec(9)),
        entry("the-draught", "The draught",
              "Wicker Eddies tried about forty names on the draught in the Great Hall so it could go on the Roll. It "
              "answered to none of them.", dec(10), dec(10)),
        entry("own-roll", "Everybody's own Roll",
              "On the twelfth Professor Boggle left every student a blank roll card for their own house: who lives "
              "there that isn't a person?", dec(12), dec(12)),
        entry("lucy-light", "Lucy Light",
              "On St Lucy's Day Penny Blackletter put a candle in every west window of the Academy for the Bleed's count. "
              "She lit thirty-one and counted thirty-two. The thirty-second was the Headmistress's.", dec(13), dec(13)),
        entry("cold-chalk", "Cold chalk",
              "After a long night of riddles in the Kitchens, a riddle turned up on Ambrose Trencher's menu board in "
              "chalk that was cold to the touch, in a hand nobody knew: what goes over every house and stops at one?",
              dec(17), dec(17)),
        entry("night-before", "The night before",
              "On the twentieth Professor Stonebrook taught the Watch in the Still Room with every lamp out, and Dr. "
              "Vellum agreed to sit up though a night without sleep is a debt.", dec(20), dec(20)),
        entry("the-watch", "The Long Watch",
              "On the longest night, the twenty-first, the Academy put out every lamp but the window lights and sat up "
              "till the sun came back. The Wild Hunt went over the roofs. One rider stopped at the last lit window in "
              "the Great Hall and asked for riddles. Nobody was taken.", dec(21), dec(22)),
        entry("frost", "Hoofprints",
              "In the morning there was one set of hoofprints in the courtyard frost, along the whole west wall to the "
              "last window. A new riddle in cold chalk turned up on the menu board, and one more every morning of the "
              "Twelve Nights.", dec(22), dec(22)),
        entry("the-washing", "The washing",
              "Nobody at the Academy hung out washing in the Twelve Nights, except Wicker Eddies, who hung out one sock. "
              "In the morning it was gone.", dec(23), dec(24)),
        entry("the-stable", "Midnight in the stable",
              "At midnight on Christmas Eve Gwendolyn Mythwright sat up in the stable to see if the animals knelt. "
              "Bramble the cart horse lay down on the eleventh stroke. Damien Nights said he knelt.", dec(24), dec(25)),
        entry("forfeits", "Forfeits",
              "After Christmas the Great Hall played forfeits, run by Wicker Eddies. Ambrose Trencher's forfeit was to "
              "sit down and be brought a plate. It took him three goes.", dec(26), dec(26)),
        entry("wassail", "Wassail",
              "On New Year's Eve the Academy wassailed the oldest apple tree in the orchard with toast, hot apple and "
              "as much noise as it could make. Far off, the Hunt went over for the last time that winter.",
              dec(31), dec(31)),
    ],
}


def rung(n, from_day, title, body, question, tells):
    return {"id": f"the-long-watch.catchup.{n}", "fromDay": from_day, "title": title, "body": body,
            "openQuestion": question, "tells": [f"the-long-watch.record.{t}" for t in tells]}


CATCH_UP = [
    rung(0, dec(1), "Dark at Four",
         "It's December at the Academy, and the dark comes at four now and stays till eight. Ambrose Trencher, the "
         "cook, looked at the Kitchen window this afternoon and it was already black. He said somebody would have to "
         "sit up with that.\n\nThe old stories say that at midwinter the Wild Hunt rides over the roofs, horses and "
         "hounds and riders, and takes along whoever it finds out on the road with nobody watching for them.\n\n"
         "I'm keeping one eye on the window.",
         "Who sits up with you through the longest night?",
         ["dark-at-four"]),
    rung(1, dec(3), "The Roll of the House",
         "Professor Boggle teaches noticing. This week she read out the Roll of the House in the Great Hall: every name "
         "under the Academy's roof, people and things both, the long table and the third stair and the slow clock. "
         "Every one got a Here.\n\nIt's an old custom. The Hunt passes over a house where everybody inside is known "
         "by name. But I've read the other law too, the one where whoever knows your name has a hold on you. I don't "
         "know which one's true.",
         "Which law about names is true?",
         ["dark-at-four", "the-roll"]),
    rung(2, dec(7), "Nights Kept",
         "Professor Boggle read out every name under the Academy's roof before midwinter, people and things both, so "
         "the Hunt would pass us over. Then on Sunday night something went over very high, calling. Gwendolyn "
         "Mythwright says it was the Hunt's hounds. Penny Blackletter says geese. Gwendolyn's filed it under both.\n\n"
         "Now there's a card on the Kitchen door in Penny's square writing. It counts the nights the house keeps a "
         "light in, till the longest one.",
         "What went over the roofs?",
         ["the-roll", "the-hounds"]),
    rung(3, dec(9), "One Short",
         "Professor Boggle read out every name in the Academy for the Roll of the House, so the Wild Hunt would pass "
         "us over at midwinter. Everybody answered. Then she took it again, room by room, by herself, and it came out "
         "one short.\n\nSomebody under this roof isn't on the Roll. On the longest night that's the one the Hunt "
         "would stop for. Penny's card on the Kitchen door is counting the nights till then.",
         "Who isn't on the Roll?",
         ["the-roll", "the-hounds", "one-short"]),
    rung(4, dec(13), "Lucy Light",
         "The Roll of the House came out one short, and the Academy's getting ready for the longest night. Professor "
         "Boggle's given everybody a card for their own house's Roll. On St Lucy's Day Penny put a candle in every "
         "west window. A light in a window says somebody's awake, and the Hunt won't take you from a house where "
         "somebody's awake.\n\nPenny lit thirty-one. She counted thirty-two. The extra one was the Headmistress's, "
         "in the east tower. Nobody lit it.",
         "Who lit the Headmistress's window?",
         ["one-short", "own-roll", "lucy-light"]),
    rung(5, dec(17), "Cold Chalk",
         "The Academy's getting ready for the longest night, the twenty-first, when the Wild Hunt rides. There's a "
         "candle in every west window, and the Roll of the House is one short. Nobody can sleep, so the Kitchens fill "
         "up at night with people asking riddles.\n\nThis morning there was a riddle on Ambrose's menu board that "
         "nobody wrote, in chalk so cold it hurt to touch. *What goes over every house and stops at one?*",
         "What goes over every house and stops at one?",
         ["one-short", "lucy-light", "cold-chalk"]),
    rung(6, dec(21), "The Long One",
         "Tonight's the longest night of the year. Every lamp in the Academy's going out except the candles in the "
         "windows, and everybody's sitting up till the sun comes back. That's the Watch. The Wild Hunt rides over the "
         "roofs tonight, and the old stories say it takes whoever's out on the road with nobody watching for them.\n\n"
         "There's a riddle on the menu board in cold chalk. *What goes over every house and stops at one?* I think "
         "I'm going to find out.",
         "Who'll stop at the window?",
         ["lucy-light", "cold-chalk", "night-before"]),
    rung(7, dec(22), "Every Candle Held",
         "Last night was the longest night. The whole Academy sat up in the dark with candles in the windows, and the "
         "Wild Hunt went over the roofs. One rider stopped at the last window in the row and asked for riddles "
         "through the glass. Nobody was taken.\n\nThis morning there were hoofprints in the frost. Now it's the Twelve "
         "Nights, till New Year's Day, when things in a house can talk. Every morning there's a new riddle on "
         "Ambrose's board in cold chalk.",
         "Who's writing the riddles?",
         ["the-watch", "frost"]),
    rung(8, dec(26), "Forfeits",
         "On the longest night the Academy sat up with candles in the windows while the Wild Hunt went over, and one "
         "rider stopped at the window to play riddles. Nobody was taken. Now it's the Twelve Nights. Every morning "
         "there's a riddle on the Kitchens' board in his cold chalk.\n\nOn Christmas Eve the cart horse lay down at "
         "midnight, or knelt. Today Wicker's running forfeits in the Great Hall, and he's keeping a ledger.",
         "What's Wicker saving his forfeits for?",
         ["the-watch", "frost", "the-stable", "forfeits"]),
    rung(9, dec(31), "Wassail",
         "On the longest night the Academy sat up till dawn with candles in the windows, and the Wild Hunt went over, "
         "and one rider stopped at the window for riddles. Nobody was taken. Every morning since, there's been a new "
         "riddle on the Kitchens' board in his cold chalk.\n\nTonight's the last night of the year. The whole "
         "Academy's going out to the oldest apple tree in the orchard with cups and saucepans, to make it a promise "
         "and make as much noise as we can.",
         "What will you promise the tree?",
         ["the-watch", "frost", "forfeits", "wassail"]),
]

FORESHADOW = {
    "staging": [
        stage("lydia-boggle", "location-great-hall",
              "Professor Boggle's polishing the owl lectern and telling it about Thursday.",
              from_hour=15, until_hour=18),
    ],
    "roomNotes": [
        room_note("location-great-hall", "Somebody's polished the owl lectern. Nobody uses the owl lectern."),
    ],
}

EVENT = {
    "id": EVENT_ID,
    "title": "The Long Watch",
    "subtitle": "Who sits up with you through the longest night?",
    "calendar": {
        "startMonth": 12, "startDay": 1, "durationDays": 31, "recurrence": "oneShot", "startYear": 2026,
        "foreshadowDays": 3, "residueDays": 7,
    },
    "phases": PHASES,
    "triggers": [],
    "outcomes": [],
    "effects": [
        {"id": "the-long-watch.effect.boggle", "target": "entity", "targetID": "lydia-boggle", "tags": [],
         "boost": 6, "reason": "December is Boggle's month: she keeps the Roll."},
    ],
    "packet": PACKET,
    "foreshadowAcademy": FORESHADOW,
    "residueAcademy": RESIDUE,
    "record": RECORD,
    "catchUp": CATCH_UP,
}
