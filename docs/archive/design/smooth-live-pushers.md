# Smooth live pushers

## Goal

> "The pusher movement is smoother in the solution replay than the actual game"

Pushers in the live puzzle scene should move the way they do in the solution recap: sliding from their old cell to their new one each tick, in step with the matrix.

**Cause (verified).** `MatrixScene:draw_live_pushers` draws each pusher at the cell it occupies after the tick. `do_step` moves the pushers and starts the matrix slide at the same moment, so each pusher jumps a cell ahead and the matrix then catches up. `SolutionRecapScene:_draw_pushers` instead interpolates each pusher from its pre-tick to its post-tick position with the same smooth-step as the matrix. `do_step` already captures both positions, but only hands them to the recap.

Per-tick duration (`run_speed`, 0.35 s, passed on to the recap) and easing (smooth-step) already match for the matrix, so pushers are the only motion that differs.

## Affected files

- `lua/game/scenes/matrix_scene.lua`: where live pushers are positioned and drawn, and the per-tick animation state.
- `tests/test_live_pusher_anim.lua` (new): unit test of the drawn positions.
- `README.md` (verification phase): the Run row says the matrix slides "exactly as in the solution recap"; it should cover pushers too.

## What changes

- While a tick is sliding, each live pusher is drawn between its pre-tick and post-tick positions, using the same progress and easing as the matrix. A pusher and the matrix it pushes travel together. A pusher that did not move stays still.
- The letter and direction glyph travel with the pusher. The glyph shows the direction in force for the tick being animated, so a new command appears as the slide starts (as today).
- When no slide is in progress, pushers are drawn at their current simulated cells. This must not depend on positions left over from an earlier tick or run.

Behaviour by situation:

| Situation | Pushers |
|---|---|
| Run pressed, before tick 1; ops or failures at tick 0 | At their start cells, no slide |
| Normal tick, including an idle one before the last command | Slide (zero distance if not moving) |
| Final tick that slides: win, fail, uncombined, and failures raised after the move (an op making a matrix blocked or collided, two-cell tile failures, a merge) | Slide along with the matrix, although the run has already ended |
| Tick rejected by the pusher physics (blocked, collided) | No slide, drawn where the simulation left them, as today (decision 1) |
| Stuck | Settled (nothing moved) |
| Settings menu opened mid-run | Freeze part-way with the matrix and resume together |
| Reset mid-slide | Live pushers disappear; the board shows the placed tiles |
| Run again while a final slide is still playing | Snap to the start cells; nothing carries over |

Editor Test uses the same scene, so it gets the change too.

## What stays the same

- `pusher_sim.lua`: physics, rollback and statuses. The change is visual only; simulated positions still update at the start of the tick.
- The solution recap: its drawing and the recorded frame format.
- Draw order. Both scenes already draw grid, then pushers, then matrix.
- Tick timing. Both scenes start each tick at progress 0 and drop leftover frame time. The recap's 0.6 s hold before looping has no live equivalent.
- Live pusher appearance: brighter colours than the recap, the direction glyph (the recap has none), and the faint tile at each start cell (the recap hides it).
- Matrix animation, the merge snap on arrival, two-cell badges, timeline highlight and status banner.
- Controls and `ui_elements()`: nothing new to click or press.

## Testing

Headless tests cannot see rendering, but they can observe the coordinates passed to the draw calls. A unit test can wrap `love.graphics.printf` or `rectangle` (as `tests/test_verification_fixes.lua` does), call the scene's `draw()`, and read where the pusher letter lands (cell left edge `x`, `y + CELL_SIZE / 2 - 8`). The faint start tile prints the same letter, so the test must tell the two apart (by moving the pusher off its start cell, or by alpha).

Cases to cover:

- Drive a run through `update(dt)`. At the start, middle and end of a slide the pusher is at the old position, the smooth-stepped point between, and the new position.
- Mid-slide, a pushing pusher and its matrix have the same pixel offset from their start.
- At every sampled point of a winning run, live positions equal what the recap draws for the same frame and progress.
- A final winning or op-failure tick still slides.
- A physics-blocked tick and a stuck tick draw settled positions, with nothing stale from the previous tick.
- Opening the settings menu mid-slide holds the position; closing it continues.
- Reset, and Run again after a failure, show no leftover offset.

Existing tests that set run state by hand (for example `anim_t = 0.5` in `tests/test_matrix_coverage.lua`) must keep passing unedited, so drawing has to cope with a run that has no recorded slide. The full suite (`love . --headless --coverage`) must stay green at 100 % coverage of `lua/game/`.

Smoothness itself needs a manual check: run `love .` or the PR web preview and compare a run with its recap.

## Open questions

None. The user approved the design with all recommended answers:

1. **A tick rejected by the pusher physics does not animate** (unchanged). With one matrix, a blocked tick can still leave some non-pushing pushers moved (for example, one hits a wall while another steps freely); they keep jumping there. With two matrices everything rolls back. The matrix does not animate on that tick either, the recap never shows a failed run, and it is not part of the replay comparison.
2. **The live pusher appearance is unchanged** (colours, direction glyph and start tile stay). The request is about movement, and the glyph and start tile are useful while debugging a run.
3. **Testing is a new headless unit test plus a manual check; no new UI spec.** Nothing new is clickable, and the spec vocabulary cannot see draw positions. Existing specs already run and draw live ticks, and adding a pusher-position assertion to the UI runner would be more machinery than this fix warrants.
