-- Oberflaeche des Bereichs "Dungeons" (Knopf in der Kopfzeile neben "Raids"): Dungeon-Liste links, rechts Kapitel
-- Eingang, Bosse, Quests, Loot, Hinweise. Inhalte aus Dungeons/<id>.lua (erzeugt aus classicwowforever.com, CC BY 4.0).
-- Lesbarkeit zuerst: Schrift mindestens 12, Fliesstext 13, helle Farben; Gegenstaende mit Symbol und dem ECHTEN Blizzard-Tooltip
-- (GuildHorizonAPI.ItemTooltip = GameTooltip:SetHyperlink), eigener Tooltip nur als Ersatz. UNVERIFIED im Client: Darstellung, Tooltips.
local _, RG = ...
if RG.blocked then return end

local API = RG.api
local UI = API.GetUI()
if not UI then return end
local create, surface, text, C = UI.create, UI.surface, UI.text, UI.COLORS

local D = { rows = {}, bossRows = {}, dropRows = {}, questRows = {}, stepRows = {}, lootRows = {}, chapBtns = {}, esub = "route", nsub = "notes" }
RG.DUI = D

local QRGB = { common = { 1, 1, 1 }, uncommon = { 0.12, 1, 0 }, rare = { 0.35, 0.65, 1 }, epic = { 0.72, 0.42, 0.96 } }   -- rare etwas heller als 0070dd (Lesbarkeit)
local QHEX = { common = "ffffff", uncommon = "1eff00", rare = "0070dd", epic = "a335ee" }
local SHORT = { WARRIOR = "Kr", PALADIN = "Pa", HUNTER = "Jä", ROGUE = "Sc", PRIEST = "Pr", SHAMAN = "Sh", MAGE = "Ma", WARLOCK = "He", DRUID = "Dr" }
local CHAPTERS = { { "entrance", "Eingang" }, { "bosses", "Bosse" }, { "quests", "Quests" }, { "loot", "Loot" }, { "notes", "Hinweise" } }
local DROP_ROWS, QUEST_ROWS, STEP_ROWS, LOOT_ROWS = 6, 8, 3, 11
local ROW_H = 36

local H   -- Hilfsfunktionen aus UI.lua (pickButton, tip, untip)

local function data() return RG.DungeonData(RG.DB().dungeon) end
local function classColor(token) return (UI.CLASS_COLORS and UI.CLASS_COLORS[token]) or C.accent or { 1, 1, 1 } end
local function hex(c) return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
local function setShown(w, on) if on then w:Show() else w:Hide() end end

-- Klassen, die den Gegenstand tragen koennen; nil = alle
function RG.CanUse(item, class)
  if not item.usable then return true end
  local low = string.lower(tostring(class))
  for _, c in ipairs(item.usable) do if c == low then return true end end
  return false
end
local function classText(item)
  if not item.usable then return "alle Klassen" end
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

local function guildLine(it)
  if not API.IsActive() then return nil end
  local counts, n = rosterCounts(), 0
  for _, c in ipairs(RG.CLASSES) do if RG.CanUse(it, c.id) then n = n + (counts[c.id] or 0) end end
  return "Gilde: " .. n .. " Mitglied" .. (n == 1 and "" or "er") .. " können das tragen"
end

local function itemById(d, id)
  d.byId = d.byId or {}
  if not d.byId[id] then for _, it in ipairs(d.items) do d.byId[it.id] = it end end
  return d.byId[id]
end

-- Name und Symbol: erst die Daten des Clients (Sprache des Spiels), sonst die Daten der Quelle
local function clientInfo(it)
  if not API.GetItemInfo then return nil end
  return API.GetItemInfo(it.id)
end
local function itemName(it)
  local info = clientInfo(it)
  return (info and info.name) or it.name
end
local function itemIcon(it)
  local info = clientInfo(it)
  if info and info.icon then return info.icon end
  if it.icon then return "Interface\\Icons\\" .. it.icon end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Ersatz-Tooltip aus den Kartendaten der Quelle (nur falls der Client den Gegenstand nicht zeigen kann)
