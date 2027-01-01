-- MMM_Compat.lua (WotLK 3.3.5a)
-- Everything that depends on another addon lives here, so the core and UI
-- files stay free of addon checks. All of these addons are optional.
--   Atlas, AtlasLoot, AtlasQuest   - marker clicks open the instance page / loot
--   WDM							- extra entrance maps, right-click opens them
--   DragonUI                     - skins the menus, follows its map layout
--   ElvUI							- skins the menus, changes their position
--   Mapster, Cartographer, Magnify - resize or re-parent the world map
--   Questie, pfQuest				- add their own button to the map corner

local L = MMM.L
local Compat = {}
MMM.Compat = Compat

local SOUND_CLICK = "Sound\\Interface\\uCharacterSheetOpen.wav"
local math_random = math.random
local math_max	  = math.max

-- Plays a sound file unless the player has sound effects turned off.
-- Shared by all files.
function MMM.PlaySoundFile(file)
	if GetCVar("Sound_EnableSFX") ~= "0" and GetCVar("Sound_MasterVolume") ~= "0" then
		PlaySoundFile(file)
	end
end

-- The UI file hands over a function returning its frames (see Compat.BindUI),
-- so they can be skinned and positioned here without being created here.
local GetUI = function() return {} end

function Compat.BindUI(getter)
	GetUI = getter
end

-- ============================================================
-- WDM (WoW Dungeon Maps)
-- ============================================================

-- Map id for SetMapByID(): WDM_MAPS[continent][atlasID].
-- atlasID is the 7th field of a marker row in MarkerData.lua.
local WDM_MAPS = {
	[1] = {
		[1] = 717, [2] = 766, [3] = 688, [6] = 775, [7] = 734,
		[8] = 733, [9] = 521, [10] = 699, [12] = 699, [13] = 699,
		[14] = 750, [16] = 718, [17] = 680, [18] = 760, [19] = 761,
		[20] = 749, [22] = 686,
	},
	[2] = {
		[2] = 704, [3] = 721, [4] = 721, [5] = 755, [6] = 696,
		[7] = 756, [9] = 691, [12] = 799, [14] = 798, [16] = 762,
		[17] = 762, [18] = 762, [19] = 762, [20] = 763, [21] = 764,
		[22] = 690, [23] = 765, [24] = 687, [26] = 789, [27] = 692,
		[29] = 781, [30] = 697,
	},
	[3] = {
		[2] = 722, [3] = 732, [4] = 723, [5] = 724, [6] = 796,
		[10] = 780, [11] = 728, [12] = 727, [13] = 726, [14] = 776,
		[16] = 797, [17] = 779, [18] = 725, [19] = 710, [20] = 731,
		[21] = 729, [22] = 782, [23] = 730,
	},
	[4] = {
		[1] = 522, [2] = 533, [3] = 531, [4] = 609, [5] = 542,
		[6] = 543, [7] = 534, [8] = 603, [9] = 602, [10] = 601,
		[11] = 530, [12] = 604, [15] = 535, [16] = 527, [17] = 520,
		[18] = 528, [19] = 529, [24] = 525, [25] = 526, [26] = 523,
		[27] = 524, [28] = 532, [29] = 536,
	},
}

-- Floor to open when an instance shares its map with others (wings) or does
-- not start on floor 1: WDM_WING_FLOORS[continent][atlasID].
local WDM_WING_FLOORS = {
	[1] = {[2] = 2, [10] = 5, [12] = 1, [13] = 2},
	[2] = {[3] = 1, [4] = 4, [14] = 2, [16] = 4, [17] = 3, [18] = 1, [19] = 2, [24] = 2},
	[3] = {[6] = 2},
	[4] = {[2] = 3, [15] = 5, [27] = 2},
}

-- Eastern Kingdoms side entrances that open on their own floor:
-- [atlasID] = {marker comment, floor}.
local WDM_SIDE_ENTRANCES = {
	[12] = {"Side Entrance", 6},
	[9] = {"Workshop Entrance", 3},
	[23] = {"Back Gate", 2},
}

-- Continent a clicked marker belongs to. Normally that is the continent of
-- the map on screen; if the map reports none (-1), the marker's row is
-- looked up by map file, Atlas id and type instead.
local function GetWDMMarkerContinent(marker)
	local continent = GetCurrentMapContinent()
	local mapFile = GetMapInfo and GetMapInfo()
	if mapFile then
		for _, data in ipairs({MMM_WdmPoints or {}, MMM_DefaultPoints or {}}) do
			for sourceContinent, points in pairs(data) do
				for i = 1, #points do
					local p = points[i]
					if p[1] == mapFile then
						if p[7] == marker.atlasID and p[5] == marker.markerKind then
							return sourceContinent
						end
						-- The marker may be an entry of a menu row.
						if type(p[8]) == "table" then
							for j = 1, #p[8] do
								local entry = p[8][j]
								if type(entry) == "table" and entry[4] == marker.atlasID
									and (entry[2] or p[5]) == marker.markerKind then
									return sourceContinent
								end
							end
						end
					end
				end
			end
		end
	end
	return continent
