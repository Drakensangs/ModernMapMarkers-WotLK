-- MarkerData.lua
-- Every marker on the world map is one row in this file. To add, move, rename
-- or remove a marker, edit its row here; no other file needs to change.
--
-- ============================================================
-- THE ROW
-- ============================================================
--
--	{map, x, y, name, type, info, atlasID, extra, route}
--
--	map			Map file of the zone ("Tanaris"), or 0 for the continent map.
--				Map files are not always the zone's name; see MAP FILES below.
--	x, y		Position on the map, 0 to 1. Take the in-game coordinates and
--				divide by 100: 38.9, 18.4 becomes 0.389, 0.184.
--	name		What the marker is called. See NAMES.
--	type		"dungeon", "raid", "worldboss", "boat", "zepp", "tram", "portal".
--	info		Dungeons, raids, world bosses: the level as text, "60" or "55-60".
--				Transports: who can use it, "Alliance", "Horde" or "Neutral".
--	atlasID		Dungeons and raids: the Atlas page a click opens. See ATLAS IDS.
--	extra		Transports: where it goes. See DESTINATIONS.
--				Other types: a list of instances (see MENUS) or a flag (see FLAGS).
--	route		Transports on continent maps only. See ROUTES.
--
--	Fields at the end of a row that you do not need can be left out.
--	Rows go in the table of their continent:
--		[1] Kalimdor	[2] Eastern Kingdoms	[3] Outland		[4] Northrend
--
-- ============================================================
-- NAMES
-- ============================================================
--
-- A name can be written four ways. The last three make the game supply the
-- text, so it is already in the player's language.
--
--	L["Azuregos"]		Plain text. L[...] looks for a translation in the
--						Localization folder and falls back to the text.
--	10					Dungeons and raids: an LFG dungeon id.
--						10 is Blackfathom Deeps.
--	{1283, 3951}		{achievement id, criteria id}: the text of one
--						line of an achievement. This one is "Maraudon".
--	{388, 5030, 11}		The same, plus the line's position in the
--						achievement. Needed for lines the achievement
--						window does not show.
--
-- To add a comment, shown in grey brackets on a second line:
--
--	{34, L["Side Entrance"]}					{name, comment}
--	{L["Emerald Dragon"], {845, 1338}}			the comment can be a lookup too
--	{1283, 3957, L["Back Gate"]}				achievement form: comment last
--
-- Transport names work differently, because they are written for you:
--
--	nil									"Boat to <destination>"
--	L["Inside The Pools of Vision"]		automatic name + this comment
--	{841, 1262}							automatic name + looked-up comment
--	{L["Name"], L["Comment"]}			your own name, replacing the automatic one
--	{350, 4999}							portals only: looked-up name instead
--										(use {nil, {350, 4999}} for a comment)
--
-- Examples:
--	{"Ashenvale", 0.123, 0.128, 10, "dungeon", "24-32", 3},
--	{"Feralas", 0.671, 0.34, {34, L["Side Entrance"]}, "dungeon", "55-58", 10},
--	{"Aszhara", 0.535, 0.816, L["Azuregos"], "worldboss", "60"},
--
-- ============================================================
-- DESTINATIONS
-- ============================================================
--
--	{continent, map, label, options}
--
--	continent  1 to 4.
--	map			Map file to open on click, or 0 for the continent map.
--	label		The destination's name in the marker text. Optional:
--					nil					the name of the map itself
--					L["Grom'gol"]		plain text
--					{2, "Tirisfal"}		the name of another map
--					{841, 1262}			an achievement line, as in NAMES
--	options		Optional, after the label, in any order:
--					"\n"			start a new line before this destination's name
--					"nopulse"		do not pulse a marker on arrival
--
--	One destination: clicking the marker opens its map.
--		{"ThunderBluff", 0.137, 0.257, nil, "zepp", "Horde", nil, {1, "Durotar"}},
--
--	Two destinations: left-click opens the first, right-click the second.
--		{"Durotar", 0.512, 0.135, nil, "zepp", "Horde", nil,
--		{{2, "Tirisfal"}, {2, "Stranglethorn", L["Grom'gol"]}}},
--
--	Three or more: clicking opens a menu of them.
--		{"ShattrathCity", 0.522, 0.529, nil, "portal", "Horde", nil,
--		{{1, "ThunderBluff"}, {1, "Ogrimmar"}, {2, "Undercity"}}},
--
-- After the map opens, the marker that leads back is pulsed so it is easy to
-- spot. A destination on the same map pulses straight away.
--
-- ============================================================
-- MENUS
-- ============================================================
--
-- Give a dungeon, raid or world boss row a list as its extra field and the
-- marker opens a menu instead. Each entry is a small row of its own:
--
--	{name, type, info, atlasID}
--
--	{0, 0.461, 0.79, L["Auchindoun"], "dungeon", "64-70", nil, {
--		{148, "dungeon", "64-66", 3},
--		{149, "dungeon", "65-67", 2},
--		{150, "dungeon", "67-69", 4},
--		{151, "dungeon", "69-70", 5}}},
--
-- The row's own name, type and info are what the marker shows on the map.
-- Each entry obeys the filter of its own type, and the marker stays as long
-- as one entry is visible. Add "\n" as a fifth field to put that entry on a
-- new line when the marker has to be labelled with its entries' names.
--
-- A transport menu lists stops instead; type and faction may be left nil to
-- use the row's:
--
--	{name, type, faction, nil, destination, route}
--
--	{0, 0.439, 0.255, nil, "boat", "Alliance", nil, {
--		{nil, "boat", "Alliance", nil, {1, 0, {842, 1309}}, "a-r"},
--		{nil, "boat", "Alliance", nil, {1, 0, {1, "AzuremystIsle"}}, "a-e"}}},
--
-- ============================================================
-- FLAGS
-- ============================================================
--
--	"nolist"		Leave the row out of Find Marker. For a second entrance of
--					an instance that is already listed.
--	"dropdown"		Add the zone's name as a comment in Find Marker only. For an
--					instance reachable from two zones, to tell its rows apart.
--
-- ============================================================
-- CONTINENT MAPS
-- ============================================================
--
-- Rows with map = 0 are drawn on the continent map. x and y are positions on
-- that map. They live in the same continent table as the zone rows, are left
-- out of Find Marker, and can be switched off in the options.
-- A destination with map = 0 opens the continent map; give it a label, or it
-- is named after the continent.
--
-- ============================================================
-- ROUTES
-- ============================================================
--
-- On a zone map the marker that leads back is easy to find: it is the one
-- going to the zone you came from. A continent map holds many stops, so both
-- ends of a line are given the same route id, any short text:
--
--	Kalimdor:			{0, 0.598, 0.678, nil, "boat", "Alliance", nil, {2, 0, {841, 1262}}, "t-m"},
--	Eastern Kingdoms:	{0, 0.455, 0.549, nil, "boat", "Alliance", nil,
--						{{1, 0, {850, 1361}}, {4, 0, "Valgarde"}}, {"t-m", "m-v"}},
--
-- A marker with two destinations takes {"left-click id", "right-click id"}.
-- In a transport menu the id is the sixth field of each entry.
--
-- ============================================================
-- MAP FILES
-- ============================================================
--
-- Most are the zone's name without spaces. The ones that differ:
--	Kalimdor			Aszhara (Azshara), Barrens, Darnassis (Darnassus),
--						Dustwallow, Ogrimmar (Orgrimmar), UngoroCrater
--	Eastern Kingdoms	Alterac, Arathi, Elwynn, Hilsbrad (Hillsbrad Foothills),
--						Hinterlands, Redridge, Silverpine, Stormwind,
--						Stranglethorn, Sunwell (Isle of Quel'Danas), Tirisfal
--	Outland				Hellfire
--	Northrend			IcecrownGlacier (Icecrown), LakeWintergrasp (Wintergrasp)
--
-- A row whose map this game client does not have is skipped.

local L = MMM.L

MMM_DefaultPoints = {
	-- -------------------------------------------------------------------------
	[1] = { -- Kalimdor
	-- -------------------------------------------------------------------------

		-- Dungeons
		{"Ashenvale", 0.123, 0.128, 10, "dungeon", "24-32", 3},
		{"Feralas", 0.648, 0.303, 34, "dungeon", "55-58", 10},
		{"Feralas", 0.771, 0.369, {34, L["The Hidden Reach"]}, "dungeon", "55-58", 10},
		{"Feralas", 0.671, 0.34, {34, L["Side Entrance"]}, "dungeon", "55-58", 10},
		{"Feralas", 0.624, 0.249, 38, "dungeon", "57-60", 12},
		{"Feralas", 0.604, 0.311, 36, "dungeon", "57-60", 13},
		{"Desolace", 0.29, 0.629, {1283, 3951}, "dungeon", "46-55", 14},
		{"Ogrimmar", 0.53, 0.486, 4, "dungeon", "13-18", 17},
		{"Barrens", 0.508, 0.94, 20, "dungeon", "37-46", 18},
		{"Barrens", 0.423, 0.9, 16, "dungeon", "29-38", 19},
		{"Barrens", 0.462, 0.357, 1, "dungeon", "17-24", 20},
		{"Tanaris", 0.389, 0.184, 24, "dungeon", "44-54", 22},
		{"Tanaris", 0.650, 0.458, L["Old Hillsbrad Foothills"], "dungeon", "66-70", 7},
		{"Tanaris", 0.685, 0.48, 171, "dungeon", "68-70", 8},
		{"Tanaris", 0.678, 0.512, 209, "dungeon", "75-80", 9},
		-- Raids
		{"Dustwallow", 0.529, 0.777, 46, "raid", "60", 16},
		{"Silithus", 0.305, 0.987, {1285, 4013}, "raid", "60", 1},
		{"Silithus", 0.269, 0.987, {1285, 4011}, "raid", "60", 2},
		{"Tanaris", 0.67, 0.45, L["Hyjal Summit"], "raid", "70", 6},
		-- World Bosses
		{"Aszhara", 0.535, 0.816, L["Azuregos"], "worldboss", "60", nil},
		{"Ashenvale", 0.937, 0.355, {L["Emerald Dragon"], {845, 1338}}, "worldboss", "60", nil},
		{"Feralas", 0.512, 0.108, {L["Emerald Dragon"], {849, 1369}}, "worldboss", "60", nil},
		-- Transport
		{"Durotar", 0.512, 0.135, nil, "zepp", "Horde", nil, {{2, "Tirisfal"}, {2, "Stranglethorn", L["Grom'gol"]}}},
		{"Durotar", 0.415, 0.183, nil, "zepp", "Horde", nil, {{1, "ThunderBluff"}, {4, "BoreanTundra", {1264, 4131}}}},
		{"ThunderBluff", 0.137, 0.257, nil, "zepp", "Horde", nil, {1, "Durotar"}},
		{"Barrens", 0.636, 0.389, nil, "boat", "Neutral", nil, {2, "Stranglethorn", {781, 1196}}},
		{"Darkshore", 0.333, 0.399, nil, "boat", "Alliance", nil, {1, "Teldrassil", {842, 1309}}},
		{"Darkshore", 0.308, 0.410, nil, "boat", "Alliance", nil, {1, "AzuremystIsle"}},
		{"Darkshore", 0.325, 0.436, nil, "boat", "Alliance", nil, {2, "Stormwind", {388, 5030, 11}}},
		{"Dustwallow", 0.718, 0.566, nil, "boat", "Alliance", nil, {2, "Wetlands", {841, 1262}}},
		{"Feralas", 0.311, 0.395, nil, "boat", "Alliance", nil, {1, "Feralas", {849, 1384}}},
		{"Feralas", 0.431, 0.428, nil, "boat", "Alliance", nil, {1, "Feralas", {849, 1393}}},
		{"Teldrassil", 0.552, 0.949, nil, "boat", "Alliance", nil, {1, "Darkshore", {844, 1314}}},
		{"AzuremystIsle", 0.200, 0.542, nil, "boat", "Alliance", nil, {1, "Darkshore", {844, 1314}}},
		-- Portals
		{"Darnassis", 0.405, 0.817, nil, "portal", "Alliance", nil, {2, "BlastedLands"}},
		{"TheExodar", 0.463, 0.608, nil, "portal", "Alliance", nil, {2, "BlastedLands"}},
		{"Ogrimmar", 0.381, 0.857, nil, "portal", "Horde", nil, {2, "BlastedLands"}},
		{"ThunderBluff", 0.232, 0.135, L["Inside The Pools of Vision"], "portal", "Horde", nil, {2, "BlastedLands"}},
		-- Continent map
		-- Dungeons
		{0, 0.509, 0.704, 16, "dungeon", "29-38", 19},
		{0, 0.52, 0.554, 1, "dungeon", "17-24", 20},
		{0, 0.44, 0.353, 10, "dungeon", "24-32", 3},
		{0, 0.533, 0.715, 20, "dungeon", "37-46", 18},
		{0, 0.542, 0.799, 24, "dungeon", "44-54", 22},
		{0, 0.391, 0.579, {1283, 3951}, "dungeon", "46-55", 14},
		{0, 0.60, 0.448, 4, "dungeon", "13-18", 17},
		{0, 0.434, 0.675, {849, 1385}, "dungeon", "55-60", nil, {{38, "dungeon", "57-60", 12}, {34, "dungeon", "55-58", 10}, {36, "dungeon", "57-60", 13}}},
		{0, 0.593, 0.855, {851, 1428}, "dungeon", "66-80", nil, {{L["Old Hillsbrad Foothills"], "dungeon", "66-70", 7}, {171, "dungeon", "68-70", 8}, {209, "dungeon", "75-80", 9}, {L["Hyjal Summit"], "raid", "70", 6}}},
		-- Raids
		{0, 0.566, 0.715, 46, "raid", "60", 16},
		{0, 0.41, 0.858, {1285, 4011}, "raid", "60", 2},
		{0, 0.44, 0.858, {1285, 4013}, "raid", "60", 1},
		-- World bosses
		{0, 0.627, 0.418, L["Azuregos"], "worldboss", "60"},
		{0, 0.565, 0.387, {L["Emerald Dragon"], {845, 1338}}, "worldboss", "60"},
		{0, 0.413, 0.638, {L["Emerald Dragon"], {849, 1369}}, "worldboss", "60"},
		-- Transport
		-- Durotar zeppelins to Tirisfal Glades & Grom'gol Base Camp
		{0, 0.60, 0.476, nil, "zepp", "Horde", nil, {{2, 0, {2, "Tirisfal"}}, {2, 0, L["Grom'gol"]}}, {"d-t", "d-s"}},
		-- Theramore boat to Menethil Harbor
		{0, 0.598, 0.678, nil, "boat", "Alliance", nil, {2, 0, {841, 1262}}, "t-m"},
		-- Ratchet boat to Booty Bay
		{0, 0.578, 0.564, nil, "boat", "Neutral", nil, {2, 0, {781, 1196}}, "r-b"},
		-- Rut'theran Village boat to Auberdine
		{0, 0.436, 0.174, nil, "boat", "Alliance", nil, {1, 0, {844, 1314}}, "a-r"},
		-- Auberdine boats to Rut'theran Village, Azuremyst Isle & Stormwind Harbor
		{0, 0.439, 0.255, nil, "boat", "Alliance", nil, {{nil, "boat", "Alliance", nil, {1, 0, {842, 1309}}, "a-r"}, {nil, "boat", "Alliance", nil, {1, 0, {1, "AzuremystIsle"}}, "a-e"}, {nil, "boat", "Alliance", nil, {2, 0, {388, 5030, 11}, "\n"}, "a-s"}}},
		-- Feralas Boats
		{0, 0.363, 0.693, nil, "boat", "Alliance", nil, {1, 0, {849, 1384}}, "f-f"},
		{0, 0.397, 0.701, nil, "boat", "Alliance", nil, {1, 0, {849, 1393}}, "f-f"},
		-- Azuremyst boat to Auberdine
		{0, 0.293, 0.283, nil, "boat", "Alliance", nil, {1, 0, {844, 1314}}, "a-e"},
		-- Thunder Bluff zeppelin to Durotar
		{0, 0.451 ,0.566, nil, "zepp", "Horde", nil, {1, 0, {1, "Durotar"}}, "tb-d"},
		-- Durotar zeppelins to Thunder Bluff & Warsong Hold
		{0, 0.572 ,0.475, nil, "zepp", "Horde", nil, {{1, 0, {1, "ThunderBluff"}}, {4, 0, {1264, 4131}}}, {"tb-d", "d-wh"}},
	},

	-- -------------------------------------------------------------------------
	[2] = { -- Eastern Kingdoms
	-- -------------------------------------------------------------------------

		-- Dungeons
		{"SearingGorge", 0.387, 0.833, {1676, 5905}, "dungeon", "52-60", 2, "dropdown"},
		{"BurningSteppes", 0.328, 0.365, {1676, 5905}, "dungeon", "52-60", 2, "dropdown"},
		{"Westfall", 0.423, 0.726, {1676, 5941}, "dungeon", "17-26", 7},
		{"DunMorogh", 0.178, 0.392, 14, "dungeon", "29-38", 9},
		{"DunMorogh", 0.216, 0.30, {14, L["Workshop Entrance"]}, "dungeon", "29-38", 9},
		{"BurningSteppes", 0.32, 0.39, 32, "dungeon", "55-60", 3, "dropdown"},
		{"SearingGorge", 0.379, 0.858, 32, "dungeon", "55-60", 3, "dropdown"},
		{"Tirisfal", 0.87, 0.325, 163, "dungeon", "32-42", 17},
		{"Tirisfal", 0.862, 0.295, 164, "dungeon", "35-45", 16},
		{"Tirisfal", 0.839, 0.283, 18, "dungeon", "26-36", 18},
		{"Tirisfal", 0.85, 0.335, 165, "dungeon", "29-39", 19},
		{"WesternPlaguelands", 0.69, 0.729, 2, "dungeon", "58-60", 20},
		{"Silverpine", 0.448, 0.678, 8, "dungeon", "22-30", 21},
		{"Stormwind", 0.508, 0.67, {1676, 5943}, "dungeon", "24-32", 22},
		{"EasternPlaguelands", 0.273, 0.122, {1283, 3957}, "dungeon", "58-60", 23},
		{"EasternPlaguelands", 0.437, 0.175, {1283, 3957, L["Back Gate"]}, "dungeon", "58-60", 23},
		{"SwampOfSorrows", 0.703, 0.55, {1676, 5944}, "dungeon", "50-60", 24},
		{"Badlands", 0.429, 0.13, 22, "dungeon", "41-51", 27},
		{"Badlands", 0.657, 0.438, {22, L["Back Entrance"]}, "dungeon", "41-51", 27},
		{"BurningSteppes", 0.312, 0.365, 44, "dungeon", "55-60", 4, "dropdown"},
		{"SearingGorge", 0.371, 0.833, 44, "dungeon", "55-60", 4, "dropdown"},
		{"Sunwell", 0.612, 0.309, 198, "dungeon", "70", 14},
		-- Raids
		{"SearingGorge", 0.332, 0.833, 50, "raid", "60", 5, "dropdown"},
		{"BurningSteppes", 0.273, 0.363, 50, "raid", "60", 5, "dropdown"},
		{"SearingGorge", 0.332, 0.86, 48, "raid", "60", 6, "dropdown"},
		{"BurningSteppes", 0.273, 0.39, 48, "raid", "60", 6, "dropdown"},
		{"Stranglethorn", 0.53, 0.172, 42, "raid", "60", 30},
		{"Ghostlands", 0.78, 0.64, 197, "raid", "70", 29},
		{"Sunwell", 0.443, 0.456, {1286, 4022}, "raid", "70", 26},
		{"DeadwindPass", 0.469, 0.747, 175, "raid", "70", 12},
		{"DeadwindPass", 0.467, 0.708, {175, L["Side Entrance"]}, "raid", "70", 12},
		-- World Bosses
		{"Duskwood", 0.465, 0.357, {L["Emerald Dragon"], {778, 1166}}, "worldboss", "60", nil},
		{"Hinterlands", 0.632, 0.217, {L["Emerald Dragon"], {773, 1124}}, "worldboss", "60", nil},
		-- Transport
		{"Stormwind", 0.677, 0.325, nil, "tram", "Alliance", nil, {2, "Ironforge"}},
		{"Ironforge", 0.762, 0.511, nil, "tram", "Alliance", nil, {2, "Stormwind", {150, 5275}}},
		{"Wetlands", 0.051, 0.634, nil, "boat", "Alliance", nil, {1, "Dustwallow", {850, 1361}}},
		{"Wetlands", 0.046, 0.572, nil, "boat", "Alliance", nil, {4, "HowlingFjord", L["Valgarde"]}},
		{"Stranglethorn", 0.257, 0.73, nil, "boat", "Neutral", nil, {1, "Barrens", {750, 929}}},
		{"Tirisfal", 0.606, 0.583, nil, "zepp", "Horde", nil, {{1, "Durotar"}, {2, "Stranglethorn", L["Grom'gol"]}, {4, "HowlingFjord", {1263, 4140}, "\n"}}},
		{"Stranglethorn", 0.312, 0.298, nil, "zepp", "Horde", nil, {{2, "Tirisfal"}, {1, "Durotar"}}},
		{"Stormwind", 0.216, 0.562, nil, "boat", "Alliance", nil, {1, "Darkshore", {844, 1314}}},
		{"Stormwind", 0.172, 0.251, nil, "boat", "Alliance", nil, {4, "BoreanTundra", {1264, 4132}}},
		-- Portals
		{"SilvermoonCity", 0.495, 0.148, {L["Silvermoon to Ruins of Lordaeron"], L["Orb of Translocation"]}, "portal", "Horde", nil, {2, "Undercity", {699, 610}}},
		{"SilvermoonCity", 0.583, 0.21, nil, "portal", "Horde", nil, {2, "BlastedLands"}},
		{"Undercity", 0.595, 0.111, {L["Ruins of Lordaeron to Silvermoon"], L["Orb of Translocation"]}, "portal", "Horde", nil, {2, "SilvermoonCity"}},
		{"Undercity", 0.852, 0.17, nil, "portal", "Horde", nil, {2, "BlastedLands"}},
		{"Stormwind", 0.490, 0.873, nil, "portal", "Alliance", nil, {2, "BlastedLands"}},
		{"Ironforge", 0.272, 0.07, nil, "portal", "Alliance", nil, {2, "BlastedLands"}},
		-- Continent map
		-- Dungeons
		{0, 0.424, 0.603, 14, "dungeon", "29-38", 9},
		{0, 0.524, 0.637, 22, "dungeon", "41-51", 27},
		{0, 0.542, 0.797, {1676, 5944}, "dungeon", "50-60", 24},
		{0, 0.509, 0.368, 2, "dungeon", "58-60", 20},
		{0, 0.408, 0.82, {1676, 5941}, "dungeon", "17-26", 7},
		{0, 0.478, 0.69, {775, 1145}, "dungeon", "52-60", nil, {{{1676, 5905}, "dungeon", "52-60", 2}, {32, "dungeon", "55-60", 3}, {44, "dungeon", "55-60", 4}, {48, "raid", "60", 6}, {50, "raid", "60", 5}}},
		{0, 0.465, 0.311, {1283, 3948}, "dungeon", "26-45", nil, {{18, "dungeon", "26-36", 18}, {165, "dungeon", "29-39", 19}, {163, "dungeon", "32-42", 17}, {164, "dungeon", "35-45", 16}}},
		{0, 0.408, 0.421, 8, "dungeon", "22-30", 21},
		{0, 0.529, 0.292, {1283, 3957}, "dungeon", "58-60", 23},
		{0, 0.427, 0.725, {1676, 5943}, "dungeon", "24-32", 22},
		-- Raids
		{0, 0.476, 0.851, 42, "raid", "60", 30},
		{0, 0.495, 0.821, 175, "raid", "70", 12},
		{0, 0.579, 0.247, 197, "raid", "70", 29},
		{0, 0.557, 0.052, 200, "raid", "70", nil, {{198, "dungeon", "70", 14}, {{1286, 4022}, "raid", "70", 26}}},
		-- World bosses
		{0, 0.544, 0.381, {L["Emerald Dragon"], {773, 1124}}, "worldboss", "60"},
		{0, 0.456, 0.8, {L["Emerald Dragon"], {778, 1166}}, "worldboss", "60"},
		-- Transport
		-- Menethil Harbor boats to Theramore Isle & Valgarde
		{0, 0.455, 0.549, nil, "boat", "Alliance", nil, {{1, 0, {850, 1361}}, {4, 0, L["Valgarde"]}}, {"t-m", "m-v"}},
		-- Grom'gol Base Camp zeppelins to Tirisfal Glades & Durotar
		{0, 0.428, 0.87, nil, "zepp", "Horde", nil, {{2, 0, {2, "Tirisfal"}}, {1, 0, {1, "Durotar"}}}, {"t-s", "d-s"}},
		-- Booty Bay boat to Ratchet
		{0, 0.418, 0.938, nil, "boat", "Neutral", nil, {1, 0, {750, 929}}, "r-b"},
		-- Tirisfal Glades zeppelins to Durotar, Grom'gol Base Camp & Vengeance Landing
		{0, 0.425, 0.328, nil, "zepp", "Horde", nil, {{nil, "zepp", "Horde", nil, {1, 0, {1, "Durotar"}}, "d-t"}, {nil, "zepp", "Horde", nil, {2, 0, L["Grom'gol"]}, "t-s"}, {nil, "zepp", "Horde", nil, {4, 0, {1263, 4140}, "\n"}, "t-v"}}},
		-- Deeprun Tram
		{0, 0.444, 0.724, nil, "tram", "Alliance", nil, {2, 0, {2, "Ironforge"}}, "s-i"},
		{0, 0.481, 0.587, nil, "tram", "Alliance", nil, {2, 0, {150, 5275}}, "s-i"},
		-- Stormwind Harbor boats to Auberdine & Valiance Keep
		{0, 0.416, 0.743, nil, "boat", "Alliance", nil, {{1, 0, {844, 1314}}, {4, 0, {1264, 4132}}}, {"a-s", "s-v"}},
	},

	-- -------------------------------------------------------------------------
	[3] = { -- Outland
	-- -------------------------------------------------------------------------
		-- Dungeons
		{"Hellfire", 0.48, 0.535, 136, "dungeon", "60-62", 16},
		{"Hellfire", 0.46, 0.51, {1284, 3965}, "dungeon", "60-62", 18},
		{"Hellfire", 0.48, 0.51, {1284, 3975}, "dungeon", "69-70", 19},
		{"Zangarmarsh", 0.523, 0.386, L["The Underbog"], "dungeon", "62-64", 13},
		{"Zangarmarsh", 0.475, 0.41, {1284, 3966}, "dungeon", "63-65", 11},
		{"Zangarmarsh", 0.483, 0.386, 147, "dungeon", "64-66", 12},
		{"TerokkarForest", 0.396, 0.602, 148, "dungeon", "64-66", 3},
		{"TerokkarForest", 0.361, 0.656, 149, "dungeon", "65-67", 2},
		{"TerokkarForest", 0.432, 0.656, 150, "dungeon", "67-69", 4},
		{"TerokkarForest", 0.396, 0.71, 151, "dungeon", "69-70", 5},
		{"Netherstorm", 0.745, 0.577, 174, "dungeon", "70", 20},
		{"Netherstorm", 0.717, 0.55, 173, "dungeon", "70", 21},
		{"Netherstorm", 0.706, 0.698, 172, "dungeon", "70", 23},
		-- Raids
		{"Hellfire", 0.46, 0.535, 176, "raid", "70", 17},
		{"Zangarmarsh", 0.503, 0.386, 194, "raid", "70", 10},
		{"BladesEdgeMountains", 0.693, 0.237, 177, "raid", "70", 14},
		{"Netherstorm", 0.737, 0.637, L["The Eye"], "raid", "70", 22},
		{"ShadowmoonValley", 0.711, 0.464, 196, "raid", "70", 6},
		-- World Bosses
		{"Hellfire", 0.633, 0.156, L["Doom Lord Kazzak"], "worldboss", "70", nil},
		{"ShadowmoonValley", 0.729, 0.44, L["Doomwalker"], "worldboss", "70", nil},
		-- Portals
		{"Hellfire", 0.886, 0.528, nil, "portal", "Alliance", nil, {2, "Stormwind", {150, 5275}}},
		{"Hellfire", 0.886, 0.477, nil, "portal", "Horde", nil, {1, "Ogrimmar"}},
		{"ShattrathCity", 0.597, 0.466, nil, "portal", "Alliance", nil, {1, "TheExodar", {1678, 9220}}},
		{"ShattrathCity", 0.591, 0.483, {350, 4999}, "portal", "Horde", nil, {2, "SilvermoonCity"}},
		{"ShattrathCity", 0.558, 0.367, nil, "portal", "Alliance", nil, {{1, "Darnassis"}, {2, "Stormwind", {150, 5275}}, {2, "Ironforge"}}},
		{"ShattrathCity", 0.522, 0.529, nil, "portal", "Horde", nil, {{1, "ThunderBluff"}, {1, "Ogrimmar"}, {2, "Undercity"}}},
		{"ShattrathCity", 0.486, 0.42, nil, "portal", "Neutral", nil, {2, "Sunwell"}},
		-- Continent map
		-- Dungeons
		{0, 0.566, 0.537, {862, 1608}, "dungeon", "60-70", nil, {{136, "dungeon", "60-62", 16}, {{1284, 3965}, "dungeon", "60-62", 18}, {{1284, 3975}, "dungeon", "69-70", 19}, {176, "raid", "70", 17}}},
		{0, 0.346, 0.452, L["Coilfang Reservoir"], "dungeon", "62-70", nil, {{L["The Underbog"], "dungeon", "62-64", 13}, {{1284, 3966}, "dungeon", "63-65", 11}, {147, "dungeon", "64-66", 12}, {194, "raid", "70", 10}}},
		{0, 0.461, 0.79, L["Auchindoun"], "dungeon", "64-70", nil, {{148, "dungeon", "64-66", 3}, {149, "dungeon", "65-67", 2}, {150, "dungeon", "67-69", 4}, {151, "dungeon", "69-70", 5}}},
		{0, 0.665, 0.235, {1286, 4020}, "dungeon", "64-70", nil, {{174, "dungeon", "70", 20}, {173, "dungeon", "70", 21}, {172, "dungeon", "70", 23}, {L["The Eye"], "raid", "70", 22}}},
		-- Raids
		{0, 0.453, 0.195, 177, "raid", "70", 14},
		{0, 0.726, 0.83, 196, "raid", "70", 6},
		-- World Bosses
		{0, 0.614, 0.419, L["Doom Lord Kazzak"], "worldboss", "70", nil},
		{0, 0.733, 0.805, L["Doomwalker"], "worldboss", "70", nil},
	},

	-- -------------------------------------------------------------------------
	[4] = { -- Northrend
	-- -------------------------------------------------------------------------

		-- Dungeons
		{"BoreanTundra", 0.254, 0.267, 225, "dungeon", "71-73", 17},
		{"BoreanTundra", 0.296, 0.267, 206, "dungeon", "80", 18},
		{"HowlingFjord", 0.587, 0.502, 202, "dungeon", "70-72", 26},
		{"HowlingFjord", 0.573, 0.467, 203, "dungeon", "80", 27},
		{"GrizzlyHills", 0.177, 0.266, 214, "dungeon", "74-76", 7, "dropdown"},
		{"Dragonblight", 0.252, 0.531, {204, L["Inside The Pit of Narjun"]}, "dungeon", "72-74", 2},
		{"Dragonblight", 0.288, 0.531, {218, L["Inside The Pit of Narjun"]}, "dungeon", "73-75", 1},
		{"ZulDrak", 0.270, 0.87, 214, "dungeon", "74-76", 7, "dropdown"},
		{"ZulDrak", 0.761, 0.21, {216, L["Cave of Mam'toth"]}, "dungeon", "76-78", 11},
		{"ZulDrak", 0.813, 0.291, {216, L["Den of Sseratus"]}, "dungeon", "76-78", 11},
		{"TheStormPeaks", 0.395, 0.269, 208, "dungeon", "77-79", 25},
		{"TheStormPeaks", 0.454, 0.213, 207, "dungeon", "80", 24},
		{"IcecrownGlacier", 0.742, 0.203, 245, "dungeon", "75-80", 5},
		{"IcecrownGlacier", 0.564, 0.873, 251, "dungeon", "80", 10},
		{"IcecrownGlacier", 0.559, 0.945, 253, "dungeon", "80", 9},
		{"IcecrownGlacier", 0.586, 0.906, 255, "dungeon", "80", 8},
		{"Dalaran", 0.7, 0.725, {1288, 4046}, "dungeon", "75-77", 29},
		-- Raids
		{"BoreanTundra", 0.275, 0.267, 223, "raid", "80", 16},
		{"Dragonblight", 0.885, 0.447, 159, "raid", "80", 15},
		{"Dragonblight", 0.600, 0.57, 224, "raid", "80", 3},
		{"Dragonblight", 0.622, 0.563, L["The Ruby Sanctum"], "raid", "80", 4},
		{"TheStormPeaks", 0.416, 0.177, 243, "raid", "80", 19},
		{"LakeWintergrasp", 0.5, 0.116, 239, "raid", "80", 28},
		{"IcecrownGlacier", 0.752, 0.218, 246, "raid", "80", 6},
		{"IcecrownGlacier", 0.538, 0.87, 279, "raid", "80", 12},
		-- Transport
		{"BoreanTundra", 0.605, 0.715, nil, "boat", "Alliance", nil, {2, "Stormwind", {388, 5030, 11}}},
		{"BoreanTundra", 0.790, 0.541, nil, "boat", "Neutral", nil, {4, "Dragonblight", L["Moa'ki Harbor"]}},
		{"BoreanTundra", 0.417, 0.551, nil, "zepp", "Horde", nil, {1, "Durotar"}},
		{"HowlingFjord", 0.616, 0.627, nil, "boat", "Alliance", nil, {2, "Wetlands", {841, 1262}}},
		{"HowlingFjord", 0.228, 0.583, nil, "boat", "Neutral", nil, {4, "Dragonblight", L["Moa'ki Harbor"]}},
		{"HowlingFjord", 0.781, 0.3, nil, "zepp", "Horde", nil, {2, "Tirisfal"}},
		{"Dragonblight", 0.501, 0.797, nil, "boat", "Neutral", nil, {4, "HowlingFjord", {1263, 4136}}},
		{"Dragonblight", 0.476, 0.797, nil, "boat", "Neutral", nil, {4, "BoreanTundra", L["Unu'pe"]}},
		-- Portals
		{"LakeWintergrasp", 0.488, 0.154, nil, "portal", "Neutral", nil, {4, "Dalaran", L["The Violet Citadel"], "nopulse"}},
		{"Dalaran", 0.395, 0.64, nil, "portal", "Alliance", nil, {{2, 0, {150, 5275}}, {2, "Ironforge"}, {1, "Darnassis", "\n"}, {1, 0, {1678, 9220}}, {3, "ShattrathCity", L["Shattrath"]}}},
		{"Dalaran", 0.331, 0.695, nil, "portal", "Alliance", nil, {4, "LakeWintergrasp", nil, "nopulse"}},
		{"Dalaran", 0.582, 0.226, nil, "portal", "Horde", nil, {4, "LakeWintergrasp", nil, "nopulse"}},
		{"Dalaran", 0.585, 0.292, nil, "portal", "Horde", nil, {{1, "Ogrimmar"}, {2, "Undercity"}, {3, "ShattrathCity", L["Shattrath"], "\n"}, {1, "ThunderBluff"}, {2, "SilvermoonCity", L["Silvermoon"]}}},
		{"Dalaran", 0.262, 0.437, nil, "portal", "Neutral", nil, {4, "Dalaran", L["The Purple Parlor"]}},
		{"Dalaran", 0.223, 0.397, nil, "portal", "Neutral", nil, {4, "Dalaran", L["The Violet Citadel"]}},
		{"Dalaran", 0.255, 0.515, nil, "portal", "Neutral", nil, {1, "Tanaris", {851, 1428}}},
		-- Continent map
		-- Dungeons
		{0, 0.805, 0.776, 202, "dungeon", "70-80", nil, {{202, "dungeon", "70-72", 26}, {203, "dungeon", "80", 27}}},
		{0, 0.121, 0.563, 225, "dungeon", "71-80", nil, {{225, "dungeon", "71-73", 17}, {206, "dungeon", "80", 18}, {223, "raid", "80", 16}}},
		{0, 0.40, 0.576, 204, "dungeon", "72-75", nil, {{204, "dungeon", "72-74", 2}, {218, "dungeon", "73-75", 1}}},
		{0, 0.633, 0.50, 214, "dungeon", "74-76", 7},
		{0, 0.774, 0.317, 216, "dungeon", "76-78", 11},
		{0, 0.475, 0.178, L["Crusaders' Coliseum"], "dungeon", "75-80", nil, {{245, "dungeon", "75-80", 5}, {246, "raid", "80", 6}}},
		{0, 0.496, 0.405, {1288, 4046}, "dungeon", "75-77", 29},
		-- Raids
		{0, 0.503, 0.557, L["Chamber of the Aspects"], "raid", "80", nil, {{224, "raid", "80", 3}, {L["The Ruby Sanctum"], "raid", "80", 4}}},
		{0, 0.591, 0.585, 159, "raid", "80", 15},
		{0, 0.359, 0.432, 239, "raid", "80", 28},
		{0, 0.591, 0.154, 243, "raid", "77-80", nil, {{208, "dungeon", "77-79", 25}, {207, "dungeon", "80", 24}, {243, "raid", "80", 19}}},
		{0, 0.384, 0.381, 279, "raid", "75-80", nil, {{251, "dungeon", "80", 10}, {253, "dungeon", "80", 9}, {255, "dungeon", "80", 8}, {279, "raid", "80", 12}}},
		-- Transport
		-- Valiance Keep boat to Stormwind Harbor
		{0, 0.237, 0.706, nil, "boat", "Alliance", nil, {2, 0, {388, 5030, 11}}, "s-v"},
		-- Unu'pe boat to Moa'ki Harbor
		{0, 0.299, 0.66, nil, "boat", "Neutral", nil, {4, 0, L["Moa'ki Harbor"]}, "u-m"},
		-- Warsong Hold zeppelin to Durotar
		{0, 0.184, 0.658, nil, "zepp", "Horde", nil, {1, 0, {1, "Durotar"}}, "d-wh"},
		-- Valgarde boat to Menethil Harbor
		{0, 0.81, 0.845, nil, "boat", "Alliance", nil, {2, 0, {841, 1262}}, "m-v"},
		-- Kamagua boat to Moa'ki Harbor
		{0, 0.67, 0.83, nil, "boat", "Neutral", nil, {4, 0, L["Moa'ki Harbor"]}, "k-m"},
		-- Vengeance Landing zeppelin to Tirisfal Glades
		{0, 0.88, 0.73, nil, "zepp", "Horde", nil, {2, 0, {2, "Tirisfal"}}, "t-v"},
		-- Moa'ki Harbor boats to Unu'pe & Kamagua
		{0, 0.47, 0.686, nil, "boat", "Neutral", nil, {{4, 0, L["Unu'pe"]}, {4, 0, {1263, 4136}}}, {"u-m", "k-m"}},
	},
}

-- ============================================================================
-- WDM
-- ============================================================================
-- Extra rows for the entrance maps added by WDM (WoW Dungeon Maps) and its two
-- client patches. They are only loaded when WDM is enabled, in addition to all
-- the rows above. "nolist" keeps these second entrances out of Find Marker.
MMM_WdmPoints = {
	[1] = {
		{"MaraudonOutside22_", 0.581, 0.324, {1283, 3951, L["The Wicked Grotto"]}, "dungeon", "46-55", 14, "nolist"},
		{"MaraudonOutside21_", 0.788, 0.63, {1283, 3951, L["Foulspore Cavern"]}, "dungeon", "46-55", 14, "nolist"},
		{"Ogrimmar1_", 0.703, 0.492, 4, "dungeon", "13-18", 17, "nolist"},
		{"WailingCavernsBarrens20_", 0.549, 0.669, 1, "dungeon", "17-24", 20, "nolist"},
		{"CavernsofTime18_", 0.264, 0.328, L["Old Hillsbrad Foothills"], "dungeon", "66-70", 7, "nolist"},
		{"CavernsofTime18_", 0.344, 0.85, 171, "dungeon", "68-70", 8, "nolist"},
		{"CavernsofTime18_", 0.604, 0.828, 209, "dungeon", "75-80", 9, "nolist"},
		{"CavernsofTime18_", 0.396, 0.169, L["Hyjal Summit"], "raid", "70", 6, "nolist"},
	},
	[2] = {
		{"BlackrockMountain14_", 0.817, 0.436, 32, "dungeon", "55-60", 3, "nolist"},
		{"BlackrockMountain14_", 0.79, 0.334, 44, "dungeon", "55-60", 4, "nolist"},
		{"BlackrockMountain14_", 0.64, 0.715, 50, "raid", "60", 5, "nolist"},
		{"BlackrockMountain16_", 0.538, 0.814, 48, "raid", "60", 6, "nolist"},
		{"BlackrockMountain16_", 0.393, 0.181, {1676, 5905}, "dungeon", "52-60", 2, "nolist"},
		{"DeadminesWestfall17_", 0.251, 0.51, {1676, 5941}, "dungeon", "17-26", 7, "nolist"},
		{"GnomereganEntrance10_", 0.191, 0.856, 14, "dungeon", "29-38", 9, "nolist"},
		{"GnomereganEntrance10_", 0.405, 0.207, {14, L["Workshop Entrance"]}, "dungeon", "29-38", 9, "nolist"},
		{"ScarletMonasteryEntrance13_", 0.848, 0.437, 163, "dungeon", "32-42", 17, "nolist"},
		{"ScarletMonasteryEntrance13_", 0.803, 0.271, 164, "dungeon", "35-45", 16, "nolist"},
		{"ScarletMonasteryEntrance13_", 0.683, 0.211, 18, "dungeon", "26-36", 18, "nolist"},
		{"ScarletMonasteryEntrance13_", 0.793, 0.603, 165, "dungeon", "29-39", 19, "nolist"},
		{"Uldaman18_", 0.368, 0.283, 22, "dungeon", "41-51", 27, "nolist"},
	},
}
