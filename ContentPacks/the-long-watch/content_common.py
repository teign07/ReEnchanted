"""Shared helpers for December's pack: ids, gates, atoms, and the scene shapes.

Live day 0 is Tuesday 1 December 2026. The solstice, Monday 21 December, is live day 20.
"""

PACK_ID = "the-long-watch-december-2026"
EVENT_ID = "the-long-watch"
DETAIL = "The Long Watch · December 2026"

PHASE_ROLE = {
    "the-roll": "setup",
    "the-lights": "buildup",
    "the-watch": "climax",
    "the-twelve-nights": "aftermath",
}


def dec(date):
    """The live day for a date in December 2026. January is residue, gated by stage."""
    assert 1 <= date <= 31
    return date - 1


def world_gate(stage="live", min_day=None, max_day=None):
    world = {
        "eventIDs": [EVENT_ID], "runIDs": [], "phaseIDs": [], "phaseRoles": [],
        "lifecycleStages": [stage], "activationModes": [],
    }
    if min_day is not None:
        world["minimumLiveDay"] = min_day
    if max_day is not None:
        world["maximumLiveDay"] = max_day
    return {"allOf": [{"kind": "worldEvent", "worldEvent": world}], "anyOf": [], "noneOf": []}


def placement(phase=None, stage="live"):
    p = {"lifecycleStage": stage}
    if phase:
        p["phaseID"] = phase
        p["phaseRole"] = PHASE_ROLE[phase]
    return p


def atom(id, title, kind, channel, phase, min_day, max_day, *, interaction="none", priority="featured",
         voice="immediate", occurrence=None, tags=(), dependencies=(), stage="live", extra=None):
    a = {
        "id": id,
        "title": title,
        "reference": {"kind": kind, "id": id},
        "channel": channel,
        "placement": placement(phase, stage),
        "audience": "everyone",
        "voice": voice,
        "interaction": interaction,
        "priority": priority,
        "gate": world_gate(stage, min_day, max_day),
        "occurrence": occurrence or {"kind": "oncePerRun"},
        "dependencies": list(dependencies),
        "productionStatus": "ready",
        "isRequired": True,
        "tags": [EVENT_ID] + list(tags),
    }
    if extra:
        a.update(extra)
    return a


def needs(content_id, state="completed", policy="reportThenContinue"):
    return {"contentID": content_id, "requiredState": state, "scope": "sameRun",
            "minimumOccurrences": 1, "failurePolicy": policy}


def memory(entity, key, text, aside=None, gossip=None):
    m = {"entityID": entity, "key": key, "memory": text}
    if aside:
        m["aside"] = aside
    if gossip:
        m["gossip"] = gossip
    return m


# MARK: Scene shapes

def choice(id, title, result, braid, tags, next_node=None, memories=()):
    c = {"id": id, "title": title, "prompt": title, "result": result, "effectLine": "",
         "consequenceTags": [f"{EVENT_ID}:{t}" for t in tags], "braidText": braid}
    if next_node:
        c["nextNodeID"] = next_node
    if memories:
        c["castMemories"] = list(memories)
    return c


def node(id, title, body, prompt, choices=(), braid=None, memories=(), next_node=None, recalls=(),
         insertion=None, carry=None):
    n = {"id": id, "title": title, "body": body, "prompt": prompt, "choices": list(choices)}
    if next_node:
        n["nextNodeID"] = next_node
    if braid:
        n["braidText"] = braid
    if memories:
        n["castMemories"] = list(memories)
    if recalls:
        for r in recalls:
            assert body.count(r["marker"]) == 1, f"{id}: recall marker {r['marker']} must appear once"
        n["recalls"] = list(recalls)
    if insertion:
        assert body.count(insertion["marker"]) == 1, f"{id}: insertion marker must appear once"
        n["findingInsertion"] = insertion
    if carry:
        n["carryForward"] = carry
    return n


def recall(marker, entity, options, fallback=""):
    """`options` is [(memory key, line)]: the first one the Cast member remembers wins."""
    r = {"marker": marker, "options": [{"key": k, "line": line} for k, line in options], "fallback": fallback}
    if entity:
        r["entityID"] = entity
    return r


def insertion(crossing_id, marker, template, fallback):
    """The Reader's own sentence from a crossing they answered, quoted into a later node."""
    assert "{sentence}" in template
    return {"contentID": crossing_id, "marker": marker, "quotationTemplate": template,
            "fallback": fallback, "interpretations": {}}


def scene(id, title, nodes, *, room, cast, report, report_after, prompt="Read on.", tags=(), memories=()):
    s = {
        "id": id, "packID": PACK_ID, "eventID": EVENT_ID, "title": title,
        "opening": nodes[0]["body"], "prompt": prompt, "detail": DETAIL, "choices": [],
        "entities": ["The Book"], "tags": [EVENT_ID, "academy"] + list(tags),
        "reportAfterLiveDay": report_after, "report": report, "roomID": room, "castIDs": list(cast),
        "nodes": list(nodes),
    }
    if memories:
        s["castMemories"] = list(memories)
    return s


def crossing(id, title, opening, invitation, return_prompt, braid, kept, memories=(), cast=()):
    """A real-world ask. Its Cast memories sit on the scene, so they freeze only when the
    Reader's return is answered, never when the invitation's kept."""
    c = {
        "id": id, "packID": PACK_ID, "eventID": EVENT_ID, "title": title, "opening": opening,
        "prompt": "Take this with you.", "detail": "", "choices": [], "entities": ["The Book"],
        "tags": [EVENT_ID, "real-world-crossing"], "missionInvitation": invitation,
        "missionReturnPrompt": return_prompt, "responsePlaceholder": return_prompt,
        "braidText": braid, "missionKeptResponse": kept, "allowsFindingUse": True,
    }
    if memories:
        c["castMemories"] = list(memories)
    who = list(cast) or sorted({m["entityID"] for m in memories})
    if who:
        c["castIDs"] = who
    return c


def scene_atom(s, phase, min_day, max_day, priority="spine", deps=(), finish_by=None):
    """`finish_by`: a Reader who opened the scene may finish it through this live day."""
    a = atom(s["id"], s["title"], "storyScene", "storyScene", phase, min_day, max_day,
             interaction="choice", priority=priority, occurrence={"kind": "untilResolved"},
             tags=("story",), dependencies=deps)
    if finish_by is not None:
        a["storyContinuation"] = {"placement": {"lifecycleStage": "live"},
                                  "gate": world_gate("live", min_day, finish_by)}
    return a


def crossing_atom(c, phase, start, end, return_end):
    a = atom(c["id"], c["title"], "storyScene", "storyScene", phase, start, end,
             interaction="fieldMission", priority="featured", occurrence={"kind": "untilResolved"},
             tags=("crossing",))
    a["missionReturn"] = {
        "placement": {"lifecycleStage": "live"},
        "gate": world_gate("live", start, return_end),
    }
    return a
