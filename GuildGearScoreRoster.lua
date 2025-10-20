-- =========================================================
-- Guild GearScore Roster (Integrated with GearScore addon)
-- Level 80 only + CRAZY MODE (GS ≥ 6200) + Sync Notes Button
-- =========================================================
local addonName, addon = ...
local GGSR = {}
local frame = CreateFrame("Frame")
GGSR_DB = GGSR_DB or {}

------------------------------------------------------------
-- Debug + Helpers
------------------------------------------------------------
local function Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[GGSR]|r " .. msg)
end

------------------------------------------------------------
-- GearScore Data Access
------------------------------------------------------------
local function GetPlayerGS(name)
  if not GS_Data then return nil end
  local realm = GetRealmName()
  if not (GS_Data[realm] and GS_Data[realm].Players[name]) then return nil end
  return GS_Data[realm].Players[name].GearScore or nil
end

------------------------------------------------------------
-- Class Colors
------------------------------------------------------------
local CLASS_COLORS = {
  ["Druid"]   = "FF7D0A",
  ["Hunter"]  = "ABD473",
  ["Mage"]    = "69CCF0",
  ["Paladin"] = "F58CBA",
  ["Priest"]  = "FFFFFF",
  ["Rogue"]   = "FFF569",
  ["Shaman"]  = "0070DE",
  ["Warlock"] = "9482C9",
  ["Warrior"] = "C79C6E",
  ["Death Knight"] = "C41E3A",
}

------------------------------------------------------------
-- Guild Roster Scanner
------------------------------------------------------------
function GGSR:ScanGuildRoster()
  GuildRoster() -- ensure updated data
  local total = GetNumGuildMembers()
  if total == 0 then
    Print("No guild data available yet. Try again in a few seconds.")
    return
  end

  for i = 1, total do
    local name, _, _, level, class, _, _, _, online = GetGuildRosterInfo(i)
    if name then
      GGSR_DB[name] = GGSR_DB[name] or {}
      local gs = GetPlayerGS(name)
      GGSR_DB[name].class = class
      GGSR_DB[name].level = level
      GGSR_DB[name].online = online
      GGSR_DB[name].gearscore = gs or 0
      GGSR_DB[name].lastUpdate = date("%d/%m/%Y %H:%M")
    end
  end
  Print("Scanned " .. total .. " guild members (GearScore linked).")
end

