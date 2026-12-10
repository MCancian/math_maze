# Difficulty

## Requirements

Difficulty is two independent choices, made side by side on one screen: a **math**
difficulty and a **maze** difficulty. Either can be changed without touching the other.

### Math

- **Addition** — two single-digit numbers (each up to 9).
- **Multiplication** — two single-digit numbers (each up to 9).
- **Fractions-of** — "what is n/d of W?", with the whole chosen so the answer is a whole number.

Rules for every math mode:

- The answer is always a whole number.
- The answer box accepts only digits and a slash. A slash answer that equals a whole
  number counts: typing 4/1 for 4 is correct.
- A wrong answer shows the same question again with an "Incorrect" message; the player
  keeps trying until it is right.

### Maze

| | Easy | Medium | Hard |
| --- | --- | --- | --- |
| Size | 7 × 7 cells | 7 × 7 cells | 9 × 9 cells |
| Loops | none, one route | moderately looped | heavily looped |
| Keys required | 4 | 2 | 3 |
| Keys held by | princesses, each in her own gown | glowing orbs | glowing orbs |
| Lighting | lit | dark, flashlight | dark, flashlight |
| Creature | cat, silent | slime, silent | shadow with red eyes, growl and heartbeat |
| Music | bouncy "explore" | minor-key "spooky" | darker "dread" |

Keys are placed at the far dead-ends of the maze. When loops leave too few dead-ends,
the remaining keys go to the farthest cells left over, so the required number of keys is
always reachable.

## Decisions

- **Two axes, not one dial.** A strong reader who is still learning to multiply can pick
  a hard maze with easy math; a confident mathematician who gets lost easily can do the
  reverse.
- **Whole-number answers only**, so the answer box never needs decimals and a fraction
  question still has one obviously right answer.
- **Easy is a real search, not a quick dash** (USER ruling, 2026-12-10). Easy is as big
  as Medium and needs four keys, more than any other setting. What keeps it gentle is
  everything else: one route with no loops, full light, a friendly silent cat and bouncy
  music.
- **Princesses hold the keys on Easy** (USER ruling, 2026-12-10). Each princess stands
  holding a small gold key. Touch her, solve her problem, and she hands it over; then she
  stays standing, but has nothing more to give. Medium and Hard keep the glowing orbs. A
  maze setting that names an unknown key holder falls back to the orb, with a warning.
- **Keys always fit the maze.** A settings choice can never produce a maze with fewer
  keys than the door demands.

## Planned

- **lose-conditions** — per-maze-difficulty limits that can end a run, gentle on Easy.
- **levels-and-visuals** — maze size and loopiness may also climb across levels.
