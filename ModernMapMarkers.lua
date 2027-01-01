-- ModernMapMarkers.lua (WotLK 3.3.5a)
-- Core: turns the rows in MarkerData.lua into map markers.
--   1. Resolve		- look up map files, instance names and place names once.
--   2. Draw		- show the markers for the map currently open.
--   3. Interact	- hover labels, clicks, transport navigation, highlights.
-- Menus, labels and options live in ModernMapMarkers_UI.lua.
-- Everything that touches another addon lives in MMM_Compat.lua.

local L = MMM.L
local Compat = MMM.Compat

-- ============================================================
-- Constants
-- ============================================================

local HOVER_SIZE_MULTIPLIER   = 1.15  -- marker growth while hovered
local HOVER_ALPHA			  = 0.5   -- glow strength while hovered
local FIND_SIZE_MULTIPLIER	  = 1.4   -- peak growth of the "found" pulse
local FIND_HIGHLIGHT_ALPHA	  = 0.9   -- peak glow of the "found" pulse
local FIND_HIGHLIGHT_DURATION = 3.5   -- length of the pulse, in seconds
local FIND_PULSE_COUNT		  = 4	  -- number of pulses in that time
local MARKER_SIZE_MIN		  = 24
local MARKER_SIZE_MAX		  = 48
local MARKER_SIZE_DEFAULT	  = 32
local SMALL_MARKER_RATIO	  = 0.75  -- transport markers are drawn smaller
local MAX_POOL_SIZE			  = 50	  -- spare marker frames kept for reuse
local CONTINENT_MULTIPLIER	  = 100   -- map key = continent * 100 + zone
local NO_MAP				  = 0	  -- "nothing drawn yet"; forces a redraw

local TEXTURES = {
	dungeon   = "Interface\\Addons\\ModernMapMarkers\\Textures\\dungeon.tga",
	raid	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\raid.tga",
	worldboss = "Interface\\Addons\\ModernMapMarkers\\Textures\\worldboss.tga",
	zepp	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\zepp.tga",
	boat	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\boat.tga",
	tram	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\tram.tga",
	portal	  = "Interface\\Addons\\ModernMapMarkers\\Textures\\portal.tga",
}

-- Clickable area of each icon as a fraction of its size {width, height}.
-- The icons have empty margins; this keeps those margins from catching the mouse.
local PIN_BOUNDS = {
	dungeon   = {44 / 64, 44 / 64},
	raid	  = {44 / 64, 44 / 64},
	worldboss = {40 / 64, 40 / 64},
	boat	  = {44 / 64, 1},
	zepp	  = {40 / 64, 60 / 64},
	tram	  = {40 / 64, 48 / 64},
	portal	  = {1, 1},
}

-- Marker name wording per transport type: {one destination, several}.
-- Doubles as the list of transport types.
local TRANSPORT_NAMES = {
	boat   = {L["Boat to %s"], L["Boats to %s & %s"]},
	zepp   = {L["Zeppelin to %s"], L["Zeppelins to %s & %s"]},
	tram   = {L["Tram to %s"], L["Tram to %s & %s"]},
	portal = {L["Portal to %s"], L["Portals to %s & %s"]},
}

-- Saved setting that switches each marker type on or off.
local FILTER_KEYS = {
	dungeon = "showDungeons", raid = "showRaids", worldboss = "showWorldBosses",
	boat = "showBoats", zepp = "showZeppelins", tram = "showTrams", portal = "showPortals",
}

-- Fields of a resolved marker row (see BuildResolvedPoints).
local ZONE, X, Y, NAME, KIND, INFO, ATLAS, DEST, MENU, ROUTE = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10

-- ============================================================
-- Cached globals
-- ============================================================

local pairs	   = pairs
local type	   = type
local tconcat  = table.concat
local math_sin = math.sin
local math_max = math.max
local strfind  = string.find
local strsub   = string.sub
local sformat  = string.format

-- ============================================================
-- State
-- ============================================================

local resolvedPoints				  -- [continent] = list of resolved rows
local pointsByMap		 = {}		  -- [map key] = rows shown on that map
local flatDataCache					  -- Find Marker list, built on demand
local buildingPointIndex = false	  -- true while the map files are scanned
local retryNames		 = false	  -- some names were not available yet
local mapZones, mapIndices			  -- zone names / map file -> zone index
local instanceNameCache, achievementNameCache = {}, {}

local markerPool		 = {}		  -- hidden marker frames ready for reuse
local markerPoolCount	 = 0
local activeMarkers		 = {}		  -- markers on the map right now
local activeMarkersCount = 0
local lastContinent		 = NO_MAP	  -- map the active markers were drawn for
local lastZone			 = NO_MAP
local pendingTransport				  -- transport journey awaiting its highlight
local initialized		 = false	  -- saved settings are loaded
local updateEnabled		 = false	  -- WORLD_MAP_UPDATE is registered
local frame				 = CreateFrame("Frame")

-- ============================================================
-- Shared with the other files
-- ============================================================

MMM.MARKER_SIZE_MIN		= MARKER_SIZE_MIN
MMM.MARKER_SIZE_MAX		= MARKER_SIZE_MAX
MMM.MARKER_SIZE_DEFAULT = MARKER_SIZE_DEFAULT
MMM.TEXTURES			= TEXTURES

-- Makes the next UpdateMarkers() redraw even if the map did not change.
function MMM.ForceRedraw()
	lastContinent = NO_MAP
	lastZone	  = NO_MAP
