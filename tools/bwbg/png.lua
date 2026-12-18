-- minimal PNG writer (stored deflate), LuaJIT bit library
local bit = require("bit")
local band, bxor, rshift = bit.band, bit.bxor, bit.rshift
local char = string.char

local crcTable = {}
for n = 0, 255 do
  local c = n
  for _ = 1, 8 do
    if band(c, 1) == 1 then c = bxor(0xEDB88320, rshift(c, 1)) else c = rshift(c, 1) end
  end
  crcTable[n] = c
end
local function crc32(s)
  local c = 0xFFFFFFFF
  for i = 1, #s do c = bxor(crcTable[band(bxor(c, s:byte(i)), 0xFF)], rshift(c, 8)) end
  c = bxor(c, 0xFFFFFFFF)
  if c < 0 then c = c + 4294967296 end
  return c
end
local function be32(v)
  return char(math.floor(v / 16777216) % 256, math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256)
end
local function chunk(t, d) return be32(#d) .. t .. d .. be32(crc32(t .. d)) end

-- rows: function(y) -> string of w*3 bytes (RGB)
return function(path, w, h, rows)
  local raw = {}
  for y = 0, h - 1 do raw[#raw + 1] = "\0" .. rows(y) end
  raw = table.concat(raw)
  local a, b = 1, 0
  for i = 1, #raw do a = (a + raw:byte(i)) % 65521; b = (b + a) % 65521 end
  local z = { "\120\1" }
  local pos = 1
  while pos <= #raw do
    local blk = raw:sub(pos, pos + 65534)
    pos = pos + #blk
    local last = pos > #raw and 1 or 0
    z[#z + 1] = char(last, #blk % 256, math.floor(#blk / 256), 255 - #blk % 256, 255 - math.floor(#blk / 256)) .. blk
  end
  z[#z + 1] = be32(b * 65536 + a)
  local f = assert(io.open(path, "wb"))
  f:write("\137PNG\r\n\26\n", chunk("IHDR", be32(w) .. be32(h) .. "\8\2\0\0\0"),
          chunk("IDAT", table.concat(z)), chunk("IEND", ""))
  f:close()
end
