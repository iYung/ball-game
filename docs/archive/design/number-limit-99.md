# Raise the number limit from 9 to 99

## Goal

Let players use numbers up to 99 on op tiles and in the puzzle editor's matrices, without making large values tedious to dial in.

| Value | Old range | New range |
|---|---|---|
| `xk`, `xk^` (`scalar_mul`, `edge_scale`) | -9..9 | -99..99 |
| `+k`, `+k^`, `-k`, `-k^` | 0..9 | 0..99 |
| Editor INPUT 1, INPUT 2 and TARGET cells | -9..9 | -99..99 |

A plain click still steps by 1. Shift-click steps by 10. Both clamp at the limits, with no wrapping and no typed entry.

## Affected files

| File | Why |
|---|---|
| `lua/game/ops.lua` | The k ranges, and `Ops.click` needs a step size. The module stays free of LOVE calls. The `SHIFT` range table (add/sub) is easy to confuse with the Shift key. |
| `lua/game/scenes/matrix_scene.lua` | Op tile clicks read the Shift state. |
| `lua/game/scenes/editor_scene.lua` | Op tile clicks and matrix cell clicks (`_cell_click`) read the Shift state. Cell clamp goes to -99..99. |
| `lua/headless/ui_runner.lua`, `lua/headless/stubs.lua` | Specs cannot express Shift-click today (see below). |
| `tests/`, `tests/ui/` | Outdated expectations and new coverage. |
| `README.md`, `docs/testing.md` | Limits, Shift-click, new runner syntax. |

## What changes

**Limits.** The table above. Paste validation follows the op ranges automatically, so definitions with k up to ±99 are accepted, in both locked tiles and `fixed_ops`.

**Shift-click.** Either Shift key held at the time of a left click makes the step 10:

- Op tiles, in the game and the editor: left third -10, right third +10. This holds whatever tool is selected, as today, except where a click already does something else (eraser, **Mv** pickup).
- Editor matrix cells: left third -10, rest of the cell +10 (the same zones as a plain click).
- No effect on anything else: edge turning (middle third), two-cell tile turning, placing, palette and spinners.

Nothing else uses Shift today, including **Mv** (turning uses `t` or a second click), so there is no conflict.

**Headless input.** The stub `love.keyboard.isDown` always returns false, and the runner has no step that holds a key (`press` only sends a key-pressed event). The runner needs:

- A way for a spec step to hold Shift during a click on a grid cell (with its `part`) and on a named element. It must go through the stubbed `love.keyboard.isDown`, so scenes use the same call as in the real game.
- Virtual key state that is released after the step or reset per spec, so it cannot leak into later specs. Unit tests that replace `isDown` themselves must keep working.
- A way to click the left third of an editor matrix cell. `click_cell` handles only grid cells and `click_button` clicks the centre, so today only a raw coordinate `click` can decrement one.

**UI specs** (rule 1) must cover Shift-click up and down, including clamping, on a game op tile, an editor op tile and an editor matrix cell.

**Existing tests whose expectations become wrong.** All pin the old limit, which is the behaviour being changed on purpose; say so in the PR (rule 2).

| Test | Why it breaks |
|---|---|
| `tests/test_ops.lua` | The case table expects ±9 / 0..9, and the 25-click loops no longer reach either limit. |
| `tests/ui/08_matrix_scene_ops.lua` | Per-op min, max and tile text are 9; "one more click stays at max" now yields 10. |
| `tests/ui/14_editor_ops.lua` | Same for the whole-matrix tile specs; "scalar out of range" pastes `scalar=12`, which becomes valid. |
| `tests/test_editor_fixed_ops.lua` | Expects `scalar=10` in `fixed_ops` to be rejected. |

Note for rewritten specs: text assertions match substrings, so `x9` also matches `x99`. Reaching limits by Shift-click keeps specs fast.

Not broken: `tests/test_ui_runner.lua` uses -9 only as data on a fake scene. `tests/test_two_source_prep_data.lua` still passes, but its `k = -9, 9` loops should widen to -99..99 so they keep proving the no-shortcut claim.

**Docs.** In `README.md`: the Range column of the op table, "results may be negative or larger than 9", the "Editing a placed tile" paragraph and the Puzzle editor section (cell range, Shift-click). In `docs/testing.md`: the new step syntax and the stub description.

### Effect on shipped puzzles

Only editable palette k tiles matter; locked and fixed tiles cannot be changed. Checked by hand argument and scripted search over op sequences (ignoring board routing):

- **Staircase (10)** and **Three-Step Elimination (14)** offer scale plus subtract, and gain a new two-op solution each:
  - Staircase: `x7` right edge, then `-20` right edge (compare the existing `x4` bottom, `-8` right).
  - Elimination: `x7` left edge, then `-10` left edge (compare the existing `x4` top, `-4` left).
  - Both already have two 2-op solutions under the old limit; each now has three. No 1-op solution appears. Longer solutions using large k also appear.
- **Multiply-only puzzles** with a k palette: target values are all below 10 in magnitude and a scale cannot be undone without add or subtract, so a k above 9 only works where it changes nothing (a zero value). No new real solution.
- **Take Away (26)** and **Two Preps (28)**: searched k in -99..99 with flips; every solution has |k| of 2 or less.

## What stays the same

- Default k values (scale 2, add/sub 1), click zones, step of 1 on a plain click, clamping, `-0`.
- Op results remain unbounded.
- Shipped puzzle data, save format and progress.
- Tile and matrix layout, cell sizes and fonts. By estimate, `-99`, `x-99` and `-99.0` at 14pt fit the 52px game cells, 63px editor grid tiles, 44px editor matrix cells and 45px HUD 4x4 cells; `x-99>!` at 11pt fits a 48px palette button. `-99.00` in a HUD 4x4 cell is borderline, but needs a pasted fractional value. Headless tests cannot check this (rule 4): verify by running the game.
- Long computed results can already wrap inside a cell (about six characters or more). Larger k makes this easier to reach; not addressed here.
- Paste does not range-check matrix values.

## Open questions

Assumptions to confirm (taken from our recommendation):

1. The new limit applies to both scale and add/sub tiles, and to editor input, input 2 and target cells.
2. Shift-click steps by 10 and clamps; plain click steps by 1; no typed entry; no wrapping.
3. Paste keeps accepting any matrix value. A pasted value outside -99..99 is shown as is and snaps into range on its first click (as happens today beyond ±9).

Decisions and risks:

4. **Touch and web.** Touch devices have no Shift, and the web build's on-screen buttons offer only WASD and Esc. There, going from the default to a limit takes about 100 taps (up to 198 from one limit to the other). Accept for now, or add a touch-friendly control (out of scope as written)? Shift detection in the web build also needs a check on the PR preview.
5. Accept the extra solutions in puzzles 10 and 14? Recommended: yes, they use the same number and kinds of tiles. Preventing them would need per-puzzle k limits, which do not exist.
