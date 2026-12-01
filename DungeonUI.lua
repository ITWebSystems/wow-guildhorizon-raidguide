-- Oberflaeche des Bereichs "Dungeons" (Reiter in der Kopfzeile neben "Raids"): Dungeon-Liste links, rechts Kapitel
-- Eingang, Bosse, Quests, Loot, Hinweise. Alle Inhalte stammen aus Dungeons/<id>.lua (erzeugt aus classicwowforever.com, CC BY 4.0).
-- Wird von UI.lua mit Hilfsfunktionen aufgebaut (D.Build). UNVERIFIED im Client: Darstellung und Tooltips.
local _, RG = ...
if RG.blocked then return end

local API = RG.api
local UI = API.GetUI()
if not UI then return end
local create, surface, text, C = UI.create, UI.surface, UI.text, UI.COLORS

local D = { chapter = "entrance", rows = {}, bossRows = {}, dropRows = {}, questRows = {}, stepRows = {}, lootRows = {}, chapBtns = {} }
RG.DUI = D

local QHEX = { common = "ffffffff", uncommon = "ff1eff00", rare = "ff0070dd", epic = "ffa335ee" }
local QRGB = { common = { 1, 1, 1 }, uncommon = { 0.12, 1, 0 }, rare = { 0.25, 0.6, 1 }, epic = { 0.72, 0.4, 0.96 } }   -- rare etwas heller als 0070dd (Lesbarkeit)
local SHORT = { WARRIOR = "Kr", PALADIN = "Pa", HUNTER = "Jä", ROGUE = "Sc", PRIEST = "Pr", SHAMAN = "Sh", MAGE = "Ma", WARLOCK = "He", DRUID = "Dr" }
local CHAPTERS = { { "entrance", "Eingang" }, { "bosses", "Bosse" }, { "quests", "Quests" }, { "loot", "Loot" }, { "notes", "Hinweise" } }
local DROP_ROWS, QUEST_ROWS, STEP_ROWS, LOOT_ROWS = 9, 8, 5, 15

local H   -- Hilfsfunktionen aus UI.lua

local function data() return RG.DungeonData(RG.DB().dungeon) end
local function classColor(token) return (UI.CLASS_COLORS and UI.CLASS_COLORS[token]) or C.accent or { 1, 1, 1 } end
local function hex(c) return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local function setShown(w, on) if on then w:Show() else w:Hide() end end

-- Klassen, die den Gegenstand tragen koennen, als farbige Kuerzel; nil = alle
function RG.CanUse(item, class)
  if not item.usable then return true end
  local low = string.lower(tostring(class))
  for _, c in ipairs(item.usable) do if c == low then return true end end
  return false
