"""Radio: five DJ breaks on the existing stations, for bj to record in ElevenLabs. Scripts and
direction: RADIO-RECORDING.md. Each caption is exactly what's said; pause tags used for the
recording aren't spoken and aren't in the caption.

A clip ships only once its recording is in audio/. Until then it's left out of the pack and the
manifest, so the issue still installs."""

import os

from content_common import EVENT_ID, PACK_ID, atom, dec, needs

HERE = os.path.dirname(os.path.abspath(__file__))
AUDIO_DIR = os.path.join(HERE, "audio")

# (name, station, voice, category, caption, file, placement)
CLIPS = [
    ("the-green-book", "thornwave", "Wicker", "gossip",
     "Thornwave. Professor Boggle's got a big green book out in the Great Hall. Older than the "
     "building. She's dusting it with a paintbrush. I asked what it's for. She said, “Counting.” "
     "Counting what? “Everybody.” Right. Here's one for everybody.",
     "DJ_thornwave_the_long_watch_green_book_01.mp3", "the-roll-early"),
    ("they-are-geese", "fae-fi", "Penny", "news",
     "Fae-Fi, with a notice. If you hear dogs going over the roofs at night, they're geese. "
     "Pink-footed. I've checked. Gwendolyn says they're also the Wild Hunt's hounds, and she's filed "
     "them under both. Either way, we'd both like you to stay in. Here's a song about birds.",
     "DJ_faefi_the_long_watch_geese_01.mp3", "the-roll"),
    ("west-windows", "mothlight-beats", "Euphony", "news",
     "Mothlight. It's late. If you're still up, look at the west windows. There's a candle in every "
     "one. Somebody's watching for whoever's out on the road tonight. It might as well be you. "
     "Here's something slow.",
     "DJ_mothlight_the_long_watch_west_windows_01.mp3", "the-lights-night"),
    ("cold-chalk", "thornwave", "Wicker", "gossip",
     "Thornwave. There's another riddle on the Kitchen board this morning. Cold chalk. Nobody's "
     "owning up. Trencher says if it's the Huntsman, he can come in and do the washing up like "
     "everybody else. Here's one for the road.",
     "DJ_thornwave_the_long_watch_cold_chalk_01.mp3", "twelve-nights"),
    ("the-washing-is-back", "fae-fi", "Penny", "news",
     "Fae-Fi. Happy New Year. The Twelve Nights are over, and the washing's back out on the lines. "
     "Every sock's accounted for but one. Wicker says he knows where it is. He won't say. "
     "Here's something to start the year with.",
     "DJ_faefi_the_long_watch_washing_back_01.mp3", "residue"),
]


def media_id(name):
    return f"{EVENT_ID}.audio.{name}"


def recorded(file):
    return os.path.exists(os.path.join(AUDIO_DIR, file))


READY = [clip for clip in CLIPS if recorded(clip[5])]
OWED = [clip[0] for clip in CLIPS if not recorded(clip[5])]

RADIO_BANTERS = [{
    "id": f"{EVENT_ID}.radio.{name}", "packID": PACK_ID, "eventID": EVENT_ID, "stationID": station,
    "banter": {"id": f"{EVENT_ID}.radio.{name}", "category": category,
               "assetName": "{{asset-path:" + media_id(name) + "}}", "caption": caption, "weight": 2},
} for name, station, _, category, caption, _, _ in READY]

AUDIO_FILES = {media_id(name): file for name, _, _, _, _, file, _ in READY}


def _radio_atom(name, placement):
    rid = f"{EVENT_ID}.radio.{name}"
    title = name.replace("-", " ").capitalize()
    common = dict(interaction="none", priority="ambient", occurrence={"kind": "repeatable", "cooldownHours": 1},
                  tags=("monthly-radio",))
    if placement == "the-roll-early":
        return atom(rid, title, "radioBanter", "radioBanter", "the-roll", dec(1), dec(5), **common)
    if placement == "the-roll":
        return atom(rid, title, "radioBanter", "radioBanter", "the-roll", dec(6), dec(11),
                    dependencies=(needs(f"{EVENT_ID}.scene.gabriel-hounds"),), **common)
    if placement == "the-lights-night":
        a = atom(rid, title, "radioBanter", "radioBanter", "the-lights", dec(13), dec(20), **common)
        a["gate"]["allOf"].append({"kind": "timeBands", "strings": ["dusk", "night"]})
        return a
    if placement == "twelve-nights":
        return atom(rid, title, "radioBanter", "radioBanter", "the-twelve-nights", dec(22), dec(31), **common)
    if placement == "residue":
        # After the month it's a public report: it says nothing about which ending anyone chose.
        return atom(rid, title, "radioBanter", "radioBanter", None, None, None, stage="residue",
                    voice="publicReport", **common)
    raise ValueError(placement)


RADIO_ATOMS = [_radio_atom(name, placement) for name, _, _, _, _, _, placement in READY]
