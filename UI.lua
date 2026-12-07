-- Fenster des Raid-Guides im Stil von GuildHorizon (Farben, Flaechen, Schrift aus GuildHorizonAPI.GetUI()).
-- Links: animierte Karte des Bosskampfs (Abspielen, Zeitleiste, Phasen); rechts: dein Job je Klasse (Reiter "Mein Job",
-- "Klassen", "Gilde"). Alle Bewegungen kommen aus Scene.lua (reine Berechnung). UNVERIFIED im Client: Darstellung und Fluessigkeit.
local ADDON, RG = ...
if RG.blocked then return end

local API, Scene = RG.api, RG.Scene
local UI = API.GetUI()
if not UI then RG.blocked = true; return end
local create, surface, text, C = UI.create, UI.surface, UI.text, UI.COLORS

local S = { playing = false, t = 0, clock = 0, phase = 0, markers = {}, overlays = {}, blocks = {}, rows = {}, hl = {}, goal = {} }
RG.UI = S

local WIDTH, HEIGHT = 1020, 660
local STAGE_W, STAGE_H = 570, 340
-- Kartenbild (Seitenverhaeltnis 290:330) in der Mitte; der begehbare Boden der Kammer (ROOM) ist ein Teilstueck davon
local MAP_W, MAP_H, MAP_X, MAP_Y = 290, 330, 140, 5
local ROOM_X, ROOM_Y = MAP_X + 0.14 * MAP_W, MAP_Y + 0.07 * MAP_H
local ROOM_W, ROOM_H = 0.72 * MAP_W, 0.88 * MAP_H
local LEG_X = 440
local MAPTEX = "Interface\\AddOns\\" .. (RG.ADDON or "GuildHorizon_RaidGuide") .. "\\Media\\lair"
local LOGO = "Interface\\AddOns\\" .. (RG.ADDON or "GuildHorizon_RaidGuide") .. "\\Media\\logo"
local KIND_COLOR = { front = { 0.92, 0.26, 0.20 }, tail = { 0.96, 0.58, 0.20 }, breath = { 1.0, 0.36, 0.12 }, crack = { 1.0, 0.62, 0.20 } }
local GUILD_ROWS = 13

local function classColor(token) return (UI.CLASS_COLORS and UI.CLASS_COLORS[token]) or C.accent or { 1, 1, 1 } end
local function className(token) local c = RG.CLASS_BY_ID[token]; return c and c.name or tostring(token) end
local function setShown(w, on) if on then w:Show() else w:Hide() end end
local function level(f) local ok, l = pcall(f.GetFrameLevel, f); return (ok and tonumber(l)) or 1 end
local function lerp(a, b, u) return a + (b - a) * u end
local function mix(c1, c2, u) return { lerp(c1[1], c2[1], u), lerp(c1[2], c2[2], u), lerp(c1[3], c2[3], u) } end
local function boss() return RG.BOSSES[RG.DB().boss] or RG.BOSSES[RG.BOSS_ORDER[1]] end

local function dot(parent, size, col)
  local d = create("Frame", nil, parent); d:SetSize(size, size)
  d.n = UI.nine(d, "ARTWORK", col or C.idle, math.max(2, size / 2), 0)
  return d
end

local function rectTex(parent, layer)
  local t = parent:CreateTexture(nil, layer or "ARTWORK")
  return t
end
local function colorTex(t, r, g, b, a)
  if t.SetColorTexture then t:SetColorTexture(r, g, b, 1) else t:SetTexture(r, g, b, 1) end
  t:SetVertexColor(r, g, b, a or 1)
end

-- Schaltflaeche mit eigener Beschriftung; sel = gewaehlt
local function pickButton(parent, w, h, onclick)
  local b = create("Button", nil, parent); b:SetSize(w, h)
  b.surf = surface(b, "panel2", 7, "line")
  b.st = { hover = false, sel = false }
  local function apply() b.surf:SetRole((b.st.sel or b.st.hover) and "hover" or "panel2"); b.surf:SetEdge(b.st.sel and "accentHi" or "line") end
  b.apply = apply
  b:SetScript("OnEnter", function() b.st.hover = true; apply() end)
  b:SetScript("OnLeave", function() b.st.hover = false; apply() end)
  b:SetScript("OnClick", function(self, button) onclick(self, button) end)
  return b
end

local function tip(owner, lines)
  local t = GameTooltip
  if type(t) ~= "table" then return end
  pcall(function()
    t:SetOwner(owner, "ANCHOR_RIGHT"); t:ClearLines()
    for _, l in ipairs(lines) do t:AddLine(l) end
    t:Show()
  end)
end
local function untip() if type(GameTooltip) == "table" then pcall(function() GameTooltip:Hide() end) end end

local function jobColor(id) local j = RG.JOB_BY_ID[id]; return j and j.color or C.idle end

-- ---------------------------------------------------------------- Auswahl
local function sel() local db = RG.DB(); return db.class, db.job end

function S.Select(class, job)
  RG.Select(class, job)
  S.Refresh()
end

function S.SetTab(tab)
  RG.DB().tab = tab
  S.Refresh()
end

function S.Seek(t)
  S.t = math.max(0, math.min(Scene.DURATION, t))
  S.Render()
end

function S.Play()
  if S.t >= Scene.DURATION - 0.05 then S.t = 0 end
  S.playing = true
  S.RefreshControls()
