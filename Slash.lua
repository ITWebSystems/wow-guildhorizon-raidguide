-- /ghrg | /raidguide: Fenster ein-/ausblenden; "/ghrg <Klasse>" waehlt eine Klasse (z. B. /ghrg magier); "/ghrg dungeons" bzw. "/ghrg raids" oeffnet den Bereich.
local _, RG = ...
if RG.blocked then return end

local function dispatch(msg)
  local arg = string.lower(tostring(msg or "")):match("^%s*(%S*)")
  if arg == "dungeons" or arg == "dungeon" or arg == "raids" or arg == "raid" then
    RG.DB().mode = (arg:sub(1, 1) == "d") and "dungeons" or "raids"
    if RG.UI and RG.UI.Show then RG.UI.Show() end
    return
  end
  if arg and arg ~= "" then
    for _, c in ipairs(RG.CLASSES) do
      if string.lower(c.name) == arg or string.lower(c.id) == arg then
        RG.Select(c.id)
        if RG.UI and RG.UI.Show then RG.UI.Show() end
        return
      end
    end
  end
  RG.Toggle()
end

local slash = SlashCmdList
if type(slash) == "table" then
  slash["GUILDHORIZONRG"] = function(msg)
    local ok, err = pcall(dispatch, msg)
    if not ok then RG.say("Fehler: " .. tostring(err)) end
  end
  SLASH_GUILDHORIZONRG1 = "/ghrg"
  SLASH_GUILDHORIZONRG2 = "/raidguide"
end
