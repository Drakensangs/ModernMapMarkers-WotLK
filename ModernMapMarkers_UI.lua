-- ModernMapMarkers_UI.lua (WotLK 3.3.5a)
-- Everything the player sees besides the markers themselves:
--   marker label		- name, level/faction and click hint shown on hover
--   marker menu		- popup list for grouped markers and 3+ destinations
--   Filter Markers		- dropdown on the world map
--   Find Marker		- panel listing every dungeon, raid and world boss
--   options			- Interface > AddOns > Modern Map Markers, or /mmm

local L = MMM.L
local Compat = MMM.Compat

local strfind	 = string.find
local strsub	 = string.sub
local gsub		 = string.gsub
local sformat	 = string.format
local tsort		 = table.sort
local math_floor = math.floor
local math_min	 = math.min
local math_max	 = math.max

-- ============================================================
-- Level and faction text
-- ============================================================

local FACTION_NAMES = {Alliance = FACTION_ALLIANCE, Horde = FACTION_HORDE, Neutral = FACTION_STANDING_LABEL4}

local FACTION_COLORS = {
	Alliance = {0.15, 0.59, 0.75},
	Horde	 = {0.89, 0.16, 0.10},
	Neutral  = {1,	  0.82, 0},
}

-- Difficulty colour of a level compared to the player's, like quest colours.
local function GetLevelColor(level, playerLevel)
	local delta = level - (playerLevel or UnitLevel("player"))
	if	   delta >= 5  then return 1,	 0.1,  0.1    -- red
	elseif delta >= 1  then return 1,	 0.5,  0.25   -- orange
	elseif delta >= -4 then return 1,	 1,    0	  -- yellow
	elseif delta >= -9 then return 0.25, 0.75, 0.25   -- green
	else					return 0.6,  0.6,  0.6	  -- grey
	end
end

-- Highest level in "60" or "55-60"; nil if info is not a level.
local function MaxLevel(info)
	local _, _, maxStr = strfind(info, "^%d+%-(%d+)$")
	return tonumber(maxStr or info)
end

-- "|cFFRRGGBB" colour code from 0-1 colour values.
local function ColorCode(r, g, b)
	return sformat("|cFF%02X%02X%02X", r * 255, g * 255, b * 255)
end

-- Marker names hold line breaks for the map label; lists show one line.
local function SingleLine(name)
	return (gsub(gsub(name, "|n", " "), "\n", " "))
end

-- ============================================================
-- Marker label
-- ============================================================
-- Shown in place of the zone name while a marker is hovered.

local markerLabel

local function CreateMarkerLabel()
	markerLabel = CreateFrame("Frame", "MMMMarkerLabelFrame", Compat.GetLabelParent())
	markerLabel:SetFrameStrata("TOOLTIP")
	markerLabel:SetFrameLevel(WorldMapDetailFrame:GetFrameLevel() + 10)
	markerLabel:SetWidth(400)
	markerLabel:SetHeight(60)

	-- Sit exactly where the zone name is and copy its look.
	local areaLabel = WorldMapFrameAreaLabel
	local labelFont = (areaLabel and areaLabel:GetFont()) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
	markerLabel:SetPoint("TOP", areaLabel or WorldMapDetailFrame, "TOP", 0, areaLabel and 0 or -10)

	markerLabel.name = markerLabel:CreateFontString(nil, "OVERLAY")
	markerLabel.name:SetPoint("TOP", markerLabel, "TOP", 0, 0)
	markerLabel.name:SetJustifyH("CENTER")
	if areaLabel then
		markerLabel.name:SetFont(areaLabel:GetFont())
		markerLabel.name:SetShadowColor(areaLabel:GetShadowColor())
		markerLabel.name:SetShadowOffset(areaLabel:GetShadowOffset())
		Compat.SetLabelColor(markerLabel.name, areaLabel)
	else
		markerLabel.name:SetFont(labelFont, 18, "OUTLINE, THICKOUTLINE")
		markerLabel.name:SetShadowColor(0, 0, 0, 1)
		markerLabel.name:SetShadowOffset(1, -1)
		markerLabel.name:SetTextColor(1, 0.82, 0)
	end

	-- Level range or faction.
	markerLabel.info = markerLabel:CreateFontString(nil, "OVERLAY")
	markerLabel.info:SetPoint("TOP", markerLabel.name, "BOTTOM", 0, -2)
	markerLabel.info:SetJustifyH("CENTER")
	markerLabel.info:SetFont(labelFont, 13, "OUTLINE")
	markerLabel.info:SetShadowColor(0, 0, 0, 1)
	markerLabel.info:SetShadowOffset(1, -1)

	-- Click hint.
	markerLabel.hint = markerLabel:CreateFontString(nil, "OVERLAY")
	markerLabel.hint:SetPoint("TOP", markerLabel.info, "BOTTOM", 0, -2)
	markerLabel.hint:SetJustifyH("CENTER")
	markerLabel.hint:SetFont(labelFont, 11, "OUTLINE")
	markerLabel.hint:SetShadowColor(0, 0, 0, 1)
	markerLabel.hint:SetShadowOffset(1, -1)
	markerLabel.hint:SetTextColor(0.8, 0.8, 0.8)

	markerLabel:Hide()
end

-- Shows the label. info is a level ("60", "55-60"), a faction or nil;
-- playerLevel is only passed on level-up, when UnitLevel() is still stale.
function MMM.ShowMarkerInfo(name, info, hint, playerLevel)
	if not markerLabel then CreateMarkerLabel() end
	if WorldMapFrameAreaLabel then WorldMapFrameAreaLabel:Hide() end
	Compat.ShowMarkerInfo(markerLabel)
	markerLabel.name:SetText(name)

	if info and info ~= "" then
		local color = FACTION_COLORS[info]
		if color then
			markerLabel.info:SetTextColor(color[1], color[2], color[3])
			markerLabel.info:SetText("(" .. (FACTION_NAMES[info] or info) .. ")")
		else
			local maxLevel = MaxLevel(info)
			markerLabel.info:SetTextColor(1, 0.82, 0)
			if maxLevel then
				markerLabel.info:SetText("(" .. LEVEL .. " " .. ColorCode(GetLevelColor(maxLevel, playerLevel)) .. info .. "|r)")
			else
				markerLabel.info:SetText("(" .. info .. ")")
			end
		end
		markerLabel.info:Show()
	else
		markerLabel.info:Hide()
	end

	if hint and hint ~= "" then
		markerLabel.hint:SetText(hint)
		markerLabel.hint:Show()
	else
		markerLabel.hint:Hide()
	end
	markerLabel:Show()
