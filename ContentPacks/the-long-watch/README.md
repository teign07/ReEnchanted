# The Long Watch

Issue `the-long-watch-2026-12`, live 2026-12-01 for 31 days, three foreshadow days before and
seven residue days after. Story bible: `docs/december-the-long-watch.md`. Scene drafts:
`docs/december-the-long-watch-scenes.md`.

The JSON ships; the Python is where it's written. Rebuild after any change:

```
python3 ContentPacks/the-long-watch/build_pack.py
swift test --filter TheLongWatchPackTests
```

`build_pack.py` writes all four pack files and `issue.json`. Don't edit `issue.json` by hand: its
`media`, `plates` and `audio` blocks follow whatever art and recordings are in place.

| File | What's in it |
|---|---|
| `content_common.py` | ids, gates, atoms, and the scene shapes (`node`, `choice`, `recall`, `insertion`, `crossing`) |
| `content_event.py` | calendar, four phases with the Academy map, pulses and the Road, packet, the Record, the catch-up ladder |
| `content_scenes_roll.py` | 1 to 8 Dec: the Roll, the Third Stair, Gabriel Hounds, Listen Up |
| `content_scenes_short.py` | 9 to 12 Dec: Short One, the Draught, Your Own Roll, A Name Out Loud |
| `content_scenes_lights.py` | 13 to 20 Dec: Lucy Light, Riddles at the Range, the Night Before, two crossings |
| `content_scenes_watch.py` | 21 Dec: the Long Watch (the ending) and Keep Watch |
| `content_scenes_twelve.py` | 22 to 31 Dec: Frost, the Twelve Nights, the Stable, Forfeits, Wassail, interludes |
| `content_residue.py` | 1 Jan: The Last of the Twelve |
| `content_relics.py` | five keepsakes, each for a Reader who read a scene and did its crossing |
| `content_pages.py` | four classes (Boggle, Momort, Permancer, Vellum), three letters (Ambrose, Serenity, Min-seo), the Rules of the Watch |
| `content_bleed.py` | Penny's articles, classifieds, the Cast's letters |
| `content_extras.py` | 18 wonder lines for the nightly braid, 15 note prompts for the printed books |
| `content_radio.py` | five DJ breaks; script and direction in `RADIO-RECORDING.md` |
| `content_margins.py` | `margins.reenchantedpack.json`: three Cast ladders (Gwendolyn's Both File, Sit Down Ambrose, Pippa's riddles), five winter spells, thirteen pencilings |
| `content_paper.py` | `paper.editionplay.json` (four printed leaves) and `words.sentencepack.json` (winter words for the sentence helper) |
| `content_art.py` | wires in story plates, seasonal drawings and margin marks once they exist |
| `make_art_prompts.py` | writes `art-prompts.json`: 22 plates, 18 seasonal drawings, 8 marks |

Scene 0, *The First of December*, ships in November's pack as its residue.

**Rules this pack keeps** (tested in `TheLongWatchPackTests`):

- Every scene, class and letter introduces each Cast member it names and says what the Wild Hunt
  is, for a Reader arriving part way or new to the Academy.
- What the Reader really does comes back in their own words (`findingInsertion`), and what they
  skip is covered without a word of reproach (the fallback).
- Lines about November go through a recall with a fallback. Crossing memories sit on the crossing
  so they freeze only when the Reader answers.
- A weekly-recap day retires any unfinished story beat, so recap articles open on days that
  don't cut a scene short.
- Wonder lines, note prompts and sentence words stay installed after December, so none of them
  names the month.

**Art**

The built-in ImageGen briefs are in [art-prompts.json](art-prompts.json). The
plate masters in `plates/` retain their native 1024 × 1536 or 1536 × 1024
resolution. The transparent masters are in `art-masters/`.

Run `python3 ContentPacks/the-long-watch/prepare_art.py` to make the print
JPEGs, smaller in-Book scene JPEGs, and padded transparent PNGs. The script
also writes contact sheets and an inventory to `art-review/`. Then run the
pack authoring script so the issue picks up the exported assets.

**Owed before it's complete:**

- **Radio:** bj records the five breaks (`RADIO-RECORDING.md`) into `audio/`. Rebuild and each one
  joins the pack.
- **App update:** Neighbours by name in the Twelve Nights, and the wassail's standing deal.