function D.ItemLines(it)
  local lines = { "|cff" .. (QHEX[it.q] or QHEX.common) .. itemName(it) .. "|r" }
  if it.en and it.en ~= itemName(it) then lines[#lines + 1] = it.en end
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
  local g = guildLine(it)
  if g then lines[#lines + 1] = g end
  return lines
end

-- Tooltip: echter Blizzard-Tooltip des Gegenstands plus Gildenzeile; sonst Ersatz aus den Daten
function D.ShowItemTip(owner, it)
  local g = guildLine(it)
  local extra = {}
  if g then extra[1] = { g, 0.6, 0.9, 0.6 } end
  if API.ItemTooltip and API.ItemTooltip(owner, it.id, extra) then D.realTip = true; return end
  D.realTip = false
  H.tip(owner, D.ItemLines(it))
end

-- Shift-Klick: Gegenstandslink in den Chat
function D.ClickItem(it)
  local okS, shift = pcall(IsShiftKeyDown)
  if not (okS and shift) then return false end
  local info = clientInfo(it)
  local link = info and info.link
  if not link then link = "|cff" .. (QHEX[it.q] or QHEX.common) .. "|Hitem:" .. it.id .. ":0:0:0:0:0:0:0:0|h[" .. itemName(it) .. "]|h|r" end
  return API.InsertChatLink and API.InsertChatLink(link) or false
end

-- ---------------------------------------------------------------- Bausteine
-- Zeile mit Symbol, Name in Qualitaetsfarbe, Ausruestungsart und Klassenkuerzeln; Maus: echter Tooltip, Shift-Klick: Chat
local function itemRow(parent, w, h)
  local r = H.pickButton(parent, w, h, function(self) if self.it then D.ClickItem(self.it) end end)
  r.iconBg = r:CreateTexture(nil, "BORDER"); r.iconBg:SetSize(h - 6, h - 6); r.iconBg:SetPoint("LEFT", r, "LEFT", 5, 0)
  if r.iconBg.SetColorTexture then r.iconBg:SetColorTexture(1, 1, 1, 1) else r.iconBg:SetTexture(1, 1, 1, 1) end
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(h - 10, h - 10); r.icon:SetPoint("LEFT", r, "LEFT", 7, 0)
  r.name = text(r, 13, "text", "LEFT", "game"); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", h + 4, -4); r.name:SetWidth(w - h - 190)
  r.slot = text(r, 12, "text", "LEFT"); r.slot:SetPoint("TOPLEFT", r, "TOPLEFT", h + 4, -(h / 2 + 1)); r.slot:SetWidth(w - h - 190)
  r.cls = text(r, 12, "text", "RIGHT"); r.cls:SetPoint("RIGHT", r, "RIGHT", -10, 0); r.cls:SetWidth(170)
  local oe = r:GetScript("OnEnter")
  r:SetScript("OnEnter", function(self) if oe then oe(self) end; if self.it then D.ShowItemTip(self, self.it) end end)
  local ol = r:GetScript("OnLeave")
  r:SetScript("OnLeave", function(self) if ol then ol(self) end; H.untip() end)
  r.it = false
  return r
end

local function fillItemRow(r, it, dim)
  r.it = it; r:Show()
  local c = QRGB[it.q] or QRGB.common
  local a = dim and 0.45 or 1
  r.name:SetText(itemName(it)); r.name:SetTextColor(c[1] * a, c[2] * a, c[3] * a)
  r.slot:SetText(it.slot or ""); r.slot:SetTextColor(C.text[1] * a, C.text[2] * a, C.text[3] * a)
  r.cls:SetText(classText(it))
  r.iconBg:SetVertexColor(c[1], c[2], c[3], 1)
  r.icon:SetTexture(itemIcon(it))
  r.icon:SetVertexColor(a, a, a, 1)
end

local function pager(parent, x, y, onPrev, onNext)
  local p = {}
  p.prev = UI.Button(parent, "‹", 30, 26, false, onPrev); p.prev:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  p.label = text(parent, 12, "text", "CENTER"); p.label:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 34, y - 6); p.label:SetWidth(90)
  p.next = UI.Button(parent, "›", 30, 26, false, function() onNext() end); p.next:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 128, y)
  function p.Set(page, pages)
    p.label:SetText(pages > 1 and ("Seite " .. page .. "/" .. pages) or "")
    setShown(p.prev, pages > 1); setShown(p.next, pages > 1)
  end
  return p