end

function MMM.HideMarkerInfo()
	if markerLabel then markerLabel:Hide() end
	if WorldMapFrameAreaLabel then WorldMapFrameAreaLabel:Show() end
	Compat.HideMarkerInfo()
end

-- ============================================================
-- Marker menu
-- ============================================================
-- One popup shared by every marker that offers a list: grouped instances
-- and transports with three or more destinations.

local MENU_BUTTON_HEIGHT = 22
local MENU_BUTTON_WIDTH  = 160   -- minimum; grows with the longest row
local MENU_PADDING		 = 8
local MENU_ICON_SIZE	 = 26
local MENU_ICON_GAP		 = 4
-- Icons that fill their texture are drawn smaller to look the same size.
local MENU_ICON_SIZES	 = {portal = 18, boat = 18, zepp = 18}

local destMenu
local destMenuPin   -- marker the open menu belongs to

local function HideDestMenu()
	destMenuPin = nil
	if destMenu then
		destMenu:Hide()
		destMenu.intercept:Hide()
	end
end
MMM.HideDestMenu = HideDestMenu

-- Keeps the menu above the map, its zone text and the marker label.
local function RefreshDestMenuLayer()
	if not destMenu then return end
	local level = WorldMapDetailFrame:GetFrameLevel()
	for _, name in ipairs({"WorldMapFrame", "WorldMapButton", "WorldMapFrameAreaFrame", "MMMMarkerLabelFrame"}) do
		local frame = getglobal(name)
		if frame then level = math_max(level, frame:GetFrameLevel()) end
	end
	destMenu:SetFrameStrata("TOOLTIP")
	destMenu:SetFrameLevel(level + 20)
	destMenu.intercept:SetFrameStrata("TOOLTIP")
	destMenu.intercept:SetFrameLevel(level + 19)
end

local function CreateDestMenu()
	local menuParent = Compat.GetUIParent(WorldMapDetailFrame)
	destMenu = CreateFrame("Frame", "MMMDestMenu", menuParent)
	destMenu:SetClampedToScreen(true)
	destMenu:EnableMouse(true)
	destMenu:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	destMenu:SetBackdropColor(0, 0, 0, 0.85)
	destMenu.buttons = {}
	destMenu:Hide()

	-- Invisible button over the whole map: a click anywhere else closes the menu.
	destMenu.intercept = CreateFrame("Button", nil, menuParent)
	destMenu.intercept:SetAllPoints(WorldMapDetailFrame)
	destMenu.intercept:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	destMenu.intercept:SetScript("OnClick", HideDestMenu)
	destMenu.intercept:Hide()

	destMenu:SetScript("OnShow", RefreshDestMenuLayer)
	destMenu:SetScript("OnHide", HideDestMenu)
	WorldMapFrame:HookScript("OnHide", HideDestMenu)

	if WorldMapButton then
		-- The map keeps highlighting the zone under the cursor, even through
		-- the menu. Undo that every frame while the cursor is on the menu.
		WorldMapButton:HookScript("OnUpdate", function()
			if destMenuPin and destMenu:IsShown() and destMenu:IsMouseOver() then
				if WorldMapHighlight then WorldMapHighlight:Hide() end
				WorldMapFrame.areaName = nil
				if WorldMapFrameAreaLabel then WorldMapFrameAreaLabel:SetText("") end
			end
		end)
	end

	-- The game and map addons re-layer the map when it changes size or mode.
	hooksecurefunc(WorldMapFrame, "SetFrameLevel", RefreshDestMenuLayer)
	hooksecurefunc(WorldMapDetailFrame, "SetFrameLevel", RefreshDestMenuLayer)
	if WorldMapButton then hooksecurefunc(WorldMapButton, "SetFrameLevel", RefreshDestMenuLayer) end
	if WorldMapFrameAreaFrame then hooksecurefunc(WorldMapFrameAreaFrame, "SetFrameLevel", RefreshDestMenuLayer) end
	hooksecurefunc(WorldMapFrame, "SetFrameStrata", RefreshDestMenuLayer)
	if WorldMapFrame_ResetFrameLevels then
		hooksecurefunc("WorldMapFrame_ResetFrameLevels", RefreshDestMenuLayer)
	end
	RefreshDestMenuLayer()
end

-- " (55-60)" or " (Alliance)", coloured like the marker label.
local function FormatEntryInfo(info, playerLevel)
	if not info or info == "" then return "" end
	local r, g, b = 1, 0.82, 0
	local text = tostring(info)
	local color = FACTION_COLORS[info]
	if color then
		r, g, b = color[1], color[2], color[3]
		text = FACTION_NAMES[info] or text
	else
		local maxLevel = MaxLevel(text)
		if maxLevel then r, g, b = GetLevelColor(maxLevel, playerLevel) end
	end
	return " " .. ColorCode(r, g, b) .. "(" .. text .. ")|r"
end

local function MenuButton_OnClick(self, button)
	local entry, pin = self.entry, self.owner
	HideDestMenu()
	if entry then MMM.ActivateMenuEntry(entry, button, pin) end
end

local function CreateMenuButton()
	local btn = CreateFrame("Button", nil, destMenu)
	btn:SetHeight(MENU_BUTTON_HEIGHT)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	btn.icon = btn:CreateTexture(nil, "ARTWORK")
	btn.icon:SetPoint("LEFT", btn, "LEFT", 4, 0)
	btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	btn.label:SetPoint("LEFT", btn.icon, "RIGHT", MENU_ICON_GAP, 0)
	btn.label:SetJustifyH("LEFT")
	btn:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end)
	btn:SetScript("OnLeave", function(self) self.label:SetTextColor(1, 0.82, 0) end)
	btn:SetScript("OnClick", MenuButton_OnClick)
	return btn
end

-- Level colours in an open menu after the player levelled up.
local function RefreshDestMenuInfo(playerLevel)
	if not destMenu or not destMenu:IsShown() then return end
	for i = 1, #destMenu.buttons do
		local btn = destMenu.buttons[i]
		if btn.entry and btn:IsShown() then
			btn.label:SetText(SingleLine(btn.entry.name) .. FormatEntryInfo(btn.entry.info, playerLevel))
		end
	end
