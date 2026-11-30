-- Either Shift key makes a left click step by 10. UI specs cannot show this: the
-- runner only holds lshift. Everything is clicked through the public mouse
-- handlers at ui_elements() rects.
require("lua/headless/stubs")
local runner      = require("lua/headless/runner")
local MatrixScene = require("lua/game/scenes/matrix_scene")
local EditorScene = require("lua/game/scenes/editor_scene")
local DefParser   = require("lua/game/def_parser")
local Ops         = require("lua/game/ops")
local UI          = require("lua/core/ui")

local function eq(got, want, label)
    assert(got == want, label .. ": expected " .. tostring(want) .. ", got " .. tostring(got))
end

local function element(scene, id)
    local e = UI.find(scene:ui_elements(), id)
    assert(e, "no element " .. id)
    return e
end

-- One left click at the left, centre or right third of an element.
local function click(scene, id, part)
    local r = element(scene, id).rect
    local frac = ({ left = 1 / 6, centre = 1 / 2, right = 5 / 6 })[part or "centre"]
    local x, y = r.x + r.w * frac, r.y + r.h / 2
    scene:mouse_pressed(x, y, 1)
    -- The editor acts on press alone and has no release handler.
    if scene.mouse_released then scene:mouse_released(x, y, 1) end
    scene:draw()   -- as in the game, a frame refreshes the element labels
end

-- The id of the palette button that carries `label`.
local function palette_id(scene, label)
    for _, e in ipairs(scene:ui_elements()) do
        if e.label == label and (e.id:find("^palette:") or e.id:find("^editor:pal:")) then
            return e.id
        end
    end
    error("no palette button " .. label)
end

local function new_game()
    local def, err = DefParser.parse(
        'return { name="Shift", grid_w=10, grid_h=10, sink={x=10,y=10},'
        .. ' input={rows=1,cols=1,values={{1}}}, target={rows=1,cols=1,values={{2}}},'
        .. ' source={x=2,y=2}, ops={"scalar_mul"} }')
    assert(def, "definition does not parse: " .. tostring(err))
    local ctx = runner.setup(function(_, sm) return MatrixScene.new_from_def(def, sm, {}) end)
    local scene = ctx.sm.current
    click(scene, palette_id(scene, Ops.label("scalar_mul")))
    click(scene, "cell:5,5")
    eq(scene:ui_tile(5, 5).scalar, 2, "game tile placed with the default k")
    return scene
end

local function new_editor()
    local sm = {}
    function sm:switch(scene) self.current = scene end
    local editor = EditorScene.new(sm)
    editor:on_enter()
    click(editor, "editor:pal:scalar_mul")
    click(editor, "cell:5,5")
    eq(editor:ui_tile(5, 5).scalar, 2, "editor tile placed with the default k")
    return editor
end

-- Runs fn while `held` is the only key down.
local function holding(held, fn)
    local original = love.keyboard.isDown
    love.keyboard.isDown = function(...)
        for i = 1, select("#", ...) do
            if select(i, ...) == held then return true end
        end
        return false
    end
    local ok, err = pcall(fn)
    love.keyboard.isDown = original
    if not ok then error(err, 0) end
end

-- Right then left twice on a tile or cell that starts at `start`.
local function check(held, step, what, scene, id, value, start)
    holding(held, function()
        local label = what .. " with " .. held
        click(scene, id, "right")
        eq(value(), start + step, label .. ", right")
        click(scene, id, "left")
        click(scene, id, "left")
        eq(value(), start - step, label .. ", left")
    end)
end

for _, case in ipairs({ { "rshift", 10 }, { "lshift", 10 }, { "lctrl", 1 } }) do
    local held, step = case[1], case[2]

    local game = new_game()
    check(held, step, "game op tile", game, "cell:5,5",
        function() return game:ui_tile(5, 5).scalar end, 2)

    local editor = new_editor()
    check(held, step, "editor op tile", editor, "cell:5,5",
        function() return editor:ui_tile(5, 5).scalar end, 2)

    for _, id in ipairs({ "editor:input_cell:1,1", "editor:target_cell:1,1" }) do
        check(held, step, id, editor, id,
            function() return tonumber(element(editor, id).label) end, 1)
    end
    print("PASS: " .. held .. " steps by " .. step)
end
