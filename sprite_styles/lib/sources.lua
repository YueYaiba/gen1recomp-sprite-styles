-- Sprite Styles: where each style's Pokemon sprites come from.
--
-- Nothing here ships Pokemon art.  Every style reads the sprites that
-- Gen1Recomp extracted from the player's own games:
--   gen1  Red/Blue, gen1y Yellow, imported in the launcher (static pics,
--         Super Game Boy colours).
--   gen2  Crystal (else Gold / Silver), imported in the launcher; the
--         animations are Crystal's own frontpic scripts.
--   gen3  Emerald (else Ruby / Sapphire), imported in the launcher; the
--         animations are run by the engine's own Emerald animation code.
--   gen5  the launcher's "Pokemon Black / White" importer (asset pack
--         gen5_bw / battle_sprites).
--   gen4  this mod's own optional import of the player's Platinum dump
--         (lib/platinum.lua); the animations are Platinum's own scripts.
--   an add-on mod may also export a sprite pack (fallback for its style).
--
-- get(style, dex, side, shiny) returns a "rec":
--   key        unique id (canvas cache key)
--   image      love Image holding every frame
--   cellW/H    size of one frame cell; cell i sits at cellXY(i)
--   box        {x, y, w, h}: union of visible pixels inside a cell
--   steps      { {frame = i, ms = d, tf = nil | transform}, ... }
--   total      sum of step ms
--   paused     rest on the first frame between loops (entry animations)
-- or nil when that style has no sprite for it (the game's art stays).

return function(mod, helpers)
  local option, info = helpers.option, helpers.info
  local graphics = love and love.graphics
  local S = {}

  local TICK_GB = 1000 / 59.73   -- Game Boy / GBA frame
  local TICK_DS = 1000 / 60      -- gen5_bw pack ticks

  local warned = {}
  local function warnOnce(key, fmt, ...)
    if warned[key] then return end
    warned[key] = true
    mod.log:warn(fmt, ...)
  end

  -- ------- engine access

  local okGV, GameVersion = pcall(require, "src.core.GameVersion")
  local okOS, OnlineSprites = pcall(require, "src.online.OnlineSprites")
  local okCF, CacheFs = pcall(require, "src.import.CacheFs")

  local function activeVersion()
    if not okGV then return nil end
    local ok, v = pcall(GameVersion.get)
    return ok and v or nil
  end

  -- bytes of a ROM-derived cache file of another game version, or nil
  local function readBytes(version, path)
    if okOS and type(OnlineSprites.readBytes) == "function" then
      local ok, bytes = pcall(OnlineSprites.readBytes, version, path)
      if ok and type(bytes) == "string" and bytes ~= "" then return bytes end
    end
    if okCF and okGV and type(CacheFs.readAt) == "function" then
      local ok, bytes = pcall(function()
        return CacheFs.readAt((GameVersion.cachePrefix(version) or "") .. path)
      end)
      if ok and type(bytes) == "string" and bytes ~= "" then return bytes end
    end
    return nil
  end
  S.readBytes = readBytes

  local function loadTable(version, path)
    local bytes = readBytes(version, path)
    if not bytes then return nil end
    local chunk = load(bytes, "@" .. version .. "/" .. path, "t", {})
    if not chunk then return nil end
    local ok, value = pcall(chunk)
    if ok and type(value) == "table" then return value end
    return nil
  end

  -- PNG bytes -> ImageData
  local function decodePng(bytes, name)
    local ok, data = pcall(function()
      return love.image.newImageData(love.data.newByteData(bytes))
    end)
    if ok and data then return data end
    -- fallback: let the engine decode it, then read the pixels back
    if okOS and type(OnlineSprites.makeImage) == "function" and graphics then
      local okI, image = pcall(OnlineSprites.makeImage, bytes, name or "sprite.png", nil)
      if okI and image then
        local okC, out = pcall(function()
          local w, h = image:getDimensions()
          local canvas = graphics.newCanvas(w, h)
          graphics.push("all")
          graphics.setCanvas(canvas)
          graphics.origin()
          graphics.setScissor()
          graphics.setShader()
          graphics.setBlendMode("replace")
          graphics.clear(0, 0, 0, 0)
          graphics.setColor(1, 1, 1, 1)
          graphics.draw(image, 0, 0)
          graphics.pop()
          local d = canvas:newImageData()
          canvas:release()
          return d
        end)
        if okC and out then return out end
      end
    end
    return nil
  end

  local function toImage(data)
    local image = graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    return image
  end

  -- union of non-transparent pixels over cells of a vertical/grid sheet
  local function unionBox(data, cellW, cellH, cells, cols)
    cols = cols or 1
    local x0, y0, x1, y1 = math.huge, math.huge, -1, -1
    for i = 1, cells do
      local cx = ((i - 1) % cols) * cellW
      local cy = math.floor((i - 1) / cols) * cellH
      for y = 0, cellH - 1 do
        for x = 0, cellW - 1 do
          local _, _, _, a = data:getPixel(cx + x, cy + y)
          if a > 0 then
            if x < x0 then x0 = x end
            if x > x1 then x1 = x end
            if y < y0 then y0 = y end
            if y > y1 then y1 = y end
          end
        end
      end
    end
    if x1 < 0 then return nil end
    return { x0, y0, x1 - x0 + 1, y1 - y0 + 1 }
  end

  local function finish(rec)
    local total = 0
    for _, s in ipairs(rec.steps) do total = total + s.ms end
    rec.total = total
    rec.cols = rec.cols or 1
    return rec
  end

  -- steps from a per-tick list of states; same(a, b) merges ticks
  local function compress(ticks, tickMs, same)
    local steps = {}
    for _, st in ipairs(ticks) do
      local last = steps[#steps]
      if last and same(last.state, st) then
        last.ms = last.ms + tickMs
      else
        steps[#steps + 1] = { state = st, ms = tickMs }
      end
    end
    return steps
  end

  -- ------- Gen 2: Crystal
  --
  -- Read through mod.datasets (the engine's read-only view of another
  -- imported game): the species records carry each pic's path and Crystal's
  -- animation script, the palettes registry the species colours.

  local GEN2_VERSIONS = { "crystal", "gold", "silver" }
  local gen2 -- false = none imported
  local function gen2Catalog()
    if gen2 ~= nil then return gen2 or nil end
    gen2 = false
    if not (mod.datasets and type(mod.datasets.open) == "function") then
      warnOnce("gen2", "Sprite Styles: this Gen1Recomp build cannot read other imported games; GEN 2 is unavailable.")
      return nil
    end
    for _, version in ipairs(GEN2_VERSIONS) do
      local okO, view = pcall(mod.datasets.open, mod.datasets, version)
      if okO and type(view) == "table" and view.content and view.content.pokemon then
        local byDex = {}
        local okE = pcall(function()
          for id, def in view.content.pokemon:each() do
            if type(def) == "table" and tonumber(def.dex) and not byDex[tonumber(def.dex)] then
              byDex[tonumber(def.dex)] = id
            end
          end
        end)
        if okE and next(byDex) then
          local okP, pals = pcall(function() return view.content.palettes:get("pokemon") end)
          gen2 = { version = version, view = view, byDex = byDex,
                   palettes = okP and type(pals) == "table" and pals or {} }
          info("Sprite Styles: Gen 2 sprites from your %s import", version)
          break
        end
      end
    end
    if not gen2 then
      warnOnce("gen2", "Sprite Styles: GEN 2 needs Pokemon Crystal (or Gold/Silver) imported in the launcher; the game's own sprites stay on.")
    end
    return gen2 or nil
  end

  -- a pic of an imported Gen 2 game, as ImageData
  local function gen2Pixels(cat, rel)
    local okP, full = pcall(cat.view.assets.path, cat.view.assets, rel)
    if okP and type(full) == "string" then
      local ok, data = pcall(love.image.newImageData, full)
      if ok and data then return data end
    end
    local bytes = readBytes(cat.version, rel)
    return bytes and decodePng(bytes, rel) or nil
  end

  local function shade(r)
    if r > 0.75 then return 1 end
    if r > 0.5 then return 2 end
    if r > 0.25 then return 3 end
    return 4
  end

  local okMA2, CrystalAnim = pcall(require, "src.render.MonAnim")

  local function gen2Steps(anim)
    if not (okMA2 and type(CrystalAnim) == "table" and anim and anim.play) then return nil end
    local ok, ticks = pcall(function()
      local runner = assert(CrystalAnim.new(anim, "battle"))
      local out = {}
      for _ = 1, 4000 do
        runner:update()
        if runner:finished() then break end
        out[#out + 1] = runner:currentFrame()
      end
      return out
    end)
    if not ok or #ticks == 0 then return nil end
    local merged = compress(ticks, TICK_GB, function(a, b) return a == b end)
    local steps = {}
    for i, m in ipairs(merged) do steps[i] = { frame = m.state + 1, ms = m.ms } end
    return steps
  end

  local function gen2Rec(dex, side, shiny)
    local cat = gen2Catalog()
    local id = cat and cat.byDex[dex]
    if not id then return nil end
    local okG, def = pcall(cat.view.content.pokemon.get, cat.view.content.pokemon, id)
    if not (okG and type(def) == "table") then return nil end
    local anim = side == "front" and type(def.anim) == "table" and def.anim.sheet and def.anim or nil
    local path = side == "front" and ((anim and anim.sheet) or def.spriteFront) or def.spriteBack
    if type(path) ~= "string" then return nil end
    local data = gen2Pixels(cat, path)
    if not data then return nil end
    -- the pics are four greys; colour them with the species' palette
    local pal = cat.palettes[id]
    local pair = type(pal) == "table" and (pal[shiny and "shiny" or "normal"] or pal.normal)
    if type(pair) == "table" and #pair >= 2 then
      local ramp = { { 255, 255, 255 }, pair[1], pair[2], { 0, 0, 0 } }
      data:mapPixel(function(_, _, r, g, b, a)
        local c = ramp[shade(r)]
        return c[1] / 255, c[2] / 255, c[3] / 255, a
      end)
    end
    local w, h = data:getDimensions()
    local cell = anim and (anim.tiles or 7) * 8 or w
    local cells = math.max(1, math.floor(h / cell))
    local box = unionBox(data, cell, cell, cells)
    if not box then return nil end
    local steps = anim and option("animate", true) ~= false and gen2Steps(anim) or nil
    return finish({
      image = toImage(data), cellW = cell, cellH = cell, box = box,
      steps = steps or { { frame = 1, ms = 1000 } }, paused = true,
    })
  end

  -- ------- Gen 1: Red/Blue and Yellow (dataset views, like Gen 2)
  --
  -- The pics are four greys, coloured with the species' Super Game Boy
  -- palette (the record's `palette` override, else the game's own species
  -- palette table) the way Gen1Recomp colours them;
  -- without one they stay Game Boy grey.  Back pics are 32x32 and were drawn
  -- at 2x, so they are scaled up by whole steps.  No animation, no shiny.

  local GEN1 = {
    gen1 = { versions = { "red", "blue" }, label = "Red or Blue" },
    gen1y = { versions = { "yellow" }, label = "Yellow" },
  }
  local gen1Cats = {}
  local function gen1Catalog(style)
    local spec = GEN1[style]
    local hit = gen1Cats[style]
    if hit ~= nil then return hit or nil end
    gen1Cats[style] = false
    if not (spec and mod.datasets and type(mod.datasets.open) == "function") then return nil end
    for _, version in ipairs(spec.versions) do
      local okO, view = pcall(mod.datasets.open, mod.datasets, version)
      if okO and type(view) == "table" and view.content and view.content.pokemon then
        local byDex = {}
        local okE = pcall(function()
          for id, def in view.content.pokemon:each() do
            if type(def) == "table" and tonumber(def.dex) and not byDex[tonumber(def.dex)] then
              byDex[tonumber(def.dex)] = id
            end
          end
        end)
        if okE and next(byDex) then
          gen1Cats[style] = { version = version, view = view, byDex = byDex, ramps = {} }
          info("Sprite Styles: Gen 1 sprites from your %s import", version)
          break
        end
      end
    end
    if not gen1Cats[style] then
      warnOnce(style, "Sprite Styles: this GEN 1 style needs Pokemon %s imported in the launcher; the game's own sprites stay on.", spec.label)
    end
    return gen1Cats[style] or nil
  end

  -- the version's palette module (species -> SGB palette name), found next
  -- to its pokemon module in the engine's own cache inventory
  local okCC, CacheContract = pcall(require, "src.import.CacheContract")
  local function gen1PaletteTable(cat)
    if cat.paletteTable ~= nil then return cat.paletteTable or nil end
    cat.paletteTable = false
    if not (okCC and type(CacheContract.requiredFiles) == "function") then return nil end
    local okF, files = pcall(CacheContract.requiredFiles, cat.version, true)
    if not (okF and type(files) == "table") then return nil end
    for _, path in ipairs(files) do
      local dir = type(path) == "string" and path:match("^(.*/)pokemon%.lua$")
      if dir then
        local t = loadTable(cat.version, dir .. "palettes.lua")
        if t and type(t.pokemon) == "table" and type(t.palettes) == "table" then cat.paletteTable = t end
        break
      end
    end
    return cat.paletteTable or nil
  end

  local function gen1Ramp(cat, paletteId, speciesId)
    local tbl
    if type(paletteId) ~= "string" then
      tbl = gen1PaletteTable(cat)
      paletteId = tbl and tbl.pokemon[speciesId]
      if type(paletteId) ~= "string" then return nil end
    end
    local hit = cat.ramps[paletteId]
    if hit ~= nil then return hit or nil end
    cat.ramps[paletteId] = false
    local okP, value = pcall(cat.view.content.palettes.get, cat.view.content.palettes, paletteId)
    if not (okP and type(value) == "table") then
      tbl = tbl or gen1PaletteTable(cat)
      value = tbl and tbl.palettes[paletteId]
      okP = type(value) == "table"
    end
    local colors = okP and type(value) == "table" and (value.colors or value) or nil
    if type(colors) ~= "table" or #colors ~= 4 then return nil end
    local ramp = {}
    for i, c in ipairs(colors) do
      local r, g, b = c.r or c[1], c.g or c[2], c.b or c[3]
      if not (tonumber(r) and tonumber(g) and tonumber(b)) then return nil end
      ramp[i] = { r, g, b }
    end
    cat.ramps[paletteId] = ramp
    return ramp
  end

  local function gen1Rec(style, dex, side)
    local cat = gen1Catalog(style)
    local id = cat and cat.byDex[dex]
    if not id then return nil end
    local okG, def = pcall(cat.view.content.pokemon.get, cat.view.content.pokemon, id)
    if not (okG and type(def) == "table") then return nil end
    local path = side == "front" and def.spriteFront or def.spriteBack
    if type(path) ~= "string" then return nil end
    local data = gen2Pixels(cat, path)
    if not data then return nil end
    local ramp = gen1Ramp(cat, def.palette, id)
    if ramp then
      data:mapPixel(function(_, _, r, g, b, a)
        local c = ramp[shade(r)]
        return c[1] / 255, c[2] / 255, c[3] / 255, a
      end)
    end
    local w, h = data:getDimensions()
    local box = unionBox(data, w, h, 1)
    if not box then return nil end
    return finish({
      image = toImage(data), cellW = w, cellH = h, box = box,
      steps = { { frame = 1, ms = 1000 } }, paused = false,
      pixelScale = side == "back" and 2 or 1,
    })
  end

  -- ------- Gen 3: Emerald

  local GEN3_VERSIONS = { "emerald", "ruby", "sapphire" }
  -- the engine's own Gen 3 cache root (the importer's CACHE_ROOT), read for
  -- another imported version through OnlineSprites.readBytes
  local okEX, GbaExtract = pcall(require, "src.import.gba.extract_island1")
  local ROOT3 = okEX and type(GbaExtract) == "table" and type(GbaExtract.CACHE_ROOT) == "string"
    and (GbaExtract.CACHE_ROOT .. "/pokemon/") or nil
  local gen3
  local function gen3Catalog()
    if gen3 ~= nil then return gen3 or nil end
    gen3 = false
    if not ROOT3 then
      warnOnce("gen3", "Sprite Styles: this Gen1Recomp build has no Gen 3 cache layout; GEN 3 is unavailable.")
      return nil
    end
    for _, version in ipairs(GEN3_VERSIONS) do
      local nat = loadTable(version, ROOT3 .. "national.lua")
      if nat and type(nat.toSpecies) == "table" then
        gen3 = { version = version, toSpecies = nat.toSpecies }
        info("Sprite Styles: Gen 3 sprites from your %s import", version)
        break
      end
    end
    if not gen3 then
      warnOnce("gen3", "Sprite Styles: GEN 3 needs Pokemon Emerald (or Ruby/Sapphire) imported in the launcher; the game's own sprites stay on.")
    end
    return gen3 or nil
  end

  -- Emerald's front animations, run by the engine's own Emerald animation
  -- code through the Pokemon Box's animator (src/box/Animation.lua), which
  -- plays Emerald art in any game.  The sprite's state is sampled every
  -- frame until the animation ends.
  local okBA, BoxAnimation = pcall(require, "src.box.Animation")

  -- pokeemerald/src/pokemon_animation.c:984 (MonAnim.transform)
  local function transformOf(sprite)
    local t = { x2 = tonumber(sprite.x2) or 0, y2 = tonumber(sprite.y2) or 0,
      invisible = sprite.invisible and true or false }
    if sprite.affineMode == "off" or type(sprite.matrix) ~= "table" then
      t.sx, t.sy, t.rotation = sprite.hFlip and -1 or 1, 1, 0
    else
      local m = sprite.matrix
      local xs = (m.xScale ~= 0 and m.xScale) or 1
      local ys = (m.yScale ~= 0 and m.yScale) or 1
      t.sx, t.sy = 256 / xs, 256 / ys
      t.rotation = -(math.floor((m.rotation or 0) / 256) * 2 * math.pi / 256)
    end
    return t
  end

  local function sameTf(a, b)
    return a.frame == b.frame and a.x2 == b.x2 and a.y2 == b.y2 and a.sx == b.sx
      and a.sy == b.sy and a.rotation == b.rotation and a.invisible == b.invisible
  end

  local function simulate(dex, shiny, frames)
    if not (okBA and type(BoxAnimation) == "table" and type(BoxAnimation.new) == "function") then
      return nil
    end
    local entry = {
      version = activeVersion() or "red",
      generation = okGV and GameVersion.generation(activeVersion() or "red") or 1,
      mon = { species = 0, personality = 0, isEgg = false },
      display = { national = dex, shiny = shiny == true, egg = false },
    }
    local animation = BoxAnimation.new(entry)
    if not (animation and animation.sprite) then return nil end
    local sprite = animation.sprite
    local ticks = {}
    for _ = 1, 1200 do
      local before = sprite.frames
      BoxAnimation.update(animation, 1 / 60)
      if sprite.frames == before then break end  -- animation finished
      local t = transformOf(sprite)
      t.frame = math.max(1, math.min(frames, (tonumber(sprite.frame) or 0) + 1))
      ticks[#ticks + 1] = t
    end
    if BoxAnimation.release then pcall(BoxAnimation.release, animation) end
    return ticks
  end

  local function gen3Steps(dex, shiny, frames)
    local ok, ticks = pcall(simulate, dex, shiny, frames)
    if ok and ticks and #ticks > 1 then
      local merged = compress(ticks, TICK_GB, sameTf)
      local steps = {}
      for i, m in ipairs(merged) do
        local tf = m.state
        local plain = tf.x2 == 0 and tf.y2 == 0 and tf.sx == 1 and tf.sy == 1
          and tf.rotation == 0 and not tf.invisible
        steps[i] = { frame = tf.frame, ms = m.ms, tf = (not plain) and tf or nil }
      end
      return steps
    elseif not ok then
      info("Sprite Styles: Emerald animation for #%s fell back (%s)", tostring(dex), tostring(ticks))
    end
    -- no animation code: Emerald's plain two-frame idle
    if frames >= 2 then
      return { { frame = 2, ms = 250 }, { frame = 1, ms = 250 } }
    end
    return nil
  end

  local function gen3Rec(dex, side, shiny)
    local cat = gen3Catalog()
    local species = cat and tonumber(cat.toSpecies[dex])
    if not species and cat and dex <= 251 then species = dex end
    if not species then return nil end
    local sfx = shiny and "_shiny" or ""
    local bytes, frames
    if side == "front" and cat.version == "emerald" then
      bytes = readBytes(cat.version, ROOT3 .. "front_anim" .. sfx .. "/" .. species .. ".rgba")
    end
    if bytes then
      frames = 2
    else
      bytes = readBytes(cat.version, ROOT3 .. side .. sfx .. "/" .. species .. ".rgba")
      frames = 1
    end
    local size = 64 * 64 * 4
    if not bytes or #bytes < size * frames then return nil end
    local okD, data = pcall(love.image.newImageData, 64, 64 * frames, "rgba8", bytes:sub(1, size * frames))
    if not okD or not data then return nil end
    local box = unionBox(data, 64, 64, frames)
    if not box then return nil end
    local steps
    if side == "front" and cat.version == "emerald" and option("animate", true) ~= false then
      steps = gen3Steps(dex, shiny, frames)
    end
    return finish({
      image = toImage(data), cellW = 64, cellH = 64, box = box,
      steps = steps or { { frame = 1, ms = 1000 } }, paused = true,
    })
  end

  -- ------- Gen 5: the launcher's Black/White importer

  local gen5
  local function gen5Index()
    if gen5 ~= nil then return gen5 or nil end
    gen5 = false
    local packs = mod.packs
    if not (packs and type(packs.info) == "function") then
      warnOnce("gen5", "Sprite Styles: this Gen1Recomp build has no asset packs; GEN 5 is unavailable.")
      return nil
    end
    local okI, packInfo = pcall(packs.info, packs, "gen5_bw", "battle_sprites")
    if not (okI and packInfo) then
      warnOnce("gen5", "Sprite Styles: GEN 5 needs your Pokemon Black or White imported with the launcher's Black/White importer; the game's own sprites stay on.")
      return nil
    end
    local okE, list = pcall(packs.entries, packs, "gen5_bw", "battle_sprites")
    if not (okE and type(list) == "table") then return nil end
    local byId = {}
    for _, entry in ipairs(list) do
      if type(entry) == "table" and type(entry.id) == "string" and type(entry.sprite) == "table" then
        byId[entry.id] = entry
      end
    end
    gen5 = byId
    info("Sprite Styles: Gen 5 sprites from your Black/White import (%d entries)", #list)
    return gen5
  end

  local function gen5Rec(dex, side, shiny)
    local byId = gen5Index()
    if not byId or dex > 649 then return nil end
    local base = string.format("%03d", dex) .. "/" .. side
    local id = (shiny and "shiny/" or "normal/") .. base
    local entry = byId[id] or byId["normal/" .. base]
    if not entry then return nil end
    local s = entry.sprite
    local w, h, cols, n = tonumber(s.width), tonumber(s.height), tonumber(s.columns), tonumber(s.frames)
    if not (w and h and cols and n and n >= 1 and type(s.durations) == "table") then return nil end
    local okR, bytes = pcall(mod.packs.read, mod.packs, "gen5_bw", "battle_sprites", entry.id)
    if not (okR and type(bytes) == "string") then return nil end
    local data = decodePng(bytes, entry.id .. ".png")
    if not data then return nil end
    local steps = {}
    if option("animate", true) ~= false then
      for i = 1, n do
        steps[i] = { frame = i, ms = (tonumber(s.durations[i]) or 1) * TICK_DS }
      end
    else
      steps[1] = { frame = 1, ms = 1000 }
    end
    return finish({
      image = toImage(data), cellW = w, cellH = h, cols = cols, box = { 0, 0, w, h },
      steps = steps, paused = false,
    })
  end

  -- ------- Gen 4: the player's Platinum dump (lib/platinum.lua)

  local makePlatinum = helpers.loadData and helpers.loadData("lib/platinum.lua")
  local Platinum = type(makePlatinum) == "function"
    and makePlatinum(mod, { option = option, info = info, loadData = helpers.loadData }) or nil
  S.platinum = Platinum

  -- ------- add-on packs (e.g. Sprite Styles Gen 4): exported sprite atlases

  local addons = {}
  function S.registerAddon(pack)
    if type(pack) == "table" and type(pack.style) == "string" and type(pack.sprites) == "table"
        and type(pack.image) == "function" then
      addons[pack.style] = pack
      return true
    end
    return false
  end

  local function addonRec(style, dex, side, shiny)
    local pack = addons[style]
    if not pack then return nil end
    local variant = shiny and "shiny" or "normal"
    local idx = pack.sprites[side .. "_" .. variant]
    local r = idx and idx[dex]
    if not r and shiny then
      variant = "normal"
      idx = pack.sprites[side .. "_normal"]
      r = idx and idx[dex]
    end
    if not r then return nil end
    local okI, image = pcall(pack.image, "assets/" .. style .. "/" .. side .. "/" .. variant .. "/" .. dex .. ".png")
    if not (okI and image) then return nil end
    image:setFilter("nearest", "nearest")
    local steps = {}
    if option("animate", true) ~= false then
      for i = 1, r.n do steps[i] = { frame = i, ms = r.dur[i] or 100 } end
    else
      steps[1] = { frame = 1, ms = 1000 }
    end
    return finish({
      image = image, cellW = r.w, cellH = r.h, cols = r.cols, box = { 0, 0, r.w, r.h },
      steps = steps, paused = pack.paused ~= false, shared = true,
    })
  end

  -- ------- trainer pictures (TRAINER STYLE)
  --
  -- Read from the same imports as the Pokemon: Red/Blue/Yellow and
  -- Crystal/Gold/Silver battle pics (greys, coloured like their games),
  -- FireRed/LeafGreen/Emerald/Ruby/Sapphire front pics, the Platinum dump and
  -- the Black/White dump.  data/trainers.lua `sources` maps each trainer look
  -- ("base") to its picture id in each game; nothing is shipped.

  local makeBW = helpers.loadData and helpers.loadData("lib/blackwhite.lua")
  local BlackWhite = type(makeBW) == "function"
    and makeBW(mod, { option = option, info = info, loadData = helpers.loadData }) or nil
  S.blackwhite = BlackWhite

  local tsources = type(helpers.trainerSources) == "table" and helpers.trainerSources or {}
  local TROOT3 = okEX and type(GbaExtract) == "table" and type(GbaExtract.CACHE_ROOT) == "string"
    and (GbaExtract.CACHE_ROOT .. "/trainers/front/") or nil

  local function recolour(data, ramp)
    if not ramp then return data end
    data:mapPixel(function(_, _, r, g, b, a)
      if a == 0 then return r, g, b, a end
      local c = ramp[shade(r)]
      return c[1] / 255, c[2] / 255, c[3] / 255, a
    end)
    return data
  end

  -- Crystal's importer writes trainer pics opaque (white backdrop); Gen 1's
  -- are already matted.  Clear the white connected to the edges, the way
  -- Gen1Recomp's ImageWriter.matteColor0 does for its own pics, so white
  -- inside the outline (eyes, shirts) stays.
  local function matteWhite(data)
    local w, h = data:getDimensions()
    local seen, qx, qy, head = {}, {}, {}, 1
    local function add(x, y)
      local key = y * w + x
      if seen[key] then return end
      local r, g, b, a = data:getPixel(x, y)
      if a > 0 and r > 0.95 and g > 0.95 and b > 0.95 then
        seen[key] = true
        qx[#qx + 1], qy[#qy + 1] = x, y
      end
    end
    for x = 0, w - 1 do add(x, 0); add(x, h - 1) end
    for y = 0, h - 1 do add(0, y); add(w - 1, y) end
    while head <= #qx do
      local x, y = qx[head], qy[head]
      head = head + 1
      data:setPixel(x, y, 1, 1, 1, 0)
      if x > 0 then add(x - 1, y) end
      if x + 1 < w then add(x + 1, y) end
      if y > 0 then add(x, y - 1) end
      if y + 1 < h then add(x, y + 1) end
    end
    return data
  end

  -- Red/Blue/Yellow: four greys, coloured with PAL_MEWMON like the game's own
  -- battle intro (Gen1Recomp's BattleState.trainerPalette fallback)
  local function trainerGen1(style, base)
    local name = tsources.gen1 and tsources.gen1[base]
    local cat = name and gen1Catalog(style)
    if not cat then return nil end
    local data = gen2Pixels(cat, "assets/generated/battle/trainers/" .. name .. ".png")
    if not data then return nil end
    return recolour(matteWhite(data), gen1Ramp(cat, "MEWMON"))
  end

  -- Gold/Silver/Crystal: greys plus the class's two TrainerPalettes colours
  local function trainerGen2(base)
    local class = tsources.gen2 and tsources.gen2[base]
    local cat = class and gen2Catalog()
    if not cat then return nil end
    local data = gen2Pixels(cat, "assets/generated/battle/trainers/" .. class:lower() .. ".png")
    if not data then return nil end
    matteWhite(data)
    if cat.trainerPalettes == nil then
      local okP, pals = pcall(function() return cat.view.content.palettes:get("trainers") end)
      cat.trainerPalettes = okP and type(pals) == "table" and pals or false
    end
    local pair = cat.trainerPalettes and cat.trainerPalettes[class]
    if type(pair) == "table" and #pair >= 2 then
      recolour(data, { { 255, 255, 255 }, pair[1], pair[2], { 0, 0, 0 } })
    end
    return data
  end

  -- Gen 3: Kanto looks from FireRed/LeafGreen, Hoenn from Emerald (else
  -- Ruby/Sapphire).  The cache keeps each front pic as 64x64 RGBA.
  local GEN3_TRAINERS = { { "firered", "frlg" }, { "leafgreen", "frlg" }, { "emerald", "emerald" },
                          { "ruby", "rs" }, { "sapphire", "rs" } }
  local function rgba64(bytes)
    if type(bytes) ~= "string" then return nil end
    if #bytes < 16384 and bytes:byte(1) == 0x78 and love.data and love.data.decompress then
      local ok, raw = pcall(love.data.decompress, "string", "zlib", bytes)
      bytes = ok and raw or nil
    end
    if not bytes or #bytes < 16384 then return nil end
    local ok, data = pcall(love.image.newImageData, 64, 64, "rgba8", bytes:sub(1, 16384))
    return ok and data or nil
  end
  local function trainerGen3(base)
    if not TROOT3 then return nil end
    for _, row in ipairs(GEN3_TRAINERS) do
      local id = tsources[row[2]] and tsources[row[2]][base]
      if id then
        local data = rgba64(readBytes(row[1], TROOT3 .. id .. ".rgba"))
        if data then return data end
      end
    end
    return nil
  end

  local function trainerGen4(base)
    local id = tsources.platinum and tsources.platinum[base]
    return id and Platinum and Platinum.trainer and Platinum.trainer(id) or nil
  end

  local function trainerGen5(base)
    local id = tsources.bw and tsources.bw[base]
    return id and BlackWhite and BlackWhite.trainer(id) or nil
  end

  local trainerBuilders = {
    gen1 = function(base) return trainerGen1("gen1", base) end,
    gen1y = function(base) return trainerGen1("gen1y", base) end,
    gen2 = trainerGen2, gen3 = trainerGen3, gen4 = trainerGen4, gen5 = trainerGen5,
  }

  -- the trainer style that would repeat the running game's own trainers
  local NATIVE_TRAINERS = {
    gen1 = { red = true, blue = true, yellow = true }, gen1y = { red = true, blue = true, yellow = true },
    gen2 = { gold = true, silver = true, crystal = true },
    gen3 = { firered = true, leafgreen = true, emerald = true, ruby = true, sapphire = true },
  }
  function S.trainerNative(style)
    local v = activeVersion()
    return v ~= nil and NATIVE_TRAINERS[style] ~= nil and NATIVE_TRAINERS[style][v] == true
  end

  -- ImageData (full colour, the source game's own size) of one trainer look
  -- in one style, or nil when that game isn't imported or has no such look.
  -- Callers copy before changing it.
  local trainerCache = {}
  function S.trainerData(style, base)
    local build = trainerBuilders[style]
    if not (build and base and love and love.image) then return nil end
    local key = style .. ":" .. base
    local hit = trainerCache[key]
    if hit ~= nil then return hit or nil end
    local ok, data = pcall(build, base)
    if not ok then
      info("Sprite Styles: %s trainer %s could not be read (%s)", style, base, tostring(data))
      data = nil
    end
    trainerCache[key] = data or false
    return data
  end

  -- ------- public

  local NATIVE ={ gen1 = { red = true, blue = true }, gen1y = { yellow = true },
                   gen2 = { crystal = true }, gen3 = { emerald = true } }

  -- true when this style would just repeat the running game's own art
  function S.isNative(style)
    local v = activeVersion()
    return v ~= nil and NATIVE[style] ~= nil and NATIVE[style][v] == true
  end

  -- Platinum dump first; an add-on pack exporting "gen4" is the fallback
  local function gen4Rec(dex, side, shiny)
    local rec = Platinum and Platinum.rec(dex, side, shiny)
    if rec then return finish(rec) end
    if addons.gen4 then return addonRec("gen4", dex, side, shiny) end
    return nil
  end

  local builders = {
    gen1 = function(dex, side) return gen1Rec("gen1", dex, side) end,
    gen1y = function(dex, side) return gen1Rec("gen1y", dex, side) end,
    gen2 = gen2Rec, gen3 = gen3Rec, gen4 = gen4Rec, gen5 = gen5Rec,
  }

  local cache, count = {}, 0
  local LIMIT = 48
  local function clear()
    for _, rec in pairs(cache) do
      if rec and rec.image and not rec.shared and rec.image.release then pcall(rec.image.release, rec.image) end
    end
    cache, count = {}, 0
    if helpers.onClear then helpers.onClear() end
  end
  S.clear = clear

  local animateWas
  function S.get(style, dex, side, shiny)
    dex = tonumber(dex)
    if not (style and dex and graphics) then return nil end
    -- recs bake the animation in; rebuild when ANIMATION is switched
    local animate = option("animate", true) ~= false
    if animateWas ~= nil and animate ~= animateWas then clear() end
    animateWas = animate
    local key = style .. ":" .. side .. ":" .. (shiny and "s" or "n") .. ":" .. dex
    local hit = cache[key]
    if hit ~= nil then return hit or nil end
    if count >= LIMIT then clear() end
    local build = builders[style]
    local ok, rec
    if build then
      ok, rec = pcall(build, dex, side, shiny)
    else
      ok, rec = pcall(addonRec, style, dex, side, shiny)
    end
    if not ok then
      info("Sprite Styles: %s sprite for #%d could not be built (%s)", style, dex, tostring(rec))
      rec = nil
    end
    if rec then rec.key = key end
    cache[key] = rec or false
    count = count + 1
    return rec
  end

  -- availability for the options description / tests
  function S.available(style)
    if GEN1[style] then return gen1Catalog(style) ~= nil end
    if style == "gen2" then return gen2Catalog() ~= nil end
    if style == "gen3" then return gen3Catalog() ~= nil end
    if style == "gen5" then return gen5Index() ~= nil end
    if style == "gen4" then return (Platinum and Platinum.available()) or addons.gen4 ~= nil end
    return addons[style] ~= nil
  end

  return S
end