end

-- Opens the menu next to a marker; a second click on the same marker closes
-- it. Entries hidden by the filters are left out.
function MMM.ShowDestMenu(pin)
	if destMenuPin == pin and destMenu and destMenu:IsShown() then HideDestMenu(); return end
	if not destMenu then CreateDestMenu() end
	HideDestMenu()

	-- Either the marker's menu entries, or one entry per destination.
	local entries = pin.markerMenu
	local list = entries or pin.transportDest
	if not list then return end

	local count, width = 0, MENU_BUTTON_WIDTH
	for i = 1, #list do
		local entry = entries and list[i]
		if not entry then
			local route = pin.transportRoute
			if type(route) == "table" then route = route[i] end
			entry = {name = list[i][3], kind = pin.markerKind, info = pin.markerInfo, dest = list[i], route = route}
		end
		if MMM.IsKindShown(entry.kind, entry.info) then
			count = count + 1
			local btn = destMenu.buttons[count]
			if not btn then
				btn = CreateMenuButton()
				destMenu.buttons[count] = btn
			end
			btn.entry, btn.owner = entry, pin
			local iconSize = MENU_ICON_SIZES[entry.kind] or MENU_ICON_SIZE
			btn.icon:SetWidth(iconSize)
			btn.icon:SetHeight(iconSize)
			btn.icon:SetTexture(MMM.TEXTURES[entry.kind])
			btn.label:SetText(SingleLine(entry.name) .. FormatEntryInfo(entry.info))
			btn.label:SetTextColor(1, 0.82, 0)
			width = math_max(width, btn.label:GetStringWidth() + iconSize + MENU_ICON_GAP + 12)
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", destMenu, "TOPLEFT", MENU_PADDING, -(MENU_PADDING + (count - 1) * MENU_BUTTON_HEIGHT))
			btn:Show()
		end
	end
	for i = 1, #destMenu.buttons do
		local btn = destMenu.buttons[i]
		if i > count then
			btn.entry, btn.owner = nil, nil
			btn:Hide()
		else
			btn:SetWidth(width)
		end
	end
	if count == 0 then return end

	destMenuPin = pin
	destMenu:SetWidth(width + MENU_PADDING * 2)
	destMenu:SetHeight(MENU_BUTTON_HEIGHT * count + MENU_PADDING * 2)

	-- Place the menu up and to the right of the marker, flipping to the
	-- other side where it would leave the map. The marker and the map may
	-- be scaled differently from the menu, so convert both to menu units.
	local menuScale = destMenu:GetEffectiveScale()
	local pinScale = pin:GetEffectiveScale() / menuScale
	local mapScale = WorldMapDetailFrame:GetEffectiveScale() / menuScale
	local centerX, centerY = pin:GetCenter()
	centerX, centerY = centerX * pinScale, centerY * pinScale
	local halfSize = pin.originalSize * pinScale * 0.5
	local left	 = WorldMapDetailFrame:GetLeft() * mapScale + 4
	local right  = WorldMapDetailFrame:GetRight() * mapScale - 4
	local bottom = WorldMapDetailFrame:GetBottom() * mapScale + 4
	local top	 = WorldMapDetailFrame:GetTop() * mapScale - 4
	local menuWidth, menuHeight = destMenu:GetWidth(), destMenu:GetHeight()
	local x, y = centerX + halfSize + 4, centerY + halfSize - 4
	if y + menuHeight > top then y = centerY - halfSize + 4 - menuHeight end
	if x + menuWidth > right then x = centerX - halfSize - 4 - menuWidth end
	x = math_max(left, math_min(x, right - menuWidth))
	y = math_max(bottom, math_min(y, top - menuHeight))
	destMenu:ClearAllPoints()
	destMenu:SetPoint("BOTTOMLEFT", pin, "CENTER", x - centerX, y - centerY)
	destMenu:Show()
	destMenu.intercept:Show()
end

-- ============================================================
-- Filter Markers dropdown
-- ============================================================

-- "Points of Interest" filter: hides the game's own landmarks (towns, etc.)
-- on continent maps, where they crowd the markers. Runs after every map
-- update because the game shows them again each time.
local function ApplyPOIFilter()
	local db = ModernMapMarkersDB
	if not db or db.showPointsOfInterest ~= false then return end
	if GetCurrentMapContinent() < 0 or GetCurrentMapZone() ~= 0 then return end
	-- Hidden, not just transparent, so they cannot be hovered or clicked.
	for i = 1, (NUM_WORLDMAP_POIS or 0) do
		local poi = getglobal("WorldMapFramePOI" .. i)
		if poi then poi:Hide() end
	end
end

local poiHooksInstalled = false
local function HookPOIs()
	if poiHooksInstalled then return end
	poiHooksInstalled = true
	hooksecurefunc("WorldMapFrame_Update", ApplyPOIFilter)
	WorldMapFrame:HookScript("OnShow", ApplyPOIFilter)
	ApplyPOIFilter()
end

-- Redraws the markers after a filter changed.
local function ApplyChange()
	MMM.ForceRedraw()
	MMM.UpdateMarkers()
end