end
function S.Pause() S.playing = false; S.RefreshControls() end
function S.Restart() S.t = 0; S.playing = true; S.Render(); S.RefreshControls() end
function S.SetSpeed(v) RG.DB().speed = v; S.RefreshControls() end

-- Zeit, zu der eine Faehigkeit gezeigt wird: Zeit der Seite, sonst Beginn der zugehoerigen Phase
local function abilityTime(name)
  local b = boss()
  local ab = RG.AbilityInfo(b, name)
  if ab and ab.phase then for _, p in ipairs(b.phases) do if p.id == ab.phase then return p.t0 + 0.4 end end end
  return 0
end

-- ---------------------------------------------------------------- Karte (Animation)
local function roomXY(x, y) return ROOM_X + x * ROOM_W, ROOM_Y + y * ROOM_H end

local function place(frame, x, y)
  local px, py = roomXY(x, y)
  frame:ClearAllPoints(); frame:SetPoint("CENTER", S.stage, "TOPLEFT", px, -py)
end

local function placeRect(tex, x, y, w, h)
  local px, py = roomXY(x, y)
  tex:ClearAllPoints()
  tex:SetPoint("TOPLEFT", S.stage, "TOPLEFT", px, -py)
  tex:SetSize(w * ROOM_W, h * ROOM_H)
end

-- Zeichnet die Karte zur Zeit S.t (nur Positionen und Farben, kein Neuaufbau)
function S.Render()
  if not S.stage then return end
  local t = S.t
  local class, job = sel()
  local youId = job and Scene.YouId(job)
  local air = Scene.BossAir(t)
  for _, e in ipairs(Scene.ENTITIES) do
    local m = S.markers[e.id]
    if m then
      local x, y, a = Scene.State(e, t)
      place(m, x, y)
      if e.kind == "boss" then
        local sz = air and 32 or 26
        if m.size ~= sz then m.size = sz; m:SetSize(sz, sz) end
        m.n:SetColor(air and { 0.98, 0.50, 0.36 } or { 0.86, 0.22, 0.18 })
      end
      if a <= 0.02 then m:Hide() else
        m:Show()
        if e.kind == "raid" then
          local mine = (e.id == youId)
          local same = (e.job == job)
          local col = mine and classColor(class) or jobColor(e.job)
          local al = mine and 1 or (same and 0.85 or 0.5)
          m.n:SetColor(col, al)
        elseif e.kind == "whelp" then
          m.n:SetColor({ 0.80, 0.45, 0.25 }, a)
        end
      end
    end
  end
  -- "Du": Ring und Beschriftung folgen der Figur
  local you = youId and S.markers[youId]
  if you and you:IsShown() then
    local x, y = Scene.State(Scene.BY_ID[youId], t)
    local pulse = 0.65 + 0.35 * math.sin(S.clock * 5)
    place(S.ring, x, y); S.ring:Show(); S.ring.n:SetColor(C.accentHi, pulse)
    local px, py = roomXY(x, y); S.you:ClearAllPoints(); S.you:SetPoint("TOP", S.stage, "TOPLEFT", px, -py - 9); S.you:Show()
  else S.ring:Hide(); S.you:Hide() end
  -- Feuerball-Ring
  local rg = Scene.Ring(t)
  if rg and S.markers[rg.id] then
    local x, y = Scene.State(Scene.BY_ID[rg.id], t)
    local sz = lerp(12, 44, rg.u)
    S.fire:SetSize(sz, sz); place(S.fire, x, y); S.fire:Show(); S.fire.n:SetColor({ 1, 0.5, 0.2 }, 0.55 * (1 - rg.u))
  else S.fire:Hide() end
  -- Gefahrenflaechen
  local used = {}
  for _, o in ipairs(Scene.Overlays(t)) do
    local tex = S.overlays[o.id]
    if tex then
      local col = KIND_COLOR[o.kind]
      placeRect(tex, o.x, o.y, o.w, o.h)
      tex:SetVertexColor(col[1], col[2], col[3], o.alpha); tex:Show(); used[o.id] = true
    end
  end
  for id, tex in pairs(S.overlays) do if not used[id] then tex:Hide() end end
  -- Ereignisname
  local name, al = Scene.Banner(t)
  if name then S.banner:SetText(name); S.banner:SetTextColor(1, 0.72, 0.4, al); S.banner:Show() else S.banner:Hide() end
  -- Zeit, Zeitleiste, Phase
  S.timeText:SetText(Scene.Clock(t) .. " / " .. Scene.Clock(Scene.DURATION))
  S.scrub.SetT(t)
  local b = boss()
  local pi = Scene.PhaseAt(b, t)
  if pi ~= S.phase then S.phase = pi; S.OnPhase() end
end

