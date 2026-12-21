-- Sprite Styles
--
-- Swap Pokemon and trainer sprites for another generation's art: Gen 1
-- Red/Blue or Yellow, Gen 2 Crystal, Gen 3 Emerald, Gen 4 Platinum or Gen 5
-- Black/White.
-- Pokemon animate where that generation animated them.
--
-- The Pokemon sprites are NOT part of this mod: each style reads them from
-- the player's own games, as extracted by Gen1Recomp's launcher (Crystal,
-- Emerald, the Black/White importer) or imported for this mod (Platinum).
-- See lib/sources.lua and lib/platinum.lua.
--
-- Settings apply live: every picture lookup reads the current option, so a
-- change in the F10 menu shows on the next drawn frame (Gen 1 / Gen 2
-- trainers: from the next battle, because those games load the trainer
-- picture when the battle starts).
--
-- How Pokemon are drawn: each visible sprite is a small live canvas, sized
-- like the game's own picture box, redrawn with the current animation frame
-- and handed to the game in place of its native picture.  The game keeps
-- doing all positioning, send-out, faint, move animation and substitute
-- handling itself.
--   Gen 1 (Red/Blue/Yellow): battle.overlay swaps each battler's picture.
--   Gen 2 (Gold/Silver/Crystal): wraps the battle's picture lookup.
--   Gen 3 (FRLG/RSE): wraps the front/back picture providers, so the style
--   also shows on summary, Pokedex and other Gen 3 screens.
-- Anything a style does not cover keeps the game's own art.
local mod = ...

local function info(...)
  if mod.log and type(mod.log.info) == "function" then pcall(mod.log.info, mod.log, ...) end
end

local function option(key, fallback)
  local ok, value = pcall(function() return mod.options:get(key) end)
  if ok and value ~= nil then return value end
  return fallback
end

local function loadData(relative)
  local ok, data = pcall(function()
    return assert(load(assert(mod:read(relative)), "@" .. mod.path .. "/" .. relative))()
  end)
  if ok and data ~= nil then return data end
  mod.log:warn("Sprite Styles: %s could not be read (%s). Reinstall Sprite Styles; the game's own art stays on.",
    relative, tostring(data))
  return nil
end

-- ------- styles and their sprite sources

local graphics = love and love.graphics
local timer = love and love.timer
local canvases = {}
local ours = setmetatable({}, { __mode = "k" })  -- canvas -> true

local tdata = loadData("data/trainers.lua") or { classes = {}, named = {}, sources = {} }

local makeSources = loadData("lib/sources.lua")
local Sources = type(makeSources) == "function" and makeSources(mod, {
  option = option, info = info, loadData = loadData, trainerSources = tdata.sources,
  onClear = function()
    for _, slot in pairs(canvases) do
      if slot.canvas and slot.canvas.release then pcall(slot.canvas.release, slot.canvas) end
    end
    canvases = {}
  end,
}) or nil

local STYLES = {
  { "GEN 1 RED/BLUE", "gen1" },
  { "GEN 1 YELLOW", "gen1y" },
  { "GEN 2 CRYSTAL", "gen2" },
  { "GEN 3 EMERALD", "gen3" },
  { "GEN 4 PLATINUM", "gen4" },
  { "GEN 5 BLACK/WHITE", "gen5" },
}
local BUILTIN = {}
for _, row in ipairs(STYLES) do BUILTIN[row[2]] = true end

-- Add-on styles (e.g. the Sprite Styles Gen 4 pack) export a sprite pack;
-- they load first (optional dependency), so their choice can be offered.
for _, addonId in ipairs({ "sprite_styles_gen4" }) do
  local okF, handle = pcall(function() return mod.find(addonId) end)
  local pack = okF and handle and handle.exports and handle.exports.spriteStylesPack
  if Sources and type(pack) == "table" and Sources.registerAddon(pack) then
    if not BUILTIN[pack.style] then
      table.insert(STYLES, #STYLES, { tostring(pack.label or pack.style):upper(), pack.style })
    end
    info("Sprite Styles: add-on style %s registered", pack.style)
  end
end

local VALID = {}
for _, row in ipairs(STYLES) do VALID[row[2]] = true end

local styleChoices = { { "OFF (GAME'S OWN)", "off" } }
for _, row in ipairs(STYLES) do styleChoices[#styleChoices + 1] = row end

mod.options:define({
  { key = "style", label = "SPRITE STYLE", type = "choice", default = "gen5",
    choices = styleChoices,
    description = "Which generation's Pokemon and trainer sprites to use. Pokemon sprites come from your own imported games: GEN 1 = Red/Blue or Yellow, GEN 2 = Crystal, GEN 3 = Emerald, GEN 4 = your Platinum dump (import it for Sprite Styles in the launcher's mod manager), GEN 5 = the Black/White importer. Applies immediately." },
  { key = "animate", label = "ANIMATION", type = "toggle", default = true,
    description = "Play each style's Pokemon animation. OFF shows the first frame." },
  { key = "animpause", label = "ANIMATION PAUSE", type = "choice", default = "medium",
    choices = { { "NONE", "none" }, { "SHORT", "short" }, { "MEDIUM", "medium" }, { "LONG", "long" } },
    description = "Gen 2, 3 and 4 styles: rest on the first frame between animations (those games played them once, on entry). Gen 5 loops like Black/White." },
  { key = "shrink", label = "SHRUNK SPRITES", type = "choice", default = "sharp",
    choices = { { "SHARP", "sharp" }, { "SMOOTH", "smooth" } },
    description = "Sprites bigger than the game's picture box (Gen 4/5 trainers and large Pokemon in older games) are shrunk to fit. SHARP keeps whole source pixels, so outlines, eyes and faces stay crisp; SMOOTH blends them (softer, but blurrier faces)." },
  { key = "trainerstyle", label = "TRAINER STYLE", type = "choice", default = "match",
    choices = {
      { "SAME AS SPRITE STYLE", "match" },
      { "OFF (GAME'S OWN)", "off" },
      { "GEN 1 RED/BLUE", "gen1" },
      { "GEN 1 YELLOW", "gen1y" },
      { "GEN 2 CRYSTAL", "gen2" },
      { "GEN 3 FRLG/EMERALD", "gen3" },
      { "GEN 4 PLATINUM", "gen4" },
      { "GEN 5 BLACK/WHITE", "gen5" },
    },
    description = "Which generation's opponent trainer sprites to use, read from your own games like the Pokemon sprites (GEN 3 = FireRed/LeafGreen for Kanto trainers, Emerald for Hoenn; GEN 4 = your Platinum dump; GEN 5 = your Black/White dump, both imported for Sprite Styles in the launcher's mod manager). A trainer that game has no sprite for keeps the game's own." },
  { key = "bgpack", label = "BATTLE BACKGROUNDS", type = "choice", default = "showdown",
    choices = {
      { "OFF (GAME'S OWN)", "off" },
      { "SHOWDOWN", "showdown" },
      { "ESSENTIALS DS", "essentials" },
      { "GEN 3 FRLG/EMERALD", "gen3" },
      { "GEN 4 PLATINUM", "gen4" },
      { "GEN 5 BLACK/WHITE", "gen5" },
    },
    description = "Battle scenes per area in every game, wide enough to fill a 16:9 screen. GEN 3 reads the backgrounds of your FireRed/LeafGreen (else Emerald) import, GEN 4 those of your Platinum dump, GEN 5 renders the 3D scenes of your Black/White dump (seasons follow the month); in FireRed/LeafGreen/Ruby/Sapphire/Emerald, GEN 3 is the game's own. Applies immediately." },
  { key = "bwseason", label = "GEN 5 SEASON", type = "choice", default = "spring",
    choices = { { "SPRING", "spring" }, { "SUMMER", "summer" }, { "AUTUMN", "autumn" }, { "WINTER", "winter" },
      { "FOLLOW THE MONTH", "month" } },
    description = "Season of the GEN 5 BLACK/WHITE backgrounds that change with the seasons (routes, tall grass). FOLLOW THE MONTH uses Black/White's own cycle (spring in January, May, September; winter in April, August, December)." },
  { key = "transitions", label = "BATTLE TRANSITIONS", type = "toggle", default = true,
    description = "With battle backgrounds on: a full-screen 16:9 transition (swirls, wipes, hexagons...) leads into each battle." },
  { key = "seehud", label = "SEE-THROUGH HUD", type = "toggle", default = true,
    description = "Red/Blue/Yellow and Gold/Silver/Crystal with battle backgrounds on: the white paper around the HP boxes (names, levels, HP bars) is see-through, so the background shows behind them instead of white boxes. The HP and EXP bars stay solid." },
  { key = "widebars", label = "FILL 16:9 BARS", type = "toggle", default = true,
    description = "Extend the battle background into the black bars around the game, so it fills a widescreen (e.g. AYN Thor top screen). The game frame itself is untouched." },
})

-- The chosen style id (trainers follow it even when the Pokemon sprites of
-- that style are not imported), or nil when OFF.
-- background set; a saved choice that no longer exists falls back to SHOWDOWN
local function bgPack()
  local pack = option("bgpack", "showdown")
  if pack ~= "off" and pack ~= "showdown" and pack ~= "essentials" and pack ~= "gen3" and pack ~= "gen4" and pack ~= "gen5" then
    return "showdown"
  end
  -- the Gen 3 games' own backgrounds are already the GEN 3 set
  if pack == "gen3" and tonumber(mod.generation) == 3 then return "off" end
  return pack
end

-- backgrounds read from the player's games (lib/scenes.lua)
local ROM_PACKS = { gen3 = true, gen4 = true, gen5 = true }
local makeScenes = loadData("lib/scenes.lua")
local Scenes = type(makeScenes) == "function" and Sources
  and makeScenes(mod, { info = info, sources = Sources }) or nil
local sceneImages = {}
-- love Image of one background picture, or nil:
--   variant "frame" / "wide" (Gen 3 games: 240x160 / 352x200),
--   "gb" / "gbwide" (Gen 1 / Gen 2 games: 160x144 / 288x168)
local function packImage(pack, name, variant)
  local key = pack .. "/" .. name .. "/" .. variant
  if ROM_PACKS[pack] and Scenes and Scenes.variant then key = key .. "/" .. Scenes.variant(pack) end
  local hit = sceneImages[key]
  if hit ~= nil then return hit or nil end
  local ok, img = pcall(function()
    if ROM_PACKS[pack] then
      if not Scenes then return nil end
      local target = (variant == "gb" or variant == "gbwide") and "gb" or "gba"
      local frame, wide = Scenes.build(pack, name, target)
      local data = (variant == "wide" or variant == "gbwide") and wide or frame
      return data and love.graphics.newImage(data) or nil
    end
    local rel = ({ frame = "", wide = "wide/", gb = "gb/", gbwide = "gb/wide/" })[variant]
    return mod.assets:image("assets/backgrounds/" .. pack .. "/" .. rel .. name .. ".png")
  end)
  hit = ok and img or false
  if hit then hit:setFilter("nearest", "nearest") end
  sceneImages[key] = hit
  return hit or nil
end
-- for tests and other mods
mod.exports.backgroundImage = packImage

local function currentStyle()
  local style = option("style", "gen5")
  if VALID[style] then return style end
  return nil
end

-- The style whose Pokemon sprites should replace the game's right now, or
-- nil: OFF, or the style is the running game's own (Crystal in Crystal,
-- Emerald in Emerald), which keeps the game's art and animation.
local function pokemonStyle()
  local style = currentStyle()
  if not (style and Sources) then return nil end
  if Sources.isNative(style) then return nil end
  return style
end

local function record(style, dex, side, shiny)
  if not (style and Sources) then return nil end
  return Sources.get(style, dex, side, shiny)
end

-- ------- frame playback onto live canvases

local function now()
  return (timer and timer.getTime and timer.getTime()) or 0
end

local PAUSE_MS = { none = 0, short = 1500, medium = 3000, long = 6000 }
local REST = 0  -- step id for "resting on the first frame"

-- index of the step showing now, or REST between loops of entry animations
local function stepOf(rec)
  local steps = rec.steps
  if #steps <= 1 or option("animate", true) == false then return 1 end
  local pause = rec.paused and (PAUSE_MS[option("animpause", "medium")] or 3000) or 0
  local t = (now() * 1000) % (rec.total + pause)
  if t >= rec.total then return REST end
  for i, s in ipairs(steps) do
    if t < s.ms then return i end
    t = t - s.ms
  end
  return #steps
end

local quads = setmetatable({}, { __mode = "k" })  -- rec -> { key -> quad }
local function quadFor(rec, frame, whole)
  local list = quads[rec]
  if not list then list = {}; quads[rec] = list end
  local key = (whole and "w" or "b") .. frame
  local q = list[key]
  if not q then
    local cx = ((frame - 1) % rec.cols) * rec.cellW
    local cy = math.floor((frame - 1) / rec.cols) * rec.cellH
    local iw, ih = rec.image:getDimensions()
    if whole then
      q = graphics.newQuad(cx, cy, rec.cellW, rec.cellH, iw, ih)
    else
      local b = rec.box
      q = graphics.newQuad(cx + b[1], cy + b[2], b[3], b[4], iw, ih)
    end
    list[key] = q
  end
  return q
end

-- colour flash used by Platinum's fades: the sprite's shape in one colour,
-- drawn over it with the fade's strength as alpha
local tint
local function tintShader()
  if tint == nil then
    local ok, sh = pcall(graphics.newShader, [[
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  return vec4(color.rgb, Texel(tex, tc).a * color.a);
}
]])
    tint = ok and sh or false
  end
  return tint or nil
