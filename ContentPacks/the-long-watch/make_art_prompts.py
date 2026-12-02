#!/usr/bin/env python3
"""Writes art-prompts.json: every picture December needs, each prompt complete.

Plates print in the books (docs/monthly-edition-plates.md names them); seasonal drawings
decorate the month's leaves and Pagewright's This Month shelf; marks are the directed margin
notes placed at story beats. Paste each prompt with its listed reference images, save the result
under the listed file, then prepare it the way November's prepare_art.py does (plates to JPEG
copies in publication-plates/ and story-art/, cutouts padded in place).

Run: python3 ContentPacks/the-long-watch/make_art_prompts.py
"""
import json
import os
from pathlib import Path

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = "InsideCoverApp/Assets.xcassets"
GOBLIN = f"{ASSETS}/MarginaliaGoblinWritingCrouched.imageset/MarginaliaGoblinWritingCrouched.png"
PIXIE = f"{ASSETS}/PunctuationPixieFront.imageset/PunctuationPixieFront.png"


def imageset(name):
    directory = f"{ASSETS}/{name}.imageset"
    root = Path(HERE).parents[1]
    catalog = json.loads((root / directory / "Contents.json").read_text())
    filename = next(image["filename"] for image in catalog["images"] if image.get("filename"))
    return f"{directory}/{filename}"


WINDOW = imageset("InterleafWindowAfterEveryoneLeaves")


def portrait(name):
    return imageset(f"LabyrinthCharacter{name}")


CAST = {
    "boggle": ("Professor Lydia Boggle (match her reference portrait exactly; a glint-lens on a ribbon round her neck "
               "and a ring of old keys at her belt)", portrait("LydiaBoggle")),
    "ambrose": ("Ambrose Trencher (big older cook, grey beard, cap, stained canvas apron, sleeves rolled)",
                portrait("AmbroseTrencher")),
    "penny": ("Penny Blackletter (young woman, dark curls pinned up, round spectacles, dark waistcoat over a white "
              "blouse with a cravat, ink on her fingers; match her reference portrait exactly)", portrait("PennyBlackletter")),
    "gwendolyn": ("Gwendolyn Mythwright (match her reference portrait exactly)", portrait("GwendolynMythwright")),
    "serenity": ("Serenity Brown (young woman, long wild dark curls, sea-green coat, a brass compass on a chain)",
                 portrait("SerenityBrown")),
    "wicker": ("Wicker Eddies (match his reference portrait exactly)", portrait("WickerEddies")),
    "soren": ("Soren Ng (match his reference portrait exactly)", portrait("SorenNg")),
    "pippa": ("Pippa Pilcrow (match her reference portrait exactly)", portrait("Pilcrow")),
    "minseo": ("Min-seo Kim (match her reference portrait exactly)", portrait("MinSeoKim")),
    "stonebrook": ("Professor Cedric Stonebrook (match his reference portrait exactly)",
                   portrait("ProfessorCedricStonebrook")),
    "permancer": ("Professor Permancer (match his reference portrait exactly)", portrait("ProfessorPermancer")),
    "damien": ("Damien Nights (match his reference portrait exactly)", portrait("DamienNights")),
}

HUNTSMAN = ("The Huntsman: a tall, very thin rider on a grey horse, his long cloak white with frost, an ordinary "
            "tired man's face, never a skull or a monster, never crowned, nothing that names him; he looks like "
            "somebody who hasn't got down from his horse in a very long time")