end

-- Starts or stops listening for map changes ("All Markers" filter).
function MMM.SetUpdateEnabled(state)
	if state and not updateEnabled then
		frame:RegisterEvent("WORLD_MAP_UPDATE")
		updateEnabled = true
	elseif not state and updateEnabled then
		frame:UnregisterEvent("WORLD_MAP_UPDATE")
		updateEnabled = false
	end
end

-- True if the filters allow this marker type. info is the faction for
-- transports ("Alliance", "Horde" or "Neutral"); Neutral always passes.
function MMM.IsKindShown(kind, info)
	local db = ModernMapMarkersDB
	local key = FILTER_KEYS[kind]
	if not db or not key or not db[key] then return false end
	local faction = kind == "portal" and db.portalFaction
		or (TRANSPORT_NAMES[kind] and db.transportFaction)
	return not faction or faction == "all" or info == faction or info == "Neutral"
end

-- ============================================================
-- Marker names
-- ============================================================

-- "A, B & C" from a destination or a list of destinations.
local function DestinationNames(dest)
	if type(dest[1]) ~= "table" then return dest[3] end
	local count = #dest
	local names = {}
	for i = 1, count - 1 do names[i] = dest[i][3] end
	return tconcat(names, ", ") .. " & " .. dest[count][3]
end

-- Destination label, on a new line if the data row asked for one ("\n").
local function BrokenLabel(dest)
	return dest[5] and "|n" .. dest[3] or dest[3]
end

