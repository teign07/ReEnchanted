#!/usr/bin/env python3
"""Builds the December 2026 issue, The Long Watch.

The JSON this writes is what ships; these files are where it's authored. Run it from anywhere:
`python3 ContentPacks/the-long-watch/build_pack.py`. Story bible: docs/december-the-long-watch.md.
Scene drafts: docs/december-the-long-watch-scenes.md.

Live day 0 is Tuesday 1 December 2026. The solstice is live day 20. Scene 0, The First of
December, ships in November's pack as its residue; it sets the `the-guest.december.*` memories
this month recalls.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from content_common import EVENT_ID, PACK_ID  # noqa: E402
from content_event import EVENT  # noqa: E402
from content_scenes_roll import SCENES_ROLL, ATOMS_ROLL, ROLL  # noqa: E402
from content_scenes_short import SCENES_SHORT, ATOMS_SHORT, OWN_ROLL  # noqa: E402
from content_scenes_lights import SCENES_LIGHTS, ATOMS_LIGHTS  # noqa: E402
from content_scenes_watch import SCENES_WATCH, ATOMS_WATCH, THE_LONG_WATCH  # noqa: E402
from content_scenes_twelve import SCENES_TWELVE, ATOMS_TWELVE, FROST  # noqa: E402
from content_residue import SCENES_RESIDUE, ATOMS_RESIDUE  # noqa: E402
from content_bleed import BLEED_ARTICLES, BLEED_ATOMS, DESK_PIECES  # noqa: E402
from content_pages import BEATS, BEAT_ATOMS  # noqa: E402
from content_relics import SCENES_RELICS, ATOMS_RELICS  # noqa: E402
from content_extras import WONDER_LINES, NOTE_PROMPTS  # noqa: E402
from content_radio import RADIO_BANTERS, RADIO_ATOMS, AUDIO_FILES, OWED as RADIO_OWED  # noqa: E402
from content_margins import margins_pack, UNDERTAKINGS, SPELLS, SNIPPETS  # noqa: E402
from content_art import attach_story_plates, directed_marks, marginalia_atoms, media_rules, STORY_PLATES  # noqa: E402
from content_paper import PLAY_PACK, WORDS_PACK  # noqa: E402

OUT = os.path.join(HERE, "the-long-watch.reenchantedevents.json")
MARGINS_OUT = os.path.join(HERE, "margins.reenchantedpack.json")
PLAY_OUT = os.path.join(HERE, "paper.editionplay.json")
WORDS_OUT = os.path.join(HERE, "words.sentencepack.json")
ISSUE = os.path.join(HERE, "issue.json")

SCENES = SCENES_ROLL + SCENES_SHORT + SCENES_LIGHTS + SCENES_WATCH + SCENES_TWELVE + SCENES_RESIDUE + SCENES_RELICS
SCENE_ATOMS = (ATOMS_ROLL + ATOMS_SHORT + ATOMS_LIGHTS + ATOMS_WATCH + ATOMS_TWELVE + ATOMS_RESIDUE
               + ATOMS_RELICS)
PLATES_ATTACHED = attach_story_plates(SCENES)

# Each phase opens on a spine or milestone scene.
PHASE_OPENINGS = [
    ("the-roll", "setup", ROLL["id"]),
    ("the-lights", "buildup", OWN_ROLL["id"]),
    ("the-watch", "climax", THE_LONG_WATCH["id"]),
    ("the-twelve-nights", "aftermath", FROST["id"]),
]


def manifest():
    return {
        "schemaVersion": 1,
        "id": "the-long-watch-2026-12",
        "issueNumber": 3,
        "publicationKind": "publicIssue",
        "title": EVENT["title"],
        "eventPackID": PACK_ID,
        "eventID": EVENT_ID,
        "phasePlans": [
            {"phaseID": phase, "role": role, "openingContentID": opening,
             "directionPacketID": f"{EVENT_ID}.direction.{phase}", "directionStatus": "ready"}
            for phase, role, opening in PHASE_OPENINGS
        ],
        "content": SCENE_ATOMS + BEAT_ATOMS + BLEED_ATOMS + marginalia_atoms() + RADIO_ATOMS,
        "coverageRequirements": coverage(),
        "externalContentIDs": [],
    }


def coverage():
    def req(id, label, channel, minimum, maximum=None, stage=None, role=None, priorities=(), interactions=(), tags=()):
        r = {"id": id, "label": label, "channel": channel, "minimumReady": minimum,
             "priorities": list(priorities), "interactions": list(interactions), "tagsAll": list(tags)}
        if maximum is not None:
            r["maximumReady"] = maximum
        if stage:
            r["lifecycleStage"] = stage
        if role:
            r["phaseRole"] = role
        return r
    return [
        req("setup-spine", "Setup spine", "storyScene", 1, stage="live", role="setup", priorities=("spine", "milestone")),
        req("buildup-spine", "Buildup spine", "storyScene", 1, stage="live", role="buildup", priorities=("spine", "milestone")),
        req("climax-spine", "Climax spine", "storyScene", 1, stage="live", role="climax", priorities=("spine", "milestone")),
        req("aftermath-spine", "Aftermath spine", "storyScene", 1, stage="live", role="aftermath", priorities=("spine", "milestone")),
        req("crossings", "Real-world crossings", "storyScene", 8, stage="live", interactions=("fieldMission",)),
        req("bleed-reports", "Penny's Bleed reports", "bleedArticle", 4, 12),
        req("letters", "Letters from the Cast", "page", 2, 3, tags=("letter",)),
        req("classes", "Academy classes", "page", 3, 4, tags=("class",)),
    ]


def write(path, value):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(value, f, ensure_ascii=False, indent=1 if path != ISSUE else 2)
        f.write("\n")


def issue():
    """issue.json follows what's built: every pack file, and media and audio only once they exist."""
    media, plates = media_rules()
    config = {
        "issueID": "the-long-watch-2026-12",
        "title": "The Long Watch",
        "runID": "the-long-watch:2026",
    }
    if plates:
        config["plates"] = plates
    config["files"] = [
        {"id": "the-long-watch.runtime.v1", "kind": "worldEventPack",
         "source": os.path.basename(OUT), "fileName": "the-long-watch.reenchantedevents.json"},
        {"id": "the-long-watch.margins.v1", "kind": "pageArchetypePack",
         "source": os.path.basename(MARGINS_OUT), "fileName": "the-long-watch.reenchantedpack.json"},
        {"id": "the-long-watch.play.v1", "kind": "editionPlayPack",
         "source": os.path.basename(PLAY_OUT), "fileName": "the-long-watch.editionplay.json", "scope": "publication"},
        {"id": "the-long-watch.words.v1", "kind": "sentenceBuilderPack",
         "source": os.path.basename(WORDS_OUT), "fileName": "the-long-watch.sentencepack.json"},
    ]
    config["media"] = media
    config["audio"] = {"directory": "audio", "files": AUDIO_FILES}
    return config


