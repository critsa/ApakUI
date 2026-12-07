--[[ Paths and default settings of the Minimap module. --]]

local _, ns = ...

local MEDIA = [[Interface\AddOns\ApakUI_Minimap\Media\]]

ns.Media = {
	Borders = MEDIA .. 'Borders', -- the four borders (see Atlas.lua)
	Parts = MEDIA .. 'Parts',     -- the header, tracking, calendar, mail, zoom and group finder pictures
	HallRing = MEDIA .. 'HallRing', -- the Order Hall button's thin silver ring
	Eye = MEDIA .. 'EyeSheet',    -- the animated eye of the group finder (8 x 8 frames)
	Mask = MEDIA .. 'Mask_',      -- + circle / circle_c / square / square_c: where the map shows
	Corner = MEDIA .. 'Corner',   -- a black quarter disc (top left corner): the rounded corners of the icon grabber's bar
}

ns.Defaults = {
	shape = 'circle',    -- circle or square
	cardinals = true,    -- the arrows at north, south, east and west
	border = true,       -- the metal border (off: only the shape)
	size = 200,          -- the shape's width, in px
	-- Where it is: anchored to the screen (or to an action bar: main, bl, br, right, left, stance), a point (nine) and
	-- an offset. The default is the top right corner of the screen, offset 0 / 0.
	anchor = 'screen', relative = 'TOPRIGHT', x = 0, y = 0,
	-- The game's own buffs and debuffs of your character (Auras.lua): beside the map by default, the buffs at its top,
	-- the debuffs at its bottom. Anchored to the minimap (a place) or the screen (a point), with an offset.
	buffMove = true, buffAnchor = 'minimap', buffPlace = 'left-top', buffRelative = 'TOPRIGHT', buffX = 0, buffY = 0,
	buffScale = 100, buffGap = 5,       -- % of the game's size; px between the icons
	debuffMove = true, debuffAnchor = 'minimap', debuffPlace = 'left-bottom', debuffRelative = 'TOPRIGHT', debuffX = 0, debuffY = 0,
	debuffScale = 100, debuffGap = 5,
	-- What is dressed (each can be off: the game's own then stays).
	parts = true, header = true, tracking = true, calendar = true, clock = true, mail = true, zoom = true, lfg = true,
	difficulty = true, orderHall = true,
	-- The world map (WorldMap.lua, FogOfWar.lua): each can be turned on in Map & Minimap > World map.
	worldMapFog = true, worldMapCoords = true, worldMapQuests = true, worldMapSize = 18,
	headerGap = 0,       -- px between the map's border and the zone header row (0: the border reaches it). The row holds the
	                     -- search (tracking) button, the zone name and the calendar, side by side (the new reference)
	-- The objectives window (Objectives.lua): only its place: left of the map under the debuffs by default, or offset.
	objMove = true, objX = 0, objY = 0,
	-- The vehicle seat indicator (the seat picture shown inside a vehicle; Objectives.lua): under the map and its button bar,
	-- by default. vehX / vehY = offset (px) of its top right corner from the map's bottom right corner (negative Y = down).
	vehMove = true, vehX = 0, vehY = -170,
	apakButton = true, buttonAngle = 215, -- the ApakUI button that opens /apaui (Button.lua), and where it sits on the ring
	grabber = true, grabberWidth = 0, grabberSize = 26, grabberFill = 'left', grabberThen = 'down', grabberX = 0, grabberY = 0, grabberAlpha = 100, grabberPad = 5, grabberGap = 4, grabberRadius = 6, -- the icon grabber (pad: icons to the bar's edge; gap: between the buttons; radius: the bar's rounded corners, px) (width 0: as wide as the header; fill 'left' = a row fills from the right to the left)
	grabberIgnore = {},  -- name -> true: buttons that stay where they are
}

-- The owner's own setup (character Aggroapaki, 21 Nov 2026) is the default: only what differs from the values above.
-- (Applied by ApakUI.Overlay; the simulator sets APAKUI_PLAIN_DEFAULTS to test the base defaults.)
local OWNER = { debuffGap = 1, debuffScale = 200 }
ApakUI.Overlay(ns.Defaults, OWNER)

-- What is dressed round the map (parts, header, tracking, calendar, clock, mail, zoom, lfg, difficulty, orderHall) is
-- read once, when the game loads: dressing changes the game's own buttons (sizes, places, pictures, fonts), which cannot
-- be undone cleanly while the game runs, so turning one on or off takes a /reload (nothing is half undone meanwhile).
local frozen = {}
function ns.Flag(key)
	if frozen[key] == nil then
		frozen[key] = ns.db.parts ~= false -- (one switch for everything that is dressed: Enable this module)
	end
	return frozen[key]
end
function ns.ResetFlags() -- (for the simulator: a new load of the game)
	frozen = {}
end
