#!/usr/bin/env python3
"""Compare saved synthetic braid prose with the inputs and choice receipts it cites.

This reports three separate evidence levels: saved contribution IDs,
words present in saved prose (appearance), and Reader recognition (unobserved).
It cannot establish that a real Reader noticed or valued a callback.
"""

import argparse
import base64
import json
import re
import sys
from pathlib import Path


DEFAULT_ROOT = Path(__file__).resolve().parents[1]
STOP = {
    "about", "after", "again", "been", "being", "could", "from", "have",
    "into", "just", "more", "only", "said", "some", "than", "that", "their",
    "them", "then", "there", "these", "they", "this", "through", "very",
    "what", "when", "where", "which", "while", "with", "would", "your",
}


def tokens(text):
    return [word.casefold() for word in re.findall(r"[\w']+", text, flags=re.UNICODE)]


def specific_terms(text):
    return {word for word in tokens(text) if len(word) >= 4 and word not in STOP}


def cited_page_ids(story):
    prefixes = ("braid-plan-evidence:", "braid-contribution-page:")
    return {
        tag[len(prefix):]
        for tag in story.get("tags", [])
        for prefix in prefixes
        if tag.startswith(prefix)
    }


def report_personal(story, pages, label):
    body = story.get("body", "")
    body_words = set(tokens(body))
    cited = cited_page_ids(story)
    for page in pages:
        source = page.get("userInput", "")
        terms = specific_terms(source)
        overlap = len(terms & body_words)
        coverage = overlap / len(terms) if terms else 0.0
        exact = bool(source.strip()) and source.casefold() in body.casefold()
        selected = page.get("id") in cited
        print(
            f"PERSONAL|{label}|day={story.get('day')}|page={page.get('id')}"
            f"|cited={str(selected).lower()}|exactText={str(exact).lower()}"
            f"|distinctiveTokenCoverage={coverage:.3f}|readerRecognition=unobserved"
        )


def landing_audit(path):
    data = json.loads(path.read_text(encoding="utf-8"))
    for key, pages in (("braid", [data["earlierPage"], *data["pages"]]),
                       ("laterBraid", data["laterPages"])):
        # No future entries or Book-written Pages counted as personal writing.
        report_personal(data[key], [p for p in pages if p["origin"] == "userAuthored"], key)


def monthly_audit(stories_path, route_path):
    stories = json.loads(stories_path.read_text(encoding="utf-8"))
    # A route is a hypothetical branch. Compare by content and exact passage,
    # never merge the synthetic reader's play date with the lab Reader's date.
    routes = json.loads(route_path.read_text(encoding="utf-8")) if route_path else []
    route_texts = {(p["content"], p["text"]) for route in routes for row in route["rows"]
                   for p in row["passages"] if not p["report"]}
    seen = set()
    for story in stories:
        tags = story["tags"]
        covered = {base64.b64decode(t.split(":", 1)[1]).decode()
                   for t in tags if t.startswith("authored-braid-receipt:")}
        for tag in tags:
            if not tag.startswith("authored-publication-receipt:"):
                continue
            receipt = json.loads(base64.b64decode(tag.split(":", 1)[1]))
            if not receipt.get("choiceID") or receipt["state"] == "reported":
                continue
            key = receipt["id"]
            text = receipt["storyText"]
            if key not in covered or key in seen or not text:
                raise ValueError(f"Missing or repeated choice receipt on {story['day']}")
            seen.add(key)
            appearances = story["body"].count(text)
            matched = (receipt["contentID"], text) in route_texts
            route = str(matched).lower() if route_path else "unchecked"
            print(f"CHOICE|day={story['day']}|scene={receipt['contentID']}|choice={receipt['choiceID']}"
                  f"|exactAppearances={appearances}|sameAsScriptedBranch={route}|readerRecognition=unobserved")
            if appearances != 1:
                raise ValueError(f"Choice passage appears {appearances} times on {story['day']}")
    print(f"CHOICES|uniqueSavedChoices={len(seen)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--landing",
        type=Path,
        default=DEFAULT_ROOT / "docs/fixtures/landing-braid-example-october-2026.json",
        help="saved landing example with its synthetic source Pages",
    )
    parser.add_argument(
        "--stories",
        type=Path,
        default=DEFAULT_ROOT / "docs/fixtures/real-braids-october-2026.json",
        help="saved story JSON array",
    )
    parser.add_argument(
        "--monthly-input",
        type=Path,
        help="optional --issues JSON emitted by reader-loop-audit.py",
    )
    args = parser.parse_args()
    try:
        landing_audit(args.landing)
        monthly_audit(args.stories, args.monthly_input)
        print("EVIDENCE|citation=saved-tags|appearance=fixture-text|readerRecognition=unobserved")
    except (OSError, ValueError, TypeError) as error:
        print(f"saved-story-consequence-audit: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