-- Phasenwechsel: Beschriftung, Phasenknoepfe, Aufgabenkarten (Hervorhebung blendet weich in S.Animate)
function S.OnPhase()
  local b = boss()
  local p = b.phases[S.phase]
  if not p then return end
  S.caption:SetText(p.name .. "\n" .. p.range)
  local lines = {}
  for _, a in ipairs(b.abilities) do
    if a.phase == p.id then lines[#lines + 1] = a.name .. "\n" .. a.rule .. "\n" end
  end
  if #lines == 0 then lines[1] = p.text end
  S.abil:SetText(table.concat(lines, "\n"))
  for i, btn in ipairs(S.phaseBtns) do btn.st.sel = (i == S.phase); btn.apply() end
  for i in ipairs(S.blocks) do S.goal[i] = (i == S.phase) and 1 or 0 end
end

-- Weiches Nachziehen (jede Bildaktualisierung): Hervorhebung der Aufgabenkarten, Fensteroptik
function S.Animate(dt)
  S.clock = S.clock + dt
  if RG.DB().mode ~= "raids" then
    if S.fade and S.fade < 1 then S.fade = math.min(1, S.fade + dt * 5); pcall(S.frame.SetAlpha, S.frame, S.fade) end
    return
  end
  if S.playing then
    S.t = S.t + dt * (RG.DB().speed or 1)
    if S.t >= Scene.DURATION then S.t = Scene.DURATION; S.playing = false; S.RefreshControls() end
    S.Render()
  elseif S.ring and S.ring:IsShown() then
    S.Render()   -- pulsierender Ring auch im Stillstand
  end
  local k = math.min(1, dt * 9)
  for i, blk in ipairs(S.blocks) do
    local cur, tgt = S.hl[i] or 0, S.goal[i] or 0
    if math.abs(cur - tgt) > 0.01 then
      cur = cur + (tgt - cur) * k; S.hl[i] = cur
      local fill = mix(C.panel2, C.hover, cur)
      blk.surf:SetColor(fill)
      if blk.surf.edge then blk.surf.edge:SetColor(mix(C.line, C.accentHi, cur)) end
      local nc = mix(C.muted, C.bone, cur)
      blk.name:SetTextColor(nc[1], nc[2], nc[3])
    end
  end
  if S.fade and S.fade < 1 then
    S.fade = math.min(1, S.fade + dt * 5)
    pcall(S.frame.SetAlpha, S.frame, S.fade)
  end
end

-- ---------------------------------------------------------------- Rechte Seite
local function jobLine(job)
  return (RG.JOB_BY_ID[job] and RG.JOB_BY_ID[job].name) or "?"
end

local function blockTip(i)
  local b = boss()
  local p = b.phases[i]
  local lines = { p.name .. "  ·  " .. p.range, p.text }
  for _, a in ipairs(b.abilities) do
    if a.phase == p.id then lines[#lines + 1] = a.name .. ": " .. a.text .. " " .. a.rule end
  end
  lines[#lines + 1] = "Klick: an den Anfang der Phase springen."
  return lines
end

local function refreshJob()
  local class, job = sel()
  local b = boss()
  -- Klassenfeld
  for _, cb in ipairs(S.classBtns) do cb.st.sel = (cb.class == class); cb.apply() end
  -- Jobs der Klasse
  local jobs = class and RG.CLASS_JOBS[class] or {}
  for k, jb in ipairs(S.jobBtns) do
    local id = jobs[k]
    if id then
      jb.job = id; jb.label:SetText(RG.JOB_BY_ID[id].name)
      local jc = jobColor(id); jb.label:SetTextColor(jc[1], jc[2], jc[3])
      jb.st.sel = (id == job); jb.apply(); jb:Show()
    else jb.job = nil; jb:Hide() end
  end
  local mine = RG.MyClass()
  if mine then
    S.mineBtn.label:SetText("Mein Charakter: " .. className(mine))
    S.mineBtn:Show()
  else S.mineBtn:Hide() end
  -- Titel und Aufgaben
  if class and job then
    S.jobTitle:SetText("Dein Job: " .. jobLine(job)); local jc = jobColor(job); S.jobTitle:SetTextColor(jc[1], jc[2], jc[3])
    S.jobSub:SetText(className(class) .. (S.forName and ("  ·  " .. S.forName) or ""))
  else
    S.jobTitle:SetText("Klasse wählen"); S.jobTitle:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    S.jobSub:SetText("Wähle oben deine Klasse, dann siehst du deinen Job in jeder Phase.")
  end
  local data = job and b.jobs[job]
  for i, blk in ipairs(S.blocks) do
    local p = b.phases[i]
    blk.name:SetText(p.name .. "  ·  " .. p.range)
    blk.body:SetText(data and data[p.id] or "")
  end
  if data then
    for k, kb in ipairs(S.killBtns) do
      local kd = data.killers[k]
      if kd then kb.kill = kd; kb.label:SetText(kd.name); kb:Show() else kb.kill = nil; kb:Hide() end
    end
    S.killHead:SetText("Das tötet dich")
  else
    for _, kb in ipairs(S.killBtns) do kb:Hide() end
    S.killHead:SetText("")
  end
end

local function memberRoster()
  local list = {}
  for _, m in ipairs(API.GetRoster()) do if RG.CLASS_BY_ID[m.class] then list[#list + 1] = m end end
  table.sort(list, function(a, b)
    if a.class ~= b.class then return className(a.class) < className(b.class) end
    return a.name < b.name
  end)
  return list
end
S.Members = memberRoster

local function refreshClasses()
  local counts = {}
  for _, m in ipairs(API.GetRoster()) do if m.class then counts[m.class] = (counts[m.class] or 0) + 1 end end
  local class = sel()
  for i, c in ipairs(RG.CLASSES) do
    local row = S.matrix[i]
    row.surf_sel = (c.id == class); row.st.sel = row.surf_sel; row.apply()
    row.count:SetText(tostring(counts[c.id] or 0))
    local a = (counts[c.id] or 0) > 0 and 1 or 0.4
    row.count:SetTextColor(C.text[1] * a, C.text[2] * a, C.text[3] * a)
    for k, j in ipairs(RG.JOBS) do
      local cell = row.cells[k]
      if RG.CanDo(c.id, j.id) then cell.n:SetColor(j.color); cell:Show() else cell:Hide() end
    end
  end
  -- Gilde je Job
  for k, j in ipairs(RG.JOBS) do
    local n, names = 0, {}
    for _, cid in ipairs(RG.JOB_CLASSES[j.id]) do n = n + (counts[cid] or 0) end
    local line = S.jobCount[k]
    line:SetText(j.name .. ": " .. n .. " Mitglied" .. (n == 1 and "" or "er") .. " möglich")
    local a = n > 0 and 1 or 0.5
    line:SetTextColor(j.color[1] * a, j.color[2] * a, j.color[3] * a)
  end
  local b = boss()
  for k, u in ipairs(b.utility) do
    local line = S.utilLines[k]
    local n = counts[u.class] or 0
    line:SetText(u.name .. " (" .. className(u.class) .. "): " .. n)
    local col = n > 0 and C.ok or C.warn
    line:SetTextColor(col[1], col[2], col[3])
  end
  S.guildNote:SetText(API.IsActive() and "" or "Keine Gilde erkannt – die Zahlen sind 0.")
end

local function refreshGuild()
  local list = memberRoster()
  local pages = math.max(1, math.ceil(#list / GUILD_ROWS))
  S.gpage = math.max(1, math.min(S.gpage or 1, pages))
  S.gpageText:SetText("Seite " .. S.gpage .. "/" .. pages .. "  ·  " .. #list .. " Mitglieder")
  for k, r in ipairs(S.rows) do
    local m = list[(S.gpage - 1) * GUILD_ROWS + k]
    if m then
      r.m = m; r:Show()
      local c = classColor(m.class)
      r.name:SetText(m.name); r.name:SetTextColor(c[1], c[2], c[3])
      local names = {}
      for _, j in ipairs(RG.CLASS_JOBS[m.class] or {}) do names[#names + 1] = RG.JOB_BY_ID[j].short end
      r.info:SetText(table.concat(names, " · "))
      r.st.sel = (S.forName == m.name); r.apply()
    else r.m = nil; r:Hide() end
  end
  S.gempty:SetText(#list == 0 and (API.IsActive() and "Kein Mitglied mit bekannter Klasse." or "Keine Gilde erkannt.") or "")
end

function S.RefreshControls()
  if not S.playBtn then return end
  local label = S.playing and "Pause" or (S.t >= Scene.DURATION - 0.05 and "Nochmal" or "Abspielen")
  S.playBtn.label:SetText(label)
  S.playBtn:SetActive(S.playing)
  local sp = RG.DB().speed or 1
  for v, b in pairs(S.speedBtns) do b:SetActive(v == sp) end
end

function S.SetMode(mode)
  RG.DB().mode = (mode == "dungeons") and "dungeons" or "raids"
  S.Refresh()
end

function S.Refresh()
  if not S.frame then return end
  local db = RG.DB()
  for id, btn in pairs(S.modeBtns) do btn:SetActive(id == db.mode) end
  setShown(S.raidPane, db.mode == "raids"); setShown(S.dunPane, db.mode == "dungeons")
  if db.mode == "dungeons" then
    if RG.DUI then RG.DUI.Refresh() end
    return
  end
  local b = boss()
  if not db.class then
    local mine = RG.MyClass()
    if mine then RG.Select(mine) else RG.Select("MAGE", "ranged") end
  end
  S.info:SetText(b.place .. "\n" .. b.players .. " Spieler\nRaid ab " .. b.opens)
  for id, tb in pairs(S.tabBtns) do tb:SetActive(id == db.tab) end
  setShown(S.pageJob, db.tab == "job"); setShown(S.pageClasses, db.tab == "classes"); setShown(S.pageGuild, db.tab == "guild")
  if db.tab == "job" then refreshJob() elseif db.tab == "classes" then refreshClasses() else refreshGuild() end
  S.RefreshControls()
  S.Render()
  S.OnPhase()
end

-- ---------------------------------------------------------------- Aufbau
local function buildStage(card)
  local st = create("Frame", nil, card)
  st:SetSize(STAGE_W, STAGE_H); st:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -42)
  st.surf = surface(st, "bg", 10, "line")
  S.stage = st
  -- Karte von Onyxias Hort (Media/lair.tga, Ausschnitt der Kammer); eigene Ebene unter Flaechen und Figuren
  local mapf = create("Frame", nil, st); mapf:SetSize(MAP_W, MAP_H); mapf:SetPoint("TOPLEFT", st, "TOPLEFT", MAP_X, -MAP_Y)
  local mt = mapf:CreateTexture(nil, "ARTWORK"); mt:SetAllPoints(mapf); mt:SetTexture(MAPTEX)
  S.mapTex = mt
  local ovf = create("Frame", nil, st); ovf:SetSize(MAP_W, MAP_H); ovf:SetPoint("TOPLEFT", st, "TOPLEFT", MAP_X, -MAP_Y)
  -- Gefahrenflaechen (unter den Figuren)
  for _, id in ipairs({ "front", "tail", "breath", "crack1", "crack2", "crack3", "crack4", "crack5" }) do
    local t = rectTex(ovf, "ARTWORK"); colorTex(t, 1, 1, 1, 0); t:Hide(); S.overlays[id] = t
  end
  local door = text(st, 10, "muted", "CENTER"); door:SetPoint("TOPLEFT", st, "TOPLEFT", MAP_X + MAP_W / 2 - 40, -(MAP_Y + MAP_H - 14)); door:SetWidth(80); door:SetText("Eingang")
  -- Linke Spalte: Phase und ihre Faehigkeiten
  S.caption = UI.wrap(text(st, 13, "bone", "LEFT", "display"), 124, 40); S.caption:SetPoint("TOPLEFT", st, "TOPLEFT", 10, -10)
  S.abil = UI.wrap(text(st, 11, "bone", "LEFT"), 124, 250); S.abil:SetPoint("TOPLEFT", st, "TOPLEFT", 10, -58)
  -- Ereignisname ueber der Karte
  S.banner = text(st, 15, "warn", "CENTER", "display"); S.banner:SetPoint("TOPLEFT", st, "TOPLEFT", MAP_X, -(MAP_Y + 6)); S.banner:SetWidth(MAP_W); S.banner:Hide()
  -- Ringe, Figuren
  S.fire = dot(st, 20, { 1, 0.5, 0.2 }); S.fire:Hide()
  S.ring = dot(st, 20, C.accentHi); S.ring:Hide()
  for _, e in ipairs(Scene.ENTITIES) do
    local size = e.size or (e.kind == "whelp" and 6 or 10)
    local m = dot(st, size, C.idle); m.size = size
    S.markers[e.id] = m
  end
  S.you = text(st, 11, "bone", "CENTER", "medium"); S.you:SetWidth(40); S.you:SetText("Du"); S.you:Hide()
  -- Rechte Spalte: Legende
  local lh = text(st, 11, "muted", "LEFT"); lh:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X, -10); lh:SetText("Legende")
  local ly = -32
  for _, j in ipairs(RG.JOBS) do
    local d = dot(st, 9, j.color); d:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X, ly)
    local lb = text(st, 12, "bone", "LEFT"); lb:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X + 16, ly + 1); lb:SetText(j.name); lb:SetWidth(110)
    ly = ly - 20
  end
  local wd = dot(st, 6, { 0.80, 0.45, 0.25 }); wd:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X + 1, ly - 1)
  local wl = text(st, 12, "bone", "LEFT"); wl:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X + 16, ly + 1); wl:SetText("Whelps"); wl:SetWidth(110)
  ly = ly - 20
  local bd = dot(st, 12, { 0.86, 0.22, 0.18 }); bd:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X - 1, ly - 1)
  local bl = text(st, 12, "bone", "LEFT"); bl:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X + 16, ly + 1); bl:SetText("Onyxia"); bl:SetWidth(110)
  S.info = UI.wrap(text(st, 11, "bone", "LEFT", "medium"), 124, 52); S.info:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X, -(STAGE_H - 140))
  local note = UI.wrap(text(st, 10, "muted", "LEFT"), 124, 70); note:SetPoint("TOPLEFT", st, "TOPLEFT", LEG_X, -(STAGE_H - 84))
  note:SetText("Die Karte ist ein Ausschnitt von Onyxias Hort. Wege und Zeiten sind schematisch.")
