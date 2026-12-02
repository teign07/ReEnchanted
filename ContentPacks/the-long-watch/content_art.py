"""December art: story plates on the scenes, the season's drawings, and the directed margin marks.

Nothing here is generated. make_art_prompts.py writes the prompts; once a picture is made and
prepared into story-art/, seasonal-marginalia/ or marginalia/, this module wires it in on the
next build. A picture that isn't there yet is simply left out, so the issue installs without it.
"""

import os

from content_common import PACK_ID, EVENT_ID, atom, dec, needs

HERE = os.path.dirname(os.path.abspath(__file__))
CABINET_ID = "the-long-watch-margins"
TEMPLATES = ["harbor_field_note", "creature_comfort", "home_vessel", "good_company",
             "academy_field_study", "rest_and_quiet"]

# A plate belongs to the passage it shows: the scene's moment, never its ending.
STORY_PLATES = {
    "the-roll": ("entry", "The Roll of the House"),
    "gabriel-hounds": ("entry", "Gabriel hounds"),
    "lucy-light": ("the-windows", "Lucy light"),
    "riddles": ("the-game", "Riddles at the range"),
    "the-night-before": ("the-roof", "Three mugs"),
    "the-long-watch": ("the-hunt", "The longest night"),
    "frost": ("entry", "Frost"),
    "midnight-stable": ("midnight", "Midnight in the stable"),
    "forfeits": ("the-forfeits", "Forfeits"),
    "wassail": ("the-noise", "Wassail"),
}


def _exists(*parts):
    return os.path.exists(os.path.join(HERE, *parts))


def attach_story_plates(scenes):
    by_id = {scene["id"]: scene for scene in scenes}
    attached = 0
    for name, (node_name, caption) in STORY_PLATES.items():
        scene_id = f"{EVENT_ID}.scene.{name}"
        if not _exists("story-art", f"scene.{scene_id}.jpg"):
            continue
        scene = by_id[scene_id]
        node_id = f"{scene_id}.{node_name}"
        node = next(node for node in scene["nodes"] if node["id"] == node_id)
        media_id = f"{EVENT_ID}.story-art.v1.scene.{scene_id}"
        node["illustration"] = {
            "id": media_id, "kind": "renderedImageFile",
            "reference": "{{asset-path:" + media_id + "}}",
            "caption": caption, "sourceID": "monthly-story-plate", "metadata": {},
        }
        attached += 1
    return attached


# Tags describe the actual objects; the shared resolver decides where they go.
SEASONAL = {
    "candle-saucer": ("watercolor", ["candle", "light", "window"]),
    "brass-snuffer": ("scribble", ["candle", "snuffer", "dark"]),
    "green-roll": ("watercolor", ["book", "roll", "names"]),
    "roll-card": ("fieldNote", ["card", "name", "roll"]),
    "goose-feather": ("botanical", ["feather", "goose", "sky"]),
    "chalk-stub": ("scribble", ["chalk", "riddle", "cold"]),
    "frost-fern": ("texture", ["frost", "window", "cold"]),
    "kettle": ("watercolor", ["kettle", "kitchen", "somebody"]),
    "iron-key": ("scribble", ["key", "door", "house"]),
    "string-knots": ("scribble", ["string", "time", "count"]),
    "tin-mug": ("watercolor", ["mug", "tea", "roof"]),
    "star-map": ("fieldNote", ["map", "star", "night"]),
    "holly-sprig": ("botanical", ["holly", "winter", "green"]),
    "wassail-bowl": ("watercolor", ["wassail", "cider", "apple"]),
    "toast-in-branches": ("botanical", ["apple", "tree", "toast"]),
    "odd-sock": ("scribble", ["sock", "washing", "twelve-nights"]),
    "lantern": ("watercolor", ["lantern", "light", "road"]),
    "hoofprint": ("texture", ["hoof", "frost", "hunt"]),
}

# The small story marks follow witnessed scenes; the last one waits for residue.
MARKS = [
    ("owl-lectern", "the-roll", "the-roll", dec(3), dec(11), "live"),
    ("both-labels", "gabriel-hounds", "the-roll", dec(6), dec(11), "live"),
    ("one-short", "short-one", "the-roll", dec(9), dec(11), "live"),
    ("saucer-row", "lucy-light", "the-lights", dec(13), dec(20), "live"),
    ("chalk-question", "riddles", "the-lights", dec(16), dec(20), "live"),
    ("three-mugs", "the-night-before", "the-lights", dec(20), dec(20), "live"),
    ("candle-held", "the-long-watch", "the-twelve-nights", dec(22), dec(31), "live"),
    ("apple-toast", "wassail", None, None, None, "residue"),
]


