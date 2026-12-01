-- Szene der Onyxia-Animation: reine Berechnung (keine Oberfläche), damit sie sich testen lässt.
-- Karte: x und y von 0 bis 1, y = 0 ist die Rückwand (oben), y = 1 die Tür (unten). Schematisch, nicht maßstabsgetreu und
-- NOT VERIFIED gegen den echten Raum; die Bewegungen sind Illustration der Seitentexte, keine Messwerte.
-- Zeitleiste: 0..30 s. Pull 0-3, Phase 1 3-11, Phase 2 11-20, Phase 3 20-30 (eigene Wahl). Ereignisse: Fireball 15 s,
-- Deep Breath 17 s (Seite), Eruption 25 s (Seite); Furcht (Bellowing Roar) ab 23 s ist eine eigene Wahl.
local _, RG = ...

local Scene = {}
RG.Scene = Scene

Scene.DURATION = 30
Scene.BOSS_GROUND = { 0.5, 0.25 }
Scene.CAVES = { west = { 0.0, 0.40, 0.07, 0.20 }, east = { 0.93, 0.40, 0.07, 0.20 } }   -- x, y, Breite, Höhe der Höhlenöffnungen
Scene.EVENTS = { fireball = 15, breath = 17, eruption = 25, fear = 23, takeoff = 11, landing = 20 }

local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function smooth(u) u = clamp(u, 0, 1); return u * u * (3 - 2 * u) end
Scene.smooth = smooth

-- Weich zwischen Schlüsselpunkten { t, x, y } (vor dem ersten/nach dem letzten: Randpunkt halten)
local function track(kf, t)
  local n = #kf
  if t <= kf[1][1] then return kf[1][2], kf[1][3] end
  if t >= kf[n][1] then return kf[n][2], kf[n][3] end
  for i = 1, n - 1 do
    local a, b = kf[i], kf[i + 1]
    if t >= a[1] and t <= b[1] then
      local u = smooth((t - a[1]) / math.max(b[1] - a[1], 1e-6))
      return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
    end
  end
  return kf[n][2], kf[n][3]
end
Scene.track = track

-- Anteil 0..1, der von t0 bis t1 linear ansteigt (weich)
local function ramp(t, t0, t1) return smooth((t - t0) / math.max(t1 - t0, 1e-6)) end
-- Fenster: blendet bei a ein (Dauer fin) und bei b aus (Dauer fout)
local function window(t, a, b, fin, fout) return ramp(t, a, a + fin) * (1 - ramp(t, b, b + fout)) end
Scene.window = window

-- ---------------------------------------------------------------- Figuren
local function row(n, i, a, b) if n <= 1 then return (a + b) / 2 end return a + (b - a) * (i - 1) / (n - 1) end

