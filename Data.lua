-- Datenbasis des Raid-Guides: Klassen, Jobs (Rollen) und Boss-Taktiken.
-- Quelle Onyxia: https://classicwowforever.com/boss-guides/onyxia/ (Stand der Seite 17.11.2026, Raid-Eröffnung 9.12.2026),
-- Texte und Zuordnungen frei ins Deutsche übertragen. Lizenz der Quelle: CC BY 4.0 ("Classic WoW Forever", Namensnennung mit Link) –
-- die Nennung steht im Fenster (Fußzeile), in der README und im CHANGELOG. Fähigkeitsnamen bleiben englisch wie im Spiel.
-- Zielspiel ist WoW Forever (Client 1.60.1). NOT VERIFIED im Client: ob die Taktik so im echten Raid funktioniert; die Seite selbst
-- nennt die Phasenwechsel bei 65 % und 40 % "Classic-Taktik". Die Zeitleiste (30 s) ist wie auf der Seite komprimiert und die
-- Phasengrenzen in Sekunden sind eine eigene Wahl dieses Addons (die Seite gibt nur Phasen und drei Ereigniszeiten an).
-- Weitere Bosse: einfach einen Eintrag in RG.BOSSES ergänzen (gleiche Form wie "onyxia").
local _, RG = ...

RG.CLASSES = {
  { id = "DRUID", name = "Druide" }, { id = "HUNTER", name = "Jäger" }, { id = "MAGE", name = "Magier" },
  { id = "PALADIN", name = "Paladin" }, { id = "PRIEST", name = "Priester" }, { id = "ROGUE", name = "Schurke" },
  { id = "SHAMAN", name = "Schamane" }, { id = "WARLOCK", name = "Hexer" }, { id = "WARRIOR", name = "Krieger" },
}
RG.CLASS_BY_ID = {}
for _, c in ipairs(RG.CLASSES) do RG.CLASS_BY_ID[c.id] = c end

-- Jobs im Boss-Guide (Reihenfolge = Anzeige). color: RGB 0..1
RG.JOBS = {
  { id = "maintank", name = "Main-Tank", short = "MT", color = { 0.30, 0.62, 0.95 } },
  { id = "whelptank", name = "Whelp-Tank", short = "WT", color = { 0.35, 0.80, 0.88 } },
  { id = "melee", name = "Nahkampf", short = "Nah", color = { 0.94, 0.40, 0.30 } },
  { id = "ranged", name = "Fernkampf", short = "Fern", color = { 0.96, 0.72, 0.28 } },
  { id = "healer", name = "Heiler", short = "Heil", color = { 0.37, 0.82, 0.41 } },
}
RG.JOB_BY_ID = {}
for _, j in ipairs(RG.JOBS) do RG.JOB_BY_ID[j.id] = j end

-- Welche Rollen eine Klasse laut Seite (Klassenauswahl) übernehmen kann: tank | healer | melee | ranged.
local CLASS_ROLES = {
  WARRIOR = { "tank", "melee" }, PALADIN = { "tank", "healer", "melee" }, HUNTER = { "melee", "ranged" }, ROGUE = { "melee" },
  PRIEST = { "healer", "ranged" }, SHAMAN = { "healer", "melee", "ranged" }, MAGE = { "ranged" }, WARLOCK = { "ranged" },
  DRUID = { "tank", "healer", "melee", "ranged" },
}
-- Die Seite kennt "tank" als eine Rolle der Klasse; im Guide gibt es dafür zwei Aufgaben (Main-Tank, Whelp-Tank). Daraus folgt:
-- jede Tank-Klasse kann beide Tank-Jobs übernehmen (abgeleitet, nicht ausdrücklich auf der Seite genannt).
local ROLE_JOBS = { tank = { "maintank", "whelptank" }, healer = { "healer" }, melee = { "melee" }, ranged = { "ranged" } }