def _ready_seasonal():
    return {name: v for name, v in SEASONAL.items() if _exists("seasonal-marginalia", f"{name}.png")}


def _ready_marks():
    return [row for row in MARKS if _exists("marginalia", f"{row[0]}.png")]


def asset(name, *, directed=False, role="fieldNote", subjects=()):
    media_id = f"{EVENT_ID}.{'mark' if directed else 'seasonal'}.v1.{name}"
    tags = ["monthly-content", "december-2026", f"event:{EVENT_ID}", "winter", name] + list(subjects)
    if directed:
        tags += ["monthly-margin", "ink"]
    return {
        "id": f"{EVENT_ID}.{'margin' if directed else 'seasonal'}.{name}",
        "assetName": "{{asset-path:" + media_id + "}}", "kind": "doodle",
        "tags": tags, "supportedTemplates": TEMPLATES,
        "defaultOpacity": 1.0, "canTint": False, "directedOnly": directed,
        "placementTrigger": {"months": [12], "issueYear": 2026} if not directed else None,
        "leafTraits": {
            "semanticRole": role, "aspectRatio": 1.0,
            "preferredAnchors": ["lowerField"] if directed else ["middleLeading", "lowerLeading", "lowerField"],
            "crop": "contain", "blend": "normal", "visualWeight": 0.93,
            "allowsTextOverlap": False, "tintStrength": 0.0,
            "subjectTags": ["winter", name] + list(subjects),
        },
    }


def marginalia_cabinet():
    seasonal = _ready_seasonal()
    marks = _ready_marks()
    if not seasonal and not marks:
        return None
    return {
        "id": CABINET_ID, "displayName": "December 2026 · The Long Watch",
        "version": "1.0", "author": "The Book", "availability": "userImported",
        "supportedTemplates": TEMPLATES,
        "backgrounds": [], "paperScraps": [], "stamps": [], "tape": [], "overlays": [],
        "fallbackPhrases": [],
        "doodles": [asset(name, role=role, subjects=tags) for name, (role, tags) in seasonal.items()]
                   + [asset(row[0], directed=True) for row in marks],
    }


def directed_marks():
    return [{
        "id": f"{EVENT_ID}.margin.{name}", "packID": PACK_ID, "eventID": EVENT_ID,
        "assetPackID": CABINET_ID, "assetID": f"{EVENT_ID}.margin.{name}",
        "text": "", "tags": [EVENT_ID, "authored-margin", "winter", name],
        "targetPageTypes": ["plainPage", "bookOfYou", "narrativeOS", "packPage"],
        "targetContentIDs": [], "targetTagsAny": ["night", EVENT_ID, "winter"],
    } for name, *_ in _ready_marks()]


def marginalia_atoms():
    return [atom(
        f"{EVENT_ID}.margin.{name}", name.replace("-", " ").capitalize(),
        "marginalia", "marginalia", phase, start, end, stage=lifecycle,
        priority="ambient", tags=["monthly-margin", "winter"],
        dependencies=[needs(f"{EVENT_ID}.scene.{scene}", policy="wait")],
        # After the month a mark is a receipt for readers who were there; the
        # device refuses the whole issue if residue speaks to everyone.
        voice="participantReceipt" if lifecycle == "residue" else "immediate",
        extra={"isRequired": False, **({"audience": "participants"} if lifecycle == "residue" else {})},
    ) for name, scene, phase, start, end, lifecycle in _ready_marks()]


def media_rules():
    """The issue.json `media` and `plates` entries for whatever art is in place."""
    media = []
    if _ready_marks():
        media.append({"prefix": f"{EVENT_ID}.mark.v1.", "directory": "marginalia", "suffix": ".png"})
    if _ready_seasonal():
        media.append({"prefix": f"{EVENT_ID}.seasonal.v1.", "directory": "seasonal-marginalia", "suffix": ".png"})
    if any(_exists("story-art", f"scene.{EVENT_ID}.scene.{name}.jpg") for name in STORY_PLATES):
        media.append({"prefix": f"{EVENT_ID}.story-art.v1.", "directory": "story-art", "suffix": ".jpg"})
    plates = None
    if os.path.isdir(os.path.join(HERE, "publication-plates")) and os.listdir(os.path.join(HERE, "publication-plates")):
        plates = {"prefix": f"{EVENT_ID}.v1.plate.", "directory": "publication-plates"}
    return media, plates