end

local function buildControls(card)
  local y = -392
  S.playBtn = UI.Button(card, "Abspielen", 120, 30, true, function() if S.playing then S.Pause() else S.Play() end end)
  S.playBtn:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y)
  local rs = UI.Button(card, "Von vorn", 100, 30, false, function() S.Restart() end)
  rs:SetPoint("LEFT", S.playBtn, "RIGHT", 8, 0)
  S.speedBtns = {}
  local prev = rs
  for _, v in ipairs({ 0.5, 1, 2 }) do
    local sb = UI.Button(card, (v == 0.5 and "0,5×") or (v == 1 and "1×") or "2×", 48, 30, false, function() S.SetSpeed(v) end)
    sb:SetPoint("LEFT", prev, "RIGHT", prev == rs and 18 or 4, 0)
    S.speedBtns[v] = sb; prev = sb
  end
  S.timeText = text(card, 13, "text", "RIGHT", "medium"); S.timeText:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, y - 8); S.timeText:SetWidth(100)
  -- Zeitleiste mit Phasenmarken; ziehen oder klicken springt
  local sc = create("Frame", nil, card); sc:SetSize(STAGE_W, 24); sc:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y - 44)
  local track = UI.pill(sc, STAGE_W, 8); track:SetPoint("LEFT", sc, "LEFT", 0, 0)
  local knob = dot(sc, 16, C.bone)
  local b = boss()
  for _, p in ipairs(b.phases) do
    if p.t0 > 0 then
      local tk = rectTex(sc, "OVERLAY"); tk:SetSize(2, 14)
      tk:SetPoint("CENTER", sc, "LEFT", STAGE_W * p.t0 / Scene.DURATION, 0)
      colorTex(tk, C.bone[1], C.bone[2], C.bone[3], 0.5)
    end
  end
  local api = {}
  function api.SetT(t)
    local u = t / Scene.DURATION
    track:SetValue(u, C.accent)
    knob:ClearAllPoints(); knob:SetPoint("CENTER", sc, "LEFT", u * STAGE_W, 0)
  end
  local hit = create("Button", nil, sc); hit:SetSize(STAGE_W + 16, 24); hit:SetPoint("LEFT", sc, "LEFT", -8, 0)
  local function seekToCursor()
    local okp, cx = pcall(GetCursorPosition)
    local scale, left = hit:GetEffectiveScale(), hit:GetLeft()
    if okp and type(cx) == "number" and scale and scale > 0 and left then
      S.Seek(((cx / scale) - (left + 8)) / STAGE_W * Scene.DURATION)
    end
  end
  hit:SetScript("OnMouseDown", function()
    S.wasPlaying = S.playing; S.playing = false; S.RefreshControls()
    seekToCursor()
    hit:SetScript("OnUpdate", function()
      seekToCursor()
      local okd, down = pcall(IsMouseButtonDown, "LeftButton")
      if okd and not down then hit:SetScript("OnUpdate", nil) end
    end)
  end)
  hit:SetScript("OnMouseUp", function() hit:SetScript("OnUpdate", nil) end)
  S.scrub = api; S.scrubHit = hit
  -- Phasenknoepfe
  S.phaseBtns = {}
  for i, p in ipairs(b.phases) do
    local pb = pickButton(card, 138, 28, function() S.Seek(p.t0 + 0.05); S.Play() end)
    pb:SetPoint("TOPLEFT", card, "TOPLEFT", 14 + (i - 1) * 144, y - 76)
    pb.label = text(pb, 12, "text", "CENTER", "medium"); pb.label:SetPoint("CENTER", pb, "CENTER", 0, 0); pb.label:SetText(p.name)
    local oe = pb:GetScript("OnEnter")
    pb:SetScript("OnEnter", function(self) if oe then oe(self) end; tip(self, blockTip(i)) end)
    local ol = pb:GetScript("OnLeave")
    pb:SetScript("OnLeave", function(self) if ol then ol(self) end; untip() end)
    S.phaseBtns[i] = pb
  end
  local src = UI.wrap(text(card, 11, "text", "LEFT"), STAGE_W, 28); src:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y - 114)
  src:SetText("Quelle: Classic WoW Forever (classicwowforever.com/boss-guides/onyxia/), CC BY 4.0, Stand 17.11.2026. Taktik und Karte sind schematisch und für WoW Forever (1.60.1) im Spiel nicht geprüft.")