RG.CLASS_JOBS = {}      -- CLASS_JOBS[token] = { "maintank", "whelptank", "melee", ... } in Job-Reihenfolge
RG.JOB_CLASSES = {}     -- JOB_CLASSES[jobId] = { "WARRIOR", ... } in Klassenreihenfolge
for _, j in ipairs(RG.JOBS) do RG.JOB_CLASSES[j.id] = {} end
for _, c in ipairs(RG.CLASSES) do
  local has = {}
  for _, role in ipairs(CLASS_ROLES[c.id] or {}) do
    for _, job in ipairs(ROLE_JOBS[role]) do has[job] = true end
  end
  local list = {}
  for _, j in ipairs(RG.JOBS) do
    if has[j.id] then list[#list + 1] = j.id; table.insert(RG.JOB_CLASSES[j.id], c.id) end
  end
  RG.CLASS_JOBS[c.id] = list
end

function RG.CanDo(class, job)
  for _, j in ipairs(RG.CLASS_JOBS[class] or {}) do if j == job then return true end end
  return false
end

-- Standardjob einer Klasse (erster Eintrag; Nahkampf/Fernkampf vor Tank, damit "neutrale" Jobs zuerst kommen)
local PREFER = { "ranged", "melee", "healer", "maintank", "whelptank" }
function RG.DefaultJob(class)
  for _, job in ipairs(PREFER) do if RG.CanDo(class, job) then return job end end
  return nil
end

-- ---------------------------------------------------------------- Bosse
RG.BOSSES = {}
RG.BOSS_ORDER = { "onyxia" }

RG.BOSSES.onyxia = {
  id = "onyxia", name = "Onyxia", place = "Onyxias Hort", players = 40, opens = "9. Dezember 2026", checked = "17. November 2026",
  url = "https://classicwowforever.com/boss-guides/onyxia/",
  intro = "Der Main-Tank läuft allein hinein und dreht Onyxia zur Rückwand. Alle anderen warten an der Tür, bis sie gedreht ist.",
  duration = 30,   -- Sekunden der Zeitleiste (komprimiert wie auf der Seite)
  -- Phasen: t0/t1 in Sekunden der Zeitleiste (eigene Wahl, siehe Kopfkommentar)
  phases = {
    { id = "pull", name = "Pull", range = "vor der Drehung", t0 = 0, t1 = 3,
      text = "Der Main-Tank läuft hinein und dreht Onyxia zur Rückwand." },
    { id = "p1", name = "Phase 1", range = "am Boden, 100 bis 65 %", t0 = 3, t1 = 11,
      text = "Sie bleibt am Boden an der Rückwand. Der Main-Tank hält ihren Kopf vom Raid weg, alle anderen stehen seitlich, außerhalb von Front und Schwanz." },
    { id = "p2", name = "Phase 2", range = "in der Luft, 65 bis 40 %", t0 = 11, t1 = 20,
      text = "Bei 65 % fliegt sie auf und kreist durch den Raum. Whelps strömen aus den beiden Seitenhöhlen, sie wirft Feuerbälle auf zufällige Spieler und fliegt ab und zu ans Ende des Raums, um die Mitte zu verbrennen." },
    { id = "p3", name = "Phase 3", range = "zurück am Boden, 40 % bis zum Kill", t0 = 20, t1 = 30,
      text = "Bei 40 % landet sie wieder an der Rückwand. Der Main-Tank nimmt sie auf, sie versetzt den Raid mit Bellowing Roar in Furcht, und der Boden bricht unter Spielern auf, die über die Risse laufen." },
  },
  -- Fähigkeiten je Phase (Namen wie im Spiel)
  abilities = {
    { phase = "p1", name = "Flame Breath", text = "Verbrennt alles in einem Kegel vor ihr.", rule = "Nur der Main-Tank steht davor." },
    { phase = "p1", name = "Tail Sweep", text = "Trifft und schleudert alles hinter ihr.", rule = "Nie hinter ihr stehen." },
    { phase = "p2", name = "Onyxian Whelps", text = "Strömen aus den beiden Seitenhöhlen, solange sie in der Luft ist.", rule = "Whelp-Tanks halten sie an den Höhleneingängen für den Flächenschaden." },
    { phase = "p2", name = "Fireball", text = "Trifft einen zufälligen Spieler und alle in dessen Nähe.", rule = "Einige Meter Abstand zum nächsten Spieler halten." },
    { phase = "p2", name = "Deep Breath", text = "Sie fliegt ans Ende des Raums und speit Feuer quer durch den ganzen Raum.", rule = "Bei der Drehung aus der Linie vor ihr gehen." },
    { phase = "p3", name = "Bellowing Roar", text = "Versetzt den ganzen Raid in Furcht.", rule = "Fear Ward und Tremor Totem verhindern sie." },
    { phase = "p3", name = "Eruption", text = "Die Risse im Boden bersten unter Spielern, die in Furcht darüberlaufen.", rule = "Vor dem Roar verteilen, damit weniger Spieler über die Risse laufen." },
  },
  -- Hilfen gegen die Furcht (Klasse, Name)
  utility = {
    { name = "Fear Ward", class = "PRIEST", text = "Der Main-Tank holt sich Fear Ward bei einem Priester, bevor der Roar kommt." },
    { name = "Tremor Totem", class = "SHAMAN", text = "Ein Tremor Totem verhindert die Furcht in Reichweite." },
  },
  -- Aufgaben je Job und Phase (pull, p1, p2, p3) und was dich tötet. t = Sekunde der Zeitleiste, nur wo die Seite sie nennt
  -- (Fireball 0:15, Deep Breath 0:17, Eruption 0:25); ohne t springt der Guide an den Anfang der passenden Phase.
  jobs = {
    maintank = {
      pull = "Lauf als Erster hinein und nimm sie auf.",
      p1 = "Halte sie an der Rückwand, Kopf weg vom Raid. Du bist der Einzige vor ihr.",
      p2 = "Sie ist in der Luft nicht tankbar. Warte neben der Rückwand, nicht in der Raummitte.",
      p3 = "Nimm sie in dem Moment auf, in dem sie landet, an derselben Wand. Hol dir vor dem Roar Fear Ward bei einem Priester.",
      killers = { { name = "Bellowing Roar" }, { name = "Flame Breath" }, { name = "Deep Breath", t = 17 } },
    },
    whelptank = {
      pull = "Geh mit dem Raid hinein und übernimm den Eingang der westlichen Höhle.",
      p1 = "Greif sie von der Seite an, nah an deiner Höhle.",
      p2 = "Schnapp dir jeden Whelp aus deiner Höhle und halte sie am Höhleneingang für den Flächenschaden.",
      p3 = "Bleib an deiner Höhle und nimm jeden Whelp auf, der herauskommt.",
      killers = { { name = "Onyxian Whelps" }, { name = "Deep Breath", t = 17 }, { name = "Eruption", t = 25 } },
    },
    melee = {
      pull = "Warte an der Tür, bis sie gedreht ist.",
      p1 = "Greif von der Seite an. Vorne verbrennst du, hinten schleudert dich der Schwanz.",
      p2 = "Lauf zum Whelp-Tank auf deiner Seite und töte die Whelps.",
      p3 = "Zurück an ihre Seite. Wenn dich der Roar in Furcht versetzt, komm sofort zurück.",
      killers = { { name = "Tail Sweep" }, { name = "Deep Breath", t = 17 }, { name = "Eruption", t = 25 } },
    },
    ranged = {
      pull = "Warte an der Tür, bis sie gedreht ist.",
      p1 = "Verteil dich entlang der Seitenwand und mach Schaden.",
      p2 = "Mach weiter Schaden, einige Meter von allen anderen entfernt. Ihr Feuerball splasht.",
      p3 = "Gleicher Platz an der Seitenwand. Verteil dich vor dem Roar.",
      killers = { { name = "Deep Breath", t = 17 }, { name = "Fireball", t = 15 }, { name = "Eruption", t = 25 } },
    },
    healer = {
      pull = "Warte an der Tür, bis sie gedreht ist.",
      p1 = "Heile den Main-Tank von der Seite, außerhalb ihres Schwanzes.",
      p2 = "Heile die Feuerball-Ziele und die Whelp-Tanks. Bleib aus der Mitte.",
      p3 = "Der Tank nimmt jetzt den meisten Schaden. Heile durch die Furcht weiter.",
      killers = { { name = "Deep Breath", t = 17 }, { name = "Fireball", t = 15 }, { name = "Tail Sweep" } },
    },
  },
}

-- Erklärung "Was dich tötet" je Fähigkeit (aus der Fähigkeitsliste)
function RG.AbilityInfo(boss, name)
  for _, a in ipairs(boss.abilities) do if a.name == name then return a end end
  return nil
end

-- ---------------------------------------------------------------- Raids und Dungeons (Listen)
-- Raids: nur Onyxia hat Daten. Barrow Deeps und Hyjal Summit stehen als Raids auf classicwowforever.com, sind hier noch nicht uebernommen.
RG.RAID_LIST = {
  { id = "onyxia", name = "Onyxia", available = true },
  { id = "barrow-deeps", name = "Barrow Deeps", available = false },
  { id = "hyjal-summit", name = "Hyjal Summit", available = false },
}
-- Dungeons laut der Liste "Dungeons nach Stufe" der Quelle (deutsche Namen, Stufenbereiche); Daten gibt es nur, wo Dungeons/<id>.lua existiert.
RG.DUNGEON_LIST = {
  { id = "maraudon", name = "Maraudon", min = 45, max = 57 },
  { id = "sunken-temple", name = "Versunkener Tempel", min = 50, max = 60 },
  { id = "blackrock-depths", name = "Blackrocktiefen", min = 52, max = 60 },
  { id = "blackrock-spire", name = "Blackrockspitze", min = 55, max = 60 },
  { id = "scholomance", name = "Scholomance", min = 58, max = 60 },
  { id = "stratholme", name = "Stratholme", min = 58, max = 60 },
  { id = "dire-maul", name = "Düsterbruch", min = 58, max = 60 },
}
RG.DUNGEON_BY_ID = {}
for _, e in ipairs(RG.DUNGEON_LIST) do RG.DUNGEON_BY_ID[e.id] = e end

local MONTHS = { "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember" }
-- Daten eines Dungeons (Dungeons/<id>.lua, Schluessel mit Unterstrich) oder nil; ergaenzt "updatedText" (z. B. "8. November 2026")
function RG.DungeonData(id)
  local key = type(id) == "string" and (id:gsub("-", "_")) or nil
  local d = key and RG.DUNGEONS and RG.DUNGEONS[key]
  if d and not d.updatedText then
    local y, m, day = tostring(d.updated or ""):match("^(%d+)-(%d+)-(%d+)$")
    d.updatedText = y and (tonumber(day) .. ". " .. (MONTHS[tonumber(m)] or m) .. " " .. y) or tostring(d.updated or "")
  end
  return d
end
