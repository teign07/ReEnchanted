#!/usr/bin/env python3
"""No-build timing study. Emits identical inputs for the opt-in Swift desk replay.
This models opportunities, never the contents of a generated or delivered story.
"""
import argparse
import base64
import csv
import json
import math
import re
import statistics
from collections import Counter
from dataclasses import dataclass, replace
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HORIZON = 180


def source(file):
    return (ROOT / file).read_text()


def number(text, name):
    return int(re.search(rf"static let {name} = (\d+)", text)[1])


clock = source("Shared/InsideCoverState.swift")
weekly = source("Shared/MonthlyEdition.swift").split("struct WeeklyIssue:")[1]
economy = source("Shared/WorldSystems.swift").split("enum BeliefEconomyPolicy")[1]
reward_switch = economy.split("static func keepReward(for surface:")[1].split("default:")[0]
rewarded = set(re.findall(r"\.(\w+)", reward_switch.split("switch surface.type")[1]))
auto = 60 * number(clock, "automaticBraidHour") + number(clock, "automaticBraidMinute")
early = int(re.search(r"isBraidSurfaceTime\([^{}]+\{[^{}]*>= (\d+) \* 60", clock)[1]) * 60
week, fresh, minimum = [number(weekly, key) for key in ("weekDays", "freshnessDays", "minimumIssuePages")]
# Fail loudly if the assumptions behind this narrow model change.
window = source("Shared/SurfaceAndCurator.swift").split("struct NightlyBraidWindow")[1].split("struct BraidRecoveryState")[0]
app = source("InsideCoverApp/ContentView.swift")
assert "lastBraidAt ?? calendar.startOfDay(for: now)" in window
carry = number(window, "carryDays")
assert "page.createdAt > floor" in window and "!page.usedInBookOfYou" in window
assert "while !Task.isCancelled, scenePhase == .active" in app
assert "BookSchedule.shouldAutoBraid(now)" in app and "today.bookOfYou == nil" in app
assert "daysElapsed % weekDays < freshnessDays" in weekly
assert "minimumPageCount: minimumIssuePages" in weekly
assert "return 1" in reward_switch.split("switch surface.type")[1]


@dataclass(frozen=True)
class Event:
    reader: str
    day: int  # one-based, Monday start
    opened: int  # minute of day
    last: int  # last foreground check, not continuous screen time
    kind: str  # a single scripted keep, or '-' for a read-only day
    give: int = 0  # Pippa investment from this keep, assuming the pack is installed


def schedule():
    for day in range(1, HORIZON + 1):
        week_day, index = (day - 1) % 7, (day - 1) // 7
        yield Event("enthusiast", day, 720, 1320 if week_day in (0, 2, 4, 6) else 1170,
                    "souvenir", int(day <= 12))
        if week_day in (0, 3):
            yield Event("occasional", day, 750, 765, "plainPage")
        if week_day in (0, 2, 4, 6):
            # Three unreported outings are not treated as proof. Sunday's
            # session can gather Friday's written return once a braid exists.
            kind = ("wickerDare" if index % 2 else "wonderCompass") if week_day == 4 else "-"
            yield Event("adventurer", day, 960, 1320 if week_day == 6 else 1020, kind)
        # One already-written letter a week. Radio activity alone is not a keep.
        yield Event("quiet", day, 1200, 1320, "letter" if week_day == 0 else "-")
        if not 50 <= day <= 91 and week_day < 5:
            yield Event("returning", day, 990, 1320 if week_day == 2 else 1110, "souvenir")