end

local function buildJobPage(page)
  S.classBtns = {}
  for i, c in ipairs(RG.CLASSES) do
    local b = pickButton(page, 112, 28, function() S.forName = nil; S.Select(c.id) end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", ((i - 1) % 3) * 119, -((math.floor((i - 1) / 3)) * 30))
    b.class = c.id
    b.label = text(b, 12, classColor(c.id), "CENTER", "medium"); b.label:SetPoint("CENTER", b, "CENTER", 0, 0); b.label:SetText(c.name)
    S.classBtns[i] = b
  end
  S.jobBtns = {}
  for k = 1, 5 do
    local b = pickButton(page, 68, 28, function(self) if self.job then local class = sel(); S.Select(class, self.job) end end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 70.5, -94)
    b.label = text(b, 11, "text", "CENTER", "medium"); b.label:SetPoint("CENTER", b, "CENTER", 0, 0); b.label:SetWidth(64)
    S.jobBtns[k] = b
  end
  S.mineBtn = UI.Button(page, "Mein Charakter", 352, 24, false, function()
    local mine = RG.MyClass(); if mine then S.forName = nil; S.Select(mine) end
  end)
  S.mineBtn:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -124)
  S.jobTitle = text(page, 16, "bone", "LEFT", "display"); S.jobTitle:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -152); S.jobTitle:SetWidth(350)
  S.jobSub = UI.wrap(text(page, 11, "muted", "LEFT"), 350, 14); S.jobSub:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -172)
  S.blocks = {}
  for i = 1, 4 do
    local blk = create("Frame", nil, page); blk:SetSize(352, 64)
    blk:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -190 - (i - 1) * 66)
    blk.surf = surface(blk, "panel2", 8, "line")
    blk.name = text(blk, 12, "muted", "LEFT", "medium"); blk.name:SetPoint("TOPLEFT", blk, "TOPLEFT", 10, -6); blk.name:SetWidth(330)
    blk.body = UI.wrap(text(blk, 12, "bone", "LEFT"), 334, 44); blk.body:SetPoint("TOPLEFT", blk, "TOPLEFT", 10, -22)
    blk:EnableMouse(true)
    blk:SetScript("OnEnter", function(self) tip(self, blockTip(i)) end)
    blk:SetScript("OnLeave", untip)
    blk:SetScript("OnMouseUp", function() local p = boss().phases[i]; S.Seek(p.t0 + 0.05); S.Play() end)
    S.blocks[i] = blk
  end
  S.killHead = text(page, 12, "accentHi", "LEFT", "medium"); S.killHead:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -458)
  S.killBtns = {}
  for k = 1, 3 do
    local kb = pickButton(page, 114, 26, function(self)
      if not self.kill then return end
      S.Seek((self.kill.t or abilityTime(self.kill.name)) - 1.2); S.Play()
    end)
    kb:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 119, -476)
    kb.label = text(kb, 12, { 1, 0.7, 0.55 }, "CENTER", "medium"); kb.label:SetPoint("CENTER", kb, "CENTER", 0, 0); kb.label:SetWidth(108)
    kb:SetScript("OnEnter", function(self)
      self.st.hover = true; self.apply()
      local a = self.kill and RG.AbilityInfo(boss(), self.kill.name)
      if a then tip(self, { a.name, a.text, a.rule, "Klick: Szene abspielen." }) end
    end)
    kb:SetScript("OnLeave", function(self) self.st.hover = false; self.apply(); untip() end)
    S.killBtns[k] = kb
  end
