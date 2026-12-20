-- Sprite Styles: battle backgrounds read from the player's own games.
--
--   gen3  FireRed / LeafGreen terrains (else Emerald / Ruby / Sapphire),
--         from the launcher's Gen 3 cache (pokemon/battle/terrain_<key>.rgba,
--         256x256, the 240x112 scene in the top-left corner).
--   gen4  Platinum battle backgrounds, decoded from the dump (lib/platinum.lua
--         P.background: 256x192, the scene in the top 144 rows).
--   gen5  Black/White 3D battle scenes, rendered from the dump
--         (lib/blackwhite.lua B.battleScene): scenery plus each platform
--         as its own layer, drawn wider than the DS screen.
--
-- Every scene is cut to the frame the game draws (240x160 on Gen 3, 160x144
-- on Gen 1 / Gen 2) and to the wide picture the 16:9 bars show around it,
-- lined up so the opponent's side of the scene sits behind the opponent.
-- Beyond the source picture the scene is mirrored outward; below it the
-- ground band continues.  Nothing is written to disk.

return function(mod, helpers)
  local info = helpers.info
  local Sources = helpers.sources
  local X = {}

  local okEX, GbaExtract = pcall(require, "src.import.gba.extract_island1")
  local ROOT = okEX and type(GbaExtract) == "table" and type(GbaExtract.CACHE_ROOT) == "string"
    and (GbaExtract.CACHE_ROOT .. "/pokemon/battle/") or nil

  local FRLG = { "firered", "leafgreen" }
  local RSE = { "emerald", "ruby", "sapphire" }
  -- FireRed/LeafGreen key -> the nearest Ruby/Sapphire/Emerald one
  local TO_RSE = { indoor_1 = "building", indoor_2 = "building", link = "frontier",
                   lorelei = "sidney", bruno = "phoebe", agatha = "glacia", lance = "drake" }
  local TO_FRLG = { sidney = "lorelei", phoebe = "bruno", glacia = "agatha", drake = "lance",
                    frontier = "link", magma = "cave", aqua = "cave", groudon = "cave",
                    kyogre = "underwater", rayquaza = "mountain" }

  local function zlibOrRaw(bytes, size)
    if type(bytes) ~= "string" then return nil end
    if #bytes < size and bytes:byte(1) == 0x78 and love.data and love.data.decompress then
      local ok, raw = pcall(love.data.decompress, "string", "zlib", bytes)
      bytes = ok and raw or nil
    end
    if bytes and #bytes >= size then return bytes:sub(1, size) end
    return nil
  end

  -- source scene: { data = ImageData, w, h = the visible scene, enemy = {x, y} }
  local function gen3Scene(key)
    if not (ROOT and Sources and Sources.readBytes) then return nil end
    local function try(versions, k)
      for _, v in ipairs(versions) do
        local bytes = zlibOrRaw(Sources.readBytes(v, ROOT .. "terrain_" .. k .. ".rgba"), 256 * 256 * 4)
        if bytes then
          local ok, data = pcall(love.image.newImageData, 256, 256, "rgba8", bytes)
          if ok and data then return data, v end
        end
      end
      return nil
    end
    local function layers(versions, k)
      for _, v in ipairs(versions) do
        local function layer(name)
          local bytes = zlibOrRaw(Sources.readBytes(v, ROOT .. name .. k .. ".rgba"), 256 * 160 * 4)
          if not bytes then return nil end
          local ok, data = pcall(love.image.newImageData, 256, 160, "rgba8", bytes)
          return ok and data or nil
        end
        local bg = layer("terrain_bg_")
        if bg then return bg, layer("terrain_enemy_"), layer("terrain_player_"), v end
      end
      return nil
    end
    -- the game's split layers (scenery, opponent's platform, player's
    -- platform), so the platforms are placed, not mirrored with the scenery
    local bg, enemy, player, v = layers(FRLG, key)
    if not bg then bg, enemy, player, v = layers(RSE, TO_RSE[key] or key) end
    if not bg then bg, enemy, player, v = layers(FRLG, TO_FRLG[key] or key) end
    if bg then
      -- the game's own layers already sit where the game draws them (identity)
      return { data = bg, w = 240, h = 112, enemy = { 176, 72 }, player = { 72, 116 },
               enemyLayer = enemy, playerLayer = player, mirrorPlayer = true, source = v }
    end
    -- older caches: the flattened picture
    local data
    data, v = try(FRLG, key)
    if not data then data, v = try(RSE, TO_RSE[key] or key) end
    if not data then data, v = try(FRLG, TO_FRLG[key] or key) end
    if not data then return nil end
    -- the opponent stands at about (176, 72) on the GBA
    return { data = data, w = 240, h = 112, enemy = { 176, 72 }, source = v }
  end

  -- a platform sprite drawn into a transparent W x H layer with its
  -- sprite position at (cx, cy), scaled by `scale` around that point
  local function platformLayer(img, x0, y0, W, H, cx, cy, scale)
    local layer = love.image.newImageData(W, H)
    local iw, ih = img:getWidth(), img:getHeight()
    scale = scale or 1
    for y = 0, H - 1 do
      local sy = math.floor((y - cy) / scale) - y0
      if sy >= 0 and sy < ih then
        for x = 0, W - 1 do
          local sx = math.floor((x - cx) / scale) - x0
          if sx >= 0 and sx < iw then
            local r, g, b, a = img:getPixel(sx, sy)
            if a > 0 then layer:setPixel(x, y, r, g, b, a) end
          end
        end
      end
    end
    return layer
  end

  local function gen4Scene(name, target)
    local P = Sources and Sources.platinum
    local index = tonumber(name)
    if not (P and P.background and index) then return nil end
    local hour = tonumber(os.date("%H")) or 12
    -- BattleSystem_GetBackgroundTimeOffset: day, evening (17-19), night (20-3)
    local time = (hour >= 20 or hour < 4) and 2 or (hour >= 17 and 1 or 0)
    local data = P.background(index, time)
    if not data then return nil end
    -- 256x192: the scene fills the top 160 rows (the text box covers the
    -- bottom 48); the opponent's platform is centred at (192, 88)
    local scene = { data = data, w = 256, h = 160, enemy = { 192, 88 }, source = "platinum" }
    -- the platforms are sprites of their own (battle/terrain.c)
    local terrain = P.BG_TERRAIN and P.BG_TERRAIN[index]
    if terrain and P.platform then
      local at = P.PLATFORM_AT
      local img, x0, y0 = P.platform(terrain, "enemy", time)
      if img then scene.enemyLayer = platformLayer(img, x0, y0, 256, 160, at.enemy[1], at.enemy[2]) end
      img, x0, y0 = P.platform(terrain, "player", time)
      if img then
        -- drawn at the target's size, like the GEN 5 set
        local width = target and target.playerWidth
        local scale = width and math.min(1, width / img:getWidth()) or 1
        scene.playerLayer = platformLayer(img, x0, y0, 256, 256, 128, 128, scale)
        scene.player = { 128, 128 }
      end
    end
    return scene
  end

  -- name: "<bg>" or "<bg>/<stage>" (batt_bg / batt_stage numbers, e.g.
  -- "02" or "06/22"); seasonal variants follow the month
  local function gen5Scene(name, target)
    local B = Sources and Sources.blackwhite
    if not (B and B.battleScene) then return nil end
    local bg, stage = tostring(name):match("^(%w+)/(%w+)$")
    if not bg then bg = tostring(name) end
    -- the DS player platform is far bigger than the Game Boy / GBA
    -- frames have room for: drawn farther back, at the target's size
    return B.battleScene(bg, stage, nil, { playerWidth = target and target.playerWidth })
  end

  local function pingPong(n, length)
    local period = 2 * length
    local k = n % period
    if k < 0 then k = k + period end
    if k < length then return k end
    return period - 1 - k
  end

  -- W x H picture of the scene with scene pixel (sx, sy) at (ox, oy):
  -- mirrored outward beyond the sides and top; below the scene the bottom
  -- ground band (right part, clear of the player's platform) continues.
  local function cut(scene, W, H, ox, oy, sx, sy, px0, py0)
    local src, sw, sh = scene.data, scene.w, scene.h
    local out = love.image.newImageData(W, H)
    local el, pl = scene.enemyLayer, scene.playerLayer
    local plW, plH = pl and pl:getWidth() or 0, pl and pl:getHeight() or 0
    local band = 10
    local bandX0 = math.floor(sw * 0.6)
    local bandW = sw - bandX0
    for y = 0, H - 1 do
      local ty = y - oy + sy
      for x = 0, W - 1 do
        local tx = x - ox + sx
        local px, py
        if ty < 0 then
          -- above the scene: mirror, skipping its top rows (often a tint line)
          px, py = pingPong(tx, sw), 4 + pingPong(-ty - 1, sh - 4)
        elseif ty < sh then
          px, py = pingPong(tx, sw), pingPong(ty, sh)
        else
          -- ground: alternate mirrored copies of the band, bouncing rows
          local k = math.floor(tx / bandW)
          local bx = tx - k * bandW
          if k % 2 ~= 0 then bx = bandW - 1 - bx end
          px = bandX0 + pingPong(bx, bandW)
          py = sh - 1 - pingPong(ty - sh, band)
        end
        local r, g, b = src:getPixel(px, py)
        -- the platforms, each at its own place
        if el and tx >= 0 and tx < sw and ty >= 0 and ty < sh then
          local er, eg, eb, ea = el:getPixel(tx, ty)
          if ea > 0 then r, g, b = er, eg, eb end
        end
        if pl then
          local qx, qy = x - ox + px0, y - oy + py0
          -- the GBA cut its platform at the text box: mirror the top half down
          if scene.mirrorPlayer and qy >= sh and qy < 2 * sh - 96 then qy = 2 * sh - 1 - qy end
          if qx >= 0 and qx < plW and qy >= 0 and qy < plH then
            local ar, ag, ab, aa = pl:getPixel(qx, qy)
            if aa > 0 then r, g, b = ar, ag, ab end
          end
        end
        out:setPixel(x, y, r, g, b, 1)
      end
    end
    return out
  end

  -- Target layouts: frame size, where the platform centres go in the
  -- frame, and the wide picture's size with the frame's place in it.
  -- gba: the platform centres sit under the feet of the game's Pokemon
  -- (opponent at (176, 72), the player's back pic at (72, 116), from
  -- pokeemerald's battler coords + MonCoords: every back pic's feet land
  -- on row 116, every front pic's on row 72).
  local TARGETS = {
    gba = { w = 240, h = 160, enemy = { 176, 72 }, player = { 72, 116 }, playerWidth = 150, wideW = 352, wideH = 200, wideX = 56, wideY = 20 },
    gb = { w = 160, h = 144, enemy = { 124, 56 }, player = { 40, 100 }, playerWidth = 112, wideW = 288, wideH = 168, wideX = 64, wideY = 12 },
  }

  local cache = {}
  -- (frame ImageData, wide ImageData) of a ROM background, or nil.
  --   pack: "gen3" | "gen4" | "gen5"; name: terrain key (gen3) or Platinum index
  --   target: "gba" (Gen 3 games) | "gb" (Gen 1 / Gen 2 games)
  function X.build(pack, name, target)
    local key = pack .. ":" .. tostring(name) .. ":" .. target .. ":" .. X.variant(pack)
    local hit = cache[key]
    if hit ~= nil then
      if not hit then return nil end
      return hit[1], hit[2]
    end
    cache[key] = false
    local t = TARGETS[target]
    local okS, scene = pcall(function()
      if pack == "gen3" then return gen3Scene(name) end
      if pack == "gen4" then return gen4Scene(name, t) end
      if pack == "gen5" then return gen5Scene(name, t) end
    end)
    if not (t and okS and scene) then
      if not okS then info("Sprite Styles: %s background %s failed (%s)", pack, tostring(name), tostring(scene)) end
      return nil
    end
    -- the scene pixel that lands on the frame's top-left corner
    local sx = scene.enemy[1] - t.enemy[1]
    local sy = scene.enemy[2] - t.enemy[2]
    local pp = scene.player or scene.enemy
    local tp = scene.player and t.player or t.enemy
    local px0, py0 = pp[1] - tp[1], pp[2] - tp[2]
    local okF, frame = pcall(cut, scene, t.w, t.h, 0, 0, sx, sy, px0, py0)
    local okW, wide = pcall(cut, scene, t.wideW, t.wideH, t.wideX, t.wideY, sx, sy, px0, py0)
    if not (okF and okW) then
      info("Sprite Styles: %s background %s could not be cut (%s)", pack, tostring(name), tostring(okF and wide or frame))
      return nil
    end
    cache[key] = { frame, wide }
    return frame, wide
  end

  function X.clear() cache = {} end

  -- what else a scene depends on (the GEN 5 season), for callers' caches
  function X.variant(pack)
    local B = Sources and Sources.blackwhite
    if pack == "gen5" and B and B.season then return B.season() end
    return ""
  end

  return X
end