-- Automatic transport name, e.g. "Zeppelins to Orgrimmar & Undercity".
local function TransportName(kind, dest)
	local name
	if type(dest[1]) == "table" and #dest > 1 then
		local names = {}
		for i = 1, #dest - 1 do names[i] = BrokenLabel(dest[i]) end
		name = sformat(TRANSPORT_NAMES[kind][2], tconcat(names, ", "), BrokenLabel(dest[#dest]))
	else
		name = sformat(TRANSPORT_NAMES[kind][1], BrokenLabel(dest))
	end
	-- Drop the spaces left in front of a line break.
	return (string.gsub(name, " *|n", "|n"))
end

-- Tells a marker menu {{name, type, ...}, ...} apart from a transport's
-- destination list {{continent, mapFile, ...}, ...}: in a menu entry the
-- second field is a marker type (or nil), in a destination it is a map.
local function IsMarkerMenu(extra, kind)
	if type(extra) ~= "table" or type(extra[1]) ~= "table" then return false end
	if not TRANSPORT_NAMES[kind] then return true end
	local second = extra[1][2]
	return (type(second) ~= "number" and type(second) ~= "string") or TEXTURES[second] ~= nil
end

-- ============================================================
-- Resolving marker data
-- ============================================================

-- Finds the zone index of every map file by stepping through each zone once.
-- The client only reports the file name of the map it is showing, and zone
-- indexes change with the game language, so this cannot be hardcoded.
-- Returns false if the client has no map data yet.
local function ScanMapFiles()
	local zones, indices = {}, {}
	local continentNames = {GetMapContinents()}
	for continent = 1, 4 do
		zones[continent] = {GetMapZones(continent)}
		if #zones[continent] == 0 then return false end
		zones[continent][0] = continentNames[continent]
		indices[continent] = {}
	end
	local savedContinent, savedZone = GetCurrentMapContinent(), GetCurrentMapZone()
	local savedLevel = GetCurrentMapDungeonLevel()
	for continent = 1, 4 do
		for zone = 1, #zones[continent] do
			SetMapZoom(continent, zone)
			local mapFile = GetMapInfo()
			if mapFile then indices[continent][mapFile] = zone end
		end
	end
	-- Put the map back where it was.
	if savedContinent and savedContinent >= 0 then
		SetMapZoom(savedContinent, savedZone or 0)
	else
		SetMapToCurrentZone()
	end
	if savedLevel and savedLevel > 0 then SetDungeonMapLevel(savedLevel) end
	mapZones, mapIndices = zones, indices
	return true
end

-- Converts every row of MarkerData.lua into a resolved row:
--   {zone, x, y, name, type, info, atlasID, destination, menu, route}
-- Rows whose map or name cannot be found are skipped; names the client has
-- not loaded yet set retryNames so the next loading screen tries again.
-- Returns [continent] = rows, or nil if the map data is not ready.
local function BuildResolvedPoints()
	if not mapIndices and not ScanMapFiles() then return end

	-- Each lookup is attempted once per build, even if many rows share it.
	local triedInstances, triedPlaces, scannedAchievements = {}, {}, {}
	local missingNames = false

	-- Map file -> zone index. 0 is the continent map itself.
	local function Zone(continent, mapFile)
		if mapFile == 0 then return 0 end
		if type(mapFile) ~= "string" then return end
		local zone = mapIndices[continent] and mapIndices[continent][mapFile]
		return zone
	end

	-- {achievement id, criteria id, optional index} -> localized criteria text.
	-- The exploration achievements hold the name of nearly every place.
	local function PlaceName(value)
		local id, criteriaID = value[1], value[2]
		local cache = achievementNameCache[id]
		if not cache then cache = {}; achievementNameCache[id] = cache end
		local tried = triedPlaces[id]
		if not tried then tried = {}; triedPlaces[id] = tried end
		if not cache[criteriaID] and not tried[criteriaID] then
			tried[criteriaID] = true
			-- Fast path: the row gave the criteria's position in the achievement.
			-- (The extra "true" asks for hidden criteria as well.)
			local index = type(value[3]) == "number" and value[3] or value[4]
			if type(index) == "number" then
				local ok, name, _, _, _, _, _, _, _, _, key = pcall(GetAchievementCriteriaInfo, id, index, true)
				if ok and key == criteriaID and type(name) == "string" and name ~= "" then
					cache[criteriaID] = name
				end
			end
			-- Otherwise read the whole achievement once and keep every name.
			if not cache[criteriaID] and not scannedAchievements[id] then
				scannedAchievements[id] = true
				local i = 1
				while true do
					local ok, name, _, _, _, _, _, _, _, _, key = pcall(GetAchievementCriteriaInfo, id, i, true)
					if not ok or type(key) ~= "number" or key <= 0 then break end
					if type(name) == "string" and name ~= "" then cache[key] = name end
					i = i + 1
				end
			end
		end
		if not cache[criteriaID] then missingNames = true end
		return cache[criteriaID]
	end

	-- Comment -> text appended to a name: grey, in brackets, on its own line.
	-- Returns "" for no comment and nil if its text is not available yet.
	local function Comment(value)
		if value == nil or value == "" then return "" end
		local note = type(value) == "table" and PlaceName(value) or value
		if type(note) ~= "string" then return end
		note = L[note]
		if note == "" then return "" end
		if strsub(note, 1, 1) == "\n" then return note end
		return "\n|cFF808080(" .. note .. ")|r"
	end

	-- Dungeon/raid name from an LFG dungeon id, text, or {either, comment}.
	local function InstanceName(value)
		local id = type(value) == "table" and value[1] or value
		local name
		if type(id) == "table" then
			name = PlaceName(id)
			if not name then return end
		elseif type(id) == "string" then
			name = L[id]
		elseif type(id) == "number" then
			if not instanceNameCache[id] and not triedInstances[id] then
				triedInstances[id] = true
				local localized = GetLFGDungeonInfo(id)
				if type(localized) == "string" and localized ~= "" then instanceNameCache[id] = localized end
			end
			name = instanceNameCache[id]
		else
			return
		end
		if not name then missingNames = true; return end
		if type(value) ~= "table" then return name end
		local note = Comment(value[2])
		if not note then return end
		return name .. note
	end

	-- Name from text, a place lookup, or {either, comment}.
	local function MarkerName(value)
		if type(value) ~= "table" then
			if type(value) == "string" then return L[value] end
			return value
		end
		local name = value[1]
		if type(name) == "string" then name = L[name] end
		if type(name) == "table" then name = PlaceName(name) end
		if type(name) ~= "string" then return end
		local note = Comment(value[2])
		if not note then return end
		return name .. note
	end

	-- Any name field -> final text.
	local function ResolveName(value, kind)
		-- {achievement id, criteria id, optional index, optional comment}
		if type(value) == "table" and type(value[1]) == "number" and type(value[2]) == "number" then
			local name = PlaceName(value)
			if not name then return end
			local comment = type(value[3]) == "string" and value[3] or value[4]
			local note = Comment(type(comment) == "string" and comment or nil)
			if not note then return end
			return name .. note
		end
		if kind == "dungeon" or kind == "raid" then return InstanceName(value) end
		return MarkerName(value)
	end

	-- Transport destination(s) -> {continent, zone, label, "nopulse" or nil,
	-- line break}, or a list of these. Unknown maps are dropped.
	local function Destination(dest)
		if type(dest) ~= "table" then return nil end
		if type(dest[1]) == "table" then
			local result = {}
			for i = 1, #dest do
				local resolved = Destination(dest[i])
				if resolved then result[#result + 1] = resolved end
			end
			if #result == 1 then return result[1] end
			if #result > 1 then return result end
			return nil
		end
		local continent, zone = dest[1], Zone(dest[1], dest[2])
		if not zone or not mapZones[continent] then return end
		local label = dest[3]
		local lineBreak = label == "\n" or dest[4] == "\n" or dest[5] == "\n"
		local noPulse = (dest[4] == "nopulse" or dest[5] == "nopulse") and "nopulse" or nil
		if label == "\n" then label = nil end
		if type(label) == "table" then
			if type(label[2]) == "string" then
				-- {continent, mapFile}: use that map's name.
				local labelZone = Zone(label[1], label[2])
				label = labelZone and mapZones[label[1]][labelZone]
			else
				label = PlaceName(label)
			end
			if not label then return end
		end
		if not label or label == "" then
			label = mapZones[continent][zone]
		end
		return {continent, zone, label, noPulse, lineBreak}
	end

	-- Name of a transport marker: automatic wording, optionally with a
	-- comment, or a fully custom name.
	local function TransportMarkerName(kind, dest, value)
		if type(value) == "table" and value[1] == nil then
			local note = Comment(value[2])
			if not note then return end
			return TransportName(kind, dest) .. note
		end
		if type(value) == "table" and type(value[1]) == "string" then
			return MarkerName(value)
		end
		if kind == "portal" and type(value) == "table"
			and type(value[1]) == "number" and type(value[2]) == "number" then
			return ResolveName(value, kind)
		end
		local note = Comment(value)
		if not note then return end
		return TransportName(kind, dest) .. note
	end

	-- Menu rows -> list of {name, kind, info, atlasID, dest, route, lineBreak}.
	local function ResolveMenu(list, kind, info)
		local entries = {}
		for i = 1, #list do
			local e = list[i]
			local entryKind = e[2] or kind
			if TEXTURES[entryKind] then
				local isTransport = TRANSPORT_NAMES[entryKind] ~= nil
				local dest = isTransport and Destination(e[5]) or nil
				local name = ResolveName(e[1], entryKind)
				if not name and dest then name = DestinationNames(dest) end
				if name and (not isTransport or dest) then
					entries[#entries + 1] = {
						name = name, kind = entryKind, info = e[3] or info,
						atlasID = e[4], dest = dest, route = e[6],
						lineBreak = not isTransport and e[5] == "\n",
					}
				end
			end
		end
		if #entries > 0 then return entries end
	end

	-- Name of a marker that opens a menu.
	local function MenuMarkerName(p, menu)
		local kind = p[5]
		if TRANSPORT_NAMES[kind] then
			-- Named after every destination its entries lead to.
			local destinations = {}
			for j = 1, #menu do
				local d = menu[j].dest
				if d then
					if type(d[1]) == "table" then
						for k = 1, #d do destinations[#destinations + 1] = d[k] end
					else
						destinations[#destinations + 1] = d
					end
				end
			end
			if #destinations == 0 then return end
			return TransportMarkerName(kind, #destinations == 1 and destinations[1] or destinations, p[4])
		end
		local name = ResolveName(p[4], kind)
		if name then return name end
		-- No usable name of its own: list the entries instead.
		local names = {}
		for j = 1, #menu do
			names[j] = menu[j].lineBreak and "|n" .. menu[j].name or menu[j].name
		end
		return (string.gsub(tconcat(names, ", "), " *|n", "|n"))
	end

	local result = {}
	local function AddPoints(data)
		for continent, entries in pairs(data) do
			local bucket = result[continent]
			if not bucket then bucket = {}; result[continent] = bucket end
			for i = 1, #entries do
				local p = entries[i]
				-- A usable row has a map, a position and a known type.
				local valid = type(p) == "table" and (p[1] == 0 or type(p[1]) == "string")
					and type(p[2]) == "number" and type(p[3]) == "number" and TEXTURES[p[5]] ~= nil
				local kind, extra = valid and p[5], valid and p[8]
				local zone = valid and Zone(continent, p[1])
				if zone then
					local name, dest, menu
					if IsMarkerMenu(extra, kind) then
						menu = ResolveMenu(extra, kind, p[6])
						if menu then name = MenuMarkerName(p, menu) end
					elseif TRANSPORT_NAMES[kind] then
						dest = Destination(extra)
						if dest then name = TransportMarkerName(kind, dest, p[4]) end
					else
						-- Keep the "nolist" / "dropdown" flag in the destination slot.
						if type(extra) == "string" then dest = extra end
						name = ResolveName(p[4], kind)
						if name and extra == "dropdown" and (kind == "dungeon" or kind == "raid") then
							name = name .. Comment(mapZones[continent][zone])
						end
					end
					if name then
						bucket[#bucket + 1] = {zone, p[2], p[3], name, kind, p[6], p[7], dest, menu, p[9]}
					end
				end
			end
		end
	end
	local sources = Compat.GetPointSources()
	for i = 1, #sources do AddPoints(sources[i]) end
	retryNames = missingNames

	return result
end

-- Builds the marker tables. Runs at login and again on later loading screens
-- for as long as some names were still missing.
local function BuildPointIndex()
	if (resolvedPoints and not retryNames) or buildingPointIndex then return end
	buildingPointIndex = true
	local points = BuildResolvedPoints()
	if points then
		resolvedPoints = points
		pointsByMap = {}
		flatDataCache = nil
		MMM.ForceRedraw()
		for continent, entries in pairs(points) do
			for i = 1, #entries do
				local key = continent * CONTINENT_MULTIPLIER + entries[i][ZONE]
				local bucket = pointsByMap[key]
				if not bucket then
					bucket = {}
					pointsByMap[key] = bucket
				end
				bucket[#bucket + 1] = entries[i]
			end
		end
	end
	buildingPointIndex = false
end

-- List for the Find Marker panel: one entry per dungeon, raid and world boss,
--   {continent, zone, name, type, description, atlasID}
-- Transports, continent-map markers and "nolist" rows are left out.
-- Cached until the marker tables are rebuilt.
function MMM.GetFlatData()
	if flatDataCache then return flatDataCache end
	local result = {}
	if not resolvedPoints then return result end
	for continent, entries in pairs(resolvedPoints) do
		for i = 1, #entries do
			local p = entries[i]
			if p[ZONE] ~= 0 and p[DEST] ~= "nolist" then
				if p[MENU] then
					for j = 1, #p[MENU] do
						local e = p[MENU][j]
						if not TRANSPORT_NAMES[e.kind] then
							result[#result + 1] = {continent = continent, zone = p[ZONE], name = e.name,
								type = e.kind, description = e.info, atlasID = e.atlasID}
						end
					end
				elseif not TRANSPORT_NAMES[p[KIND]] then
					result[#result + 1] = {continent = continent, zone = p[ZONE], name = p[NAME],
						type = p[KIND], description = p[INFO], atlasID = p[ATLAS]}
				end
			end
		end
	end
	flatDataCache = result
	return result
end

-- ============================================================
-- Highlight pulse
-- ============================================================

local PIN_CANVAS_RATIO = math_max(FIND_SIZE_MULTIPLIER, HOVER_SIZE_MULTIPLIER)

-- The marker's frame keeps one fixed size, large enough for the biggest
-- pulse, and the icon is drawn smaller or larger inside it. Resizing the
-- frame itself on every frame of the pulse looks choppy.
local function SetPinVisualSize(pin, size)
	local canvas = pin.originalSize * PIN_CANVAS_RATIO
	if pin.canvasSize ~= canvas then
		pin.canvasSize = canvas
		pin.texture:SetWidth(canvas)
		pin.texture:SetHeight(canvas)
		pin.highlight:SetWidth(canvas)
		pin.highlight:SetHeight(canvas)
	end
	local half = 0.5 * canvas / size
	pin.texture:SetTexCoord(0.5 - half, 0.5 + half, 0.5 - half, 0.5 + half)
	pin.highlight:SetTexCoord(0.5 - half, 0.5 + half, 0.5 - half, 0.5 + half)
end

-- Pulses and fades out, then removes itself.
local function Pin_OnUpdate(self, elapsed)
	self.findTimer = self.findTimer + elapsed
	local progress = self.findTimer / FIND_HIGHLIGHT_DURATION
	if progress >= 1 then
		self.findTimer = nil
		self:SetScript("OnUpdate", nil)
		SetPinVisualSize(self, self.hovered and self.originalSize * HOVER_SIZE_MULTIPLIER or self.originalSize)
		self.highlight:SetAlpha(self.hovered and HOVER_ALPHA or 0)
	else
		local envelope = 1 - progress
		local pulse    = (math_sin(progress * math.pi * 2 * FIND_PULSE_COUNT) + 1) * 0.5
		local size	   = self.originalSize * (1 + (FIND_SIZE_MULTIPLIER - 1) * pulse * envelope)
		SetPinVisualSize(self, size)
		self.highlight:SetAlpha(FIND_HIGHLIGHT_ALPHA * pulse * envelope)
	end
end

local function StartPinHighlight(pin)
	pin.highlight:SetAlpha(0)
	pin.findTimer = 0
	pin:SetScript("OnUpdate", Pin_OnUpdate)
end

-- ============================================================
-- Transport navigation
-- ============================================================

-- A route is one id, or {left-click id, right-click id}.
local function GetRouteID(route, index)
	if type(route) == "table" then return route[index] end
	return route
end

-- True if this transport is the other end of the journey: same type and
-- faction, leads to where the journey started and, on continent maps where
-- several stops share a map, has the same route id.
local function TransportLeadsBack(dest, route, kind, info, journey)
	if type(dest) ~= "table" or not MMM.IsKindShown(kind, info)
		or (journey.kind and kind ~= journey.kind)
		or (journey.info and info ~= journey.info) then return false end
	local multiple = type(dest[1]) == "table"
	for i = 1, multiple and #dest or 1 do
		local d = multiple and dest[i] or dest
		if d[1] == journey.originC and d[2] == journey.originZ
			and (not journey.route or GetRouteID(route, i) == journey.route) then return true end
	end
	return false
end

local function PinLeadsBack(pin, journey)
	if pin.markerMenu then
		for i = 1, #pin.markerMenu do
			local e = pin.markerMenu[i]
			if TransportLeadsBack(e.dest, e.route, e.kind, e.info, journey) then return true end
		end
		return false
	end
	return TransportLeadsBack(pin.transportDest, pin.transportRoute, pin.markerKind, pin.markerInfo, journey)
end

-- Pulses the marker at the far end of a journey. Does nothing when more than
-- one marker qualifies, rather than point at the wrong one.
local function HighlightTransport(journey, skip)
	local match
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		if pin ~= skip and PinLeadsBack(pin, journey) then
			if match then return end
			match = pin
		end
	end
	if match then StartPinHighlight(match) end
end

-- Opens the destination's map and pulses the matching marker there.
-- chosen is a resolved destination; clicked is the marker that was used.
local function FollowTransportDestination(chosen, clicked, kind, info, route)
	local originC, originZ = GetCurrentMapContinent(), GetCurrentMapZone()
	pendingTransport = nil
	MMM.PlaySoundFile("Sound\\Interface\\MapPing.wav")
	local journey = {originC = originC, originZ = originZ, kind = kind, info = info, route = route}
	local pulse = chosen[4] ~= "nopulse"
	if chosen[1] == originC and chosen[2] == originZ then
		-- Destination is on this map: pulse the other end right away.
		if pulse then HighlightTransport(journey, clicked) end
		return
	end
	if pulse then
		journey.destC, journey.destZ = chosen[1], chosen[2]
		pendingTransport = journey
	end
	SetMapZoom(chosen[1], chosen[2])
end

local function OnTransportClick(marker, button)
	local dest = marker.transportDest
	if not dest then return end
	if marker.isMultiDest then
		PlaySound("UChatScrollButton")
		MMM.ShowDestMenu(marker)
		return
	end
	local index = marker.isDualDest and button == "RightButton" and 2 or 1
	local chosen = marker.isDualDest and dest[index] or dest
	FollowTransportDestination(chosen, marker, marker.markerKind, marker.markerInfo, GetRouteID(marker.transportRoute, index))
end

-- Runs a row of the marker menu: follows a transport, or opens Atlas for a
-- dungeon, raid or world boss. pin is the marker that opened the menu.
function MMM.ActivateMenuEntry(entry, button, pin)
	if TRANSPORT_NAMES[entry.kind] then
		local dest = entry.dest
		if not dest then return end
		local index = 1
		if type(dest[1]) == "table" then
			if button == "RightButton" then index = 2 end
			dest = dest[index]
		end
		if dest then
			FollowTransportDestination(dest, pin, entry.kind, entry.info, GetRouteID(entry.route, index))
		end
	else
		-- The click handlers only read these fields, so a plain table will do.
		local target = {markerName = entry.name, markerKind = entry.kind, markerInfo = entry.info,
			atlasID = entry.atlasID,
			isEmeraldDragon = Compat.IsEmeraldDragon(entry.kind, entry.info, entry.name)}
		if entry.kind == "worldboss" then Compat.OnWorldBossClick(target)
		elseif entry.atlasID then Compat.OnAtlasClick(target, button) end
	end
end

-- ============================================================
-- Layering
-- ============================================================

-- Markers sit just above the map's own (invisible) landmark buttons.
local function SetPinLayer(pin)
	local mapButton = WorldMapButton or WorldMapDetailFrame
	pin:SetFrameStrata(mapButton:GetFrameStrata())
	pin:SetFrameLevel(math_max(WorldMapDetailFrame:GetFrameLevel(), mapButton:GetFrameLevel()) + 3)
end

-- Zone names stay readable above the markers.
local function RefreshAreaLabelLayer()
	local areaFrame = WorldMapFrameAreaFrame
	if not areaFrame then return end
	local mapButton = WorldMapButton or WorldMapDetailFrame
	local level = math_max(WorldMapDetailFrame:GetFrameLevel(), mapButton:GetFrameLevel()) + 5
	-- Only change what is wrong: these calls re-enter through the hooks below.
	if areaFrame:GetFrameStrata() ~= "TOOLTIP" then areaFrame:SetFrameStrata("TOOLTIP") end
	if areaFrame:GetFrameLevel() < level then areaFrame:SetFrameLevel(level) end
end

local function RefreshPinLayers()
	for i = 1, activeMarkersCount do
		SetPinLayer(activeMarkers[i])
	end
	RefreshAreaLabelLayer()
end

-- The game and map addons re-layer the map when it changes size or mode.
hooksecurefunc(WorldMapDetailFrame, "SetFrameLevel", RefreshPinLayers)
hooksecurefunc(WorldMapFrame, "SetFrameStrata", RefreshPinLayers)
if WorldMapButton then
	hooksecurefunc(WorldMapButton, "SetFrameLevel", RefreshPinLayers)
	hooksecurefunc(WorldMapButton, "SetFrameStrata", RefreshPinLayers)
end
if WorldMapFrame_ResetFrameLevels then
	hooksecurefunc("WorldMapFrame_ResetFrameLevels", RefreshPinLayers)
end
if WorldMapFrameAreaFrame then
	hooksecurefunc(WorldMapFrameAreaFrame, "SetFrameLevel", RefreshAreaLabelLayer)
	hooksecurefunc(WorldMapFrameAreaFrame, "SetFrameStrata", RefreshAreaLabelLayer)
end
WorldMapFrame:HookScript("OnShow", RefreshAreaLabelLayer)
RefreshAreaLabelLayer()

-- ============================================================
-- Marker frames
-- ============================================================

local function Pin_OnEnter(self, _, playerLevel)
	self.hovered = true
	local hint = ModernMapMarkersDB.showTransportHints and self.markerHint or nil
	MMM.ShowMarkerInfo(self.markerDisplay or self.markerName, self.markerInfo, hint, playerLevel)
	if not self.findTimer then
		SetPinVisualSize(self, self.originalSize * HOVER_SIZE_MULTIPLIER)
		self.highlight:SetAlpha(HOVER_ALPHA)
	end
end

local function Pin_OnLeave(self)
	-- Ignore a late "leave" for a marker that was already cleared or reused.
	if not self.hovered then return end
	self.hovered = nil
	MMM.HideMarkerInfo()
	if not self.findTimer then
		SetPinVisualSize(self, self.originalSize)
		self.highlight:SetAlpha(0)
	end
end

local function Pin_OnClick(self, button)
	if self.markerMenu then
		PlaySound("UChatScrollButton")
		MMM.ShowDestMenu(self)
	elseif self.markerKind == "worldboss" then
		Compat.OnWorldBossClick(self)
	elseif TRANSPORT_NAMES[self.markerKind] then
		OnTransportClick(self, button)
	elseif self.atlasID then
		Compat.OnAtlasClick(self, button)
	end
end

-- Reuses a spare marker frame, or creates one.
local function GetMarkerFromPool()
	if markerPoolCount > 0 then
		local marker = markerPool[markerPoolCount]
		markerPool[markerPoolCount] = nil
		markerPoolCount = markerPoolCount - 1
		return marker
	end
	local marker = CreateFrame("Button", nil, WorldMapDetailFrame)
	marker.isMapMarker = true
	marker.texture   = marker:CreateTexture(nil, "OVERLAY")
	marker.texture:SetPoint("CENTER", marker, "CENTER", 0, 0)
	marker.highlight = marker:CreateTexture(nil, "HIGHLIGHT")
	marker.highlight:SetPoint("CENTER", marker, "CENTER", 0, 0)
	marker.highlight:SetBlendMode("ADD")
	marker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	marker:SetScript("OnEnter", Pin_OnEnter)
	marker:SetScript("OnLeave", Pin_OnLeave)
	marker:SetScript("OnClick", Pin_OnClick)
	return marker
end

-- Hides a marker and clears everything it knew.
local function ReturnMarkerToPool(marker)
	marker:Hide()
	marker:ClearAllPoints()
	marker:SetScript("OnUpdate", nil)
	marker.findTimer	   = nil
	marker.markerName	   = nil
	marker.markerDisplay   = nil
	marker.markerInfo	   = nil
	marker.markerHint	   = nil
	marker.markerKind	   = nil
	marker.atlasID		   = nil
	marker.transportDest   = nil
	marker.transportRoute  = nil
	marker.markerMenu	   = nil
	marker.isDualDest	   = nil
	marker.isMultiDest	   = nil
	marker.isEmeraldDragon = nil
	marker.originalSize	   = nil
	marker.hovered		   = nil
	if markerPoolCount < MAX_POOL_SIZE then
		markerPoolCount = markerPoolCount + 1
		markerPool[markerPoolCount] = marker
	end
end

local function MarkerSize(kind)
	local size = ModernMapMarkersDB.markerSize
	return TRANSPORT_NAMES[kind] and size * SMALL_MARKER_RATIO or size
end

local HINT_COLOR = "|cFFFFD700"

-- Places one marker. x and y are pixels from the map's top-left corner.
local function CreateMapPin(x, y, row)
	local kind, name, dest, menu = row[KIND], row[NAME], row[DEST], row[MENU]
	local size = MarkerSize(kind)
	-- "dropdown" rows carry their zone as a comment for Find Marker only;
	-- the map shows the name without it.
	local displayName
	if dest == "dropdown" then
		local newline = strfind(name, "\n", 1, true)
		if newline then displayName = strsub(name, 1, newline - 1) end
	end
	-- Only transports have a real destination; the rest is a text flag.
	if type(dest) ~= "table" then dest = nil end

	local pin = GetMarkerFromPool()
	local bounds = PIN_BOUNDS[kind]
	pin:SetWidth(size * bounds[1])
	pin:SetHeight(size * bounds[2])
	pin:SetPoint("CENTER", WorldMapDetailFrame, "TOPLEFT", x, -y)
	SetPinLayer(pin)
	pin.texture:SetTexture(TEXTURES[kind])
	pin.highlight:SetTexture(TEXTURES[kind])
	pin.highlight:SetAlpha(0)
	pin.originalSize = size
	SetPinVisualSize(pin, size)

	local destCount = dest and type(dest[1]) == "table" and #dest or 0
	pin.markerName		= name
	pin.markerDisplay	= displayName
	pin.markerInfo		= row[INFO]
	pin.markerKind		= kind
	pin.atlasID			= row[ATLAS]
	pin.transportDest	= dest
	pin.transportRoute	= row[ROUTE]
	pin.markerMenu		= menu
	pin.isDualDest		= destCount == 2
	pin.isMultiDest		= destCount >= 3
	pin.isEmeraldDragon = Compat.IsEmeraldDragon(kind, row[INFO], name)

	if menu then
		pin.markerHint = HINT_COLOR .. L["Click for destinations:"] .. "|r"
	elseif pin.isMultiDest then
		pin.markerHint = HINT_COLOR .. L["Click for destinations:"] .. "|r " .. DestinationNames(dest)
	elseif pin.isDualDest then
		pin.markerHint = HINT_COLOR .. L["Left-click:"] .. "|r " .. dest[1][3]
			.. "   " .. HINT_COLOR .. L["Right-click:"] .. "|r " .. dest[2][3]
	end

	pin:Show()
	return pin
end

-- ============================================================
-- Drawing
-- ============================================================

local function ClearMarkers()
	for i = 1, activeMarkersCount do
		ReturnMarkerToPool(activeMarkers[i])
		activeMarkers[i] = nil
	end
	activeMarkersCount = 0
	MMM.HideMarkerInfo()
	MMM.HideDestMenu()
end
MMM.ClearMarkers = ClearMarkers

-- True if the marker row passes the filters. A menu marker shows as long as
-- one of its entries does.
local function IsRowShown(row)
	local menu = row[MENU]
	if not menu then return MMM.IsKindShown(row[KIND], row[INFO]) end
	for j = 1, #menu do
		if MMM.IsKindShown(menu[j].kind, menu[j].info) then return true end
	end
	return false
end

-- Draws the markers for the map on screen. Does nothing if that map is
-- already drawn; call MMM.ForceRedraw() first after a settings change.
local function UpdateMarkers()
	if not initialized or not resolvedPoints or buildingPointIndex then return end
	if not ModernMapMarkersDB.showMarkers or not WorldMapFrame:IsVisible() then return end

	local continent = GetCurrentMapContinent()
	local zone		= GetCurrentMapZone()
	local level		= GetCurrentMapDungeonLevel()

	-- No markers on: lower floors of a multi-level map, instance and
	-- world/cosmic maps, and continent maps when those are switched off.
	if (level and level > 1) or continent < 1 or zone < 0
		or (zone == 0 and not ModernMapMarkersDB.showContinentMarkers) then
		if activeMarkersCount > 0 then ClearMarkers() end
		MMM.ForceRedraw()
		return
	end

	if continent == lastContinent and zone == lastZone then return end

	local mapWidth  = WorldMapDetailFrame:GetWidth()
	local mapHeight = WorldMapDetailFrame:GetHeight()
	if mapWidth == 0 or mapHeight == 0 then return end

	lastContinent = continent
	lastZone	  = zone
	ClearMarkers()

	local rows = pointsByMap[continent * CONTINENT_MULTIPLIER + zone]
	if rows then
		for i = 1, #rows do
			local row = rows[i]
			if IsRowShown(row) then
				activeMarkersCount = activeMarkersCount + 1
				activeMarkers[activeMarkersCount] = CreateMapPin(row[X] * mapWidth, row[Y] * mapHeight, row)
			end
		end
	end

	-- Find Marker asked for a marker on this map to be pulsed.
	local target = MMM.pendingHighlight
	if target then
		MMM.pendingHighlight = nil
		for i = 1, activeMarkersCount do
			local pin = activeMarkers[i]
			local found = pin.markerName == target
			if not found and pin.markerMenu then
				for j = 1, #pin.markerMenu do
					if pin.markerMenu[j].name == target then found = true; break end
				end
			end
			if found then
				StartPinHighlight(pin)
				break
			end
		end
	end

	-- A transport was followed here: pulse its other end.
	if pendingTransport then
		local journey = pendingTransport
		pendingTransport = nil
		if journey.destC == continent and journey.destZ == zone then
			HighlightTransport(journey)
		end
	end
end
MMM.UpdateMarkers = UpdateMarkers

-- Resizes the markers on screen after the size setting changed.
function MMM.ApplyMarkerSize()
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		local size = MarkerSize(pin.markerKind)
		local bounds = PIN_BOUNDS[pin.markerKind]
		pin.originalSize = size
		pin:SetWidth(size * bounds[1])
		pin:SetHeight(size * bounds[2])
		-- A pulsing marker picks the new size up on its next frame.
		if not pin.findTimer then
			SetPinVisualSize(pin, pin.hovered and size * HOVER_SIZE_MULTIPLIER or size)
		end
	end
end

-- Re-shows the label of the marker under the cursor after the markers were
-- redrawn or the player's level changed (level colours).
function MMM.RefreshVisibleTooltip(playerLevel)
	-- Skip if the cursor is on another window that merely covers the map.
	local focus = GetMouseFocus()
	if focus and not focus.isMapMarker and focus ~= WorldMapButton and focus ~= WorldMapDetailFrame then return end
	local mx, my = GetCursorPosition()
	for i = 1, activeMarkersCount do
		local pin = activeMarkers[i]
		local left = pin:IsVisible() and pin:GetLeft()
		if left then
			local scale = pin:GetEffectiveScale()
			if mx >= left * scale and mx <= pin:GetRight() * scale
				and my >= pin:GetBottom() * scale and my <= pin:GetTop() * scale then
				Pin_OnEnter(pin, nil, playerLevel)
				return
			end
		end
	end
end

-- ============================================================
-- Saved settings
-- ============================================================

local DEFAULTS = {
	showMarkers			 = true,	-- master switch ("All Markers")
	showDungeons		 = true,
	showRaids			 = true,
	showWorldBosses		 = true,
	showPointsOfInterest = true,	-- the game's own landmarks on continent maps
	showBoats			 = true,
	showZeppelins		 = true,
	showTrams			 = true,
	showPortals			 = true,
	transportFaction	 = "all",	-- "all", "Alliance" or "Horde"
	portalFaction		 = "all",
	showTransportHints	 = true,	-- click hints under the marker label
	showDropdownMenus	 = true,	-- Filter Markers / Find Marker on the map
	showContinentMarkers = true,
	markerSize			 = MARKER_SIZE_DEFAULT,
}

local FACTION_FILTERS = {all = true, Alliance = true, Horde = true}

-- Fills in missing settings and repairs invalid ones.
local function InitializeSavedVariables()
	if type(ModernMapMarkersDB) ~= "table" then ModernMapMarkersDB = {} end
	local db = ModernMapMarkersDB
	for k, v in pairs(DEFAULTS) do
		if db[k] == nil then db[k] = v end
	end
	if not FACTION_FILTERS[db.transportFaction] then db.transportFaction = "all" end
	if not FACTION_FILTERS[db.portalFaction] then db.portalFaction = "all" end
	local size = db.markerSize
	if type(size) ~= "number" or size ~= size or size < MARKER_SIZE_MIN or size > MARKER_SIZE_MAX then
		db.markerSize = MARKER_SIZE_DEFAULT
	else
		db.markerSize = math.floor(size + 0.5)
	end
end

-- ============================================================
-- Events
-- ============================================================

local function Initialize()
	if initialized then return end
	InitializeSavedVariables()
	initialized = true
	MMM.SetUpdateEnabled(ModernMapMarkersDB.showMarkers)
end

frame:RegisterEvent("VARIABLES_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")

frame:SetScript("OnEvent", function(self, event)
	if event == "WORLD_MAP_UPDATE" then
		UpdateMarkers()

	elseif event == "VARIABLES_LOADED" then
		Initialize()
		self:UnregisterEvent("VARIABLES_LOADED")

	elseif event == "PLAYER_LOGIN" then
		BuildPointIndex()
		self:UnregisterEvent("PLAYER_LOGIN")

	elseif event == "PLAYER_ENTERING_WORLD" then
		-- Every loading screen: retry names that were missing, redraw.
		Initialize()
		BuildPointIndex()
		MMM.ForceRedraw()
		Compat.ScheduleAtlasPriming()
	end
end)