def replay(events, policy="observed-hours"):
    """Assume every eligible attempt succeeds. A receipt here is synthetic."""
    first = None
    loose, bundles = [], []
    missed = []
    for e in events:
        if e.kind != "-":
            loose.append(e.day)
        if e.last < auto and policy != "late-check":
            if policy != "manual-evening" or e.last < early:
                continue
        pending = [d for d in loose if (first is not None and e.day - d <= carry) or d == e.day]
        if not pending:
            continue
        if first is None:
            missed = [d for d in loose if d < e.day]
            first = e.day
        if bundles:
            missed.extend(d for d in loose if d not in pending)
        bundles.append((e.day, pending))
        loose = []
    same = sum(day in pages for day, pages in bundles)
    delayed = sum(len(pages) for _, pages in bundles) - same
    if first is None:
        # These pages remain in the archive, but the first braid's midnight
        # floor has already passed them by the end of the study.
        missed = [d for d in loose if d < HORIZON]
        loose = [d for d in loose if d == HORIZON]
    assert same + delayed + len(missed) + len(loose) == sum(e.kind != "-" for e in events)
    return bundles, same, delayed, missed, loose


def note_cast():
    # Dictionary Rebellion installed, no visiting guest or custom members.
    narrative = source("Shared/NarrativeCore.swift")
    cast = []
    for group in ("coreEntities", "dictionaryRebellionCast"):
        rows = narrative.split("private static let " + group + ":")[1].split("\n    ]")[0]
        cast.extend(re.findall(r'entity\(\s*"([^"]+)",\s*"[^"]+",\s*\.character\b', rows))
    assert len(set(cast)) == len(cast) and "pippa-pilcrow" in cast and "ambrose-trencher" in cast
    desk = source("Shared/WritingDesk.swift")
    assert "desk.drawer.suffix(3)" in desk and "min(12, belief[entity.id] ?? 0))) / 6" in desk
    assert "priorityCharacterIDs" not in desk.split("static func speaker(for pageID:")[1].split("func settled")[0]
    return sorted(cast)


def note_draw(key, actor, belief):
    value = 0xCBF29CE484222325
    for byte in f"{key}|{actor}".encode():
        value = ((value ^ byte) * 0x100000001B3) % (1 << 64)
    unit = ((value >> 12) + 0.5) / (1 << 52)
    return -math.log(unit) / (1 + max(-3, min(12, belief)) / 6)


def pippa_draws(events, invest):
    # One fresh souvenir per draw, with the last three speakers resting.
    cast = note_cast()
    target = "pippa-pilcrow"
    speakers, belief = [], 0
    for e in events:
        belief += e.give if invest else 0
        def draw(actor):
            return note_draw(f"{e.reader}-{e.day}", actor, belief if actor == target else 0)
        speakers.append(min((a for a in cast if a not in speakers[-3:]), key=draw))
    return speakers.count(target)


def check_note_cast():
    # No resting speakers here. Change just one weight on identical inputs.
    cast = note_cast()
    target = "pippa-pilcrow"
    neutral, gifted = Counter(), Counter()
    for index in range(4096):
        key = f"souvenir-{index}"
        scores = {actor: note_draw(key, actor, 0) for actor in cast}
        ordinary = min(scores, key=scores.get)
        neutral[ordinary] += 1
        scores[target] = note_draw(key, target, 12)
        favored = min(scores, key=scores.get)
        assert favored in (ordinary, target)
        gifted[favored] += 1
    assert set(neutral) == set(cast) and gifted[target] > neutral[target]
    print(f"Souvenir writers {len(neutral)}/{len(cast)}, Pippa in 4096 draws at 0 and 12 Belief",
          neutral[target], gifted[target])


