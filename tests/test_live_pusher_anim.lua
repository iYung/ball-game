-- test_live_pusher_anim.lua
-- Live pushers slide with the matrix, from their pre-tick cell to their new one, as
-- in the solution recap. Positions are read from what draw() prints.

local runner             = require("lua/headless/runner")
local Timeline           = require("lua/game/timeline")
local MatrixScene        = require("lua/game/scenes/matrix_scene")
local SolutionRecapScene = require("lua/game/scenes/solution_recap_scene")

local GEOM = MatrixScene.GEOM
local CS   = GEOM.CELL_SIZE
local cell = SolutionRecapScene.cell_top_left

local BOARD_BOTTOM = select(2, cell(1, 11))
local A, B, C      = 1, 2, 3
local VALUE        = 77   -- the travelling matrix's value
local GLYPH        = { right = ">", left = "<", up = "^", down = "v" }

local function smooth(t) return t * t * (3 - 2 * t) end
local function near(a, b) return math.abs(a - b) < 1e-6 end

local function one(v) return { rows = 1, cols = 1, values = { { v } } } end

-- A board with locked pushers (and ops); commands are { tick, lane, pusher, cmd }.
local function new_scene(spec)
    local locked = {}
    for id, at in pairs(spec.pushers) do
        locked[#locked + 1] = { kind = "pusher", id = id, x = at[1], y = at[2] }
    end
    for _, tile in ipairs(spec.ops or {}) do locked[#locked + 1] = tile end
    local input = spec.input or one(VALUE)
    local def = {
        name = "slide", grid_w = 10, grid_h = 10,
        source = { x = spec.source[1], y = spec.source[2] }, input = input,
        sink = { x = spec.sink and spec.sink[1] or 10, y = spec.sink and spec.sink[2] or 1 },
        target = spec.target or input,
        locked = locked,
    }
    local ctx = runner.setup(function(_, sm) return MatrixScene.new_from_def(def, sm) end)
    local scene = ctx.sm.current
    for _, c in ipairs(spec.commands or {}) do
        assert(Timeline.set(scene.timeline, c[2], c[1], c[3], c[4]))
    end
    return scene
end

-- Everything printed on the board by one draw, with the alpha in force.
local function board_prints(scene)
    local g = love.graphics
    local set_color, printf = g.setColor, g.printf
    local alpha, out = 1, {}
    g.setColor = function(r, _, _, a)
        if type(r) == "table" then a = r[4] end
        alpha = a or 1
    end
    g.printf = function(s, x, y, w)
        if x < GEOM.HUD_X and y < BOARD_BOTTOM then
            out[#out + 1] = { s = s, x = x, y = y, w = w, a = alpha }
        end
    end
    local ok, err = pcall(scene.draw, scene)
    g.setColor, g.printf = set_color, printf
    assert(ok, tostring(err))
    return out
end

-- Opaque (not the faint start tile) letters of pusher `id`, as top-left positions,
-- each with the text printed right after it (the direction glyph, when it has one).
local function letters(scene, id)
    local prints = board_prints(scene)
    local found = {}
    for i, p in ipairs(prints) do
        if p.s == string.char(64 + id) and p.w == CS and p.a == 1 then
            local x, y = p.x, p.y - (CS / 2 - 8)
            local after = prints[i + 1]
            local glyph
            if after and near(after.x, x) and near(after.y, y + CS - 22) then glyph = after.s end
            found[#found + 1] = { x = x, y = y, glyph = glyph }
        end
    end
    return found
end

local function pusher(scene, id)
    local found = letters(scene, id)
    assert(#found == 1, "expected one opaque letter for pusher " .. id .. ", got " .. #found)
    return found[1]
end

local function matrix_at(scene)
    local found
    for _, p in ipairs(board_prints(scene)) do
        if p.s == tostring(VALUE) and p.w == CS then
            assert(not found, "one travelling matrix")
            found = { x = p.x, y = p.y - (CS / 2 - 9) }
        end
    end
    return assert(found, "the matrix is drawn")
end

local function expect_at(at, x, y, label)
    assert(near(at.x, x) and near(at.y, y),
        string.format("%s: drawn at (%.3f, %.3f), expected (%.3f, %.3f)", label, at.x, at.y, x, y))
end

local function expect_cell(scene, id, cx, cy, label)
    local x, y = cell(cx, cy)
    expect_at(pusher(scene, id), x, y, label)
end

-- Pusher `id` is the fraction `t` of the way (before easing) from one cell to another.
local function expect_between(scene, id, from, to, t, label)
    local fx, fy = cell(from[1], from[2])
    local tx, ty = cell(to[1], to[2])
    local e = smooth(t)
    expect_at(pusher(scene, id), fx + (tx - fx) * e, fy + (ty - fy) * e, label)
end

local function advance(scene, fraction) scene:update(scene.run_speed * fraction) end

-- Press Run and play the first frame, which starts tick 1.
local function run(scene)
    scene:key_pressed("r")
    assert(scene.running, tostring(scene.status))
    scene:update(0)
    assert(scene.sim.tick == 1, "tick 1 has started")
end

-- A pushes the matrix right from tick 1; B walks down from tick 2 without touching
-- it; C never gets a command. The run wins on tick 3.
local function winning_scene()
    return new_scene({
        source = { 3, 3 }, sink = { 6, 3 },
        pushers = { [A] = { 2, 3 }, [B] = { 8, 6 }, [C] = { 9, 9 } },
        commands = { { 1, 1, A, "right" }, { 2, 2, B, "down" } },
    })
end

-- ── Start, middle and end of a slide ────────────────────────────────────────
do
    local scene = winning_scene()
    scene:key_pressed("r")
    expect_cell(scene, A, 2, 3, "Run pressed, before tick 1")
    expect_cell(scene, B, 8, 6, "Run pressed, before tick 1")

    scene:update(0)
    local steps = {
        { a = { { 2, 3 }, { 3, 3 } }, b = { { 8, 6 }, { 8, 6 } } },
        { a = { { 3, 3 }, { 4, 3 } }, b = { { 8, 6 }, { 8, 7 } }, b_glyph = GLYPH.down },
    }
    for tick, s in ipairs(steps) do
        assert(scene.sim.tick == tick and scene.anim_t == 0, "tick " .. tick .. " starts")
        local t = 0
        for _, target in ipairs({ 0, 0.25, 0.5, 0.75, 0.999999 }) do
            advance(scene, target - t)
            t = target
            local label = "tick " .. tick .. " at " .. t
            expect_between(scene, A, s.a[1], s.a[2], t, label .. ", pushing pusher")
            expect_between(scene, B, s.b[1], s.b[2], t, label .. ", free pusher")
            expect_cell(scene, C, 9, 9, label .. ", idle pusher")
            assert(pusher(scene, A).glyph == GLYPH.right, label .. ": glyph travels with A")
            assert(pusher(scene, B).glyph == s.b_glyph, label .. ": glyph travels with B")
            assert(pusher(scene, C).glyph == nil, label .. ": no glyph on C")
        end
        advance(scene, 0.000002)   -- crosses the end; the next tick starts
        local label = "after tick " .. tick
        expect_cell(scene, A, s.a[2][1], s.a[2][2], label)
        expect_cell(scene, B, s.b[2][1], s.b[2][2], label)
    end
    print("PASS: live pushers slide from the old cell to the new one")
end

-- ── In step with the matrix ─────────────────────────────────────────────────
do
    local scene = winning_scene()
    run(scene)
    local px, py = cell(2, 3)
    local mx, my = cell(3, 3)
    local t = 0
    for _, target in ipairs({ 0.1, 0.25, 0.5, 0.9 }) do
        advance(scene, target - t)
        t = target
        local p, m = pusher(scene, A), matrix_at(scene)
        assert(near(p.x - px, m.x - mx) and near(p.y - py, m.y - my),
            "pusher and matrix share their offset at " .. t)
        assert(p.x > px and p.x < px + CS, "and are between cells at " .. t)
    end
    print("PASS: a pushing pusher travels with its matrix")
end

-- ── Same positions as the recap; the final winning tick slides ──────────────
do
    local scene = winning_scene()
    run(scene)
    local recap = SolutionRecapScene.new({ ticks = 3, pieces = 0, puzzle_name = "slide",
        puzzle_index = 1 }, { grid = scene.grid }, scene._run_frames, scene.run_speed, nil)

    local function compare()
        recap._frame_idx = #scene._run_frames
        recap._anim_t    = scene.anim_t
        for _, id in ipairs({ A, B, C }) do
            local want = pusher(recap, id)
            expect_at(pusher(scene, id), want.x, want.y, "pusher " .. id .. " vs recap, tick "
                .. recap._frame_idx .. " at " .. scene.anim_t)
        end
    end

    local samples = 0
    while scene.running or scene.anim_t < 1 do
        compare()
        samples = samples + 1
        advance(scene, 0.125)
        assert(samples < 100, "the run ends")
    end
    compare()   -- the settled final frame
    assert(scene.status == "win" and #scene._run_frames == 3 and samples == 24,
        "precondition: a three-tick win, sampled throughout")
    print("PASS: live pushers match the recap at every sampled point")

    scene:key_pressed("backspace")
    run(scene)
    advance(scene, 1); advance(scene, 1)
    assert(scene.status == "win" and not scene.running and scene.anim_t == 0,
        "precondition: the final tick is starting")
    expect_cell(scene, A, 4, 3, "final winning tick at its start")
    advance(scene, 0.25)
    expect_between(scene, A, { 4, 3 }, { 5, 3 }, 0.25, "final winning tick")
    expect_between(scene, B, { 8, 7 }, { 8, 8 }, 0.25, "final winning tick")
    advance(scene, 1)
    expect_cell(scene, A, 5, 3, "final winning tick settled")
    expect_cell(scene, B, 8, 8, "final winning tick settled")
    print("PASS: the final winning tick slides")
end

-- ── A final op-failure tick slides ──────────────────────────────────────────
-- Transposing the 1x2 matrix on the bottom row takes it off the grid.
do
    local scene = new_scene({
        source = { 2, 10 }, input = { rows = 1, cols = 2, values = { { 1, 2 } } },
        pushers = { [A] = { 1, 10 } },
        ops = { { kind = "op", op = "transpose", x = 5, y = 10 } },
        commands = { { 1, 1, A, "right" } },
    })
    run(scene)
    advance(scene, 1)
    assert(scene.status == "blocked" and not scene.running and scene.sim.tick == 2,
        "precondition: the op fails the run on tick 2, got " .. tostring(scene.status))
    expect_cell(scene, A, 2, 10, "op-failure tick at its start")
    advance(scene, 0.25)
    expect_between(scene, A, { 2, 10 }, { 3, 10 }, 0.25, "op-failure tick")
    advance(scene, 1)
    expect_cell(scene, A, 3, 10, "op-failure tick settled")
    print("PASS: a final op-failure tick slides")
end

-- ── A physics-blocked tick is drawn settled ─────────────────────────────────
-- On tick 2 pusher A walks into the wall while B steps freely and stays moved.
local function blocked_scene()
    return new_scene({
        source = { 5, 5 },
        pushers = { [A] = { 1, 1 }, [B] = { 1, 8 } },
        commands = { { 1, 1, B, "right" }, { 2, 2, A, "left" } },
    })
end

do
    local scene = blocked_scene()
    run(scene)
    advance(scene, 1)
    assert(scene.status == "blocked" and scene.sim.tick == 1, "precondition: tick 2 is rejected")
    for _, t in ipairs({ 0, 0.25, 0.5 }) do
        advance(scene, t)
        expect_cell(scene, A, 1, 1, "blocked tick, wall pusher")
        expect_cell(scene, B, 3, 8, "blocked tick, free pusher")
    end

    -- Rejected while the previous slide is still at its start: nothing stale remains.
    scene = blocked_scene()
    scene:start_run()
    scene:do_step()
    expect_cell(scene, B, 1, 8, "precondition: tick 1 is mid-slide")
    scene:do_step()
    assert(scene.status == "blocked", "precondition: tick 2 is rejected")
    expect_cell(scene, A, 1, 1, "blocked mid-slide, wall pusher")
    expect_cell(scene, B, 3, 8, "blocked mid-slide, free pusher")
    scene.anim_t = 0.5
    expect_cell(scene, B, 3, 8, "blocked tick ignores the previous slide")
    print("PASS: a physics-blocked tick draws settled positions")
end

-- ── A stuck tick is drawn settled ───────────────────────────────────────────
-- A moves on tick 1, idles on tick 2 (its stop) and the run is stuck on tick 3.
do
    local scene = new_scene({
        source = { 5, 5 },
        pushers = { [A] = { 1, 1 } },
        commands = { { 1, 1, A, "right" }, { 2, 1, A, "stop" } },
    })
    run(scene)
    advance(scene, 1)
    assert(scene.running and scene.sim.tick == 2, "precondition: tick 2 is idle")
    for _, t in ipairs({ 0, 0.25 }) do
        advance(scene, t)
        expect_cell(scene, A, 2, 1, "idle tick before the last command")
    end
    advance(scene, 1)
    assert(scene.status == "stuck" and scene.sim.tick == 3,
        "precondition: stuck, got " .. tostring(scene.status))
    expect_cell(scene, A, 2, 1, "stuck tick")
    scene.anim_t = 0.5
    expect_cell(scene, A, 2, 1, "stuck tick holds nothing from an earlier tick")
    print("PASS: a stuck tick draws settled positions")
end

-- ── The settings menu freezes the slide ─────────────────────────────────────
do
    local scene = winning_scene()
    run(scene)
    advance(scene, 0.25)
    scene:key_pressed("escape")
    assert(scene._settings_menu.is_open, "precondition: the menu is open")
    for _ = 1, 3 do
        advance(scene, 0.5)
        expect_between(scene, A, { 2, 3 }, { 3, 3 }, 0.25, "menu open")
    end
    scene:key_pressed("escape")
    assert(not scene._settings_menu.is_open, "precondition: the menu is closed")
    expect_between(scene, A, { 2, 3 }, { 3, 3 }, 0.25, "menu just closed")
    advance(scene, 0.5)
    expect_between(scene, A, { 2, 3 }, { 3, 3 }, 0.75, "slide resumes")
    print("PASS: the settings menu holds the slide and resumes it")
end

-- ── Reset mid-slide ─────────────────────────────────────────────────────────
do
    local scene = winning_scene()
    run(scene)
    advance(scene, 1)
    advance(scene, 0.25)
    expect_between(scene, A, { 3, 3 }, { 4, 3 }, 0.25, "precondition: mid-slide")
    scene:key_pressed("backspace")
    assert(scene.sim == nil, "precondition: reset")
    -- Only the placed tiles are left, now opaque again.
    expect_cell(scene, A, 2, 3, "after Reset")
    expect_cell(scene, B, 8, 6, "after Reset")
    expect_cell(scene, C, 9, 9, "after Reset")

    scene:key_pressed("r")
    scene.anim_t = 0.5   -- no slide has been recorded for this run
    expect_cell(scene, A, 2, 3, "new run after Reset")
    expect_cell(scene, B, 8, 6, "new run after Reset")
    print("PASS: Reset mid-slide leaves no live pushers or offset")
end

-- ── Run again after a failure ───────────────────────────────────────────────
do
    local function fail_scene()
        return new_scene({
            source = { 3, 3 }, sink = { 5, 3 }, target = one(1),
            pushers = { [A] = { 2, 3 } },
            commands = { { 1, 1, A, "right" } },
        })
    end
    -- While the final slide is still playing, and after it has finished.
    for _, played in ipairs({ 0.25, 1 }) do
        local scene = fail_scene()
        run(scene)
        advance(scene, 1)
        assert(scene.status == "fail", "precondition: mismatch on tick 2")
        advance(scene, played)
        expect_between(scene, A, { 3, 3 }, { 4, 3 }, played, "failing tick")
        scene:key_pressed("r")
        assert(scene.running and scene.sim.tick == 0, "precondition: running again")
        expect_cell(scene, A, 2, 3, "Run again after " .. played)
        scene.anim_t = 0.5
        expect_cell(scene, A, 2, 3, "nothing carries over after " .. played)
        scene.anim_t = 1
        scene:update(0)
        advance(scene, 0.25)
        expect_between(scene, A, { 2, 3 }, { 3, 3 }, 0.25, "second run slides")
    end
    print("PASS: Run again starts at the start cells")
end

print("ALL LIVE PUSHER ANIMATION TESTS PASSED")
