-- Sprite Styles: GEN 4 from the player's own Pokemon Platinum dump.
--
-- The dump is an optional import of this mod (manifest optional_imports
-- "platinum"); the launcher copies it into the mod's private baseroms/
-- folder and mod.imports reads byte ranges of it.  Nothing is extracted to
-- disk: each species is decoded the first time it is shown.
--
-- What is read, following the pret/pokeplatinum decompilation:
--   poketool/pokegra/pl_pokegra.narc     sprites, 6 members per species:
--       0 female back, 1 male back, 2 female front, 3 male front,
--       4 normal palette, 5 shiny palette (LZ77-compressed NCLR)
--     Each sprite is an NCGR of 160x80 4bpp pixels in scan order (two 80x80
--     frames side by side), scrambled with the LCRNG front to back
--     (src/pokemon_sprite.c PokemonSprite_DecryptPt).
--   poketool/poke_edit/pl_poke_data.narc member 0: SpeciesSpriteData[]
--     (89 bytes each): per face {cryDelay, animation, startDelay,
--     10 x {spriteFrame, frameDelay, xOffset, yOffset}}, then 3 bytes.
--   pokeanime/pl_poke_anm.narc: the movement-animation scripts, run here by
--     a port of src/pokemon_anim.c.
--
-- rec(dex, side, shiny) returns Sprite Styles' rec shape (see sources.lua).