end

local function buildClassesPage(page)
  local h = text(page, 11, "muted", "LEFT"); h:SetPoint("TOPLEFT", page, "TOPLEFT", 4, -2); h:SetText("Klasse")
  for k, j in ipairs(RG.JOBS) do
    local lb = text(page, 10, j.color, "CENTER", "medium"); lb:SetPoint("TOPLEFT", page, "TOPLEFT", 112 + (k - 1) * 48, -2); lb:SetWidth(48); lb:SetText(j.short)
  end
  local gh = text(page, 11, "muted", "RIGHT"); gh:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -2); gh:SetWidth(50); gh:SetText("Gilde")
  S.matrix = {}
  for i, c in ipairs(RG.CLASSES) do
    local r = pickButton(page, 352, 28, function() S.forName = nil; S.Select(c.id); S.SetTab("job") end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -18 - (i - 1) * 30)
    r.label = text(r, 12, classColor(c.id), "LEFT", "medium"); r.label:SetPoint("LEFT", r, "LEFT", 10, 0); r.label:SetWidth(96); r.label:SetText(c.name)
    r.cells = {}
    for k, j in ipairs(RG.JOBS) do
      local cell = dot(r, 12, j.color); cell:SetPoint("CENTER", r, "LEFT", 112 + (k - 1) * 48 + 24, 0); r.cells[k] = cell
    end
    r.count = text(r, 13, "text", "RIGHT", "medium"); r.count:SetPoint("RIGHT", r, "RIGHT", -10, 0); r.count:SetWidth(40)
    local oe = r:GetScript("OnEnter")
    r:SetScript("OnEnter", function(self)
      if oe then oe(self) end
      local names = {}
      for _, id in ipairs(RG.CLASS_JOBS[c.id]) do names[#names + 1] = RG.JOB_BY_ID[id].name end
      tip(self, { c.name, "Kann übernehmen: " .. table.concat(names, ", "), "Klick: Job dieser Klasse anzeigen." })
    end)
    local ol = r:GetScript("OnLeave")
    r:SetScript("OnLeave", function(self) if ol then ol(self) end; untip() end)
    S.matrix[i] = r
  end
  S.jobCount = {}
  local y0 = -18 - 9 * 30 - 10
  local ht = text(page, 12, "accentHi", "LEFT", "medium"); ht:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y0); ht:SetText("Deine Gilde je Job")
  for k = 1, #RG.JOBS do
    local l = text(page, 12, "text", "LEFT"); l:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y0 - 20 - (k - 1) * 18); l:SetWidth(344)
    S.jobCount[k] = l
  end
  S.utilLines = {}
  local y1 = y0 - 20 - #RG.JOBS * 18 - 8
  for k = 1, 2 do
    local l = text(page, 12, "text", "LEFT"); l:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y1 - (k - 1) * 18); l:SetWidth(344)
    S.utilLines[k] = l
  end
  S.guildNote = text(page, 11, "warn", "LEFT"); S.guildNote:SetPoint("TOPLEFT", page, "TOPLEFT", 4, y1 - 40); S.guildNote:SetWidth(344)