end

local function clampPage(page, count, per) local pages = math.max(1, math.ceil(count / per)); return math.max(1, math.min(page or 1, pages)), pages end

-- Umschalter innerhalb eines Kapitels (z. B. Anreise | Vorbereitung)
local function subTabs(page, labels, get, set)
  local t = { btn = {} }
  for k, l in ipairs(labels) do
    local b = UI.Button(page, l[2], 160, 28, false, function() set(l[1]) end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 166, 0)
    t.btn[l[1]] = b
  end
  function t.Refresh() for id, b in pairs(t.btn) do b:SetActive(id == get()) end end
  return t
end

-- Kartenflaeche mit Titel und Text
local function textBox(parent, x, y, w, h, headSize)
  local box = create("Frame", nil, parent); box:SetSize(w, h); box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  box.surf = surface(box, "panel2", 8, "line")
  box.head = text(box, headSize or 14, "accentHi", "LEFT", "medium"); box.head:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -10); box.head:SetWidth(w - 28)
  box.body = UI.wrap(text(box, 13, "bone", "LEFT"), w - 28, h - 40); box.body:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -34)
  return box
end

-- ---------------------------------------------------------------- Kapitel: Eingang
local function buildEntrance(page)
  local E = {}
  D.E = E
  E.tabs = subTabs(page, { { "route", "Anreise" }, { "prep", "Vorbereitung" } }, function() return D.esub end, function(id) D.esub = id; D.Refresh() end)
  E.route = create("Frame", nil, page); E.route:SetSize(730, 410); E.route:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -40)
  E.prepPage = create("Frame", nil, page); E.prepPage:SetSize(730, 410); E.prepPage:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -40)
  E.lead = UI.wrap(text(E.route, 13, "bone", "LEFT"), 726, 56); E.lead:SetPoint("TOPLEFT", E.route, "TOPLEFT", 2, 0)
  E.routes = {}
  for k = 1, 2 do E.routes[k] = textBox(E.route, (k - 1) * 368, -66, 358, 178) end
  E.summary = UI.wrap(text(E.route, 13, "text", "LEFT"), 726, 70); E.summary:SetPoint("TOPLEFT", E.route, "TOPLEFT", 2, -256)
  E.prep = {}
  for k = 1, 4 do E.prep[k] = textBox(E.prepPage, 0, -(k - 1) * 102, 730, 96, 14) end
end

