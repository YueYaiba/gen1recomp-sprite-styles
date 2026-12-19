-- Probe of the Black/White battle-scene archive (a/0/1/1) with the mod's
-- own Nitro 3D reader.  Run from the repository root:
--   luajit tools/bwbg/probe.lua <dir with a010.bin..a013.bin> <out dir>
-- Writes <out>/probe.txt and one PNG per model (contact renders).
package.path = "sprite_styles/lib/?.lua;tools/bwbg/?.lua;" .. package.path
local N = require("nitro3d")
local writePNG = require("png")

local inDir, outDir = arg[1] or ".", arg[2] or "out"
local function readFile(p)
  local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s
end
local log = assert(io.open(outDir .. "/probe.txt", "w"))
local function say(...) log:write(string.format(...), "\n") end

local function hex(s, n)
  local t = {}
  for i = 1, math.min(#s, n) do
    t[#t + 1] = string.format("%02x", s:byte(i))
    if i % 32 == 0 then t[#t + 1] = "\n" elseif i % 4 == 0 then t[#t + 1] = " " end
  end
  return table.concat(t)
end

-- the small neighbours, raw
for _, nm in ipairs({ "a010", "a012", "a013" }) do
  local s = readFile(inDir .. "/" .. nm .. ".bin")
  local body = s
  if s:sub(1, 4) == "NARC" then
    local nar = N.narc(s)
    say("== %s NARC %d members", nm, nar.count)
    for i = 0, nar.count - 1 do
      local m = nar.member(i)
      say("-- member %d size %d", i, #m)
      say("%s", hex(m, 1024))
    end
  else
    say("== %s raw %d bytes", nm, #s)
    say("%s", hex(body, 1024))
  end
end

-- textures: a/0/1/4 NSBTX members, indexed by texture name
local btx = { count = 0, member = function() end }
local texSets = {}
say("== a014 NARC %d members", btx.count)
for i = 0, btx.count - 1 do
  local m = btx.member(i)
  local ok, t = pcall(N.parseBTX, m)
  if ok then
    texSets[i] = t
    local names = {}
    for _, it in ipairs(t.textures) do names[#names + 1] = string.format("%s(%dx%d f%d)", it.name, it.w, it.h, it.format) end
    local pn = {}
    for _, pl in ipairs(t.palettes) do pn[#pn + 1] = pl.name end
    say("-- btx %d size %d tex %s | pal %s", i, #m, table.concat(names, " "), table.concat(pn, " "))
  else
    say("-- btx %d size %d magic %s ERROR %s", i, #m, m:sub(1, 4):gsub("%c", "."), tostring(t))
  end
end
local function findTex(model)
  local need = {}
  for _, mt in pairs(model.materials) do if mt.texName then need[mt.texName] = true end end
  local hits = {}
  for i = 0, btx.count - 1 do
    local t = texSets[i]
    if t then
      local all = true
      for nm in pairs(need) do if not t.byName[nm] then all = false; break end end
      if all then hits[#hits + 1] = i end
    end
  end
  return hits
end

local narc = N.narc(readFile(inDir .. "/a011.bin"))
say("== a011 NARC %d members", narc.count)
for i = 0, narc.count - 1 do
  local m = narc.member(i)
  local magic = m:sub(1, 4)
  say("-- member %d: %s size %d", i, magic:gsub("%c", "."), #m)
  if magic == "BMD0" then
    local ok, err = pcall(function()
      local bmd = N.parseBMD(m)
      if bmd.tex then
        for _, t in ipairs(bmd.tex.textures) do
          say("   tex %-16s %3dx%-3d fmt %d c0 %s", t.name, t.w, t.h, t.format, tostring(t.color0))
        end
        for _, p in ipairs(bmd.tex.palettes) do say("   pal %-16s %d colours", p.name, p.count) end
      end
      for _, model in ipairs(bmd.models) do
        say("   model %s posScale %.4f nodes %d mats %d shps %d box %s", model.name, model.posScale,
          model.numNode, model.numMat, model.numShp,
          table.concat({ string.format("%.2f %.2f %.2f / %.2f %.2f %.2f", unpack(model.box)) }))
        for id, nd in pairs(model.nodes) do
          local mm = nd.m
          say("     node %d %-16s flag %04x T %.3f %.3f %.3f  R %.2f %.2f %.2f | %.2f %.2f %.2f | %.2f %.2f %.2f",
            id, nd.name, nd.flag, mm[4], mm[8], mm[12], mm[1], mm[2], mm[3], mm[5], mm[6], mm[7], mm[9], mm[10], mm[11])
        end
        for id, mt in pairs(model.materials) do
          say("     mat %d %-16s tex %s pal %s alpha %d lights %d mode %d front %s back %s param %08x flag %04x vc %s dif %d,%d,%d amb %d,%d,%d emi %d,%d,%d",
            id, mt.name, tostring(mt.texName), tostring(mt.palName), mt.alpha, mt.lights, mt.polyMode,
            tostring(mt.front), tostring(mt.back), mt.texParam, mt.flag, tostring(mt.setVtxColor),
            mt.diffuse[1], mt.diffuse[2], mt.diffuse[3], mt.ambient[1], mt.ambient[2], mt.ambient[3],
            mt.emission[1], mt.emission[2], mt.emission[3])
        end
        local sbc = {}
        for q = model.sbc, math.min(model.sbcEnd - 1, model.sbc + 255) do sbc[#sbc + 1] = string.format("%02x", m:byte(q)) end
        say("     sbc %s", table.concat(sbc, " "))
        local tris = N.triangles(bmd, model)
        local x0, y0, z0, x1, y1, z1 = 1e9, 1e9, 1e9, -1e9, -1e9, -1e9
        for _, t in ipairs(tris) do
          for k = 1, 3 do
            local v = t[k]
            x0, y0, z0 = math.min(x0, v[1]), math.min(y0, v[2]), math.min(z0, v[3])
            x1, y1, z1 = math.max(x1, v[1]), math.max(y1, v[2]), math.max(z1, v[3])
          end
        end
        say("     %d triangles, world box %.2f %.2f %.2f .. %.2f %.2f %.2f", #tris, x0, y0, z0, x1, y1, z1)
        local per = {}
        for _, t in ipairs(tris) do
          local k = t.mat and t.mat.name or "?"
          local b = per[k] or { n = 0, 1e9, 1e9, 1e9, -1e9, -1e9, -1e9, u0 = 1e9, u1 = -1e9, v0 = 1e9, v1 = -1e9 }
          per[k] = b
          b.n = b.n + 1
          for q = 1, 3 do
            local v = t[q]
            for d = 1, 3 do b[d] = math.min(b[d], v[d]); b[d + 3] = math.max(b[d + 3], v[d]) end
            b.u0, b.u1, b.v0, b.v1 = math.min(b.u0, v[4]), math.max(b.u1, v[4]), math.min(b.v0, v[5]), math.max(b.v1, v[5])
          end
        end
        for k, b in pairs(per) do
          say("       %-20s %3d tris box %.1f %.1f %.1f .. %.1f %.1f %.1f  uv %.0f..%.0f %.0f..%.0f", k, b.n, b[1], b[2], b[3], b[4], b[5], b[6], b.u0, b.u1, b.v0, b.v1)
        end
        if #tris > 0 and os.getenv("PROBE_PNG") then
          local cx, cy, cz = (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2
          local R = math.max(x1 - x0, y1 - y0, z1 - z0) / 2 + 1e-3
          local cache = {}
          local hits = findTex(model)
          say("     texture sets with all its textures: %s", table.concat(hits, " "))
          local ext = (not bmd.tex or #bmd.tex.textures == 0) and hits[1] and texSets[hits[1]] or nil
          local function texOf(mat) return N.materialTexture(bmd, mat, cache, ext) end
          local W, H = 256, 192
          local fb = N.newFrame(W, H, 40, 40, 60)
          N.draw(fb, tris, { eye = { cx, cy + R * 0.6, cz + R * 2.2 }, at = { cx, cy, cz }, fovy = 40,
            near = R * 0.05, far = R * 10 }, texOf)
          writePNG(string.format("%s/m%03d_%s.png", outDir, i, model.name), W, H, function(y)
            local row = {}
            for x = 0, W - 1 do
              local k = y * W + x
              row[#row + 1] = string.char(math.min(255, math.floor(fb.r[k])), math.min(255, math.floor(fb.g[k])), math.min(255, math.floor(fb.b[k])))
            end
            return table.concat(row)
          end)
        end
      end
    end)
    if not ok then say("   ERROR %s", tostring(err)) end
  elseif magic:match("^B..0") then
    say("   %s", hex(m, 96))
  else
    say("   %s", hex(m, 64))
  end
end
log:close()
print("done")