-- Fills the dropdown. The menu stays open on click so several filters can
-- be changed in one go.
local function InitFilterDropdown()
	local db = ModernMapMarkersDB
	if not db then return end

	local function addToggle(text, key, onChange)
		local info = {text = text, checked = db[key], keepShownOnClick = 1}
		info.func = function()
			db[key] = not db[key]
			if onChange then onChange() end
			ApplyChange()
		end
		UIDropDownMenu_AddButton(info, 1)
	end

	local function addHeader(text)
		UIDropDownMenu_AddButton({text = text, isTitle = 1, notCheckable = 1}, 1)
	end

	-- One choice out of a group ("Show All" / Alliance / Horde).
	local function addFactionRadio(text, dbKey, value)
		local info = {text = text, keepShownOnClick = 1}
		info.checked = function() return db[dbKey] == value end
		info.func = function()
			db[dbKey] = value
			ApplyChange()
			-- The menu only ticks the clicked row; untick the others by
			-- asking every row with a check function for its state again.
			local i = 1
			while true do
				local btn = getglobal("DropDownList1Button" .. i)
				if not btn then break end
				local check = getglobal("DropDownList1Button" .. i .. "Check")
				if check and type(btn.checked) == "function" then
					if btn.checked() then check:Show() else check:Hide() end
				end
				i = i + 1
			end
		end
		UIDropDownMenu_AddButton(info, 1)
	end

	-- Master switch: also stops the addon listening for map changes.
	local info = {text = L["All Markers"], checked = db.showMarkers, keepShownOnClick = 1}
	info.func = function()
		db.showMarkers = not db.showMarkers
		if not db.showMarkers then MMM.ClearMarkers() end
		MMM.SetUpdateEnabled(db.showMarkers)
		ApplyChange()
	end
	UIDropDownMenu_AddButton(info, 1)

	addToggle(L["Dungeons"],		   "showDungeons")
	addToggle(L["Raids"],			   "showRaids")
	addToggle(L["World Bosses"],	   "showWorldBosses")
	addToggle(L["Points of Interest"], "showPointsOfInterest", function() WorldMapFrame_Update() end)
	addHeader(L["Transport"])
	addToggle(L["Boats"],			   "showBoats")
	addToggle(L["Zeppelins"],		   "showZeppelins")
	addToggle(L["Trams"],			   "showTrams")
	addToggle(L["Portals"],			   "showPortals")
	addHeader(L["Transport Faction"])
	addFactionRadio(L["Show All"],							  "transportFaction", "all")
	addFactionRadio("|cFF2592C5" .. FACTION_ALLIANCE .. "|r", "transportFaction", "Alliance")
	addFactionRadio("|cFFE32A19" .. FACTION_HORDE .. "|r",	  "transportFaction", "Horde")
	addHeader(L["Portal Faction"])
	addFactionRadio(L["Show All"],							  "portalFaction", "all")
	addFactionRadio("|cFF2592C5" .. FACTION_ALLIANCE .. "|r", "portalFaction", "Alliance")
	addFactionRadio("|cFFE32A19" .. FACTION_HORDE .. "|r",	  "portalFaction", "Horde")
end

-- ============================================================
-- Find Marker panel
-- ============================================================
-- Layout: continent buttons (2 x 2), marker type buttons, then a scrolling
-- list. A list entry takes one row, or two if its name has a comment.

local continentNames = {GetMapContinents()}
local FIND_CONTINENTS = {
	{id = 1, label = continentNames[1]},
	{id = 2, label = continentNames[2]},
	{id = 3, label = continentNames[3]},
	{id = 4, label = continentNames[4]},
}
local FIND_TYPES = {
	{id = "dungeon",   label = L["Dungeons"]},
	{id = "raid",	   label = L["Raids"]},
	{id = "worldboss", label = L["World Bosses"]},
}

local PANEL_WIDTH	   = 260
local SCROLLBAR_SPACE  = 22
local ROW_TEXT_INSET   = 4
local ROW_TEXT_GAP	   = 8
local SELECTOR_INSET   = 8
local ROW_HEIGHT	   = 16
local MAX_VISIBLE_ROWS = 12
local BUTTON_HEIGHT	   = 20
local BUTTON_SPACING   = 2
local PANEL_PADDING	   = 8
local CONT_PER_ROW	   = 2
-- Distance from the panel's top to the list: three rows of buttons.
local LIST_AREA_TOP	   = PANEL_PADDING + (BUTTON_HEIGHT + BUTTON_SPACING) * 3 + 4

local findActiveContinent = 1
local findActiveType	  = "dungeon"
local findDisplayList	  = {}	 -- rows of the list: {kind = "name" | "comment", ...}
local findScratchList	  = {}	 -- reused while sorting
local findVisibleTypes	  = {}	 -- type buttons that have entries on this continent
local findTotalSlots	  = 0
local findPanel
local findContButtons	  = {}
local findTypeButtons	  = {}
local findRowButtons	  = {}
local findScrollFrame
local findMeasureText

local function CreateSelectorButton(name, parent, width, text)
	local btn = CreateFrame("Button", name, parent)
	btn:SetWidth(width)
	btn:SetHeight(BUTTON_HEIGHT)
	btn:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = {left = 2, right = 2, top = 2, bottom = 2},
	})
	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER", 0, 0)
	label:SetText(text)
	btn.label = label
	btn:SetScript("OnEnter", function(self)
		if not self.isActive then self:SetBackdropColor(0.3, 0.3, 0.3, 1) end
	end)
	btn:SetScript("OnLeave", function(self)
		if not self.isActive then self:SetBackdropColor(0.15, 0.15, 0.15, 1) end
	end)
	btn.isActive = false
	btn:SetBackdropColor(0.15, 0.15, 0.15, 1)
	btn:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	return btn
end

local function SetSelectorActive(btn, active)
	btn.isActive = active
	if active then
		btn:SetBackdropColor(0.2, 0.4, 0.7, 1)
		btn:SetBackdropBorderColor(0.4, 0.6, 1.0, 1)
		btn.label:SetTextColor(1, 1, 1)
	else
		btn:SetBackdropColor(0.15, 0.15, 0.15, 1)
		btn:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
		btn.label:SetTextColor(0.8, 0.8, 0.8)
	end
end

-- Lowest level first, then alphabetical.
local function SortByLevelThenName(a, b)
	local _, _, av = strfind(a.description or "", "^(%d+)")
	local _, _, bv = strfind(b.description or "", "^(%d+)")
	local an, bn = tonumber(av) or 0, tonumber(bv) or 0
	if an == bn then return (a.name or "") < (b.name or "") end
	return an < bn
end

local function LayoutFindSelectors()
	local innerWidth = findPanel:GetWidth() - PANEL_PADDING * 2
	local halfWidth = (innerWidth - BUTTON_SPACING) / CONT_PER_ROW
	for i = 1, #findContButtons do findContButtons[i]:SetWidth(halfWidth) end
	local n = #findVisibleTypes
	local btnW = (innerWidth - BUTTON_SPACING * (n - 1)) / math_max(n, 1)
	local anchor = findContButtons[CONT_PER_ROW + 1]
	for j = 1, n do
		local btn = findVisibleTypes[j]
		btn:SetWidth(btnW)
		btn:ClearAllPoints()
		if j == 1 then
			btn:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -BUTTON_SPACING)
		else
			btn:SetPoint("TOPLEFT", findVisibleTypes[j - 1], "TOPRIGHT", BUTTON_SPACING, 0)
		end
	end
end

