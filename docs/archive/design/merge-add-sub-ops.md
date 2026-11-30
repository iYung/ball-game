# Merge the add and subtract ops

> **After rebasing on #82 and #83:** Three-Step Elimination was removed upstream, so its
> change was dropped. The new Fold Through puzzle used `scalar_sub` and moved to
> `scalar_add` with -3 and -1. `tests/test_ramp_data.lua` still finds no shorter op chain
> for the puzzles it searches. Puzzle names, paths and palette positions below describe
> the tree the design was written against.

## Goal

Subtract is just adding a negative number, so keep only the add ops and let their *k* go negative.

- Remove `scalar_sub` (`-k`) and `edge_sub` (`-k^`).
- `scalar_add` (`+k`) and `edge_add` (`+k^`) take *k* from -9 to 9. The default stays 1.
- A tile reads `+3`, `+0` or `-3`, never `+-3` or `+-0`.
- No backward compatibility: the removed ids are unknown ops.

## Affected files

Game:

- `lua/game/ops.lua`: op order, definitions, add range, tile text, comments.
- `lua/game/matrix_math.lua`: `scalar_sub`, `edge_sub` and their helper go.
- `lua/game/pusher_sim.lua`: the two subtract branches go.
- `lua/game/scenes/matrix_scene.lua`: palette separator position.
- `lua/game/scenes/editor_scene.lua`: "ten classic ops" comments only.

Data:

- `data/puzzles/02_combos/10_set_row.lua` (Staircase)
- `data/puzzles/03_advanced/14_elimination.lua` (Three-Step Elimination)

No other shipped puzzle uses a removed op.

Docs: `README.md` (op table, "ten ops", "twelve op tiles", "ten one-cell ops"), `docs/testing.md` (palette labels, "ten one-cell ops"). Archived docs stay as they are.

Tests: see "Existing tests that must change" below.

## What changes

### Ops

- There are eight one-cell ops, in the order `xk`, `xk^`, `+k`, `+k^`, `T`, `R90`, `FLh`, `FLv`. With the two matrix ops there are ten in total.
- Add ops share the scale ops' limits (-9 to 9) but keep default 1. Left and right thirds step through zero and clamp at both ends. Edge turning is unchanged.
- Tile text for add ops takes its sign from *k*: `+` for zero and above, the number's own `-` below zero. A pasted `-0` counts as zero and must read `+0` (formatting it naively gives `+-0` or `-0`). The "`-0` is intentional" comment is obsolete. Scale text (`x-3`) is unchanged.
- This one text rule covers board tiles, drag ghosts, editor, recap and fixed labels (`-3!`, `-3^!`). Palette labels stay `+k` and `+k^`.

### Layout

- The puzzle palette separator moves from after the 6th op to after the 4th, so it still divides the *k* ops from the shape ops.
- The puzzle palette loses one row. With all one-cell ops it ends at y=398 (was 454); with the matrix ops too, y=454 (was 510).
- The editor bottom palette gets two buttons narrower, with ops, separator and Erase shifting left.
- The editor allowlist has ten toggles instead of twelve, still in two rows of up to eight. The first row is now the eight one-cell ops and the second is `M+`, `Mx`.

### Editor default allowlist and removed ids

- "Nothing toggled, or exactly all the one-cell ops" still omits `ops`. That set is now eight. The logic already derives the count from the op order, so behaviour follows without a rule change.
- Removed ids get the existing unknown-op treatment, with no new code: Paste rejects them (`Unsupported op: scalar_sub`) in `ops`, `locked` and `fixed_ops`, and the shipped puzzle data test fails on them. The puzzle scene does not validate definitions; as today, it offers no button for an unknown id and an unknown locked tile does nothing.

### Puzzles

Both puzzles offer `edge_add` in place of `edge_sub`. Names, routes, matrices and targets are unchanged; comments are updated.

