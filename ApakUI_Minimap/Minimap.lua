--[[ Dresses the game's own minimap (artboard "Minimap 1"): the shape (a mask of our own), the
border and the size. The Minimap frame stays the game's: pings, tracking, blips and zoom keep
working. Not protected, so a change shows at once, in combat too. --]]

local _, ns = ...
local Core = ApakUI

ns.db = Core:GetModuleDB('Minimap', ns.Defaults)
Core.Minimap = ns
-- The new reference has the map right under the zone name row: the old default place (85 from the top, 25 px of
-- gap) moves up once; a place the user chose is left alone.
if not ns.db.mapV2 then
	ns.db.mapV2 = true
	if (ns.db.headerGap == 25 or ns.db.headerGap == nil) and (ns.db.y == -85 or ns.db.y == nil) then
		ns.db.headerGap, ns.db.y = 0, -30
	end
end

-- The game's own border pieces and compass: ours replaces them.
local GAME_ART = { 'MinimapBorder', 'MinimapBorderTop', 'MinimapCompassTexture', 'MinimapNorthTag' }

local border

local function Border()
	if border then
		return border
	end
	border = CreateFrame('Frame', nil, Minimap)
	border:SetAllPoints(Minimap)
	border:SetFrameLevel(Minimap:GetFrameLevel() + 1)
	border.texture = border:CreateTexture(nil, 'OVERLAY')
	border.texture:SetAllPoints()
	return border
end

-- Where the map goes ---------------------------------------------------------------------
-- The place is a point of the screen (or of an action bar) and an offset, as for the action bars: the same
-- point of the map goes to that point of the screen (top right: the corner), beside a bar the point says
-- on which side. The map never goes out of the screen, with its zone header (above it) and under the game's own
-- bar at the top (the Order Hall's) when that is shown: then the map is nudged down, just as far as needed.
local SHARE = {
	TOPLEFT = { 0, 0 }, TOP = { 0.5, 0 }, TOPRIGHT = { 1, 0 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
	RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 1 }, BOTTOM = { 0.5, 1 }, BOTTOMRIGHT = { 1, 1 },
}
local GAME_BARS = { 'OrderHallCommandBar' } -- the game's bars along the top that would cover the zone name

local function Place(side)
	local db = ns.db
	local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
	local point = db.relative or 'TOPRIGHT'
	local share = SHARE[point] or SHARE.TOPRIGHT
	local x, y = db.x or 0, db.y or 0
	local left, top
	local barLeft, barTop, barWidth, barHeight
	local actionbars = Core.Actionbars
	if db.anchor and db.anchor ~= 'screen' and actionbars and actionbars.OuterRect then
		barLeft, barTop, barWidth, barHeight = actionbars.OuterRect(db.anchor)
	end
	if barLeft then
		local dx, dy
		if point == 'CENTER' then
			dx, dy = (barWidth - side) / 2, -(barHeight - side) / 2
		elseif share[2] ~= 0.5 then -- above or below, aligned left, centred or right
			dx = (barWidth - side) * share[1]
			dy = share[2] == 0 and side or -barHeight
		else -- beside it, centred
			dx = share[1] == 0 and -side or barWidth
			dy = -(barHeight - side) / 2
		end
		left, top = barLeft + dx + x, barTop + dy + y
	else
		left = screenWidth * share[1] - side * share[1] + x
		top = screenHeight * (1 - share[2]) + side * share[2] + y
	end
	-- Room above the map: its zone header, and the game's bar along the top.
	local above = 0
	if ns.Flag('parts') and ns.Flag('header') then
		above = (db.headerGap or 0) + 26 -- the gap to the header row, and the row itself
	end
	for _, name in ipairs(GAME_BARS) do
		local bar = _G[name]
		if bar and bar:IsShown() then
			above = above + bar:GetHeight()
		end
	end
	left = math.max(0, math.min(left, screenWidth - side))
	top = math.max(side, math.min(top, screenHeight - above))
	Minimap:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
end

-- The game draws a big ring round the map for a wide quest, world quest or digging area. It is sized by the map's frame,
-- which with our mask is bigger than the shape, and the game cannot clip it: it is turned off. The shading of the area
-- inside the map stays.
local function HideBlobRings()
	for _, kind in ipairs({ 'Quest', 'Task', 'Arch' }) do
		for _, what in ipairs({ 'Scalar', 'Alpha' }) do
			local set = Minimap['Set' .. kind .. 'BlobRing' .. what]
			if set then
				set(Minimap, 0)
			end
		end
	end
end

--- Applies the settings (shape, border, size, place).
function ns.Apply()
	HideBlobRings()
	local db = ns.db
	local key = (db.shape == 'square' and 'square' or 'circle') .. (db.cardinals and '_c' or '')
	-- The mask and the border share one 340 pt frame; the shape is 288 of it.
	local side = (db.size or 160) / ns.Shape
	Minimap:SetMaskTexture(ns.Media.Mask .. key)
	Minimap:SetSize(side, side)
	Minimap:ClearAllPoints()
	Place(side)
	local frame = Border()
	local coords = ns.Borders[key]
	frame.texture:SetTexture(ns.Media.Borders)
	frame.texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
	frame:SetShown(db.border and true or false)
	for _, name in ipairs(GAME_ART) do
		local art = _G[name]
		if art then
			art:SetAlpha(0)
		end
	end
	if ns.ApplyParts then
		ns.ApplyParts()
	end
	if ns.ApplyButton then
		ns.ApplyButton()
	end
	if ns.ApplyAuras then -- the buffs and debuffs hang on the map
		ns.ApplyAuras()
	end
end

ns.Apply()

-- The game's top bar (the Order Hall's) comes and goes, and its addon loads late: the map follows it.
local hooked = {}
local function HookBars()
	for _, name in ipairs(GAME_BARS) do
		local bar = _G[name]
		if bar and not hooked[bar] then
			hooked[bar] = true
			bar:HookScript('OnShow', function()
				ns.Apply()
			end)
			bar:HookScript('OnHide', function()
				ns.Apply()
			end)
		end
	end
end
local watch = CreateFrame('Frame')
watch:RegisterEvent('ADDON_LOADED')
watch:RegisterEvent('PLAYER_ENTERING_WORLD')
watch:RegisterEvent('ZONE_CHANGED_NEW_AREA')
watch:SetScript('OnEvent', function(_, event, addon)
	if event == 'ADDON_LOADED' and addon ~= 'Blizzard_OrderHallUI' then
		return
	end
	HookBars()
	ns.Apply()
end)
HookBars()