local function MeasureFindText(text, fontString)
	if not text or text == "" then return 0 end
	findMeasureText:SetFont(fontString:GetFont())
	findMeasureText:SetText(text)
	return math.ceil(findMeasureText:GetStringWidth()) + 4
end

local function SizeFindPanel()
	local width = PANEL_WIDTH
	local row = findRowButtons[1]
	for i = 1, #findDisplayList do
		local slot = findDisplayList[i]
		local textWidth = MeasureFindText(slot.text, row.nameText)
		if slot.kind == "name" and slot.lvlText ~= "" then
			textWidth = textWidth + MeasureFindText(slot.lvlText, row.lvlText) + ROW_TEXT_GAP
		end
		width = math_max(width, textWidth + ROW_TEXT_INSET * 2 + PANEL_PADDING * 2 + SCROLLBAR_SPACE)
	end
	for i = 1, #findContButtons do
		local btn = findContButtons[i]
		width = math_max(width, (MeasureFindText(btn.label:GetText(), btn.label) + SELECTOR_INSET * 2) * CONT_PER_ROW
			+ BUTTON_SPACING + PANEL_PADDING * 2)
	end
	local n = #findVisibleTypes
	for i = 1, n do
		local btn = findVisibleTypes[i]
		width = math_max(width, (MeasureFindText(btn.label:GetText(), btn.label) + SELECTOR_INSET * 2) * n
			+ BUTTON_SPACING * (n - 1) + PANEL_PADDING * 2)
	end
	findPanel:SetWidth(math.ceil(width))
	LayoutFindSelectors()
end

-- Fills the visible rows from findDisplayList at the current scroll offset.
local function DrawFindRows()
	local offset = FauxScrollFrame_GetOffset(findScrollFrame)
	for i = 1, MAX_VISIBLE_ROWS do
		local row	  = findRowButtons[i]
		local slotIdx = offset + i
		row.hlTex:Hide()

		if slotIdx <= findTotalSlots then
			local slot = findDisplayList[slotIdx]
			local rowWidth = findPanel:GetWidth() - PANEL_PADDING * 2 - SCROLLBAR_SPACE
			if slot.kind == "name" then
				row.nameRow = nil
				row.nameText:SetTextColor(1, 1, 1)
				row.nameText:SetText(slot.text)
				row.lvlText:SetText(slot.lvlText or "")
				local levelWidth = MeasureFindText(slot.lvlText, row.lvlText)
				row.lvlText:SetWidth(math_max(levelWidth, 1))
				row.nameText:SetWidth(rowWidth - ROW_TEXT_INSET * 2 - (levelWidth > 0 and levelWidth + ROW_TEXT_GAP or 0))
				row.dataContinent = slot.continent
				row.dataZone	  = slot.zone
				row.dataName	  = slot.dataName
				-- A name with a comment highlights both of its rows.
				if slot.hasComment and i < MAX_VISIBLE_ROWS then
					row.hlTex:ClearAllPoints()
					row.hlTex:SetPoint("TOPLEFT",	  row, "TOPLEFT",	  0,  0)
					row.hlTex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, -ROW_HEIGHT)
				else
					row.hlTex:SetAllPoints(row)
				end
			else
				-- Comment row: acts as part of the name row above it.
				local parent = findDisplayList[slotIdx - 1]
				row.nameText:SetText(slot.text)
				row.nameText:SetTextColor(0.55, 0.55, 0.55)
				row.nameText:SetWidth(rowWidth - ROW_TEXT_INSET * 2)
				row.lvlText:SetText("")
				row.dataContinent = parent.continent
				row.dataZone	  = parent.zone
				row.dataName	  = parent.dataName
				row.nameRow		  = findRowButtons[i - 1]	-- nil on the first row
			end
			row:Show()
		else
			row.dataContinent = nil
			row.dataZone	  = nil
			row.dataName	  = nil
			row.nameRow		  = nil
			row:Hide()
		end
	end
end