PLATE_STYLE = (
    "Use case: illustration-story. Asset type: a full printed plate for the ReEnchanted Book's December 2026 issue, "
    "The Long Watch, printed in a 6 by 9 inch book on uncoated book paper inside a white mat and a thin gold rule. "
    "Input images are STYLE AND CHARACTER REFERENCES ONLY: match their exquisite hand-drawn ink-and-watercolour "
    "storybook rendering, irregular fine brown pen contours, fine crosshatching, dense lovingly observed material "
    "detail, warm muted washes on cream paper. December's palette: candle amber and wax cream inside; frost blue, "
    "slate and moon grey outside; holly green and one berry red used sparingly; apple-wood brown. Every picture is "
    "about the line between a lit room and the long dark outside it. An old illustrated faerie book, physical and a "
    "little feral, warm but with something out there in the cold, never childish and never cosy-cute. A full painted "
    "scene with its own background whose edges soften into cream paper in a gentle vignette. No border, no frame, no "
    "lettering, no legible words, no labels, no captions, no watermark, no speech bubbles; any writing in the scene is "
    "illegible pen scribble. Print-safe colour for uncoated paper: no pure black, no neon, no large flat dark areas; "
    "night scenes keep their shadows open and textured, deep blue-grey rather than black, with the candlelight doing "
    "the work. Characters must match their reference portraits exactly in face, hair and clothing, drawn as real "
    "people with weight and warmth, never caricatures. The reader of the Book is never shown; at most an anonymous "
    "hand at the edge of the picture holding an old leather-bound book. Avoid flat vector art, clipart, glossy 3D, "
    "photorealism, anime, gore, Christmas-card cliches (no Santa, no snowmen, no baubles) and modern objects."
)

CUTOUT_STYLE = (
    "Use case: illustration-story. Asset type: a single transparent December marginalia cutout for the ReEnchanted "
    "living Book. Input images 1 and 2 are STYLE REFERENCES ONLY: match their exquisite hand-drawn ink-and-watercolour "
    "storybook rendering, irregular fine brown pen contours, fine crosshatching, dense lovingly observed material "
    "details, warm muted washes: candle amber, wax cream, frost blue, slate grey, holly green, a little berry red. "
    "These are small winter-night objects that live beside the existing pixie and goblin; do not include those "
    "characters. Render with the same tactile old illustrated faerie-book quality, physical and a little feral, "
    "lively but never childish. One isolated subject, square composition, subject fills approximately 80 percent of "
    "frame, all extremities intact with clear transparent padding. Real alpha transparency outside the painted "
    "object, no background, no parchment rectangle, no border, no lettering, no labels, no watermark. Avoid flat "
    "vector icon art, clipart, glossy 3D, photorealism and Christmas-card decorations. Preserve detailed texture "
    "while keeping a strong small-scale silhouette."
)


def plate(file, size, subject, cast=(), huntsman=False, composition="landscape, 3:2"):
    refs = [WINDOW, GOBLIN] + [CAST[c][1] for c in cast]
    if len(refs) > 5:
        refs.remove(GOBLIN)  # Keep the scene-style reference and every character.
    refs = refs[:5]
    present = [CAST[c][0] for c in cast] + ([HUNTSMAN] if huntsman else [])
    prompt = f"{PLATE_STYLE}\nComposition: {composition}.\nSubject: {subject}"
    if present:
        prompt += "\nPresent: " + "; ".join(present) + "."
    return {"file": f"plates/{file}", "size": size, "styleReferences": refs, "prompt": prompt}


def cutout(file, subject, folder="seasonal-marginalia"):
    return {"file": f"{folder}/{file}", "size": "1024x1024", "styleReferences": [GOBLIN, PIXIE],
            "transparentBackground": True, "prompt": f"{CUTOUT_STYLE}\nSubject: {subject}"}


