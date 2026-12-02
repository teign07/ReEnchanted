"""Small channels: the month's wonder lines for the nightly braid, and the lined-space prompts
the printed books deal before the bundled ones.

Both stay in the library after December, so neither names the month: a candle line has to be
true in July too. Wonder lines are the world's, never the Book's, so no "I"."""


def wonder(id, nouns, line, needs=None):
    w = {"id": f"the-long-watch.wonder.{id}", "nouns": nouns, "line": line}
    if needs:
        w["needs"] = needs
    return w


WONDER_LINES = [
    wonder("candle", ["candle", "candles"],
           "The candle stood very straight in its saucer, the way you do when you've been told it's your turn to keep watch."),
    wonder("window", ["window", "windows"],
           "The window kept the dark on one side and the room on the other, and held them both all night without complaining."),
    wonder("frost", ["frost", "frosty"],
           "The frost had drawn ferns on the glass in the night, very carefully, for nobody in particular."),
    wonder("kettle", ["kettle", "kettles"],
           "The kettle grumbled for a minute and then sang, because it always does, and somebody's always glad."),
    wonder("chalk", ["chalk"],
           "The chalk left a little of itself behind on every word. That's the whole point of chalk."),
    wonder("coat", ["coat", "coats"],
           "The coat on the hook still had the shape of somebody's shoulders in it, waiting for them to come back and fit."),
    wonder("scarf", ["scarf", "scarves"],
           "The scarf went round twice and then once more for luck, and kept the wind out of everybody's business."),
    wonder("star", ["star", "stars"],
           "The star had been shining at that exact spot for longer than there's been anybody to look, and it didn't mind waiting."),
    wonder("clock", ["clock", "clocks"],
           "The clock in the hall kept counting all night, even the hours nobody wanted, so that somebody would."),
    wonder("blanket", ["blanket", "blankets", "duvet", "quilt"],
           "The blanket had been warm for somebody so many times that it went warm on its own now, nearly."),
    wonder("lamp", ["lamp", "lamps", "lantern", "lanterns"],
           "The lamp put a round yellow room inside the room, and everybody in it got a bit closer."),
    wonder("geese", ["goose", "geese"],
           "The geese talked to each other the whole way across the sky in the dark, so nobody got lost."),
    wonder("sock", ["sock", "socks"],
           "The odd sock had been on its own for weeks and was starting to get ideas about adventure."),
    wonder("apple-tree", ["apple tree", "orchard"],
           "The old apple tree stood with its arms up in the cold, holding next year's apples in buds too small to see."),
    wonder("door", ["door", "doors", "doorstep"],
           "The back door was the last thing anybody checked at night, and it took that very seriously."),
    wonder("tea", ["tea", "mug", "mugs"],
           "The mug of tea went from too hot to just right in the time it takes to say something true."),
    wonder("riddle", ["riddle", "riddles"],
           "The riddle sat in the air between two people, being both the question and the answer at once, and enjoying it."),
    wonder("dark", ["dark", "darkness", "night"],
           "The dark came down over the houses early and stayed late, and every lit window was somebody saying no thank you."),
]


def prompt(id, kind, text):
    return {"id": f"the-long-watch.note.{id}", "kind": kind, "text": text}


NOTE_PROMPTS = [
    prompt("kept-watch", "day", "What kept watch with you tonight?"),
    prompt("stays-up", "any", "Who stays up last in your house? What do they do before they go to bed?"),
    prompt("window", "day", "What did you see from a window today?"),
    prompt("heard", "day", "Something you heard after dark. You don't have to know what it was."),
    prompt("somebody", "any", "A thing in your house that's become somebody. What would you call it?"),
    prompt("roll", "margin", "Write the Roll of your house. Everybody under the roof, things too."),
    prompt("light", "day", "Where's the first light you'd put on if it got dark early?"),
    prompt("riddle", "puzzle", "Write a riddle. Hide the answer upside down at the bottom."),
    prompt("sit-up", "any", "Who would you sit up for, all night, if you had to?"),
    prompt("sat-up", "any", "Who sat up for you once? Write down what they did."),
    prompt("name", "margin", "Your name. Who gave it to you, and does it fit?"),
    prompt("cold", "day", "The coldest thing you touched today."),
    prompt("forfeit", "puzzle", "A small daft forfeit you'd make somebody pay. Then one you'd pay yourself."),
    prompt("tree", "any", "A tree you know. What would you promise it?"),
    prompt("longest", "margin", "The longest night you can remember. What got you through it?"),
]
