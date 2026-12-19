-- Sprite Styles: a small Nitro 3D reader and software renderer.
--
-- Reads NSBMD models (MDL0 + TEX0, as written by the Nitro SDK's G3D
-- converter), decodes their textures (all seven DS texture formats), runs
-- each model's render commands and display lists into world-space
-- triangles, and rasterises them with a perspective camera.  Used to draw
-- the Black/White battle scenes once; plain Lua (LuaJIT's bit library),
-- no love dependency.
--
-- Layouts follow the public G3D documentation, GBATEK and apicula's
-- reader (MIT).

local bit = bit or require("bit")
local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local byte, floor, sqrt = string.byte, math.floor, math.sqrt
local min, max = math.min, math.max

local N = {}

-- ------- bytes (1-based offsets into Lua strings)

local function u8(s, o) return byte(s, o) or 0 end
local function u16(s, o)
  local a, b = byte(s, o, o + 1)
  return (a or 0) + (b or 0) * 256
end
local function u32(s, o)
  local a, b, c, d = byte(s, o, o + 3)
  return (a or 0) + (b or 0) * 256 + (c or 0) * 65536 + (d or 0) * 16777216
end
local function s16(s, o)
  local v = u16(s, o)
  if v >= 32768 then v = v - 65536 end
  return v
end
local function s32(s, o)
  local v = u32(s, o)
  if v >= 2147483648 then v = v - 4294967296 end
  return v
end
local function fx16(s, o) return s16(s, o) / 4096 end
local function fx32(s, o) return s32(s, o) / 4096 end
local function sx(v, bits)  -- sign-extend the low `bits` bits
  local m = 2 ^ bits
  v = v % m
  if v >= m / 2 then v = v - m end
  return v
end
N.u8, N.u16, N.u32, N.s32 = u8, u16, u32, s32

-- ------- NARC

function N.narc(s)
  assert(s:sub(1, 4) == "NARC", "not a NARC")
  local o = 1 + u16(s, 13)
  assert(s:sub(o, o + 3) == "BTAF", "no BTAF")
  local count = u16(s, o + 8)
  local fat = o + 12
  local btnf = o + u32(s, o + 4)
  local gmif = btnf + u32(s, btnf + 4)
  local data = gmif + 8
  local narc = { count = count }
  function narc.member(i)
    if i < 0 or i >= count then return nil end
    local a, b = u32(s, fat + i * 8), u32(s, fat + i * 8 + 4)
    return s:sub(data + a, data + b - 1)
  end
  return narc
end

-- ------- dictionaries (NNSG3dResDict)

-- returns { {name=, at=entry data offset (1-based)}, ... } in index order
local function dict(s, o)
  local count = u8(s, o + 1)
  local entry = o + u16(s, o + 6)
  local unit = u16(s, entry)
  local names = entry + u16(s, entry + 2)
  local out = {}
  for i = 0, count - 1 do
    local name = s:sub(names + i * 16, names + i * 16 + 15):gsub("%z.*$", "")
    out[i + 1] = { name = name, at = entry + 4 + i * unit, index = i }
  end
  return out
end
N.dict = dict

-- ------- matrices (row-major 4x4 as flat 16-tables, column vectors)

local function ident()
  return { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 }
end
local function mul(a, b)
  local r = {}
  for i = 0, 3 do
    local a0, a1, a2, a3 = a[i * 4 + 1], a[i * 4 + 2], a[i * 4 + 3], a[i * 4 + 4]
    for j = 1, 4 do
      r[i * 4 + j] = a0 * b[j] + a1 * b[4 + j] + a2 * b[8 + j] + a3 * b[12 + j]
    end
  end
  return r
end
local function xform(m, x, y, z)
  return m[1] * x + m[2] * y + m[3] * z + m[4],
         m[5] * x + m[6] * y + m[7] * z + m[8],
         m[9] * x + m[10] * y + m[11] * z + m[12]
end
N.ident, N.mul, N.xform = ident, mul, xform

-- ------- TEX0

local function rgb555(c)
  local r, g, b = c % 32, floor(c / 32) % 32, floor(c / 1024) % 32
  return r * 255 / 31, g * 255 / 31, b * 255 / 31
end

local function parseTex0(s, t)
  local tex = { textures = {}, palettes = {}, byName = {}, palByName = {} }
  local texDict = t + u16(s, t + 0x0E)
  local texData = t + u32(s, t + 0x14)
  local cmpData = t + u32(s, t + 0x24)
  local cmpIdx = t + u32(s, t + 0x28)
  local palDict = t + u32(s, t + 0x34)
  local palData = t + u32(s, t + 0x38)
  local palEnd = t + u32(s, t + 4)
  for _, e in ipairs(dict(s, texDict)) do
    local p = u32(s, e.at)
    local fmt = band(rshift(p, 26), 7)
    local item = {
      name = e.name, param = p, format = fmt,
      w = lshift(8, band(rshift(p, 20), 7)), h = lshift(8, band(rshift(p, 23), 7)),
      color0 = band(rshift(p, 29), 1) == 1,
      offset = band(p, 0xFFFF) * 8,
    }
    if fmt == 5 then
      item.data = cmpData + item.offset
      item.idx = cmpIdx + item.offset / 2
    else
      item.data = texData + item.offset
    end
    tex.textures[#tex.textures + 1] = item
    tex.byName[e.name] = item
  end
  local pals = dict(s, palDict)
  for i, e in ipairs(pals) do
    local off = u16(s, e.at) * 8
    local item = { name = e.name, at = palData + off }
    tex.palettes[i] = item
    tex.palByName[e.name] = item
  end
  -- palette sizes: up to the next palette (or the end of the block)
  local starts = {}
  for _, p in ipairs(tex.palettes) do starts[#starts + 1] = p.at end
  table.sort(starts)
  for _, p in ipairs(tex.palettes) do
    local stop = palEnd
    for _, a in ipairs(starts) do if a > p.at then stop = a; break end end
    p.count = floor((stop - p.at) / 2)
  end
  return tex
end

-- Decode texture `item` with palette `pal` (may be nil for direct colour)
-- -> { w, h, px = { [i] = {r, g, b, a} } with a in 0..1 }
local function decodeTexture(s, item, pal)
  local w, h, fmt = item.w, item.h, item.format
  local px = {}
  local function color(i)
    if not pal or i >= (pal.count or 256) then return 0, 0, 0 end
    return rgb555(u16(s, pal.at + i * 2))
  end
  local d = item.data
  if fmt == 7 then
    for i = 0, w * h - 1 do
      local c = u16(s, d + i * 2)
      local r, g, b = rgb555(c)
      px[i] = { r, g, b, c >= 32768 and 1 or 0 }
    end
  elseif fmt == 2 or fmt == 3 or fmt == 4 then
    local bpp = fmt == 2 and 2 or (fmt == 3 and 4 or 8)
    local per = 8 / bpp
    local mask = 2 ^ bpp
    for i = 0, w * h - 1 do
      local b = u8(s, d + floor(i / per))
      local v = floor(b / 2 ^ ((i % per) * bpp)) % mask
      local r, g, bl = color(v)
      px[i] = { r, g, bl, (v == 0 and item.color0) and 0 or 1 }
    end
  elseif fmt == 1 or fmt == 6 then
    -- A3I5 / A5I3
    local ib = fmt == 1 and 32 or 8
    local amax = fmt == 1 and 7 or 31
    for i = 0, w * h - 1 do
      local b = u8(s, d + i)
      local v, a = b % ib, floor(b / ib)
      local r, g, bl = color(v)
      local alpha = fmt == 1 and (a * 4 + floor(a / 2)) / 31 or a / 31
      px[i] = { r, g, bl, alpha }
    end
  elseif fmt == 5 then
    -- 4x4 compressed: per block 4 bytes of 2-bit texels + a 16-bit index
    local bw = w / 4
    for by = 0, h / 4 - 1 do
      for bx = 0, bw - 1 do
        local blk = by * bw + bx
        local bits = u32(s, d + blk * 4)
        local ix = u16(s, item.idx + blk * 2)
        local base = (ix % 16384) * 2
        local mode = floor(ix / 16384)
        local c = {}
        for k = 0, 3 do
          local r, g, b = color(base + k)
          c[k] = { r, g, b, 1 }
        end
        if mode == 0 then
          c[3] = { 0, 0, 0, 0 }
        elseif mode == 1 then
          c[2] = { (c[0][1] + c[1][1]) / 2, (c[0][2] + c[1][2]) / 2, (c[0][3] + c[1][3]) / 2, 1 }
          c[3] = { 0, 0, 0, 0 }
        elseif mode == 3 then
          c[2] = { (c[0][1] * 5 + c[1][1] * 3) / 8, (c[0][2] * 5 + c[1][2] * 3) / 8, (c[0][3] * 5 + c[1][3] * 3) / 8, 1 }
          c[3] = { (c[0][1] * 3 + c[1][1] * 5) / 8, (c[0][2] * 3 + c[1][2] * 5) / 8, (c[0][3] * 3 + c[1][3] * 5) / 8, 1 }
        end
        for yy = 0, 3 do
          for xx = 0, 3 do
            local v = floor(bits / 2 ^ ((yy * 4 + xx) * 2)) % 4
            px[(by * 4 + yy) * w + bx * 4 + xx] = c[v]
          end
        end
      end
    end
  else
    for i = 0, w * h - 1 do px[i] = { 255, 0, 255, 1 } end
  end
  return { w = w, h = h, px = px, name = item.name, format = fmt }
end
N.decodeTexture = decodeTexture

-- ------- MDL0

local function nodeMatrix(s, o)
  local flag = u16(s, o)
  local m0 = fx16(s, o + 2)
  local p = o + 4
  local tx, ty, tz = 0, 0, 0
  if band(flag, 1) == 0 then
    tx, ty, tz = fx32(s, p), fx32(s, p + 4), fx32(s, p + 8)
    p = p + 12
  end
  local r = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
  if band(flag, 2) == 0 and band(flag, 8) == 0 then
    r = { m0 }
    for k = 0, 7 do r[k + 2] = fx16(s, p + k * 2) end
    p = p + 16
  elseif band(flag, 8) ~= 0 then
    local a, b = fx16(s, p), fx16(s, p + 2)
    p = p + 4
    local sel = band(rshift(flag, 4), 15)
    local neg = band(rshift(flag, 8), 15)
    local one = band(neg, 1) ~= 0 and -1 or 1
    local c = band(neg, 2) ~= 0 and -b or b
    local dd = band(neg, 4) ~= 0 and -a or a
    local tbl = {
      [0] = { one, 0, 0, 0, a, b, 0, c, dd },
      [1] = { 0, one, 0, a, 0, b, c, 0, dd },
      [2] = { 0, 0, one, a, b, 0, c, dd, 0 },
      [3] = { 0, a, b, one, 0, 0, 0, c, dd },
      [4] = { a, 0, b, 0, one, 0, c, 0, dd },
      [5] = { a, b, 0, 0, 0, one, c, dd, 0 },
      [6] = { 0, a, b, 0, c, dd, one, 0, 0 },
      [7] = { a, 0, b, c, 0, dd, 0, one, 0 },
      [8] = { a, b, 0, c, dd, 0, 0, 0, one },
    }
    r = tbl[sel] or r
  end
  local sxv, syv, szv = 1, 1, 1
  if band(flag, 4) == 0 then
    sxv, syv, szv = fx32(s, p), fx32(s, p + 4), fx32(s, p + 8)
  end
  -- T * R * S; the stored 3x3 is row-major as the DS loads it (vectors
  -- multiply from the left on the DS: v' = v * M), so transpose here
  return {
    r[1] * sxv, r[4] * syv, r[7] * szv, tx,
    r[2] * sxv, r[5] * syv, r[8] * szv, ty,
    r[3] * sxv, r[6] * syv, r[9] * szv, tz,
    0, 0, 0, 1,
  }, flag
end

local function parseMaterial(s, o, name)
  local m = { name = name }
  m.diffAmb = u32(s, o + 4)
  m.specEmi = u32(s, o + 8)
  m.polyAttr = u32(s, o + 12)
  m.texParam = u32(s, o + 20)
  m.flag = u16(s, o + 30)
  m.origW, m.origH = u16(s, o + 32), u16(s, o + 34)
  m.magW, m.magH = fx32(s, o + 36), fx32(s, o + 40)
  local p = o + 44
  m.tsS, m.tsT, m.ttS, m.ttT = 1, 1, 0, 0
  if band(m.flag, 1) ~= 0 then
    if band(m.flag, 2) == 0 then m.tsS, m.tsT = fx32(s, p), fx32(s, p + 4); p = p + 8 end
    if band(m.flag, 4) == 0 then p = p + 4 end
    if band(m.flag, 8) == 0 then m.ttS, m.ttT = fx32(s, p), fx32(s, p + 4); p = p + 8 end
  end
  local da = m.diffAmb
  m.diffuse = { rgb555(da % 32768) }
  m.setVtxColor = band(da, 0x8000) ~= 0
  m.ambient = { rgb555(rshift(da, 16) % 32768) }
  m.specular = { rgb555(m.specEmi % 32768) }
  m.emission = { rgb555(rshift(m.specEmi, 16) % 32768) }
  m.alpha = band(rshift(m.polyAttr, 16), 31)
  m.lights = band(m.polyAttr, 15)
  m.polyMode = band(rshift(m.polyAttr, 4), 3)
  m.back = band(m.polyAttr, 0x40) ~= 0
  m.front = band(m.polyAttr, 0x80) ~= 0
  return m
end

local function parseModel(s, o, name)
  local model = { name = name }
  local ofsSbc, ofsMat, ofsShp = u32(s, o + 4), u32(s, o + 8), u32(s, o + 12)
  local info = o + 20
  model.posScale = fx32(s, info + 8)
  model.numNode, model.numMat, model.numShp = u8(s, info + 3), u8(s, info + 4), u8(s, info + 5)
  model.box = { fx16(s, info + 20), fx16(s, info + 22), fx16(s, info + 24),
                fx16(s, info + 26), fx16(s, info + 28), fx16(s, info + 30) }
  -- nodes
  local nodes = {}
  local nd = o + 0x40
  for _, e in ipairs(dict(s, nd)) do
    local m, flag = nodeMatrix(s, nd + u32(s, e.at))
    nodes[e.index] = { name = e.name, m = m, flag = flag }
  end
  model.nodes = nodes
  -- materials and their texture / palette names
  local mt = o + ofsMat
  local texList, palList = mt + u16(s, mt), mt + u16(s, mt + 2)
  local mats = {}
  for _, e in ipairs(dict(s, mt + 4)) do
    mats[e.index] = parseMaterial(s, mt + u32(s, e.at), e.name)
  end
  for _, e in ipairs(dict(s, texList)) do
    local list, n = mt + u16(s, e.at), u8(s, e.at + 2)
    for k = 0, n - 1 do
      local mi = u8(s, list + k)
      if mats[mi] then mats[mi].texName = e.name end
    end
  end
  for _, e in ipairs(dict(s, palList)) do
    local list, n = mt + u16(s, e.at), u8(s, e.at + 2)
    for k = 0, n - 1 do
      local mi = u8(s, list + k)
      if mats[mi] then mats[mi].palName = e.name end
    end
  end
  model.materials = mats
  -- shapes
  local sh = o + ofsShp
  local shapes = {}
  for _, e in ipairs(dict(s, sh)) do
    local so = sh + u32(s, e.at)
    shapes[e.index] = { name = e.name, dl = so + u32(s, so + 8), size = u32(s, so + 12) }
  end
  model.shapes = shapes
  -- render commands
  model.sbc = o + ofsSbc
  model.sbcEnd = o + ofsMat
  return model
end

-- NSBTX (BTX0): a texture file on its own -> tex (as bmd.tex), its string
function N.parseBTX(s)
  assert(s:sub(1, 4) == "BTX0", "not an NSBTX")
  local b = 1 + u32(s, 17)
  assert(s:sub(b, b + 3) == "TEX0", "no TEX0")
  local tex = parseTex0(s, b)
  tex.s = s
  return tex
end

function N.parseBMD(s)
  assert(s:sub(1, 4) == "BMD0", "not an NSBMD")
  local nblocks = u16(s, 15)
  local out = { models = {} }
  for i = 0, nblocks - 1 do
    local b = 1 + u32(s, 17 + i * 4)
    local stamp = s:sub(b, b + 3)
    if stamp == "MDL0" then
      for _, e in ipairs(dict(s, b + 8)) do
        out.models[#out.models + 1] = parseModel(s, b + u32(s, e.at), e.name)
      end
    elseif stamp == "TEX0" then
      out.tex = parseTex0(s, b)
      out.tex.s = s
    end
  end
  out.s = s
  return out
end

-- ------- geometry: render commands + display lists -> triangles

local PARAMS = {
  [0x00] = 0, [0x10] = 1, [0x11] = 0, [0x12] = 1, [0x13] = 1, [0x14] = 1, [0x15] = 0,
  [0x16] = 16, [0x17] = 12, [0x18] = 16, [0x19] = 12, [0x1A] = 9, [0x1B] = 3, [0x1C] = 3,
  [0x20] = 1, [0x21] = 1, [0x22] = 1, [0x23] = 2, [0x24] = 1, [0x25] = 1, [0x26] = 1,
  [0x27] = 1, [0x28] = 1, [0x29] = 1, [0x2A] = 1, [0x2B] = 1,
  [0x30] = 1, [0x31] = 1, [0x32] = 1, [0x33] = 1, [0x34] = 32,
  [0x40] = 1, [0x41] = 0, [0x50] = 1, [0x60] = 1, [0x70] = 3, [0x71] = 2, [0x72] = 1,
}

-- default battle lighting (overridable): one white light from above-front
N.light = { dir = { 0.0, -0.6, -0.8 }, color = { 255, 255, 255 } }

local function runDL(s, dl, size, ctx, emit)
  local p, stop = dl, dl + size
  local mtx = ctx.mtx
  local stack = ctx.stack
  local vx, vy, vz = 0, 0, 0
  local cr, cg, cb = ctx.r, ctx.g, ctx.b
  local tu, tv = 0, 0
  local prim, verts = 0, {}
  local function vertex()
    -- the converter stored positions divided by posScale (model space)
    local sc = ctx.posScale
    local wx, wy, wz = xform(mtx, vx * sc, vy * sc, vz * sc)
    verts[#verts + 1] = { wx, wy, wz, tu, tv, cr, cg, cb }
    local n = #verts
    if prim == 0 and n == 3 then
      emit(verts[1], verts[2], verts[3]); verts = {}
    elseif prim == 1 and n == 4 then
      emit(verts[1], verts[2], verts[3]); emit(verts[1], verts[3], verts[4]); verts = {}
    elseif prim == 2 and n >= 3 then
      if n % 2 == 1 then emit(verts[n - 2], verts[n - 1], verts[n])
      else emit(verts[n - 1], verts[n - 2], verts[n]) end
    elseif prim == 3 and n >= 4 and n % 2 == 0 then
      emit(verts[n - 3], verts[n - 2], verts[n]); emit(verts[n - 3], verts[n], verts[n - 1])
    end
  end
  while p + 4 <= stop do
    local ops = { u8(s, p), u8(s, p + 1), u8(s, p + 2), u8(s, p + 3) }
    p = p + 4
    for k = 1, 4 do
      local op = ops[k]
      local n = PARAMS[op] or 0
      local a = p
      p = p + n * 4
      if op == 0x14 then
        local m = stack[u32(s, a) % 32]
        if m then mtx = m end
      elseif op == 0x13 then
        stack[u32(s, a) % 32] = mtx
      elseif op == 0x15 then
        mtx = ident()
      elseif op == 0x1B then
        mtx = mul(mtx, { fx32(s, a), 0, 0, 0, 0, fx32(s, a + 4), 0, 0, 0, 0, fx32(s, a + 8), 0, 0, 0, 0, 1 })
      elseif op == 0x1C then
        mtx = mul(mtx, { 1, 0, 0, fx32(s, a), 0, 1, 0, fx32(s, a + 4), 0, 0, 1, fx32(s, a + 8), 0, 0, 0, 1 })
      elseif op == 0x20 then
        cr, cg, cb = rgb555(u32(s, a))
      elseif op == 0x21 then
        local v = u32(s, a)
        local nx, ny, nz = sx(v, 10) / 512, sx(rshift(v, 10), 10) / 512, sx(rshift(v, 20), 10) / 512
        -- rotate by the current matrix (no translation)
        local mx = mtx[1] * nx + mtx[2] * ny + mtx[3] * nz
        local my = mtx[5] * nx + mtx[6] * ny + mtx[7] * nz
        local mz = mtx[9] * nx + mtx[10] * ny + mtx[11] * nz
        local l = sqrt(mx * mx + my * my + mz * mz)
        if l > 0 then mx, my, mz = mx / l, my / l, mz / l end
        local mat = ctx.mat
        if mat and mat.lights > 0 then
          local L = N.light
          local d = -(L.dir[1] * mx + L.dir[2] * my + L.dir[3] * mz)
          if d < 0 then d = 0 end
          local c = {}
          for i = 1, 3 do
            c[i] = mat.emission[i] + mat.ambient[i] * L.color[i] / 255
              + mat.diffuse[i] * d * L.color[i] / 255
            if c[i] > 255 then c[i] = 255 end
          end
          cr, cg, cb = c[1], c[2], c[3]
        end
      elseif op == 0x22 then
        local v = u32(s, a)
        tu, tv = sx(v, 16) / 16, sx(rshift(v, 16), 16) / 16
      elseif op == 0x23 then
        local v1, v2 = u32(s, a), u32(s, a + 4)
        vx, vy, vz = sx(v1, 16) / 4096, sx(rshift(v1, 16), 16) / 4096, sx(v2, 16) / 4096
        vertex()
      elseif op == 0x24 then
        local v = u32(s, a)
        vx, vy, vz = sx(v, 10) / 64, sx(rshift(v, 10), 10) / 64, sx(rshift(v, 20), 10) / 64
        vertex()
      elseif op == 0x25 then
        local v = u32(s, a)
        vx, vy = sx(v, 16) / 4096, sx(rshift(v, 16), 16) / 4096
        vertex()
      elseif op == 0x26 then
        local v = u32(s, a)
        vx, vz = sx(v, 16) / 4096, sx(rshift(v, 16), 16) / 4096
        vertex()
      elseif op == 0x27 then
        local v = u32(s, a)
        vy, vz = sx(v, 16) / 4096, sx(rshift(v, 16), 16) / 4096
        vertex()
      elseif op == 0x28 then
        local v = u32(s, a)
        vx = vx + sx(v, 10) / 4096
        vy = vy + sx(rshift(v, 10), 10) / 4096
        vz = vz + sx(rshift(v, 20), 10) / 4096
        vertex()
      elseif op == 0x40 then
        prim = u32(s, a) % 4
        verts = {}
      elseif op == 0x41 then
        verts = {}
      end
    end
  end
  ctx.r, ctx.g, ctx.b = cr, cg, cb
end

-- Model -> triangle list: { {v1, v2, v3, mat = material}, ... }; each
-- vertex { x, y, z, u, v, r, g, b } in world units (u, v in texels).
-- `nodeMatrices` (optional) replaces node transforms (animation frames).
function N.triangles(bmd, model, nodeMatrices)
  local s = bmd.s
  local tris = {}
  local cur = ident()
  local stack = {}
  local ctx = { stack = stack, posScale = model.posScale, r = 255, g = 255, b = 255 }
  local visible = {}
  local p, stop = model.sbc, model.sbcEnd
  local function nodeM(id)
    local m = nodeMatrices and nodeMatrices[id]
    if m then return m end
    return model.nodes[id] and model.nodes[id].m or ident()
  end
  while p < stop do
    local op = u8(s, p)
    local c = op % 32
    if c == 0x01 then break
    elseif c == 0x00 then p = p + 1
    elseif c == 0x02 then
      visible[u8(s, p + 1)] = u8(s, p + 2) == 1
      p = p + 3
    elseif c == 0x03 then
      cur = stack[u8(s, p + 1)] or cur
      p = p + 2
    elseif c == 0x04 then
      local mat = model.materials[u8(s, p + 1)]
      ctx.mat = mat
      if mat then
        if mat.setVtxColor then ctx.r, ctx.g, ctx.b = mat.diffuse[1], mat.diffuse[2], mat.diffuse[3]
        else ctx.r, ctx.g, ctx.b = 255, 255, 255 end
      end
      p = p + 2
    elseif c == 0x05 then
      local shp = model.shapes[u8(s, p + 1)]
      if shp then
        ctx.mtx = cur
        local mat = ctx.mat
        runDL(s, shp.dl, shp.size, ctx, function(a, b, cc)
          tris[#tris + 1] = { a, b, cc, mat = mat }
        end)
      end
      p = p + 2
    elseif c == 0x06 then
      local node = u8(s, p + 1)
      local q = p + 4
      local dest, src
      if op == 0x26 or op == 0x66 then dest = u8(s, q); q = q + 1 end
      if op == 0x46 or op == 0x66 then src = u8(s, q); q = q + 1 end
      if src then cur = stack[src] or cur end
      cur = mul(cur, nodeM(node))
      if dest then stack[dest] = cur end
      p = q
    elseif c == 0x07 or c == 0x08 then
      p = p + 2 + ((op == 0x27 or op == 0x47) and 1 or 0) + (op == 0x67 and 2 or 0)
    elseif c == 0x09 then
      local n = u8(s, p + 2)
      p = p + 3 + n * 3
    elseif c == 0x0A then
      p = p + 9
    elseif c == 0x0B then
      p = p + 1
    elseif c == 0x0C or c == 0x0D then
      p = p + 3
    else
      p = p + 1
    end
  end
  return tris
end

-- texture of a material, decoded once per cache; `tex` is the model's own
-- TEX0 or a separate NSBTX (N.parseBTX)
function N.materialTexture(bmd, mat, cache, tex)
  tex = tex or bmd.tex
  if not (mat and mat.texName and tex) then return nil end
  local key = mat.texName .. "/" .. tostring(mat.palName)
  if cache[key] ~= nil then return cache[key] or nil end
  local item = tex.byName[mat.texName]
  local pal = mat.palName and tex.palByName[mat.palName]
  local t = item and decodeTexture(tex.s or bmd.s, item, pal) or false
  cache[key] = t
  return t or nil
end

-- ------- camera and rasteriser

-- camera = { eye = {x,y,z}, at = {x,y,z}, up = {0,1,0}, fovy (degrees),
--            near, far }; viewport W x H; returns a framebuffer
--   fb = { w, h, r = {}, g = {}, b = {}, z = {} } (0-based i = y*w + x)
function N.newFrame(W, H, r, g, b)
  local fb = { w = W, h = H, r = {}, g = {}, b = {}, z = {}, a = {} }
  for i = 0, W * H - 1 do
    fb.r[i], fb.g[i], fb.b[i], fb.z[i], fb.a[i] = r or 0, g or 0, b or 0, 0, 0
  end
  return fb
end

local function viewProj(cam, W, H)
  local ex, ey, ez = cam.eye[1], cam.eye[2], cam.eye[3]
  local fx, fy, fz = cam.at[1] - ex, cam.at[2] - ey, cam.at[3] - ez
  local l = sqrt(fx * fx + fy * fy + fz * fz)
  fx, fy, fz = fx / l, fy / l, fz / l
  local up = cam.up or { 0, 1, 0 }
  -- s = f x up
  local sxv, syv, szv = fy * up[3] - fz * up[2], fz * up[1] - fx * up[3], fx * up[2] - fy * up[1]
  l = sqrt(sxv * sxv + syv * syv + szv * szv)
  sxv, syv, szv = sxv / l, syv / l, szv / l
  -- u = s x f
  local ux, uy, uz = syv * fz - szv * fy, szv * fx - sxv * fz, sxv * fy - syv * fx
  local view = {
    sxv, syv, szv, -(sxv * ex + syv * ey + szv * ez),
    ux, uy, uz, -(ux * ex + uy * ey + uz * ez),
    -fx, -fy, -fz, (fx * ex + fy * ey + fz * ez),
    0, 0, 0, 1,
  }
  local f = 1 / math.tan(math.rad(cam.fovy) / 2)
  local aspect = cam.aspect or (W / H)
  local n, fr = cam.near or 0.1, cam.far or 1000
  local proj = {
    f / aspect, 0, 0, 0,
    0, f, 0, 0,
    0, 0, (fr + n) / (n - fr), 2 * fr * n / (n - fr),
    0, 0, -1, 0,
  }
  return mul(proj, view)
end
N.viewProj = viewProj

local function sampler(tex, mat)
  local w, h, px = tex.w, tex.h, tex.px
  local tp = mat.texParam
  local repS, repT = band(tp, 0x10000) ~= 0, band(tp, 0x20000) ~= 0
  local flipS, flipT = band(tp, 0x40000) ~= 0, band(tp, 0x80000) ~= 0
  local function wrap(c, size, rep, flip)
    if not rep then
      if c < 0 then return 0 end
      if c >= size then return size - 1 end
      return c
    end
    if flip then
      local period = size * 2
      c = c % period
      if c >= size then c = period - 1 - c end
      return c
    end
    return c % size
  end
  local useMtx = band(mat.flag, 1) ~= 0
  local ss, st, ts, tt = mat.tsS, mat.tsT, mat.ttS * w, mat.ttT * h
  return function(u, v)
    if useMtx then u, v = u * ss + ts, v * st + tt end
    local x = wrap(floor(u), w, repS, flipS)
    local y = wrap(floor(v), h, repT, flipT)
    return px[y * w + x]
  end
end

-- draw triangles into fb; `textures(mat)` returns a decoded texture or nil
-- cam.window = { sw, sh, ox, oy }: project as for an sw x sh screen whose
-- top-left corner sits at (ox, oy) in the (larger) frame
function N.draw(fb, tris, cam, textures)
  local W, H = fb.w, fb.h
  local win = cam.window or { sw = W, sh = H, ox = 0, oy = 0 }
  local SW, SH, OX, OY = win.sw, win.sh, win.ox, win.oy
  local vp = viewProj(cam, SW, SH)
  local fr, fg, fbb, fz, fa = fb.r, fb.g, fb.b, fb.z, fb.a
  local function project(v)
    local x, y, z = v[1], v[2], v[3]
    local cx = vp[1] * x + vp[2] * y + vp[3] * z + vp[4]
    local cy = vp[5] * x + vp[6] * y + vp[7] * z + vp[8]
    local cz = vp[9] * x + vp[10] * y + vp[11] * z + vp[12]
    local cw = vp[13] * x + vp[14] * y + vp[15] * z + vp[16]
    return { cx, cy, cz, cw, v[4], v[5], v[6], v[7], v[8] }
  end
  local function lerp(a, b, t)
    local o = {}
    for i = 1, 9 do o[i] = a[i] + (b[i] - a[i]) * t end
    return o
  end
  -- clip a polygon against w > near (z > -w)
  local function clip(poly)
    local out = {}
    local n = #poly
    for i = 1, n do
      local a, b = poly[i], poly[i % n + 1]
      local da, db = a[3] + a[4], b[3] + b[4]
      if da >= 0 then out[#out + 1] = a end
      if (da >= 0) ~= (db >= 0) then out[#out + 1] = lerp(a, b, da / (da - db)) end
    end
    return out
  end
  -- winding as seen on screen: counter-clockwise (y up) = front, as in
  -- OpenGL, which the G3D exporters follow
  N.frontIsCCW = N.frontIsCCW ~= false
  local function raster(a, b, c, tex, smp, alpha, translucent, front, back)
    -- screen coords
    local P = {}
    for i, v in ipairs({ a, b, c }) do
      local iw = 1 / v[4]
      P[i] = { (v[1] * iw * 0.5 + 0.5) * SW + OX, (0.5 - v[2] * iw * 0.5) * SH + OY, iw,
               v[5] * iw, v[6] * iw, v[7] * iw, v[8] * iw, v[9] * iw }
    end
    local x0 = max(0, floor(min(P[1][1], P[2][1], P[3][1])))
    local x1 = min(W - 1, floor(max(P[1][1], P[2][1], P[3][1])))
    local y0 = max(0, floor(min(P[1][2], P[2][2], P[3][2])))
    local y1 = min(H - 1, floor(max(P[1][2], P[2][2], P[3][2])))
    if x0 > x1 or y0 > y1 then return end
    local ax, ay, bx, by, cx, cy = P[1][1], P[1][2], P[2][1], P[2][2], P[3][1], P[3][2]
    local area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
    if area == 0 then return end
    -- pixel y runs down: a counter-clockwise triangle has area < 0 here
    local isFront = (area < 0) == N.frontIsCCW
    if (isFront and not front) or ((not isFront) and not back) then return end
    local inv = 1 / area
    for y = y0, y1 do
      local py = y + 0.5
      for x = x0, x1 do
        local px = x + 0.5
        local w0 = ((bx - px) * (cy - py) - (by - py) * (cx - px)) * inv
        local w1 = ((cx - px) * (ay - py) - (cy - py) * (ax - px)) * inv
        local w2 = 1 - w0 - w1
        if w0 >= 0 and w1 >= 0 and w2 >= 0 then
          local iw = w0 * P[1][3] + w1 * P[2][3] + w2 * P[3][3]
          local i = y * W + x
          if iw > fz[i] then
            local wv = 1 / iw
            local r = (w0 * P[1][6] + w1 * P[2][6] + w2 * P[3][6]) * wv
            local g = (w0 * P[1][7] + w1 * P[2][7] + w2 * P[3][7]) * wv
            local bb = (w0 * P[1][8] + w1 * P[2][8] + w2 * P[3][8]) * wv
            local al = alpha
            if smp then
              local u = (w0 * P[1][4] + w1 * P[2][4] + w2 * P[3][4]) * wv
              local v = (w0 * P[1][5] + w1 * P[2][5] + w2 * P[3][5]) * wv
              local t = smp(u, v)
              if t then
                r, g, bb = r * t[1] / 255, g * t[2] / 255, bb * t[3] / 255
                al = al * t[4]
              end
            end
            if al > 0.01 then
              if al >= 0.99 then
                fr[i], fg[i], fbb[i] = r, g, bb
                if not translucent then fz[i] = iw end
              else
                fr[i] = fr[i] + (r - fr[i]) * al
                fg[i] = fg[i] + (g - fg[i]) * al
                fbb[i] = fbb[i] + (bb - fbb[i]) * al
              end
              fa[i] = 1
            end
          end
        end
      end
    end
  end
  local opaque, clear = {}, {}
  for _, t in ipairs(tris) do
    local mat = t.mat
    local alpha = mat and mat.alpha or 31
    if alpha > 0 then
      local tex = mat and textures and textures(mat)
      local trans = alpha < 31 or (tex and (tex.format == 1 or tex.format == 6))
      if trans then clear[#clear + 1] = t else opaque[#opaque + 1] = t end
    end
  end
  local function drawList(list, translucent)
    for _, t in ipairs(list) do
      local mat = t.mat
      local tex = mat and textures and textures(mat)
      local smp = tex and sampler(tex, mat)
      local alpha = (mat and mat.alpha or 31) / 31
      local front, back = true, true
      if mat and not N.noCull then front, back = mat.front, mat.back end
      local poly = clip({ project(t[1]), project(t[2]), project(t[3]) })
      for k = 2, #poly - 1 do
        raster(poly[1], poly[k], poly[k + 1], tex, smp, alpha, translucent, front, back)
      end
    end
  end
  drawList(opaque, false)
  drawList(clear, true)
  return fb
end

-- world point -> screen (x, y) for a camera, or nil behind it
function N.project(cam, W, H, x, y, z)
  local vp = viewProj(cam, W, H)
  local cx = vp[1] * x + vp[2] * y + vp[3] * z + vp[4]
  local cy = vp[5] * x + vp[6] * y + vp[7] * z + vp[8]
  local cw = vp[13] * x + vp[14] * y + vp[15] * z + vp[16]
  if cw <= 0 then return nil end
  return (cx / cw * 0.5 + 0.5) * W, (0.5 - cy / cw * 0.5) * H
end

return N