end

-- Right-click on a dungeon or raid marker: open WDM's map of the instance.
local function OpenWDMMap(marker)
	local continent = GetWDMMarkerContinent(marker)
	local maps = WDM_MAPS[continent]
	local mapID = maps and maps[marker.atlasID]
	if not mapID or not SetMapByID then return end
	local floors = WDM_WING_FLOORS[continent]
	local floor = floors and floors[marker.atlasID] or 1
	local entrance = continent == 2 and WDM_SIDE_ENTRANCES[marker.atlasID]
	if entrance and marker.markerName
		and marker.markerName:find("(" .. L[entrance[1]] .. ")", 1, true) then
		floor = entrance[2]
	end
	-- Instance maps are not in the zone lists, so they can only be opened by
	-- id. Do not check the result with GetCurrentMapAreaID(): in 3.3.5a it
	-- uses a different numbering than SetMapByID().
	SetMapByID(mapID)
	if SetDungeonMapLevel then
		SetDungeonMapLevel(floor)
	end
end

-- Marker tables to load, in order. WDM adds its entrance maps.
function Compat.GetPointSources()
	if IsAddOnLoaded("WDM") then
		return {MMM_WdmPoints, MMM_DefaultPoints}
	end
	return {MMM_DefaultPoints}
end

-- ============================================================
-- Cartographer and Magnify
-- ============================================================
-- Cartographer scales and moves the map frame itself, so MMM's menus and
-- label are parented to UIParent instead and shown/hidden by hand.

-- Parent for the dropdowns, the Find Marker panel and the marker menu.
function Compat.GetUIParent(defaultParent)
	return (IsAddOnLoaded("Cartographer") and UIParent) or defaultParent
end

-- Parent for the marker label. Magnify zooms WorldMapDetailFrame, which
-- would zoom the label with it.
function Compat.GetLabelParent()
	if IsAddOnLoaded("Cartographer") then return UIParent end
	if IsAddOnLoaded("Magnify-WotLK") then return WorldMapFrame end
	return WorldMapDetailFrame
end

-- The label copies the zone label's colour; Cartographer's is always white.
function Compat.SetLabelColor(label, areaLabel)
	if IsAddOnLoaded("Cartographer") then
		label:SetTextColor(1, 1, 1)
	else
		local r, g, b = areaLabel:GetTextColor()
		label:SetTextColor(r, g, b)
	end
end

-- Cartographer: hide the zone text behind the marker label while it shows.
function Compat.ShowMarkerInfo(label)
	if not IsAddOnLoaded("Cartographer") then return end
	if WorldMapFrameAreaFrame then WorldMapFrameAreaFrame:Hide() end
	label.name:SetTextColor(1, 1, 1)
end

function Compat.HideMarkerInfo()
	if IsAddOnLoaded("Cartographer") and WorldMapFrameAreaFrame then
		WorldMapFrameAreaFrame:Show()
	end
end

-- Layer of the Find Marker panel.
function Compat.GetPanelStrata()
	return IsAddOnLoaded("Cartographer") and WorldMapFrame:GetFrameStrata() or "DIALOG"
end

-- Final say on whether the dropdowns may show right now.
function Compat.GetDropdownVisibility(visible)
	-- WDM's instance maps have no markers to filter or find.
	if IsAddOnLoaded("WDM") and GetCurrentMapContinent() == -1 then return false end
	-- Parented to UIParent here, so they must follow the map by hand.
	if IsAddOnLoaded("Cartographer") and not WorldMapFrame:IsVisible() then return false end
	return visible
end

-- Keeps the dropdowns in step with the map where they do not follow it on
-- their own (see the two cases above).
function Compat.HookDropdownVisibility(applyVisibility, hideDropdowns)
	if IsAddOnLoaded("WDM") then
		hooksecurefunc("WorldMapFrame_Update", applyVisibility)
		WorldMapFrame:HookScript("OnShow", applyVisibility)
	end
	if not IsAddOnLoaded("Cartographer") then return end
	WorldMapFrame:HookScript("OnShow", applyVisibility)
	WorldMapFrame:HookScript("OnHide", hideDropdowns)
	if not WorldMapFrame:IsVisible() then hideDropdowns() end
end

-- ============================================================
-- Atlas and AtlasLoot
-- ============================================================