SCENE = "the-long-watch.scene."
PLATES = [
    plate("frontispiece.png", "1500x2250",
          "The frontispiece of December: the Academy's Great Hall on the longest night, seen from inside. Every lamp is "
          "out. A long row of tall old west windows runs into the distance, each with one small candle burning on a "
          "saucer on its sill, the old glass thicker at the bottom. Students and professors sit on benches in coats and "
          "blankets in the dark, faces lit only from the windows. Outside, over the roofs of the Academy in a deep "
          "blue-grey sky, a long faint stream of riders and hounds pours across like smoke and starlight, too far up to "
          "see clearly. A faerie tale about who's awake for you.", ["boggle", "penny", "ambrose"],
          composition="portrait, 2:3"),
    plate(f"scene.{SCENE}the-roll.png", "2400x1600",
          "The Roll of the House: the Great Hall after supper, full of students and professors standing. At the front an "
          "old black oak lectern carved as an owl holding a book in its feet, and on it a long narrow book bound in "
          "cracked green leather. Professor Boggle reads from it, glint-lens raised. Penny stands at the front with a "
          "catalogue card in each hand and pencils behind both ears. The big cook answers from the back with a tea towel "
          "over his shoulder. Lamplight, banners, breath just showing.", ["boggle", "penny", "ambrose"]),
    plate(f"scene.{SCENE}gabriel-hounds.png", "2400x1600",
          "Gabriel hounds: night on the Academy roof by an open skylight, slates white with frost. A young woman in a "
          "dressing gown sits on the slates with a notebook on her knee and a pencil in her teeth, looking straight up. "
          "Another young woman's head and shoulders poke out of the skylight wrapped in a blanket. High above in the dark "
          "a long ragged skein of geese crosses the stars, and their shapes, if you look twice, could be running hounds.",
          ["gwendolyn", "penny"]),
    plate(f"scene.{SCENE}lucy-light.png", "2400x1600",
          "St Lucy's Day at dusk: a young woman in spectacles walks down a long stone corridor of west windows with a "
          "stack of saucers in one arm and a box of matches, lighting a candle on every sill. Behind her the row of small "
          "flames goes back and back into the dusk. Through the windows the last red of a very early sunset over an "
          "orchard. Across the courtyard, high in a tall east tower, one window is already lit that nobody lit.",
          ["penny"]),
    plate(f"scene.{SCENE}riddles.png", "2400x1600",
          "Riddles at the range: the Academy Kitchens late at night, everybody crowded round the warm iron range on "
          "stools and the long table, mugs and a plate of crusts, one lamp. A young woman stands on the bench making a "
          "point with both arms. A big cook leans on the range with his arms folded, very nearly smiling. On the menu "
          "board by the door a riddle has been written in pale cold chalk in a strange hand, illegible.",
          ["pippa", "ambrose", "wicker"]),
    plate(f"scene.{SCENE}the-night-before.png", "2400x1600",
          "The night before the longest night: the Academy roof under a huge cold sky full of stars. A young woman with "
          "wild dark curls sits wrapped in a blanket with a big hand-drawn map of an imaginary country on her knees, "
          "inking the real stars onto it. A little way along the roof a quiet young man sits with his knees up looking "
          "at the same sky. At the top of the roof ladder another young man has just appeared with two steaming mugs. "
          "Nobody is looking at anybody.", ["serenity", "soren", "wicker"]),
    plate(f"scene.{SCENE}the-long-watch.png", "2400x1600",
          "The longest night, from inside: the last west window at the end of the row, a single candle on a saucer with "
          "a little card propped against it. Through the thick old glass, frost feathering its edges, a grey horse's head "
          "and the rider above it, seen from the waist up, his cloak white with frost, one gloved knuckle raised to knock "
          "on the glass. Behind him the courtyard is blue with frost and the sky is full of the last of the Hunt going "
          "over. Inside, at the very edge, an anonymous hand holding an old leather book on a blanket. Watchful, fair, "
          "not frightening.", huntsman=True),
    plate(f"scene.{SCENE}frost.png", "2400x1600",
          "Dawn after the longest night: the Academy courtyard white with a deep standing frost, every cobble and wall "
          "furred with it, low gold sun just clearing the orchard wall. A young woman in spectacles, coat over her "
          "nightclothes, crouches with a wooden ruler beside a line of deep single hoofprints that runs along the west "
          "wall under the windows; the end of the line is out of the picture. Another young woman stands behind her "
          "writing in a notebook. In the windows above, the candles have burnt down to stubs.", ["penny", "gwendolyn"]),
    plate(f"scene.{SCENE}midnight-stable.png", "2400x1600",
          "Midnight on Christmas Eve in the old Academy stable: paraffin lantern light, hay, an old patient cart horse "
          "with a white muzzle, the stable cat on a beam with her back to everybody. A young woman sits on an upturned "
          "bucket with her notebook open and her breath held. A quiet young man sits on a hay bale watching the horse. "
          "Everyone, the animals too, very still, as if something is about to be said. Frost on the half door, stars "
          "beyond.", ["gwendolyn", "damien"]),
    plate(f"scene.{SCENE}forfeits.png", "2400x1600",
          "Forfeits in the Great Hall after Christmas: candles and holly on the long tables, everybody on benches in a "
          "ring. A young man with a ledger and a pencil presides with terrible fairness. The big cook sits very upright "
          "on a bench, holding on to it with both hands, while a small first-year carries him a plate of pie. A young "
          "woman at the side is visibly trying not to speak. Laughter against the dark windows.",
          ["wicker", "ambrose", "pippa"]),
    plate(f"scene.{SCENE}wassail.png", "2400x1600",
          "Wassail on New Year's Eve: the Academy orchard at night, everybody round the oldest apple tree with lanterns, "
          "making a racket: a young man clashing two saucepan lids, a professor shaking a great ring of keys, a whistle. "
          "Pieces of toast hung in the bare branches, a steaming wooden bowl at the roots. A young woman in a knitted hat "
          "stands right up against the trunk with her ear to the bark. Very far off and high over the dark hills, one "
          "faint line of riders going north.", ["wicker", "boggle", "minseo"]),
    plate("cast.lydia-boggle.png", "1500x2250",
          "Professor Boggle in December: at the owl lectern in the empty Great Hall at night, the long green Roll open "
          "under one candle, her glint-lens up to her eye, laughing at something the book has just told her.",
          ["boggle"], composition="portrait, 2:3"),
    plate("cast.ambrose-trencher.png", "1500x2250",
          "Ambrose Trencher in December: sitting, for once, on a bench at a dark west window with a blanket round his "
          "shoulders and a tin flask, one candle on the sill, keeping watch.", ["ambrose"], composition="portrait, 2:3"),
    plate("cast.gwendolyn-mythwright.png", "1500x2250",
          "Gwendolyn Mythwright in December: on the frosty roof in her dressing gown with a brown card file labelled on "
          "both sides, a grey goose feather in her hair, listening to the sky.", ["gwendolyn"], composition="portrait, 2:3"),
    plate("cast.pippa-pilcrow.png", "1500x2250",
          "Pippa Pilcrow in December: sitting cross-legged on the Kitchens' flagstones sorting folded paper riddles into "
          "two heaps, one heap pinned down with a spoon, a jam jar beside her.", ["pippa"], composition="portrait, 2:3"),
    plate("cast.penny-blackletter.png", "1500x2250",
          "Penny Blackletter in December: in a corridor of west windows at dusk with a stack of saucers and a box of "
          "matches, one candle lit beside her face, counting under her breath.", ["penny"], composition="portrait, 2:3"),
    plate("the-green-roll.png", "2400x1600",
          "Close and warm: the Roll of the House lying open on the owl lectern, a long narrow green leather book, its "
          "pages columns of old faded names in many different hands, a ribbon, a candle stub, a glint-lens on a ribbon "
          "laid across the page."),
    plate("candles-in-the-west-windows.png", "1500x2250",
          "From outside in the dark: the long west face of the Academy at night, every window black except for one small "
          "candle in each, a whole row of them, frost on the ivy, deep blue night.", composition="portrait, 2:3"),
    plate("the-chalk-board.png", "1500x2250",
          "The Kitchens' menu board by the door at dawn: yesterday's supper half rubbed out and, across it, a riddle in "
          "pale cold chalk in a strange tall hand, a frost bloom on the board's corner, a short grey stub of chalk on the "
          "ledge. All writing illegible.", composition="portrait, 2:3"),
    plate("the-both-file.png", "2400x1600",
          "A brown card file on a windowsill at night, labelled on both front and back, spilling index cards, a bird book "
          "with a ribbon at a page of geese, and one long grey feather."),
    plate("the-twelve-nights.png", "2400x1600",
          "A quiet ordinary house at night in the twelve nights after midwinter: a kitchen with a kettle on the hob, a "
          "coat on a hook, a clock, a back door, a window with a candle, all of it very still and all of it, somehow, "
          "about to speak. No people."),
    plate("the-oldest-apple-tree.png", "1500x2250",
          "The oldest apple tree in the Academy orchard by moonlight on the last night of the year, bent and enormous, "
          "toast hung in its bare branches, cider dark on the frosted roots, lanterns gone home.",
          composition="portrait, 2:3"),
]