end

local function buildGuildPage(page)
  S.rows = {}
  for k = 1, GUILD_ROWS do
    local r = pickButton(page, 352, 26, function(self)
      local m = self.m; if not m then return end
      S.forName = m.name; S.Select(m.class); S.SetTab("job")
    end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(k - 1) * 28)
    r.name = text(r, 13, "text", "LEFT", "game"); r.name:SetPoint("LEFT", r, "LEFT", 10, 0); r.name:SetWidth(150)
    r.info = text(r, 11, "muted", "RIGHT"); r.info:SetPoint("RIGHT", r, "RIGHT", -10, 0); r.info:SetWidth(170)
    S.rows[k] = r
  end
  S.gempty = text(page, 12, "muted", "LEFT"); S.gempty:SetPoint("TOPLEFT", page, "TOPLEFT", 6, -8); S.gempty:SetWidth(330)
  S.gpageText = text(page, 11, "muted", "LEFT"); S.gpageText:SetPoint("TOPLEFT", page, "TOPLEFT", 40, -GUILD_ROWS * 28 - 8); S.gpageText:SetWidth(270)
  local pv = UI.Button(page, "‹", 28, 24, false, function() S.gpage = (S.gpage or 1) - 1; S.Refresh() end); pv:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -GUILD_ROWS * 28 - 4)
  local nx = UI.Button(page, "›", 28, 24, false, function() S.gpage = (S.gpage or 1) + 1; S.Refresh() end); nx:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -GUILD_ROWS * 28 - 4)
end