| Puzzle | Solution before | Solution after |
|---|---|---|
| Staircase | x4 bottom, -8 right | x4 bottom, add -8 right |
| Three-Step Elimination | x4 top, -4 left | x4 top, add -4 left |

Both stay solvable with the same number of tiles; only the clicks to set *k* differ (from the default 1: nine left clicks for -8, five for -4). Players can now also add positive numbers in these two puzzles. Neither target becomes reachable with a single tile.

### UI spec coverage (testing rule 1)

Through real input:

- Puzzle scene: both add tiles step from +1 through `+0` to `-9` and up to `+9`, clamp at both ends, draw the expected text and never `+-`. An edge tile keeps a negative *k* when turned and moved.
- A run with a negative whole and edge add produces the expected matrix.
- No palette button exists for either removed op, in the puzzle scene or the editor.
- Editor: set a negative *k*, then Copy, Paste and Test keep it. Paste rejects a removed op and an add *k* outside -9 to 9.
- A fixed add op with negative *k* shows its `-3!` label and places a `-3` tile.
- Staircase and Three-Step Elimination are won with `edge_add` (`tests/ui/13_solve_converted.lua`).

### Existing tests that must change (testing rule 2)

In every case the old expectation is wrong because the feature removes the subtract ops, widens the add range, or shortens the palette as a result. The verification report must list each one.

| Test | Old expectation | Change |
|---|---|---|
| `tests/test_ops.lua` | ten ops; add minimum 0; sub cases, including `-0` text | eight ops; add minimum -9; negative and zero add text |
| `tests/test_matrix_ops.lua` | ten one-cell ops | eight |
| `tests/test_matrix_math.lua` | `scalar_sub`, `edge_sub` methods | drop them; cover the same results with negative adds |
| `tests/test_pushers.lua` | `apply_op` on sub ops | same |
| `tests/test_editor_fixed_ops.lua` | `scalar_sub` fixed entry round-trips | use a supported op |
| `tests/test_editor_ops_label.lua` | ten allowlist buttons | eight (it counts `editor:allow:` only) |
| `tests/test_editor_two_sources.lua` | a one-op-short subset has 9 entries; "ten"/"twelve" messages | 7; "eight"/"ten" |
| `tests/test_two_cell_editing.lua` | palette ends at y=510; 10 + 3 buttons | 454; 8 + 3 |
| `tests/test_palette_layout.lua` | ends at y=454; 10 + 3 and 10 + 5 + 3 buttons | 398; 8 + 3 and 8 + 5 + 3. Its overflow case still overflows |
| `tests/test_pusher_scene.lua` | `scalar_sub` ghost reads `-7` | `scalar_add` with -7 |
| `tests/test_solution_recap.lua` | `edge_sub` tile reads `-5` | `edge_add` with -5 |
| `tests/test_multi_op_puzzles.lua` | solutions use `edge_sub` 8 and 4 | `edge_add` -8 and -4 |
| `tests/ui/08_matrix_scene_ops.lua` | add clamps at `+0`; sub tiles | add clamps at `-9`; negative add cases |
| `tests/ui/13_solve_converted.lua` | solves with `edge_sub` | `edge_add` with negative *k* |
| `tests/ui/14_editor_ops.lua` | add clamps at 0; sub tiles and pasted `edge_sub` | as above |
| `tests/ui/20_two_cell_tiles.lua` | "all twelve ops" definition lists sub ops | the ten ops |

`tests/ui/14_editor_ops.lua` rejects `scalar=12`, which stays out of range.

## What stays the same

- Op ids, labels and defaults of the surviving ops; scale op behaviour; edge turning; matrix ops.
- Editing by thirds, fixed and locked tile rules, Mv, erase, run and animation behaviour.
- Puzzle file format and `DefParser` (negative numbers already parse).
- Progress and saves: keyed by puzzle and world id, so Staircase and Three-Step Elimination keep their solved marks. No migration.
- HUD, level select, cutscenes and the web template have no op-specific content.

## Open questions

None.
