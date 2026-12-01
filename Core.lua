-- GuildHorizon_RaidGuide: Boss-Guide fuer GuildHorizon (Onyxia: Phasen, Animation, dein Job je Klasse).
-- PFLICHT: Das Gildenaddon GuildHorizon (## Dependencies in der .toc). Gildenmitglieder und Klassen kommen ausschliesslich ueber
-- GuildHorizonAPI; dieses Addon liest keine Gildendaten selbst, sendet nichts und speichert nur die letzte Auswahl.
-- Geladen wird es per Knopf im GuildHorizon-Fenster (LoadOnDemand) oder mit /ghrg, sobald es dort schon einmal geladen wurde.
local ADDON, RG = ...

RG.ADDON = ADDON or "GuildHorizon_RaidGuide"
RG.VERSION = "0.2.0"        -- synchron mit ## Version in der .toc (Test prueft das)
RG.API_MIN = 1              -- benoetigte Version von GuildHorizonAPI

local function say(msg)
  local p = print
  if type(p) == "function" then p("|cff33ff99GuildHorizon RaidGuide|r: " .. tostring(msg)) end
end
RG.say = say

local API = GuildHorizonAPI
if type(API) ~= "table" or type(API.GetRoster) ~= "function" or (tonumber(API.version) or 0) < RG.API_MIN then
  RG.blocked = true
  say("GuildHorizon fehlt oder ist zu alt (benötigt Schnittstelle " .. RG.API_MIN .. "). Das Addon bleibt inaktiv – bitte GuildHorizon installieren/aktualisieren.")
  return
end
RG.api = API

-- Gespeicherte Daten (SavedVariables GuildHorizonRaidGuideDB): mode (raids|dungeons), boss, class, job, tab, speed, ui (Fensterposition),
-- dungeon, chapter, dclass (Klassenfilter), faction (Questfilter), boss_n (gewaehlter Dungeon-Boss)
function RG.DB()
  local db = GuildHorizonRaidGuideDB
  if type(db) ~= "table" then db = {}; GuildHorizonRaidGuideDB = db end
  if not db.cleaned then
    if not RG.BOSSES[db.boss] then db.boss = RG.BOSS_ORDER[1] end
    if not RG.CLASS_BY_ID[db.class] then db.class = nil end
    if db.job ~= nil and not (db.class and RG.CanDo(db.class, db.job)) then db.job = nil end
    if db.tab ~= "job" and db.tab ~= "classes" and db.tab ~= "guild" then db.tab = "job" end
    if db.speed ~= 0.5 and db.speed ~= 1 and db.speed ~= 2 then db.speed = 1 end
    if db.mode ~= "raids" and db.mode ~= "dungeons" then db.mode = "raids" end
    if not RG.DUNGEON_BY_ID[db.dungeon] then db.dungeon = "scholomance" end
    local okc = { entrance = true, bosses = true, quests = true, loot = true, notes = true }
    if not okc[db.chapter] then db.chapter = "entrance" end
    if db.dclass ~= nil and not RG.CLASS_BY_ID[db.dclass] then db.dclass = nil end
    if db.faction ~= nil and db.faction ~= "Alliance" and db.faction ~= "Horde" then db.faction = nil end
    if type(db.boss_n) ~= "number" or db.boss_n < 1 then db.boss_n = 1 end
    db.cleaned = true
  end
  return db
end

-- Eigene Klasse (Token) aus dem Gildenroster, falls bekannt
function RG.MyClass()
  for _, m in ipairs(API.GetRoster()) do if m.me and RG.CLASS_BY_ID[m.class] then return m.class end end
  return nil
end

-- Auswahl setzen: Klasse und Job (Job muss zur Klasse passen, sonst Standardjob). Gibt Klasse, Job zurueck.
function RG.Select(class, job)
  if not RG.CLASS_BY_ID[class] then return nil end
  if not (job and RG.CanDo(class, job)) then job = RG.DefaultJob(class) end
  local db = RG.DB()
  db.class, db.job = class, job
  return class, job
end

function RG.Open() if RG.UI and RG.UI.Show then return RG.UI.Show() end return false end
function RG.Toggle() if RG.UI and RG.UI.Toggle then return RG.UI.Toggle() end return false end

API.RegisterModule("raidguide", { name = "RaidGuide", version = RG.VERSION, open = RG.Open, toggle = RG.Toggle })