-- Rebuilds the list for the selected continent and type.
-- playerLevel: see MMM.ShowMarkerInfo. keepScroll keeps the scroll position.
local function RebuildFindList(playerLevel, keepScroll)
	local flatData = MMM.GetFlatData()
	wipe(findScratchList)
	for i = 1, #flatData do
		local d = flatData[i]
		if d.continent == findActiveContinent and d.type == findActiveType then
			findScratchList[#findScratchList + 1] = d
		end
	end
	tsort(findScratchList, SortByLevelThenName)

	wipe(findDisplayList)
	for i = 1, #findScratchList do
		local data = findScratchList[i]
		-- Split "Name\n|cFF808080(comment)|r" into its two rows.
		local baseName = gsub(data.name, "|n", " ")
		local comment
		local newline = strfind(baseName, "\n", 1, true)
		if newline then
			comment  = strsub(baseName, newline + 1)
			baseName = strsub(baseName, 1, newline - 1)
		end

		local lvlStr = ""
		if data.description then
			local maxLevel = MaxLevel(data.description)
			if maxLevel then
				lvlStr = LEVEL .. " " .. ColorCode(GetLevelColor(maxLevel, playerLevel)) .. data.description .. "|r"
			else
				lvlStr = LEVEL .. " " .. data.description
			end
		end

		findDisplayList[#findDisplayList + 1] = {
			kind = "name", text = baseName, lvlText = lvlStr,
			continent = data.continent, zone = data.zone,
			dataName = data.name, hasComment = (comment ~= nil),
		}

		if comment then
			-- The row has its own grey colour; drop the colour codes.
			local _, colorEnd = strfind(comment, "^|c%x%x%x%x%x%x%x%x")
			if colorEnd then comment = strsub(comment, colorEnd + 1) end
			local resetStart = strfind(comment, "|r$")
			if resetStart then comment = strsub(comment, 1, resetStart - 1) end
			findDisplayList[#findDisplayList + 1] = {kind = "comment", text = comment}
		end
	end

	findTotalSlots = #findDisplayList
	SizeFindPanel()
	findPanel:SetHeight(LIST_AREA_TOP + math_min(findTotalSlots, MAX_VISIBLE_ROWS) * ROW_HEIGHT + PANEL_PADDING + 4)
	FauxScrollFrame_SetOffset(findScrollFrame, keepScroll and FauxScrollFrame_GetOffset(findScrollFrame) or 0)
	FauxScrollFrame_Update(findScrollFrame, findTotalSlots, MAX_VISIBLE_ROWS, ROW_HEIGHT)
	DrawFindRows()
end

-- Highlights the selected continent and type, and shows only the type
-- buttons that have entries on that continent (Northrend has no world
-- bosses, for example), stretched to fill the row.
local function UpdateFindButtonStates()
	for i = 1, #FIND_CONTINENTS do
		SetSelectorActive(findContButtons[i], FIND_CONTINENTS[i].id == findActiveContinent)
	end

	local flatData	  = MMM.GetFlatData()
	local typeVisible = {}
	for di = 1, #flatData do
		local d = flatData[di]
		if d.continent == findActiveContinent then typeVisible[d.type] = true end
	end

	-- Fall back to the first available type if the selected one has no entries.
	if not typeVisible[findActiveType] then
		for i = 1, #FIND_TYPES do
			if typeVisible[FIND_TYPES[i].id] then findActiveType = FIND_TYPES[i].id; break end
		end
	end

	wipe(findVisibleTypes)
	for i = 1, #FIND_TYPES do
		if typeVisible[FIND_TYPES[i].id] then
			findVisibleTypes[#findVisibleTypes + 1] = findTypeButtons[i]
			findTypeButtons[i]:Show()
		else
			findTypeButtons[i]:Hide()
		end
		SetSelectorActive(findTypeButtons[i], FIND_TYPES[i].id == findActiveType)
	end
	LayoutFindSelectors()
end

local function FindRow_OnClick(self)
	if self.dataContinent then
		MMM.FindMarker(self.dataContinent, self.dataZone, self.dataName)
	end
end

-- A comment row lights up its name row; see DrawFindRows.
local function FindRow_OnEnter(self)
	if self.dataName then
		if self.nameRow then self.nameRow.hlTex:Show() else self.hlTex:Show() end
	end
end

local function FindRow_OnLeave(self)
	if self.nameRow then self.nameRow.hlTex:Hide() else self.hlTex:Hide() end
end

local function CreateFindPanel(anchorFrame)
	findPanel = CreateFrame("Frame", "MMMFindPanel", Compat.GetUIParent(WorldMapFrame))
	findPanel:SetFrameStrata(Compat.GetPanelStrata())
	findPanel:SetFrameLevel(100)
	findPanel:SetClampedToScreen(true)
	findPanel:SetWidth(PANEL_WIDTH)
	findPanel:SetHeight(100)
	findPanel:SetPoint("TOPRIGHT", anchorFrame, "BOTTOMRIGHT", -16, 0)
	findPanel:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = {left = 4, right = 4, top = 4, bottom = 4},
	})
	findPanel:SetBackdropColor(0.1, 0.1, 0.1, 0.95)
	findPanel:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	findPanel:Hide()
	findMeasureText = findPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	findMeasureText:Hide()

	-- Continent buttons, CONT_PER_ROW to a row.
	local halfWidth = (PANEL_WIDTH - PANEL_PADDING * 2 - BUTTON_SPACING) / 2
	for i = 1, #FIND_CONTINENTS do
		local cont = FIND_CONTINENTS[i]
		local col  = (i - 1) % CONT_PER_ROW
		local row  = math_floor((i - 1) / CONT_PER_ROW)
		local btn  = CreateSelectorButton("MMMFind_Cont" .. i, findPanel, halfWidth, cont.label)
		if col > 0 then
			btn:SetPoint("TOPLEFT", findContButtons[i - 1], "TOPRIGHT", BUTTON_SPACING, 0)
		elseif row > 0 then
			btn:SetPoint("TOPLEFT", findContButtons[i - CONT_PER_ROW], "BOTTOMLEFT", 0, -BUTTON_SPACING)
		else
			btn:SetPoint("TOPLEFT", findPanel, "TOPLEFT", PANEL_PADDING, -PANEL_PADDING)
		end
		btn:SetScript("OnClick", function()
			findActiveContinent = cont.id
			UpdateFindButtonStates()
			RebuildFindList()
		end)
		findContButtons[i] = btn
	end

	-- Type buttons; UpdateFindButtonStates sizes and places them.
	for i = 1, #FIND_TYPES do
		local tp  = FIND_TYPES[i]
		local btn = CreateSelectorButton("MMMFind_Type" .. i, findPanel, halfWidth, tp.label)
		btn:SetScript("OnClick", function()
			findActiveType = tp.id
			UpdateFindButtonStates()
			RebuildFindList()
		end)
		findTypeButtons[i] = btn
	end

	-- The list reuses MAX_VISIBLE_ROWS row buttons; scrolling only changes
	-- which entries they show.
	findScrollFrame = CreateFrame("ScrollFrame", "MMMFindScroll", findPanel, "FauxScrollFrameTemplate")
	findScrollFrame:SetPoint("TOPLEFT",		findPanel, "TOPLEFT",	  PANEL_PADDING,	   -LIST_AREA_TOP)
	findScrollFrame:SetPoint("BOTTOMRIGHT", findPanel, "BOTTOMRIGHT", -PANEL_PADDING - SCROLLBAR_SPACE, PANEL_PADDING)
	findScrollFrame:SetScript("OnVerticalScroll", function(self, offset)
		FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, DrawFindRows)
	end)

	for i = 1, MAX_VISIBLE_ROWS do
		local row = CreateFrame("Button", "MMMFind_Row" .. i, findPanel)
		row:SetHeight(ROW_HEIGHT)
		row:SetPoint("TOPLEFT", findScrollFrame, "TOPLEFT", 0, -((i - 1) * ROW_HEIGHT))
		row:SetPoint("RIGHT",   findScrollFrame, "RIGHT",   0, 0)

		local hlTex = row:CreateTexture(nil, "OVERLAY")
		hlTex:SetAllPoints(row)
		hlTex:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		hlTex:SetBlendMode("ADD")
		hlTex:SetAlpha(0.7)
		hlTex:Hide()
		row.hlTex = hlTex

		local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		nameText:SetPoint("TOPLEFT",	row, "TOPLEFT",	   ROW_TEXT_INSET, 0)
		nameText:SetPoint("BOTTOMLEFT",	row, "BOTTOMLEFT", ROW_TEXT_INSET, 0)
		nameText:SetJustifyH("LEFT")
		nameText:SetJustifyV("MIDDLE")
		row.nameText = nameText

		local lvlText = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		lvlText:SetPoint("TOPRIGHT",	row, "TOPRIGHT",	-ROW_TEXT_INSET, 0)
		lvlText:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -ROW_TEXT_INSET, 0)
		lvlText:SetJustifyH("RIGHT")
		lvlText:SetJustifyV("MIDDLE")
		row.lvlText = lvlText

		row:SetScript("OnClick", FindRow_OnClick)
		row:SetScript("OnEnter", FindRow_OnEnter)
		row:SetScript("OnLeave", FindRow_OnLeave)
		row:Hide()
		findRowButtons[i] = row
	end

	WorldMapFrame:HookScript("OnHide", function() findPanel:Hide() end)
