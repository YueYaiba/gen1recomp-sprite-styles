-- Render a Black/White battle scene with the mod's renderer (lib/nitro3d.lua).
-- Use from Python with lupa (LuaJIT):
--   R = lua.execute(open("tools/bwbg/render.lua").read())   -- run from repo root
--   R.open("path/to/a011.bin")
--   rgb = R.render("batt_bg08", "batt_stage12", cam, enemy, player, pscale, W, H, ox, oy)
-- cam = {eye={x,y,z}, at={x,y,z}, fovy=deg}; enemy/player = {x,y,z} platform
-- centres (nil = no platform); returns W*H*3 bytes of RGB.  R.names() lists
-- the models; R.png(path, W, H, rgb) writes a PNG.
package.path = "sprite_styles/lib/?.lua;tools/bwbg/?.lua;" .. package.path
local N = require("nitro3d")
local okPNG, writePNG = pcall(require, "png")
local R = {}
local models = {}

function R.open(path)
  local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close()
  local narc = N.narc(s)
  for i = 0, narc.count - 1 do
    local m = narc.member(i)
    if m:sub(1, 4) == "BMD0" then
      local ok, bmd = pcall(N.parseBMD, m)
      if ok and bmd.models[1] then models[bmd.models[1].name] = { bmd = bmd, member = i, cache = {} } end
    end
  end
  return true
end

function R.names()
  local t = {}
  for k, v in pairs(models) do t[#t + 1] = string.format("%d %s", v.member, k) end
  table.sort(t, function(a, b) return tonumber(a:match("^%d+")) < tonumber(b:match("^%d+")) end)
  return table.concat(t, "\n")
end

local function tris(entry, offset, scale)
  local list = N.triangles(entry.bmd, entry.bmd.models[1])
  if offset then
    scale = scale or 1
    for _, t in ipairs(list) do
      for k = 1, 3 do
        local v = t[k]
        t[k] = { v[1] * scale + offset[1], v[2] * scale + offset[2], v[3] * scale + offset[3], v[4], v[5], v[6], v[7], v[8] }
      end
    end
  end
  return list
end

local function vec(t) return t and { t[1], t[2], t[3] } or nil end

function R.render(bg, stage, cam, enemy, player, pscale, W, H, ox, oy)
  W, H, ox, oy = W or 256, H or 192, ox or 0, oy or 0
  local c = { eye = vec(cam.eye), at = vec(cam.at), fovy = cam.fovy, near = cam.near or 0.5, far = cam.far or 600,
              window = { sw = 256, sh = 192, ox = ox, oy = oy } }
  local fb = N.newFrame(W, H, 0, 0, 0)
  local all = {}
  local b = models[bg]
  if b then for _, t in ipairs(tris(b)) do all[#all + 1] = t end end
  local st = stage and models[stage]
  local function texOf(entry) return function(mat) return N.materialTexture(entry.bmd, mat, entry.cache) end end
  if b then N.draw(fb, all, c, texOf(b)) end
  -- platforms on top of the scenery, each a layer of its own as in the mod
  if st then
    if enemy then
      local z = {}
      for i = 0, W * H - 1 do z[i] = fb.z[i]; fb.z[i] = 0 end
      N.draw(fb, tris(st, vec(enemy), 1), c, texOf(st))
    end
    if player then
      for i = 0, W * H - 1 do fb.z[i] = 0 end
      N.draw(fb, tris(st, vec(player), pscale or 1), c, texOf(st))
    end
  end
  local out = {}
  for i = 0, W * H - 1 do
    out[#out + 1] = string.char(math.min(255, math.floor(fb.r[i])), math.min(255, math.floor(fb.g[i])), math.min(255, math.floor(fb.b[i])))
  end
  return table.concat(out)
end

function R.png(path, W, H, rgb)
  writePNG(path, W, H, function(y) return rgb:sub(y * W * 3 + 1, (y + 1) * W * 3) end)
end

function R.project(cam, x, y, z)
  return N.project({ eye = vec(cam.eye), at = vec(cam.at), fovy = cam.fovy }, 256, 192, x, y, z)
end

return R
