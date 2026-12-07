--[[ Paths, mockup measurements and default settings. --]]

local _, ns = ...

local MEDIA = [[Interface\AddOns\ApakUI_UnitFrames\Media\]]
local PORTRAITS = [[Interface\AddOns\ApakUI_Portraits\Media\]]

ns.Media = {
	Corner = MEDIA .. 'Corner',           -- white corner shape that rounds the ends of the bars (make_corner.py)
	Mask = MEDIA .. 'Mask_',               -- + TL / TR / BL / BR: mask textures that cut a bar's corner (make_masks.py)
	Ring = MEDIA .. 'Ring',               -- 16 white quarter rings (radius 1..16 px, 1 px line): corners of the 1 px borders (make_ring.py)
	Round = MEDIA .. 'Round',             -- white filled quarter disc: the rounded corners of the plain panel (make_round.py)
	Frames = MEDIA .. 'Frames',           -- the new flat frames: white pieces the game colours (AtlasFrames.lua)
	Special = MEDIA .. 'Special',
	Indicators = MEDIA .. 'Indicators',
	Glow = MEDIA .. 'Glow',
	Shape = MEDIA .. 'Shape',             -- + _c / _d / _dm: white circle / droplet / mirrored droplet
	-- The class / spec icon art is in its own optional addon, ApakUI_Portraits; without it the frames
	-- use the game's own class icons (ns.ApplyIcon).
	Icons = PORTRAITS .. [[Icons\]],           -- the class icons (square, circle): the default class icons
	Flat = PORTRAITS .. [[Flat\]],             -- "Flat Style" class icons
	Cartoon = PORTRAITS .. [[Cartoon\]],       -- "Flat Cartoonish" class and spec icons
	Font = [[Fonts\FRIZQT__.TTF]], -- the game's own font (Friz Quadrata TT)
}

-- Fonts and bar textures --------------------------------------------------------
-- Built-in choices (all in the 7.3.5 client, names as LibSharedMedia uses them),
-- plus anything a SharedMedia addon registers (fonts and textures alike).
-- Settings store the NAME, which is looked up when used, so media from addons
-- that load later still works. The first entry is the default and the fallback.
local BUILTIN = {
	font = {
		{ 'Friz Quadrata TT', [[Fonts\FRIZQT__.TTF]] },
		{ 'Arial Narrow', [[Fonts\ARIALN.TTF]] },
		{ 'Morpheus', [[Fonts\MORPHEUS.TTF]] },
		{ 'Skurri', [[Fonts\SKURRI.TTF]] },
	},
	statusbar = {
		{ 'ApakUI Flat', [[Interface\Buttons\WHITE8X8]] },
		{ 'Blizzard', [[Interface\TargetingFrame\UI-StatusBar]] },
		{ 'Blizzard Raid Bar', [[Interface\RaidFrame\Raid-Bar-Hp-Fill]] },
		{ 'Blizzard Character Skills Bar', [[Interface\PaperDollInfoFrame\UI-Character-Skills-Bar]] },
	},
}

--- File path of a class ('class', key = CLASS) or spec ('spec', key = spec id) icon in an
-- icon set: 'artwork' (the class art, default), 'flat' (Flat Style) or 'cartoon' (Flat
-- Cartoonish). Specs only exist as cartoon. `suffix`: '' square, '_c' circle,
-- '_d' / '_dm' droplets. Each frame has its own set (`portraitSet`).
-- Returns nil when the ApakUI_Portraits addon is not installed (or switched off).
function ns.IconPath(kind, key, suffix, set)
	if not ns.HasPortraitArt() then
		return nil
	end
	suffix = suffix or ''
	if kind == 'spec' then
		return ns.Media.Cartoon .. 'Spec_' .. key .. suffix
	end
	local dir = (set == 'cartoon' and ns.Media.Cartoon) or (set == 'flat' and ns.Media.Flat) or ns.Media.Icons
	return dir .. 'Class_' .. key .. suffix
end

--- Is the icon art installed? It is a data-only addon: the game loads it at login when it is there and enabled.
-- (Outside the game, e.g. the simulator, there is no IsAddOnLoaded: the art counts as installed.)
-- (Asked once: an addon is switched on or off at the character screen, never while playing. `ns.RecheckPortraitArt` is for tests.)
local hasArt
function ns.HasPortraitArt()
	if hasArt == nil then
		hasArt = not IsAddOnLoaded or (IsAddOnLoaded('ApakUI_Portraits') and true or false)
	end
	return hasArt
end
function ns.RecheckPortraitArt()
	hasArt = nil
end

-- A little of the edge of the game's icons is cut off, so a square icon sits better inside a ring or droplet.
local CLASS_CROP = 0.06
local SPEC_CROP = { 0.08, 0.92, 0.08, 0.92 }