return function(mod, helpers)
  local option, info = helpers.option, helpers.info
  local P = {}

  local IMPORT = "platinum"
  local SPRITE_W, SPRITE_H = 160, 80
  local CHAR_BYTES = SPRITE_W * SPRITE_H / 2  -- 6400
  local TICK = 1000 / 60

  local warned = {}
  local function warnOnce(key, fmt, ...)
    if warned[key] then return end
    warned[key] = true
    mod.log:warn(fmt, ...)
  end

  -- ------- little-endian helpers on Lua strings (1-based offsets)

  local byte, char = string.byte, string.char
  local floor = math.floor

  local function u8(s, o) return byte(s, o) or 0 end
  local function u16(s, o)
    local a, b = byte(s, o, o + 1)
    return (a or 0) + (b or 0) * 256
  end
  local function u32(s, o)
    local a, b, c, d = byte(s, o, o + 3)
    return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
  end
  local function s32(s, o)
    local v = u32(s, o)
    if v >= 2147483648 then v = v - 4294967296 end
    return v
  end
  local function s8(v) if v >= 128 then return v - 256 end return v end

  -- (a * b) mod 2^32 without losing precision in doubles
  local function mul32(a, b)
    local bhi, blo = floor(b / 65536), b % 65536
    return ((a * bhi) % 65536 * 65536 + a * blo) % 4294967296
  end

  -- C integer division / modulo (truncate toward zero)
  local function idiv(a, b)
    if b == 0 then return 0 end
    local q = a / b
    if q >= 0 then return floor(q) end
    return -floor(-q)
  end
  local function imod(a, b)
    if b == 0 then return 0 end
    return a - idiv(a, b) * b
  end
  -- int32 wrap
  local function i32(v)
    v = v % 4294967296
    if v >= 2147483648 then v = v - 4294967296 end
    return v
  end

  -- ------- the import

  local rom  -- false = unavailable
  local function read(offset, length)
    local ok, bytes = pcall(mod.imports.read, mod.imports, IMPORT, offset, length)
    if ok and type(bytes) == "string" and #bytes == length then return bytes end
    return nil
  end

  local function fail(why)
    warnOnce("rom", "Sprite Styles: GEN 4 can't read your Platinum dump (%s); the game's own sprites stay on.", why)
    rom = false
    return nil
  end

  -- path -> {start, size} through the cartridge's own file name table
  local function resolve(fnt, fat, path)
    local dir = 0  -- root directory id (0xF000 - 0xF000)
    local parts = {}
    for p in path:gmatch("[^/]+") do parts[#parts + 1] = p end
    for i, name in ipairs(parts) do
      local entry = 1 + dir * 8
      local subOff = u32(fnt, entry)
      local fileId = u16(fnt, entry + 4)
      local pos = 1 + subOff
      local found
      while pos <= #fnt do
        local len = u8(fnt, pos)
        if len == 0 then break end
        local isDir = len >= 128
        local nlen = len % 128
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

  -- a NARC inside the dump: member i (0-based) -> bytes
  local function openNarc(file)
    local head = read(file.start, 0x1C)
    if not head or head:sub(1, 4) ~= "NARC" then return nil end
    local headerSize = u16(head, 0x0D)
    local btaf = file.start + headerSize
    local bh = read(btaf, 12)
    if not bh or bh:sub(1, 4) ~= "BTAF" then return nil end
    local btafSize, count = u32(bh, 5), u16(bh, 9)
    local table = read(btaf + 12, count * 8)
    if not table then return nil end
    local btnf = btaf + btafSize
    local nh = read(btnf, 8)
    if not nh or nh:sub(1, 4) ~= "BTNF" then return nil end
    local gmif = btnf + u32(nh, 5)
    local gh = read(gmif, 8)
    if not gh or gh:sub(1, 4) ~= "GMIF" then return nil end
    local data = gmif + 8
    local narc = { count = count }
    function narc.member(i)
      if i < 0 or i >= count then return nil end
      local s, e = u32(table, 1 + i * 8), u32(table, 5 + i * 8)
      if e < s then return nil end
      if e == s then return "" end
      return read(data + s, e - s)
    end
    return narc
  end

  local function openRom()
    if rom ~= nil then return rom or nil end
    if not (mod.imports and type(mod.imports.info) == "function") then
      return fail("this Gen1Recomp build has no mod imports")
    end
    local okI, inf = pcall(mod.imports.info, mod.imports, IMPORT)
    if not (okI and type(inf) == "table") then
      warnOnce("rom", "Sprite Styles: GEN 4 needs your Pokemon Platinum dump: open the mod manager in the launcher, pick Sprite Styles and import it. The game's own sprites stay on.")
      rom = false
      return nil
    end
    local header = read(0, 0x60)
    if not header then return fail("the dump could not be read") end
    local code = header:sub(0x0D, 0x10)
    if code:sub(1, 3) ~= "CPU" then
      return fail("game code " .. code .. " is not Pokemon Platinum")
    end
    local fntOff, fntSize = u32(header, 0x41), u32(header, 0x45)
    local fatOff, fatSize = u32(header, 0x49), u32(header, 0x4D)
    if fntSize <= 0 or fntSize > 4 * 1024 * 1024 or fatSize <= 0 or fatSize > 4 * 1024 * 1024 then
      return fail("unexpected cartridge layout")
    end
    local fnt, fat = read(fntOff, fntSize), read(fatOff, fatSize)
    if not (fnt and fat) then return fail("the file tables could not be read") end
    local function narcAt(path)
      local file = resolve(fnt, fat, path)
      return file and openNarc(file)
    end
    local gra = narcAt("poketool/pokegra/pl_pokegra.narc")
    if not gra then return fail("pl_pokegra.narc not found") end
    local data = narcAt("poketool/poke_edit/pl_poke_data.narc")
    local anm = narcAt("pokeanime/pl_poke_anm.narc")
    rom = { code = code, gra = gra, anm = anm, spriteData = data and data.member(0) or nil, scripts = {},
            narcAt = narcAt }
    info("Sprite Styles: Gen 4 sprites from your Platinum dump (%s)", code)
    return rom
  end

  -- ------- decoding

  -- LZ77 (type 0x10) as used by the compressed palettes
  local function lz10(src)
    if u8(src, 1) ~= 0x10 then return src end
    local size = u8(src, 2) + u8(src, 3) * 256 + u8(src, 4) * 65536
    local out, n, pos = {}, 0, 5
    while n < size and pos <= #src do
      local flags = u8(src, pos); pos = pos + 1
      for bitI = 7, 0, -1 do
        if n >= size then break end
        if floor(flags / 2 ^ bitI) % 2 == 0 then
          n = n + 1; out[n] = u8(src, pos); pos = pos + 1
        else
          local b1, b2 = u8(src, pos), u8(src, pos + 1); pos = pos + 2
          local len = floor(b1 / 16) + 3
          local disp = (b1 % 16) * 256 + b2 + 1
          for _ = 1, len do
            n = n + 1; out[n] = out[n - disp] or 0
          end
        end
      end
    end
    local parts = {}
    for i = 1, n, 4096 do
      parts[#parts + 1] = char((unpack or table.unpack)(out, i, math.min(n, i + 4095)))
    end
    return table.concat(parts)
  end

  -- NCLR -> { [0..15] = "rgba" } with index 0 transparent
  local function palette(member)
    if not member or member == "" then return nil end
    local s = lz10(member)
    if s:sub(1, 4) ~= "RLCN" then return nil end
    local t = 1 + u16(s, 0x0D)  -- section start
    if s:sub(t, t + 3) ~= "TTLP" then return nil end
    local dataOff = t + 8 + u32(s, t + 20)
    local colors = {}
    for i = 0, 15 do
      local c = u16(s, dataOff + i * 2)
      local r, g, b = c % 32, floor(c / 32) % 32, floor(c / 1024) % 32
      colors[i] = i == 0 and "\0\0\0\0"
        or char(floor(r * 255 / 31 + 0.5), floor(g * 255 / 31 + 0.5), floor(b * 255 / 31 + 0.5), 255)
    end
    return colors
  end

  local bitlib = bit
  local xor16
  if type(bitlib) == "table" and type(bitlib.bxor) == "function" then
    xor16 = function(a, b) return bitlib.bxor(a, b) % 65536 end
  else
    xor16 = function(a, b)
      local x, p = 0, 1
      for _ = 1, 16 do
        local ab, bb = a % 2, b % 2
        if ab ~= bb then x = x + p end
        a, b, p = (a - ab) / 2, (b - bb) / 2, p * 2
      end
      return x
    end
  end
  P.xor16 = function(a, b) return xor16(a, b) end

  -- NCGR -> 160x80 RGBA string (unscrambled), or nil
  local function pixels(member, colors)
    if not member or member == "" or member:sub(1, 4) ~= "RGCN" then return nil end
    local c = 1 + u16(member, 0x0D)
    if member:sub(c, c + 3) ~= "RAHC" then return nil end
    local dataOff = c + 8 + u32(member, c + 28)
    if dataOff + CHAR_BYTES - 1 > #member then dataOff = c + 0x20 end
    if dataOff + CHAR_BYTES - 1 > #member then return nil end
    -- PokemonSprite_DecryptPt: seed = first halfword; xor, then LCRNG
    local seed = u16(member, dataOff)
    local words = {}
    for i = 0, CHAR_BYTES / 2 - 1 do
      local w = u16(member, dataOff + i * 2)
      words[i] = xor16(w, seed % 65536)
      seed = (mul32(seed, 1103515245) + 24691) % 4294967296
    end
    local out, n = {}, 0
    for i = 0, CHAR_BYTES / 2 - 1 do
      local w = words[i]
      local lo, hi = w % 256, floor(w / 256)
      out[n + 1] = colors[lo % 16]
      out[n + 2] = colors[floor(lo / 16)]
      out[n + 3] = colors[hi % 16]
      out[n + 4] = colors[floor(hi / 16)]
      n = n + 4
    end
    return table.concat(out)
  end

  -- SpeciesSpriteData of one species
  local SPRITE_DATA_SIZE = 89
  local function spriteData(r, dex)
    local s = r.spriteData
    if not s or #s < (dex + 1) * SPRITE_DATA_SIZE then return nil end
    local base = 1 + dex * SPRITE_DATA_SIZE
    local faces = {}
    for f = 0, 1 do
      local o = base + f * 43
      local frames = {}
      for i = 0, 9 do
        local q = o + 3 + i * 4
        frames[i] = { spriteFrame = s8(u8(s, q)), frameDelay = u8(s, q + 1),
          xOffset = s8(u8(s, q + 2)), yOffset = s8(u8(s, q + 3)) }
      end
      faces[f] = { cryDelay = u8(s, o), animation = u8(s, o + 1), startDelay = u8(s, o + 2), frames = frames }
    end
    return faces
  end

  local function script(r, num)
    if not r.anm then return nil end
    if num >= 143 then num = 0 end  -- NUM_POKEMON_ANIMS
    local hit = r.scripts[num]
    if hit ~= nil then return hit or nil end
    local bytes = r.anm.member(num)
    if not bytes or #bytes < 4 then r.scripts[num] = false; return nil end
    local words = {}
    for i = 0, floor(#bytes / 4) - 1 do words[i] = s32(bytes, 1 + i * 4) end
    r.scripts[num] = words
    return words
  end

  P.internals = { lz10 = lz10, palette = palette, pixels = pixels, resolve = resolve,
    mul32 = mul32, idiv = idiv, imod = imod }

  -- ------- animation: port of src/pokemon_anim.c and the sprite's frame
  -- sequence (src/pokemon_sprite.c TickPokemonSpriteAnim)

  local Anim
  local makeAnim = helpers.loadData and helpers.loadData("lib/platinum_anim.lua")
  if type(makeAnim) == "function" then Anim = makeAnim({ idiv = idiv, imod = imod, i32 = i32 }) end

  local function simulate(face, words)
    -- sprite state the scripts read and write
    local sprite = { x = 0, y = 0, rotZ = 0, pivotX = 0, pivotY = 0, scaleX = 256, scaleY = 256,
      hide = false, frame = 0, xOffset = 0,
      fade = { active = false, init = 0, target = 0, counter = 0, delay = 0, color = 0 },
      blendAlpha = 0, blendColor = 0 }
    -- frame sequence
    local frames = face.frames
    local seq = { active = false, cur = 0, delay = 0, loops = {} }
    for i = 0, 9 do seq.loops[i] = 0 end
    if frames[0].spriteFrame ~= -1 then
      seq.active = true
      sprite.frame = frames[0].spriteFrame
      seq.delay = frames[0].frameDelay
      sprite.xOffset = frames[0].xOffset
    end
    local function tickSeq()
      if not seq.active then return end
      if seq.delay == 0 then
        seq.cur = seq.cur + 1
        local guard = 0
        while seq.cur < 10 and frames[seq.cur].spriteFrame < -1 and guard < 64 do
          guard = guard + 1
          seq.loops[seq.cur] = seq.loops[seq.cur] + 1
          if frames[seq.cur].frameDelay == seq.loops[seq.cur] or frames[seq.cur].frameDelay == 0 then
            seq.loops[seq.cur] = 0
            seq.cur = seq.cur + 1
          else
            seq.cur = frames[seq.cur].spriteFrame * -1 - 2
          end
        end
        if seq.cur >= 10 or frames[seq.cur].spriteFrame == -1 then
          sprite.frame = 0
          seq.active = false
          sprite.xOffset = 0
          return
        end
        sprite.frame = frames[seq.cur].spriteFrame
        seq.delay = frames[seq.cur].frameDelay
        sprite.xOffset = frames[seq.cur].xOffset
      else
        seq.delay = seq.delay - 1
      end
    end
    -- palette fade (PokemonSpriteManager update)
    local function tickFade()
      local f = sprite.fade
      if not f.active then return end
      if f.counter == 0 then
        f.counter = f.delay
        sprite.blendAlpha, sprite.blendColor = f.init, f.color
        if f.init == f.target then f.active = false
        elseif f.init > f.target then f.init = f.init - 1
        else f.init = f.init + 1 end
      else
        f.counter = f.counter - 1
      end
    end

    local anim = (Anim and words) and Anim.new(sprite, words, face.startDelay) or nil
    local ticks = {}
    for _ = 1, 1200 do
      if anim and not anim.completed then
        local ok, err = pcall(anim.step, anim)
        if not ok then
          info("Sprite Styles: Platinum animation stopped early (%s)", tostring(err))
          anim.completed = true
        end
      end
      tickSeq()
      tickFade()
      local blend
      if sprite.blendAlpha > 0 then
        local c = sprite.blendColor
        blend = { r = (c % 32) / 31, g = (floor(c / 32) % 32) / 31, b = (floor(c / 1024) % 32) / 31,
                  k = math.min(16, sprite.blendAlpha) / 16 }
      end
      ticks[#ticks + 1] = {
        frame = (sprite.frame == 1) and 2 or 1,
        x2 = sprite.x + sprite.xOffset, y2 = sprite.y,
        sx = sprite.scaleX / 256, sy = sprite.scaleY / 256,
        rotation = (sprite.rotZ % 65536) * 2 * math.pi / 65536,
        pivot = sprite.pivotX, invisible = sprite.hide == true, blend = blend,
      }
      if not seq.active and not (anim and not anim.completed) and not sprite.fade.active then
        break
      end
    end
    return ticks
  end
  P.simulate = simulate
  P._script = function(num) local r = openRom(); return r and script(r, num) end

  local function same(a, b)
    local ab, bb = a.blend, b.blend
    local blendSame = (ab == nil and bb == nil) or (ab and bb and ab.k == bb.k and ab.r == bb.r
      and ab.g == bb.g and ab.b == bb.b)
    return blendSame and a.frame == b.frame and a.x2 == b.x2 and a.y2 == b.y2 and a.sx == b.sx
      and a.sy == b.sy and a.rotation == b.rotation and a.pivot == b.pivot and a.invisible == b.invisible
  end

  local function stepsFrom(ticks)
    local steps = {}
    for _, t in ipairs(ticks) do
      local last = steps[#steps]
      if last and same(last.state, t) then
        last.ms = last.ms + TICK
      else
        steps[#steps + 1] = { state = t, ms = TICK }
      end
    end
    local out = {}
    for i, s in ipairs(steps) do
      local t = s.state
      local plain = t.x2 == 0 and t.y2 == 0 and t.sx == 1 and t.sy == 1 and t.rotation == 0
        and not t.invisible and not t.blend
      out[i] = { frame = t.frame, ms = s.ms, tf = (not plain) and t or nil }
    end
    return out
  end

  -- ------- public

  function P.available() return openRom() ~= nil end

  local function unionBox(data)
    local x0, y0, x1, y1 = math.huge, math.huge, -1, -1
    for f = 0, 1 do
      for y = 0, SPRITE_H - 1 do
        for x = 0, 79 do
          local _, _, _, a = data:getPixel(f * 80 + x, y)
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

  function P.rec(dex, side, shiny)
    local r = openRom()
    if not r or dex < 1 or dex > 493 then return nil end
    local base = dex * 6
    local male = side == "front" and 3 or 1
    local member = r.gra.member(base + male)
    if not member or member == "" then member = r.gra.member(base + male - 1) end
    local colors = palette(r.gra.member(base + (shiny and 5 or 4)))
      or (shiny and palette(r.gra.member(base + 4)))
    if not colors then return nil end
    local rgba = pixels(member, colors)
    if not rgba then
      warnOnce("decode", "Sprite Styles: a Platinum sprite (#%d) did not decode; GEN 4 may not match this dump.", dex)
      return nil
    end
    local okD, data = pcall(love.image.newImageData, SPRITE_W, SPRITE_H, "rgba8", rgba)
    if not (okD and data) then return nil end
    local box = unionBox(data)
    if not box then return nil end
    local steps
    if option("animate", true) ~= false then
      local faces = spriteData(r, dex)
      local face = faces and faces[side == "front" and 0 or 1]
      if face then
        local okS, ticks = pcall(simulate, face, script(r, face.animation))
        if okS and ticks and #ticks > 1 then steps = stepsFrom(ticks)
        elseif not okS then info("Sprite Styles: Platinum animation for #%d failed (%s)", dex, tostring(ticks)) end
      end
    end
    local image = love.graphics.newImage(data)
    image:setFilter("nearest", "nearest")
    return {
      image = image, cellW = 80, cellH = 80, cols = 2, box = box,
      steps = steps or { { frame = 1, ms = 1000 } }, paused = true,
    }
  end

  -- ------- trainers and battle backgrounds

  local function lazyNarc(r, key, path)
    if r[key] == nil then r[key] = r.narcAt(path) or false end
    return r[key] or nil
  end

  -- Trainer front pic of a Platinum trainer class: trfgra.narc keeps five
  -- members per class (front NCGR, NCLR, NCER, NANR, front_scan NCGR); the
  -- scan member is scrambled like the Pokemon sprites (160x80, two frames).
  -- Returns the first 80x80 frame as ImageData.
  function P.trainer(class)
    local r = openRom()
    local trf = r and lazyNarc(r, "trf", "poketool/trgra/trfgra.narc")
    if not trf or class < 0 or class * 5 + 4 >= trf.count then return nil end
    local colors = palette(trf.member(class * 5 + 1))
    local rgba = colors and pixels(trf.member(class * 5 + 4), colors)
    if not rgba then return nil end
    local okD, sheet = pcall(love.image.newImageData, SPRITE_W, SPRITE_H, "rgba8", rgba)
    if not (okD and sheet) then return nil end
    local out = love.image.newImageData(80, 80)
    out:paste(sheet, 0, 0, 0, 0, 80, 80)
    return out
  end

  -- NCLR -> list of "rgba" strings, every colour of every palette (0-based)
  local function paletteAll(member)
    if not member or member == "" then return nil end
    local s = lz10(member)
    if s:sub(1, 4) ~= "RLCN" then return nil end
    local t = 1 + u16(s, 0x0D)
    if s:sub(t, t + 3) ~= "TTLP" then return nil end
    local size = u32(s, t + 16)
    local dataOff = t + 8 + u32(s, t + 20)
    local n = math.min(floor(size / 2), floor((#s - dataOff + 1) / 2))
    local colors = {}
    for i = 0, n - 1 do
      local c = u16(s, dataOff + i * 2)
      local r, g, b = c % 32, floor(c / 32) % 32, floor(c / 1024) % 32
      colors[i] = char(floor(r * 255 / 31 + 0.5), floor(g * 255 / 31 + 0.5), floor(b * 255 / 31 + 0.5), 255)
    end
    return colors, n
  end

  -- NCGR (character data) -> { bpp, data (1-based string), tiles }
  local function charData(member)
    local s = lz10(member or "")
    if s:sub(1, 4) ~= "RGCN" then return nil end
    local c = 1 + u16(s, 0x0D)
    if s:sub(c, c + 3) ~= "RAHC" then return nil end
    local depth = u32(s, c + 12)
    local bpp = depth == 4 and 8 or 4
    local size = u32(s, c + 24)
    local dataOff = c + 8 + u32(s, c + 28)
    if dataOff + size - 1 > #s then size = #s - dataOff + 1 end
    return { bpp = bpp, data = s:sub(dataOff, dataOff + size - 1), tiles = floor(size / (bpp * 8)) }
  end

  -- NSCR (screen) -> { w, h (pixels), data }
  local function screenData(member)
    local s = lz10(member or "")
    if s:sub(1, 4) ~= "RCSN" then return nil end
    local c = 1 + u16(s, 0x0D)
    if s:sub(c, c + 3) ~= "NRCS" then return nil end
    local w, h = u16(s, c + 8), u16(s, c + 10)
    local size = u32(s, c + 16)
    return { w = w, h = h, data = s:sub(c + 20, c + 19 + size) }
  end

  -- ------- platforms ("terrain" sprites, battle/terrain.c)
  --
  -- battle/graphic/pl_batt_obj.narc (res/graphics/battle/sprites.order):
  -- per terrain a day/evening/night NCLR and a player + enemy NCGR, drawn
  -- with the shared player (128) / enemy (131) NCER.  The sprites end at
  -- (64, 136) for the player and (192, 88) for the enemy.
  local TERRAIN = {  -- [name] = { first palette member, player NCGR member }
    grass = { 1, 127 }, water = { 4, 133 }, path = { 7, 135 }, ice = { 10, 137 },
    rocky = { 13, 139 }, snow = { 16, 141 }, indoors = { 19, 143 }, sand = { 22, 145 },
    mud = { 25, 147 }, cave = { 28, 149 }, puddles = { 31, 151 },
    aaron = { 34, 153 }, bertha = { 37, 155 }, flint = { 40, 157 }, lucian = { 43, 159 },
    cynthia = { 46, 161 }, distortion = { 49, 163 }, tower = { 52, 165 },
  }
  -- background index -> terrain, as the game pairs them
  P.BG_TERRAIN = { [0] = "grass", "water", "path", "grass", "rocky", "snow", "indoors", "indoors",
    "indoors", "cave", "cave", "cave", "aaron", "bertha", "flint", "lucian", "cynthia",
    "distortion", "tower" }
  P.PLATFORM_AT = { player = { 64, 136 }, enemy = { 192, 88 } }

  -- NCER -> cells { { oams = { {x, y, w, h, tile, hflip, vflip, pal} } } },
  -- tile step (1D mapping) or nil for 2D
  local OBJ_W = { [0] = { 8, 16, 32, 64 }, { 16, 32, 32, 64 }, { 8, 8, 16, 32 } }
  local OBJ_H = { [0] = { 8, 16, 32, 64 }, { 8, 8, 16, 32 }, { 16, 32, 32, 64 } }
  local function cellData(member)
    local s = lz10(member or "")
    if s:sub(1, 4) ~= "RECN" then return nil end
    local k = 1 + u16(s, 0x0D)
    if s:sub(k, k + 3) ~= "KBEC" then return nil end
    local count, attr = u16(s, k + 8), u16(s, k + 10)
    local tableStart = k + 8 + u32(s, k + 12)
    local mapping = u32(s, k + 16)
    local entry = attr == 1 and 16 or 8
    local oamBase = tableStart + count * entry
    local cells = {}
    for i = 0, count - 1 do
      local e = tableStart + i * entry
      local n, off = u16(s, e), u32(s, e + 4)
      local oams = {}
      for j = 0, n - 1 do
        local q = oamBase + off + j * 6
        local a0, a1, a2 = u16(s, q), u16(s, q + 2), u16(s, q + 4)
        local shape, size = floor(a0 / 16384) % 4, floor(a1 / 16384) % 4
        local x, y = a1 % 512, a0 % 256
        if x >= 256 then x = x - 512 end
        if y >= 128 then y = y - 256 end
        local affine = floor(a0 / 256) % 2 == 1
        if shape < 3 and (affine or floor(a0 / 512) % 2 == 0) then
          oams[#oams + 1] = { x = x, y = y, w = OBJ_W[shape][size + 1], h = OBJ_H[shape][size + 1],
            tile = a2 % 1024, pal = floor(a2 / 4096),
            hflip = not affine and floor(a1 / 4096) % 2 == 1, vflip = not affine and floor(a1 / 8192) % 2 == 1 }
        end
      end
      cells[i + 1] = { oams = oams }
    end
    return cells, mapping < 4 and 2 ^ mapping or nil
  end

  -- Platform sprite: (ImageData, x0, y0) with (x0, y0) the picture's
  -- top-left corner relative to the sprite's position, or nil.
  --   terrain: P.BG_TERRAIN name; side: "player" | "enemy"; time 0..2
  function P.platform(terrain, side, time)
    local r = openRom()
    local obj = r and lazyNarc(r, "obj", "battle/graphic/pl_batt_obj.narc")
    local t = TERRAIN[terrain]
    if not (obj and t) then return nil end
    local ok, img, x0, y0 = pcall(function()
      local colors = paletteAll(obj.member(t[1] + (time or 0))) or paletteAll(obj.member(t[1]))
      -- grass is listed first, with the shared cell/anim members between
      -- its player (127) and enemy (130) pictures
      local enemyMember = terrain == "grass" and 130 or t[2] + 1
      local chars = charData(obj.member(side == "enemy" and enemyMember or t[2]))
      local cells, step = cellData(obj.member(side == "enemy" and 131 or 128))
      assert(colors and chars and cells and cells[1], "platform data")
      local oams = cells[1].oams
      local ax0, ay0, ax1, ay1 = math.huge, math.huge, -math.huge, -math.huge
      for _, o in ipairs(oams) do
        ax0, ay0 = math.min(ax0, o.x), math.min(ay0, o.y)
        ax1, ay1 = math.max(ax1, o.x + o.w), math.max(ay1, o.y + o.h)
      end
      assert(ax1 > ax0 and ay1 > ay0, "empty platform")
      local out = love.image.newImageData(ax1 - ax0, ay1 - ay0)
      local bpp, cd = chars.bpp, chars.data
      local tileBytes = bpp * 8
      for k = #oams, 1, -1 do
        local o = oams[k]
        local across = o.w / 8
        for py = 0, o.h - 1 do
          for px = 0, o.w - 1 do
            local sx = o.hflip and o.w - 1 - px or px
            local sy = o.vflip and o.h - 1 - py or py
            local tile
            if step then
              tile = o.tile * step + floor(sy / 8) * across + floor(sx / 8)
            else
              tile = o.tile + floor(sy / 8) * 32 + floor(sx / 8)
            end
            local base = tile * tileBytes
            local idx
            if bpp == 4 then
              local b = byte(cd, base + (sy % 8) * 4 + floor((sx % 8) / 2) + 1) or 0
              idx = (sx % 2 == 0) and b % 16 or floor(b / 16)
              if idx ~= 0 then idx = idx + o.pal * 16 end
            else
              idx = byte(cd, base + (sy % 8) * 8 + sx % 8 + 1) or 0
            end
            local c = idx ~= 0 and (colors[idx] or colors[idx % 16])
            if c then
              local cr, cg, cb = byte(c, 1, 3)
              out:setPixel(o.x - ax0 + px, o.y - ay0 + py, cr / 255, cg / 255, cb / 255, 1)
            end
          end
        end
      end
      return out, ax0, ay0
    end)
    if not ok then
      warnOnce("platform", "Sprite Styles: a Platinum platform did not decode (%s).", tostring(img))
      return nil
    end
    return img, x0, y0
  end

  -- Platinum battle background `index` (BACKGROUND_PLAIN = 0 ...) at
  -- time 0 day / 1 evening / 2 night, as a 256x192 ImageData.
  -- pl_batt_bg.narc: tiles member 3 + index, the shared tilemap member 2,
  -- palettes member 172 + index * 3 + time (battle_main.c).
  function P.background(index, time)
    local r = openRom()
    local bg = r and lazyNarc(r, "bg", "battle/graphic/pl_batt_bg.narc")
    if not bg or index < 0 or index > 22 then return nil end
    local chars = charData(bg.member(3 + index))
    local screen = screenData(bg.member(2))
    local colors = paletteAll(bg.member(172 + index * 3 + (time or 0)))
      or paletteAll(bg.member(172 + index * 3))
    if not (chars and screen and colors) then
      warnOnce("bg", "Sprite Styles: a Platinum battle background did not decode; GEN 4 backgrounds may not match this dump.")
      return nil
    end
    local W, H = 256, 192
    local out = love.image.newImageData(W, H)
    local tw = floor(screen.w / 8)
    local data, cd, bpp = screen.data, chars.data, chars.bpp
    local tileBytes = bpp * 8
    for ty = 0, floor(math.min(H, screen.h) / 8) - 1 do
      for tx = 0, floor(math.min(W, screen.w) / 8) - 1 do
        -- maps wider than 256 are stored as 32x32-tile screen blocks
        local e = tw > 32 and u16(data, 1 + (floor(tx / 32) * 1024 + ty * 32 + tx % 32) * 2)
          or u16(data, 1 + (ty * tw + tx) * 2)
        local tile, hflip, vflip, pal = e % 1024, floor(e / 1024) % 2 == 1, floor(e / 2048) % 2 == 1, floor(e / 4096)
        if tile < chars.tiles then
          local base = tile * tileBytes
          for py = 0, 7 do
            for px = 0, 7 do
              local sx, sy = hflip and 7 - px or px, vflip and 7 - py or py
              local idx
              if bpp == 4 then
                local b = byte(cd, base + sy * 4 + floor(sx / 2) + 1) or 0
                idx = (sx % 2 == 0) and b % 16 or floor(b / 16)
                idx = idx + pal * 16
              else
                idx = byte(cd, base + sy * 8 + sx + 1) or 0
              end
              local c = colors[idx] or colors[idx % 16]
              if c then
                local cr, cg, cb = byte(c, 1, 3)
                out:setPixel(tx * 8 + px, ty * 8 + py, cr / 255, cg / 255, cb / 255, 1)
              end
            end
          end
        end
      end
    end
    return out
  end

  return P
end
