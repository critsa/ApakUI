--[[ Settings and media of the Progress Bars module.

Two bars, like the game's own bars they replace: "exp" (experience, reputation and honor in turns) and "artifact"
(artifact power). In "one bar" mode the exp bar also takes the artifact power and the second bar goes away.
Every number of a bar is in screen px (the bar's own scale only changes its size). --]]

local _, ns = ...

local function BarDefaults(y)
	return {
		point = 'TOP', x = 0, y = y or 0,       -- the bar's own point on the same point of the screen, and the offset
		scale = 1, opacity = 1, fade = 1,       -- fade: how much of the opacity stays while the mouse is not over it
		width = 1024, height = 12,              -- the area of the bar, without the padding
		segments = 20, spacing = 1, padding = 2, -- 1 segment = one plain bar
		texture = 'Blizzard', font = 'Friz Quadrata TT',
		display = { label = true, value = true, max = true, bonus = true, remaining = false, percent = false },
		alwaysText = true, compress = false,
		auto = false,                            -- switch to the mode that is active (honor in a battleground, ...)
		mode = nil,                              -- the mode shown while "auto" is off
	}
end

ns.Defaults = {
	oneBar = false,
	hideGame = true, -- the game's own bars (experience, reputation, honor, artifact) are hidden
	colors = {
		xp = { r = 0.58, g = 0, b = 0.55, a = 1 },
		xpBonus = { r = 0, g = 0.39, b = 0.88, a = 1 },
		honor = { r = 1, g = 0.24, b = 0, a = 1 },
		honorBonus = { r = 1, g = 0.71, b = 0, a = 1 },
		artifact = { r = 1, g = 0.75, b = 0.45, a = 0.81 },
	},
	bars = { exp = BarDefaults(0), artifact = BarDefaults(-16) },
}

-- The owner's own setup (character Aggroapaki, 21 Nov 2026) is the default: only what differs from the values above.
-- (Applied by ApakUI.Overlay; the simulator sets APAKUI_PLAIN_DEFAULTS to test the base defaults.)
local OWNER = {
	bars = {
		exp = { compress = true, spacing = 2, width = 600, x = -865, y = -1184 },
		artifact = { compress = true, spacing = 2, width = 600, x = 820, y = -1184 },
	},
}
ApakUI.Overlay(ns.Defaults, OWNER)

-- Fonts and textures ---------------------------------------------------------------
-- The game's own, plus anything LibSharedMedia has when another addon provides it. Settings keep the NAME.
local BUILTIN = {
	font = {
		{ 'Friz Quadrata TT', [[Fonts\FRIZQT__.TTF]] },
		{ 'Arial Narrow', [[Fonts\ARIALN.TTF]] },
		{ 'Morpheus', [[Fonts\MORPHEUS.TTF]] },
		{ 'Skurri', [[Fonts\SKURRI.TTF]] },
	},
	statusbar = {
		{ 'Blizzard', [[Interface\TargetingFrame\UI-StatusBar]] },
		{ 'ApakUI Flat', [[Interface\Buttons\WHITE8X8]] },
		{ 'Blizzard Raid Bar', [[Interface\RaidFrame\Raid-Bar-Hp-Fill]] },
		{ 'Blizzard Character Skills Bar', [[Interface\PaperDollInfoFrame\UI-Character-Skills-Bar]] },
	},
}

local function LSM()
	return LibStub and LibStub('LibSharedMedia-3.0', true)
end

--- File of a font ('font') or bar texture ('statusbar') name; the first built-in one when it is unknown.
function ns.MediaPath(kind, name)
	for _, entry in ipairs(BUILTIN[kind]) do
		if entry[1] == name then
			return entry[2]
		end
	end
	local lsm = LSM()
	if lsm and lsm:IsValid(kind, name) then
		return lsm:Fetch(kind, name, true) or BUILTIN[kind][1][2]
	end
	return BUILTIN[kind][1][2]
end

--- Every available name, the built-in ones first.
function ns.MediaList(kind)
	local list, seen = {}, {}
	for _, entry in ipairs(BUILTIN[kind]) do
		list[#list + 1] = entry[1]
		seen[entry[1]] = true
	end
	local lsm = LSM()
	if lsm then
		for _, name in ipairs(lsm:List(kind)) do
			if not seen[name] then
				list[#list + 1] = name
				seen[name] = true
			end
		end
	end
	return list
end