--- Puts a class ('class', key = CLASS) or spec ('spec', key = spec id) icon on a texture: the art of the icon set when the
-- ApakUI_Portraits addon is there, otherwise the game's own icon (the class sheet of the character screen, the spec's own
-- icon). Saved settings are not touched: the set is only looked at here, so installing the art brings the style back.
-- The texture remembers what it shows, so asking again for the same icon costs nothing (no strings are made): the cells
-- ask on every flags event. `apakIcon` is cleared by whoever puts another picture on the texture (the 2D portrait).
function ns.ApplyIcon(texture, kind, key, suffix, set, fallbackClass)
	local art = ns.HasPortraitArt()
	if texture.apakIcon and texture.apakKind == kind and texture.apakKey == key and texture.apakSuffix == suffix
		and texture.apakSet == set and texture.apakArt == art then
		return
	end
	texture.apakKind, texture.apakKey, texture.apakSuffix, texture.apakSet, texture.apakArt = kind, key, suffix, set, art
	local path = ns.IconPath(kind, key, suffix, set)
	if path then
		texture.apakIcon = path
		texture:SetTexture(path)
		texture:SetTexCoord(0, 1, 0, 1)
		return
	end
	-- The game's own icons.
	texture.apakIcon = 'game'
	if kind == 'spec' then
		local icon = GetSpecializationInfoByID and select(4, GetSpecializationInfoByID(key))
		if icon then
			texture:SetTexture(icon)
			texture:SetTexCoord(unpack(SPEC_CROP))
			return
		end
		-- (no icon from the game for this spec: the caller's class icon instead)
		texture.apakIcon = nil
		if fallbackClass then
			return ns.ApplyIcon(texture, 'class', fallbackClass, suffix, set)
		end
		return
	end
	local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[key]
	texture:SetTexture([[Interface\GLUES\CHARACTERCREATE\UI-CHARACTERCREATE-CLASSES]])
	if coords then
		local left, right, top, bottom = unpack(coords)
		local gapX, gapY = (right - left) * CLASS_CROP, (bottom - top) * CLASS_CROP
		texture:SetTexCoord(left + gapX, right - gapX, top + gapY, bottom - gapY)
	else
		texture:SetTexCoord(0, 1, 0, 1)
	end
end

--- The class icon set of the group cells: the one the Player frame uses.
function ns.CellIconSet()
	local player = ns.db and ns.db.units and ns.db.units.player
	return player and player.portraitSet or 'artwork'
end

--- LibSharedMedia, if any installed addon provides it (we don't ship it).
function ns.LSM()
	return LibStub and LibStub('LibSharedMedia-3.0', true)
end

--- File path for a font ('font') or bar texture ('statusbar') name.
-- Unknown names (e.g. a SharedMedia addon was removed) fall back to the default.
function ns.MediaPath(kind, name)
	for _, entry in ipairs(BUILTIN[kind]) do
		if entry[1] == name then
			return entry[2]
		end
	end
	local lsm = ns.LSM()
	if lsm and lsm:IsValid(kind, name) then
		return lsm:Fetch(kind, name, true) or BUILTIN[kind][1][2]
	end
	return BUILTIN[kind][1][2]
end

--- Every available name: built-ins first, then SharedMedia's, alphabetically.
function ns.MediaList(kind)
	local list, seen = {}, {}
	for _, entry in ipairs(BUILTIN[kind]) do
		list[#list + 1] = entry[1]
		seen[entry[1]] = true
	end
	local lsm = ns.LSM()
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

--- Shares our flat texture with other addons that use SharedMedia.
-- (Our fonts are the game's own, which SharedMedia already has.)
function ns.RegisterMedia()
	local lsm = ns.LSM()
	if lsm then
		lsm:Register('statusbar', 'ApakUI Flat', BUILTIN.statusbar[1][2])
	end
end
ns.RegisterMedia()

-- Every frame, in the order of the /apaui list. Read by the options window.
-- category: heading in Enabled Units (as in SuF). parent: needs that frame
-- (pet → player, ToT → target). main: a big frame (portrait 80, power bar...).
-- playersOnly: never shows NPCs (no "NPC portrait" choice).
ns.UnitInfo = {
	{ key = 'player', label = 'Player', category = 'Player', main = true, playersOnly = true },
	{ key = 'pet', label = 'Pet', category = 'Player', parent = 'player' },
	{ key = 'target', label = 'Target', category = 'General', main = true },
	{ key = 'targettarget', label = 'Target of Target', category = 'General', parent = 'target' },
	{ key = 'focus', label = 'Focus', category = 'General', main = true },
	-- Boss frames (Frames 22, Unit Frames 4): one for each boss unit of an encounter; they share one set of settings.
	{ key = 'boss', label = 'Boss', category = 'General', main = true, boss = true },
	{ key = 'party', label = 'Party', category = 'Party', main = true, playersOnly = true, group = true, cell = true },
	-- Raid (page 4): bar-only cells with their own sizes and auras; changed on
	-- its own page only (not on Global).
	{ key = 'raid', label = 'Raid', category = 'Raid', playersOnly = true, group = true, raid = true },
}
for _, info in ipairs(ns.UnitInfo) do
	ns.UnitInfo[info.key] = info -- also by key: ns.UnitInfo.pet
end

-- Allowed ranges for the size options. The minimums keep the fixed border
-- corners from overlapping. Heights and widths are mockup pixels.
ns.Limits = {
	scale = { 0.25, 2, 0.01 },
	main = { width = { 120, 400 }, height = { 50, 140 } },
	small = { width = { 120, 400 }, height = { 50, 140 } }, -- Pet / ToT: the main frame, scaled down
	barGap = { 0, 8, 0.1 }, cornerRadius = { 0, 12, 0.5 }, powerHeight = { 6, 40 }, comboHeight = { 10, 40 }, specialHeight = { 10, 40 },
	bossHeight = { 12, 40 }, castHeight = { 12, 40 }, smallCastHeight = { 12, 40 },
	fontSize = { 8, 24 }, castScale = { 0.5, 2, 0.01 }, castWidth = { 100, 600 }, rangeAlpha = { 0.1, 1 }, nameLength = { 0, 30 }, barSpacing = { 0, 10 },
	auraPerLine = { 1, 16 }, auraLines = { 1, 5 }, auraPerColumn = { 1, 6 }, auraColumns = { 1, 12 }, auraGap = { 0, 40 }, auraMaxSize = { 0, 60 },
	auraSpacing = { 0, 10 },
	classIconScale = { 0.25, 3, 0.01 }, classIconOffset = { -60, 60 }, detachOffset = { -1000, 1000 }, castOffset = { -2000, 2000 }, markerScale = { 0.25, 3, 0.01 }, markerOffset = { -80, 80 },
	partySpacing = { 0, 30 }, partyBack = { 0, 20 },
	raid = { width = { 60, 300 }, height = { 30, 120 } },
	auraOffset = { 0, 12 }, raidPower = { 0, 20 }, raidSpacing = { 0, 20 }, raidGroupSpacing = { 0, 40 }, raidGroupsPerRow = { 1, 8 },
	raidAuraCount = { 0, 10 }, raidAuraSize = { 6, 30 },
}

-- Group frames (Frames 22, "Group frames"): a cell filled with the class colour. Three
-- kinds with their own measurements: party (160 x 72.7), raids of 6-20 (120 x 72.7)
-- and 21+ (100 x 52.7). Everything is mockup px at a cell 72.7 tall, and grows with
-- the cell's height. disc = the role / class circle in front of the name.
-- icons: 'row' (leader, looter side by side under the disc) or 'column'.
ns.RaidSize = {
	height = 72.7,
	title = 12,             -- "Group N" above each column
	titleColor = { 0xfb / 255, 0xb0 / 255, 0x3b / 255 },
	-- (Unit Frames 02, the new cell: the role badge top left with the crown and the bag over the top
	-- edge, the name big in the middle, buffs top right, debuffs bottom right. `role` = the role badge:
	-- centre x, y, scale, and the size of the class icon used when there is no role.)
	party = {
		ref = 72.7,
		disc = 13, discX = 2.9, discY = 2.9,
		name = 17, nameX = 22, nameY = 3,
		icons = { row = true, x = 8.2, y = 5.2, gap = 1.2 }, iconScale = { leader = 0.54, assist = 0.54, looter = 0.45, role = 0.6 },
		role = { x = 14, y = 15.5, scale = 0.53, size = 13 },
		aura = { perRow = 4, buffX = 0.1, debuffX = 0, bottom = 0, spacing = 0 },
		typeIcon = 16, typeX = 4, typeY = 3, marker = 36,
	},
	normal = {
		ref = 72.7,
		disc = 13, discX = 2.3, discY = 2.2,
		name = 15, nameX = 20, nameY = 3,
		icons = { row = true, x = 8.2, y = 5.2, gap = 1.2 }, iconScale = { leader = 0.54, assist = 0.54, looter = 0.45, role = 0.5 },
		role = { x = 14, y = 15.5, scale = 0.53, size = 13 },
		aura = { perRow = 4, buffX = 0.9, debuffX = 1.1, bottom = 1, spacing = 0 },
		typeIcon = 14, typeX = 3, typeY = 3, marker = 28,
	},
	large = {
		ref = 52.7,   -- (the 31+ cell is shorter: its measurements are for that height)
		disc = 9.4, discX = 2.3, discY = 2.2,
		name = 11, nameX = 20, nameY = 3,
		icons = { row = true, x = 6, y = 3.8, gap = 0.9 }, iconScale = { leader = 0.39, assist = 0.39, looter = 0.33, role = 0.4 },
		role = { x = 10, y = 11.2, scale = 0.38, size = 9.4 },
		aura = { perRow = 4, buffX = 1.1, debuffX = 1.1, bottom = 1, spacing = 0 },
		typeIcon = 12, typeX = 3, typeY = 3, marker = 22,
	},
}

-- All sizes are mockup pixels (Frames.vectorcraft 22, artboards Unit Frames 1-3).
-- A main frame is: a portrait frame (a square as tall as the frame, `height`),
-- and next to it the bars: a dark header on top and a border around health +
-- resource below it. `width` is the border's width. All of it keeps the
-- mockup's proportions at the default height (89.1).
ns.Size = {
	barHeight = 89.1,          -- the mockup's frame height: reference for everything that scales with `height`
	portraitInset = 3,         -- the portrait ring's thickness: the picture sits this far inside
	gap = -1.5,                -- bar border to portrait: they overlap a little
	barTop = 2.1, barBottom = 2.1,  -- the panel is centred on the portrait and 2.1 px shorter at each end (example 2)
	barRadius = 2.6, -- the rounded ends of the group cells' bars (Raid.lua)
	cornerRadius = 3, panelLine = 1, -- main frames (Unit Frames 03): default corner size, thickness of the panel's border line
	npCut = 18.1, panelHeader = 25.3, panelPad = 2.8, panelGap = 1.9, -- header zone, side/bottom padding, gap between health and resource
	header = 23.4, border = 19,     -- (old art; only kept until the cells are rebuilt)
	npHeader = 19, npBorder = 19.2, -- the same without a portrait
	inset = 1.5,               -- the border's thickness: bars sit this far inside it
	headerExtra = 11.5,        -- the header reaches this far under the portrait
	-- Circle portrait: its border has a slanted left side, reaching under the portrait.
	circle = { border = 20, health = 2.8, power = 16.4 },
	comboHeight = 20, specialHeight = 26, bossHeight = 24, castHeight = 26, castIcon = 20,
	iconRatio = 15 / 80, -- class/spec icons: 50x50 inside the 80 px frame, 15 px from each edge
}

-- "If portrait is disabled" (mockup Unit Frames 1-3). Mockup px from the bar's edges.
-- (The badges stand in a column; see PackBadges in Layout.lua.)
-- Role icons on page 3 are the exported role art at 62.5 % (tank 11.7 x 9.75).
ns.RoleScale = 0.625

-- The opening inside each border, measured from the exported art:
-- { left, right, top, bottom } from the edge of the piece. Fills sit exactly in
-- this opening so their square corners never poke past the rounded border.
ns.Hole = {
	-- Flat strips (special_frame / cast_frame): where the fill sits inside the piece, scaled to the 89 px frame.
	cast = { 1.7, 1.7, 1.7, 1.7 }, -- (the cast fill is as big as the whole panel: only the edge is outside it)
	castrect = { 1, 1, 1, 1 },   -- the boss cast bar: a plain 1 px rectangle
	special = { 5.7, 5.7, 5.3, 5.3 },
	bossbar = { 2, 2.5, 2, 2.5 },
	combo = { 2.5, 3, 2.5, 3 },
	casticon = { 0, 0, 0, 0 },
}

-- Colours sampled from the mockup.
ns.Color = {
	-- The flat frames (Unit Frames 02 sheets): the art is white, these colour it.
	-- Unit Frames 03 (Artboard-48.svg): panel #191919 (25, 25, 25), its line and the portrait ring #808080, mana blue #2979ff
	frameBorder = { 0x80 / 255, 0x80 / 255, 0x80 / 255 },
	frameBg = { 0x19 / 255, 0x19 / 255, 0x19 / 255 },
	portraitBorder = { 0x80 / 255, 0x80 / 255, 0x80 / 255 },
	cellBg = { 0x25 / 255, 0x25 / 255, 0x25 / 255 }, -- the solid square behind the party (#252525)
	aggroLine = { 1, 0, 0 },
	aggroGlow = { 1, 0, 0x61 / 255 },
	deadBar = { 0x86 / 255, 0x86 / 255, 0x86 / 255 },     -- dead / ghost: health bar
	deadPower = { 0x96 / 255, 0x96 / 255, 0x96 / 255 },   -- ... resource bar
	deadBorder = { 0x9c / 255, 0x9c / 255, 0x9c / 255 },  -- ... panel edge and portrait ring
	vehicleBorder = { 0xc3 / 255, 0xcc / 255, 0xd9 / 255 },
	missingHealth = { 0x40 / 255, 0x2b / 255, 0x3d / 255 },
	emptyPower = { 0, 0x18 / 255, 0x40 / 255 },
	mana = { 0x29 / 255, 0x79 / 255, 1 },
	-- Special bar. The mockup has no Astral Power colour, so it uses the game's.
	special = {
		-- (read off the artboard "Combos and Special Resource": Shadow magenta, Balance lime, Elemental / Enhancement cyan)
		INSANITY = { 0xe3 / 255, 0, 1 },
		LUNAR_POWER = { 0xe4 / 255, 1, 0x73 / 255 },
		MAELSTROM = { 0, 1, 0xfc / 255 },
	},
	boss = { 1, 0, 0x68 / 255 },
	bossBack = { 0x26 / 255, 0x05 / 255, 0x06 / 255 },
	debuffBorder = { 0, 0, 0 }, -- an icon of a debuff with no type: a plain black edge (user: it cannot be dispelled)
	aggro = { 0xed / 255, 0x1c / 255, 0x24 / 255 }, -- the mockup's aggro red
	buffBorder = { 0.22, 0.71, 0.29 },
	-- Debuff colours by type (Frames 22, "group frames debuffs"). A debuff with no
	-- type (physical, bleeds) has no colour: it colours no bar.
	debuffType = {
		Magic = { 0x71 / 255, 0xfb / 255, 1 },              -- cyan
		Curse = { 0xef / 255, 0x0c / 255, 0xe8 / 255 },     -- magenta
		Disease = { 1, 0xc6 / 255, 0x4c / 255 },            -- orange
		Poison = { 0xb5 / 255, 0xf6 / 255, 0x2a / 255 },    -- lime
	},
}
ns.Color.debuffType.none = ns.Color.debuffBorder
ns.SECONDARY = 0.2 -- every class's secondary colour is exactly 20 % of its primary
ns.BAR_BACK = 0.1 -- every bar's background (health, resource, special bar, pips): 10 % of the bar's colour (user, 24 Nov 2026). The portrait stays at SECONDARY (20 %)

-- Sizes match the mockup until changed in /apaui.
-- Font/texture fields are only used when the frame's own "override" box is ticked.
local MAIN_SIZE = {
	width = 200, height = 89,
	powerHeight = 15, barGap = 2, cornerRadius = 3, comboHeight = 20, specialHeight = 26, bossHeight = 24, castHeight = 26,
	detachSpecial = false, detachAnchor = 'BOTTOM', detachX = 0, detachY = 0, -- Player: combo points / special bars apart from the bars
	classIconScale = 1, classIconX = 0, classIconY = 0, -- the small class icon, from the portrait's inner bottom corner
	mediaOverride = false, font = 'Friz Quadrata TT', fontSize = 16, barTexture = 'ApakUI Flat',
}
-- Pet and ToT (Frames 22): the main frame (200 x 89) drawn at 0.449 (a 40 px portrait).
local SMALL_SIZE = {
	scale = 0.449, width = 200, height = 89, powerHeight = 15, barGap = 2, cornerRadius = 3, castHeight = 26, biggerHealth = true,
	classIconScale = 1, classIconX = 0, classIconY = 0,
	mediaOverride = false, font = 'Friz Quadrata TT', fontSize = 12, barTexture = 'ApakUI Flat',
}
-- The cast bar's colours (Frames 22, "Cast bard"): a normal spell, an interrupted one, one that
-- can't be interrupted, a trade skill (crafting, gathering) and an item (hearthstone, toys...).
ns.CastColor = {
	normal = { 0.584, 0.788, 0.902 }, interrupted = { 0.8, 0.078, 0.078 }, immune = { 0.765, 0.8, 0.851 },
	craft = { 0.494, 0.902, 0.09 }, item = { 0.949, 0.808, 0.094 },
	latency = { 0.855, 0.31, 0.31, 0.75 }, back = { 0.1, 0.1, 0.1, 0.75 },
}

-- Group cells (Frames 22): party, raids of 6-20 and of 21+ have their own settings.
local CELL_FONT = { mediaOverride = false, font = 'Friz Quadrata TT', fontSize = 16, barTexture = 'ApakUI Flat' }

-- One layout's settings: the mockup's sizes for it, the rest shared defaults.
-- height / power in mockup px (power 0 = no power bar); `aura` = icon size.
-- Where each text of a main frame stands: `point` is a place of the bar it belongs to (the name: of the header,
-- the health text: of the health bar...), with an offset in px from that place (+x right, +y up). These
-- numbers are the mockup's look. (A fresh table for every frame.)
function ns.TextPos()
	return {
		-- anchor: the part of the frame it hangs from: header / health / power / special / frame
		-- ('own' = its default one: a profile saved by an earlier version has that)
		name = { anchor = 'header', point = 'LEFT', x = 6, y = 0 },
		health = { anchor = 'health', point = 'BOTTOMRIGHT', x = -7, y = 4 },
		power = { anchor = 'power', point = 'CENTER', x = 0, y = 0 },
		special = { anchor = 'special', point = 'RIGHT', x = -7, y = 0 },
	}
end

-- The same for a group cell: only the name and the health (percent) text, on the health fill (`anchor` 'health'), at the
-- mockup's places; the offsets are mockup px at a cell 72.7 tall and grow with the cell.
function ns.CellTextPos()
	local texts = ns.TextPos()
	texts.name = { anchor = 'health', point = 'LEFT', x = 2.5, y = 0 }
	texts.health = { anchor = 'health', point = 'BOTTOMLEFT', x = 2.5, y = 2.5 }
	return texts
end

local function Raid(width, height, power, auraSize, debuffCount, spacing, groupSpacing)
	local size = { width = width, height = height, powerHeight = power }
	for key, value in pairs(CELL_FONT) do
		size[key] = value
	end
	return {
		point = { 'TOPLEFT', 'UIParent', 'TOPLEFT', 30, -420 },
		extra = {
			portrait = 'none', castbar = false, castIcon = false, debuffs = true, buffs = true,
			noPower = true, healerMana = true, -- the power strip: the healers' only ("Show only healers mana")
			-- Where the auras and the texts stand on a cell (the mockup's look; "Where they go" and the text tabs change them):
			-- buffs inside at the top, debuffs inside at the bottom, icons running left from the right corner.
			buffAnchor = 'frame', buffSide = 'INSIDE_TOP', buffGrowX = 'LEFT', buffGrowY = 'DOWN', buffGap = 0, buffPerLine = 0,
			debuffAnchor = 'frame', debuffSide = 'INSIDE_BOTTOM', debuffGrowX = 'LEFT', debuffGrowY = 'UP', debuffGap = 0, debuffPerLine = 0,
			textPos = ns.CellTextPos(),
			buffsMine = true,         -- the few buff places show your own buffs (HoTs...)
			raidDebuffs = 'dispel',   -- dispel: ones you can dispel + encounter (boss) debuffs; all: every one
			buffCount = 4, buffSize = auraSize, debuffCount = debuffCount, debuffSize = auraSize,
			auraOffsetX = 2, auraOffsetY = 2, cornerRadius = 3, -- how far in from the fill's corner (px): clear of the rings
			spacing = spacing,        -- between frames in a group
			groupSpacing = groupSpacing, -- between groups
			groupsPerRow = 8,
			growth = 'DOWN',          -- frames in a group: DOWN or UP
			groupGrowth = 'RIGHT',    -- groups: RIGHT or LEFT
			groups = { true, true, true, true, true, true, true, true }, -- which groups show
			sort = 'INDEX',           -- in a group: INDEX (raid order), NAME, ROLE (tanks, healers, damage)
			titles = true,            -- "Group N" above each group
			healthText = false,       -- health % (not in the mockup)
			highlight = true,         -- a bright border on the cell of the unit you target
			rangeAlpha = 0.55,        -- opacity when out of range
			healPrediction = true, absorbs = true, -- incoming heals / absorb shields on the health
		},
		size = size,
	}
end
local RAID = Raid(120, 72.7, 5, 17.5, 4, 4, 3)  -- 1-30: 120 x 72.7, 4 buffs + 4 debuffs of 17.5
local RAID40 = Raid(100, 52.7, 5, 12.5, 4, 2, 2)  -- 31+: 100 x 52.7, 4 buffs + 4 debuffs of 12.5
RAID.extra.preview = 'normal'     -- the layout shown while unlocked (picked on the Raid page)
RAID40.extra.groupsPerRow = 4   -- 31+: four groups in a row (two rows of four for 40)

local function Unit(point, extra, size)
	local unit = {
		textPos = ns.TextPos(),
		enabled = true,
		point = point,
		scale = 1,
		border = 'class', -- class (players by class: the default), default (the Frames colour), custom
		customColor = { r = 1, g = 1, b = 1 },
		-- specclass / spec / class: players get icons, NPCs what npcPortrait says. 3d, 2d: for everyone.
		-- none: no portrait, the frame is just the bar (mockup "if portrait is disabled").
		-- Portrait image (Frames 22): `portraitSet` = artwork (the class art), flat (Flat Style)
		-- or cartoon (Flat Cartoonish); `portrait` = class (class icon only), spec (spec icon),
		-- specclass (spec icon + small class icon), 3d, 2d or none.
		portrait = 'spec',
		portraitSet = 'cartoon',
		healthFormat = 'curpct', -- health text: curpct / full / deficit / percent / hidden
		powerFormat = 'percent', -- resource text: percent / curpct / full / cur / hidden
		specialFormat = 'percent', -- special resource text: the same
		nameLength = 0,          -- name truncation (0 = the whole name)
		fontOutline = 'outline', -- the texts' outline: none / outline / thick / mono (each frame's own)
		healPrediction = true, -- incoming heals on the health bar (oUF's HealthPrediction)
		absorbs = true,        -- absorb shields (and heal absorbs) on the health bar
		borderless = false,   -- "No borders": the bars fill the border's area (Unit Frames 2b)
		biggerHealth = false, -- with no borders: the health bar merges with the header (every main frame)
		hideResource = false, -- "No resources": no resource bar (mana, energy, rage...) or its text
		hideSpecial = false,  -- Player, "Hide special resource": no combo points, runes or special bars
		portraitShape = 'droplet', -- droplet, circle or square (main frames; the Target is mirrored)
		markerScale = 1, markerX = 0, markerY = 0, -- the raid marker icon: its size (a factor) and how far from its place (px; + right, + up)
		npcPortrait = '2d', -- NPCs with the icon styles: 2d (lighter, default) or 3d
		castbar = true,
		castIcon = true,
		castIconSide = 'LEFT',  -- the spell icon: LEFT or RIGHT of the bar
		castName = true,        -- the spell's name on the bar
		castTime = true,        -- the time left on the bar
		castLatency = true,    -- Player: the lag shown at the end of the cast bar (on by default, user's choice)
		-- Cast bar place (Reference UI set up): free on the screen (movable when unlocked, its own scale
		-- and width), or attached to the frame (under it, following its width and scale).
		castAttach = true, castScale = 1, castWidth = 250, castPoint = { 'CENTER', 'UIParent', 'CENTER', 0, -300 },
		buffs = false,
		debuffs = false,
		-- Counts for both ways of filling a group (the side decides which one counts).
		buffsPerLine = 6, buffLines = 2, debuffsPerColumn = 2, debuffColumns = 3,
		debuffsPerLine = 9, debuffLines = 2, buffsPerColumn = 2, buffColumns = 4,
		debuffGap = 4, debuffSpacing = 2.6, buffGap = 4, buffSpacing = 2.6,
		-- Where the aura groups sit (Frames 22): `Anchor` = 'frame' or the other group ('buffs' for
		-- the debuffs, 'debuffs' for the buffs); `Side` = TOP / BOTTOM / LEFT / RIGHT of it;
		-- `GrowX` = RIGHT / LEFT (icons along a line); `GrowY` = UP / DOWN (the lines).
		debuffAnchor = 'frame', debuffSide = 'TOP', debuffGrowX = 'RIGHT', debuffGrowY = 'UP',
		buffAnchor = 'frame', buffSide = 'RIGHT', buffGrowX = 'RIGHT', buffGrowY = 'DOWN',
		-- Aura filters. Buffs: none ticked = all; ticked ones combine (own + mine).
		onlyMyDebuffs = false, -- only debuffs I (or my pet/vehicle) cast
		buffsOwn = false,      -- buffs the unit cast on itself
		buffsMine = false,     -- buffs I (or my pet/vehicle) cast
	}
	for key, value in pairs(size) do
		unit[key] = value
	end
	for key, value in pairs(extra or {}) do
		unit[key] = value
	end
	return unit
end

-- Auras from the mockup (page 3). Debuffs sit above the bar and their size
-- follows the frame width; buffs sit beside it and follow the frame height.
-- Spacing = padding between icons (mockup: 2.6, target/focus debuffs 3).
local PLAYER_AURAS = {
	debuffsPerLine = 6, debuffLines = 1, debuffGap = 4, debuffSpacing = 2.6,
	buffsPerColumn = 2, buffColumns = 4, buffGap = 13, buffSpacing = 2.6,
}
local TARGET_AURAS = {
	debuffsPerLine = 9, debuffLines = 2, debuffGap = 4, debuffSpacing = 3,
	buffsPerColumn = 3, buffColumns = 3, buffGap = 13, buffSpacing = 2.6,
}

-- Pet and ToT (not in the mockup): debuffs under the frame, across its full
-- width (portrait + bar); buffs beside it, left of the pet / right of the ToT.
local SMALL_AURAS = {
	debuffsPerLine = 6, debuffLines = 1, debuffGap = 3, debuffSpacing = 2,
	buffsPerColumn = 2, buffColumns = 3, buffGap = 4, buffSpacing = 2,
}

-- Boss frames: just bars (no portrait, no header, no borders: the health bar reaches the top),
-- a cast bar under each, and the auras left of the bar, one row of big icons.
local BOSS_SIZE = {}
for key, value in pairs(MAIN_SIZE) do
	BOSS_SIZE[key] = value
end
BOSS_SIZE.width, BOSS_SIZE.height, BOSS_SIZE.powerHeight, BOSS_SIZE.castHeight = 210, 50, 8, 20

local function With(extra, auras)
	for key, value in pairs(auras) do
		extra[key] = value
	end
	return extra
end

ns.Defaults = {
	locked = true,
	inspect = true, -- learn other players' specs in the background
	border = 'unit', -- global border colour: unit (each frame decides), default, class, custom
	customColor = { r = 1, g = 1, b = 1 },
	font = 'Friz Quadrata TT',
	barTexture = 'ApakUI Flat',
	fontSize = 16,   -- main text; cast text is 2 smaller, pet/ToT 4 smaller
	barSpacing = 1,  -- gap between the rows under the main bar
	hideTooltipsInCombat = false,
	colors = {}, -- only the colours changed in General > Colours, as { r, g, b } by key
	-- Units > Aura Filters. Lists by name: { frames = { player = true, ... },
	-- spells = { [spellID] = 'Spell name' } }. Whitelist = always show, blacklist = never.
	auraFilters = {
		noDurationBuffs = false,   -- ignore buffs without a duration
		noDurationDebuffs = false, -- ignore debuffs without a duration
		keepCrucial = true,        -- group cells: the debuffs I can dispel and the encounter ones show even when a whitelist is set
		whitelists = {},
		blacklists = {},
	},
	units = {
		-- The mockup's size (Frames 22): a 200 wide border, a frame 89 tall.
		player = Unit({ 'CENTER', 'UIParent', 'CENTER', -250, -250 },
			With({ debuffs = true, castAttach = true, castHeight = 26, dispelOverlay = true, -- (dispellable debuffs tint the health bar, as on the cells)
				castPoint = { 'CENTER', 'UIParent', 'CENTER', 10, -350 } }, PLAYER_AURAS), MAIN_SIZE),
		target = Unit({ 'CENTER', 'UIParent', 'CENTER', 250, -250 },
			With({ buffs = true, debuffs = true, castAttach = true, castHeight = 26, bossBar = false, -- (the encounter bar is on the Player frame only)
				castPoint = { 'CENTER', 'UIParent', 'CENTER', 15, 245 } }, TARGET_AURAS), MAIN_SIZE),
		focus = Unit({ 'CENTER', 'UIParent', 'CENTER', 250, -80 },
			With({ }, TARGET_AURAS), MAIN_SIZE),
		-- Pet and ToT hang under the player/target portrait, offsets from the mockup.
		pet = Unit(nil, With({ offset = { x = 5, y = 0 }, debuffs = true, portraitShape = 'circle', castIcon = false,
			debuffSide = 'BOTTOM', debuffGrowY = 'DOWN', buffSide = 'LEFT', buffGrowX = 'LEFT' }, SMALL_AURAS), SMALL_SIZE),
		targettarget = Unit(nil, With({ offset = { x = 5, y = 0 }, debuffs = true, portraitShape = 'circle', castIcon = false,
			debuffSide = 'BOTTOM', debuffGrowY = 'DOWN' }, SMALL_AURAS), SMALL_SIZE),
		-- (The owner's own setup: bottom right, the first frame at the bottom, growing up.)
		boss = Unit({ 'BOTTOMRIGHT', 'UIParent', 'BOTTOMRIGHT', -218.6, 234.5 }, {
			portrait = 'none', borderless = true, biggerHealth = true, castIcon = false,
			buffs = true, debuffs = true,
			onlyMyDebuffs = true, buffsOwn = true, -- boss buffs (cast by the boss on itself) + my debuffs
			growth = 'UP', spacing = 5,
			buffsPerColumn = 1, buffColumns = 3, buffGap = 4, buffSpacing = 1, buffMaxSize = 30,
			debuffsPerColumn = 2, debuffColumns = 3, debuffGap = 4, debuffSpacing = 1,
			buffSide = 'LEFT', buffGrowX = 'LEFT', buffGrowY = 'DOWN', -- touching the frame...
			debuffAnchor = 'buffs', debuffSide = 'LEFT', debuffGrowX = 'LEFT', debuffGrowY = 'DOWN', -- ...debuffs on them
		}, BOSS_SIZE),
		-- Party and raids of up to 5 (page 3): bar-only frames, 2 px apart, no cast bar.
		-- Party and raids of up to 5 (Frames 22): cells of 180 x 70 (the mockup's 160 x 72.7 before; the measurements still scale from 72.7) with a power bar, 3 px apart.
		party = Unit({ 'TOPLEFT', 'UIParent', 'TOPLEFT', 30, -180 }, {
			portrait = 'none', castbar = false, castIcon = false, cell = true,
			noPower = true, healerMana = true, -- the power strip: the healers' only ("Show only healers mana")
			-- Where the auras and the texts stand on a cell (the mockup's look; "Where they go" and the text tabs change them):
			-- buffs inside at the top, debuffs inside at the bottom, icons running left from the right corner.
			buffAnchor = 'frame', buffSide = 'INSIDE_TOP', buffGrowX = 'LEFT', buffGrowY = 'DOWN', buffGap = 0, buffPerLine = 0,
			debuffAnchor = 'frame', debuffSide = 'INSIDE_BOTTOM', debuffGrowX = 'LEFT', debuffGrowY = 'UP', debuffGap = 0, debuffPerLine = 0,
			textPos = ns.CellTextPos(),
			debuffs = true, buffs = true, buffsMine = true, raidDebuffs = 'dispel',
			buffCount = 4, buffSize = 17.5, debuffCount = 4, debuffSize = 17.5, auraOffsetX = 2, auraOffsetY = 2, cornerRadius = 3, healthText = false,
			highlight = true, rangeAlpha = 0.55, healPrediction = true, absorbs = true,
			spacing = 3, growth = 'DOWN', showPlayer = true, showSolo = false,
			hideInRaid = false, -- hide also in raids of up to 5 (6+ always hide)
			backSize = 4,       -- the solid square behind the party: px beyond the frames (0 = none)
		}, { width = 180, height = 70, powerHeight = 5, mediaOverride = false, font = 'Friz Quadrata TT',
			fontSize = 16, barTexture = 'ApakUI Flat' }),
		-- Raids of 6 or more (page 4): one column per group, "Group N" above it.
		-- raid = raids of 6-20 (also holds "enabled"), raid40 = raids of 21+.
		-- The frames use the one that fits the raid size (after combat if needed).
		raid = Unit(RAID.point, RAID.extra, RAID.size),
		raid40 = Unit(RAID40.point, RAID40.extra, RAID40.size),
	},
}

-- The owner's own setup (character Apapew, Legion TEST realm, 21 Nov 2026), taken as the defaults: sizes, portraits, the Target's
-- buffs, the markers of the party and raid cells... Only what differed from the defaults above. (Not taken: the global bar texture
-- "Skyline", that only exists with the SharedMedia addon, and the lock state.)
-- UPDATE (21 Nov 2026, character Aggroapaki, whose saved settings are the defaults now): Player / Target / Focus 200 wide,
-- Player and Target 65 tall, the health text on the middle of its right edge, the party cells 200 wide, growing up from
-- the bottom left, and the raid layouts' places and sizes. (Applied by Core.Overlay.)
local OWNER = {
	boss = { biggerHealth = false, castHeight = 15 },
	focus = { biggerHealth = true, height = 55, width = 200, powerHeight = 10, portrait = 'specclass',
		point = { 'CENTER', 'UIParent', 'CENTER', 250, 0 } },
	party = { markerScale = 2.88, markerY = -3, portraitShape = 'square', growth = 'UP', width = 200,
		portraitBefore = 'specclass', point = { 'BOTTOMLEFT', 'UIParent', 'BOTTOMLEFT', 621.71368408203, 428.62857055664 } },
	pet = { height = 60, width = 240, portrait = 'none', portraitBefore = 'specclass' },
	player = { height = 65, width = 200, portrait = 'class', portraitSet = 'artwork', powerHeight = 12, bossBar = true,
		textFont = { health = { size = 16 }, power = { size = 16 } }, textPos = { health = { point = 'RIGHT', y = 0 } } },
	raid = { border = 'default', markerScale = 2, buffSize = 15, debuffCount = 6, debuffSize = 15, groupSpacing = 0,
		spacing = 3, preview = 'large', point = { 'LEFT', 'UIParent', 'LEFT', 150, 10 } },
	raid40 = { border = 'default', buffSize = 12, debuffSize = 12, groupSpacing = 0, height = 55, width = 120,
		point = { 'LEFT', 'UIParent', 'LEFT', 350, 100 } },
	target = { buffAnchor = 'debuffs', buffColumns = 9, buffGap = 0, buffSide = 'TOP', buffsPerColumn = 5, buffsPerLine = 8,
		debuffsPerLine = 6, height = 65, portrait = 'class', portraitSet = 'artwork', powerHeight = 12, width = 200,
		textPos = { health = { point = 'RIGHT', y = 0 } } },
	targettarget = { castbar = false, height = 60, portrait = 'none', width = 240, portraitBefore = 'specclass' },
}
ApakUI.Overlay(ns.Defaults.units, OWNER) -- (the simulator tests the base defaults: it sets APAKUI_PLAIN_DEFAULTS)


--- Puts one frame's size and position settings back to the mockup defaults.
function ns.ResetFrame(db, unit)
	if unit == 'raid' and db == ns.db.units.raid40 then
		unit = 'raid40' -- the raid's settings for 21+ have their own defaults
	end
	local defaults = ns.Defaults.units[unit]
	for _, key in ipairs({ 'scale', 'width', 'height', 'powerHeight', 'barGap', 'cornerRadius', 'comboHeight', 'specialHeight', 'bossHeight', 'castHeight',
		'classIconScale', 'classIconX', 'classIconY', 'spacing', 'growth', 'backSize',
		'groupSpacing', 'groupsPerRow', 'groupGrowth' }) do
		db[key] = defaults[key]
	end
	if defaults.point then
		db.point = { unpack(defaults.point) }
	end
	if defaults.offset then
		db.offset = { x = defaults.offset.x, y = defaults.offset.y }
	end
end

-- Default aura filter lists (Blacklist, Whitelist and the others below). Added once to every profile (Layout.lua
-- Upgrade), for Party and Raid; they replace the earlier defaults and can be edited or deleted in
-- /apaui > Units > Aura Filters. The names here are only a fallback: the game is asked.
ns.DefaultAuraLists = {
	blacklists = {
		['Blacklist'] = {
			[8326] = 'Ghost', [8733] = 'Blessing of Blackfathom', [15007] = 'Ress Sickness', [23445] = 'Evil Twin',
			[24755] = 'Tricked or Treated', [25163] = 'Oozeling\'s Disgusting Aura',
			[26013] = 'Deserter',
			[36032] = 'Arcane Charge', [36893] = 'Transporter Malfunction', [36900] = 'Soul Split: Evil!',
			[36901] = 'Soul Split: Good', [41425] = 'Hypothermia', [55711] = 'Weakened Heart',
			[57723] = 'Exhaustion (heroism debuff)', [57724] = 'Sated (lust debuff)', [58539] = 'Watcher\'s Corpse',
			[71041] = 'Dungeon Deserter', [80354] = 'Temporal Displacement (timewarp debuff)',
			[89140] = 'Demonic Rebirth: Cooldown', [95809] = 'Insanity debuff (hunter pet heroism: ancient hysteria)',
			[97821] = 'Void-Touched', [113942] = 'Demonic: Gateway', [117870] = 'Touch of The Titans', [123981] = 'Perdition',
			[124273] = 'Stagger', [124274] = 'Stagger', [124275] = 'Stagger', [203102] = 'Mark of Ysondre',
			[203125] = 'Mark of Emeriss',
		},
	},
	whitelists = {
		['Whitelist'] = {
			[2825] = 'Bloodlust', [22812] = 'Barkskin', [31821] = 'Aura Mastery', [32182] = 'Heroism',
			[33206] = 'Pain Suppression', [47788] = 'Guardian Spirit', [80353] = 'Time Warp',
			[90355] = 'Ancient Hysteria (Pet)', [116849] = 'Life Cocoon',
			[192132] = 'Mystic Empowerment: Thunder (Hyrja, Halls of Valor)',
			[192133] = 'Mystic Empowerment: Holy (Hyrja, Halls of Valor)',
		},
		['Raid debuffs'] = {
			[25771] = 'Forbearance', [180079] = 'Felfire Munitions', [192044] = 'Expel Light', [193367] = 'Fetid Rot', [196376] = 'Grievous Tear',
			[197943] = 'Overwhelm', [197980] = 'Nightmarish Cacophony', [198006] = 'Focused Gaze', [198108] = 'Unbalanced',
			[200227] = 'Tangled Web', [202476] = 'Rabid', [203045] = 'Infested Ground', [203096] = 'Rot',
			[203110] = 'Slumbering Nightmare', [203121] = 'Mark of Taerar', [203124] = 'Mark of Lethon',
			[203646] = 'Burst of Corruption', [203770] = 'Defiled Vines', [203787] = 'Volatile Infection',
			[204275] = 'Arcanoslash (Tank)', [204284] = 'Broken Shard (Protection)', [204463] = 'Volatile Rot',
			[204483] = 'Focused Blast (Stun)', [204504] = 'Infested', [204731] = 'Wasting Dread', [204766] = 'Energy Surge',
			[204859] = 'Rend Flesh', [205043] = 'Infested mind', [205341] = 'Sleeping Fog', [205344] = 'Orb of Destruction',
			[205611] = 'Miasma', [205649] = 'Fel Ejection', [205653] = 'Passage of Time', [205984] = 'Gravitaional Pull',
			[206005] = 'Dream Simulacrum', [206109] = 'Awakening to the Nightmare', [206221] = 'Empowered Bonds of Fel',
			[206311] = 'Illusionary Night', [206388] = 'Felburst', [206398] = 'Felflame', [206464] = 'Coronal Ejection',
			[206466] = 'Essence of Night', [206480] = 'Carrion Plague', [206488] = 'Arcane Seepage',
			[206585] = 'Absolute Zero', [206589] = 'Chilled', [206603] = 'Frozen Solid',
			[206607] = 'Chronometric Particles (Tank stack debuff)', [206609] = 'Time Release (Heal buff/debuff)',
			[206641] = 'Arcane Spear (Tank)', [206651] = 'Darkening Soul', [206677] = 'Searing Brand',
			[206798] = 'Toxic Slice', [206838] = 'Succulent Feast', [206840] = 'Gaze of Vethriz',
			[206875] = 'Fel Obelisk (Tank)', [206896] = 'Torn Soul', [206936] = 'Icy Ejection', [206965] = 'Voidburst',
			[207143] = 'Void Ejection', [207409] = 'Madness', [207681] = 'Nightmare Bloom', [207720] = 'Witness the Void',
			[207871] = 'Vortex (Mythic)', [208230] = 'Feast of Blood', [208385] = 'Tainted Discharge',
			[208431] = 'Corruption: Descent into Madness', [208659] = 'Arcanetic Ring', [208697] = 'Mind Flay',
			[208802] = 'Soul Corrosion', [208910] = 'Arcing Bonds', [208929] = 'Spew Corruption',
			[209034] = 'Bonds of Terror', [209158] = 'Blackening Soul', [209165] = 'Slow Time', [209166] = 'Fast Time',
			[209244] = 'Delphuric Beam', [209433] = 'Spanning Singularity', [209469] = 'Touch of Corruption',
			[209549] = 'Lingering Burn', [209598] = 'Conflexive Burst', [209615] = 'Ablation', [209858] = 'Necrotic',
			[209973] = 'Ablating Explosion', [210228] = 'Dripping Fangs', [210279] = 'Creeping Nightmares',
			[210315] = 'Nightmare Brambles', [210339] = 'Time Dilation', [210451] = 'Bonds of Terror',
			[210850] = 'Twisting Shadows', [210984] = 'Eye of Fate', [211261] = 'Permaliative Torment',
			[211471] = 'Scorned Touch', [211507] = 'Nightmare Javelin', [211612] = 'Replenishing Roots',
			[211634] = 'The Infinite Dark', [211659] = 'Arcane Tether (Tank debuff)', [211801] = 'Volatile Fragments',
			[211802] = 'Nightmare Blades', [211887] = 'Ablated', [212099] = 'Temporal Charge', [212492] = 'Annihilate (Tank)',
			[212494] = 'Annihilated (Main Tank debuff)', [212530] = 'Replicate: Mark of Frost',
			[212531] = 'Mark of Frost (marked)', [212587] = 'Mark of Frost', [212647] = 'Frostbitten',
			[212681] = 'Cleansed Ground', [212686] = 'Flames of Sargeras', [212736] = 'Pool of Frost',
			[212794] = 'Brand of Argus', [213085] = 'Frozen Tempest', [213124] = 'Venomous Pool',
			[213148] = 'Searing Brand Chosen', [213162] = 'Nightmare Blast', [213166] = 'Searing Brand',
			[213181] = 'Searing Brand Stunned', [213278] = 'Burning Ground', [213504] = 'Arcane Fog',
			[213621] = 'Entombed in Ice', [214167] = 'Gravitaional Pull', [214335] = 'Gravitaional Pull',
			[214573] = 'Stuffed', [214583] = 'Sterilize', [214672] = 'Annihilation', [214718] = 'Acidic Fragments',
			[215143] = 'Cursed Blood', [215300] = 'Web of Pain', [215307] = 'Web of Pain', [215460] = 'Necrotic Venom',
			[215489] = 'Venomous Pool', [215988] = 'Carrion Nightmare', [216024] = 'Volatile Wound', [216027] = 'Nether Zone',
			[216039] = 'Fel Storm', [216040] = 'Burning Soul', [216516] = 'Ancient Dream', [216685] = 'Flames of Argus',
			[216697] = 'Frigid Pulse', [216726] = 'Ring of Shadows', [218304] = 'Parasitic Fetter',
			[218342] = 'Parasitic Fixate', [218503] = 'Recursive Strikes (Tank)', [218519] = 'Wind Burn (Mythic)',
			[218780] = 'Plasma Explosion', [218809] = 'Call of Night', [219235] = 'Toxic Spores',
			[219964] = 'Time Release (Heal Absorb Green)', [219965] = 'Time Release (Heal Absorb Yellow)',
			[219966] = 'Time Release (Heal Absorb Red)', [226303] = 'Piercing Shards (Neltharion\'s Lair)',
			[226512] = 'Sanguine', [227475] = 'Cleansing Flame', [227490] = 'Branded', [227491] = 'Branded',
			[227498] = 'Branded', [227499] = 'Branded', [227500] = 'Branded', [227539] = 'Fiery Phlegm',
			[227566] = 'Salty Spittle', [227570] = 'Dark Discharge', [227742] = 'Garrote (Karazhan)',
			[227781] = 'Glowing Fragment', [227807] = 'Storm of Justice', [227903] = 'Orb of Corruption',
			[227959] = 'Storm of Justice', [227982] = 'Bilewater Redox', [228030] = 'Expel Light',
			[228054] = 'Taint of the Sea', [228058] = 'Orb of Corrosion', [228228] = 'Flame Lick', [228248] = 'Frost Lick',
			[228253] = 'Shadow Lick', [228519] = 'Anchor Slam', [228883] = 'Unholy Reckoning (Trash)',
			[228918] = 'Stormforged Spear', [229119] = 'Orb of Corrosion', [230139] = 'Hydra Shot',
			[230201] = 'Burden of Pain (Tank)', [230345] = 'Crashing Comet (Dot)', [230348] = 'Fel Pool',
			[230358] = 'Thundering Shock', [230362] = 'Thundering Shock', [230920] = 'Consuming Hunger',
			[230959] = 'Concealing Murk', [231297] = 'Runic Brand (Mythic Only)', [231363] = 'Burning Armor',
			[231729] = 'Aqueous Burst', [231770] = 'Drenched', [231998] = 'Jagged Abrasion', [232249] = 'Crashing Comet',
			[232450] = 'Corrupted Axion', [232732] = 'Slicing Tornado', [232754] = 'Hydra Acid', [232913] = 'Befouling Ink',
			[233062] = 'Infernal Burning', [233263] = 'Embrace of the Eclipse', [233279] = 'Shattering Star',
			[233430] = 'Ubearable Torment', [233983] = 'Echoing Anguish', [234016] = 'Driven Assault',
			[234059] = 'Unbound Chaos', [234128] = 'Driven Assault', [234264] = 'Melted Armor', [234295] = 'Armageddon Rain',
			[234310] = 'Armageddon Rain', [234621] = 'Devouring Maw', [234891] = 'Wrath of the Creators',
			[234995] = 'Lunar Suffusion', [234996] = 'Umbra Suffusion', [235117] = 'Unstable Soul',
			[235213] = 'Light Infusion', [235240] = 'Fel Infusion', [235534] = 'Creator\'s Grace',
			[235538] = 'Demon\'s Vigor', [235569] = 'Hammer of Creation', [235573] = 'Hammer of Obliteration',
			[235968] = 'Grasping Darkness', [235989] = 'Tormented Cries', [236072] = 'Wailing Souls', [236241] = 'Soul Rot',
			[236304] = 'Incorporeal Shot', [236305] = 'Incorporeal Shot (Heroic)', [236306] = 'Incorporeal Shot',
			[236330] = 'Astral Vulnerability', [236361] = 'Spirit Chains', [236449] = 'Soulbind',
			[236494] = 'Desolate (Tank)', [236515] = 'Shattering Scream', [236519] = 'Moon Burn',
			[236529] = 'Twilight Glaive', [236541] = 'Twilight Glaive', [236550] = 'Discorporate (Tank)',
			[236555] = 'Deceiver\'s Veil', [236596] = 'Rapid Shot', [236603] = 'Rapid Shot', [236604] = 'Shadowy Blades',
			[236697] = 'Deathly Screech', [236710] = 'Shadow Reflection: Erupting', [236712] = 'Lunar Beacon',
			[237561] = 'Twilight Glaive (Heroic)', [237570] = 'Incorporeal Shot', [237633] = 'Spectral Glaive',
			[238429] = 'Bursting Dreadflame', [238505] = 'Focused Dreadflame', [238999] = 'Darkness of a Thousand Souls',
			[239058] = 'Touch of Sargeras', [239155] = 'Gravity Squeeze', [239216] = 'Darkness of a Thousand Souls (Dot)',
			[239264] = 'Lunar Flare (Tank)', [239739] = 'Dark Mark', [239932] = 'Felclaws (Tank)', [240209] = 'Unstable Soul',
			[240213] = 'Chaos Flames', [240443] = 'Bursting', [240559] = 'Grievous', [240728] = 'Tainted Essence',
			[240908] = 'Armageddon Blast', [240911] = 'Armageddon Hail', [241822] = 'Choking Shadow',
			[243276] = 'Unstable Soul', [243961] = 'Misery', [243973] = 'Torment of Shadows', [244005] = 'Dark Fissure',
			[244016] = 'Reality Tear', [244042] = 'Marked Prey', [244071] = 'Weight of Darkness', [244072] = 'Molten Touch',
			[244086] = 'Molten Touch', [244091] = 'Singed', [244093] = 'Necrotic Embrace', [244094] = 'Necrotic Embrace',
			[244122] = 'Carnage', [244131] = 'Consuming Sphere', [244172] = 'Psychic Assault', [244291] = 'Foe Breaker',
			[244312] = 'Forging Strike', [244388] = 'Psychic Scarring', [244410] = 'Decimation', [244420] = 'Chaos Pulse',
			[244471] = 'Enflame Corruption', [244517] = 'Lingering Flames', [244578] = 'Siphon Corruption',
			[244590] = 'Molten Hot Fel', [244607] = 'Flames of Xoroth', [244613] = 'Everburning Flames',
			[244709] = 'Fiery Detonation', [244736] = 'Wake of Flame', [244737] = 'Shock Grenade', [244748] = 'Shocked',
			[244761] = 'Annihilation', [244767] = 'Desolate Path', [244768] = 'Desolate Gaze', [244824] = 'Warp Field',
			[244826] = 'Fel Miasma', [244849] = 'Caustic Slime', [244892] = 'Exploit Weakness', [244899] = 'Fiery Strike',
			[244910] = 'Felshield', [244912] = 'Blazing Eruption', [244915] = 'Leech Essence', [244926] = 'Felsilk Wrap',
			[244949] = 'Felsilk Wrap', [245022] = 'Burning Remnant', [245024] = 'Consumed', [245040] = 'Corrupt',
			[245050] = 'Delusions', [245075] = 'Hungering Gloom', [245098] = 'Decay', [245118] = 'Cloying Shadows',
			[245121] = 'Entropic Blast', [245157] = 'Everburning Light', [245240] = 'Oppressive Gloom',
			[245294] = 'Empowered Decimation', [245518] = 'Flashfreeze', [245586] = 'Chilled Blood',
			[245631] = 'Unchecked Flame', [245634] = 'Whirling Saber', [245671] = 'Flames of Khaz\'goroth',
			[245674] = 'Flames of Khaz\'goroth', [245770] = 'Decimation', [245910] = 'Spectral Army of Norgannon',
			[245916] = 'Molten Remnants', [245919] = 'Meteor Swarm', [245921] = 'Spectral Army of Norgannon',
			[245990] = 'Taeshalach\'s Reach', [245995] = 'Scorching Blaze', [246014] = 'Searing Tempest',
			[246075] = 'Catastrophic Implosion', [246208] = 'Acidic Web', [246220] = 'Fel Bombardment',
			[246316] = 'Poison Essence', [246368] = 'Searing Barrage', [246369] = 'Searing Barrage', [246698] = 'Demolish',
			[246706] = 'Demolish', [246763] = 'Fury of Golganneth', [246840] = 'Ruiner', [246848] = 'Luring Destruction',
			[246920] = 'Haywire Decimation', [247079] = 'Empowered Flame Rend', [247091] = 'Catalyzed',
			[247135] = 'Scorched Earth', [247159] = 'Luring Destruction', [247367] = 'Shock Lance',
			[247552] = 'Sleep Canister', [247565] = 'Slumber Gas', [247641] = 'Stasis Trap', [247687] = 'Sever',
			[247716] = 'Charged Blasts', [247932] = 'Shrapnel Blast', [248061] = 'Purging Protocol',
			[248070] = 'Empowered Shrapnel Blast', [248167] = 'Death Fog', [248252] = 'Infernal Rockets',
			[248321] = 'Conflagration', [248326] = 'Rain of Fel', [248332] = 'Rain of Fel', [248396] = 'Soulblight',
			[248424] = 'Gathering Power', [248499] = 'Sweeping Scythe', [248713] = 'Soul Corruption',
			[248732] = 'Echoes of Doom', [248795] = 'Fel Wake', [248815] = 'Enflamed', [248819] = 'Siphoned',
			[248861] = 'Spear of Doom', [248911] = 'Incorporeal Shot', [249014] = 'Feedback - Foul Steps',
			[249015] = 'Feedback - Burning Embers', [249016] = 'Feedback - Targeted',
			[249017] = 'Feedback - Arcane Singularity', [249686] = 'Reverberating Decimation', [249912] = 'Unstable Soul',
			[250140] = 'Foul Steps', [250224] = 'Shocked', [250255] = 'Empowered Shock Lance', [250669] = 'Soulburst',
			[250691] = 'Burning Embers', [250693] = 'Arcane Buildup', [250757] = 'Cosmic Glare', [251445] = 'Smouldering',
			[251447] = 'Corrupting Maw', [251448] = 'Burning Maw', [251570] = 'Soulbomb', [251815] = 'Edge of Obliteration',
			[252616] = 'Cosmic Beacon', [252634] = 'Cosmic Smash', [252729] = 'Cosmic Ray', [253020] = 'Storm of Darkness',
			[253520] = 'Fulminating Pulse', [253901] = 'Strength of the Sea', [253903] = 'Strength of the Sky',
			[254183] = 'Seared Skin', [254429] = 'Weight of Darkness', [254452] = 'Ravenous Blaze',
			[254771] = 'Disruption Field', [254919] = 'Forging Strike', [255029] = 'Sleep Canister',
			[255060] = 'Empowered Foe Breaker', [255199] = 'Avatar of Aggramar', [255200] = 'Aggramar\'s Boon',
			[256899] = 'Soul Detonation', [257299] = 'Ember of Rage', [257974] = 'Chaos Pulse', [258039] = 'Deadly Scythe',
			[258646] = 'Gift of the Sky', [258647] = 'Gift of the Sea',
		},
		['Raid buffs'] = {
			[178658] = 'Raging', [209859] = 'Bolster', [226510] = 'Sanguine',
		},
		['Defensives'] = {
			[498] = 'Divine Protection', [642] = 'Divine Shield', [871] = 'Shield Wall', [1022] = 'Blessing of Protection',
			[1966] = 'Feint', [5277] = 'Evasion', [6940] = 'Blessing of Sacrifice', [11426] = 'Ice Barrier',
			[12975] = 'Last Stand', [19236] = 'Desperate Prayer', [22812] = 'Barkskin', [23920] = 'Spell Reflection',
			[27827] = 'Spirit of Redemption', [31224] = 'Cloak of Shadows', [31850] = 'Ardent Defender',
			[33206] = 'Pain Suppression', [45182] = 'Cheating Death', [45438] = 'Ice Block', [47585] = 'Dispersion',
			[47788] = 'Guardian Spirit', [48707] = 'Anti-Magic Shell', [48792] = 'Icebound Fortitude',
			[53480] = 'Roar of Sacrifice', [55233] = 'Vampiric Blood', [61336] = 'Survival Instincts', [65116] = 'Stoneform',
			[81256] = 'Dancing Rune Weapon', [81782] = 'Power Word: Barrier', [86659] = 'Guardian of Ancien Kings',
			[97463] = 'Commanding Shout', [98007] = 'Spirit Link Totem', [102342] = 'Ironbark', [104773] = 'Unending Resolve',
			[108271] = 'Astral Shift', [108416] = 'Dark Pact', [113862] = 'Greater Invisibility', [116849] = 'Life Cocoon',
			[118038] = 'Die by the Sword', [120954] = 'Fortifying Brew', [122278] = 'Dampen Harm', [122783] = 'Diffuse Magic',
			[125174] = 'Touch of Karma', [132403] = 'Shield of the Righteous', [132404] = 'Shield Block',
			[145629] = 'Anti-Magic Zone', [147833] = 'Intervene', [152262] = 'Seraphim', [184364] = 'Enraged Regeneration',
			[184662] = 'Shield of Vengeance', [186265] = 'Aspect of the Turtle', [187827] = 'Metamorphosis',
			[188029] = 'Unbending Potion (Legion Armor Potion)', [188499] = 'Blade Dance', [190456] = 'Ignore Pain',
			[192081] = 'Ironfur', [193320] = 'Umbilicus Eternus', [194679] = 'Rune Tap', [194844] = 'BoneStorm',
			[196555] = 'Netherwalk', [197268] = 'Ray of Hope', [198065] = 'Prismatic Cloak', [198111] = 'Temporal Shield',
			[198760] = 'Intercept', [199027] = 'Veil of Midnight', [199038] = 'Leave No Man Behind',
			[199507] = 'Spreading The Word: Protection', [199754] = 'Riposte', [200851] = 'Rage of the Sleeper',
			[201318] = 'Fortifying Elixir', [201325] = 'Zen Moment', [201939] = 'Protector of the Pack (Allies)',
			[201940] = 'Protector of the Pack', [202043] = 'Protector of the Pack (it\'s this one or the other)',
			[202162] = 'Guard', [202248] = 'Guided Meditation', [202748] = 'Survival Tactics',
			[203524] = 'Neltharion\'s Fury', [203819] = 'Demon Spikes', [204018] = 'Blessing of Spellwarding',
			[204288] = 'Earth Shield', [204293] = 'Spirit Link', [204335] = 'Aegis of Light', [205191] = 'Eye for an Eye',
			[207319] = 'Corpse Shield', [207498] = 'Ancestral Protection', [207654] = 'Servant of the Queen',
			[207810] = 'Nether Bond (Target)', [207811] = 'Nether Bond (DH)', [209388] = 'Bulwark of Order',
			[209426] = 'Darkness', [209484] = 'Tactical Advance', [210655] = 'Protection of Ashamane',
			[210918] = 'Ethereal Form', [212295] = 'Nether Ward', [212641] = 'Guardian of Ancien Kings (Glyph of the Queen)',
			[212800] = 'Blur', [213602] = 'Greater Fade', [213915] = 'Mass Spell Reflection', [215479] = 'Ironskin Brew',
			[216857] = 'Guarded by the Light', [216890] = 'Spell Reflection (PvPT)', [218256] = 'Empower Wards',
			[219809] = 'Tombstone', [221715] = 'Essence Drain', [223658] = 'Safeguard', [227225] = 'Soul Barrier',
			[227744] = 'Ravager', [228049] = 'Guardian of the Forgotten Queen', [234081] = 'Celestial Guardian',
		},
		['Crowd control'] = {
			[99] = 'Incapacitating Roar', [118] = 'Polymorph', [122] = 'Frost Nova', [339] = 'Entangling Roots',
			[408] = 'Kidney Shot', [605] = 'Mind Control', [710] = 'Banish', [853] = 'Hammer of Justice',
			[1330] = 'Garrote - Silence', [1776] = 'Gouge', [1833] = 'Cheap Shot', [2094] = 'Blind', [3355] = 'Freezing Trap',
			[5211] = 'Mighty Bash', [5246] = 'Intimidating Shout', [5484] = 'Howl of Terror', [6358] = 'Seduction (Succub)',
			[6770] = 'Sap', [6789] = 'Mortal Coil', [7922] = 'Warbringer', [8122] = 'Psychic Scream',
			[9484] = 'Shackle Undead', [15487] = 'Silence', [19386] = 'Wyvern Sting', [20066] = 'Repentance',
			[20549] = 'War Stomp', [22703] = 'Infernal Awakening (Infernal CD)', [24394] = 'Intimidation',
			[28271] = 'Turtle (Poly)', [28272] = 'Pig (Poly)', [30283] = 'Shadowfury', [31661] = 'Dragon\'s Breath',
			[31935] = 'Avenger\'s Shield', [33395] = 'Freeze', [33786] = 'Cyclone', [45334] = 'Immobilized',
			[47476] = 'Strangulate', [51514] = 'Hex', [61305] = 'Black Cat (Poly)', [61721] = 'Rabbit (Poly)',
			[64695] = 'Earthgrab', [77505] = 'Earthquake (Knocking down)', [81261] = 'Solar Beam', [82691] = 'Ring of Frost',
			[89766] = 'Axe Toss', [91797] = 'Monstrous Blow (Pet)', [91800] = 'Gnaw (Pet)', [91807] = 'Shambling Rush (Pet)',
			[102359] = 'Mass Entanglement', [105421] = 'Blinding Light', [105771] = 'Charge', [107079] = 'Quaking Palm',
			[108194] = 'Asphyxiate UH', [115078] = 'Paralysis', [116706] = 'Disable', [117526] = 'Binding Shot',
			[118345] = 'Pulverize (Pet)', [118699] = 'Fear', [118905] = 'Static Charge', [119381] = 'Leg Sweep',
			[123407] = 'Spinning Fire Blossom', [126819] = 'Porcupine (Poly)', [132168] = 'Shockwave',
			[132169] = 'Storm Bolt', [155145] = 'Arcane Torrent', [157375] = 'Gale Force', [157997] = 'Ice Nova',
			[161353] = 'Polar bear (Poly)', [161354] = 'Monkey (Poly)', [162480] = 'Steel Trap', [163505] = 'Rake',
			[171017] = 'Meteor Strike (Infernal)', [179057] = 'Chaos Nova', [190927] = 'Harpoon',
			[196942] = 'Hex (Voodoo Totem)', [198121] = 'Forstbite', [198909] = 'Song of Chi-Ji', [199042] = 'Thunderstruck',
			[199085] = 'Warpath', [199683] = 'Last Word', [199743] = 'Parley', [199804] = 'Between the Eyes',
			[200108] = 'Ranger\'s Net', [200166] = 'Metamorphosis', [200196] = 'Holy Word: Chastise',
			[200200] = 'Holy Word: Chastise', [201158] = 'Super Sticky Tar', [202244] = 'Overrun',
			[202274] = 'Incendiary Brew', [202346] = 'Double Barrel', [202933] = 'Spider Sting (it\'s this one or the other)',
			[203123] = 'Maim', [203337] = 'Freezing Trap (Survival PvPT)', [204085] = 'Deathchill', [204399] = 'Earthfury',
			[204437] = 'Lightning Lasso', [204490] = 'Sigil of Silence', [205290] = 'Wake of Ashes',
			[205630] = 'Illidan\'s Grasp', [206961] = 'Tremble Before Me', [207167] = 'Blinding Sleet',
			[207171] = 'Winter is Coming', [207685] = 'Sigil of Misery', [207736] = 'Shadowy Duel (Smoke effect)',
			[207777] = 'Dismantle', [208618] = 'Illidan\'s Grasp (Afterward)', [208645] = 'Demonic Trample',
			[209753] = 'Cyclone Balance', [209790] = 'Freezing Arrow', [210141] = 'Zombie Explosion',
			[210873] = 'Hex (Compy)', [211004] = 'Hex (Spider)', [211010] = 'Hex (Snake)', [211015] = 'Hex (Cockroach)',
			[211881] = 'Fel Eruption', [212182] = 'Smoke Bomb', [212332] = 'Smash (Pet)', [212337] = 'Powerful Smash (Pet)',
			[212540] = 'Flesh Hook (Pet)', [212638] = 'Tracker\'s Net',
			[213491] = 'Demonic Trample (it\'s this one or the other)', [213691] = 'Scatter Shot',
			[217824] = 'Shield of Virtue', [217832] = 'Imprison', [221527] = 'Imprison (Banished version)',
			[221562] = 'Asphyxiate Blood', [224729] = 'Bursting Shot', [226943] = 'Mind Bomb', [228600] = 'Glacial Spike',
			[232055] = 'Fists of Fury (it\'s this one or the other)', [233022] = 'Spider Sting', [233395] = 'Frozen Center',
			[233582] = 'Entrenched in Flame', [233759] = 'Grapple Weapon',
		},
		['My defensives'] = {
			[642] = 'Divine Shield', [871] = 'Shield Wall', [12975] = 'Last Stand', [22812] = 'Barkskin',
			[31850] = 'Ardent Defender', [33206] = 'Pain Suppression', [48707] = 'Anti-Magic Shell',
			[55233] = 'Vampiric Blood', [61336] = 'Survival Instincts', [86659] = 'Guardian of Ancien Kings',
			[102342] = 'Ironbark', [115203] = 'Fortifying Brew', [187827] = 'Metamorphosis', [190456] = 'Ignore Pain',
			[204018] = 'Blessing of Spellwarding',
		},
		['Cast by me'] = {
			[1022] = 'Blessing of Protection', [1044] = 'Blessing of Freedom', [6940] = 'Blessing of Sacrifice',
			[53563] = 'Beacon of Light', [156910] = 'Beacon of Faith', [200025] = 'Beacon of Virtue',
			[200654] = 'Tyr\'s Deliverance', [223306] = 'Bestow Faith',
		},
	},
}

-- The defaults before that, by id: Upgrade removes those lists and keeps the spells the user had added to them.
ns.OldAuraLists = {
	blacklists = {
		['Lockouts and timers'] = { 57723, 57724, 80354, 95809, 160455, 230935, 25771, 41425, 6788, 113942, 26013, 71041 },
		['World and Order Hall clutter'] = { 225787, 225788, 186406, 227723, 212653, 225126, 36900, 36901 },
	},
	whitelists = {
		['Defensives and immunities'] = { 642, 1022, 204018, 6940, 31850, 86659, 205191, 45438, 110960, 33206, 47788, 47585,
			102342, 61336, 22812, 200851, 116849, 122783, 122278, 115176, 186265, 31224, 5277, 199754, 48707, 48792, 55233,
			871, 118038, 12975, 108271, 104773, 196555, 198589, 212800, 187827 },
		['Paladin Blessings'] = { 1022, 1044, 6940 },
		['Mythic+ affixes'] = { 209858, 240559, 240443, 240447 },
		['Crowd control'] = { 118, 51514, 6770, 2094, 33786, 339, 5782, 710, 20066, 853, 115078, 187650, 8122, 605, 217832,
			179057, 221562 },
	},
}