def report(name, events):
    keeps = [e for e in events if e.kind != "-"]
    bundles, same, delayed, missed, loose = replay(events)
    manual = replay(events, "manual-evening")[0]
    control = replay(events, "late-check")[0]
    assert len(control) == len(keeps)
    # Anchor at first keep. Upper bound before editorial selection.
    anchor = keeps[0].day
    full = (HORIZON - anchor) // week
    by_week = Counter((e.day - anchor) // week for e in keeps)
    ready = [i for i in range(full) if by_week[i] >= minimum]
    seen = [i for i in ready if any(0 <= e.day - anchor - (i + 1) * week < fresh for e in events)]
    weeks_with_braid = len({(day - anchor) // week for day, _ in bundles if day < anchor + full * week})
    print(name, len(events), len(keeps), sum(e.kind in rewarded for e in keeps),
          len(bundles), same, delayed, len(missed), len(loose), len(manual), len(control),
          len(ready), len(seen), weeks_with_braid, sep="\t")
    if name == "returning":
        assert all(not (50 <= e.day <= 91) for e in events)
        assert all(not (50 <= day <= 91) for day, _ in bundles)
    return {day: pages for day, pages in bundles}


# Mon 7 Sep to Fri 5 Mar. Three real event packs, with no invented spring issues.
START = date(2026, 9, 7)
CAP = number(source("Shared/BraidScenePlan.swift"), "worldItemLimit")
assert "passagesPerNight = BraidScenePlanBuilder.worldItemLimit" in source("Shared/MonthlyIssueNativeContent.swift")


def phase_routes():
    """Conditional workload, not a prediction of the curator's selections.

    Follow the first branch of each phase opener to its terminal node. Archive
    each kept node, but only queue an actual braidText. Read missing prerequisites
    as public reports only when their report-then-continue deadline has passed.
    """
    routes = []
    for path in sorted((ROOT / "ContentPacks").glob("*/*.reenchantedevents.json")):
        pack = json.loads(path.read_text())
        manifest = pack["authoringManifests"][0]
        event = pack["events"][0]
        cal = event["calendar"]
        start = date(cal["startYear"], cal["startMonth"], cal["startDay"])
        first = (start - START).days + 1
        boundaries = [first + round(p["startsAtProgress"] * cal["durationDays"]) for p in event["phases"]]
        boundaries.append(first + cal["durationDays"])
        scenes = {s["id"]: s for s in pack["storyScenes"]}
        for index, phase in enumerate(manifest["phasePlans"]):
            assert phase["phaseID"] == event["phases"][index]["id"]
            scene = scenes[phase["openingContentID"]]
            atom = next(a for a in manifest["content"] if a["id"] == scene["id"])
            passages = []
            for dependency in atom["dependencies"]:
                missed = scenes[dependency["contentID"]]
                assert dependency["failurePolicy"] == "reportThenContinue"
                assert boundaries[index] - first > missed["reportAfterLiveDay"]
                passages.append(dict(content=missed["id"], node="report", text=missed["report"], report=True))
            nodes = {n["id"]: n for n in scene["nodes"]}
            node = scene["nodes"][0]
            leaves = []
            while node:
                assert not any(leaf["id"] == node["id"] for leaf in leaves)
                choice = (node.get("choices") or [{}])[0]
                leaves.append(dict(id=node["id"], body=node["body"], choice=choice.get("id")))
                text = choice.get("braidText") or node.get("braidText")
                if text:
                    passages.append(dict(content=scene["id"], node=node["id"], text=text, report=False))
                target = choice.get("nextNodeID") or node.get("nextNodeID")
                node = nodes[target] if target else None
            routes.append((boundaries[index], boundaries[index + 1], leaves, passages))
    return sorted(routes)


def issue_replay(events, routes, *, gemma=True, extra_notes=False, recover=True):
    """Model only the timing boundary and binding. No prose is generated."""
    itinerary = {}
    for start, end, nodes, texts in routes:
        slot = next((e.day for e in events if start <= e.day < end), None)
        if slot is not None:
            itinerary[slot] = (nodes, texts)
    pending, held, rows, completed = [], [], [], []
    first = None
    reader_days, reader_used, queued, consumed = set(), set(), {}, set()
    waits = []
    last_note = -14
    recovered = 0

    def queued_on(t):
        return queued[(t["content"], t["node"])]

    def bind(night, performed, pages, batch):
        nonlocal first
        assert len(batch) <= CAP
        completed.append((night, bool(pages), len(batch), len(set(pages) & reader_days)))
        first = first or night
        assert reader_used.isdisjoint(pages)
        reader_used.update(reader_days.intersection(pages))
        for t in batch:
            identity = (t["content"], t["node"])
            assert identity not in consumed
            consumed.add(identity)
            waits.append(performed - queued_on(t))
            pending.remove(t)
        held.clear()

    for e in events:
        # Opening precedes today's writing. All five schedules start before
        # 21:30. One historical window can close without taking tonight's slot.
        assert e.opened < auto
        catch_day, restored = None, []
        if recover and gemma and held and e.day - held[-1] <= carry:
            catch_day = held[-1]
            history = [t for t in pending if queued_on(t) <= catch_day]
            priority = sorted(history, key=lambda t: catch_day - queued_on(t) > carry)
            restored = sorted(priority[:CAP], key=queued_on)
            bind(catch_day, e.day, [catch_day], restored)
            recovered += 1
        nodes, texts = itinerary.get(e.day, ([], []))
        for t in texts:
            assert t["node"] != "report" or t["report"]
            identity = (t["content"], t["node"])
            assert identity not in queued
            queued[identity] = e.day
        pending.extend(texts)
        # A speculative Gemma note enters the window only if kept. Give this
        # sensitivity case one additional accepted note every other week.
        extra = extra_notes and e.day - last_note >= 14 and e.last >= auto and e.kind == "-"
        if extra:
            last_note = e.day
        if e.kind not in ("-", "letter"):
            reader_days.add(e.day)
        if e.kind != "-" or nodes or extra:
            held.append(e.day)
        in_scope = [d for d in held if d == e.day or (first is not None and e.day - d <= carry)]
        ready = e.last >= auto and bool(in_scope or pending)
        # AppBraider propagates failure. Only an authored-only night bypasses
        # the model. A failed mixed attempt does not consume either source.
        success = ready and (gemma or not in_scope)
        # The newest issue gets first claim after a long absence. Publication
        # remains chronological, with older matter printed as dated history.
        priority = sorted(pending, key=lambda t: e.day - queued_on(t) > carry)
        batch = sorted(priority[:CAP], key=queued_on) if success else []
        if success:
            bind(e.day, e.day, in_scope, batch)
        rows.append(dict(day=e.day, nodes=nodes, passages=texts, expected=success,
                         recoveredDay=catch_day, recoveredText=[t["text"] for t in restored],
                         carried=[t["text"] for t in batch], expectedPages=in_scope if success else []))
    assert len({d for d, *_ in completed}) == len(completed)
    assert len(consumed) + len(pending) == len(queued)
    counts = dict(phases=len(itinerary), bound=len(completed), recovered=recovered, withReader=sum(r > 0 for _, _, _, r in completed),
                  readerKeepsUsed=len(reader_used), authoredOnly=sum(not pages for _, pages, _, _ in completed),
                  mixed=sum(pages and n > 0 for _, pages, n, _ in completed),
                  passages=len(consumed), waiting=len(pending), longestBoundWaitDays=max(waits, default=None))
    return rows, counts


def saved_october():
    """Audit what survived in the saved bodies, not just the plan or its tags."""
    nights = json.loads(source("docs/fixtures/real-braids-october-2026.json"))
    assert [n["day"] for n in nights] == [date(2026, 10, d).isoformat() for d in range(1, 32)]
    example = json.loads(source("docs/fixtures/landing-braid-example-october-2026.json"))
    # The public excerpt is from an earlier run. Check both against the
    # simulated inputs, allowing for the shift from first to second person.
    anchors = ("bakery cat", "mapping the street by smell", "The mirror said", "the end piece")
    sources = " ".join(p["userInput"] for p in [example["earlierPage"], *example["pages"]])
    assert all(phrase in sources for phrase in anchors)
    assert (date.fromisoformat(example["day"]) - date.fromisoformat(example["earlierPage"]["day"])).days == 21
    for story in (example["braid"], nights[22]):
        assert story["day"] == example["day"] and all(phrase in story["body"] for phrase in anchors)
    print("Bakery details in each saved version:", len(anchors), "same body:", example["braid"]["body"] == nights[22]["body"])
    stats = Counter()
    findings = Counter()
    shares = []
    for night in nights:
        tags, body = night["tags"], night["body"]
        assert "gemma" in tags and night["path"] == "wonder"
        ids = {base64.b64decode(t.split(":", 1)[1]).decode() for t in tags if t.startswith("authored-braid-receipt:")}
        receipts = [json.loads(base64.b64decode(t.split(":", 1)[1])) for t in tags if t.startswith("authored-publication-receipt:")]
        assert ids == {r["id"] for r in receipts}
        assert len(ids) == len(receipts) <= CAP
        if receipts:
            shares.append(sum(len(r["storyText"].split()) for r in receipts) / len(body.split()))
        for r in receipts:
            stats["once" if body.count(r["storyText"]) == 1 else "missingOrRepeated"] += 1
        stats["nightsWithPassageAndLivedClaim"] += int(bool(receipts) and any(t.startswith("braid-claim:lived:") for t in tags))
        stats["livedClaim"] += int(any(t.startswith("braid-claim:lived:") for t in tags))
        stats["jobFallback"] += int("braid-wonder-fallback" in tags)
        findings.update(set(night["findings"]))
    print("October saved:", len(nights), "with passages:", len(shares), "half or more:", sum(x >= .5 for x in shares),
          "median share:", round(statistics.median(shares), 3), dict(stats), sorted(findings.items()))
    assert not stats["missingOrRepeated"]


def issues(roster, names, output):
    routes = phase_routes()
    paired = []
    for name in names:
        events = [e for e in roster if e.reader == name]
        rows, measures = issue_replay(events, routes)
        _, evening = issue_replay(events, routes, recover=False)
        print("Evening only", name, evening)
        print("Phase route", name, measures)
        for gemma, notes in ((False, False), (True, True)):
            _, scenario = issue_replay(events, routes, gemma=gemma, extra_notes=notes)
            print("  " + ("extra keeps" if notes else "model unavailable"), scenario)
        paired.append(dict(name=name, rows=rows))
    if output:
        output.write_text(json.dumps(paired, ensure_ascii=False, indent=2) + "\n")
    saved_october()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--events", type=Path, help="write the TSV for ReaderJourneyPlaySimulationTests")
    parser.add_argument("--issues", type=Path, help="write monthly receipt fixtures for Swift replay")
    args = parser.parse_args()
    roster = list(schedule())
    assert len({(e.reader, e.day) for e in roster}) == len(roster)
    print("reader\topens\tkeeps\trewarded\tauto\tsame\tlater\toutsideWindow\tloose\tmanual18\tlateCheck\tweeks2+\tfreshWindows\tweeksWithBraid")
    rows = []
    for name in dict.fromkeys(e.reader for e in roster):
        events = [e for e in roster if e.reader == name]
        receipts = report(name, events)
        for e in events:
            rows.append([name, e.day, e.opened, e.last, e.kind, e.give,
                         ",".join(map(str, receipts.get(e.day, []))) or "-"])
    # Paired controls differ only in foreground timing, never in what was kept.
    for name in ("occasional", "adventurer", "returning"):
        original = [e for e in roster if e.reader == name]
        first = next(e.day for e in original if e.kind != "-")
        shifted = [replace(e, last=auto + 5) if e.day == first else e for e in original]
        print(name, "auto attempts with one extra late visit on first keep:", len(replay(shifted)[0]))
    group = [e for e in roster if e.reader == "enthusiast"]
    print("Isolated Pippa draws, neutral then invested:", pippa_draws(group, False), pippa_draws(group, True))
    check_note_cast()
    issues(roster, dict.fromkeys(e.reader for e in roster), args.issues)
    if args.events:
        with args.events.open("w", newline="") as out:
            writer = csv.writer(out, delimiter="\t", lineterminator="\n")
            writer.writerow(["reader", "day", "open", "last", "kind", "give", "expectedPending"])
            writer.writerows(rows)


if __name__ == "__main__":
    main()
