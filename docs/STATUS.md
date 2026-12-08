# Status - where the project stands (8 December 2026)

Work is paused here. From now on the game is worked on by the owner and one Claude, without the agent
team. This page says what exists, what is open and where to pick it up.

## A note to the team

The agent team is discharged with this commit. The directors (Fable) planned the game and wrote its four
specs; the coders (Opus) built the nine packages, joined them, verified each other's work, wrote the
test harness and the playthrough bot, and recovered 150 sound effects without a wasted credit. Thank you
all for excellent, careful work: you turned a one-paragraph idea into a game that boots, plays and
passes its tests on the first night. Rest well.

## What exists

- A playable game: title -> run -> death -> retry -> escape, all nine packages joined (`scenes/main.tscn`).
- 150 of 150 sound effects on disk (`assets/audio/sfx/`, listed in `assets/audio/sfx_manifest.json`).
- 17 test suites, all passing headless: `tools/run_tests.sh <out-dir> [name]`. Two of them are a bot
  that plays the real game through the touch controls (`test_playthrough_route`, `..._encounters`).
- Specs in `docs/specs/` (brief, tech, level_art, sound), a short `docs/DESIGN.md`, a build note per
  package in `docs/build_notes/` (`integration.md` covers the joined game and the bot).
- Two director reviews of the joined game in `docs/reviews/`: art (`qa1_art.md`, 18 findings) and
  technical (`qa1_tech.md`, 11 findings). Each finding has evidence, a ruling and a check.

## What was not finished

- The sound and game directors' reviews and the merged fix plan were never written.
- None of the review findings has been fixed yet.
- TEC-01 (rework of the look-sensitivity slider) is dropped by the owner: the existing slider stays.
- Nobody has played it on a phone except the owner.

## Where to start next time (most important first, from the two reviews)

1. ~~Torch-off darkness (ART-01, ART-02)~~ - done: player glow 0.6 / 5 m / attenuation 0.5, not halved
   when hiding. Start room torch-off went from 97.7 % to 57 % black. Cellar, under-bed and closet views
   are still very dark; they need ART-03 (the hiding masks) and the stalker fixes.
2. The stalker does not read: head shape, face seam, face pointing at the floor, pale parts not pale,
   attack framing (ART-04 to ART-09).
3. HUD and tutorial text show through pause, options and the open note (ART-10); hiding masks lighter
   than the world (ART-03).
4. The game does not pause when the app goes to the background (TEC-02).
5. Debug starts only work when `house.tscn` is run alone, which has no screens; `finale` kills a standing
   player in under 3 s (TEC-03, TEC-06).
6. Draw calls are about twice the budget and there is no frame-rate readout on the phone (TEC-04).

Smaller items and polish are listed in the two review files.

## Where the code lives

- Development history: repository `Xogot-projects`, branch `claude/upbeat-heisenberg-xlevg3`, folder
  `projects/not-a-sound`.
- For Xogot: repository `Not-a-sound`, branch `main` - the same folder at the top level, kept in step.