-- World boss -> AtlasLoot loot table. Keys are the names in MarkerData.lua.
local WORLD_BOSS_MAP = {
	["Azuregos"]		 = "WorldBossesClassic",
	["Doom Lord Kazzak"] = "WorldBossesBC",
	["Doomwalker"]		 = "WorldBossesBC",
}

-- World boss -> Atlas map (Atlas_OutdoorRaids).
local ATLAS_OUTDOOR_MAP = {
	["Azuregos"]		 = "Azuregos",
	["Doom Lord Kazzak"] = "DoomLordKazzak",
	["Doomwalker"]		 = "Doomwalker",
}

-- English key of a world boss from the name on its marker, which may be in
-- MMM's translation or Atlas's. Returns nil for any other name.
local function WorldBossKey(name)
	for key in pairs(WORLD_BOSS_MAP) do
		if name == key or name == L[key] or (AtlasORLocale and name == AtlasORLocale[key]) then return key end
	end
end

-- The four Emerald Dragons share one Atlas page; a click on an Emerald
-- Dragon marker shows one of them at random. {AtlasLoot table, boss name}
local NIGHTMARE_DRAGONS = {
	{"DLethon",  "Lethon"},
	{"DEmeriss", "Emeriss"},
	{"DTaerar",  "Taerar"},
	{"DYsondre", "Ysondre"},
}

-- Atlas map for a dungeon or raid marker: ATLAS_MARKER_MAPS[continent][atlasID].
-- The position in each list is the atlasID used in MarkerData.lua, so new
-- maps must be added at the end.
local ATLAS_MARKER_MAPS = {
	[1] = {
		"TheRuinsofAhnQiraj", "TheTempleofAhnQiraj", "BlackfathomDeeps",
		"BlackfathomDeepsEnt", "CoTEnt", "CoTHyjal",
		"CoTOldHillsbrad", "CoTBlackMorass", "CoTOldStratholme",
		"DireMaulEast", "DireMaulEnt", "DireMaulNorth",
		"DireMaulWest", "Maraudon", "MaraudonEnt",
		"OnyxiasLair", "RagefireChasm", "RazorfenDowns",
		"RazorfenKraul", "WailingCaverns", "WailingCavernsEnt",
		"ZulFarrak",
	},
	[2] = {
		"BlackrockSpireEnt", "BlackrockDepths", "BlackrockSpireLower",
		"BlackrockSpireUpper", "BlackwingLair", "MoltenCore",
		"TheDeadmines", "TheDeadminesEnt", "Gnomeregan",
		"GnomereganEnt", "KarazhanEnt", "KarazhanStart",
		"KarazhanEnd", "MagistersTerrace", "SMEnt",
		"SMCathedral", "SMArmory", "SMGraveyard",
		"SMLibrary", "Scholomance", "ShadowfangKeep",
		"TheStockade", "Stratholme", "TheSunkenTemple",
		"TheSunkenTempleEnt", "SunwellPlateau", "Uldaman",
		"UldamanEnt", "ZulAman", "ZulGurub",
	},
	[3] = {
		"AuchindounEnt", "AuchAuchenaiCrypts", "AuchManaTombs",
		"AuchSethekkHalls", "AuchShadowLabyrinth", "BlackTempleStart",
		"BlackTempleBasement", "BlackTempleTop", "CoilfangReservoirEnt",
		"CFRSerpentshrineCavern", "CFRTheSlavePens", "CFRTheSteamvault",
		"CFRTheUnderbog", "GruulsLair", "HCEnt",
		"HCHellfireRamparts", "HCMagtheridonsLair", "HCBloodFurnace",
		"HCTheShatteredHalls", "TempestKeepArcatraz", "TempestKeepBotanica",
		"TempestKeepTheEye", "TempestKeepMechanar",
	},
	[4] = {
		"AhnKahet", "AzjolNerub", "ObsidianSanctum",
		"RubySanctum", "TrialOfTheChampion", "TrialOfTheCrusader",
		"DrakTharonKeep", "FHHallsOfReflection", "FHPitOfSaron",
		"FHTheForgeOfSouls", "Gundrak", "IcecrownCitadelA",
		"IcecrownCitadelB", "IcecrownCitadelC", "Naxxramas",
		"TheEyeOfEternity", "TheNexus", "TheOculus",
		"UlduarA", "UlduarB", "UlduarC",
		"UlduarD", "UlduarE", "UlduarHallsofLightning",
		"UlduarHallsofStone", "UtgardeKeep", "UtgardePinnacle",
		"VaultOfArchavon", "VioletHold",
	},
}

-- Atlas map MMM opened last. While set, the Atlas toggle (minimap button,
-- keybind) reopens that map instead of letting Atlas pick one for the zone
-- the player stands in. Cleared when the player picks a map in Atlas.
local mmmZoneID = nil