end

-- Opens the map a marker is on and pulses the marker.
-- markerName is the marker's full name, comment included.
function MMM.FindMarker(continentID, zoneID, markerName)
	if not WorldMapFrame:IsVisible() then ShowUIPanel(WorldMapFrame) end
	MMM.PlaySoundFile("Sound\\Interface\\MapPing.wav")
	MMM.pendingHighlight = markerName
	if GetCurrentMapContinent() == continentID and GetCurrentMapZone() == zoneID then
		-- Already on that map: redraw so the pulse starts.
		ApplyChange()
	else
		SetMapZoom(continentID, zoneID)
	end
end

-- ============================================================
-- World map dropdowns
-- ============================================================

-- Shows or hides both dropdowns according to the "Show Dropdown Menus" option.
local function ApplyDropdownVisibility()
	local visible = ModernMapMarkersDB and ModernMapMarkersDB.showDropdownMenus
	visible = Compat.GetDropdownVisibility(visible)
	if MMMFilterDropdown then
		if visible then MMMFilterDropdown:Show() else MMMFilterDropdown:Hide() end
	end
	if MMMFindDropdown then
		if visible then MMMFindDropdown:Show() else MMMFindDropdown:Hide() end
	end
	if not visible then
		if UIDROPDOWNMENU_OPEN_MENU and (UIDROPDOWNMENU_OPEN_MENU == MMMFilterDropdown
			or UIDROPDOWNMENU_OPEN_MENU == MMMFindDropdown) then
			CloseDropDownMenus()
		end
		if findPanel then findPanel:Hide() end
	end
end

local function ToggleFindPanel()
	PlaySound("igMainMenuOptionCheckBoxOn")
	if not findPanel then
		CreateFindPanel(MMMFindDropdown)
		Compat.SkinFindPanel()
		Compat.PositionDropdowns()   -- gives the new panel the right scale
	end
	if findPanel:IsShown() then
		findPanel:Hide()
	else
		-- Start on the continent the map is showing.
		local c = GetCurrentMapContinent()
		if c >= 1 and c <= 4 then findActiveContinent = c end
		UpdateFindButtonStates()
		RebuildFindList()
		findPanel:Show()
	end
end

local function CreateDropdowns()
	local uiParent = Compat.GetUIParent(WorldMapFrame)
	local filterDropdown = CreateFrame("Frame", "MMMFilterDropdown", uiParent, "UIDropDownMenuTemplate")
	local findDropdown   = CreateFrame("Frame", "MMMFindDropdown",   uiParent, "UIDropDownMenuTemplate")
	local filterBtn = getglobal("MMMFilterDropdownButton")
	local findBtn   = getglobal("MMMFindDropdownButton")

	-- Stay on the map's layer, just above its contents; map addons move it.
	local function ApplyDropdownStrata()
		local strata = WorldMapFrame:GetFrameStrata()
		local baseLevel = WorldMapFrame:GetFrameLevel() + 10
		filterDropdown:SetFrameStrata(strata)
		filterDropdown:SetFrameLevel(baseLevel)
		findDropdown:SetFrameStrata(strata)
		findDropdown:SetFrameLevel(baseLevel)
		if filterBtn then filterBtn:SetFrameLevel(baseLevel + 2) end
		if findBtn then findBtn:SetFrameLevel(baseLevel + 2) end
		if findPanel then
			findPanel:SetFrameStrata("TOOLTIP")
			findPanel:SetFrameLevel(100)
		end
	end
	ApplyDropdownStrata()
	hooksecurefunc(WorldMapFrame, "SetFrameStrata", ApplyDropdownStrata)

	Compat.HookDropdownVisibility(ApplyDropdownVisibility, function()
		filterDropdown:Hide()
		findDropdown:Hide()
		if findPanel then findPanel:Hide() end
	end)

	Compat.PositionDropdowns()

	UIDropDownMenu_SetWidth(filterDropdown, 120)
	UIDropDownMenu_SetButtonWidth(filterDropdown, 125)
	UIDropDownMenu_SetWidth(findDropdown, 120)
	UIDropDownMenu_SetButtonWidth(findDropdown, 125)
	UIDropDownMenu_SetText(filterDropdown, L["Filter Markers"])
	UIDropDownMenu_SetText(findDropdown,   L["Find Marker"])
	-- Find Marker only looks like a dropdown: it has no list of its own and
	-- its button opens the panel instead.
	UIDropDownMenu_Initialize(findDropdown, function() end)
	UIDropDownMenu_Initialize(filterDropdown, InitFilterDropdown)
	if findBtn then findBtn:SetScript("OnClick", ToggleFindPanel) end
end

-- ============================================================
-- Options panel
-- ============================================================
-- Changes apply at once. Cancel puts back the values from when the panel
-- was opened; Defaults resets the options on this panel only.

local optionsPanel = CreateFrame("Frame", "MMMOptionsPanel", UIParent)
optionsPanel.name = L["Modern Map Markers"]
optionsPanel:Hide()

local title = optionsPanel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText(optionsPanel.name)

local function CreateSection(label, anchor, offset)
	local heading = optionsPanel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	heading:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offset)
	heading:SetText(label)
	return heading
end

local section = CreateSection(L["World Map"], title, -24)
local markerSection = CreateSection(L["Markers"], section, -92)
local optionButtons = {}	   -- [saved setting] = its checkbox
local originalOptions		   -- values to restore on Cancel
local markerSizeSlider
local refreshingOptions = false -- true while the slider is set from code