local function refreshEntrance(d)
  local E, en = D.E, d.entrance
  E.tabs.Refresh()
  setShown(E.route, D.esub == "route"); setShown(E.prepPage, D.esub == "prep")
  E.lead:SetText(d.lead)
  for k, r in ipairs(en.routes) do
    local w = E.routes[k]
    w.head:SetText(r.faction .. "  ·  " .. r.title)
    local lines = {}
    for i, s in ipairs(r.steps) do lines[#lines + 1] = i .. ".  " .. s end
    w.body:SetText(table.concat(lines, "\n"))
  end
  E.summary:SetText(en.summary .. "\nEingang bei etwa " .. en.zoneX .. " / " .. en.zoneY .. " auf der Karte (" .. en.zoneName .. ").")
  for k, w in ipairs(E.prep) do
    local p = en.prep[k]
    if p then w.head:SetText(p.title); w.body:SetText(p.text); w:Show() else w:Hide() end
  end
end

-- ---------------------------------------------------------------- Kapitel: Bosse
local KIND_COLOR = { final = { 1, 0.45, 0.35 }, boss = { 1, 0.8, 0.35 }, optional = { 0.8, 0.8, 0.85 } }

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
    local r = H.pickButton(page, 226, 28, function(self) D.SelectBoss(self.n) end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -(k - 1) * 31)
    r.num = text(r, 13, "text", "CENTER", "medium"); r.num:SetPoint("LEFT", r, "LEFT", 4, 0); r.num:SetWidth(26)
    r.name = text(r, 13, "text", "LEFT", "game"); r.name:SetPoint("LEFT", r, "LEFT", 34, 0); r.name:SetWidth(188)
    D.bossRows[k] = r
  end
  B.title = text(page, 20, "bone", "LEFT", "display"); B.title:SetPoint("TOPLEFT", page, "TOPLEFT", 244, 0); B.title:SetWidth(486)
  B.tag = text(page, 13, "accentHi", "LEFT", "medium"); B.tag:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -28); B.tag:SetWidth(484)
  B.tactic = UI.wrap(text(page, 13, "bone", "LEFT"), 484, 70); B.tactic:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -50)
  B.roles = UI.wrap(text(page, 13, "text", "LEFT"), 484, 52); B.roles:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -120)
  B.dropHead = text(page, 13, "accentHi", "LEFT", "medium"); B.dropHead:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -176)
  for k = 1, DROP_ROWS do
    local r = itemRow(page, 484, ROW_H)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -198 - (k - 1) * (ROW_H + 2))
    D.dropRows[k] = r
  end
  B.pager = pager(page, 246, -426, function() D.dropPage = (D.dropPage or 1) - 1; D.Refresh() end, function() D.dropPage = (D.dropPage or 1) + 1; D.Refresh() end)
  B.total = text(page, 12, "text", "LEFT"); B.total:SetPoint("TOPLEFT", page, "TOPLEFT", 396, -432); B.total:SetWidth(334)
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
  D.dropPage = D.dropPage or 1
  local page, pages = clampPage(D.dropPage, #b.drops, DROP_ROWS); D.dropPage = page
  B.dropHead:SetText(#b.drops > 0 and ("Beute (" .. #b.drops .. ")") or "Keine seltenen Drops in der Liste")
  for k, r in ipairs(D.dropRows) do
    local id = b.drops[(page - 1) * DROP_ROWS + k]
    local it = id and itemById(d, id)
    if it then fillItemRow(r, it, class and not RG.CanUse(it, class)) else r.it = false; r:Hide() end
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
    local b = UI.Button(page, f[2], 74, 26, false, function() RG.DB().faction = f[1]; D.questN = 1; D.stepPage = 1; D.Refresh() end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 78, 0)
    Q.fbtn[k] = b
  end
  for k = 1, QUEST_ROWS do
    local r = H.pickButton(page, 232, 46, function(self) D.questN = self.qi; D.stepPage = 1; D.Refresh() end)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -34 - (k - 1) * 49)
    r.name = text(r, 13, "text", "LEFT", "game"); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -6); r.name:SetWidth(216)
    r.meta = text(r, 12, "text", "LEFT"); r.meta:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -25); r.meta:SetWidth(216)
    D.questRows[k] = r
  end
  Q.title = UI.wrap(text(page, 18, "bone", "LEFT", "display"), 484, 24); Q.title:SetPoint("TOPLEFT", page, "TOPLEFT", 246, 0)
  Q.meta = text(page, 13, "accentHi", "LEFT", "medium"); Q.meta:SetPoint("TOPLEFT", page, "TOPLEFT", 248, -28); Q.meta:SetWidth(482)
  Q.note = UI.wrap(text(page, 13, "bone", "LEFT"), 484, 70); Q.note:SetPoint("TOPLEFT", page, "TOPLEFT", 248, -50)
  Q.giver = UI.wrap(text(page, 12, "text", "LEFT"), 484, 30); Q.giver:SetPoint("TOPLEFT", page, "TOPLEFT", 248, -122)
  for k = 1, STEP_ROWS do
    local r = create("Frame", nil, page); r:SetSize(484, 72); r:SetPoint("TOPLEFT", page, "TOPLEFT", 246, -154 - (k - 1) * 76)
    r.surf = surface(r, "panel2", 7, "line")
    r.mark = text(r, 15, "accentHi", "CENTER", "medium"); r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 4, -8); r.mark:SetWidth(26)
    r.title = text(r, 13, "bone", "LEFT", "medium"); r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -7); r.title:SetWidth(440)
    r.sub = UI.wrap(text(r, 12, "text", "LEFT"), 440, 46); r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -25)
    D.stepRows[k] = r
  end
  Q.pager = pager(page, 246, -384, function() D.stepPage = (D.stepPage or 1) - 1; D.Refresh() end, function() D.stepPage = (D.stepPage or 1) + 1; D.Refresh() end)
  Q.reward = text(page, 12, "bone", "LEFT", "medium"); Q.reward:SetPoint("TOPLEFT", page, "TOPLEFT", 396, -391); Q.reward:SetWidth(334)
  Q.rewardRows = {}
  for k = 1, 4 do
    local r = itemRow(page, 242, 34)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 246 + ((k - 1) % 2) * 246, -416 - math.floor((k - 1) / 2) * 36)
    Q.rewardRows[k] = r
  end
