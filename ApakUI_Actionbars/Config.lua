--[[ Paths and default settings of the Action Bars module. --]]

local _, ns = ...

local MEDIA = [[Interface\AddOns\ApakUI_Actionbars\Media\]]

ns.Media = {
	Buttons = MEDIA .. 'Buttons', -- the empty-button pictures: wings, alliance, horde (see Atlas.lua)
	Sidebar = MEDIA .. 'Sidebar', -- the statues beside the main bar
	Menu = MEDIA .. 'Menu',       -- the micro menu and the bags (see Atlas.lua: ns.Menu)
}

-- The colours of the buttons and the frames (Unit Frames 03): the outline (#808080), the dark behind the buttons that
-- shows in the rounded / cut corners and is the frame's background (#191919: the same as the unit frames), and the highlights.
ns.RoundColor = {
	ring = { 0x80 / 255, 0x80 / 255, 0x80 / 255 },
	dark = { 0x19 / 255, 0x19 / 255, 0x19 / 255 },
	gold = { 1, 0.82, 0.25 }, -- pressed / active
	red = { 1, 0.22, 0.2 },   -- out of range
	blue = { 0.3, 0.55, 1 },  -- no mana
}

ns.Defaults = {
	-- The buttons' corners (Unit Frames 03): a rounded one or a cut one (bevel), `cornerSize` px at a 36 px button (0 = square).
	cornerStyle = 'radius', cornerSize = 3,
	clickOverlay = true,   -- a gold tint over the picture while a button is pressed or active
	unableFill = true,     -- a solid red (out of range) / blue (no mana) over the whole picture
	unableFillAlpha = 60,  -- its opacity, in %
	cooldownGrey = true,   -- the picture is grey while the ability is on cooldown (not for the global cooldown)
	empty = 'wings',       -- empty buttons: wings, alliance, horde or none (the game's own)
	background = true,     -- a panel behind each bar (dark, with a thin grey outline)
	padding = 6,           -- how far the panel reaches past the buttons
	buttonSize = 100,      -- the buttons' size, in % of the game's own (each bar can have its own)
	frameCornerStyle = 'radius', frameCornerSize = 3, -- the panel's corners: rounded or cut (bevel), px (0 = square)
	backdropAlpha = 100,   -- the panel's background (#191919), in % (0 = see through)
	-- The statues beside the main bar: one each side (wolf, gryphon, wyvern or none), which way it
	-- looks (in: towards the bar, out: away from it) and its place: x, y in px from the bottom centre of the
	-- screen (x: + right; y: + up), the corner of the statue next to the bar. Not tied to the bars.
	sideLeft = 'wolf', sideLeftFace = 'in', sideLeftPosX = -255, sideLeftPosY = 0,
	sideRight = 'wolf', sideRightFace = 'in', sideRightPosX = 255, sideRightPosY = 0,
	-- Anchored to a bar (a side of its frame, bottom / middle / top) the statue follows it: x, y are offsets from there.
	-- Anchored to the screen (anchor = 'screen') x, y (PosX, PosY above) are from the bottom centre of the screen.
	sideLeftAnchor = 'main', sideLeftPlace = 'left-bottom', sideLeftOffX = 0, sideLeftOffY = 0,
	sideRightAnchor = 'main', sideRightPlace = 'right-bottom', sideRightOffX = 0, sideRightOffY = 0,
	sideSize = 100,        -- their size, in % (100 = about three rows of buttons tall)
	barGap = 17,           -- the gap between the rows of bars (px)
	-- The texts on the buttons.
	showHotkey = true, hotkeySize = 12, showCount = true, countSize = 14, showName = true, nameSize = 10,
	textOutline = 'outline', -- outline, thick or none
	buttonGap = 6,         -- the gap between the buttons of a bar (px; the game's own is 6)
	stance = true,         -- the stance bar dressed like the others, above the bars, at the left
	petBar = true,         -- the pet bar dressed and placed like the others (off: the game's own place)
	stanceX = 0, stanceY = 17, -- and where: from the top left of the topmost bar
	center = true,         -- the main bar (and the bars above it) in the middle of the screen
	stack = true,          -- the two bottom bars above the main bar in three rows (the game: side by side)
	-- The micro menu and the bags, at the bottom right of the screen (x, y from that corner).
	micro = true, microSize = 100, microX = -6, microY = 4,
	microGap = 3,          -- px between the micro menu buttons
	microDark = 0,         -- how much darker the micro menu buttons' background is (%)
	-- The extra action / zone ability button (ExtraAction.lua): the game's place unless "Place it myself" is on.
	extraMove = true, extraPoint = 'BOTTOM', extraX = 0, extraY = 274, extraScale = 100, extraHideArt = true,
	-- The encounter bar (EncounterBar.lua): the game's place unless "Place it myself" is on. encounterSet: the place was
	-- taken over from the game (or dragged), so ticking the box again does not jump.
	encounterOff = true, -- (true: the game's encounter bar is never shown; the Player frame has its own copy)
	encounterMove = false, encounterPoint = 'BOTTOM', encounterX = 0, encounterY = 230, encounterScale = 100,
	bags = true, bagStyle = 'B', bagMetal = 'gold', bagsOpen = true, bagsSize = 100, bagsX = -6, bagsY = 52,
}

-- The owner's own setup (character Aggroapaki, 21 Nov 2026) is the default: only what differs from the values above.
-- (Applied by ApakUI.Overlay; the simulator sets APAKUI_PLAIN_DEFAULTS to test the base defaults.)
local OWNER = {
	backdropAlpha = 60, bagMetal = 'silver', bagsSize = 80, bagsX = 0, bagsY = 65, buttonGap = 2, empty = 'horde',
	microGap = 1, microSize = 85, microX = 0, microY = 17, padding = 7,
	sideLeftOffX = 12, sideLeftOffY = -12, sideRightOffX = -12, sideRightOffY = -12, sideSize = 125,
}
ApakUI.Overlay(ns.Defaults, OWNER)

-- The bars whose buttons are dressed: the game's own names, 12 buttons each.
ns.Bars = {
	'ActionButton', 'MultiBarBottomLeftButton', 'MultiBarBottomRightButton',
	'MultiBarRightButton', 'MultiBarLeftButton',
}

-- Each bar can have settings of its own (/apaui > Bars): ns.db.bars[key][setting]. A bar that has not
-- set one follows the common value (ns.db[setting]).
ns.BarKeys = {
	ActionButton = 'main', MultiBarBottomLeftButton = 'bl', MultiBarBottomRightButton = 'br',
	MultiBarRightButton = 'right', MultiBarLeftButton = 'left', StanceButton = 'stance',
	PetActionButton = 'pet',
}

-- Where each bar starts (the bars in rows above the main bar, the two side bars on the right, the stance bar
-- on top of the bottom right bar). A bar's own page changes any of it.
ns.BarDefaults = {
	main = { anchor = 'screen', relative = 'BOTTOM', posX = 0, posY = 15, orientation = 'h' },
	bl = { anchor = 'main', relative = 'TOP', posX = 0, posY = 0, orientation = 'h' },
	br = { anchor = 'bl', relative = 'TOP', posX = 0, posY = 0, orientation = 'h' },
	right = { anchor = 'screen', relative = 'RIGHT', posX = -5, posY = -50, orientation = 'v' },
	left = { anchor = 'right', relative = 'LEFT', posX = 0, posY = 0, orientation = 'v' },
	stance = { anchor = 'br', relative = 'TOPLEFT', posX = 0, posY = 0, orientation = 'h' },
	-- The pet bar: on the top right corner of the topmost bar. The exit-vehicle button: right of the pet bar.
	pet = { anchor = 'br', relative = 'TOPRIGHT', posX = 0, posY = 0, orientation = 'h' },
	vehicle = { anchor = 'pet', relative = 'RIGHT', posX = 10, posY = 0, orientation = 'h', background = false },
}

--- A setting of one bar: its own if it has one, else the bar's default, else the common one.
function ns.Get(bar, key)
	local own = bar and ns.db.bars and ns.db.bars[bar]
	if own and own[key] ~= nil and not (key == 'anchor' and own[key] == 'auto') then -- ("Automatic" is gone)
		return own[key]
	end
	local default = bar and ns.BarDefaults[bar]
	if default and default[key] ~= nil then
		return default[key]
	end
	return ns.db[key]
end

--- Gives one bar its own value for a setting.
function ns.Set(bar, key, value)
	ns.db.bars = ns.db.bars or {}
	ns.db.bars[bar] = ns.db.bars[bar] or {}
	ns.db.bars[bar][key] = value
end

--- Takes away everything a bar has of its own: it follows the common settings again.
function ns.ResetBar(bar)
	if ns.db.bars then
		ns.db.bars[bar] = nil
	end
end