-- Makes the controls show the saved settings.
local function RefreshOptionButtons()
	if not ModernMapMarkersDB then return end
	for key, button in pairs(optionButtons) do
		button:SetChecked(ModernMapMarkersDB[key])
	end
	refreshingOptions = true
	markerSizeSlider:SetValue(ModernMapMarkersDB.markerSize)
	getglobal("MMMMarkerSizeText"):SetText(L["Marker Size"] .. ": |cffffffff" .. ModernMapMarkersDB.markerSize .. "|r")
	refreshingOptions = false
end

-- Applies every option to the map.
local function ApplyOptions()
	ApplyDropdownVisibility()
	ApplyChange()
	MMM.RefreshVisibleTooltip()
	RefreshOptionButtons()
end

local function SetOptionTooltip(control, label, tooltip)
	control:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(label)
		GameTooltip:AddLine(tooltip, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	control:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Checkbox bound to a saved setting.
local function CreateOption(name, key, label, tooltip, anchor, offset)
	local button = CreateFrame("CheckButton", name, optionsPanel, "InterfaceOptionsCheckButtonTemplate")
	button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -2, offset)
	getglobal(name .. "Text"):SetText(label)
	SetOptionTooltip(button, label, tooltip)
	button:SetScript("OnClick", function(self)
		if not ModernMapMarkersDB then return end
		ModernMapMarkersDB[key] = self:GetChecked() and true or false
		PlaySound(ModernMapMarkersDB[key] and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
		ApplyOptions()
	end)
	optionButtons[key] = button
end

CreateOption("MMMShowDropdownMenus", "showDropdownMenus", L["Show Dropdown Menus"],
	L["Show the Filter Markers and Find Marker menus on the world map."], section, -12)
CreateOption("MMMShowHints", "showTransportHints", L["Show Hints"],
	L["Show click hints when hovering over markers."], section, -44)
CreateOption("MMMShowContinentMarkers", "showContinentMarkers", L["Show Continent Markers"],
	L["Show markers on the continent maps."], markerSection, -12)

markerSizeSlider = CreateFrame("Slider", "MMMMarkerSize", optionsPanel, "OptionsSliderTemplate")
markerSizeSlider:SetPoint("TOPLEFT", markerSection, "BOTTOMLEFT", 4, -68)
markerSizeSlider:SetWidth(200)
markerSizeSlider:SetHeight(16)
markerSizeSlider:SetMinMaxValues(MMM.MARKER_SIZE_MIN, MMM.MARKER_SIZE_MAX)
markerSizeSlider:SetValueStep(1)
getglobal("MMMMarkerSizeLow"):SetTextColor(1, 1, 1)
getglobal("MMMMarkerSizeLow"):SetText(MMM.MARKER_SIZE_MIN)
getglobal("MMMMarkerSizeHigh"):SetTextColor(1, 1, 1)
getglobal("MMMMarkerSizeHigh"):SetText(MMM.MARKER_SIZE_MAX)
getglobal("MMMMarkerSizeText"):SetFontObject(GameFontNormal)
getglobal("MMMMarkerSizeText"):SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
getglobal("MMMMarkerSizeText"):SetText(L["Marker Size"])
SetOptionTooltip(markerSizeSlider, L["Marker Size"], L["Change the size of the markers on the world map."])
markerSizeSlider:SetScript("OnValueChanged", function(self, value)
	if refreshingOptions or not ModernMapMarkersDB then return end
	value = math_floor(value + 0.5)
	if value == ModernMapMarkersDB.markerSize then return end
	ModernMapMarkersDB.markerSize = value
	MMM.ApplyMarkerSize()
	RefreshOptionButtons()
end)

-- Called by the game whenever the panel is shown.
optionsPanel.refresh = function()
	if not ModernMapMarkersDB then return end
	if not originalOptions then
		originalOptions = {}
		for key in pairs(optionButtons) do originalOptions[key] = ModernMapMarkersDB[key] end
		originalOptions.markerSize = ModernMapMarkersDB.markerSize
	end
	RefreshOptionButtons()
end
optionsPanel.okay = function() originalOptions = nil end
optionsPanel.cancel = function()
	if originalOptions then
		for key, value in pairs(originalOptions) do ModernMapMarkersDB[key] = value end
		originalOptions = nil
		ApplyOptions()
	end
end
optionsPanel.default = function()
	if not ModernMapMarkersDB then return end
	optionsPanel.refresh()   -- make sure Cancel can still undo this
	for key in pairs(optionButtons) do ModernMapMarkersDB[key] = true end
	ModernMapMarkersDB.markerSize = MMM.MARKER_SIZE_DEFAULT
	ApplyOptions()
end
InterfaceOptions_AddCategory(optionsPanel)

SLASH_MMM1 = "/mmm"
SlashCmdList["MMM"] = function()
	-- Called twice on purpose: the first call only opens the window when
	-- the AddOns list has not been shown before.
	InterfaceOptionsFrame_OpenToCategory(optionsPanel)
	InterfaceOptionsFrame_OpenToCategory(optionsPanel)
end

-- Lets MMM_Compat.lua reach the Find Marker frames (ElvUI skin, scaling).
Compat.BindUI(function()
	return {
		findPanel = findPanel,
		findContButtons = findContButtons,
		findTypeButtons = findTypeButtons,
		findRowButtons = findRowButtons,
	}
end)

-- ============================================================
-- Startup
-- ============================================================

local function InitDropdowns()
	if MMMFilterDropdown then return end
	CreateDropdowns()
	Compat.InitializeUI()
	ApplyDropdownVisibility()
end

local uiFrame = CreateFrame("Frame")
uiFrame:RegisterEvent("VARIABLES_LOADED")
uiFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
uiFrame:RegisterEvent("PLAYER_LEVEL_UP")
uiFrame:SetScript("OnEvent", function(self, event, newLevel)
	if event == "PLAYER_LEVEL_UP" then
		-- Level colours: refresh whatever is on screen.
		if findPanel and findPanel:IsShown() then RebuildFindList(newLevel, true) end
		RefreshDestMenuInfo(newLevel)
		MMM.RefreshVisibleTooltip(newLevel)
	elseif event == "VARIABLES_LOADED" then
		HookPOIs()
		InitDropdowns()
		self:UnregisterEvent("VARIABLES_LOADED")
	elseif event == "PLAYER_ENTERING_WORLD" then
		HookPOIs()
		InitDropdowns()
		-- Other map addons have finished setting up by now.
		Compat.PositionDropdowns()
		Compat.HookMapster()
		self:UnregisterEvent("PLAYER_ENTERING_WORLD")
	end
end)