-- Selects a map in Atlas's two dropdowns without showing it.
-- Returns false if Atlas is missing or does not know the map.
local function ParkAtlasOnZone(zoneID)
	if not zoneID or not AtlasOptions or not ATLAS_DROPDOWNS then return false end
	for t, zones in pairs(ATLAS_DROPDOWNS) do
		for z, id in pairs(zones) do
			if id == zoneID then
				AtlasOptions.AtlasType = t
				AtlasOptions.AtlasZone = z
				return true
			end
		end
	end
	return false
end

-- Atlas is raised above the world map while MMM shows it. These remember
-- the layers to give back when Atlas closes.
local atlasLayer = nil			  -- {strata, level} of AtlasFrame
local atlasLayerHooked = false
local atlasDropdownLayers = {}	  -- [dropdown list frame] = {strata, level}

local function RestoreAtlasDropdownLayers()
	for frame, layer in pairs(atlasDropdownLayers) do
		frame:SetFrameStrata(layer.strata)
		frame:SetFrameLevel(layer.level)
		atlasDropdownLayers[frame] = nil
	end
end

-- True if the open dropdown list belongs to the Atlas window.
local function IsAtlasDropdownOpen()
	local menu = UIDROPDOWNMENU_OPEN_MENU
	if type(menu) == "string" then menu = _G[menu] end
	while menu do
		if menu == AtlasFrame then return true end
		menu = menu:GetParent()
	end
	return false
end

-- Lifts the dropdown lists above the raised Atlas window. The lists are
-- shared by every dropdown in the game, so they are put back afterwards.
local function UpdateAtlasDropdownLayers()
	if not atlasLayer or not AtlasFrame:IsVisible() or not IsAtlasDropdownOpen() then
		RestoreAtlasDropdownLayers()
		return
	end
	for i = 1, (UIDROPDOWNMENU_MAXLEVELS or 2) do
		local frame = _G["DropDownList" .. i]
		if frame then
			if not atlasDropdownLayers[frame] then
				atlasDropdownLayers[frame] = {strata = frame:GetFrameStrata(), level = frame:GetFrameLevel()}
			end
			frame:SetFrameStrata("TOOLTIP")
			frame:SetFrameLevel(math_max(atlasDropdownLayers[frame].level, AtlasFrame:GetFrameLevel() + i * 10))
		end
	end
end

-- Remembers Atlas's own layer and, once, hooks its closing to restore it.
local function PrepareAtlasLayer()
	if not atlasLayerHooked then
		AtlasFrame:HookScript("OnHide", function()
			RestoreAtlasDropdownLayers()
			if atlasLayer then
				AtlasFrame:SetFrameStrata(atlasLayer.strata)
				AtlasFrame:SetFrameLevel(atlasLayer.level)
				atlasLayer = nil
			end
		end)
		hooksecurefunc("ToggleDropDownMenu", UpdateAtlasDropdownLayers)
		atlasLayerHooked = true
	end
	if not atlasLayer then
		atlasLayer = {strata = AtlasFrame:GetFrameStrata(), level = AtlasFrame:GetFrameLevel()}
	end
end

-- Opens Atlas on the given map, above the world map.
local function ShowAtlasZone(zoneID)
	if not ParkAtlasOnZone(zoneID) then return false end
	-- Auto-select would switch to the map of the player's current zone.
	local savedAutoSelect = AtlasOptions.AtlasAutoSelect
	AtlasOptions.AtlasAutoSelect = false
	Atlas_Refresh()
	PrepareAtlasLayer()
	AtlasFrame:Show()
	AtlasFrameDropDownType_OnShow()
	AtlasFrameDropDown_OnShow()
	AtlasFrame:SetFrameStrata("TOOLTIP")
	local level = AtlasFrame:GetFrameLevel()
	for _, name in ipairs({"WorldMapFrame", "WorldMapDetailFrame", "WorldMapButton", "WorldMapFrameAreaFrame", "MMMMarkerLabelFrame"}) do
		local frame = _G[name]
		if frame then level = math_max(level, frame:GetFrameLevel() + 1) end
	end
	AtlasFrame:SetFrameLevel(level)
	UpdateAtlasDropdownLayers()
	AtlasOptions.AtlasAutoSelect = savedAutoSelect
	mmmZoneID = zoneID
	return true
end