def build():
    pack = {
        "id": PACK_ID,
        "displayName": "The Long Watch",
        "version": 1,
        "author": "ReEnchanted",
        "availability": "userImported",
        "minimumRuntimeVersion": 12,
        "events": [dict(EVENT, beats=BEATS)],
        "authoringManifests": [manifest()],
        "storyScenes": SCENES,
        "marginalia": directed_marks(),
        "bleedArticles": BLEED_ARTICLES + DESK_PIECES,
        "radioBanters": RADIO_BANTERS,
        "wonderLines": WONDER_LINES,
        "notePrompts": NOTE_PROMPTS,
    }
    write(OUT, pack)
    write(MARGINS_OUT, margins_pack())
    write(PLAY_OUT, PLAY_PACK)
    write(WORDS_OUT, WORDS_PACK)
    write(ISSUE, issue())
    print(f"wrote {os.path.relpath(OUT)}: {len(SCENES)} scenes ({len(SCENES_RELICS)} relics), {len(BEATS)} beats, "
          f"{len(BLEED_ARTICLES)} articles, {len(DESK_PIECES)} desk pieces, "
          f"{sum(len(p.get('pulses', [])) for p in EVENT['phases'])} pulses, {len(WONDER_LINES)} wonder lines, "
          f"{len(NOTE_PROMPTS)} note prompts, {len(RADIO_BANTERS)} radio breaks")
    print(f"wrote {os.path.relpath(MARGINS_OUT)}: {len(UNDERTAKINGS)} ladders, {len(SPELLS)} spells, "
          f"{len(SNIPPETS)} pencilings")
    print(f"wrote {os.path.relpath(PLAY_OUT)}: {len(PLAY_PACK['leaves'])} paper leaves; "
          f"{os.path.relpath(WORDS_OUT)}: {len(WORDS_PACK['themes'])} word themes")
    owed = []
    if RADIO_OWED:
        owed.append(f"radio {len(RADIO_OWED)}/5")
    if PLATES_ATTACHED < len(STORY_PLATES):
        owed.append(f"story plates {len(STORY_PLATES) - PLATES_ATTACHED}/{len(STORY_PLATES)}")
    if not directed_marks():
        owed.append("margin marks and seasonal drawings")
    if owed:
        print("not yet recorded or drawn (left out until they are): " + ", ".join(owed))


if __name__ == "__main__":
    build()
