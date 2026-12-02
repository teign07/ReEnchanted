# The Long Watch recording sheet

Status: written 2026-11-28, **not recorded yet**. A clip ships only once its file is in `audio/`.
`build_pack.py` picks it up from there and adds it to the pack, the manifest and `issue.json`'s
`audio` block. Until then the issue installs without it.

Use the same character voices as October and November. Record speech separately from effects.
Stage directions aren't spoken. Put each take in `ContentPacks/the-long-watch/audio/` under the
filename below, in any format ElevenLabs exports. Convert the pack copies to 64 kbps mono MP3 at
44.1 kHz, levelled to about -18 LUFS, like November's. The caption is the script exactly, without
pause tags, so if a take changes a word, change the caption in `content_radio.py` to match.

| Clip | Voice | Filename | Direction |
| --- | --- | --- | --- |
| the-green-book | Wicker | `DJ_thornwave_the_long_watch_green_book_01.mp3` | Curious, a bit too pleased to be in on something; "Right." is a shrug. |
| they-are-geese | Penny | `DJ_faefi_the_long_watch_geese_01.mp3` | A notice, read exact; "I've checked" proud; "under both" with a sigh she doesn't quite mean. |
| west-windows | Euphony | `DJ_mothlight_the_long_watch_west_windows_01.mp3` | Late and low; the third sentence slower; "It might as well be you" is an invitation, not a worry. |
| cold-chalk | Wicker | `DJ_thornwave_the_long_watch_cold_chalk_01.mp3` | Morning, delighted by a mystery; Trencher's line in a fair impression of Trencher. |
| the-washing-is-back | Penny | `DJ_faefi_the_long_watch_washing_back_01.mp3` | New Year brisk; relief in the particulars; the sock line deadpan. |

**`the-long-watch.radio.the-green-book`: Wicker on Thornwave, 1 to 5 December.** "Thornwave.
Professor Boggle's got a big green book out in the Great Hall. Older than the building. She's
dusting it with a paintbrush. I asked what it's for. She said, 'Counting.'" A beat. "Counting
what? 'Everybody.'" A beat. "Right. Here's one for everybody."

**`the-long-watch.radio.they-are-geese`: Penny on Fae-Fi, after Gabriel Hounds, 6 to 11
December.** "Fae-Fi, with a notice. If you hear dogs going over the roofs at night, they're
geese. Pink-footed. I've checked. Gwendolyn says they're also the Wild Hunt's hounds, and she's
filed them under both. Either way, we'd both like you to stay in. Here's a song about birds."

**`the-long-watch.radio.west-windows`: Euphony on Mothlight Beats, 13 to 20 December, dusk and
night.** "Mothlight. It's late. If you're still up, look at the west windows. There's a candle in
every one." A pause. "Somebody's watching for whoever's out on the road tonight. It might as well
be you. Here's something slow."

**`the-long-watch.radio.cold-chalk`: Wicker on Thornwave, the Twelve Nights, 22 to 31
December.** "Thornwave. There's another riddle on the Kitchen board this morning. Cold chalk.
Nobody's owning up. Trencher says if it's the Huntsman, he can come in and do the washing up like
everybody else." A beat. "Here's one for the road."

**`the-long-watch.radio.the-washing-is-back`: Penny on Fae-Fi, residue (1 to 7 January).**
"Fae-Fi. Happy New Year. The Twelve Nights are over, and the washing's back out on the lines.
Every sock's accounted for but one. Wicker says he knows where it is. He won't say. Here's
something to start the year with."

## Integration boundaries

| Clip | Station | Gate before playback | Remove live offer |
| --- | --- | --- | --- |
| the-green-book | `thornwave` | `the-roll` phase, 1 to 5 Dec | 6 Dec |
| they-are-geese | `fae-fi` | Gabriel Hounds completed, 6 to 11 Dec | 12 Dec |
| west-windows | `mothlight-beats` | `the-lights` phase, dusk and night | End of `the-lights` |
| cold-chalk | `thornwave` | `the-twelve-nights` phase | End of issue |
| the-washing-is-back | `fae-fi` | Residue only | End of residue |

Every line is safe for every ending. The cold-chalk clip doesn't say how the last riddle was
answered, and the residue clip doesn't say whether the Huntsman was riddled, named or watched.
Serenity's mugs are never mentioned on air.