-- Wraps three Atlas functions (see mmmZoneID). Atlas calls them by their
-- global names, so replacing the globals is enough.
local atlasToggleHooked = false
local function HookAtlasToggle()
	if atlasToggleHooked or not Atlas_Toggle then return end
	atlasToggleHooked = true

	local original_Atlas_Toggle = Atlas_Toggle
	Atlas_Toggle = function(...)
		local willShow = not AtlasFrame:IsVisible()
		if willShow and ParkAtlasOnZone(mmmZoneID) then
			local savedAutoSelect = AtlasOptions.AtlasAutoSelect
			AtlasOptions.AtlasAutoSelect = false
			original_Atlas_Toggle(...)
			AtlasOptions.AtlasAutoSelect = savedAutoSelect
		else
			original_Atlas_Toggle(...)
		end
	end

	local original_Type_OnClick = AtlasFrameDropDownType_OnClick
	AtlasFrameDropDownType_OnClick = function(...)
		mmmZoneID = nil
		return original_Type_OnClick(...)
	end

	local original_Zone_OnClick = AtlasFrameDropDown_OnClick
	AtlasFrameDropDown_OnClick = function(...)
		mmmZoneID = nil
		return original_Zone_OnClick(...)
	end
end

-- ============================================================
-- Marker clicks
-- ============================================================

-- AtlasLoot draws into the Atlas window, which needs a moment to finish
-- opening first. One hidden frame serves as the timer for every click.
local lootTimer = CreateFrame("Frame")
lootTimer:Hide()
lootTimer:SetScript("OnUpdate", function(self, elapsed)
	self.elapsed = self.elapsed + elapsed
	if self.elapsed < 0.1 then return end
	self:Hide()
	pcall(AtlasLoot_ShowBossLoot, self.dataID, self.bossName, AtlasFrame)
end)