end

local MARK_COLOR = { start = { 1, 0.85, 0.3 }, turnin = { 1, 0.85, 0.3 }, prereq = { 0.8, 0.8, 0.85 } }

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
      local mc = MARK_COLOR[st.kind] or { 1, 1, 1 }
      r.mark:SetTextColor(mc[1], mc[2], mc[3])
      -- Titel: kurze Schritte ("Zuerst ...", "Annehmen bei ..."); lange Anweisungen stehen im Textfeld darunter
      local title, body = st.title, {}
      if st.text then body[#body + 1] = st.text elseif #st.title > 52 then title, body[1] = (st.kind == "do" and "Aufgabe" or "Weiter"), st.title end
      if st.where then body[#body + 1] = st.where .. (st.coords and ("  (" .. st.coords .. ")") or "") end
      if st.boss and d.bosses[st.boss] then body[#body + 1] = "Boss " .. st.boss .. ": " .. d.bosses[st.boss].name end
      if st.item then body[#body + 1] = "Gegenstand: " .. st.item.name end
      r.title:SetText(title)
      r.sub:SetText(table.concat(body, "\n"))
    else r:Hide() end
  end
  Q.pager.Set(page, pages)
  local rep = table.concat(q.rep or {}, "  ·  ")
  Q.reward:SetText(((q.rewardLabel and q.rewardLabel ~= "") and (q.rewardLabel .. "  ") or "") .. rep)
  for k, r in ipairs(Q.rewardRows) do
    local it = q.rewards[k] and itemById(d, q.rewards[k])
    if it then fillItemRow(r, it, false); r.cls:SetText("") else r.it = false; r:Hide() end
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
    local b = H.pickButton(page, 70, 40, function() RG.DB().dclass = f[1]; D.lootPage = 1; D.dropPage = 1; D.Refresh() end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", (k - 1) * 73, 0)
    b.cid = f[1] or false
    b.label = text(b, 12, f[1] and classColor(f[1]) or "text", "CENTER", "medium"); b.label:SetPoint("TOP", b, "TOP", 0, -5); b.label:SetWidth(68); b.label:SetText(f[2])
    b.count = text(b, 13, "bone", "CENTER", "medium"); b.count:SetPoint("TOP", b, "TOP", 0, -21); b.count:SetWidth(68)
    L.btn[k] = b
  end
  for k = 1, LOOT_ROWS do
    local r = itemRow(page, 730, 34)
    r:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -46 - (k - 1) * 36)
    r.head = text(r, 14, "accentHi", "LEFT", "medium"); r.head:SetPoint("LEFT", r, "LEFT", 12, 0); r.head:SetWidth(700)
    D.lootRows[k] = r
  end
  L.pager = pager(page, 0, -446, function() D.lootPage = (D.lootPage or 1) - 1; D.Refresh() end, function() D.lootPage = (D.lootPage or 1) + 1; D.Refresh() end)
  L.note = text(page, 12, "text", "LEFT"); L.note:SetPoint("TOPLEFT", page, "TOPLEFT", 176, -452); L.note:SetWidth(554)
end

local function refreshLoot(d)
  local L, db = D.L, RG.DB()
  local entries = lootEntries(d)
  local page, pages = clampPage(D.lootPage, #entries, LOOT_ROWS); D.lootPage = page
  for _, b in ipairs(L.btn) do
    local cid = b.cid or nil
    b.st.sel = (cid == db.dclass); b.apply()
    b.count:SetText(cid and tostring(d.classCounts[string.lower(cid)] or 0) or tostring(D.total(d)))
  end
  for k, r in ipairs(D.lootRows) do
    local e = entries[(page - 1) * LOOT_ROWS + k]
    if e and e.head then
      r.it = false; r:Show()
      r.icon:SetTexture(nil); r.iconBg:SetVertexColor(0, 0, 0, 0)
      r.name:SetText(""); r.slot:SetText(""); r.cls:SetText("")
      r.head:SetText(e.head .. "  (" .. e.count .. ")")
    elseif e then
      r.head:SetText(""); fillItemRow(r, e.it, false)
    else r.it = false; r.head:SetText(""); r:Hide() end
  end
  L.pager.Set(page, pages)
  L.note:SetText("Zahl an der Klasse = Drops, die sie tragen kann. Maus auf den Gegenstand: Tooltip; Shift-Klick: Link in den Chat.")
end

-- ---------------------------------------------------------------- Kapitel: Hinweise
local function buildNotes(page)
  local N = {}
  D.N = N
  N.tabs = subTabs(page, { { "notes", "Hinweise" }, { "sources", "Quellen" } }, function() return D.nsub end, function(id) D.nsub = id; D.Refresh() end)
  N.a = create("Frame", nil, page); N.a:SetSize(730, 410); N.a:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -40)
  N.b = create("Frame", nil, page); N.b:SetSize(730, 410); N.b:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -40)
  N.h1 = text(N.a, 14, "accentHi", "LEFT", "medium"); N.h1:SetPoint("TOPLEFT", N.a, "TOPLEFT", 2, 0); N.h1:SetText("Was sich ändern kann")
  N.change = UI.wrap(text(N.a, 13, "bone", "LEFT"), 726, 110); N.change:SetPoint("TOPLEFT", N.a, "TOPLEFT", 2, -24)
  N.loot = UI.wrap(text(N.a, 13, "text", "LEFT"), 726, 60); N.loot:SetPoint("TOPLEFT", N.a, "TOPLEFT", 2, -142)
  N.h2 = text(N.a, 14, "accentHi", "LEFT", "medium"); N.h2:SetPoint("TOPLEFT", N.a, "TOPLEFT", 2, -214); N.h2:SetText("Questgeber nach Gebiet")
  N.givers = UI.wrap(text(N.a, 13, "bone", "LEFT"), 726, 150); N.givers:SetPoint("TOPLEFT", N.a, "TOPLEFT", 2, -238)
  N.h3 = text(N.b, 14, "accentHi", "LEFT", "medium"); N.h3:SetPoint("TOPLEFT", N.b, "TOPLEFT", 2, 0); N.h3:SetText("Quellen")
  N.src = UI.wrap(text(N.b, 13, "bone", "LEFT"), 726, 380); N.src:SetPoint("TOPLEFT", N.b, "TOPLEFT", 2, -24)
end

local function refreshNotes(d)
  local N = D.N
  N.tabs.Refresh()
  setShown(N.a, D.nsub == "notes"); setShown(N.b, D.nsub == "sources")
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
  for _, z in ipairs(order) do gl[#gl + 1] = z .. ":  " .. table.concat(zones[z], ";  ") end
  N.givers:SetText(table.concat(gl, "\n"))
  local sl = { d.sourcesText, "" }
  for _, s in ipairs(d.sources) do sl[#sl + 1] = "•  " .. s.title .. " – " .. s.coverage; sl[#sl + 1] = "    " .. s.url end
  sl[#sl + 1] = ""
  sl[#sl + 1] = d.credit
  sl[#sl + 1] = "Inhalte: Classic WoW Forever, " .. d.url .. " (CC BY 4.0), frei ins Deutsche übertragen. Werte und Voraussetzungen der Gegenstände stammen englisch aus der Quelle; im Spiel zeigt der Tooltip den Gegenstand selbst."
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
  local lt = text(lc, 15, "accentHi", "LEFT", "display"); lt:SetPoint("TOPLEFT", lc, "TOPLEFT", 18, -14); lt:SetText("Dungeons")
  for k, e in ipairs(RG.DUNGEON_LIST) do
    local r = H.pickButton(lc, 194, 50, function(self) D.SelectDungeon(self.did) end)
    r:SetPoint("TOPLEFT", lc, "TOPLEFT", 10, -42 - (k - 1) * 54)
    r.did = e.id
    r.name = text(r, 14, "text", "LEFT", "medium"); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -7); r.name:SetWidth(176)
    r.sub = text(r, 12, "text", "LEFT"); r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 10, -28); r.sub:SetWidth(176)
    D.rows[k] = r
  end
  local fn = UI.wrap(text(lc, 12, "text", "LEFT"), 190, 70); fn:SetPoint("BOTTOMLEFT", lc, "BOTTOMLEFT", 14, 12)
  fn:SetText("Stufenbereiche laut classicwowforever.com. „Keine Daten“ = noch nicht übernommen.")
  -- rechts: Kopf, Kapitel
  local rc = UI.card(pane, 242, -88, 762, 556)
  D.title = text(rc, 22, "bone", "LEFT", "display"); D.title:SetPoint("TOPLEFT", rc, "TOPLEFT", 18, -12); D.title:SetWidth(400)
  D.meta = text(rc, 12, "text", "RIGHT"); D.meta:SetPoint("TOPRIGHT", rc, "TOPRIGHT", -18, -20); D.meta:SetWidth(330)
  for k, c in ipairs(CHAPTERS) do
    local b = UI.Button(rc, c[2], 138, 30, false, function() D.SetChapter(c[1]) end)
    b:SetPoint("TOPLEFT", rc, "TOPLEFT", 16 + (k - 1) * 144, -50)
    D.chapBtns[c[1]] = b
  end
  D.pages = {}
  for _, c in ipairs(CHAPTERS) do
    local p = create("Frame", nil, rc); p:SetSize(730, 462); p:SetPoint("TOPLEFT", rc, "TOPLEFT", 16, -92)
    D.pages[c[1]] = p
  end
  D.empty = UI.wrap(text(rc, 14, "bone", "LEFT"), 700, 80); D.empty:SetPoint("TOPLEFT", rc, "TOPLEFT", 20, -60)
  buildEntrance(D.pages.entrance); buildBosses(D.pages.bosses); buildQuests(D.pages.quests); buildLoot(D.pages.loot); buildNotes(D.pages.notes)
end

function D.Refresh()
  if not D.pane then return end
  local db = RG.DB()
  for k, r in ipairs(D.rows) do
    local e = RG.DUNGEON_LIST[k]
    local has = RG.DungeonData(e.id) ~= nil
    r.name:SetText(e.name)
    r.sub:SetText("Stufe " .. e.min .. "–" .. e.max .. (has and "" or "  ·  Keine Daten"))
    local a = has and 1 or 0.6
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