function S.Create()
  local parent = UIParent
  local f = create("Frame", "GuildHorizonRaidGuideFrame", parent)
  S.frame = f
  f:SetSize(WIDTH, HEIGHT)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  local pos = RG.DB().ui or {}
  f:SetPoint(pos.point or "CENTER", parent, pos.rel or "CENTER", pos.x or 30, pos.y or -20)
  f.surf = surface(f, "bg", 14, "accentDim")
  local bgt = f:CreateTexture(nil, "ARTWORK")
  bgt:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1); bgt:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
  UI.reg(function() UI.StyleBgTexture(bgt) end)
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local ok, point, _, rel, x, y = pcall(self.GetPoint, self)
    if ok then RG.DB().ui = { point = point, rel = rel, x = x, y = y } end
  end)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "GuildHorizonRaidGuideFrame") end

  -- Kopf
  local hdr = create("Frame", nil, f); hdr:SetSize(WIDTH, 76); hdr:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  if UI.divider then UI.divider(hdr, 20, -72, 0.9) else UI.glow(hdr, "BOTTOM", 16, -3, 0.9) end
  local logo = hdr:CreateTexture(nil, "ARTWORK"); logo:SetSize(60, 60); logo:SetPoint("TOPLEFT", hdr, "TOPLEFT", 16, -8); logo:SetTexture(LOGO)
  local title = text(hdr, 24, "bone", "LEFT", "display"); title:SetPoint("TOPLEFT", hdr, "TOPLEFT", 86, -14); title:SetText("RaidGuide")
  local slogan = text(hdr, 12, "muted", "LEFT", "display"); slogan:SetPoint("TOPLEFT", hdr, "TOPLEFT", 88, -44); slogan:SetText("Raids und Dungeons")
  local close = UI.Button(hdr, "×", 30, 30, "danger", function() f:Hide() end)
  close:SetPoint("TOPRIGHT", hdr, "TOPRIGHT", -16, -16)
  -- Bereiche: Raids | Dungeons
  S.modeBtns = {}
  local prevb = close
  for k = 2, 1, -1 do
    local m = ({ { "raids", "Raids" }, { "dungeons", "Dungeons" } })[k]
    local mb = UI.Button(hdr, m[2], 130, 30, false, function() S.SetMode(m[1]) end)
    mb:SetPoint("RIGHT", prevb, "LEFT", k == 2 and -24 or -6, 0)
    S.modeBtns[m[1]] = mb; prevb = mb
  end

  -- Bereich Raids: Karte und Steuerung links, Job rechts
  local rp = create("Frame", nil, f); rp:SetSize(WIDTH, HEIGHT); rp:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  S.raidPane = rp
  local lc = UI.card(rp, 16, -88, 598, 556)
  S.raidBtns = {}
  for k, e in ipairs(RG.RAID_LIST) do
    local rb = UI.Button(lc, e.name, 130, 26, false, function() end)
    rb:SetPoint("TOPLEFT", lc, "TOPLEFT", 14 + (k - 1) * 136, -10)
    if e.available then rb:SetActive(true) else rb.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
    S.raidBtns[k] = rb
  end
  local rnote = text(lc, 10, "muted", "RIGHT"); rnote:SetPoint("TOPRIGHT", lc, "TOPRIGHT", -16, -17); rnote:SetWidth(170); rnote:SetText("weitere Raids folgen")
  buildStage(lc)
  buildControls(lc)

  -- Rechte Karte: Reiter
  local rc = UI.card(rp, 626, -88, 378, 556)
  S.tabBtns = {}
  for k, tdef in ipairs({ { "job", "Mein Job" }, { "classes", "Klassen" }, { "guild", "Gilde" } }) do
    local b = UI.Button(rc, tdef[2], 112, 28, false, function() S.SetTab(tdef[1]) end)
    b:SetPoint("TOPLEFT", rc, "TOPLEFT", 12 + (k - 1) * 118, -12)
    S.tabBtns[tdef[1]] = b
  end
  S.pageJob = create("Frame", nil, rc); S.pageJob:SetSize(352, 500); S.pageJob:SetPoint("TOPLEFT", rc, "TOPLEFT", 14, -50)
  S.pageClasses = create("Frame", nil, rc); S.pageClasses:SetSize(352, 500); S.pageClasses:SetPoint("TOPLEFT", rc, "TOPLEFT", 14, -50)
  S.pageGuild = create("Frame", nil, rc); S.pageGuild:SetSize(352, 500); S.pageGuild:SetPoint("TOPLEFT", rc, "TOPLEFT", 14, -50)
  buildJobPage(S.pageJob); buildClassesPage(S.pageClasses); buildGuildPage(S.pageGuild)

  -- Bereich Dungeons (DungeonUI.lua)
  local dp = create("Frame", nil, f); dp:SetSize(WIDTH, HEIGHT); dp:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  S.dunPane = dp
  if RG.DUI then RG.DUI.Build(dp, { pickButton = pickButton, tip = tip, untip = untip }) end

  f:SetScript("OnUpdate", function(_, dt) S.Animate(dt or 0) end)
  f:SetScript("OnShow", function()
    pcall(UI.Reflow, 0); pcall(S.Refresh)
    S.fade = 0; pcall(f.SetAlpha, f, 0)
  end)
  f:Hide()
end

function S.Ensure()
  if S.frame then return true end
  local ok, err = pcall(S.Create)
  if not ok then S.frame = nil; RG.say("Fenster konnte nicht erstellt werden: " .. tostring(err)); return false end
  return true
end

function S.Show()
  if not S.Ensure() then return false end
  pcall(API.RequestRoster)
  S.frame:Show()
  S.Refresh()
  return true
end

function S.Toggle()
  if not S.Ensure() then return false end
  if S.frame:IsShown() then S.frame:Hide() else S.Show() end
  return true
end
