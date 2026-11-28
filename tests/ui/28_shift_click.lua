-- Shift-click, driven through real input:
--   1. a k tile steps by 10, clamps at both limits and a plain click then steps
--      by 1, in the puzzle scene and in the editor
--   2. editor matrix cells (input, input 2, target): plain 1, Shift 10, clamped
--   3. a pasted cell value outside -99..99 is shown and snaps in on first click
--   4. Shift changes nothing else

local S = require("tests/support/shipped")

local function add(steps, ...)
    for _, s in ipairs({ ... }) do steps[#steps + 1] = s end
end

local function click(steps, x, y, part, n)
    for _ = 1, n or 1 do add(steps, { click_cell = { x, y, part = part } }) end
end

local function shift(steps, x, y, part, n)
    for _ = 1, n or 1 do add(steps, { click_cell = { x, y, part = part, shift = true } }) end
end

local function press_button(steps, id, part, n)
    for _ = 1, n or 1 do add(steps, { click_button = { id = id, part = part } }) end
end

local function shift_button(steps, id, part, n)
    for _ = 1, n or 1 do
        add(steps, { click_button = { id = id, part = part, shift = true } })
    end
end

local function expect(steps, x, y, op, scalar, edge)
    add(steps, { assert_tile = { x = x, y = y, kind = "op", op = op, scalar = scalar, edge = edge } })
end

local function empty(steps, x, y)
    add(steps, { assert_tile = { x = x, y = y } })
end

-- The one element with exactly this label is on screen.
local function shows(steps, label)
    add(steps, { assert_button = { label = label } })
end

local function gone(steps, label)
    add(steps, { assert_button = { label = label, visible = false } })
end

local function open_puzzle_1()
    return S.steps({
        { press = "return" },
        S.arrows("basics"),
        { click_button = S.row("identity") },
        { assert_text = "Identity Check" },
    })
end

local function open_fixed_pieces(id, name)
    return S.steps({
        { press = "return" },
        S.arrows("fixed_pieces"),
        { click_button = S.row(id) },
        { assert_text = name },
    })
end

local function open_editor()
    return { { click_button = "Editor" } }
end

local specs = {}
local function spec(name, steps, given)
    specs[#specs + 1] = { name = name, given = given or { solved = {} }, steps = steps }
end

-- 1. Op tiles -----------------------------------------------------------------

local k_ops = {
    -- op, default, min, max, text at max, text at min, edge
    { "scalar_mul", 2, -99, 99, "x99", "x-99" },
    { "edge_scale", 2, -99, 99, "x99", "x-99", "top" },
    { "scalar_add", 1,   0, 99, "+99", "+0" },
    { "edge_sub",   1,   0, 99, "-99", "-0",   "top" },
}

local function tile_steps(steps, o)
    local op, d, min, max, max_text, min_text, edge = unpack(o)
    local x, y = 5, 2
    local function is(k) expect(steps, x, y, op, k, edge) end

    click(steps, x, y)
    is(d)
    shift(steps, x, y, "right")
    is(d + 10)
    shift(steps, x, y, "left")
    is(d)
    -- Shift is released again: a plain click steps by 1.
    click(steps, x, y, "right")
    is(d + 1)
    shift(steps, x, y, "right")
    is(d + 11)
    click(steps, x, y, "left")
    is(d + 10)

    -- Up: nine more steps stop short of the limit, the tenth clamps.
    shift(steps, x, y, "right", 8)
    is(d + 90)
    shift(steps, x, y, "right")
    is(max)
    add(steps, { assert_text = max_text })
    shift(steps, x, y, "right")
    is(max)
    click(steps, x, y, "right")
    is(max)
    click(steps, x, y, "left")
    is(max - 1)
    shift(steps, x, y, "right")
    is(max)

    -- Down: from max, the last Shift-click clamps at min without wrapping.
    local steps_down = math.ceil((max - min) / 10)
    shift(steps, x, y, "left", steps_down - 1)
    is(max - 10 * (steps_down - 1))
    shift(steps, x, y, "left")
    is(min)
    add(steps, { assert_text = min_text }, { assert_no_text = max_text })
    shift(steps, x, y, "left")
    is(min)
    click(steps, x, y, "left")
    is(min)
    click(steps, x, y, "right")
    is(min + 1)
    shift(steps, x, y, "left")
    is(min)
end

for _, o in ipairs(k_ops) do
    local steps = open_puzzle_1()
    add(steps, { click_button = { id = "palette:" .. o[1] } })
    tile_steps(steps, o)
    spec("game " .. o[1] .. " tile: Shift steps by 10 and clamps", steps,
        { solved = S.before("basics") })

    steps = open_editor()
    add(steps, { click_button = { id = "editor:pal:" .. o[1] } })
    tile_steps(steps, o)
    spec("editor " .. o[1] .. " tile: Shift steps by 10 and clamps", steps)
end

-- 2. Editor matrix cells ------------------------------------------------------

-- Cell (1,2) of the default identity holds 0. Every asserted number is unique
-- on screen, so the label match can only be this cell.
local function cell_steps(steps, id)
    local function is(v) shows(steps, tostring(v)) end

    shift_button(steps, id, "right")
    is(10)
    shift_button(steps, id)                 -- centre adds too
    is(20)
    press_button(steps, id, "left")
    is(19)
    press_button(steps, id)                 -- plain centre
    is(20)
    press_button(steps, id, "right")
    is(21)
    shift_button(steps, id, "left")
    is(11)
    gone(steps, "21")

    shift_button(steps, id, "right", 8)
    is(91)
    shift_button(steps, id, "right")
    is(99)
    shift_button(steps, id, "right")
    is(99)
    press_button(steps, id, "right")
    is(99)
    press_button(steps, id)
    is(99)
    press_button(steps, id, "left")
    is(98)
    shift_button(steps, id)
    is(99)

    shift_button(steps, id, "left", 19)
    is(-91)
    shift_button(steps, id, "left")
    is(-99)
    gone(steps, "99")
    shift_button(steps, id, "left")
    is(-99)
    press_button(steps, id, "left")
    is(-99)
    press_button(steps, id, "right")
    is(-98)
    shift_button(steps, id, "left")
    is(-99)
    press_button(steps, id)
    is(-98)
    shift_button(steps, id, "right")
    is(-88)
end

do
    local steps = open_editor()
    cell_steps(steps, "editor:input_cell:1,2")
    spec("editor input cell: plain steps by 1, Shift by 10, clamped", steps)
end

do
    local steps = open_editor()
    -- Mark input 1, then check that editing input 2 leaves it alone.
    shift_button(steps, "editor:input_cell:2,1", "right", 4)
    shows(steps, "40")
    press_button(steps, "editor:input_sel:2")
    add(steps, { assert_button = { id = "editor:input_sel:2", selected = true } })
    gone(steps, "40")
    cell_steps(steps, "editor:input_cell:1,2")
    press_button(steps, "editor:input_sel:1")
    shows(steps, "40")
    gone(steps, "-88")
    press_button(steps, "editor:input_sel:2")
    shows(steps, "-88")
    spec("editor input 2 cell: plain steps by 1, Shift by 10, clamped", steps)
end

do
    local steps = open_editor()
    cell_steps(steps, "editor:target_cell:1,2")
    spec("editor target cell: plain steps by 1, Shift by 10, clamped", steps)
end

-- 3. Pasted values outside the range ------------------------------------------

do
    local steps = open_editor()
    add(steps,
        { set_clipboard = [[return {
    input  = { rows=2, cols=2, values={ {500,-500},{600,-600} } },
    target = { rows=2, cols=2, values={ {700,-700},{800,-800} } },
}]] },
        { click_button = { id = "editor:paste" } })
    for _, v in ipairs({ "500", "-500", "600", "-600", "700", "-700", "800", "-800" }) do
        shows(steps, v)
    end
    -- { cell, part, shift, pasted, snapped, inwards, steps, after }: one first
    -- click, then `steps` Shift-clicks back inwards to `after`, which keeps the
    -- snapped label unique for the next cell.
    local clicks = {
        { "editor:input_cell:1,1",  "left",   false, "500",  "99",  "left",  1, "89"  },
        { "editor:input_cell:1,2",  "right",  false, "-500", "-99", "right", 1, "-89" },
        { "editor:input_cell:2,1",  "right",  true,  "600",  "99",  "left",  2, "79"  },
        { "editor:input_cell:2,2",  "left",   true,  "-600", "-99", "right", 2, "-79" },
        { "editor:target_cell:1,1", "centre", false, "700",  "99",  "left",  3, "69"  },
        { "editor:target_cell:1,2", "centre", false, "-700", "-99", "right", 3, "-69" },
        { "editor:target_cell:2,1", "left",   true,  "800",  "99",  "left",  4, "59"  },
        { "editor:target_cell:2,2", "right",  true,  "-800", "-99", "right", 4, "-59" },
    }
    for _, c in ipairs(clicks) do
        local id, part, held, pasted, snapped, inwards, n, after = unpack(c)
        if held then shift_button(steps, id, part)
        else press_button(steps, id, part) end
        shows(steps, snapped)
        gone(steps, pasted)
        shift_button(steps, id, inwards, n)
        shows(steps, after)
        gone(steps, snapped)
    end
    spec("pasted cell values outside the range are shown and snap in on the first click", steps)
end

-- 4. Shift changes nothing else -----------------------------------------------

local function turn_edges(steps, op, k)
    for _, edge in ipairs({ "right", "bottom", "left", "top" }) do
        shift(steps, 6, 3, "centre")
        expect(steps, 6, 3, op, k, edge)
    end
end

do
    local steps = open_puzzle_1()
    add(steps, { click_button = { id = "palette:edge_add" } })
    shift(steps, 6, 3)                              -- placing uses the default k
    expect(steps, 6, 3, "edge_add", 1, "top")
    turn_edges(steps, "edge_add", 1)
    add(steps, { click_button = { id = "palette:scalar_mul", shift = true } })
    shift(steps, 4, 3, "left")
    expect(steps, 4, 3, "scalar_mul", 2)
    shift(steps, 4, 3, "centre")                    -- no edge to turn
    expect(steps, 4, 3, "scalar_mul", 2)

    -- Mv lifts the tile and puts it back unchanged.
    add(steps, { click_button = { id = "palette:drag" } })
    for _, part in ipairs({ "left", "centre", "right" }) do
        shift(steps, 4, 3, part)
        expect(steps, 4, 3, "scalar_mul", 2)
        shift(steps, 6, 3, part)
        expect(steps, 6, 3, "edge_add", 1, "top")
    end

    -- The eraser and right-click still remove.
    add(steps, { click_button = { id = "palette:erase", shift = true } })
    shift(steps, 4, 3, "left")
    empty(steps, 4, 3)
    add(steps, { right_click_cell = { 6, 3, part = "right", shift = true } })
    empty(steps, 6, 3)
    spec("game: Shift only changes the step of a k tile", steps, { solved = S.before("basics") })
end

do
    local def = {
        name = "Shift Turn", grid_w = 10, grid_h = 10,
        source = { x = 1, y = 1 }, input = { rows = 1, cols = 1, values = { { 1 } } },
        sink = { x = 10, y = 10 }, target = { rows = 1, cols = 1, values = { { 1 } } },
        ops = { "matrix_add" },
    }
    specs[#specs + 1] = {
        name = "game: Shift-click turns a two-cell tile one step",
        make_scene = function(sm)
            return require("lua/game/scenes/matrix_scene").new_from_def(def, sm)
        end,
        steps = {
            { click_button = { id = "palette:matrix_add" } },
            -- Shift on the selected tool turns it once.
            { click_button = { id = "palette:matrix_add", shift = true } },
            { assert_button = { id = "palette:matrix_add", label = "M+v" } },
            { assert_button = { label = "M+v" } },
            { click_cell = { 5, 5, shift = true } },
            { assert_tile = { x = 5, y = 6, kind = "op", op = "matrix_add", facing = "bottom" } },
            { click_cell = { 5, 5, part = "left", shift = true } },
            { assert_tile = { x = 4, y = 5, kind = "op", op = "matrix_add", facing = "left" } },
            { assert_tile = { x = 5, y = 6 } },
            { click_cell = { 4, 5, part = "right", shift = true } },
            { assert_tile = { x = 5, y = 4, kind = "op", op = "matrix_add", facing = "top" } },
            { assert_tile = { x = 4, y = 5 } },
        },
    }
end

do
    local steps = open_fixed_pieces("fixed_player", "Fixed Tools, Bent Path")
    add(steps, { click_button = { id = "palette:fixed:scalar_mul" } })
    shift(steps, 5, 2)
    expect(steps, 5, 2, "scalar_mul", -1)
    for _, part in ipairs({ "left", "centre", "right" }) do
        shift(steps, 5, 2, part)
        expect(steps, 5, 2, "scalar_mul", -1)
        add(steps, { assert_text = "x-1" })
    end
    spec("game: a fixed tile ignores Shift-click", steps, { solved = "all" })
end

do
    local steps = open_fixed_pieces("locked_scale", "Locked Scale, Full Maze")
    expect(steps, 5, 3, "edge_scale", 3, "top")
    add(steps, { click_button = { id = "palette:scalar_mul" } })
    for _, part in ipairs({ "left", "centre", "right" }) do
        shift(steps, 5, 3, part)
        expect(steps, 5, 3, "edge_scale", 3, "top")
        add(steps, { assert_text = "x3" })
    end
    spec("game: a locked tile ignores Shift-click", steps, { solved = "all" })
end

do
    local steps = open_editor()
    add(steps, { click_button = { id = "editor:pal:edge_scale", shift = true } })
    shift(steps, 6, 3)
    expect(steps, 6, 3, "edge_scale", 2, "top")
    turn_edges(steps, "edge_scale", 2)

    -- Two-cell tiles turn one step.
    add(steps, { click_button = { id = "editor:pal:matrix_add" } })
    shift(steps, 3, 6)
    add(steps, { assert_tile = { x = 4, y = 6, kind = "op", op = "matrix_add", facing = "right" } })
    shift(steps, 3, 6, "left")
    add(steps,
        { assert_tile = { x = 3, y = 7, kind = "op", op = "matrix_add", facing = "bottom" } },
        { assert_tile = { x = 4, y = 6 } })

    -- Spinners move by one.
    shift_button(steps, "editor:input_rows_inc")
    add(steps,
        { assert_button = { id = "editor:input_cell:3,1" } },
        { assert_button = { id = "editor:input_cell:4,1", visible = false } })
    shift_button(steps, "editor:input_cols_dec")
    add(steps,
        { assert_button = { id = "editor:input_cell:1,1" } },
        { assert_button = { id = "editor:input_cell:1,2", visible = false } })
    shift_button(steps, "editor:target_rows_dec")
    add(steps,
        { assert_button = { id = "editor:target_cell:1,1" } },
        { assert_button = { id = "editor:target_cell:2,1", visible = false } })
    shift_button(steps, "editor:target_cols_inc")
    add(steps,
        { assert_button = { id = "editor:target_cell:1,3" } },
        { assert_button = { id = "editor:target_cell:1,4", visible = false } })

    -- The allowlist toggles once per click.
    shift_button(steps, "editor:allow:transpose")
    add(steps, { assert_button = { id = "editor:allow:transpose", selected = true } })
    shift_button(steps, "editor:allow:transpose")
    add(steps, { assert_button = { id = "editor:allow:transpose", selected = false } })

    -- The eraser and right-click still remove.
    add(steps, { click_button = { id = "editor:pal:erase", shift = true } })
    shift(steps, 6, 3, "right")
    empty(steps, 6, 3)
    add(steps, { right_click_cell = { 3, 6, shift = true } })
    empty(steps, 3, 6)
    empty(steps, 3, 7)
    spec("editor: Shift only changes the step of a number", steps)
end

return specs