end

-- The live canvas for one sprite in a boxW x boxH picture box, redrawn when
-- the animation step changed.  nil = keep game art.
--   anchor = { feet row, centre x } of the game's own picture for this
--   species: the style's feet go on that row and its centre on that
--   column, so the game's per-species placement puts it where the original
--   stood.  Without one, the art sits on the box's bottom-centre.
-- SHRUNK SPRITES: "sharp" (whole pixels) or "smooth" (blended)
local function shrinkMode()
  return option("shrink", "sharp") == "smooth" and "smooth" or "sharp"
end

local function canvasFor(dex, side, shiny, boxW, boxH, anchor)
  if not (graphics and graphics.newCanvas) then return nil end
  local style = pokemonStyle()
  if not style then return nil end
  local rec = record(style, dex, side, shiny)
  if not rec then return nil end
  local mode = shrinkMode()
  local key = rec.key .. "@" .. boxW .. "x" .. boxH .. "@" .. mode
  if anchor then key = key .. "@" .. anchor[1] .. ":" .. anchor[2] end
  local slot = canvases[key]
  if not slot then
    local ok, canvas = pcall(graphics.newCanvas, boxW, boxH)
    if not ok or not canvas then return nil end
    canvas:setFilter("nearest", "nearest")
    slot = { canvas = canvas, step = -1 }
    canvases[key] = slot
    ours[canvas] = true
  end
  local step = stepOf(rec)
  if slot.step ~= step or slot.rec ~= rec then
    local s = step == REST and { frame = 1 } or rec.steps[step]
    local b = rec.box
    local feet = anchor and math.max(1, math.min(boxH, anchor[1])) or boxH
    -- pixelScale: art drawn bigger in its own game (Gen 1 backs at 2x);
    -- upscaling stays in whole steps so pixels stay square
    local scale = math.min(rec.pixelScale or 1, boxW / b[3], feet / b[4])
    if scale > 1 then scale = math.floor(scale) end
    rec.image:setFilter((scale < 1 and mode == "smooth") and "linear" or "nearest", "nearest")
    local w = b[3] * scale
    local x = anchor and (anchor[2] - w / 2) or (boxW - w) / 2
    x = math.floor(math.max(0, math.min(boxW - w, x)) + 0.5)
    local y = feet - b[4] * scale
    if mode ~= "smooth" then y = math.floor(y + 0.5) end
    graphics.push("all")
    graphics.setCanvas(slot.canvas)
    graphics.origin()
    graphics.setScissor()
    graphics.setShader()
    graphics.setBlendMode("alpha")
    graphics.setColor(1, 1, 1, 1)
    graphics.clear(0, 0, 0, 0)
    local tf = s.tf
    if not tf then
      graphics.draw(rec.image, quadFor(rec, s.frame, false), x, y, 0, scale, scale)
    elseif not tf.invisible then
      -- transformed around the cell's centre, like the GBA's affine sprites;
      -- Platinum rotates around centre + pivot and can tint (palette fade)
      local hw, hh = rec.cellW / 2, rec.cellH / 2
      local px = x + (hw - b[1]) * scale + tf.x2 * scale
      local py = y + (hh - b[2]) * scale + tf.y2 * scale
      local quad = quadFor(rec, s.frame, true)
      local pivot = (tf.pivot or 0) * scale
      local function body()
        if pivot ~= 0 and tf.rotation ~= 0 then
          graphics.translate(px + pivot, py)
          graphics.rotate(tf.rotation)
          graphics.translate(-(px + pivot), -py)
          graphics.draw(rec.image, quad, px, py, 0, scale * tf.sx, scale * tf.sy, hw, hh)
        else
          graphics.draw(rec.image, quad, px, py, tf.rotation, scale * tf.sx, scale * tf.sy, hw, hh)
        end
      end
      body()
      local tint = tf.blend and tintShader()
      if tint then
        graphics.setShader(tint)
        graphics.setColor(tf.blend.r, tf.blend.g, tf.blend.b, tf.blend.k)
        body()
        graphics.setShader()
        graphics.setColor(1, 1, 1, 1)
      end
    end
    graphics.pop()
    slot.step, slot.rec = step, rec
  end
  return slot.canvas, rec
end

mod.exports.currentStyle = currentStyle
mod.exports.pokemonStyle = pokemonStyle
-- for tests and other mods: which animation step a sprite shows right now
-- (0 = resting between loops) and the loop length in ms
mod.exports.animationFrame = function(style, dex, side, shiny)
  local rec = record(style, dex, side or "front", shiny)
  return rec and stepOf(rec) or nil, rec and rec.total or nil
end
mod.exports.canvasFor = canvasFor
mod.exports.sources = Sources

-- ------- trainer sprites (TRAINER STYLE)
--
-- Read from the player's own games (lib/sources.lua S.trainerData); no art
-- ships with the mod.  Named characters (gym leaders, Elite Four, champions,
-- rivals, villain admins) match by name; everyone else by trainer class and,
-- on Gen 3, gender.  No sprite in the chosen style = the game's own art.

local generation = tonumber(mod.generation)
local BOX = generation == 3 and 64 or 56  -- the game's trainer picture box

-- Crystal's RIVAL1/RIVAL2 classes are Silver; Red/Blue/Yellow's are Blue
local GEN2_CLASSES = { RIVAL1 = { "silver" }, RIVAL2 = { "silver" } }
local GEN1_CLASSES = { RIVAL1 = { "blue1", "blue" }, RIVAL2 = { "blue2", "blue" }, RIVAL3 = { "blue" } }

local function classKey(text)
  return (tostring(text or ""):upper():gsub("[^A-Z0-9]", ""))
end