SEASONAL = [
    cutout("candle-saucer.png", "A short candle stub burning steadily on a chipped white saucer, a drip of wax down the side."),
    cutout("brass-snuffer.png", "An old brass candle snuffer on a long wooden pole, a thread of smoke from its cup."),
    cutout("green-roll.png", "A long narrow book bound in cracked green leather, closed, a faded ribbon hanging out."),
    cutout("roll-card.png", "A small cream catalogue card with one line of illegible handwriting and a pencil tick."),
    cutout("goose-feather.png", "A single long grey goose feather with a white edge, slightly ruffled."),
    cutout("chalk-stub.png", "A short worn stub of grey chalk with a little frost on it."),
    cutout("frost-fern.png", "A round patch of frost ferns as they grow on window glass, delicate and white-blue."),
    cutout("kettle.png", "An old dented enamel kettle with a curl of steam, looking faintly like it has opinions."),
    cutout("iron-key.png", "A heavy old iron house key on a loop of string."),
    cutout("string-knots.png", "A length of string with five knots tied in it at uneven intervals."),
    cutout("tin-mug.png", "A chipped enamel tin mug of tea steaming in the cold."),
    cutout("star-map.png", "A folded corner of a hand-drawn map with ink stars added over it, an imaginary coastline."),
    cutout("holly-sprig.png", "A sprig of holly with two red berries and one leaf turned to show its paler back."),
    cutout("wassail-bowl.png", "A wooden wassail bowl of steaming hot spiced apple, a roasted apple floating in it."),
    cutout("toast-in-branches.png", "A piece of toast hung on the twig of a bare apple branch."),
    cutout("odd-sock.png", "A single striped wool sock with a hole in the toe."),
    cutout("lantern.png", "A small iron lantern with a candle inside, a ring to carry it by."),
    cutout("hoofprint.png", "A single horse's hoofprint pressed in white frost."),
]

