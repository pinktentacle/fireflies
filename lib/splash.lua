-- the opening: a meadow under the stars where fireflies blink, each in
-- its own time; their flashes draw together and come in waves, and as
-- they fall in step they gather into the title, which then flashes as
-- one. Silent; any key skips it.

local Title = include("lib/title")

local S = {}

S.DUR = 3.3
local WORD = "fireflies"
local SC = 2
local TY = 20                   -- the title's ascender line
local PERIOD = 0.5              -- a flash every half second
local ONE = 2.05                -- the first flash all together
local SYNC0, SYNC1 = 0.2, 1.95  -- from scattered to in step
local GATHER = 1.0              -- each one's way to its cell
local SUB0 = 2.3
local GROUND = 50

local function smooth(x) x = util.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
local function lv(x) return util.clamp(math.floor(x + 0.5), 0, 15) end

-- the same scatter every time
local function hash(i, k)
  local h = math.sin(i * 12.9898 + k * 78.233) * 43758.5453
  return h - math.floor(h)
end

local function ground_y(x) return GROUND + math.sin(x * 0.045 + 0.8) * 2 end

-- a firefly per cell of the title, out over the meadow
local cells, x0, stars, grass
local function layout()
  if cells then return end
  cells = Title.cell_list(WORD, SC)
  x0 = math.floor(64 - Title.cells(WORD) * SC / 2)
  for n, c in ipairs(cells) do
    c.sx = 6 + hash(n, 1) * 116
    c.sy = 14 + hash(n, 2) * 30
    c.off = hash(n, 3)
    c.t_on = hash(n, 4) * 0.5
    c.w1, c.w2 = hash(n, 5) * 2 * math.pi, hash(n, 6) * 2 * math.pi
    c.g0 = 0.7 + hash(n, 7) * 0.35
  end
  stars = {}
  for i = 1, 14 do
    stars[i] = { x = math.floor(hash(i, 8) * 128), y = math.floor(1 + hash(i, 9) * 12),
      b = 1 + hash(i, 10) * 2, ph = hash(i, 11) * 2 * math.pi }
  end
  grass = {}
  for i = 1, 18 do
    grass[i] = { x = math.floor(hash(i, 12) * 128), h = 3 + hash(i, 13) * 4, ph = hash(i, 14) * 2 * math.pi }
  end
end

-- a firefly's flash now, 0-1: its clock runs to a flash every PERIOD, and
-- the head start it began with shrinks until all flash together at ONE
local function flash_of(c, t)
  local s = smooth((t - SYNC0) / (SYNC1 - SYNC0))
  local ph = (t - ONE) / PERIOD + c.off * (1 - s)
  local f = ph - math.floor(ph)
  if f < 0.05 then return f / 0.05 end
  return math.exp(-(f - 0.05) / 0.16)
end

-- where it is: wandering, then drawn to its cell (m: how far along)
local function where(c, t)
  local m = smooth((t - c.g0) / GATHER)
  local wx = c.sx + math.sin(t * 0.9 + c.w1) * 5
  local wy = c.sy + math.sin(t * 1.3 + c.w2) * 3
  local tx, ty = x0 + c[1], TY + c[2]
  return wx + (tx - wx) * m, wy + (ty - wy) * m, m
end

-- for the grid: how many fireflies, and each one's place and flash now
function S.count()
  layout()
  return #cells
end

function S.fly(n, t)
  layout()
  local c = cells[n]
  if not c or t < c.t_on then return nil end
  local x, y = where(c, t)
  return x, y, flash_of(c, t)
end

function S.draw(t)
  layout()
  screen.clear()
  screen.aa(0)
  screen.line_width(1)
  local fade = 1
  if t > S.DUR - 0.4 then fade = util.clamp((S.DUR - t) / 0.4, 0, 1) end
  -- all flashing as one: the meadow lights a little
  if t > ONE then
    local l = lv(2 * math.exp(-(t - ONE) / 0.25) * fade)
    if l > 0 then
      screen.level(l)
      screen.rect(0, 0, 128, 64)
      screen.fill()
    end
  end
  -- the stars
  local appear = util.clamp(t / 0.4, 0, 1)   -- the night comes in
  for _, s in ipairs(stars) do
    screen.level(lv(s.b * (0.7 + 0.3 * math.sin(t * 2.3 + s.ph)) * appear * fade))
    screen.rect(s.x, s.y, 1, 1)
    screen.fill()
  end
  -- the meadow's edge, and its grass swaying
  screen.level(lv(2 * appear * fade))
  for x = 0, 128, 4 do
    if x == 0 then screen.move(x, ground_y(x)) else screen.line(x, ground_y(x)) end
  end
  screen.stroke()
  for _, b in ipairs(grass) do
    local y = ground_y(b.x)
    screen.move(b.x + 0.5, y)
    screen.line(b.x + 0.5 + math.sin(t * 1.4 + b.ph) * 1.2, y - b.h)
  end
  screen.stroke()
  -- the fireflies: dark between flashes, then lit for good once in step
  -- and in place; the halos first, so that no halo covers a firefly
  local now = {}
  for _, c in ipairs(cells) do
    if t >= c.t_on then
      local x, y, m = where(c, t)
      now[#now + 1] = { x = math.floor(x + 0.5), y = math.floor(y + 0.5), m = m,
        f = flash_of(c, t), hold = smooth((t - ONE) / 0.1) }
    end
  end
  for _, p in ipairs(now) do
    if p.f > 0.3 and p.hold < 1 then
      local sz = (p.m > 0.9) and SC or 1
      screen.level(lv(3 * p.f * fade))
      screen.rect(p.x - 1, p.y, 1, sz)
      screen.rect(p.x + sz, p.y, 1, sz)
      screen.rect(p.x, p.y - 1, sz, 1)
      screen.rect(p.x, p.y + sz, sz, 1)
      screen.fill()
    end
  end
  for _, p in ipairs(now) do
    local sz = (p.m > 0.9) and SC or 1
    local l = math.max(1 + 14 * p.f, p.hold * (10 + 5 * p.f))
    screen.level(lv(l * fade))
    screen.rect(p.x, p.y, sz, sz)
    screen.fill()
  end
  -- the line under it
  if t > SUB0 then
    screen.font_face(1)
    screen.font_size(8)
    screen.level(lv(util.clamp((t - SUB0) / 0.35, 0, 1) * 10 * fade))
    screen.move(64, 61)
    screen.text_center("learning to flash together")
  end
end

return S