-- The trainer style in effect, or nil (OFF, or the running game's own)
local function trainerStyle()
  local style = option("trainerstyle", "match")
  if style == "match" then style = currentStyle() end
  if not (style and VALID[style] and Sources and Sources.trainerData) then return nil end
  if Sources.trainerNative and Sources.trainerNative(style) then return nil end
  return style
end
mod.exports.trainerStyle = trainerStyle

local function pickFrom(list, female, has)
  if type(list) ~= "table" then return nil end
  local male, fem, seenF = {}, {}, false
  for _, base in ipairs(list) do
    if base == "|f" then seenF = true
    elseif seenF then fem[#fem + 1] = base
    else male[#male + 1] = base end
  end
  if female then
    for _, b in ipairs(fem) do if has(b) then return b end end
  end
  for _, b in ipairs(male) do if has(b) then return b end end
  return nil
end

-- crop to the visible pixels, scale down to fit the box (area average) and
-- stand on the box's bottom centre, like the game's own trainer pics
local function fit(src, box, mode)
  local w, h = src:getDimensions()
  local x0, y0, x1, y1 = w, h, -1, -1
  for y = 0, h - 1 do
    for x = 0, w - 1 do
      local _, _, _, a = src:getPixel(x, y)
      if a > 0 then
        if x < x0 then x0 = x end
        if x > x1 then x1 = x end
        if y < y0 then y0 = y end
        if y > y1 then y1 = y end
      end
    end
  end
  if x1 < 0 then return nil end
  local cw, ch = x1 - x0 + 1, y1 - y0 + 1
  local scale = math.min(1, box / cw, box / ch)
  local ow, oh = math.max(1, math.floor(cw * scale + 0.5)), math.max(1, math.floor(ch * scale + 0.5))
  local out = love.image.newImageData(box, box)
  local ox, oy = math.floor((box - ow) / 2), box - oh
  if scale == 1 then
    out:paste(src, ox, oy, x0, y0, cw, ch)
    return out
  end
  if mode ~= "smooth" then
    -- whole source pixels, sampled at each target pixel's centre
    for ty = 0, oh - 1 do
      local sy = math.min(y1, y0 + math.floor((ty + 0.5) / scale))
      for tx = 0, ow - 1 do
        local sx = math.min(x1, x0 + math.floor((tx + 0.5) / scale))
        local r, g, b, a = src:getPixel(sx, sy)
        if a > 0 then out:setPixel(ox + tx, oy + ty, r, g, b, 1) end
      end
    end
    return out
  end
  for ty = 0, oh - 1 do
    local sy0, sy1 = y0 + ty / scale, y0 + (ty + 1) / scale
    for tx = 0, ow - 1 do
      local sx0, sx1 = x0 + tx / scale, x0 + (tx + 1) / scale
      local r, g, b, a, n = 0, 0, 0, 0, 0
      for sy = math.floor(sy0), math.min(y1, math.ceil(sy1) - 1) do
        for sx = math.floor(sx0), math.min(x1, math.ceil(sx1) - 1) do
          local pr, pg, pb, pa = src:getPixel(sx, sy)
          r, g, b, a, n = r + pr * pa, g + pg * pa, b + pb * pa, a + pa, n + 1
        end
      end
      if n > 0 and a > 0 then
        local alpha = a / n
        -- keep pixel-art edges crisp: mostly-empty pixels stay empty
        if alpha >= 0.5 then out:setPixel(ox + tx, oy + ty, r / a, g / a, b / a, 1) end
      end
    end
  end
  return out
end

local fitted = {}  -- style:base -> ImageData in the game's box, or false
local function fittedData(style, base)
  local mode = shrinkMode()
  local key = style .. ":" .. base .. ":" .. mode
  local hit = fitted[key]
  if hit == nil then
    local src = Sources.trainerData(style, base)
    local ok, data = pcall(function() return src and fit(src, BOX, mode) end)
    hit = ok and data or false
    fitted[key] = hit
  end
  return hit or nil
end

-- who = { id = class id (Gen 1/2) | nil, name, className, female }
-- Returns (style, base) of the picture to use, or nil.
local function trainerPick(who)
  local style = trainerStyle()
  if not style then return nil end
  local function has(b) return fittedData(style, b) ~= nil end
  local base
  if generation == 3 then
    local name = tostring(who.name or ""):lower():gsub("&", "and"):gsub("[^a-z0-9]", "")
    if tdata.named[name] and has(name) then base = name end
    if not base then
      local key = classKey(who.className)
      local list = tdata.classes[key]
      -- FRLG's champion is the rival, whatever the player named him
      if key == "CHAMPION" then list = { "blue" } end
      base = pickFrom(list, who.female, has)
    end
  else
    local key = (classKey(who.id):gsub("^OPP", ""))
    local list = (generation == 2 and GEN2_CLASSES[key]) or (generation == 1 and GEN1_CLASSES[key])
      or tdata.classes[key]
    base = pickFrom(list, false, has)
  end
  if not base then return nil end
  return style, base
end

local trainerImages = {}  -- style:base -> love Image
local function trainerImage(who)
  local style, base = trainerPick(who)
  if not style then return nil end
  local key = style .. ":" .. base .. ":" .. shrinkMode()
  local img = trainerImages[key]
  if not img then
    img = love.graphics.newImage(fittedData(style, base))
    img:setFilter("nearest", "nearest")
    trainerImages[key] = img
  end
  return img, style, base
end

local function dexOf(pokemon, species)
  local def = pokemon and species and pokemon[species]
  return def and tonumber(def.dex) or nil
end

-- ------- 16:9 battle transitions (Pokemon Essentials masks)
--
-- Greyscale masks: a pixel turns black once the transition's progress passes
-- its brightness.  Stretched over the game's whole 16:9 playfield in window
-- space, played from the moment the game starts its own battle transition,
-- held black until the battle's first frame, then faded into the battle.
-- Only while battle backgrounds are on.
local Transition = {}
do
  local IN_TIME, OUT_TIME, MAX_HOLD, SOFT = 0.75, 0.3, 2.5, 0.08
  local state
  local shader, shaderTried = nil, false
  local masks = {}

  local function getShader()
    if shaderTried then return shader end
    shaderTried = true
    local ok, sh = pcall(love.graphics.newShader, [[
      extern number progress;
      extern number soft;
      vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
        float m = Texel(tex, tc).r;
        float a = clamp((progress - m) / soft, 0.0, 1.0);
        return vec4(0.0, 0.0, 0.0, a * color.a);
      }
    ]])
    shader = ok and sh or nil
    return shader
  end

  local function mask(name)
    local hit = masks[name]
    if hit == nil then
      local ok, img = pcall(function() return mod.assets:image("assets/transitions/" .. name .. ".png") end)
      hit = ok and img or false
      if hit then hit:setFilter("linear", "linear") end
      masks[name] = hit
    end
    return hit or nil
  end

  local function enabled()
    return bgPack() ~= "off" and option("transitions", true) ~= false
  end

  -- The game has just started its own battle transition.  `pick` is the mask
  -- chosen for this situation, or nil to let the game's own (special)
  -- transition play untouched.
  function Transition.begin(pick)
    if not enabled() or not pick then state = nil; return end
    state = { t0 = now(), phase = "in", mask = pick }
  end

  -- Gen 1 / Gen 2: the big moments get the fancier masks; every other battle
  -- the simpler ones, from the same three facts the games choose their own
  -- wipe from (trainer or wild, stronger opponent, cave/dungeon).
  Transition.SPECIAL = { legendary = "flower", league = "hexagons", leader = "sparkle", boss = "bubbles" }
  function Transition.forClassic(ctx, special)
    if special and Transition.SPECIAL[special] then return Transition.SPECIAL[special] end
    ctx = type(ctx) == "table" and ctx or {}
    local trainer, stronger, dungeon = ctx.trainer and true, ctx.stronger and true, ctx.dungeon and true
    if trainer then
      if dungeon then return stronger and "clock" or "wipe_up" end
      return stronger and "split_close" or "split_open"
    end
    if dungeon then return stronger and "dots" or "wipe_down" end
    return stronger and "bars" or "steps"
  end

  -- Gen 3: the game's own pick (pokeemerald / pokefirered battle_setup.c)
  -- mapped one-to-one; anything special (legendaries, Regis, Elite Four and
  -- champion mugshots, Aqua / Magma, Battle Frontier, Pokedude...) keeps the
  -- game's own transition.
  Transition.GEN3 = {
    SLICE = "steps", WHITE_BARS_FADE = "bars", WHITEFADE = "bars",          -- wild, outdoors
    CLOCKWISE_WIPE = "clock", CLOCKWISE_BLACKFADE = "clock",                -- wild, cave
    GRID_SQUARES = "dots", BLUR = "sparkle",                                -- cave / dark cave
    WAVE = "wipe_down", RIPPLE = "bubbles",                                 -- water
    POKEBALLS_TRAIL = "split_open", ANGLED_WIPES = "hexagons", SHARDS = "hexagons", -- trainer, outdoors
    SHUFFLE = "flower", BIG_POKEBALL = "split_close",                       -- trainer, cave
    SWIRL = "wipe_up",                                                      -- trainer, water
  }

  -- for tests and other mods: the mask playing now, or nil
  mod.exports.transitionMask = function() return state and state.mask or nil end

  -- the battle screen has drawn: reveal it
  function Transition.battleVisible()
    if state and state.phase ~= "out" then
      state.phase, state.t1 = "out", now()
    end
  end

  local okR, Renderer = pcall(require, "src.render.Renderer")
  local function area(viewport)
    if okR and type(Renderer) == "table" and type(Renderer.frameRects) == "function" then
      local ok, R = pcall(Renderer.frameRects, Renderer)
      if ok and type(R) == "table" and R.vuw and R.vuw > 0 then return R.vux, R.vuy, R.vuw, R.vuh end
    end
    if type(viewport) == "table" and viewport.width then return 0, 0, viewport.width, viewport.height end
    return nil
  end

  function Transition.draw(viewport)
    if not state then return end
    local t = now()
    local progress, alpha = 1, 1
    if state.phase == "in" then
      progress = math.min(1 + SOFT, (t - state.t0) / IN_TIME * (1 + SOFT))
      if t - state.t0 > IN_TIME + MAX_HOLD then Transition.battleVisible() end
    end
    if state.phase == "out" then
      alpha = 1 - (t - state.t1) / OUT_TIME
      if alpha <= 0 then state = nil; return end
    end
    local x, y, w, h = area(viewport)
    if not x then return end
    local G = love.graphics
    G.push("all")
    G.origin()
    local img = mask(state.mask)
    local sh = getShader()
    if state.phase == "in" and img and sh then
      sh:send("progress", progress)
      sh:send("soft", SOFT)
      G.setShader(sh)
      G.setColor(1, 1, 1, 1)
      local iw, ih = img:getDimensions()
      G.draw(img, x, y, 0, w / iw, h / ih)
      G.setShader()
    else
      -- held black / fading into the battle (or no shader support: a fade)
      local a = alpha
      if state.phase == "in" and not (img and sh) then a = math.min(1, (t - state.t0) / IN_TIME) end
      G.setColor(0, 0, 0, a)
      G.rectangle("fill", x, y, w, h)
    end
    G.pop()
  end

  mod.hooks:wrap("render.hud", function(nextFn, game, viewport)
    local result = nextFn(game, viewport)
    Transition.draw(viewport)
    return result
  end)
end

-- ------- Gen 1: Red / Blue / Yellow

if generation == 1 then
  local okStats, Stats = pcall(require, "src.pokemon.Stats")
  local okBattle, BattleState = pcall(require, "src.battle.BattleState")
  local FRONT_BOX, BACK_BOX = 56, 64
  local transformed = setmetatable({}, { __mode = "k" })  -- native img -> species
  local native = setmetatable({}, { __mode = "k" })       -- battler -> native img
  local shownSpecies = setmetatable({}, { __mode = "k" }) -- battler -> species

  local function isShiny(mon)
    if not (okStats and Stats.isShiny and mon and mon.dvs) then return false end
    local ok, shiny = pcall(Stats.isShiny, mon.dvs)
    return ok and shiny == true
  end

  if okBattle and type(BattleState) == "table" then
    -- Transform's swapped-in pic names the copied species
    if type(BattleState.speciesSprite) == "function" then
      local original = BattleState.speciesSprite
      BattleState.speciesSprite = function(self, species, isPlayerSide)
        local img = original(self, species, isPlayerSide)
        if img then transformed[img] = species end
        return img
      end
    end
    -- The Game Boy drew back pics 2x from 32x32; styles ship full-size back
    -- art, so our back canvases draw at 1x.  Only our canvases have no
    -- source path, which is how they are told apart here.
    if type(BattleState.resolveBattleScale) == "function" then
      local original = BattleState.resolveBattleScale
      BattleState.resolveBattleScale = function(data, side, path, species)
        if side == "back" and path == nil and pokemonStyle() then return 1 end
        return original(data, side, path, species)
      end
    end
    -- trainer front pic, loaded when the battle starts
    if type(BattleState.trainerSprite) == "function" then
      local original = BattleState.trainerSprite
      BattleState.trainerSprite = function(data, trainer, oppClass, partyIndex)
        local ok, image = pcall(function() return oppClass and trainerImage({ id = oppClass }) end)
        if ok and image then return image end
        return original(data, trainer, oppClass, partyIndex)
      end
    end
  end

  local function restyle(battle, battler, side)
    if not (battler and battler.mon and battler.sprite) then return end
    local current = battler.sprite
    if not ours[current] then
      native[battler] = current
      shownSpecies[battler] = transformed[current] or battler.mon.species
    end
    local species = shownSpecies[battler] or battler.mon.species
    local dex = dexOf(battle.data and battle.data.pokemon, species)
    local box = side == "front" and FRONT_BOX or BACK_BOX
    local canvas = dex and canvasFor(dex, side, isShiny(battler.mon), box, box)
    if canvas then
      battler.sprite = canvas
    elseif ours[current] and native[battler] then
      battler.sprite = native[battler]  -- style turned off or lacks it
    end
  end

  mod.hooks:wrap("battle.overlay", function(nextFn, battle)
    nextFn(battle)
    if type(battle) ~= "table" then return end
    -- the Pokemon Tower ghost keeps its disguise until the Silph Scope
    local ghost = battle.ghostReal and battle.enemy and battle.enemy.name == "GHOST"
    if battle.enemy and not ghost and not battle.ghostReveal then
      restyle(battle, battle.enemy, "front")
    end
    if battle.player then restyle(battle, battle.player, "back") end
  end)
  info("Sprite Styles ready on Gen 1")

-- ------- Gen 2: Gold / Silver / Crystal

elseif generation == 2 then
  local FRONT_BOX, BACK_BOX = 56, 48
  local okBattle, BattleState = pcall(require, "src.ui.gen2.BattleState")
  if okBattle and type(BattleState) == "table" and type(BattleState.pic) == "function" then
    local originalPic = BattleState.pic
    BattleState.pic = function(self, mon, back)
      local image, trueColor, path = originalPic(self, mon, back)
      if mon and mon.species then
        local dex = dexOf(self.pokemon, mon.species)
        local side = back and "back" or "front"
        local box = back and BACK_BOX or FRONT_BOX
        local canvas = dex and canvasFor(dex, side, mon.shiny == true, box, box)
        if canvas then
          -- a path of our own tells Crystal its pic was replaced, so its own
          -- intro animation stands down instead of drawing over the style
          return canvas, true, "sprite_styles:" .. tostring(pokemonStyle()) .. ":" .. side .. ":" .. dex
        end
      end
      return image, trueColor, path
    end
    local okAssets, Assets = pcall(require, "src.render.Assets")
    local composedPaths = {}
    if type(BattleState.trainerArt) == "function" then
      local originalArt = BattleState.trainerArt
      BattleState.trainerArt = function(data, classId)
        -- the battle loads the picture by path: hand it a composed one
        local okP, style, base = pcall(function()
          if classId then return trainerPick({ id = classId }) end
        end)
        if okP and style and okAssets and type(Assets.compose) == "function" then
          local path = "sprite_styles/trainers/" .. style .. "/" .. base .. "_" .. shrinkMode() .. ".png"
          if not composedPaths[path] then
            local data = fittedData(style, base)
            Assets.compose(path, function() return data:clone() end)
            composedPaths[path] = true
          end
          return path, true
        end
        return originalArt(data, classId)
      end
    end
    info("Sprite Styles ready on Gen 2")
  else
    mod.log:warn("Sprite Styles: this Gen1Recomp build has no Gen 2 battle picture seam; sprites unchanged.")
  end

-- ------- Gen 3: FireRed / LeafGreen / Ruby / Sapphire / Emerald

elseif generation == 3 then
  local BOX = 64
  local okP, Pokemon = pcall(require, "src.core.game3.pokemon")
  local okA, MonAnim = pcall(require, "src.core.game3.mon_anim")
  local okT, TrainerPic = pcall(require, "src.core.game3.trainer_pic")
  local okC, Gen3Compat = pcall(require, "src.mods.Gen3Compat")
  if not (okP and type(Pokemon) == "table") then
    mod.log:warn("Sprite Styles: Gen 3 picture module unavailable; sprites unchanged.")
    return
  end

  local function national(species)
    species = tonumber(species)
    if not species then return nil end
    if type(Pokemon.national) == "function" then
      local ok, dex = pcall(Pokemon.national, species)
      if ok and tonumber(dex) then return tonumber(dex) end
    end
    if species >= 1 and species <= 251 then return species end
    return nil
  end

  local entries = {}
  local anchors = loadData("data/gen3_anchors.lua") or {}
  local familyAnchors
  local function anchorFor(dex, side)
    if familyAnchors == nil then
      local okPr2, Profile2 = pcall(require, "src.core.game3.profile")
      local fam = okPr2 and type(Profile2.family) == "function" and Profile2.family() or "rse"
      familyAnchors = anchors[fam] or anchors.rse or false
    end
    return familyAnchors and familyAnchors[side] and familyAnchors[side][dex] or nil
  end
  local function entryFor(species, form, shiny, side)
    -- alternate forms (Castform weather, Deoxys, Unown letters) keep native art
    if (tonumber(form) or 0) ~= 0 then return nil end
    local dex = national(species)
    if not dex then return nil end
    local canvas = canvasFor(dex, side, shiny == true, BOX, BOX, anchorFor(dex, side))
    if not canvas then return nil end
    local entry = entries[canvas]
    if not entry then
      entry = { image = canvas, w = BOX, h = BOX, spriteStyle = true }
      entries[canvas] = entry
    end
    return entry
  end

  -- One wrapper per provider, installed once.  `busy` stops a loop if
  -- another mod wraps us and we are later handed that mod as upstream.
  local function wrapProvider(tbl, name, build)
    local upstream = tbl[name]
    if type(upstream) ~= "function" then return false end
    local busy = false
    tbl[name] = function(...)
      if busy then return upstream(...) end
      busy = true
      local ok, result = pcall(build, ...)
      busy = false
      if ok and result then return result end
      return upstream(...)
    end
    return true
  end

  local function liveTrainer(picId)
    local okB, Battle = pcall(require, "src.core.game3.battle.init")
    if not okB then Battle = nil end
    local st = type(Battle) == "table" and ((type(Battle.getState) == "function" and Battle.getState()) or Battle._st)
    if type(st) ~= "table" or st.wild then return nil end
    local function gender(id)
      if id == nil then return false end
      local ok, rec = pcall(function() return mod.content.trainers:get(tostring(id)) end)
      local g = ok and type(rec) == "table" and tonumber(rec.gender) or 0
      return g == 1 or g >= 128
    end
    if st.trainerB and picId == st.trainerB.pic then
      return { name = st.trainerB.name, className = st.trainerB.className, female = gender(st.trainerIdB) }
    end
    if picId == st.trainerPicId then
      return { name = st.trainerName, className = st.trainerClassName, female = gender(st.trainerId) }
    end
    return nil
  end

  local installed = false
  local frameNo = 0
  local function install()
    if installed then return end
    installed = true
    -- (species, form, shiny, ...) for every provider
    for _, row in ipairs({ { "frontPic", "front" }, { "frontPicDontHandleDeoxys", "front" },
                           { "backPic", "back" }, { "backPicDontHandleDeoxys", "back" } }) do
      wrapProvider(Pokemon, row[1], function(species, form, shiny)
        return entryFor(species, form, shiny, row[2])
      end)
    end
    if Pokemon.frontSprite ~= nil then Pokemon.frontSprite = Pokemon.frontPic end
    -- Emerald's own two-frame idle would otherwise flash the native art
    if okA and type(MonAnim) == "table" then
      wrapProvider(MonAnim, "framePic", function(species, frame, shiny, kind, mon, form)
        return entryFor(species, form, shiny, "front")
      end)
    end
    if okT and type(TrainerPic) == "table" then
      local entries = {}
      wrapProvider(TrainerPic, "front", function(picId)
        local who = liveTrainer(picId)
        local image, style, base = nil, nil, nil
        if who then image, style, base = trainerImage(who) end
        if not image then return nil end
        entries[image] = entries[image] or { image = image, w = 64, h = 64 }
        return entries[image]
      end)
    end
    -- battle backgrounds: one image per terrain key, independent of style
    local okBC, BattleChrome = pcall(require, "src.ui.game3.battle_chrome")
    local okPr, Profile = pcall(require, "src.core.game3.profile")
    local bgmap = loadData("data/backgrounds.lua")
    if okBC and type(BattleChrome) == "table" and bgmap then
      local family = okPr and type(Profile.family) == "function" and Profile.family() or "rse"
      local bgEntries = {}
      local nativeTerrain = BattleChrome.terrain
      -- The game's own backgrounds are black under the text box (the GBA
      -- never showed those 48 rows).  With the text box moved off the
      -- screen (Kanto Gear) that shows as a black bar, so a copy of the
      -- game's background is handed out with the ground band just above it
      -- repeated down to the bottom.  Patching the picture itself works on
      -- every draw path (intro slide included); where the text box is still
      -- drawn it covers this.  One copy per background, made once.
      local filled = setmetatable({}, { __mode = "k" })
      -- copy of a background picture with every all-black row of the
      -- visible 240x160 replaced by the nearest picture row above it (or
      -- below, for a black top), wherever the game left those rows black
      local function isBlackRow(data, y, w)
        local dark = 0
        for x = 0, w - 1 do
          local r, g, b, a = data:getPixel(x, y)
          if a < 0.05 or (r < 0.03 and g < 0.03 and b < 0.03) then dark = dark + 1 end
        end
        return dark >= w * 0.97
      end
      local function fillCopy(src, w, h)
        local G = love.graphics
        local c = G.newCanvas(w, h, { dpiscale = 1 })
        G.push("all")
        G.setCanvas(c)
        G.origin(); G.setScissor(); G.setShader(); G.setBlendMode("alpha")
        G.clear(0, 0, 0, 0)
        G.setColor(1, 1, 1, 1)
        G.draw(src, 0, 0)
        G.pop()
        local data = c:newImageData()
        c:release()
        local vw, vh = math.min(240, w), math.min(160, h)
        local black, any = {}, false
        for y = 0, vh - 1 do
          black[y] = isBlackRow(data, y, vw)
          if not black[y] then any = true end
        end
        if any then
          local first
          for y = 0, vh - 1 do if not black[y] then first = y; break end end
          local last = first
          for y = 0, vh - 1 do
            if not black[y] then last = y
            elseif y < first then data:paste(data, 0, y, 0, first, w, 1)
            else data:paste(data, 0, y, 0, last, w, 1) end
          end
        end
        local img = G.newImage(data)
        img:setFilter("nearest", "nearest")
        return img
      end
      local function withGround(native)
        if type(native) ~= "table" or not native.image or not native.bgImage then return native end
        local hit = filled[native]
        if hit ~= nil then return hit or native end
        filled[native] = false
        local ok, entry = pcall(function()
          local copy = {}
          for k, v in pairs(native) do copy[k] = v end
          local iw, ih = native.image:getDimensions()
          local bw, bh = native.bgImage:getDimensions()
          copy.image = fillCopy(native.image, iw, ih)
          copy.bgImage = fillCopy(native.bgImage, bw, bh)
          return copy
        end)
        if ok and entry then filled[native] = entry; return entry end
        return native
      end
      wrapProvider(BattleChrome, "terrain", function(key)
        local pack = bgPack()
        local packMap = type(bgmap[pack]) == "table" and bgmap[pack] or nil
        local map = packMap and (packMap[family] or packMap.rse)
        local name = map and map[tostring(key or "")]
        if not name then
          local native = type(nativeTerrain) == "function" and nativeTerrain(key) or nil
          return native and withGround(native) or nil
        end
        local image = packImage(pack, name, "frame")
        name = pack .. "/" .. name
        -- a GEN 5 SEASON change makes a new picture: a new entry too
        if ROM_PACKS[pack] and Scenes and Scenes.variant then name = name .. "/" .. Scenes.variant(pack) end
        local entry = bgEntries[name .. "|" .. tostring(key)]
        if entry == nil then
          if image then
            local native = type(nativeTerrain) == "function" and nativeTerrain(key) or nil
            -- The game caches one draw quad per background key, sized from
            -- whichever picture it saw first.  Our scene therefore comes in
            -- the game's own picture size (256x256, scene top-left): then
            -- switching between OFF and a set never draws a picture through
            -- the other one's quad (that squashed or zoomed the background).
            local W = type(native) == "table" and tonumber(native.w) or 256
            local H = type(native) == "table" and tonumber(native.h) or 256
            local okP, padded = pcall(function()
              local iw, ih = image:getDimensions()
              if iw == W and ih == H then return image end
              local G = love.graphics
              local c = G.newCanvas(W, H, { dpiscale = 1 })
              G.push("all")
              G.setCanvas(c)
              G.origin(); G.setScissor(); G.setShader(); G.setBlendMode("alpha")
              G.clear(0, 0, 0, 0)
              G.setColor(1, 1, 1, 1)
              G.draw(image, 0, 0)
              G.pop()
              local data = c:newImageData()
              c:release()
              local out = G.newImage(data)
              out:setFilter("nearest", "nearest")
              return out
            end)
            if okP and padded then image = padded else W, H = 240, 160 end
            -- no split platforms: the intro draws the full scene; the
            -- post-catch Pokedex scene stays the game's own
            entry = { image = image, w = W, h = H, spriteStyleBg = true,
                      postDexImage = type(native) == "table" and native.postDexImage or nil }
          else
            entry = false
          end
          bgEntries[name .. "|" .. tostring(key)] = entry
        end
        return entry or nil
      end)
    end
    -- 16:9 bars: when a battle draws one of our backgrounds this frame,
    -- paint the letterbox around the game frame from its wide version.
    -- The wide image holds the 240x160 frame at (WIDE_OX, WIDE_OY).
    local WIDE_OX, WIDE_OY = 56, 20
    local pendingWide, pendingFrame
    if okBC and type(BattleChrome) == "table" and type(BattleChrome.drawTerrain) == "function" and bgmap then
      local family = okPr and type(Profile.family) == "function" and Profile.family() or "rse"
      local wideImages = {}
      local drawTerrain = BattleChrome.drawTerrain
      BattleChrome.drawTerrain = function(key, ...)
        local drawn = drawTerrain(key, ...)
        if drawn then Transition.battleVisible() end
        if drawn and option("widebars", true) ~= false then
          local pack = bgPack()
          local packMap = type(bgmap[pack]) == "table" and bgmap[pack] or nil
          local map = packMap and (packMap[family] or packMap.rse)
          local name = map and map[tostring(key or "building")]
          local img = name and packImage(pack, name, "wide")
          if img then pendingWide, pendingFrame = img, frameNo end
        end
        return drawn
      end
      -- Drawn from render.letterbox: inside the renderer, after the window is
      -- cleared and BEFORE the game frame is drawn, so the wide image sits
      -- underneath the frame.  The frame's real placement comes from the
      -- renderer itself (any scale mode, Kanto Gear layouts, dual screens),
      -- and drawing is clipped to the game's playfield.
      local okR, Renderer = pcall(require, "src.render.Renderer")
      local function frameRect(info)
        -- Gen 3's own flat presenter (src/core/game3/display.lua) draws the
        -- 240x160 frame itself at info.ox/oy with info.Sx/Sy and hands the
        -- hook exactly those numbers; the Renderer's rects don't apply then.
        if type(info) == "table" and info.generation == 3 and info.renderer ~= nil
            and tonumber(info.Sx) and tonumber(info.Sy) and tonumber(info.ox) and tonumber(info.oy) then
          return info.ox, info.oy, info.Sx, info.Sy, info.viewX or 0, info.viewY or 0,
            info.viewWidth or info.ww or 0, info.viewHeight or info.wh or 0
        end
        if okR and type(Renderer) == "table" and type(Renderer.frameRects) == "function" then
          local ok, R = pcall(Renderer.frameRects, Renderer)
          if ok and type(R) == "table" then
            local uiw, uih = 240, 160
            if type(Renderer.uiSize) == "function" then uiw, uih = Renderer:uiSize() end
            if uiw == 240 and uih == 160 and R.uox and R.Ux then
              return R.uox, R.uoy, R.Ux, R.Uy, R.vux, R.vuy, R.vuw, R.vuh
            end
            if R.ox and R.Sx and R.vpw and math.abs(R.vpw / R.Sx - 240) < 0.5 then
              return R.ox, R.oy, R.Sx, R.Sy, R.vux, R.vuy, R.vuw, R.vuh
            end
          end
        end
        -- fallback: the hook's own metrics
        if type(info) == "table" and info.ox and info.scale then
          local sx = info.scale / (info.dpiX or 1)
          local sy = info.scale / (info.dpiY or 1)
          return info.ox, info.oy, sx, sy, 0, 0, info.ww or 0, info.wh or 0
        end
        return nil
      end
      -- Where the 240x160 frame really lands: whichever presenter draws it
      -- (Gen1Recomp's renderer, Gen 3's own flat presenter, a mod's layout)
      -- ends in love.graphics.draw(frameCanvas, x, y, 0, sx, sy).  That call
      -- is watched and its on-target rectangle kept; the wide scene is then
      -- placed from it on the next frame, so it can't drift from the window
      -- whatever layout is active.  The renderer's metrics are only the
      -- first-frame fallback.
      local okD, Display = pcall(require, "src.core.game3.display")
      local seen  -- { x, y, sx, sy, frame }
      local function isFrameCanvas(img)
        if img == nil then return false end
        if okD and type(Display) == "table" and img == Display._canvas then return true end
        if okR and type(Renderer) == "table" and img == Renderer.canvas then
          local okW, w, h = pcall(img.getDimensions, img)
          return okW and w and h and math.abs(w * 160 - h * 240) < 1
        end
        return false
      end
      local G0 = love.graphics
      local realDraw = G0.draw
      G0.draw = function(img, a, b, c, d, e, ...)
        if pendingWide and type(a) == "number" and isFrameCanvas(img) then
          local okW, w, h = pcall(img.getDimensions, img)
          if okW and w and w > 0 and h and h > 0 then
            local sx, sy = tonumber(d) or 1, tonumber(e) or tonumber(d) or 1
            local tp = G0.transformPoint or function(x, y) return x, y end
            local x0, y0 = tp(a, b or 0)
            local x1, y1 = tp(a + w * sx, (b or 0) + h * sy)
            if x1 > x0 and y1 > y0 and (tonumber(c) or 0) == 0 then
              seen = { x = x0, y = y0, sx = (x1 - x0) / 240, sy = (y1 - y0) / 160, frame = frameNo }
            end
          end
        end
        return realDraw(img, a, b, c, d, e, ...)
      end
      mod.hooks:wrap("render.letterbox", function(nextFn, info)
        nextFn(info)
        local img = pendingFrame == frameNo and pendingWide or nil
        if not img then return end
        local fx, fy, sx, sy, cx, cy, cw, ch
        if seen and frameNo - seen.frame <= 2 then
          fx, fy, sx, sy = seen.x, seen.y, seen.sx, seen.sy
          local okV, vx, vy, vw, vh = pcall(function()
            local R = Renderer:frameRects()
            return R.vux, R.vuy, R.vuw, R.vuh
          end)
          if okV and vw and vw > 0 then cx, cy, cw, ch = vx, vy, vw, vh end
          if type(info) == "table" and info.renderer ~= nil then
            cx, cy, cw, ch = info.viewX or 0, info.viewY or 0, info.viewWidth or info.ww, info.viewHeight or info.wh
          end
        else
          fx, fy, sx, sy, cx, cy, cw, ch = frameRect(info)
        end
        if not fx or not (sx and sx > 0 and sy and sy > 0) then return end
        local G = love.graphics
        G.push("all")
        if cw and cw > 0 and ch and ch > 0 then
          if G.intersectScissor then G.intersectScissor(cx, cy, cw, ch)
          elseif G.setScissor then G.setScissor(cx, cy, cw, ch) end
        end
        G.setColor(1, 1, 1, 1)
        G.draw(img, fx - WIDE_OX * sx, fy - WIDE_OY * sy, 0, sx, sy)
        G.pop()
      end)
    end
    local okBT, BattleTransition = pcall(require, "src.core.game3.battle_transition")
    if okBT and type(BattleTransition) == "table" and type(BattleTransition.start) == "function" then
      local originalStart = BattleTransition.start
      local names
      BattleTransition.start = function(id, opts, doneCb)
        if not (type(opts) == "table" and opts.headless) then
          if not names and type(BattleTransition.ids) == "function" then
            local ok, ids = pcall(BattleTransition.ids)
            names = {}
            if ok and type(ids) == "table" and type(ids.ID) == "table" then
              for name, value in pairs(ids.ID) do
                -- Ruby/Sapphire alias several ids; keep the first name seen
                if names[value] == nil then names[value] = name end
              end
            end
          end
          local name = names and names[id]
          Transition.begin(name and Transition.GEN3[name] or nil)
        end
        return originalStart(id, opts, doneCb)
      end
    end
    info("Sprite Styles ready on Gen 3")
  end

  -- The engine finishes its own picture wrapping after mod entry chunks run,
  -- so install on game.ready (or the first frame, if that already passed).
  mod.events:on("game.ready", install)
  mod.hooks:wrap("core.update", function(nextFn, game, dt)
    frameNo = frameNo + 1
    if not installed then install() end
    return nextFn(game, dt)
  end)
end

-- ------- Gen 1 / Gen 2 battle backgrounds
--
-- Red/Blue/Yellow and Gold/Silver/Crystal have no background layer: the
-- battle is drawn on white paper.  The scene is painted into the battlefield
-- right before the Pokemon pictures, around the HP boxes (left alone when the
-- HUD is shown) and above the text box (the whole screen when Kanto Gear or
-- another mod hides them).  The area comes from the map: E4 rooms, gyms,
-- towers, forests, caves, buildings, routes, towns, and surfing.
if generation == 1 or generation == 2 then
  local bgmap = loadData("data/backgrounds.lua")
  local WIDE_OX, WIDE_OY = 64, 12
  local ENEMY_HUD = { 0, 0, 96, 32 }
  local PLAYER_HUD = { 72, 56, 88, 40 }
  local GEN1_ROOMS = { LORELEIS_ROOM = "lorelei", BRUNOS_ROOM = "bruno", AGATHAS_ROOM = "agatha",
                       LANCES_ROOM = "lance", CHAMPIONS_ROOM = "champion" }
  local GEN2_ROOMS = { WILLS_ROOM = "lorelei", KOGAS_ROOM = "bruno", BRUNOS_ROOM = "agatha",
                       KARENS_ROOM = "lance", LANCES_ROOM = "champion" }
  local INDOOR_GEN1 = { OVERWORLD = false, FOREST = false, CAVERN = false, PLATEAU = false }
  local okFM, FieldMoves = pcall(require, "src.world.gen2.FieldMoves")
  local okPal, PaletteFX = pcall(require, "src.render.PaletteFX")

  local function overworldOf(game)
    if type(game) ~= "table" then return nil end
    if generation == 2 then return game.world end
    local stack = game.stack
    if stack and stack.states then
      for i = #stack.states, 1, -1 do
        local s = stack.states[i]
        if type(s) == "table" and s.isOverworld then return s end
      end
    end
    return game.overworld
  end

  -- The battle terrain key (FireRed/LeafGreen names) for this battle's area.
  local function classify(battle)
    local ow = overworldOf(battle.game)
    local map = ow and ow.map
    local id = map and tostring(map.id or "") or ""
    local def = map and map.def or {}
    local surfing
    if generation == 2 then
      surfing = okFM and type(FieldMoves.isSurfing) == "function" and ow.playerState ~= nil
        and FieldMoves.isSurfing(ow.playerState)
    else
      surfing = ow and ow.player and ow.player.surfing
    end
    local rooms = generation == 2 and GEN2_ROOMS or GEN1_ROOMS
    if rooms[id] then return rooms[id] end
    if surfing then return "water" end
    if id:find("GYM", 1, true) then return "gym" end
    local tileset = tostring(def.tileset or "")
    if generation == 1 then
      if tileset == "CEMETERY" then return "indoor_2" end
      if tileset == "FOREST" or id:find("SAFARI_ZONE", 1, true) then return "long_grass" end
      if tileset == "CAVERN" then return "cave" end
      if tileset == "PLATEAU" then return "plain" end
      if tileset ~= "OVERWORLD" and INDOOR_GEN1[tileset] ~= false then return "building" end
      if id:find("ROUTE", 1, true) then return "grass" end
      return "plain"
    end
    local env = tostring(def.environment or "")
    if id:find("TOWER", 1, true) then return "indoor_2" end
    if tileset == "TILESET_FOREST" or id:find("FOREST", 1, true) or id:find("NATIONAL_PARK", 1, true) then
      return "long_grass"
    end
    if env == "CAVE" or env == "DUNGEON" then return "cave" end
    if env == "INDOOR" or env == "GATE" then return "building" end
    if env == "WATER" then return "water" end
    if env == "ROUTE" then return "grass" end
    return "plain"
  end

  local keys = setmetatable({}, { __mode = "k" })     -- battle -> terrain key
  local paintQuads = {}                                 -- all GB scenes are 160x144
  local images = {}
  local pendingWide, pendingFrame, frameNo = nil, nil, 0
  local gen2Frame                                     -- Crystal: where the battle frame was drawn

  local function image(rel)
    local hit = images[rel]
    if hit == nil then
      local ok, img = pcall(function() return mod.assets:image(rel) end)
      hit = ok and img or false
      if hit then hit:setFilter("nearest", "nearest") end
      images[rel] = hit
    end
    return hit or nil
  end

  -- (frame image, wide image) for this battle, or nil
  local function scene(battle)
    local pack = bgPack()
    local packMap = bgmap and type(bgmap[pack]) == "table" and bgmap[pack]
    if not packMap then return nil end
    local key = keys[battle]
    if key == nil then
      local ok, k = pcall(classify, battle)
      key = ok and k or "plain"
      keys[battle] = key
    end
    local name = (packMap.frlg or packMap.rse)[key]
    if not name then return nil end
    return packImage(pack, name, "gb"), packImage(pack, name, "gbwide")
  end

  -- Paint `img` into the battlefield around the given (already drawn) boxes.
  local function paint(battle, img, skipPlayerHud, bottomOverride)
    local G = love.graphics
    local bottom = bottomOverride
      or (type(battle.bottomUIVisible) == "function" and battle:bottomUIVisible() == false) and 144 or 96
    local hud = not (type(battle.statusHUDVisible) == "function" and battle:statusHUDVisible() == false)
    local rects
    if hud and skipPlayerHud ~= "all" then
      rects = { { 96, 0, 64, 32 }, { 0, 32, 160, 24 }, { 0, 56, 72, bottom - 56 } }
      if skipPlayerHud then rects[#rects + 1] = { 72, 56, 88, bottom - 56 } end
      if bottom > 96 then rects[#rects + 1] = { 0, 96, 160, bottom - 96 } end
    else
      rects = { { 0, 0, 160, bottom } }
    end
    G.push("all")
    -- Red/Blue/Yellow's colour pipeline draws the pics under a scissor that
    -- stops at the text box (row 96).  With the bottom UI hidden by another
    -- mod, the scene has to reach row 144, so lift that clip for the scene
    -- alone; push/pop("all") puts the game's scissor back for its pics.
    if bottom > 96 then G.setScissor() end
    G.setColor(1, 1, 1, 1)
    local iw, ih = img:getDimensions()
    for _, r in ipairs(rects) do
      if r[3] > 0 and r[4] > 0 then
        -- a quad per region: follows the current transform, unlike a scissor
        local qk = r[1] .. ":" .. r[2] .. ":" .. r[3] .. ":" .. r[4]
        local q = paintQuads[qk]
        if not q then q = G.newQuad(r[1], r[2], r[3], r[4], iw, ih); paintQuads[qk] = q end
        G.draw(img, q, r[1], r[2])
        if okPal and type(PaletteFX.markTrueColor) == "function" then
          pcall(PaletteFX.markTrueColor, r[1], r[2], r[3], r[4])
        end
      end
    end
    G.pop()
  end

  local function wide(battle)
    if type(battle.wideLayout) == "function" and battle:wideLayout() then return false end
    return true
  end

  -- SEE-THROUGH HUD.  Neither game has a HUD box: the HUD is text and tiles
  -- printed on the screen's white paper (Gen 2 also lays a paper strip under
  -- every line it prints).  The scene is painted over the whole field and the
  -- HUD is then drawn straight on top of it with its paper left out, by the
  -- game's own palette shaders swapped for keyed copies while the HUD draws.
  -- No off-screen canvas: 3.4.8 rendered the HUD into one, and on Yue's
  -- Android handheld that lost the HUD, the pics and the text box on
  -- alternate frames.  Paper between the top and bottom rules of the HP /
  -- EXP bars is kept, so the bars stay solid.

  -- Gen 2: GbcPalette's tile shader, with colour 0 (the paper) left out.
  -- `sandwich` (a bar tile): colour 0 that has ink within 3 px above AND
  -- below inside its own 8 px tile row is the bar's channel, and stays.
  local GEN2_KEY = [[
    extern vec3 pal0;
    extern vec3 pal1;
    extern vec3 pal2;
    extern vec3 pal3;
    extern float sandwich;
    extern float sheetH;
    float shadeOf(vec4 p) { return floor((1.0 - p.r) * 3.0 + 0.5); }
    vec4 effect(vec4 tint, Image tex, vec2 uv, vec2 screen) {
      vec4 px = Texel(tex, uv);
      float shade = shadeOf(px);
      if (shade < 0.5) {
        bool keep = false;
        if (sandwich > 0.5) {
          float y = uv.y * sheetH;
          float top = floor(y / 8.0) * 8.0;
          bool up = false;
          bool down = false;
          for (int k = 1; k <= 3; k++) {
            float d = float(k);
            if (y - d >= top) {
              vec4 a = Texel(tex, vec2(uv.x, (y - d) / sheetH));
              if (a.a > 0.5 && shadeOf(a) > 0.5) up = true;
            }
            if (y + d < top + 8.0) {
              vec4 b = Texel(tex, vec2(uv.x, (y + d) / sheetH));
              if (b.a > 0.5 && shadeOf(b) > 0.5) down = true;
            }
          }
          keep = up && down;
        }
        if (!keep) return vec4(0.0);
      }
      vec3 rgb = pal0;
      if (shade > 2.5) { rgb = pal3; } else if (shade > 1.5) { rgb = pal2; } else if (shade > 0.5) { rgb = pal1; }
      return vec4(rgb, px.a) * tint;
    }
  ]]

  -- Gen 1: PaletteFX's zone shader, with the paper (red > 0.83, its own c0
  -- bucket) left out except inside the HP bars.
  local GEN1_KEY = [[
    extern vec3 c0; extern vec3 c1; extern vec3 c2; extern vec3 c3;
    extern vec2 texSize;
    extern vec4 bars[2];
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      vec4 p = Texel(tex, tc);
      if (p.r > 0.83) {
        bool keep = false;
        vec2 px = tc * texSize;
        for (int i = 0; i < 2; i++) {
          vec4 r = bars[i];
          if (px.x >= r.x && px.x < r.x + r.z && px.y >= r.y && px.y < r.y + r.w) {
            bool up = false;
            bool down = false;
            for (int k = 1; k <= 3; k++) {
              float d = float(k);
              if (px.y - d >= r.y && Texel(tex, vec2(px.x, px.y - d) / texSize).r <= 0.83) up = true;
              if (px.y + d < r.y + r.w && Texel(tex, vec2(px.x, px.y + d) / texSize).r <= 0.83) down = true;
            }
            if (up && down) keep = true;
          }
        }
        if (!keep) return vec4(0.0);
      }
      vec3 mapped = p.r > 0.83 ? c0 : (p.r > 0.5 ? c1 : (p.r > 0.17 ? c2 : c3));
      return vec4(mapped, p.a);
    }
  ]]
  -- Gen 1 HP bar rows, 160x144 pixels: ":[" to the cap (enemy, player)
  local GEN1_BARS = { { 24, 16, 64, 8 }, { 88, 72, 64, 8 } }
  -- Gen 2 bar tiles (tile coordinates): enemy HP cells + cap, player HP, EXP
  local function gen2BarTile(tx, ty)
    return (ty == 2 and tx >= 4 and tx <= 10) or (ty == 9 and tx >= 12 and tx <= 18)
      or (ty == 11 and tx >= 10 and tx <= 17)
  end

  -- Set when the keyed draw failed on this device: the HUD then draws the
  -- classic way for the rest of the session (logged once).
  local keyBroken = false
  local function keyFailed(err)
    if keyBroken then return end
    keyBroken = true
    if mod.log and type(mod.log.warn) == "function" then
      pcall(mod.log.warn, mod.log, "Sprite Styles: SEE-THROUGH HUD is off for this session, it failed here: %s", tostring(err))
    end
  end

  local function seeThrough()
    return not keyBroken and option("seehud", true) ~= false
  end

  local shaders = {}
  local function keyShader(which)
    local hit = shaders[which]
    if hit == nil then
      local ok, sh = pcall(love.graphics.newShader, which == 1 and GEN1_KEY or GEN2_KEY)
      hit = ok and sh or false
      if not ok then keyFailed(sh) end
      shaders[which] = hit
    end
    return hit or nil
  end
  local function getKeyShader() return keyShader(generation == 1 and 1 or 2) end

  -- Gen 1 (colour pipeline): the HUDs are in the gray BG canvas that the zone
  -- pass coloured onto the screen.  After the scene is painted over the
  -- whole field, the same zone pass runs again over it, through the keyed
  -- copy of its shader, so only the HUD's ink lands on the scene.  true when
  -- it drew.
  local okFX, PaletteFX = pcall(require, "src.render.PaletteFX")
  local function keyedGen1Hud(battle, sx, sy)
    local src = battle.bgCanvas
    local sh = getKeyShader()
    if not (sh and src and okFX and type(PaletteFX) == "table" and type(PaletteFX.shader) == "function"
            and type(battle.drawZonePass) == "function") then
      return false
    end
    local G = love.graphics
    local stock = PaletteFX.shader
    G.push("all")
    local ok, err = pcall(function()
      sh:send("texSize", { src:getDimensions() })
      sh:send("bars", (unpack or table.unpack)(GEN1_BARS))
      PaletteFX.shader = function() return sh end
      -- the shaking arm of the zone pass fills each zone first: offset it ourselves
      if (sx or 0) ~= 0 or (sy or 0) ~= 0 then G.translate(sx or 0, sy or 0) end
      battle:drawZonePass(src, 0, 0)
    end)
    PaletteFX.shader = stock
    G.pop()
    if not ok then keyFailed(err); return false end
    return true
  end

  -- Gen 2: run a HUD draw function straight onto the scene, with the paper
  -- left out: GbcPalette's tile shader swapped for the keyed copy, and the
  -- paper strips Chrome lays under printed text skipped.  false when it
  -- cannot (the caller then draws the HUD the classic way).
  local okGP, GbcPalette = pcall(require, "src.render.GbcPalette")
  local okBH, BattleHud = pcall(require, "src.ui.gen2.BattleHud")
  local sandwichNext = false
  local function keyedHud(fn, ...)
    if keyBroken then return false end
    local sh = getKeyShader()
    if not (sh and okGP and type(GbcPalette) == "table" and type(GbcPalette.useRaw) == "function"
            and okBH and type(BattleHud) == "table" and type(BattleHud.drawTile) == "function") then
      return false
    end
    local G = love.graphics
    local stockRaw, stockRect, stockTile = GbcPalette.useRaw, G.rectangle, BattleHud.drawTile
    local function channel(colors, i)
      local c = type(colors) == "table" and colors[i] or nil
      if type(c) ~= "table" then return 1, 1, 1 end
      return (c[1] or 255) / 255, (c[2] or 255) / 255, (c[3] or 255) / 255
    end
    GbcPalette.useRaw = function(colors)
      sh:send("pal0", { channel(colors, 1) })
      sh:send("pal1", { channel(colors, 2) })
      sh:send("pal2", { channel(colors, 3) })
      sh:send("pal3", { channel(colors, 4) })
      sh:send("sandwich", sandwichNext and 1 or 0)
      G.setShader(sh)
      return true
    end
    BattleHud.drawTile = function(this, key, firstTile, tile, tx, ty, colors, mirror)
      local image = type(this.image) == "function" and this:image(key) or nil
      sandwichNext = gen2BarTile(tx, ty) and image ~= nil
      if sandwichNext then sh:send("sheetH", image:getHeight()) end
      local ok, a, b = pcall(stockTile, this, key, firstTile, tile, tx, ty, colors, mirror)
      sandwichNext = false
      if not ok then error(a, 0) end
      return a, b
    end
    -- the paper strip under each printed line (Chrome's drawThrough)
    G.rectangle = function(mode, ...)
      if mode == "fill" then
        local r, g, b, a = G.getColor()
        if a >= 0.99 and r > 0.94 and g > 0.94 and b > 0.94 then return end
      end
      return stockRect(mode, ...)
    end
    local ok, err = pcall(fn, ...)
    GbcPalette.useRaw, G.rectangle, BattleHud.drawTile = stockRaw, stockRect, stockTile
    sandwichNext = false
    if not ok then error(err, 0) end   -- the game's own HUD code failed: not ours to hide
    return true
  end
  if generation == 1 then
    local okB, BattleState = pcall(require, "src.battle.BattleState")
    if okB and type(BattleState) == "table" and type(BattleState.drawPicsLayer) == "function" then
      local original = BattleState.drawPicsLayer
      BattleState.drawPicsLayer = function(self, slide, sx, sy, onlySide, skipMenuClip)
        Transition.battleVisible()
        -- the classic screen only: not the wide layout's per-side passes, and
        -- not the wavy pass that bakes the pics into the gray BG canvas
        if onlySide == nil and not self.grayPics and not self.fieldCleared and wide(self) then
          local frameImg, wideImg = scene(self)
          if frameImg then
            -- SEE-THROUGH HUD: the scene goes under the HUD blocks too.  The
            -- colour pipeline has already put the HUDs on screen, so they are
            -- redrawn over the scene with the paper keyed out; the flat
            -- fallback draws its HUDs after the pics, on top by itself.
            local colour = type(self.colorMode) == "function" and self:colorMode()
            local keyed = seeThrough() and getKeyShader()
              and (not colour or (self.bgCanvas and type(self.drawZonePass) == "function"))
            -- the move-select boxes are BG tiles that replace the field's
            -- rows from 64 (56 for Mimic) down, like the game's own pic clip
            local clipY = keyed and not skipMenuClip
              and not (type(self.bottomUIVisible) == "function" and self:bottomUIVisible() == false)
              and (self.phase == "mimicSelect" and 56 or self.phase == "moveSelect" and 64) or nil
            paint(self, frameImg, keyed and "all" or false, clipY)
            if keyed and colour and not keyedGen1Hud(self, sx, sy, clipY) then
              -- the HUD copy failed: put the scene back the classic way (around the HUD boxes),
              -- after drawing the game's own HUD blocks over the full-field paint
              local src = self.bgCanvas
              local G = love.graphics
              G.push("all")
              pcall(self.drawZonePass, self, src, sx or 0, sy or 0)
              G.pop()
              paint(self, frameImg, false, clipY)
            end
            if wideImg and option("widebars", true) ~= false then pendingWide, pendingFrame = wideImg, frameNo end
          end
        end
        return original(self, slide, sx, sy, onlySide, skipMenuClip)
      end
    end
  else
    local okB, BattleState = pcall(require, "src.ui.gen2.BattleState")
    if okB and type(BattleState) == "table" and type(BattleState.drawPics) == "function" then
      local original = BattleState.drawPics
      -- SEE-THROUGH HUD: drawHud paints the scene over the whole field
      -- BEFORE the enemy HUD (which the game draws ahead of the pics) and
      -- then both HUDs go through the paper key.
      local keyedFor = setmetatable({}, { __mode = "k" })
      if type(BattleState.drawHud) == "function" and type(BattleState.drawEnemyHud) == "function"
         and type(BattleState.drawPlayerHud) == "function" then
        local drawHud, drawEnemyHud, drawPlayerHud = BattleState.drawHud, BattleState.drawEnemyHud, BattleState.drawPlayerHud
        BattleState.drawHud = function(self, ...)
          if seeThrough() and not self.captureScreen and not self.liftedPass and wide(self) and getKeyShader() then
            local frameImg = scene(self)
            if frameImg then
              paint(self, frameImg, "all")
              keyedFor[self] = true
              local ok, err = pcall(drawHud, self, ...)
              keyedFor[self] = nil
              if not ok then error(err, 0) end
              return
            end
          end
          return drawHud(self, ...)
        end
        local function keyedSide(originalFn)
          return function(self, ...)
            if keyedFor[self] and not self.captureScreen
               and not (type(self.statusHUDVisible) == "function" and self:statusHUDVisible() == false)
               and keyedHud(originalFn, self, ...) then
              return
            end
            return originalFn(self, ...)
          end
        end
        BattleState.drawEnemyHud = keyedSide(drawEnemyHud)
        BattleState.drawPlayerHud = keyedSide(drawPlayerHud)
      end
      BattleState.drawPics = function(self, ...)
        Transition.battleVisible()
        if not self.captureScreen and not self.liftedPass and wide(self) then
          local frameImg, wideImg = scene(self)
          if frameImg then
            -- the player HUD is drawn after the pics here, so it covers the scene itself;
            -- with SEE-THROUGH HUD drawHud already painted the whole field
            if not keyedFor[self] then paint(self, frameImg, true) end
            if wideImg and option("widebars", true) ~= false then
              -- Crystal raises render.letterbox AFTER its battle panel, so the
              -- bars must go around the frame, not under it: remember where
              -- the 160x144 frame landed in screen space.  Not from the
              -- animation's off-screen bake, which draws at the origin.
              local G = love.graphics
              local baking = self.animView and self.animView.canvas ~= nil
                and G.getCanvas() == self.animView.canvas
              if not baking and G.transformPoint then
                local x1, y1 = G.transformPoint(0, 0)
                local x2, y2 = G.transformPoint(160, 144)
                gen2Frame = { x = x1, y = y1, sx = (x2 - x1) / 160, sy = (y2 - y1) / 144, canvas = G.getCanvas() }
              end
              pendingWide, pendingFrame = wideImg, frameNo
            end
          end
        end
        return original(self, ...)
      end
    end
  end

  mod.hooks:wrap("core.update", function(nextFn, game, dt)
    frameNo = frameNo + 1
    return nextFn(game, dt)
  end)

  -- Who the battle is against, captured just before the game starts its wipe.
  local LEGENDARY = { ARTICUNO = true, ZAPDOS = true, MOLTRES = true, MEWTWO = true, MEW = true,
                      RAIKOU = true, ENTEI = true, SUICUNE = true, LUGIA = true, HOOH = true, CELEBI = true }
  local LEADERS = { BROCK = true, MISTY = true, LTSURGE = true, ERIKA = true, KOGA = true, SABRINA = true,
                    BLAINE = true, FALKNER = true, BUGSY = true, WHITNEY = true, MORTY = true, CHUCK = true,
                    JASMINE = true, PRYCE = true, CLAIR = true, JANINE = true }
  local BOSSES = { RIVAL1 = true, RIVAL2 = true, RIVAL3 = true, GIOVANNI = true, EXECUTIVEM = true,
                   EXECUTIVEF = true, SILVER = true }
  local pendingBattle

  local function upperKey(v) return (tostring(v or ""):upper():gsub("[^A-Z0-9]", "")) end

  local function special(game)
    local battle = pendingBattle
    pendingBattle = nil
    local ow = overworldOf(game)
    local id = ow and ow.map and tostring(ow.map.id or "") or ""
    local rooms = generation == 2 and GEN2_ROOMS or GEN1_ROOMS
    if rooms[id] then return "league" end
    if type(battle) ~= "table" then return nil end
    local wild, species, class
    if generation == 1 then
      wild = battle.kind == "wild"
      species = battle.enemy and battle.enemy.mon and battle.enemy.mon.species
      class = upperKey(battle.oppClass):gsub("^OPP", "")
    else
      wild = battle.wild == true
      species = battle.enemy and battle.enemy.species
      local t = battle.trainer
      class = upperKey(type(t) == "table" and (t.classId or t.class) or "")
    end
    if wild then return LEGENDARY[upperKey(species)] and "legendary" or nil end
    if class == "RED" then return "league" end
    if class == "BLUE" and generation == 2 then return "leader" end -- Viridian's leader in Gold/Silver/Crystal
    if LEADERS[class] or (class == "GIOVANNI" and id:find("GYM", 1, true)) then return "leader" end
    if BOSSES[class] then return "boss" end
    return nil
  end

  if generation == 1 then
    local okOW, OverworldState = pcall(require, "src.world.OverworldController")
    if okOW and type(OverworldState) == "table" and type(OverworldState.pushBattle) == "function" then
      local original = OverworldState.pushBattle
      OverworldState.pushBattle = function(self, battle, ...)
        pendingBattle = battle
        return original(self, battle, ...)
      end
    end
  else
    local okW, World = pcall(require, "src.world.gen2.World")
    if okW and type(World) == "table" and type(World.pushBattleTransition) == "function" then
      local original = World.pushBattleTransition
      World.pushBattleTransition = function(self, battle, ...)
        pendingBattle = battle
        return original(self, battle, ...)
      end
    end
  end

  -- the game picks its battle wipe right as the transition starts
  mod.hooks:wrap("transition.style", function(nextFn, ctx)
    local ok, kind = pcall(special, type(ctx) == "table" and ctx.game or nil)
    Transition.begin(Transition.forClassic(ctx, ok and kind or nil))
    return nextFn(ctx)
  end)

  -- 16:9: the wide scene under the 160x144 frame, placed from the renderer's
  -- own frame metrics (same approach as Gen 3).
  local okR, Renderer = pcall(require, "src.render.Renderer")
  mod.hooks:wrap("render.letterbox", function(nextFn, info)
    nextFn(info)
    local img = pendingFrame == frameNo and pendingWide or nil
    pendingWide = nil
    if generation == 2 then
      -- The battle panel is already on screen: paint the wide scene's bars
      -- only (top, bottom, left, right of the frame), lined up with it.
      local f = gen2Frame
      gen2Frame = nil
      if not (img and f and f.sx > 0 and f.sy > 0) then return end
      local G = love.graphics
      local iw, ih = img:getDimensions()
      local fx2, fy2 = WIDE_OX + 160, WIDE_OY + 144
      G.push("all")
      G.origin()
      if G.getCanvas() ~= f.canvas then G.pop(); return end
      G.setColor(1, 1, 1, 1)
      local bars = { { 0, 0, iw, WIDE_OY }, { 0, fy2, iw, ih - fy2 },
                     { 0, WIDE_OY, WIDE_OX, 144 }, { fx2, WIDE_OY, iw - fx2, 144 } }
      for i, b in ipairs(bars) do
        if b[3] > 0 and b[4] > 0 then
          local key = "wide" .. i .. ":" .. iw .. "x" .. ih
          local q = paintQuads[key]
          if not q then q = G.newQuad(b[1], b[2], b[3], b[4], iw, ih); paintQuads[key] = q end
          G.draw(img, q, f.x + (b[1] - WIDE_OX) * f.sx, f.y + (b[2] - WIDE_OY) * f.sy, 0, f.sx, f.sy)
        end
      end
      G.pop()
      return
    end
    if not img or not (okR and type(Renderer) == "table" and type(Renderer.frameRects) == "function") then return end
    local ok, R = pcall(Renderer.frameRects, Renderer)
    if not ok or type(R) ~= "table" then return end
    local uiw, uih = 160, 144
    if type(Renderer.uiSize) == "function" then uiw, uih = Renderer:uiSize() end
    if uiw ~= 160 or uih ~= 144 or not (R.uox and R.Ux and R.Ux > 0) then return end
    local G = love.graphics
    G.push("all")
    if R.vuw and R.vuw > 0 then
      if G.intersectScissor then G.intersectScissor(R.vux, R.vuy, R.vuw, R.vuh)
      else G.setScissor(R.vux, R.vuy, R.vuw, R.vuh) end
    end
    G.setColor(1, 1, 1, 1)
    G.draw(img, R.uox - WIDE_OX * R.Ux, R.uoy - WIDE_OY * R.Uy, 0, R.Ux, R.Uy)
    G.pop()
  end)
end