end
local function classText(item)
  if not item.usable then return "alle" end
  local out = {}
  for _, c in ipairs(RG.CLASSES) do
    if RG.CanUse(item, c.id) then out[#out + 1] = hex(classColor(c.id)) .. SHORT[c.id] .. "|r" end
  end
  return table.concat(out, " ")
end

local function rosterCounts()
  local n = {}
  for _, m in ipairs(API.GetRoster()) do if m.class then n[m.class] = (n[m.class] or 0) + 1 end end
  return n
end

local function itemById(d, id)
  d.byId = d.byId or {}
  if not d.byId[id] then for _, it in ipairs(d.items) do d.byId[it.id] = it end end
  return d.byId[id]
end

-- Tooltip-Zeilen eines Gegenstands aus den Kartendaten (Werte/Voraussetzungen kommen englisch bzw. uebersetzt aus der Quelle)
function D.ItemLines(it)
  local col = hex(QRGB[it.q] or QRGB.common)
  local lines = { col .. it.name .. "|r" }
  if it.en and it.en ~= it.name then lines[#lines + 1] = it.en end
  local card = it.card or {}
  if card.bind then lines[#lines + 1] = card.bind end
  if card.unique then lines[#lines + 1] = card.unique end
  if it.slot and it.slot ~= "" then lines[#lines + 1] = it.slot end
  if card.dmg then lines[#lines + 1] = string.format("%d - %d Schaden   Tempo %.2f", card.dmg[1], card.dmg[2], card.speed or 0) end
  if card.dps then lines[#lines + 1] = string.format("(%.1f Schaden pro Sekunde)", card.dps) end
  if card.armor then lines[#lines + 1] = card.armor .. " Rüstung" end
  for _, s in ipairs(card.stats or {}) do lines[#lines + 1] = "+" .. s[2] .. " " .. s[1] end
  if card.names then lines[#lines + 1] = "Werte: " .. table.concat(card.names, ", ") .. " (Zahlen nicht bestätigt)" end
  for _, r in ipairs(card.req or {}) do lines[#lines + 1] = r end
  if it.level then lines[#lines + 1] = "Gegenstandsstufe " .. it.level end
  for _, e in ipairs(card.effects or {}) do lines[#lines + 1] = e end
  lines[#lines + 1] = "Nutzbar: " .. classText(it)
  local counts = rosterCounts()
  if API.IsActive() then
    local n = 0
    for _, c in ipairs(RG.CLASSES) do if RG.CanUse(it, c.id) then n = n + (counts[c.id] or 0) end end
    lines[#lines + 1] = "Gilde: " .. n .. " Mitglied" .. (n == 1 and "" or "er") .. " können das tragen"
  end
  return lines
end

-- ---------------------------------------------------------------- Hilfen fuer Zeilen
local function pager(parent, x, y, onPrev, onNext)
  local p = {}
  p.prev = UI.Button(parent, "‹", 28, 24, false, onPrev); p.prev:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  p.label = text(parent, 11, "muted", "CENTER"); p.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 32, y - 6); p.label:SetWidth(100)
  p.next = UI.Button(parent, "›", 28, 24, false, function() onNext() end); p.next:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 136, y)
  function p.Set(page, pages)
    p.label:SetText(pages > 1 and ("Seite " .. page .. "/" .. pages) or "")
    setShown(p.prev, pages > 1); setShown(p.next, pages > 1)
  end
  return p
end

local function clampPage(page, count, per) local pages = math.max(1, math.ceil(count / per)); return math.max(1, math.min(page or 1, pages)), pages end

-- ---------------------------------------------------------------- Kapitel: Eingang
local function buildEntrance(page)
  local E = {}
  D.E = E
  E.lead = UI.wrap(text(page, 12, "text", "LEFT"), 726, 36); E.lead:SetPoint("TOPLEFT", page, "TOPLEFT", 2, 0)
  E.routes = {}
  for k = 1, 2 do
    local box = create("Frame", nil, page); box:SetSize(358, 134); box:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 368, -42)
    box.surf = surface(box, "panel2", 8, "line")
    local h = text(box, 13, "accentHi", "LEFT", "medium"); h:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -9); h:SetWidth(334)
    local sub = text(box, 11, "muted", "LEFT"); sub:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -28); sub:SetWidth(334)
    local body = UI.wrap(text(box, 11, "text", "LEFT"), 334, 90); body:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -46)
    E.routes[k] = { head = h, sub = sub, body = body }
  end
  E.summary = UI.wrap(text(page, 11, "muted", "LEFT"), 726, 32); E.summary:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -184)
  E.prepHead = text(page, 13, "accentHi", "LEFT", "medium"); E.prepHead:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -222); E.prepHead:SetText("Bevor du losziehst")
  E.prep = {}
  for k = 1, 4 do
    local box = create("Frame", nil, page); box:SetSize(358, 90)
    box:SetPoint("TOPLEFT", page, "TOPLEFT", ((k - 1) % 2) * 368, -244 - math.floor((k - 1) / 2) * 96)
    box.surf = surface(box, "panel2", 8, "line")
    local h = text(box, 12, "bone", "LEFT", "medium"); h:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -8); h:SetWidth(334)
    local body = UI.wrap(text(box, 11, "text", "LEFT"), 334, 66); body:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -26)
    E.prep[k] = { box = box, head = h, body = body }
  end
end

local function refreshEntrance(d)
  local E, en = D.E, d.entrance
  E.lead:SetText(d.lead)
  for k, r in ipairs(en.routes) do
    local w = E.routes[k]
    w.head:SetText(r.faction); w.sub:SetText(r.title)
    local lines = {}
    for i, s in ipairs(r.steps) do lines[#lines + 1] = i .. ".  " .. s end
    w.body:SetText(table.concat(lines, "\n"))
  end
  E.summary:SetText(en.summary .. "  Eingang bei etwa " .. en.zoneX .. " / " .. en.zoneY .. " auf der Karte (" .. en.zoneName .. ").")
  for k, w in ipairs(E.prep) do
    local p = en.prep[k]
    if p then w.head:SetText(p.title); w.body:SetText(p.text); w.box:Show() else w.box:Hide() end
  end
end

-- ---------------------------------------------------------------- Kapitel: Bosse
local KIND_COLOR = { final = { 0.95, 0.35, 0.28 }, boss = { 0.96, 0.72, 0.28 }, optional = { 0.62, 0.62, 0.66 } }

local function dropsUpTo(d, n, class)
  local all, mine = 0, 0
  for _, b in ipairs(d.bosses) do
    if b.n <= n then
      for _, id in ipairs(b.drops) do
        all = all + 1
        local it = itemById(d, id)
        if it and class and RG.CanUse(it, class) then mine = mine + 1 end
      end
    end
  end
  return all, mine
end

local function buildBosses(page)
  local B = {}
  D.B = B
  for k = 1, 14 do
    local r = H.pickButton(page, 226, 26, function(self) D.SelectBoss(self.n) end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(k - 1) * 28)
    r.num = text(r, 12, "text", "CENTER", "medium"); r.num:SetPoint("LEFT", r, "LEFT", 4, 0); r.num:SetWidth(24)
    r.name = text(r, 12, "text", "LEFT", "game"); r.name:SetPoint("LEFT", r, "LEFT", 32, 0); r.name:SetWidth(190)
    D.bossRows[k] = r
  end
  B.title = text(page, 18, "bone", "LEFT", "display"); B.title:SetPoint("TOPLEFT", page, "TOPLEFT", 244, 0); B.title:SetWidth(486)
  B.tag = text(page, 11, "accentHi", "LEFT"); B.tag:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -26); B.tag:SetWidth(484)
  B.tactic = UI.wrap(text(page, 12, "text", "LEFT"), 484, 64); B.tactic:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -46)
  B.roles = UI.wrap(text(page, 11, "text", "LEFT"), 484, 52); B.roles:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -112)
  B.dropHead = text(page, 12, "accentHi", "LEFT", "medium"); B.dropHead:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -168)
  for k = 1, DROP_ROWS do
    local r = H.pickButton(page, 484, 24, function() end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -188 - (k - 1) * 25)
    r.name = text(r, 12, "text", "LEFT", "game"); r.name:SetPoint("LEFT", r, "LEFT", 8, 0); r.name:SetWidth(180)
    r.slot = text(r, 10, "muted", "LEFT"); r.slot:SetPoint("LEFT", r, "LEFT", 192, 0); r.slot:SetWidth(100)
    r.cls = text(r, 10, "text", "RIGHT"); r.cls:SetPoint("RIGHT", r, "RIGHT", -8, 0); r.cls:SetWidth(180)
    local oe = r:GetScript("OnEnter")
    r:SetScript("OnEnter", function(self) if oe then oe(self) end; if self.it then H.tip(self, D.ItemLines(self.it)) end end)
    local ol = r:GetScript("OnLeave")
    r:SetScript("OnLeave", function(self) if ol then ol(self) end; H.untip() end)
    D.dropRows[k] = r
  end
  B.pager = pager(page, 246, -416, function() D.dropPage = (D.dropPage or 1) - 1; D.Refresh() end, function() D.dropPage = (D.dropPage or 1) + 1; D.Refresh() end)
  B.total = text(page, 11, "muted", "LEFT"); B.total:SetPoint("TOPLEFT", page, "TOPLEFT", 420, -422); B.total:SetWidth(310)
end

function D.SelectBoss(n) RG.DB().boss_n = n; D.dropPage = 1; D.Refresh() end

local function refreshBosses(d)
  local B, db = D.B, RG.DB()
  local n = math.max(1, math.min(db.boss_n or 1, #d.bosses))
  db.boss_n = n
  for k, r in ipairs(D.bossRows) do
    local b = d.bosses[k]
    if b then
      r.n = b.n; r:Show()
      local kc = KIND_COLOR[b.kind] or KIND_COLOR.boss
      r.num:SetText(tostring(b.n)); r.num:SetTextColor(kc[1], kc[2], kc[3])
      r.name:SetText(b.name)
      r.st.sel = (b.n == n); r.apply()
    else r:Hide() end
  end
  local b = d.bosses[n]
  B.title:SetText(b.name)
  B.tag:SetText(b.kindLabel .. ((b.kind == "optional" and string.lower(b.kindLabel) ~= "optional") and "  ·  optional" or ""))
  B.tactic:SetText(b.tactic)
  local rl = {}
  for _, r in ipairs(b.roles) do rl[#rl + 1] = r.role .. ": " .. r.text end
  B.roles:SetText(table.concat(rl, "\n"))
  local class = db.dclass
  local per = DROP_ROWS
  D.dropPage = D.dropPage or 1
  local page, pages = clampPage(D.dropPage, #b.drops, per); D.dropPage = page
  B.dropHead:SetText(#b.drops > 0 and ("Beute (" .. #b.drops .. ")") or "Keine seltenen Drops in der Liste")
  for k, r in ipairs(D.dropRows) do
    local it = b.drops[(page - 1) * per + k] and itemById(d, b.drops[(page - 1) * per + k])
    if it then
      r.it = it; r:Show()
      local c = QRGB[it.q] or QRGB.common
      local dim = (class and not RG.CanUse(it, class)) and 0.4 or 1
      r.name:SetText(it.name); r.name:SetTextColor(c[1] * dim, c[2] * dim, c[3] * dim)
      r.slot:SetText(it.slot or "")
      r.cls:SetText(classText(it))
    else r.it = false; r:Hide() end
  end
  B.pager.Set(page, pages)
  local all, mine = dropsUpTo(d, n, class)
  B.total:SetText("Bis hier: " .. all .. " Drops" .. (class and (", " .. mine .. " für " .. (RG.CLASS_BY_ID[class] and RG.CLASS_BY_ID[class].name or class)) or ""))
end

-- ---------------------------------------------------------------- Kapitel: Quests
local function questList(d)
  local f = RG.DB().faction
  local out = {}
  for _, q in ipairs(d.quests) do
    if f == nil or q.faction == f or q.faction == "Both" then out[#out + 1] = q end
  end
  return out
end

local FACTION_BTN = { { nil, "Alle" }, { "Alliance", "Allianz" }, { "Horde", "Horde" } }

local function buildQuests(page)
  local Q = {}
  D.Q = Q
  Q.fbtn = {}
  for k, f in ipairs(FACTION_BTN) do
    local b = UI.Button(page, f[2], 74, 24, false, function() RG.DB().faction = f[1]; D.questN = 1; D.Refresh() end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 78, 0)
    Q.fbtn[k] = b
  end
  for k = 1, QUEST_ROWS do
    local r = H.pickButton(page, 232, 44, function(self) D.questN = self.qi; D.stepPage = 1; D.Refresh() end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30 - (k - 1) * 46)
    r.name = text(r, 12, "text", "LEFT", "game"); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -6); r.name:SetWidth(216)
    r.meta = text(r, 10, "muted", "LEFT"); r.meta:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -24); r.meta:SetWidth(216)
    D.questRows[k] = r
  end
  Q.title = text(page, 17, "bone", "LEFT", "display"); Q.title:SetPoint("TOPLEFT", page, "TOPLEFT", 246, 0); Q.title:SetWidth(484)
  Q.meta = text(page, 11, "accentHi", "LEFT"); Q.meta:SetPoint("TOPLEFT", page, "TOPLEFT", 248, -24); Q.meta:SetWidth(482)
  Q.note = UI.wrap(text(page, 11, "text", "LEFT"), 484, 46); Q.note:SetPoint("TOPLEFT", page, "TOPLEFT", 248, -42)
  Q.giver = text(page, 11, "muted", "LEFT"); Q.giver:SetPoint("TOPLEFT", page, "TOPLEFT", 248, -92); Q.giver:SetWidth(482)
  for k = 1, STEP_ROWS do
    local r = create("Frame", nil, page); r:SetSize(484, 52); r:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -110 - (k - 1) * 54)
    r.surf = surface(r, "panel2", 7, "line")
    r.mark = text(r, 13, "accentHi", "CENTER", "medium"); r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -6); r.mark:SetWidth(24)
    r.title = UI.wrap(text(r, 11, "bone", "LEFT", "medium"), 440, 28); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 34, -5)
    r.sub = UI.wrap(text(r, 10, "muted", "LEFT"), 440, 24); r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 34, -34)
    D.stepRows[k] = r
  end
  Q.pager = pager(page, 246, -382, function() D.stepPage = (D.stepPage or 1) - 1; D.Refresh() end, function() D.stepPage = (D.stepPage or 1) + 1; D.Refresh() end)
  Q.reward = UI.wrap(text(page, 11, "text", "LEFT"), 310, 26); Q.reward:SetPoint("TOPLEFT", page, "TOPLEFT", 420, -384)
  Q.rewardRows = {}
  for k = 1, 4 do
    local r = H.pickButton(page, 242, 22, function() end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 246 + ((k - 1) % 2) * 244, -410 - math.floor((k - 1) / 2) * 24)
    r.name = text(r, 11, "text", "LEFT", "game"); r.name:SetPoint("LEFT", r, "LEFT", 8, 0); r.name:SetWidth(226)
    local oe = r:GetScript("OnEnter")
    r:SetScript("OnEnter", function(self) if oe then oe(self) end; if self.it then H.tip(self, D.ItemLines(self.it)) end end)
    local ol = r:GetScript("OnLeave")
    r:SetScript("OnLeave", function(self) if ol then ol(self) end; H.untip() end)
    Q.rewardRows[k] = r
  end
end

local MARK_COLOR = { start = { 0.96, 0.82, 0.3 }, turnin = { 0.96, 0.82, 0.3 }, prereq = { 0.62, 0.62, 0.66 } }

local function refreshQuests(d)
  local Q, db = D.Q, RG.DB()
  for k, f in ipairs(FACTION_BTN) do Q.fbtn[k]:SetActive(db.faction == f[1]) end
  local list = questList(d)
  D.questN = math.max(1, math.min(D.questN or 1, math.max(#list, 1)))
  for k, r in ipairs(D.questRows) do
    local q = list[k]
    if q then
      r.qi = k; r:Show()
      r.name:SetText(q.name)
      r.meta:SetText(q.factionLabel .. "  ·  Stufe " .. q.level)
      r.st.sel = (k == D.questN); r.apply()
    else r.qi = false; r:Hide() end
  end
  local q = list[D.questN]
  if not q then Q.title:SetText("Keine Quests"); return end
  Q.title:SetText(q.name)
  Q.meta:SetText(q.factionLabel .. "  ·  " .. table.concat(q.meta, "  ·  "))
  Q.note:SetText(q.note)
  Q.giver:SetText("Annehmen bei " .. q.giver .. ", " .. q.giverZone .. " (" .. string.format("%.1f", q.giverX) .. ", " .. string.format("%.1f", q.giverY) .. ")")
  local page, pages = clampPage(D.stepPage, #q.steps, STEP_ROWS); D.stepPage = page
  for k, r in ipairs(D.stepRows) do
    local st = q.steps[(page - 1) * STEP_ROWS + k]
    if st then
      r:Show()
      r.mark:SetText(st.mark)
      local mc = MARK_COLOR[st.kind] or { 0.9, 0.9, 0.9 }
      r.mark:SetTextColor(mc[1], mc[2], mc[3])
      r.title:SetText(st.title)
      local sub = {}
      if st.text then sub[#sub + 1] = st.text end
      if st.where then sub[#sub + 1] = st.where .. (st.coords and (" (" .. st.coords .. ")") or "") end
      if st.boss and d.bosses[st.boss] then sub[#sub + 1] = "Boss " .. st.boss .. ": " .. d.bosses[st.boss].name end
      if st.item then sub[#sub + 1] = "Gegenstand: " .. st.item.name end
      r.sub:SetText(table.concat(sub, "  ·  "))
    else r:Hide() end
  end
  Q.pager.Set(page, pages)
  local rep = table.concat(q.rep or {}, "  ·  ")
  Q.reward:SetText((q.rewardLabel and (q.rewardLabel .. ": ") or "") .. (rep ~= "" and rep or ""))
  for k, r in ipairs(Q.rewardRows) do
    local it = q.rewards[k] and itemById(d, q.rewards[k])
    if it then
      r.it = it; r:Show()
      local c = QRGB[it.q] or QRGB.common
      r.name:SetText(it.name); r.name:SetTextColor(c[1], c[2], c[3])
    else r.it = false; r:Hide() end
  end
end

-- ---------------------------------------------------------------- Kapitel: Loot
local function lootEntries(d)
  local class = RG.DB().dclass
  local out = {}
  for _, g in ipairs(d.lootGroups) do
    local items = {}
    for _, id in ipairs(g.items) do
      local it = itemById(d, id)
      if it and (not class or RG.CanUse(it, class)) then items[#items + 1] = it end
    end
    if #items > 0 then
      out[#out + 1] = { head = g.title, count = #items }
      for _, it in ipairs(items) do out[#out + 1] = { it = it } end
    end
  end
  return out
end

local function buildLoot(page)
  local L = {}
  D.L = L
  L.btn = {}
  local labels = { { nil, "Alle" } }
  for _, c in ipairs(RG.CLASSES) do labels[#labels + 1] = { c.id, c.name } end
  for k, f in ipairs(labels) do
    local b = H.pickButton(page, 70, 38, function() RG.DB().dclass = f[1]; D.lootPage = 1; D.dropPage = 1; D.Refresh() end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 73, 0)
    b.cid = f[1] or false
    b.label = text(b, 11, f[1] and classColor(f[1]) or "text", "CENTER", "medium"); b.label:SetPoint("TOP", b, "TOP", 0, -5); b.label:SetWidth(66); b.label:SetText(f[2])
    b.count = text(b, 11, "muted", "CENTER"); b.count:SetPoint("TOP", b, "TOP", 0, -21); b.count:SetWidth(66)
    L.btn[k] = b
  end
  for k = 1, LOOT_ROWS do
    local r = H.pickButton(page, 730, 24, function() end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -46 - (k - 1) * 25)
    r.name = text(r, 12, "text", "LEFT", "game"); r.name:SetPoint("LEFT", r, "LEFT", 10, 0); r.name:SetWidth(280)
    r.slot = text(r, 10, "muted", "LEFT"); r.slot:SetPoint("LEFT", r, "LEFT", 300, 0); r.slot:SetWidth(150)
    r.cls = text(r, 10, "text", "RIGHT"); r.cls:SetPoint("RIGHT", r, "RIGHT", -10, 0); r.cls:SetWidth(260)
    local oe = r:GetScript("OnEnter")
    r:SetScript("OnEnter", function(self) if oe then oe(self) end; if self.it then H.tip(self, D.ItemLines(self.it)) end end)
    local ol = r:GetScript("OnLeave")
    r:SetScript("OnLeave", function(self) if ol then ol(self) end; H.untip() end)
    D.lootRows[k] = r
  end
  L.pager = pager(page, 0, -424, function() D.lootPage = (D.lootPage or 1) - 1; D.Refresh() end, function() D.lootPage = (D.lootPage or 1) + 1; D.Refresh() end)
  L.note = text(page, 10, "muted", "LEFT"); L.note:SetPoint("TOPLEFT", page, "TOPLEFT", 180, -430); L.note:SetWidth(550)
end

local function refreshLoot(d)
  local L, db = D.L, RG.DB()
  local entries = lootEntries(d)
  local page, pages = clampPage(D.lootPage, #entries, LOOT_ROWS); D.lootPage = page
  for k, b in ipairs(L.btn) do
    local cid = b.cid or nil
    b.st.sel = (cid == db.dclass); b.apply()
    b.count:SetText(cid and tostring(d.classCounts[string.lower(cid)] or 0) or tostring(D.total(d)))
  end
  for k, r in ipairs(D.lootRows) do
    local e = entries[(page - 1) * LOOT_ROWS + k]
    if e and e.head then
      r.it = false; r:Show()
      r.name:SetText(e.head .. "  (" .. e.count .. ")"); r.name:SetTextColor(C.accentHi[1], C.accentHi[2], C.accentHi[3])
      r.slot:SetText(""); r.cls:SetText("")
    elseif e then
      r.it = e.it; r:Show()
      local c = QRGB[e.it.q] or QRGB.common
      r.name:SetText(e.it.name); r.name:SetTextColor(c[1], c[2], c[3])
      r.slot:SetText(e.it.slot or ""); r.cls:SetText(classText(e.it))
    else r.it = false; r:Hide() end
  end
  L.pager.Set(page, pages)
  L.note:SetText("Zahl an der Klasse: Drops, die sie tragen kann (laut Quelle). Mit der Maus über einen Gegenstand siehst du die Werte.")
end

-- ---------------------------------------------------------------- Kapitel: Hinweise
local function buildNotes(page)
  local N = {}
  D.N = N
  N.h1 = text(page, 13, "accentHi", "LEFT", "medium"); N.h1:SetPoint("TOPLEFT", page, "TOPLEFT", 2, 0); N.h1:SetText("Was sich ändern kann")
  N.change = UI.wrap(text(page, 11, "text", "LEFT"), 726, 70); N.change:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -22)
  N.loot = UI.wrap(text(page, 11, "muted", "LEFT"), 726, 44); N.loot:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -96)
  N.h2 = text(page, 13, "accentHi", "LEFT", "medium"); N.h2:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -146); N.h2:SetText("Questgeber nach Gebiet")
  N.givers = UI.wrap(text(page, 11, "text", "LEFT"), 726, 110); N.givers:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -168)
  N.h3 = text(page, 13, "accentHi", "LEFT", "medium"); N.h3:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -290); N.h3:SetText("Quellen")
  N.src = UI.wrap(text(page, 11, "text", "LEFT"), 726, 100); N.src:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -312)
end

local function refreshNotes(d)
  local N = D.N
  local lines = {}
  for _, u in ipairs(d.unconfirmed) do lines[#lines + 1] = "•  " .. u end
  N.change:SetText(table.concat(lines, "\n"))
  N.loot:SetText(d.lootNote)
  local zones, order = {}, {}
  for _, p in ipairs(d.pickups) do
    if not zones[p.zone] then zones[p.zone] = {}; order[#order + 1] = p.zone end
    table.insert(zones[p.zone], p.quest .. " – " .. p.giver)
  end
  local gl = {}
  for _, z in ipairs(order) do gl[#gl + 1] = z .. ": " .. table.concat(zones[z], ";  ") end
  N.givers:SetText(table.concat(gl, "\n"))
  local sl = { d.sourcesText }
  for _, s in ipairs(d.sources) do sl[#sl + 1] = "•  " .. s.title .. " – " .. s.coverage .. "  (" .. s.url .. ")" end
  sl[#sl + 1] = d.credit
  sl[#sl + 1] = "Inhalte: Classic WoW Forever, " .. d.url .. " (CC BY 4.0), frei ins Deutsche übertragen; Werte und Voraussetzungen der Gegenstände stammen englisch aus der Quelle."
  N.src:SetText(table.concat(sl, "\n"))
end

-- ---------------------------------------------------------------- Liste links und Rahmen
function D.total(d)
  local n = 0
  for _, g in ipairs(d.lootGroups) do n = n + #g.items end
  return n
end

function D.SelectDungeon(id) RG.DB().dungeon = id; D.dropPage, D.lootPage, D.questN, D.stepPage = 1, 1, 1, 1; D.Refresh() end
function D.SetChapter(id) RG.DB().chapter = id; D.Refresh() end

function D.Build(pane, helpers)
  H = helpers
  D.pane = pane
  -- links: Dungeon-Liste
  local lc = UI.card(pane, 16, -88, 214, 556)
  local lt = text(lc, 14, "accentHi", "LEFT", "display"); lt:SetPoint("TOPLEFT", lc, "TOPLEFT", 18, -14); lt:SetText("Dungeons")
  for k, e in ipairs(RG.DUNGEON_LIST) do
    local r = H.pickButton(lc, 194, 50, function(self) D.SelectDungeon(self.did) end)
    r:SetPoint("TOPLEFT", lc, "TOPLEFT", 10, -42 - (k - 1) * 54)
    r.did = e.id
    r.name = text(r, 13, "text", "LEFT", "medium"); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -8); r.name:SetWidth(176)
    r.sub = text(r, 10, "muted", "LEFT"); r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -28); r.sub:SetWidth(176)
    D.rows[k] = r
  end
  local fn = UI.wrap(text(lc, 10, "muted", "LEFT"), 190, 80); fn:SetPoint("BOTTOMLEFT", lc, "BOTTOMLEFT", 14, 14)
  fn:SetText("Stufenbereiche laut classicwowforever.com. „Noch ohne Daten“ heißt: bisher nicht in das Addon übernommen.")
  -- rechts: Kopf, Kapitel
  local rc = UI.card(pane, 242, -88, 762, 556)
  D.title = text(rc, 20, "bone", "LEFT", "display"); D.title:SetPoint("TOPLEFT", rc, "TOPLEFT", 18, -12); D.title:SetWidth(420)
  D.meta = text(rc, 11, "muted", "RIGHT"); D.meta:SetPoint("TOPRIGHT", rc, "TOPRIGHT", -18, -18); D.meta:SetWidth(320)
  for k, c in ipairs(CHAPTERS) do
    local b = UI.Button(rc, c[2], 138, 28, false, function() D.SetChapter(c[1]) end)
    b:SetPoint("TOPLEFT", rc, "TOPLEFT", 16 + (k - 1) * 144, -52)
    D.chapBtns[c[1]] = b
  end
  D.pages = {}
  for _, c in ipairs(CHAPTERS) do
    local p = create("Frame", nil, rc); p:SetSize(730, 450); p:SetPoint("TOPLEFT", rc, "TOPLEFT", 16, -96)
    D.pages[c[1]] = p
  end
  D.empty = UI.wrap(text(rc, 13, "muted", "LEFT"), 700, 80); D.empty:SetPoint("TOPLEFT", rc, "TOPLEFT", 20, -60)
  buildEntrance(D.pages.entrance); buildBosses(D.pages.bosses); buildQuests(D.pages.quests); buildLoot(D.pages.loot); buildNotes(D.pages.notes)
end

function D.Refresh()
  if not D.pane then return end
  local db = RG.DB()
  for k, r in ipairs(D.rows) do
    local e = RG.DUNGEON_LIST[k]
    local has = RG.DungeonData(e.id) ~= nil
    r.name:SetText(e.name)
    r.sub:SetText("Stufe " .. e.min .. "–" .. e.max .. (has and "  ·  Daten" or "  ·  noch ohne Daten"))
    local a = has and 1 or 0.55
    r.name:SetTextColor(C.text[1] * a, C.text[2] * a, C.text[3] * a)
    r.st.sel = (e.id == db.dungeon); r.apply()
  end
  local d = data()
  if not d then
    local e = RG.DUNGEON_BY_ID[db.dungeon]
    D.title:SetText(e and e.name or "Dungeon"); D.meta:SetText(e and ("Stufe " .. e.min .. "–" .. e.max) or "")
    for _, p in pairs(D.pages) do p:Hide() end
    for _, b in pairs(D.chapBtns) do b:Hide() end
    D.empty:SetText("Für diesen Dungeon gibt es noch keine übernommenen Daten. Verfügbar ist derzeit Scholomance.")
    D.empty:Show()
    return
  end
  D.empty:Hide()
  D.title:SetText(d.name)
  D.meta:SetText("Stufe " .. d.min .. "–" .. d.max .. "  ·  " .. d.zone .. "  ·  Stand " .. d.updatedText)
  local counts = { bosses = #d.bosses, quests = #d.quests, loot = D.total(d) }
  for _, c in ipairs(CHAPTERS) do
    local b = D.chapBtns[c[1]]
    b:Show(); b:SetActive(c[1] == db.chapter)
    b.label:SetText(c[2] .. (counts[c[1]] and ("  " .. counts[c[1]]) or ""))
  end
  for id, p in pairs(D.pages) do setShown(p, id == db.chapter) end
  if db.chapter == "entrance" then refreshEntrance(d)
  elseif db.chapter == "bosses" then refreshBosses(d)
  elseif db.chapter == "quests" then refreshQuests(d)
  elseif db.chapter == "loot" then refreshLoot(d)
  else refreshNotes(d) end
end
