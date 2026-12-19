-- Sprite Styles: GEN 5 trainers from the player's own Pokemon Black/White dump.
--
-- The dump is an optional import of this mod (manifest optional_imports
-- "blackwhite"); the launcher copies it into the mod's private baseroms/
-- folder and mod.imports reads byte ranges of it.  Nothing is extracted to
-- disk: a trainer is decoded the first time it is shown.
--
-- /a/0/7/2 holds the trainer front sprites, eight members per sprite group:
--   0 static 80x80 NCGR, 1 animation parts NCGR, 2 NCER, 3 NANR, 4 NMCR,
--   5 NMAR, 6 animation data, 7 NCLR
-- read with Gen1Recomp's own Black/White decoders (src/import/gen5).  The
-- groups follow the trainer classes, skipping classes without a sprite
-- (data/trainers.lua maps looks to groups).

return function(mod, helpers)
  local info = helpers.info
  local B = {}

  local IMPORT = "blackwhite"
  local TRAINERS = "a/0/7/2"
  local SCENES = "a/0/1/1"

  local warned = {}
  local function warnOnce(key, fmt, ...)
    if warned[key] then return end
    warned[key] = true
    mod.log:warn(fmt, ...)
  end

  local byte = string.byte
  local function u16(s, o) local a, b = byte(s, o, o + 1); return (a or 0) + (b or 0) * 256 end
  local function u32(s, o)
    local a, b, c, d = byte(s, o, o + 3)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
  end

  local function read(offset, length)
    local ok, bytes = pcall(mod.imports.read, mod.imports, IMPORT, offset, length)
    if ok and type(bytes) == "string" and #bytes == length then return bytes end
    return nil
  end

  local okN, Narc = pcall(require, "src.import.gen5.Narc")
  local okL, Lz = pcall(require, "src.import.gen5.Lz")
  local okG, Graphics = pcall(require, "src.import.gen5.Graphics")
  local okC, Cells = pcall(require, "src.import.gen5.Cells")

  -- path -> {start, size} through the cartridge's own file name table
  local function resolve(fnt, fat, path)
    local dir = 0
    local parts = {}
    for p in path:gmatch("[^/]+") do parts[#parts + 1] = p end
    for i, name in ipairs(parts) do
      local entry = 1 + dir * 8
      local pos = 1 + u32(fnt, entry)
      local fileId = u16(fnt, entry + 4)
      local found
      while pos <= #fnt do
        local len = byte(fnt, pos) or 0
        if len == 0 then break end
        local isDir, nlen = len >= 128, len % 128
        local nm = fnt:sub(pos + 1, pos + nlen)
        pos = pos + 1 + nlen
        if isDir then
          local id = u16(fnt, pos) - 0xF000
          pos = pos + 2
          if nm == name and i < #parts then found = { dir = id }; break end
        else
          if nm == name and i == #parts then found = { file = fileId }; break end
          fileId = fileId + 1
        end
      end
      if not found then return nil end
      if found.dir then dir = found.dir
      else
        local f = 1 + found.file * 8
        local s, e = u32(fat, f), u32(fat, f + 4)
        if e < s then return nil end
        return { start = s, size = e - s }
      end
    end
    return nil
  end

  local rom -- false = unavailable
  local function fail(why)
    warnOnce("rom", "Sprite Styles: GEN 5 trainers can't read your Black/White dump (%s); the game's own trainers stay on.", why)
    rom = false
    return nil
  end

  local function open()
    if rom ~= nil then return rom or nil end
    if not (okN and okL and okG and okC) then
      return fail("this Gen1Recomp build has no Black/White decoder")
    end
    if not (mod.imports and type(mod.imports.info) == "function") then
      return fail("this Gen1Recomp build has no mod imports")
    end
    local okI, inf = pcall(mod.imports.info, mod.imports, IMPORT)
    if not (okI and type(inf) == "table") then
      warnOnce("rom", "Sprite Styles: GEN 5 trainers need your Pokemon Black or White dump: open the mod manager in the launcher, pick Sprite Styles and import it. The game's own trainers stay on.")
      rom = false
      return nil
    end
    local header = read(0, 0x60)
    if not header then return fail("the dump could not be read") end
    local code = header:sub(0x0D, 0x10)
    if code:sub(1, 3) ~= "IRB" and code:sub(1, 3) ~= "IRA" then
      return fail("game code " .. code .. " is not Pokemon Black or White")
    end
    local fntOff, fntSize = u32(header, 0x41), u32(header, 0x45)
    local fatOff, fatSize = u32(header, 0x49), u32(header, 0x4D)
    if fntSize <= 0 or fntSize > 4 * 1024 * 1024 or fatSize <= 0 or fatSize > 4 * 1024 * 1024 then
      return fail("unexpected cartridge layout")
    end
    local fnt, fat = read(fntOff, fntSize), read(fatOff, fatSize)
    if not (fnt and fat) then return fail("the file tables could not be read") end
    local file = resolve(fnt, fat, TRAINERS)
    if not file or file.size <= 0 or file.size > 16 * 1024 * 1024 then
      return fail(TRAINERS .. " not found")
    end
    local bytes = read(file.start, file.size)
    local okO, archive = pcall(Narc.open, bytes or "")
    if not (bytes and okO and archive) then return fail("the trainer archive could not be opened") end
    rom = { code = code, trainers = archive, fnt = fnt, fat = fat }
    info("Sprite Styles: Gen 5 trainers from your Black/White dump (%s)", code)
    return rom
  end

  function B.available() return open() ~= nil end

  -- Black/White's trainer NCGRs carry a stale header: file and RAHC sizes of
  -- a 256-tile sheet (0x2030 / 0x2020) over 100 tiles of data, which
  -- Gen1Recomp's bounds-checked reader rejects.  Clamp the file size and the
  -- last section to the bytes actually there.
  local function le32(n)
    return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
  end
  local function fixNitroSizes(data)
    if type(data) ~= "string" or #data < 0x18 then return data end
    local total = #data
    if u32(data, 9) > total then data = data:sub(1, 8) .. le32(total) .. data:sub(13) end
    local offset = 0x10
    while offset + 8 <= total do
      local size = u32(data, offset + 5)
      if size < 8 then break end
      if offset + size > total then
        size = total - offset
        data = data:sub(1, offset + 4) .. le32(size) .. data:sub(offset + 9)
      end
      offset = offset + size
    end
    return data
  end

  -- Static front pic of trainer sprite group `group`, as ImageData: cell 0
  -- of the NCER (member 2) drawn from the 80x80 NCGR (member 0), 1D-mapped
  -- with a 64-byte step, in the NCLR's colours (member 7, index 0 clear).
  function B.trainer(group)
    local r = open()
    if not r or group < 0 or group * 8 + 7 >= r.trainers.count then return nil end
    local base = group * 8
    local ok, image = pcall(function()
      local function member(k) return Lz.decode(r.trainers.member(base + k)) end
      local graphics = Graphics.parseGraphics(fixNitroSizes(member(0)))
      local cells = Cells.parse(member(2))
      local pal = Graphics.parsePalette(member(7))
      local cell = assert(cells.cells[1], "no cell")
      local oams = {}
      for i, oam in ipairs(cell.oams) do
        if not oam.disabled then oams[#oams + 1] = { oam = oam, i = i } end
      end
      -- lower priority numbers are in front: draw them last
      table.sort(oams, function(a, b)
        if a.oam.priority ~= b.oam.priority then return a.oam.priority > b.oam.priority end
        return a.i > b.i
      end)
      local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
      for _, o in ipairs(oams) do
        local oam = o.oam
        x0, y0 = math.min(x0, oam.x), math.min(y0, oam.y)
        x1, y1 = math.max(x1, oam.x + oam.width), math.max(y1, oam.y + oam.height)
      end
      assert(x1 > x0 and y1 > y0 and x1 - x0 <= 256 and y1 - y0 <= 256, "bad cell bounds")
      local out = love.image.newImageData(x1 - x0, y1 - y0)
      for _, o in ipairs(oams) do
        local oam = o.oam
        local first = oam.tile_index * 2
        local across = oam.width / 8
        for py = 0, oam.height - 1 do
          for px = 0, oam.width - 1 do
            local sx = oam.flip_h and oam.width - 1 - px or px
            local sy = oam.flip_v and oam.height - 1 - py or py
            local tile = first + math.floor(sy / 8) * across + math.floor(sx / 8)
            local color = graphics:getPixel(tile, sx % 8, sy % 8)
            local c = color ~= 0 and pal.colors[color + 1]
            if c then
              out:setPixel(oam.x - x0 + px, oam.y - y0 + py, c.r / 255, c.g / 255, c.b / 255, 1)
            end
          end
        end
      end
      return out
    end)
    if not ok then
      warnOnce("decode" .. group, "Sprite Styles: a Black/White trainer (%d) did not decode (%s).", group, tostring(image))
      return nil
    end
    return image
  end

  -- ------- battle backgrounds (3D)
  --
  -- /a/0/1/1: NSBMD models with their own textures, found by model name:
  -- batt_bgNN[a-d] scenery (ground, sky, brushes; a-d = spring, summer,
  -- autumn, winter), batt_stageNN[a-d] platforms (each also a BCA0 after
  -- the backgrounds, not needed for a still).  The models are drawn once
  -- with lib/nitro3d.lua from a camera matched to the single-battle view.

  local N = helpers.loadData and helpers.loadData("lib/nitro3d.lua")

  -- the single-battle view, 256x192 (fitted to Black/White screenshots):
  -- platform centres on the ground at ENEMY / PLAYER
  -- Fitted to Black/White single-battle screenshots: a far, narrow camera
  -- 11 above the ground, 11.25 deg down, 15.5 deg field of view, standing
  -- in the scenery where bg08's mountains and bg10's dunes line up.  The
  -- enemy platform comes out centred at (188, 88), 129 x 24 px, the
  -- player's at (104, 172), 208 x 62 px (top edge y 141), as in the game.
  B.CAMERA = { eye = { -2.5, 11, 25 }, at = { 5.952, 7.022, 6.874 }, fovy = 15.5, near = 1, far = 600 }
  B.ENEMY = { 26.497, 0, -25.330 }
  B.PLAYER = { 11.207, 0, -7.339 }

  local function sceneArchive()
    local r = open()
    if not r then return nil end
    if r.scenes ~= nil then return r.scenes or nil end
    r.scenes = false
    if type(N) ~= "table" then return nil end
    local file = resolve(r.fnt, r.fat, SCENES)
    if not file or file.size <= 0 or file.size > 32 * 1024 * 1024 then return nil end
    local bytes = read(file.start, file.size)
    local ok, narc = pcall(N.narc, bytes or "")
    if not (bytes and ok and narc) then return nil end
    -- model name -> member
    local byName = {}
    for i = 0, narc.count - 1 do
      local m = narc.member(i)
      if m and m:sub(1, 4) == "BMD0" then
        local okP, bmd = pcall(N.parseBMD, m)
        if okP and bmd.models[1] then byName[bmd.models[1].name] = { bmd = bmd, member = i } end
      end
    end
    r.scenes = { narc = narc, byName = byName }
    return r.scenes
  end

  -- tests: use a prepared { byName = { [model name] = { bmd = ... } } }
  function B._setSceneArchive(a)
    local r = open() or {}
    rom = r
    r.scenes = a
  end

  function B.hasScene(name)
    local a = sceneArchive()
    return a and a.byName[name] ~= nil or false
  end

  -- Black/White season by month (the game's cycle: spring Jan/May/Sep,
  -- summer Feb/Jun/Oct, autumn Mar/Jul/Nov, winter Apr/Aug/Dec)
  -- (option "bwseason": month / spring / summer / autumn / winter)
  local SEASONS = { spring = "a", summer = "b", autumn = "c", winter = "d" }
  function B.season()
    local pick = helpers.option and helpers.option("bwseason", "spring") or "spring"
    if SEASONS[pick] then return SEASONS[pick] end
    local month = tonumber(os.date("%m")) or 1
    return ({ "a", "b", "c", "d" })[(month - 1) % 4 + 1]
  end

  local function render(entry, W, H, ox, oy, cam, nodeOffset)
    local tris = N.triangles(entry.bmd, entry.bmd.models[1])
    if nodeOffset then
      for _, t in ipairs(tris) do
        for k = 1, 3 do
          local v = t[k]
          t[k] = { v[1] + nodeOffset[1], v[2] + nodeOffset[2], v[3] + nodeOffset[3], v[4], v[5], v[6], v[7], v[8] }
        end
      end
    end
    local cache = {}
    local fb = N.newFrame(W, H)
    -- the 256x192 camera, with the canvas reaching ox / oy pixels beyond
    -- the screen's left / top edge: same focal length, shifted centre
    local c = { eye = cam.eye, at = cam.at, up = cam.up, fovy = cam.fovy, near = cam.near, far = cam.far,
                window = { W = W, H = H, ox = ox, oy = oy, sw = 256, sh = 192 } }
    N.draw(fb, tris, c, function(mat) return N.materialTexture(entry.bmd, mat, cache) end)
    return fb
  end

  local function toImage(fb, opaque)
    local out = love.image.newImageData(fb.w, fb.h)
    local W = fb.w
    out:mapPixel(function(x, y)
      local i = y * W + x
      local a = fb.a[i]
      if opaque or a > 0 then
        return math.min(255, fb.r[i]) / 255, math.min(255, fb.g[i]) / 255, math.min(255, fb.b[i]) / 255, 1
      end
      return 0, 0, 0, 0
    end)
    return out
  end

  -- Battle scene for background `bg` ("01", "02" ...: seasonal variants
  -- picked by month) on platforms `stage` (default: the background's own):
  --   { data = scenery ImageData, enemyLayer, playerLayer (platforms only),
  --     w, h, enemy = {x, y}, player = {x, y} (platform centres) }
  -- The canvas is the 256x192 view with `margin` = {left, top, right,
  -- bottom} pixels more on each side.
  -- the player platform's width on screen at ground point (x, z)
  local function widthAt(cam, x, z)
    local x0, x1 = math.huge, -math.huge
    for k = 0, 31 do
      local a = k / 32 * 2 * math.pi
      local sx = N.project(cam, 256, 192, x + 5.33 * math.cos(a), 0.25, z + 5.33 * math.sin(a))
      if not sx then return math.huge end
      x0, x1 = math.min(x0, sx), math.max(x1, sx)
    end
    return x1 - x0
  end

  -- a ground spot on the view's centre line where the platform comes out
  -- `width` pixels wide (opts.playerWidth), else B.PLAYER
  local function playerSpot(cam, width)
    if not width then return B.PLAYER end
    local ex, ez = cam.eye[1], cam.eye[3]
    local fx, fz = cam.at[1] - ex, cam.at[3] - ez
    local l = math.sqrt(fx * fx + fz * fz)
    fx, fz = fx / l, fz / l
    local function spot(d) return ex + fx * d, ez + fz * d end
    local lo, hi = 1, 400
    for _ = 1, 40 do
      local mid = (lo + hi) / 2
      local x, z = spot(mid)
      if widthAt(cam, x, z) > width then lo = mid else hi = mid end
    end
    local x, z = spot((lo + hi) / 2)
    return { x, 0, z }
  end

  function B.battleScene(bg, stage, margin, opts)
    local a = sceneArchive()
    if not a then return nil end
    local season = B.season()
    local bgEntry = a.byName["batt_bg" .. bg .. season] or a.byName["batt_bg" .. bg]
    stage = stage or bg
    local stEntry = a.byName["batt_stage" .. stage .. season] or a.byName["batt_stage" .. stage]
    if not bgEntry then return nil end
    margin = margin or { 64, 32, 64, 96 }
    local W, H = 256 + margin[1] + margin[3], 192 + margin[2] + margin[4]
    local ox, oy = margin[1], margin[2]
    local cam = B.CAMERA
    local ok, scene = pcall(function()
      local scenery = toImage(render(bgEntry, W, H, ox, oy, cam), true)
      local enemyLayer, playerLayer
      local player = B.PLAYER
      if stEntry then
        enemyLayer = toImage(render(stEntry, W, H, ox, oy, cam, B.ENEMY), false)
        player = playerSpot(cam, opts and opts.playerWidth)
        playerLayer = toImage(render(stEntry, W, H, ox, oy, cam, player), false)
      end
      local function at(p)
        -- the platform's top surface (0.18-0.33 above the ground)
        local x, y = N.project(cam, 256, 192, p[1], p[2] + 0.25, p[3])
        return { math.floor(x + ox + 0.5), math.floor(y + oy + 0.5) }
      end
      return { data = scenery, w = W, h = H, enemyLayer = enemyLayer, playerLayer = playerLayer,
               enemy = at(B.ENEMY), player = at(player), source = "blackwhite" }
    end)
    if not ok then
      warnOnce("scene" .. bg, "Sprite Styles: a Black/White battle background (%s) did not render (%s).", bg, tostring(scene))
      return nil
    end
    return scene
  end

  return B
end