-- World boss marker: open its Atlas page, then its AtlasLoot table.
-- marker needs markerName and isEmeraldDragon.
function Compat.OnWorldBossClick(marker)
	if not AtlasLoot_ShowBossLoot or not AtlasFrame or not Atlas_Refresh then
		return
	end
	local bossName = marker.markerName
	local bossKey  = WorldBossKey(bossName)
	local dataID   = WORLD_BOSS_MAP[bossKey]
	local zoneID   = ATLAS_OUTDOOR_MAP[bossKey]
	local displayName = (AtlasORLocale and AtlasORLocale[bossKey]) or bossName

	if marker.isEmeraldDragon then
		local dragon = NIGHTMARE_DRAGONS[math_random(1, #NIGHTMARE_DRAGONS)]
		dataID, zoneID = dragon[1], "FourDragons"
		displayName = (AtlasORLocale and AtlasORLocale[dragon[2]]) or dragon[2]
	end

	if dataID and ShowAtlasZone(zoneID) then
		MMM.PlaySoundFile(SOUND_CLICK)
		lootTimer.dataID, lootTimer.bossName, lootTimer.elapsed = dataID, displayName, 0
		lootTimer:Show()
	end
end

-- Dungeon or raid marker: left-click opens its Atlas page (and AtlasQuest);
-- with WDM, right-click opens the instance map instead.
-- marker needs atlasID, markerKind and markerName.
function Compat.OnAtlasClick(marker, button)
	if button == "RightButton" and IsAddOnLoaded("WDM")
		and (marker.markerKind == "dungeon" or marker.markerKind == "raid") then
		OpenWDMMap(marker)
		return
	end
	if not marker.atlasID or not AtlasFrame or not AtlasOptions then return end
	MMM.PlaySoundFile(SOUND_CLICK)
	local maps = ATLAS_MARKER_MAPS[GetCurrentMapContinent()]
	if not ShowAtlasZone(maps and maps[marker.atlasID]) then
		return
	end
	if AtlasQuestFrame then AtlasQuestFrame:Show() end
end

-- A level 60 world boss that is not Azuregos is an Emerald Dragon spawn.
-- Returns true or nil.
function Compat.IsEmeraldDragon(kind, info, name)
	return (kind == "worldboss" and info == "60" and not WorldBossKey(name)) or nil
end

-- ============================================================
-- Atlas priming
-- ============================================================
-- Shortly after login Atlas is refreshed once in the background, so it is
-- fully set up before the first marker click. Atlas's functions are wrapped
-- at the same time (HookAtlasToggle). Done once per session, so the page
-- the player last looked at in Atlas is not replaced on every loading screen.

local atlasPrimed = false
local primerFrame = CreateFrame("Frame")
primerFrame:Hide()
primerFrame:SetScript("OnUpdate", function(self, elapsed)
	self.elapsed = self.elapsed + elapsed
	if self.elapsed < 0.5 then return end
	self:Hide()
	if not atlasPrimed and Atlas_Refresh and ParkAtlasOnZone("Naxxramas") then
		Atlas_Refresh()
		atlasPrimed = true
	end
	HookAtlasToggle()
end)

-- Called on every loading screen; does nothing once both steps succeeded.
function Compat.ScheduleAtlasPriming()
	if atlasPrimed and atlasToggleHooked then return end
	primerFrame.elapsed = 0
	primerFrame:Show()
end

-- ============================================================
-- DragonUI
-- ============================================================

local function GetDragonUI()
	return IsAddOnLoaded("DragonUI") and DragonUI or nil
end

local function DragonUI_Map()
	local addon = GetDragonUI()
	local map = addon and addon.WorldMap
	return map and map.IsApplied and map.IsApplied() and map.IsWindowed()
		and map.spacer and map or nil
end

local DRAGON_MENU_BACKDROP = {
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 16,
	insets = {left = 5, right = 5, top = 5, bottom = 5},
}

local function DragonUI_SkinMenu(frame)
	frame:SetBackdrop(DRAGON_MENU_BACKDROP)
	frame:SetBackdropColor(TOOLTIP_DEFAULT_BACKGROUND_COLOR.r,
		TOOLTIP_DEFAULT_BACKGROUND_COLOR.g, TOOLTIP_DEFAULT_BACKGROUND_COLOR.b)
	frame:SetBackdropBorderColor(TOOLTIP_DEFAULT_COLOR.r,
		TOOLTIP_DEFAULT_COLOR.g, TOOLTIP_DEFAULT_COLOR.b)
end

local function DragonUI_SkinDropdowns()
	local addon = GetDragonUI()
	local skin = addon and addon.ForeverUI and addon.ForeverUI.SkinDropdownButton
	if not skin then return end
	for _, name in ipairs({"MMMFilterDropdown", "MMMFindDropdown"}) do
		local frame, button, text = _G[name], _G[name .. "Button"], _G[name .. "Text"]
		if frame and button and not frame.mmmDragonSkinned then
			frame.mmmDragonSkinned = true
			skin({dropdown = frame, button = button, text = text}, {style = "wow1"})
			-- Blizzard’s arrow opens the dropdown through its parent.
			button:SetParent(frame)
		end
	end
end

local function DragonUI_SkinFindPanel()
	local addon, ui = GetDragonUI(), GetUI()
	local panel = ui.findPanel
	if not addon or not panel or panel.mmmDragonSkinned then return end
	panel.mmmDragonSkinned = true
	panel:HookScript("OnShow", function() Compat.PositionDropdowns() end)
	hooksecurefunc(panel, "SetWidth", function() Compat.PositionDropdowns() end)
	hooksecurefunc(panel, "SetHeight", function() Compat.PositionDropdowns() end)
	DragonUI_SkinMenu(panel)
	if addon.SkinRedButton then
		for _, buttons in ipairs({ui.findContButtons, ui.findTypeButtons}) do
			for i = 1, #buttons do addon.SkinRedButton(buttons[i]) end
		end
	end
end

local dragonUIHooked = false
local function DragonUI_Initialize()
	local addon = GetDragonUI()
	if not addon then return end
	DragonUI_SkinDropdowns()
	if not dragonUIHooked then
		dragonUIHooked = true
		WorldMapFrame:HookScript("OnShow", function() Compat.PositionDropdowns() end)
		hooksecurefunc(WorldMapFrame, "SetFrameStrata", function() Compat.PositionDropdowns() end)
		if addon.WorldMap and addon.WorldMap.Layout then
			hooksecurefunc(addon.WorldMap, "Layout", function() Compat.PositionDropdowns() end)
		end
		if addon.ApplyWorldMapSystem then
			hooksecurefunc(addon, "ApplyWorldMapSystem", function() Compat.PositionDropdowns() end)
		end
		-- Blizzard shares these lists with other addons; restore them when MMM closes.
		for i = 1, (UIDROPDOWNMENU_MAXLEVELS or 2) do
			local list = _G["DropDownList" .. i]
			if list then
				list:HookScript("OnShow", function(self)
					local owner = UIDROPDOWNMENU_OPEN_MENU
					if type(owner) == "string" then owner = _G[owner] end
					if owner ~= MMMFilterDropdown then return end
					local r, g, b, a = self:GetBackdropColor()
					local br, bg, bb, ba = self:GetBackdropBorderColor()
					self.mmmDragonOriginal = {backdrop = self:GetBackdrop(), color = {r, g, b, a},
						border = {br, bg, bb, ba}, strata = self:GetFrameStrata(), level = self:GetFrameLevel(),
						scale = self:GetScale()}
					DragonUI_SkinMenu(self)
					self:SetScale(MMMFilterDropdown:GetEffectiveScale() / self:GetParent():GetEffectiveScale())
					self:SetFrameStrata("TOOLTIP")
					self:SetFrameLevel(MMMFilterDropdown:GetFrameLevel() + 20)
				end)
				list:HookScript("OnHide", function(self)
					local original = self.mmmDragonOriginal
					if not original then return end
					self.mmmDragonOriginal = nil
					self:SetBackdrop(original.backdrop)
					self:SetBackdropColor(unpack(original.color))
					self:SetBackdropBorderColor(unpack(original.border))
					self:SetFrameStrata(original.strata)
					self:SetFrameLevel(original.level)
					self:SetScale(original.scale)
				end)
			end
		end
	end
	Compat.PositionDropdowns()
end

local dragonUIEvents = CreateFrame("Frame")
dragonUIEvents:RegisterEvent("ADDON_LOADED")
dragonUIEvents:RegisterEvent("PLAYER_LOGIN")
dragonUIEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
dragonUIEvents:SetScript("OnEvent", function(_, event, name)
	if event ~= "ADDON_LOADED" or name == "DragonUI" then
		DragonUI_Initialize()
	end
end)

-- ============================================================
-- ElvUI
-- ============================================================

local elvuiE   -- ElvUI engine
local elvuiS   -- ElvUI "Skins" module; nil until ElvUI has initialized
local elvuiSkinDropdownsDone = false
local elvuiSkinPanelDone	 = false

local function ElvUI_SkinDropdowns()
	if elvuiSkinDropdownsDone or not elvuiS then return end
	if MMMFilterDropdown then elvuiS:HandleDropDownBox(MMMFilterDropdown, 134) end
	if MMMFindDropdown   then elvuiS:HandleDropDownBox(MMMFindDropdown,   134) end
	elvuiSkinDropdownsDone = true
end

-- Skins the Find Marker panel. Called when the panel is first created.
function Compat.SkinFindPanel()
	if GetDragonUI() then DragonUI_SkinFindPanel(); return end
	local ui = GetUI()
	local findPanel = ui.findPanel
	if elvuiSkinPanelDone or not elvuiS or not findPanel then return end

	findPanel:SetTemplate("Default")
	for i = 1, #ui.findContButtons do elvuiS:HandleButton(ui.findContButtons[i]) end
	for i = 1, #ui.findTypeButtons do elvuiS:HandleButton(ui.findTypeButtons[i]) end
	if MMMFindScrollScrollBar then elvuiS:HandleScrollBar(MMMFindScrollScrollBar) end

	for i = 1, #ui.findRowButtons do
		local row = ui.findRowButtons[i]
		if row.hlTex then
			row.hlTex:SetTexture(elvuiE.Media.Textures.Highlight)
			row.hlTex:SetVertexColor(1, 1, 1, 0.3)
			row.hlTex:SetBlendMode("BLEND")
		end
	end
	elvuiSkinPanelDone = true
end

-- ============================================================
-- Dropdown position
-- ============================================================

-- Places the two dropdowns in the map's top-right corner, below whatever
-- other addons put there, and matches their size to the map's.
-- Runs at login and whenever the map changes size.
function Compat.PositionDropdowns()
	if not MMMFilterDropdown then return end
	local findPanel = GetUI().findPanel
	local dragonMap = DragonUI_Map()
	if dragonMap then
		-- Use the unzoomed map chrome, not Blizzard's scaled positioning guide.
		local level = dragonMap.spacer:GetFrameLevel() + 10
		for _, frame in ipairs({MMMFilterDropdown, MMMFindDropdown}) do
			frame:SetScale(WorldMapFrame:GetEffectiveScale() / frame:GetParent():GetEffectiveScale())
			frame:SetFrameStrata("HIGH")
			frame:SetFrameLevel(level)
			if frame._fuSkin then frame._fuSkin.frame:SetFrameLevel(level + 1) end
			local button = _G[frame:GetName() .. "Button"]
			if button then button:SetFrameLevel(level + 3) end
		end
		if findPanel then
			local width, height = dragonMap.canvasW, dragonMap.canvasH
			local fit = 1
			if width and height and width > 0 and height > 0 then
				local availableHeight = height - 44 - MMMFilterDropdown:GetHeight()
					- 2 - MMMFindDropdown:GetHeight() - 8
				fit = math.min(1, width / (dragonMap.DETAIL_W or 1002),
					math_max(1, width - 16) / math_max(1, findPanel:GetWidth()),
					math_max(1, availableHeight) / math_max(1, findPanel:GetHeight()))
			end
			findPanel:SetScale(fit * WorldMapFrame:GetEffectiveScale() / findPanel:GetParent():GetEffectiveScale())
			findPanel:SetFrameStrata("TOOLTIP")
			findPanel:SetFrameLevel(level + 20)
		end
		MMMFilterDropdown:ClearAllPoints()
		MMMFilterDropdown:SetPoint("TOPRIGHT", dragonMap.spacer, "BOTTOMRIGHT", 12, -44)
		MMMFindDropdown:ClearAllPoints()
		MMMFindDropdown:SetPoint("TOPRIGHT", MMMFilterDropdown, "BOTTOMRIGHT", 0, -2)
		return
	end

	-- These addons add a row of their own in the corner; sit below it.
	local questRow = IsAddOnLoaded("Questie-335") or IsAddOnLoaded("pfQuest-Reforged") or IsAddOnLoaded("WDM")
	-- pfQuest's dropdown can be anchored to directly.
	local pfDropdown = (IsAddOnLoaded("pfQuest") or IsAddOnLoaded("pfQuest-wotlk")) and pfQuestMapDropdown or nil
	local windowed = WORLDMAP_SETTINGS and WORLDMAP_SETTINGS.size == WORLDMAP_WINDOWED_SIZE
	local hasElvUI = elvuiS ~= nil
	local smallerMap = hasElvUI and elvuiE.global and elvuiE.global.general
		and elvuiE.global.general.smallerWorldMap

	-- The windowed map draws its content at a reduced scale; follow it.
	local scale = windowed and WORLDMAP_SETTINGS.size or 1
	MMMFilterDropdown:SetScale(scale)
	MMMFindDropdown:SetScale(scale)
	if findPanel then findPanel:SetScale(scale) end

	local anchor, anchorPoint, x, y
	if pfDropdown and (windowed or not hasElvUI) then
		anchor, anchorPoint, x, y = pfDropdown, "BOTTOMRIGHT", 0, -2
	elseif windowed then
		if hasElvUI then
			anchor, anchorPoint, x, y = WorldMapFrameCloseButton, "BOTTOMLEFT", 38, questRow and -64 or -5
		else
			anchor, anchorPoint, x, y = WorldMapPositioningGuide, "TOPRIGHT", -36, questRow and -135 or -75
		end
	elseif smallerMap then
		anchor, anchorPoint, x = WorldMapFrameCloseButton, "BOTTOMLEFT", 18
		if pfDropdown then y = -50 - (pfDropdown:GetHeight() or 28)
		else y = questRow and -79 or -50 end
	else
		-- Full-size map. WorldMapPositioningGuide is the 1024x768 map area
		-- itself; WorldMapFrame fills the screen, so offsets from its edge
		-- would only be right on one screen shape.
		anchor, anchorPoint, x = WorldMapPositioningGuide, "TOPRIGHT", hasElvUI and -18 or 2
		if pfDropdown then y = -79 - (pfDropdown:GetHeight() or 28)
		else y = questRow and -111 or -79 end
	end
	MMMFilterDropdown:ClearAllPoints()
	MMMFilterDropdown:SetPoint("TOPRIGHT", anchor, anchorPoint, x, y)
	MMMFindDropdown:ClearAllPoints()
	MMMFindDropdown:SetPoint("TOPRIGHT", MMMFilterDropdown, "BOTTOMRIGHT", 0, 0)
end

-- Runs once ElvUI has finished initializing.
local function ElvUI_OnReady()
	elvuiE = ElvUI and ElvUI[1]
	if not elvuiE then return end
	elvuiS = elvuiE:GetModule("Skins")
	if not elvuiS then return end
	ElvUI_SkinDropdowns()
	Compat.PositionDropdowns()
	-- The Find Marker panel is skinned when it is created (SkinFindPanel).
end

-- Called once the dropdowns exist. ElvUI may or may not be ready by then.
function Compat.InitializeUI()
	DragonUI_Initialize()
	local E = ElvUI and ElvUI[1]
	if not E then return end
	if E.initialized then
		ElvUI_OnReady()
	else
		hooksecurefunc(E, "Initialize", ElvUI_OnReady)
	end
end

-- ============================================================
-- Map size changes
-- ============================================================

-- Mapster replaces the map's size buttons with its own handler, which never
-- reaches the Blizzard functions hooked below. Mapster has no global, so
-- it is fetched through AceAddon the way its own modules do it.
function Compat.HookMapster()
	if not IsAddOnLoaded("Mapster") or not LibStub then return end
	local AceAddon = LibStub("AceAddon-3.0", true)
	local mapster  = AceAddon and AceAddon:GetAddon("Mapster", true)
	if not mapster then return end
	-- ToggleMapSize is the button; SizeUp/SizeDown also run on profile changes.
	for _, method in ipairs({"ToggleMapSize", "SizeUp", "SizeDown"}) do
		if mapster[method] then hooksecurefunc(mapster, method, Compat.PositionDropdowns) end
	end
end

-- The default map's size toggle. Hooked rather than replaced, so the
-- Blizzard functions stay untainted.
if WorldMap_ToggleSizeUp then hooksecurefunc("WorldMap_ToggleSizeUp", function() Compat.PositionDropdowns() end) end
if WorldMap_ToggleSizeDown then hooksecurefunc("WorldMap_ToggleSizeDown", function() Compat.PositionDropdowns() end) end
