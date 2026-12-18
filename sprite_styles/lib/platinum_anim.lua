-- Port of Pokemon Platinum's movement-animation script interpreter
-- (pret/pokeplatinum src/pokemon_anim.c).  The scripts themselves come from
-- the player's own dump (pokeanime/pl_poke_anm.narc); this only runs them.
--
-- Anim.new(sprite, words, startDelay) -> anim; anim:step() is one frame of
-- Task_RunPokemonAnim; anim.completed turns true when the script ends.
-- `sprite` is the state the scripts move: x, y (offsets from the original
-- centre), rotZ, pivotX, pivotY, scaleX, scaleY (256 = 1), hide, and a
-- palette fade { active, init, target, counter, delay, color }.

return function(math_)
  local idiv, imod, i32 = math_.idiv, math_.imod, math_.i32
  local floor = math.floor

  -- generated/pokemon_anim_constants.txt
  local K = {
    ANIM_TRANSLATE_X = 8, ANIM_TRANSLATE_Y = 9, ANIM_OFFSET_X = 10, ANIM_OFFSET_Y = 11,
    ANIM_SCALE_X = 12, ANIM_SCALE_Y = 13, ANIM_ROTATION_Z = 14,
    LT = 15, GT = 16, EQ = 17,
    READ_VALUE = 18, READ_VAR = 19, READ_VALUE2 = 20, READ_VAR2 = 21,
    ATTR_SET = 22, ATTR_ADD = 23,
    CALC_SET = 24, CALC_ADD = 25, CALC_INC = 26,
    YN_NEG = 27, YN_OFF = 28, YN_ON = 29,
    SIN = 30, COS = 31, NSIN = 32, NCOS = 33,
    T_OFFSET_X = 35, T_OFFSET_Y = 36, T_SCALE_X = 37, T_SCALE_Y = 38, T_ROTATION_Z = 39,
  }
  -- generated/pokemon_sprite_attributes.txt (enum order)
  local ATTR = { [0] = "x", [1] = "y", [6] = "hide", [9] = "rotZ", [10] = "pivotX", [11] = "pivotY",
                 [12] = "scaleX", [13] = "scaleY" }

  -- NitroSDK FX_SinIdx / FX_CosIdx: 4096-entry fx32 table, index >> 4
  local SIN = {}
  for i = 0, 4095 do SIN[i] = floor(math.sin(i * 2 * math.pi / 4096) * 4096 + 0.5) end
  local function sinIdx(idx) return SIN[floor((idx % 65536) / 16)] end
  local function cosIdx(idx) return SIN[(floor((idx % 65536) / 16) + 1024) % 4096] end
  local function whole(fx) return floor(fx / 4096) end  -- FX_Whole (arithmetic shift)
  local function u16(v) return v % 65536 end

  local Anim = {}
  Anim.__index = Anim

  local function newTransform() return { active = false, vars = { [0] = 0, 0, 0, 0, 0, 0, 0, 0 } } end

  function Anim.new(sprite, words, startDelay)
    local a = setmetatable({
      sprite = sprite, w = words, pc = 0,
      vars = { [0] = 0, 0, 0, 0, 0, 0, 0, 0 },
      transforms = { newTransform(), newTransform(), newTransform(), newTransform() },
      translateX = 0, translateY = 0, offsetX = 0, offsetY = 0,
      scaleX = 0, scaleY = 0, rotationZ = 0,
      yNorm = K.YN_OFF, fadeActive = false, waitFrame = false, waitForTransform = false,
      endAnim = false, completed = false, startDelay = startDelay or 0,
      loopStart = nil, loopMax = 0, loopCounter = 0,
    }, Anim)
    return a
  end

  -- sprite attribute access (PokemonSprite_SetAttribute / AddAttribute)
  local function setAttr(a, id, v)
    local key = ATTR[id]
    if key == "hide" then a.sprite.hide = v ~= 0
    elseif key then a.sprite[key] = v end
  end
  local function addAttr(a, id, v)
    local key = ATTR[id]
    if key == "hide" then a.sprite.hide = v ~= 0
    elseif key then a.sprite[key] = (a.sprite[key] or 0) + v end
  end

  -- script reading
  function Anim:word()
    self.pc = self.pc + 1
    local v = self.w[self.pc]
    if v == nil then error("script ran past its end", 0) end
    return v
  end
  function Anim:u8() return self:word() % 256 end
  function Anim:var() local i = self:word() % 256; if i > 7 then error("bad var " .. i, 0) end; return i end

  local function compare(v1, v2)
    local r = v1 - v2
    if r < 0 then return K.LT elseif r > 0 then return K.GT end
    return K.EQ
  end

  function Anim:varAndIntOrVar()
    local dest = self:var()
    local rt = self:u8()
    local o1, o2
    if rt == K.READ_VALUE then
      o1 = self.vars[self:var()]; o2 = self:word()
    elseif rt == K.READ_VAR then
      o1 = self.vars[self:var()]; o2 = self.vars[self:var()]
    else error("bad read type", 0) end
    return dest, o1, o2
  end

  function Anim:twoIntOrVar()
    local dest = self:var()
    local rt1, rt2 = self:u8(), self:u8()
    local o1, o2
    if rt1 == K.READ_VALUE then o1 = self:word()
    elseif rt1 == K.READ_VAR then o1 = self.vars[self:var()]
    else error("bad read type", 0) end
    if rt2 == K.READ_VALUE then o2 = self:word()
    elseif rt2 == K.READ_VAR then o2 = self.vars[self:var()]
    else error("bad read type", 0) end
    return dest, o1, o2
  end

  function Anim:valueOrVar2()
    local rt = self:u8()
    if rt == K.READ_VALUE2 then return self:word() end
    if rt == K.READ_VAR2 then return self.vars[self:var()] end
    error("bad read type", 0)
  end

  function Anim:trigOperands()
    local dest = self:var()
    local radians = self.vars[self:var()]
    local amplitude = self:valueOrVar2()
    local offset = self:valueOrVar2()
    return dest, imod(radians + offset, 0x10000), amplitude
  end

  -- ------- commands

  local function setOriginalPosition(a)
    local s = a.sprite
    s.x, s.y, s.rotZ, s.pivotX, s.scaleX, s.scaleY = 0, 0, 0, 0, 256, 256
  end

  local function applyYNormalization(a)
    a.sprite.y = a.sprite.y + idiv(-a.scaleY, 8)
  end

  local function applyTranslation(a)
    a.sprite.x = a.translateX + a.offsetX
    a.sprite.y = a.translateY + a.offsetY
  end

  local function applyScaleAndRotation(a)
    a.sprite.scaleX = 256 + a.scaleX
    a.sprite.scaleY = 256 + a.scaleY
    a.sprite.rotZ = u16(a.rotationZ)
    if a.yNorm == K.YN_NEG then
      if a.scaleY < 0 then applyYNormalization(a) end
    elseif a.yNorm == K.YN_ON then
      if a.scaleY ~= 0 then applyYNormalization(a) end
    end
  end

  local function nextValue(t, calc, cur)
    if calc == K.CALC_SET then t.target[t.key] = cur
    elseif calc == K.CALC_ADD then t.target[t.key] = t.original + cur
    elseif calc == K.CALC_INC then t.target[t.key] = t.target[t.key] + cur
    else error("bad calc type", 0) end
  end

  local function curve(t, a, even)
    local v = t.vars
    local radians
    if even then radians = u16(idiv(v[3] * (v[6] + 1), v[5]) + v[4])
    else radians = u16(v[3] * (v[6] + 1) + v[4]) end
    local r
    if v[0] == K.SIN then r = whole(sinIdx(radians) * v[2])
    elseif v[0] == K.COS then r = whole(cosIdx(radians) * v[2])
    elseif v[0] == K.NSIN then r = -whole(sinIdx(radians) * v[2])
    elseif v[0] == K.NCOS then r = -whole(cosIdx(radians) * v[2])
    else error("bad curve", 0) end
    t.member = r
    nextValue(t, t.calc, t.member)
    v[6] = v[6] + 1
    if v[6] >= v[5] then t.active = false end
  end

  local FUNCS = {
    [0] = { n = 6, typeIndex = 1, fn = function(t, a) curve(t, a, false) end },
    [1] = { n = 6, typeIndex = 1, fn = function(t, a) curve(t, a, true) end },
    [2] = { n = 4, typeIndex = 0, fn = function(t)  -- linear
      local v = t.vars
      local d = v[1] + v[2] * v[4]
      t.member = t.member + d
      nextValue(t, t.calc, t.member)
      v[4] = v[4] + 1
      if v[4] >= v[3] then t.active = false end
    end },
    [3] = { n = 3, typeIndex = 0, fn = function(t)  -- linear even
      local v = t.vars
      t.member = idiv((v[3] + 1) * v[1], v[2])
      nextValue(t, t.calc, t.member)
      v[3] = v[3] + 1
      if v[3] >= v[2] then t.active = false end
    end },
    [4] = { n = 4, typeIndex = 0, fn = function(t)  -- linear bounded
      local v = t.vars
      local d = v[1] + v[2] * v[4]
      t.member = t.member + d
      if t.calc == K.CALC_SET or t.calc == K.CALC_INC then
        if d < 0 then
          if t.member <= v[3] then t.member = v[3]; t.active = false end
        elseif t.member >= v[3] then t.member = v[3]; t.active = false end
      elseif t.calc == K.CALC_ADD then
        local v2 = t.original + t.member
        if d < 0 then
          if v2 <= v[3] then t.member = t.member + (v[3] - v2); t.active = false end
        elseif v2 >= v[3] then t.member = t.member - (v2 - v[3]); t.active = false end
      else error("bad calc type", 0) end
      nextValue(t, t.calc, t.member)
      v[4] = v[4] + 1
    end },
  }

  local TARGET = { [K.T_OFFSET_X] = "offsetX", [K.T_OFFSET_Y] = "offsetY", [K.T_SCALE_X] = "scaleX",
                   [K.T_SCALE_Y] = "scaleY", [K.T_ROTATION_Z] = "rotationZ" }

  local function readTransform(a, kind)
    local slot
    for _, t in ipairs(a.transforms) do
      if not t.active then slot = t; break end
    end
    if not slot then error("no free transform", 0) end
    local spec = FUNCS[kind]
    local t = slot
    t.active, t.fn = true, spec.fn
    t.vars = { [0] = 0, 0, 0, 0, 0, 0, 0, 0 }
    t.member = 0
    t.calc = a:u8()
    t.startDelay = a:u8()
    for i = 0, spec.n - 1 do t.vars[i] = a:word() end
    local key = TARGET[t.vars[spec.typeIndex]]
    if not key then error("bad transform target", 0) end
    t.target, t.key, t.original = a, key, a[key]
    if t.startDelay == 0 then t.fn(t, a) else t.startDelay = t.startDelay - 1 end
  end

  local CMD = {}
  CMD[0] = function(a) setOriginalPosition(a); a.waitFrame = true; a.endAnim = true end
  CMD[1] = function(a) a.waitFrame = true end
  CMD[2] = function(a) setOriginalPosition(a) end
  CMD[3] = function(a)  -- SetVarIf
    local rt = a:u8()
    local i1, v1, v2
    if rt == K.READ_VALUE2 then i1 = a:var(); v1 = a.vars[i1]; v2 = a:word()
    elseif rt == K.READ_VAR2 then i1 = a:var(); v1 = a.vars[i1]; v2 = a.vars[a:var()]
    else error("bad read type", 0) end
    local cond = a:u8()
    local result = compare(v1, v2)
    local rt2 = a:u8()
    local dest, newValue
    if rt2 == K.READ_VALUE2 then dest = a:var(); newValue = a:word()
    elseif rt2 == K.READ_VAR2 then dest = a:var(); newValue = a.vars[a:var()]
    else error("bad read type", 0) end
    if cond == result then a.vars[dest] = newValue end
  end
  CMD[4] = function(a) local i = a:var(); a.vars[i] = a:word() end
  CMD[5] = function(a) local d = a:var(); a.vars[d] = a.vars[a:var()] end
  CMD[6] = function(a) local d, x, y = a:varAndIntOrVar(); a.vars[d] = i32(x + y) end
  CMD[7] = function(a) local d, x, y = a:varAndIntOrVar(); a.vars[d] = i32(x * y) end
  CMD[8] = function(a) local d, x, y = a:twoIntOrVar(); a.vars[d] = i32(x - y) end
  CMD[9] = function(a) local d, x, y = a:twoIntOrVar(); a.vars[d] = idiv(x, y) end
  CMD[10] = function(a) local d, x, y = a:twoIntOrVar(); a.vars[d] = imod(x, y) end
  CMD[11] = function(a)  -- Loop
    a.pc = a.pc + 1
    a.loopStart = a.pc
    a.loopMax = a.w[a.pc] or 0
    a.loopCounter = 0
  end
  CMD[12] = function(a)  -- LoopEnd
    a.loopCounter = a.loopCounter + 1
    if a.loopCounter >= a.loopMax then
      a.loopStart, a.loopCounter, a.loopMax = nil, 0, 0
    else
      a.pc = a.loopStart
    end
  end
  CMD[13] = function(a) local attr = a:word(); setAttr(a, attr, a.vars[a:var()]) end
  CMD[14] = function(a) local attr = a:word(); addAttr(a, attr, a.vars[a:var()]) end
  CMD[15] = function(a)  -- UpdateSpriteAttribute
    local attr = a:word()
    local value = a:valueOrVar2()
    local kind = a:u8()
    if kind == K.ATTR_SET then setAttr(a, attr, value)
    elseif kind == K.ATTR_ADD then addAttr(a, attr, value)
    else error("bad update type", 0) end
  end
  CMD[16] = function(a) local d, r, amp = a:trigOperands(); a.vars[d] = whole(sinIdx(r) * amp) end
  CMD[17] = function(a) local d, r, amp = a:trigOperands(); a.vars[d] = whole(cosIdx(r) * amp) end
  CMD[18] = function(a)  -- SetTranslation
    local i = a:var(); local t = a:u8()
    if t == K.ANIM_TRANSLATE_X then a.translateX = a.vars[i]
    elseif t == K.ANIM_TRANSLATE_Y then a.translateY = a.vars[i]
    else error("bad translation", 0) end
  end
  CMD[19] = function(a)  -- AddTranslation
    local i = a:var(); local t = a:u8()
    if t == K.ANIM_TRANSLATE_X then a.translateX = a.translateX + a.vars[i]
    elseif t == K.ANIM_TRANSLATE_Y then a.translateY = a.translateY + a.vars[i]
    else error("bad translation", 0) end
  end
  local UPDATE = { [K.ANIM_TRANSLATE_X] = "translateX", [K.ANIM_TRANSLATE_Y] = "translateY",
    [K.ANIM_OFFSET_X] = "offsetX", [K.ANIM_OFFSET_Y] = "offsetY", [K.ANIM_SCALE_X] = "scaleX",
    [K.ANIM_SCALE_Y] = "scaleY", [K.ANIM_ROTATION_Z] = "rotationZ" }
  CMD[20] = function(a)  -- UpdateAttribute
    local key = UPDATE[a:u8()]
    if not key then error("bad attribute", 0) end
    local value = a:valueOrVar2()
    local kind = a:u8()
    if kind == K.ATTR_SET then a[key] = value
    elseif kind == K.ATTR_ADD then a[key] = a[key] + value
    else error("bad update type", 0) end
  end
  CMD[21] = applyTranslation
  CMD[22] = applyScaleAndRotation
  CMD[23] = function(a)  -- SetOffset
    local i = a:var()
    local attr = a:word() % 256
    if attr == K.ANIM_TRANSLATE_X or attr == K.ANIM_OFFSET_X then a.offsetX = a.vars[i]
    elseif attr == K.ANIM_TRANSLATE_Y or attr == K.ANIM_OFFSET_Y then a.offsetY = a.vars[i]
    else error("bad offset", 0) end
  end
  CMD[24] = function(a) a.waitForTransform = true end
  CMD[25] = function(a) a.yNorm = a:u8() end
  CMD[26] = function(a) readTransform(a, 0) end
  CMD[27] = function(a) readTransform(a, 1) end
  CMD[28] = function(a) readTransform(a, 2) end
  CMD[29] = function(a) readTransform(a, 3) end
  CMD[30] = function(a) readTransform(a, 4) end
  CMD[31] = function(a) a.startDelay = a:word(); a.waitFrame = true end
  CMD[32] = function(a)  -- Fade
    local init, target, delay = a:u8(), a:u8(), a:u8()
    local color = a:word()
    local f = a.sprite.fade
    f.active, f.init, f.target, f.counter, f.delay, f.color = true, init, target, 0, delay, color
  end
  CMD[33] = function(a)  -- WaitFade
    if a.sprite.fade.active then a.fadeActive = true; a.waitFrame = true end
  end

  -- RunPokemonAnimScript
  function Anim:run()
    self.waitFrame = false
    local count, inactive = 0, 0
    for _, t in ipairs(self.transforms) do
      if t.active then
        if t.startDelay == 0 then t.fn(t, self) else t.startDelay = t.startDelay - 1 end
      else
        inactive = inactive + 1
      end
    end
    if inactive == #self.transforms then self.waitForTransform = false end
    if self.waitForTransform then
      applyTranslation(self); applyScaleAndRotation(self)
      return
    end
    if self.fadeActive then
      if not self.sprite.fade.active then self.fadeActive = false else return end
    end
    while true do
      count = count + 1
      local op = self.w[self.pc]
      local cmd = op and CMD[op]
      if not cmd then error("unknown anim command " .. tostring(op), 0) end
      cmd(self)
      if self.endAnim then break end
      self.pc = self.pc + 1
      if self.waitFrame then break
      elseif self.waitForTransform then
        applyTranslation(self); applyScaleAndRotation(self)
        break
      end
      if count >= 256 then self.endAnim = true; break end
    end
  end

  -- Task_RunPokemonAnim: one frame
  function Anim:step()
    if self.completed then return end
    if self.startDelay == 0 then self:run() else self.startDelay = self.startDelay - 1 end
    if self.endAnim then self.completed = true end
  end

  Anim.K = K
  return Anim
end