------------------------------------------------------------
-- UI Window
------------------------------------------------------------
local ui = CreateFrame("Frame", "GGSRFrame", UIParent)
ui:SetSize(740, 520)
ui:SetPoint("CENTER")
ui:SetFrameStrata("DIALOG")
ui:Hide()
ui:SetBackdrop({
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
  tile = true, tileSize = 32, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
ui:SetBackdropColor(0, 0, 0, 0.9)
ui:SetMovable(true)
ui:EnableMouse(true)
ui:RegisterForDrag("LeftButton")
ui:SetScript("OnDragStart", ui.StartMoving)
ui:SetScript("OnDragStop", ui.StopMovingOrSizing)

ui.title = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
ui.title:SetPoint("TOP", 0, -10)
ui.title:SetText("Guild GearScore Roster (Level 80 Only)")

ui.close = CreateFrame("Button", nil, ui, "UIPanelCloseButton")
ui.close:SetPoint("TOPRIGHT", -5, -5)
ui.close:SetScript("OnClick", function() ui:Hide() end)

------------------------------------------------------------
-- SmartSort + Offline + Crazy Mode + Sync Notes
------------------------------------------------------------
ui.toggleSmart = CreateFrame("CheckButton", nil, ui, "UICheckButtonTemplate")
ui.toggleSmart:SetPoint("TOPLEFT", 15, -35)
ui.toggleSmart.text = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
ui.toggleSmart.text:SetPoint("LEFT", ui.toggleSmart, "RIGHT", 2, 0)
ui.toggleSmart.text:SetText("SmartSort (Right-click to change)")
ui.toggleSmart:SetChecked(true)

local smartSortMode = 1
local function SmartSortLabel()
  local map = {
    [1] = "|cff00ff00Online•GS|r",
    [2] = "|cff00ccffAll•Class|r",
    [3] = "|cffffff00All•GS|r"
  }
  return map[smartSortMode]
end

local smartLabel = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
smartLabel:SetPoint("LEFT", ui.toggleSmart.text, "RIGHT", 10, 0)
smartLabel:SetText(SmartSortLabel())

-- Offline Toggle
local showOffline = true
ui.toggleOfflineBtn = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
ui.toggleOfflineBtn:SetSize(120, 22)
ui.toggleOfflineBtn:SetPoint("LEFT", smartLabel, "RIGHT", 30, 0)
ui.toggleOfflineBtn:SetText("Offline: ON")

local function ToggleOfflineDisplay()
  showOffline = not showOffline
  ui.toggleOfflineBtn:SetText(showOffline and "Offline: ON" or "Offline: OFF")
  Print(showOffline and "Showing offline members." or "Hiding offline members.")
  GGSR:ShowUI()
end
ui.toggleOfflineBtn:SetScript("OnClick", ToggleOfflineDisplay)

-- Crazy Mode
local crazyMode = false
ui.toggleCrazyBtn = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
ui.toggleCrazyBtn:SetSize(130, 22)
ui.toggleCrazyBtn:SetPoint("LEFT", ui.toggleOfflineBtn, "RIGHT", 15, 0)
ui.toggleCrazyBtn:SetText("Crazy Mode: OFF")

local function SetCrazyButtonColor()
  if crazyMode then
    ui.toggleCrazyBtn:GetFontString():SetTextColor(0, 1, 0)
  else
    ui.toggleCrazyBtn:GetFontString():SetTextColor(1, 0, 0)
  end
end

local function ToggleCrazyMode()
  crazyMode = not crazyMode
  ui.toggleCrazyBtn:SetText(crazyMode and "Crazy Mode: ON" or "Crazy Mode: OFF")
  SetCrazyButtonColor()
  if crazyMode then
    Print("|cff00ff00Crazy Mode ON:|r Showing GS ≥ 6200 only!")
  else
    Print("|cffff0000Crazy Mode OFF:|r Showing all level 80s.")
  end
  GGSR:ShowUI()
end
ui.toggleCrazyBtn:SetScript("OnClick", ToggleCrazyMode)
SetCrazyButtonColor()

-- Sync Notes
ui.syncNotesBtn = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
ui.syncNotesBtn:SetSize(120, 22)
ui.syncNotesBtn:SetPoint("LEFT", ui.toggleCrazyBtn, "RIGHT", 15, 0)
ui.syncNotesBtn:SetText("Sync Notes")

------------------------------------------------------------
-- Updated Sync Logic (Replace ALL notes, includes OFFLINE)
------------------------------------------------------------
local function SyncNotesWithGearScore()
  GuildRoster() -- request latest
  local total = GetNumGuildMembers()
  if total == 0 then
    Print("No guild data available yet. Try again in a few seconds.")
    return
  end
  if not CanEditPublicNote() then
    Print("|cffff0000You lack permission to edit guild notes.|r")
    return
  end

  local updated = 0
  for i = 1, total do
    local name, _, _, level = GetGuildRosterInfo(i)
    local gs = GetPlayerGS(name)
    if name and level == 80 then
      local noteValue = gs and gs > 0 and ("GS:" .. gs) or "GS:0"
      GuildRosterSetPublicNote(i, noteValue) -- completely replace existing
      updated = updated + 1
    end
  end

  Print("|cff00ff00Replaced notes for " .. updated .. " guild members (online + offline).|r")
  GuildRoster()
end
ui.syncNotesBtn:SetScript("OnClick", SyncNotesWithGearScore)

------------------------------------------------------------
-- ScrollFrame + Pagination
------------------------------------------------------------
ui.scroll = CreateFrame("ScrollFrame", "GGSRScrollFrame", ui, "UIPanelScrollFrameTemplate")
ui.scroll:SetPoint("TOPLEFT", 10, -60)
ui.scroll:SetPoint("BOTTOMRIGHT", -30, 40)
ui.content = CreateFrame("Frame", "GGSRContentFrame", ui.scroll)
ui.content:SetWidth(700)
ui.scroll:SetScrollChild(ui.content)

local entriesPerPage = 25
local currentPage = 1
local linePool = {}

ui.prevPage = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
ui.prevPage:SetSize(70, 22)
ui.prevPage:SetPoint("BOTTOMLEFT", 20, 10)
ui.prevPage:SetText("Prev")

ui.nextPage = CreateFrame("Button", nil, ui, "UIPanelButtonTemplate")
ui.nextPage:SetSize(70, 22)
ui.nextPage:SetPoint("BOTTOMRIGHT", -20, 10)
ui.nextPage:SetText("Next")

ui.pageText = ui:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
ui.pageText:SetPoint("BOTTOM", 0, 15)
ui.pageText:SetText("Page 1")

ui.countText = ui:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ui.countText:SetPoint("BOTTOMLEFT", 120, 15)
ui.countText:SetText("Tracking: 0 members")

------------------------------------------------------------
-- Sorting
------------------------------------------------------------
local function SortByGS(a, b)
  return (a.gs or 0) > (b.gs or 0)
end
local function SortByClass(a, b)
  local ca = (GGSR_DB[a.name] and GGSR_DB[a.name].class) or ""
  local cb = (GGSR_DB[b.name] and GGSR_DB[b.name].class) or ""
  if ca == cb then return (a.gs or 0) > (b.gs or 0) end
  return ca < cb
end

------------------------------------------------------------
-- RenderPage
------------------------------------------------------------
function GGSR:RenderPage(sorted)
  for _, line in ipairs(linePool) do line:Hide() end
  local total = #sorted
  local totalPages = math.max(1, math.ceil(total / entriesPerPage))
  if currentPage > totalPages then currentPage = totalPages end

  local startIndex = (currentPage - 1) * entriesPerPage + 1
  local endIndex = math.min(startIndex + entriesPerPage - 1, total)
  local y, poolIndex = -5, 1

  for i = startIndex, endIndex do
    local entry = sorted[i]
    local data = GGSR_DB[entry.name]
    local gs = data.gearscore or "—"
    local class = data.class or "?"
    local color = "|cffaaaaaa"
    local classColor = CLASS_COLORS[class] and ("|cff" .. CLASS_COLORS[class]) or "|cff00ccff"

    if tonumber(gs) then
      if gs > 6000 then color = "|cff00ff00"
      elseif gs > 5000 then color = "|cffffff00"
      else color = "|cffff0000"
      end
    end

    local row = linePool[poolIndex]
    if not row then
      row = CreateFrame("Frame", nil, ui.content)
      row:SetSize(700, 16)
      linePool[poolIndex] = row
      row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.name:SetPoint("LEFT", 10, 0)
      row.class = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.class:SetPoint("LEFT", row.name, "LEFT", 170, 0)
      row.gs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.gs:SetPoint("LEFT", row.class, "LEFT", 150, 0)
      row.date = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
      row.date:SetPoint("LEFT", row.gs, "LEFT", 150, 0)
    end

    row:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 0, y)

    if not data.online then
      row.name:SetFontObject(GameFontDisableSmall)
      row.class:SetFontObject(GameFontDisableSmall)
      row.gs:SetFontObject(GameFontDisableSmall)
      row.date:SetFontObject(GameFontDisableSmall)
      row.name:SetText("|cff777777" .. entry.name .. "|r")
    else
      row.name:SetFontObject(GameFontHighlightSmall)
      row.name:SetText(color .. entry.name .. "|r")
    end

    row.class:SetText(classColor .. class .. "|r")
    row.gs:SetText(color .. "GS:" .. tostring(gs) .. "|r")
    row.date:SetText("|cffaaaaaa" .. (data.lastUpdate or "never") .. "|r")

    row:Show()
    y = y - 18
    poolIndex = poolIndex + 1
  end

  ui.content:SetHeight(math.abs(y) + 20)
  ui.pageText:SetText(string.format("Page %d / %d", currentPage, totalPages))
  ui.countText:SetText("Tracking: " .. total .. " members")
end

------------------------------------------------------------
-- ShowUI
------------------------------------------------------------
function GGSR:ShowUI()
  ui:Show()
  local sorted = {}
  for name, data in pairs(GGSR_DB) do
    if data.level == 80 and (showOffline or data.online) then
      if (not crazyMode) or (data.gearscore and data.gearscore >= 6200) then
        table.insert(sorted, { name = name, gs = data.gearscore or 0 })
      end
    end
  end
  if smartSortMode == 2 then
    table.sort(sorted, SortByClass)
  else
    table.sort(sorted, SortByGS)
  end
  ui.sorted = sorted
  currentPage = 1
  GGSR:RenderPage(sorted)
end

------------------------------------------------------------
-- Smart Checkbox Logic
------------------------------------------------------------
ui.toggleSmart:SetScript("OnClick", function(self, button)
  if button == "RightButton" then
    smartSortMode = smartSortMode + 1
    if smartSortMode > 3 then smartSortMode = 1 end
    smartLabel:SetText(SmartSortLabel())
    Print("SmartSort mode: " .. smartSortMode)
  end
  GGSR:ShowUI()
end)
ui.toggleSmart:RegisterForClicks("LeftButtonUp", "RightButtonUp")

------------------------------------------------------------
-- Pagination
------------------------------------------------------------
ui.nextPage:SetScript("OnClick", function()
  if ui.sorted then
    local totalPages = math.ceil(#ui.sorted / entriesPerPage)
    if currentPage < totalPages then
      currentPage = currentPage + 1
      GGSR:RenderPage(ui.sorted)
    end
  end
end)

ui.prevPage:SetScript("OnClick", function()
  if ui.sorted and currentPage > 1 then
    currentPage = currentPage - 1
    GGSR:RenderPage(ui.sorted)
  end
end)

------------------------------------------------------------
-- Slash Commands
------------------------------------------------------------
SLASH_GGSR1 = "/ggsr"
SlashCmdList["GGSR"] = function(msg)
  msg = (msg or ""):lower()
  if msg == "scan" then GGSR:ScanGuildRoster()
  elseif msg == "show" then GGSR:ShowUI()
  elseif msg == "sync" then SyncNotesWithGearScore()
  else
    Print("/ggsr scan - Refresh guild roster")
    Print("/ggsr show - Show roster window")
    Print("/ggsr sync - Replace all notes with GS (incl. offline)")
  end
end

------------------------------------------------------------
-- Events
------------------------------------------------------------
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GUILD_ROSTER_UPDATE")
frame:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_ENTERING_WORLD" then
    Print("GuildGearScoreRoster loaded. Auto-scan soon...")
    GuildRoster()
    self.elapsed = 0
    self:SetScript("OnUpdate", function(f, e)
      f.elapsed = (f.elapsed or 0) + e
      if f.elapsed >= 5 then
        f:SetScript("OnUpdate", nil)
        GGSR:ScanGuildRoster()
      end
    end)
  elseif event == "GUILD_ROSTER_UPDATE" then
    GGSR:ScanGuildRoster()
  end
end)