local function build()
  local E = {}
  local function add(e) E[#E + 1] = e; return e end

  -- Boss: am Boden, in der Luft kreisend, Deep Breath am Raumende, Landung
  local g = Scene.BOSS_GROUND
  local kb = { { 0, g[1], g[2] }, { 11, g[1], g[2] }, { 12, 0.5, 0.2 } }
  for k = 0, 8 do   -- Kreis um die Raummitte
    local ang = -math.pi / 2 + k * (math.pi * 2 / 8)
    kb[#kb + 1] = { 12.5 + k * 0.5, 0.5 + 0.30 * math.cos(ang), 0.45 + 0.22 * math.sin(ang) }
  end
  kb[#kb + 1] = { 17, 0.5, 0.86 }; kb[#kb + 1] = { 19, 0.5, 0.86 }; kb[#kb + 1] = { 20.4, g[1], g[2] }
  add({ id = "boss", kind = "boss", key = kb, size = 34 })

  -- Main-Tank: Weg an der Seite vorbei an die Rückwand, vor den Boss
  add({ id = "maintank1", kind = "raid", job = "maintank", slot = 1,
        key = { { 0, 0.5, 0.99 }, { 1.2, 0.34, 0.62 }, { 2.4, 0.34, 0.2 }, { 3.0, 0.5, 0.11 }, { 11, 0.5, 0.11 }, { 12.5, 0.38, 0.11 },
                { 19, 0.38, 0.11 }, { 21, 0.5, 0.11 } } })

  -- Whelp-Tanks: Höhlenmund West/Ost
  for i, side in ipairs({ "west", "east" }) do
    local x = side == "west" and 0.12 or 0.88
    add({ id = "whelptank" .. i, kind = "raid", job = "whelptank", slot = i, cave = side,
          key = { { 0, row(2, i, 0.44, 0.56), 0.98 }, { 3.2, row(2, i, 0.44, 0.56), 0.98 }, { 6, x, 0.5 }, { 30, x, 0.5 } } })
  end

  -- Nahkampf: 3 links, 3 rechts
  for i = 1, 6 do
    local left, k = i <= 3, ((i - 1) % 3)
    local sx = left and 0.36 or 0.64
    local cx = left and 0.20 or 0.80
    add({ id = "melee" .. i, kind = "raid", job = "melee", slot = i,
          key = { { 0, row(6, i, 0.40, 0.60), 0.97 }, { 3.2 + k * 0.2, row(6, i, 0.40, 0.60), 0.97 }, { 5.6, sx, 0.18 + 0.05 * k },
                  { 11.3, sx, 0.18 + 0.05 * k }, { 13.8, cx, 0.43 + 0.05 * k }, { 20.8, cx, 0.43 + 0.05 * k }, { 23, sx, 0.18 + 0.05 * k } } })
  end

  -- Fernkampf: 4 links, 4 rechts an den Seitenwänden
  for i = 1, 8 do
    local left, k = i <= 4, ((i - 1) % 4)
    local wx = left and 0.07 or 0.93
    local y1 = 0.22 + 0.12 * k
    local y2 = y1 + ((k % 2 == 0) and 0.04 or -0.02)
    add({ id = "ranged" .. i, kind = "raid", job = "ranged", slot = i,
          key = { { 0, row(8, i, 0.38, 0.62), 0.98 }, { 3.4 + k * 0.15, row(8, i, 0.38, 0.62), 0.98 }, { 6.2, wx, y1 }, { 11.2, wx, y1 },
                  { 13, wx, y2 }, { 20.6, wx, y2 }, { 22.6, wx, y1 } } })
  end

  -- Heiler: 2 links, 2 rechts
  for i = 1, 4 do
    local left, k = i <= 2, ((i - 1) % 2)
    local x1, y1 = left and 0.28 or 0.72, 0.37 + 0.07 * k
    local x2, y2 = left and 0.22 or 0.78, 0.62 + 0.05 * k
    add({ id = "healer" .. i, kind = "raid", job = "healer", slot = i,
          key = { { 0, row(4, i, 0.42, 0.58), 0.99 }, { 3.6, row(4, i, 0.42, 0.58), 0.99 }, { 6.4, x1, y1 }, { 11.4, x1, y1 },
                  { 13.4, x2, y2 }, { 20.8, x2, y2 }, { 22.8, x1, y1 } } })
  end

  -- Whelps: drei je Höhle, nur in Phase 2 (und ein Rest in Phase 3)
  for i = 1, 6 do
    local west = i <= 3
    local j = ((i - 1) % 3)
    local sx, mx = west and 0.03 or 0.97, west and 0.11 or 0.89
    add({ id = "whelp" .. i, kind = "whelp", cave = west and "west" or "east", from = 11.5 + j * 0.4,
          key = { { 0, sx, 0.5 }, { 11.5 + j * 0.4, sx, 0.5 }, { 13.4 + j * 0.3, mx + (west and 0.02 or -0.02) * (j % 2), 0.44 + 0.06 * j } } })
  end
  return E
end

Scene.ENTITIES = build()
Scene.BY_ID = {}
for _, e in ipairs(Scene.ENTITIES) do Scene.BY_ID[e.id] = e end

-- Furcht: alle Spieler laufen ungeordnet los (Bellowing Roar), dann zurück
local function fearOffset(e, t)
  local env = window(t, Scene.EVENTS.fear, Scene.EVENTS.fear + 1.8, 0.4, 0.8)
  if env <= 0 then return 0, 0 end
  local h = 0
  for i = 1, #e.id do h = (h * 31 + e.id:byte(i)) % 997 end
  local ang = (h % 360) * math.pi / 180 + t * 1.3
  return math.cos(ang) * 0.13 * env, math.sin(ang) * 0.10 * env
end

-- Position und Deckkraft einer Figur zur Zeit t
function Scene.State(e, t)
  local x, y = track(e.key, t)
  local a = 1
  if e.kind == "whelp" then
    if e.id == "whelp1" or e.id == "whelp4" then a = ramp(t, e.from, e.from + 0.35)   -- je Höhle bleibt einer (Phase 3)
    else a = window(t, e.from, 21.5, 0.35, 1.2) end
  elseif e.kind == "raid" then
    local dx, dy = fearOffset(e, t)
    x, y = clamp(x + dx, 0.02, 0.98), clamp(y + dy, 0.02, 0.98)
  end
  return x, y, a
end

function Scene.BossAir(t) return t > 11.2 and t < 20.0 end

-- Gefahrenflächen (x, y, Breite, Höhe, Art) mit Deckkraft zur Zeit t; nur sichtbare
function Scene.Overlays(t)
  local out = {}
  local grounded = window(t, 2.8, 10.6, 0.5, 0.5) + window(t, 20.6, 40, 0.5, 0.5)
  grounded = clamp(grounded, 0, 1)
  if grounded > 0.01 then
    out[#out + 1] = { id = "front", x = 0.44, y = 0.03, w = 0.12, h = 0.19, kind = "front", alpha = 0.30 * grounded }
    out[#out + 1] = { id = "tail", x = 0.455, y = 0.30, w = 0.09, h = 0.13, kind = "tail", alpha = 0.26 * grounded }
  end
  local br = window(t, Scene.EVENTS.breath - 0.2, Scene.EVENTS.breath + 1.8, 0.4, 0.4)
  if br > 0.01 then
    local pulse = 0.75 + 0.25 * math.sin(t * 9)
    out[#out + 1] = { id = "breath", x = 0.43, y = 0.06, w = 0.14, h = 0.80, kind = "breath", alpha = 0.40 * br * pulse }
  end
  local er = window(t, Scene.EVENTS.eruption - 0.6, Scene.EVENTS.eruption + 3.2, 0.5, 0.6)
  if er > 0.01 then
    local cracks = { { 0.30, 0.34, 0.012, 0.16 }, { 0.40, 0.55, 0.012, 0.14 }, { 0.58, 0.40, 0.012, 0.18 }, { 0.68, 0.60, 0.012, 0.14 }, { 0.50, 0.70, 0.012, 0.12 } }
    for k, c in ipairs(cracks) do
      local pulse = 0.7 + 0.3 * math.sin(t * 7 + k)
      out[#out + 1] = { id = "crack" .. k, x = c[1], y = c[2], w = c[3], h = c[4], kind = "crack", alpha = 0.7 * er * pulse }
    end
  end
  return out
end

-- Feuerball-Ring um einen Fernkämpfer: { id, u } mit u 0..1 (Fortschritt) oder nil
function Scene.Ring(t)
  local t0 = Scene.EVENTS.fireball
  if t < t0 or t > t0 + 1.6 then return nil end
  return { id = "ranged3", u = (t - t0) / 1.6 }
end

-- Einblendung des Ereignisnamens (Fähigkeit) oben in der Karte: Name und Deckkraft oder nil
Scene.BANNERS = {
  { name = "Onyxia fliegt auf", a = 11.0, b = 12.6 }, { name = "Fireball", a = 14.8, b = 16.6 }, { name = "Deep Breath", a = 16.6, b = 19.0 },
  { name = "Onyxia landet", a = 20.0, b = 21.4 }, { name = "Bellowing Roar", a = 23.0, b = 25.0 }, { name = "Eruption", a = 25.0, b = 28.0 },
}
function Scene.Banner(t)
  for _, b in ipairs(Scene.BANNERS) do
    if t >= b.a and t <= b.b then return b.name, window(t, b.a, b.b - 0.4, 0.25, 0.4) end
  end
  return nil, 0
end

function Scene.PhaseAt(boss, t)
  local idx = 1
  for i, p in ipairs(boss.phases) do if t >= p.t0 then idx = i end end
  return idx
end

-- "m:ss"
function Scene.Clock(t)
  t = math.max(0, math.floor(t + 0.0001))
  return string.format("%d:%02d", math.floor(t / 60), t % 60)
end

-- Welche Figur ist "du": erste Figur des Jobs (Slot 1)
function Scene.YouId(job)
  for _, e in ipairs(Scene.ENTITIES) do
    if e.job == job and e.slot == 1 then return e.id end
  end
  return nil
end