MARKS = [
    cutout("owl-lectern.png", "A tiny ink sketch of an owl holding a book in its feet, carved wood, one eye open.", "marginalia"),
    cutout("both-labels.png", "A tiny ink sketch of a file card with two labels, one arrow pointing up at a goose.", "marginalia"),
    cutout("one-short.png", "A tiny ink sketch of a row of tally marks with a gap where one is missing, circled.", "marginalia"),
    cutout("saucer-row.png", "A tiny ink sketch of a row of candles on saucers getting smaller into the distance.", "marginalia"),
    cutout("chalk-question.png", "A tiny ink and chalk-grey sketch of a large question mark with frost on it.", "marginalia"),
    cutout("three-mugs.png", "A tiny ink sketch of three mugs on a roof ridge, one with steam.", "marginalia"),
    cutout("candle-held.png", "A tiny ink sketch of a candle flame leaning sideways and not going out.", "marginalia"),
    cutout("apple-toast.png", "A tiny ink sketch of a slice of toast hanging from an apple twig, a small star above it.", "marginalia"),
]


def main():
    out = {
        "date": "2026-11-28",
        "tool": "Built-in image_gen.imagegen",
        "useCase": "illustration-story",
        "about": "Every picture December 2026 (The Long Watch) needs. Plates print in the books "
                 "(docs/monthly-edition-plates.md); seasonal drawings are transparent cutouts for the month's leaves "
                 "and Pagewright; marks are the directed margin notes. Each prompt is complete: paste it with the "
                 "listed reference images. Scene plates show the scene's moment, never its ending.",
        "plates": PLATES,
        "seasonal": SEASONAL,
        "marks": MARKS,
    }
    path = os.path.join(HERE, "art-prompts.json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    print(f"wrote {os.path.relpath(path)}: {len(PLATES)} plates, {len(SEASONAL)} seasonal, {len(MARKS)} marks")


if __name__ == "__main__":
    main()
