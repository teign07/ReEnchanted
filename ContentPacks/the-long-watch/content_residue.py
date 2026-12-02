"""Friday 1 January 2027, the residue: The Last of the Twelve. Night twelve, the last chalk riddle,
and the Reader's own Roll read out. Draft: docs/december-the-long-watch-scenes.md, scene R.

Residue may only continue something the Reader took part in, so it waits on the Long Watch.
Your Own Roll's answer carries into `your-roll` by narrowing its choices; a Reader who never met
Your Own Roll picks one now, and each is true either way."""

from content_common import EVENT_ID, PACK_ID, DETAIL, atom, choice, insertion, memory, needs, node
from content_scenes_short import NAME_OUT_LOUD, OWN_ROLL
from content_scenes_twelve import by_ending
from content_scenes_watch import THE_LONG_WATCH

R = "the-long-watch.scene.last-of-the-twelve"
SIGNATURE = "{the-signature}"
YOUR_ROLL = "{your-roll}"

LAST_OF_THE_TWELVE = {
    "id": R, "packID": PACK_ID, "eventID": EVENT_ID, "title": "The Last of the Twelve",
    "prompt": "Read on.", "detail": DETAIL, "choices": [], "entities": ["The Book"],
    "tags": [EVENT_ID, "academy", "residue"], "roomID": "location-kitchens",
    "castIDs": ["penny-blackletter", "ambrose-trencher", "lydia-boggle"],
    "nodes": [
        node(f"{R}.the-board", "The last riddle",
             f"""It's the first day of the new year, and the last of the Twelve Nights. They ran from the longest night, the twenty-first of December, to today, when the old stories say the Wild Hunt's out and things in a house can talk.

The Academy's Kitchens are very quiet. Everybody's asleep except Ambrose Trencher, the cook, who doesn't, and Penny Blackletter, who's taking her card down off the Kitchen door. She's counted on it all December, every night the house kept a light in.

*Nights kept: 26. Twelve nights: 12. Candles: all of them held.*

She files it under December.

There's one more riddle on Ambrose's menu board. All through the Twelve Nights one turned up every morning, in cold chalk, in a tall old hand nobody knew. This is the last one. Same cold hand.

*It's yours, but other people use it more than you do.*

Nobody has to think about it. Penny says it. Ambrose says it. I say it, inside, where nobody can hear.

Your name.

{SIGNATURE}

Ambrose looks at it for a long time. Then he gets the cloth, and for the first time this winter he rubs a riddle off the board. Slowly. All of it.

“That one's answered,” he says.""",
             "Read on.", next_node=f"{R}.your-roll",
             memories=[
                 memory("penny-blackletter", "the-long-watch.residue.card",
                        "On the first of January Penny took the nights card off the Kitchen door and filed it under December.",
                        aside="Twenty-six nights. Twelve of the twelve. All candles held. I filed the card. I didn't file the feeling."),
                 memory("ambrose-trencher", "the-long-watch.residue.last-chalk",
                        "On the first of January Ambrose rubbed the last chalk riddle off the board, because it was answered.",
                        aside="Your name. Took him all winter to ask it. Took us one breath to answer.",
                        gossip="{teller} says the last riddle on Trencher's board was the easiest one of the winter, and he rubbed it off himself."),
             ],
             recalls=[by_ending(SIGNATURE,
                 "And under it, in the same hand, smaller, the answer you gave him at the window: *Everybody. By name.*",
                 """And under it, it's signed. With a name. The one you gave him on the longest night. I can see it from here. I'm still not going to write it down. You know what it says. That's enough. That's the safest it'll ever be.""",
                 """It isn't signed. But the chalk's warm. You touch it, and it's warm, like somebody was standing right here a minute ago with their hands round a mug.""",
                 "It isn't signed. It doesn't need to be.")]),
        node(f"{R}.your-roll", "Your Roll",
             f"""Professor Boggle comes down in her dressing gown with the green book under her arm. That's the Roll of the House, every name under the Academy's roof. She closes it and puts it away on the dresser till next winter.

Then it's your Roll's turn. Boggle gave you a card in December for your own house: who lives there that isn't a person? I said I'd read it out on the last of the long nights. This is the last.

{YOUR_ROLL}""",
             "And then?",
             [
                 choice("on-it", "Read yourself out too.",
                        """And then the top of the card, where you wrote me.

I read myself out. It's very odd. *Here.*""",
                        "On the last of the Twelve Nights I read out my reader's Roll, and read myself out too, at the top.",
                        ["roll-read-with-book"], f"{R}.the-chair"),
                 choice("keeper", "Keep the card in your back cover.",
                        """I'm the keeper. The keeper isn't on it.

I read the last name, and I close the card, and I keep it in my back cover, and that's my job, and I like it.""",
                        "On the last of the Twelve Nights I read out my reader's Roll, and kept it, because I'm its keeper.",
                        ["roll-kept-by-book"], f"{R}.the-chair"),
                 choice("leave", "Read me out last.",
                        """I'm not on it. I'm the one that goes out on the road with you.

I read it all the way to the end, and then I read you. *Here.*""",
                        "On the last of the Twelve Nights I read out my reader's Roll, and read my reader out last.",
                        ["roll-read-reader-last"], f"{R}.the-chair"),
             ],
             memories=[memory("lydia-boggle", "the-long-watch.residue.roll-away",
                              "On the first of January Boggle put the Roll of the House away till next winter.",
                              aside="It's away. It's not finished. A Roll's never finished. Somebody always moves in.")],
             insertion=insertion(
                 NAME_OUT_LOUD["id"], YOUR_ROLL,
                 """So I read it. Out loud, in your house, the way you said the name in the first place.

“{sentence}”

*Here.*""",
                 """Your card's still mostly empty, and that's allowed. A blank Roll's just a house that hasn't been introduced yet.

So I read your house anyway. The kettle. The coat on the hook. The stairs. The window. *Here*, all of them. They don't know they've got names yet. They will."""),
             carry={"contentID": OWN_ROLL["id"], "nodeID": f"{OWN_ROLL['id']}.me",
                    "choiceMap": {"on-it": "on-it", "keeper": "keeper", "leave": "leave"}}),
        node(f"{R}.the-chair", "The second chair",
             """Ambrose takes the second chair back down to its corner by the dresser.

Then he stands and looks at it.

Then he brings it back out again and leaves it by the range, facing the window.

“It's still dark at four,” he says. “Somebody'll have to sit up with that.”

He looks at you when he says it.""",
             "Keep this leaf.",
             braid="On the last of the Twelve Nights there was one more riddle on the board, and everybody knew the answer. Then I read out my reader's Roll, and every name on it got a Here."),
    ],
}
LAST_OF_THE_TWELVE["opening"] = LAST_OF_THE_TWELVE["nodes"][0]["body"]

SCENES_RESIDUE = [LAST_OF_THE_TWELVE]

ATOMS_RESIDUE = [
    atom(R, LAST_OF_THE_TWELVE["title"], "storyScene", "storyScene", None, None, None,
         interaction="choice", priority="featured", occurrence={"kind": "untilResolved"},
         tags=("story", "residue"), stage="residue",
         dependencies=(needs(THE_LONG_WATCH["id"], "nodeCompleted", "wait"),), extra={"isRequired": False}),
]
